!< foresight_datafile, gnuplot-style text data files.
module foresight_datafile
!< foresight_datafile, gnuplot-style text data files.
!<
!< Format, as gnuplot's default: whitespace separated numeric columns; `#` starts a comment; one blank line ends a
!< block (plotted lines are broken there), two blank lines end a dataset (selected by `index`, 0-based); cells that
!< are `?`, `NaN`, `inf`, empty or not numbers are missing values (gaps). Pseudo-column 0 numbers the selected points of
!< each dataset from 0 (with `every`, only the points it keeps are counted, as gnuplot).
!<
!< With `label_column` N, the text of column N of every row is kept too (`labels`, `table(..., labels=...)`): the text
!< labels of `using ...:xtic(N)`; blanks around a cell and double quotes are removed, a missing cell is blank.
!<
!< The first row of each dataset is kept as text too: with headers in use (`table(..., header=.true.)`) it names the
!< columns, for `using 1:"name"` and `title columnhead`, and is not data; else it is a row as any other.
!<
!< A cell is read as gnuplot does, by C `strtod`: its longest leading number counts and the rest is ignored (`3abc` is
!< 3, `1.2.3` is 1.2, `1d3` is 1), hexadecimal included (`0x10` is 16, `0x1.8p1` is 3); a value beyond the real range
!< is a gap.
!<
!< With a separator (gnuplot `set datafile separator`, e.g. `,` for CSV) every one of its characters ends a cell:
!< two separators in a row leave an empty cell, a trailing one an empty last cell; blanks around a cell are ignored and
!< a cell in double quotes is read without them (`"7"` is 7), its separators kept. Without one, a double quoted cell
!< may hold blanks and is not a number, as gnuplot.
!<
!< Values are stored flattened, rows by offsets, with capacities doubled on growth: a large monitoring log costs one
!< real per value plus three integers per row.
use, intrinsic :: ieee_arithmetic, only : ieee_is_nan, ieee_positive_inf, ieee_quiet_nan, ieee_value
use, intrinsic :: iso_fortran_env, only : iostat_end, iostat_eor
use foresight_expression, only : expression_host, expression_object, text_object => name_object
use foresight_format, only : real_from_decimal
use foresight_markdown, only : markdown_builder, markdown_rows
use penf, only : I4P, R8P

implicit none
private
public :: datafile_object

interface push
   !< Append an item through a temporary: nvfortran 26.9 corrupts `list = [list, item]` (and any `list = f(list)`)
   !< when the items hold deferred-length characters.
   module procedure push_header
   module procedure push_text
endinterface push

character(len=1), parameter :: TAB = achar(9) !< Tab character.

type :: header_object
   !< First row of a dataset, as text.
   type(text_object), allocatable :: cells(:) !< Cells.
endtype header_object

type :: datafile_object
   !< Data file content.
   character(len=:), allocatable :: file              !< File name.
   real(R8P),    allocatable     :: values(:)         !< Row values, flattened.
   integer(I4P), allocatable     :: first(:)          !< Index in `values` of the first value of each row (+1 sentinel).
   integer(I4P), allocatable     :: dataset(:)        !< Dataset (0-based) of each row.
   integer(I4P), allocatable     :: block(:)          !< Block (global counter) of each row.
   type(header_object), allocatable :: headers(:)     !< First row of each dataset as text, by dataset from 1.
   integer(I4P)                     :: label_column = 0_I4P !< Column kept as text in `labels`, 0 for none.
   type(text_object), allocatable   :: labels(:)       !< Text of column `label_column` of each row.
   logical                          :: has_text = .false. !< The cell texts are kept, in `texts`.
   type(text_object), allocatable   :: texts(:)        !< Text of each cell (unquoted, as `values`), with `has_text`.
   integer(I4P)                  :: nrows   = 0_I4P   !< Number of data rows.
   integer(I4P)                  :: nvalues = 0_I4P   !< Number of stored values.
   integer(I4P), allocatable     :: missing_cells(:)  !< Indexes in `values` of the cells holding the missing data
                                                      !< string (gnuplot `set datafile missing`), ascending.
   logical                       :: no_header = .false. !< Rows of numbers in memory (`load_rows`): none is a header.
   logical                       :: header_row = .false. !< The first row of each dataset names the columns whatever
                                                         !< `set datafile columnheaders` says (a Markdown table's).
   integer(I4P), allocatable     :: invalid_cells(:)  !< Indexes in `values` of the cells holding no number (empty,
                                                      !< `?`, words; not `NaN`, `inf`), ascending.
   contains
      procedure, pass(self) :: column_header !< Header name of a column.
      procedure, pass(self) :: columns       !< Extract a (x, y) series.
      procedure, pass(self) :: leading_cells !< Cells of the first row.
      procedure, pass(self) :: default_using !< gnuplot default columns.
      procedure, pass(self) :: header_names  !< Header names of a dataset.
      procedure, pass(self) :: load          !< Read a file.
      procedure, pass(self) :: load_rows     !< Take rows of numbers in memory.
      procedure, pass(self), private :: load_lines !< Read a file of lines.
      procedure, pass(self) :: matrix        !< Values as a matrix (gnuplot `matrix`).
      procedure, pass(self) :: missing_name  !< A header name of the fields found nowhere.
      procedure, pass(self) :: table         !< Evaluate `using` fields.
      procedure, pass(self) :: table_lines   !< The rows as gnuplot's `plot with table` writes them.
endtype datafile_object

contains
   subroutine load(self, file, iostat, iomsg, separator, label_column, missing, comments, keep_text, content, skip, &
                   markdown)
   !< Read `file` (or `content`), replacing the current content, as `load_lines` does; with `markdown` the source is
   !< Markdown (foresight's `set datafile markdown`, a `.md` file): each GFM table, read by BARUCH, is a dataset (two
   !< blank lines between them, gnuplot's `index`), its header row the column names (`header_row`), its cells the
   !< fields (their text: escapes removed, emphasis read through); the text around the tables is not data.
   class(datafile_object),        intent(inout)        :: self      !< Data.
   character(len=*),              intent(in)           :: file      !< File name.
   integer(I4P),                  intent(out)          :: iostat    !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg     !< Error message.
   character(len=*),              intent(in), optional :: separator !< Cell separator characters.
   integer(I4P),                  intent(in), optional :: label_column !< Column kept as text, 0 for none.
   character(len=*),              intent(in), optional :: missing   !< Missing data string, empty for none.
   character(len=*),              intent(in), optional :: comments  !< Comment characters.
   logical,                       intent(in), optional :: keep_text !< Keep the text of every cell.
   character(len=*),              intent(in), optional :: content   !< Lines to read instead of the file's.
   integer(I4P),                  intent(in), optional :: skip      !< First lines not read.
   logical,                       intent(in), optional :: markdown  !< The source is Markdown: its tables are the data.
   character(len=:), allocatable                       :: rows      !< The tables' rows, cells joined by a unit
                                                                    !< separator.
   logical                                             :: md        !< Markdown.

   md = .false.
   if (present(markdown)) md = markdown
   if (md) then
      call markdown_rows(file, rows, iostat, iomsg, content=content)
      if (iostat /= 0_I4P) return
      call self%load_lines(file, iostat, iomsg, separator=achar(31), label_column=label_column, missing=missing, &
                           comments='', keep_text=keep_text, content=rows, skip=skip)
      self%header_row = .true.
   else
      call self%load_lines(file, iostat, iomsg, separator=separator, label_column=label_column, missing=missing, &
                           comments=comments, keep_text=keep_text, content=content, skip=skip)
      self%header_row = .false.
   endif
   endsubroutine load

   subroutine load_lines(self, file, iostat, iomsg, separator, label_column, missing, comments, keep_text, content, &
                         skip)
   !< Read `file`, replacing the current content; cells are separated by whitespace, or by any of the `separator`
   !< characters when given and not empty; with `label_column` > 0 the text of that column of each row is kept. The
   !< cells equal to `missing` (blanks and double quotes around them removed; none if empty) are missing data, the
   !< points reading them left out (gnuplot `set datafile missing`); `comments` are the characters starting a comment
   !< (`#` by default, none if empty: gnuplot `set datafile commentschars`). With `keep_text` the text of every cell
   !< is kept (gnuplot's `strcol`). With `content` the lines are those of that text (a gnuplot datablock, `$D << EOD`,
   !< named `file`), not of a file. With `skip` its first lines are not read (gnuplot `plot 'f' skip N`).
   class(datafile_object),        intent(inout)        :: self      !< Data.
   character(len=*),              intent(in)           :: file      !< File name.
   integer(I4P),                  intent(out)          :: iostat    !< 0 on success.
   character(len=:), allocatable, intent(out)          :: iomsg     !< Error message.
   character(len=*),              intent(in), optional :: separator !< Cell separator characters.
   integer(I4P),                  intent(in), optional :: label_column !< Column kept as text, 0 for none.
   character(len=*),              intent(in), optional :: missing   !< Missing data string, empty for none.
   character(len=*),              intent(in), optional :: comments  !< Comment characters.
   logical,                       intent(in), optional :: keep_text !< Keep the text of every cell.
   character(len=*),              intent(in), optional :: content   !< Lines to read instead of the file's.
   integer(I4P),                  intent(in), optional :: skip      !< First lines not read.
   character(len=:), allocatable                       :: miss      !< Missing data string, empty for none.
   integer(I4P)                                        :: skipped   !< Lines not read yet to skip.
   character(len=:), allocatable                       :: marks     !< Comment characters.
   character(len=:), allocatable                       :: line      !< Current line.
   character(len=:), allocatable                       :: sep       !< Cell separator characters, empty for whitespace.
   character(len=256)                                  :: message   !< I/O message.
   integer(I4P)                                        :: unit      !< File unit.
   integer(I4P)                                        :: blanks    !< Blank lines since the last data row.
   integer(I4P)                                        :: dset      !< Current dataset.
   integer(I4P)                                        :: blk       !< Current block.
   integer(I4P)                                        :: i         !< Character counter.
   integer(I4P)                                        :: j         !< Cell end.
   integer(I4P)                                        :: n         !< Code part length.
   logical                                             :: quoted    !< Inside double quotes.
   logical                                             :: eof       !< End of file reached.
   logical                                             :: recording !< Recording the header of a dataset.
   integer(I4P)                                        :: cell      !< Cell number in the row.
   integer(I4P)                                        :: at        !< Next character of `content`.

   self%file = file
   self%no_header = .false.
   sep = ''
   if (present(separator)) sep = separator
   miss = ''
   if (present(missing)) miss = missing
   marks = '#'
   if (present(comments)) marks = comments
   if (allocated(self%missing_cells)) deallocate(self%missing_cells)
   allocate(self%missing_cells(0))
   if (allocated(self%invalid_cells)) deallocate(self%invalid_cells)
   allocate(self%invalid_cells(0))
   self%nrows = 0_I4P
   self%nvalues = 0_I4P
   if (allocated(self%values)) deallocate(self%values)
   if (allocated(self%first)) deallocate(self%first)
   if (allocated(self%dataset)) deallocate(self%dataset)
   if (allocated(self%block)) deallocate(self%block)
   if (allocated(self%headers)) deallocate(self%headers)
   if (allocated(self%labels)) deallocate(self%labels)
   if (allocated(self%texts)) deallocate(self%texts)
   self%has_text = .false.
   if (present(keep_text)) self%has_text = keep_text
   if (self%has_text) allocate(self%texts(1024))
   self%label_column = 0_I4P
   if (present(label_column)) self%label_column = max(0_I4P, label_column)
   allocate(self%values(1024), self%first(257), self%dataset(256), self%block(256), self%headers(0), self%labels(0))
   self%first(1) = 1_I4P
   iomsg = ''
   iostat = 0_I4P
   at = 1_I4P
   if (.not. present(content)) then
      open(newunit=unit, file=file, action='read', status='old', form='formatted', access='sequential', &
           iostat=iostat, iomsg=message)
      if (iostat /= 0_I4P) then
         iomsg = 'cannot open "'//file//'": '//trim(message)
         return
      endif
   endif
   blanks = 0_I4P
   dset = 0_I4P
   blk = 0_I4P
   skipped = 0_I4P
   if (present(skip)) skipped = max(0_I4P, skip)
   do
      if (present(content)) then
         call next_line
      else
         call read_line(unit, line, eof, iostat)
      endif
      if (iostat /= 0_I4P) then
         iomsg = 'read error in "'//file//'"'
         exit
      endif
      if (eof .and. len(line) == 0) exit
      if (skipped > 0_I4P) then
         ! gnuplot's `skip N`: the first N lines, whatever they hold
         skipped = skipped - 1_I4P
         if (eof) exit
         cycle
      endif
      n = scan(line, marks, kind=I4P) - 1_I4P
      if (n < 0_I4P) n = len(line, kind=I4P)
      if (len_trim(line(1:n)) == 0) then
         ! comment lines are neither data nor separators
         if (n == len(line)) blanks = blanks + 1_I4P
      else
         if (self%nrows > 0_I4P) then
            if (blanks >= 2_I4P) dset = dset + 1_I4P
            if (blanks >= 1_I4P) blk = blk + 1_I4P
         endif
         blanks = 0_I4P
         call new_row(dset, blk)
         cell = 0_I4P
         i = 1_I4P
         if (len(sep) == 0) then
            ! whitespace separated: runs of blanks between cells, a quoted cell may hold blanks
            do while (i <= n)
               if (line(i:i) == ' ' .or. line(i:i) == TAB) then
                  i = i + 1_I4P
                  cycle
               endif
               j = i
               quoted = line(i:i) == '"'
               do while (j < n)
                  if (.not. quoted .and. (line(j + 1_I4P:j + 1_I4P) == ' ' .or. line(j + 1_I4P:j + 1_I4P) == TAB)) exit
                  j = j + 1_I4P
                  if (line(j:j) == '"') quoted = .not. quoted
               enddo
               call add_value(to_real(line(i:j)))
               if (self%has_text) call keep(line(i:j))
               if (no_number(line(i:j))) self%invalid_cells = [self%invalid_cells, self%nvalues]
               if (len(miss) > 0) call mark_missing(line(i:j))
               if (recording) call record(line(i:j))
               cell = cell + 1_I4P
               if (cell == self%label_column) self%labels(self%nrows)%text = clean(line(i:j))
               i = j + 1_I4P
            enddo
         else
            ! every separator ends a cell, also an empty one; separators inside double quotes do not
            do
               j = i
               quoted = .false.
               do while (j <= n)
                  if (line(j:j) == '"') quoted = .not. quoted
                  if (.not. quoted .and. index(sep, line(j:j)) > 0) exit
                  j = j + 1_I4P
               enddo
               call add_value(cell_value(line(i:j - 1_I4P)))
               if (self%has_text) call keep(line(i:j - 1_I4P))
               if (no_number(clean(line(i:j - 1_I4P)))) self%invalid_cells = [self%invalid_cells, self%nvalues]
               if (len(miss) > 0) call mark_missing(line(i:j - 1_I4P))
               if (recording) call record(line(i:j - 1_I4P))
               cell = cell + 1_I4P
               if (cell == self%label_column) self%labels(self%nrows)%text = clean(line(i:j - 1_I4P))
               if (j > n) exit
               i = j + 1_I4P
            enddo
         endif
      endif
      if (eof) exit
   enddo
   if (.not. present(content)) close(unit)
   contains
      subroutine next_line
      !< The next line of `content` (a last line without its new line too), `eof` at its end.
      integer(I4P) :: last !< Line end.

      eof = at > len(content)
      if (eof) then
         line = ''
         return
      endif
      last = index(content(at:), new_line('a'), kind=I4P)
      if (last == 0_I4P) then
         line = content(at:)
         at = len(content, kind=I4P) + 1_I4P
      else
         line = content(at:at + last - 2_I4P)
         at = at + last
      endif
      eof = at > len(content)
      endsubroutine next_line

      subroutine new_row(dset, blk)
      !< Start a new row, doubling the row arrays when full.
      integer(I4P), intent(in)  :: dset     !< Row dataset.
      integer(I4P), intent(in)  :: blk      !< Row block.
      integer(I4P), allocatable :: iwork(:) !< Growth buffer.
      integer(I4P)              :: capacity !< New row capacity.

      if (self%nrows == size(self%dataset, kind=I4P)) then
         capacity = 2_I4P * self%nrows
         allocate(iwork(capacity))
         iwork(1:self%nrows) = self%dataset(1:self%nrows)
         call move_alloc(iwork, self%dataset)
         allocate(iwork(capacity))
         iwork(1:self%nrows) = self%block(1:self%nrows)
         call move_alloc(iwork, self%block)
         allocate(iwork(capacity + 1_I4P))
         iwork(1:self%nrows + 1_I4P) = self%first(1:self%nrows + 1_I4P)
         call move_alloc(iwork, self%first)
      endif
      self%nrows = self%nrows + 1_I4P
      if (self%label_column > 0_I4P) then
         if (self%nrows > size(self%labels)) call grow_labels
         self%labels(self%nrows)%text = ''
      endif
      self%dataset(self%nrows) = dset
      self%block(self%nrows) = blk
      self%first(self%nrows + 1_I4P) = self%nvalues + 1_I4P
      ! the first row of a dataset is also kept as text, a header if one is used
      recording = self%nrows == 1_I4P
      if (.not. recording) recording = self%dataset(self%nrows - 1_I4P) /= dset
      if (recording) call push(self%headers, header_object([text_object ::]))
      endsubroutine new_row

      subroutine record(cell)
      !< Append `cell` to the header of the current dataset: blanks around it and double quotes removed.
      character(len=*), intent(in)  :: cell !< Cell text.
      character(len=:), allocatable :: text !< Clean text (a temporary: gfortran 16 crashes on the function result
                                            !< in the constructor).

      text = clean(cell)
      associate(header => self%headers(size(self%headers)))
         call push(header%cells, text_object(text))
      endassociate
      endsubroutine record

      subroutine grow_labels
      !< Double the row labels.
      type(text_object), allocatable :: work(:) !< Growth buffer.

      allocate(work(max(256_I4P, 2_I4P * size(self%labels, kind=I4P))))
      work(1:size(self%labels)) = self%labels
      call move_alloc(work, self%labels)
      endsubroutine grow_labels

      subroutine keep(cell)
      !< Keep the text of the cell just added (blanks around it and double quotes removed), growing the texts as the
      !< values.
      character(len=*), intent(in)   :: cell  !< Cell text.
      type(text_object), allocatable :: work(:) !< Growth buffer.
      character(len=:), allocatable  :: text  !< Clean text (a temporary, as in `record`).

      if (size(self%texts, kind=I4P) < size(self%values, kind=I4P)) then
         allocate(work(size(self%values)))
         work(1:size(self%texts)) = self%texts
         call move_alloc(work, self%texts)
      endif
      text = clean(cell)
      self%texts(self%nvalues)%text = text
      endsubroutine keep

      subroutine mark_missing(cell)
      !< Mark the value just added as missing data if its `cell` is the missing data string.
      character(len=*), intent(in) :: cell !< Cell text.

      if (clean(cell) == miss) self%missing_cells = [self%missing_cells, self%nvalues]
      endsubroutine mark_missing

      subroutine add_value(v)
      !< Append a value to the current row, doubling the storage when full.
      real(R8P), intent(in)  :: v        !< Value.
      real(R8P), allocatable :: rwork(:) !< Growth buffer.

      if (self%nvalues == size(self%values, kind=I4P)) then
         allocate(rwork(2_I4P * self%nvalues))
         rwork(1:self%nvalues) = self%values(1:self%nvalues)
         call move_alloc(rwork, self%values)
      endif
      self%nvalues = self%nvalues + 1_I4P
      self%values(self%nvalues) = v
      self%first(self%nrows + 1_I4P) = self%nvalues + 1_I4P
      endsubroutine add_value
   endsubroutine load_lines

   subroutine load_rows(self, name, rows, block)
   !< Take the numbers `rows(column, row)` as the data of a file named `name`, replacing the current content, with no text
   !< between (a slice of a mesh has as many rows as points): a new block every `block` rows or, with 0, after each row
   !< of NaN alone, which is none itself.
   class(datafile_object), intent(inout) :: self      !< Data.
   character(len=*),       intent(in)    :: name      !< Name.
   real(R8P),              intent(in)    :: rows(:,:) !< Numbers.
   integer(I4P),           intent(in)    :: block     !< Rows of a block, 0 where the rows of NaN tell.
   integer(I4P)                          :: ncols     !< Columns.
   integer(I4P)                          :: nrows     !< Rows.
   integer(I4P)                          :: blk       !< Current block.
   integer(I4P)                          :: c, r      !< Counters.
   type(header_object)                   :: header    !< The first row as text: none.

   self%file = name
   self%header_row = .false.
   self%no_header = .true.
   if (allocated(self%missing_cells)) deallocate(self%missing_cells)
   if (allocated(self%invalid_cells)) deallocate(self%invalid_cells)
   if (allocated(self%values)) deallocate(self%values)
   if (allocated(self%first)) deallocate(self%first)
   if (allocated(self%dataset)) deallocate(self%dataset)
   if (allocated(self%block)) deallocate(self%block)
   if (allocated(self%headers)) deallocate(self%headers)
   if (allocated(self%labels)) deallocate(self%labels)
   if (allocated(self%texts)) deallocate(self%texts)
   self%has_text = .false.
   self%label_column = 0_I4P
   ncols = size(rows, 1, kind=I4P)
   nrows = size(rows, 2, kind=I4P)
   allocate(self%missing_cells(0), self%invalid_cells(0), self%values(ncols * nrows), self%first(nrows + 1_I4P), &
            self%dataset(nrows), self%block(nrows), self%headers(0), self%labels(0))
   self%nrows = 0_I4P
   self%nvalues = 0_I4P
   self%first(1) = 1_I4P
   blk = 0_I4P
   do r = 1_I4P, nrows
      if (block == 0_I4P) then
         if (all(ieee_is_nan(rows(:, r)))) then
            blk = blk + 1_I4P
            cycle
         endif
      else
         blk = (r - 1_I4P) / block
      endif
      self%nrows = self%nrows + 1_I4P
      self%dataset(self%nrows) = 0_I4P
      self%block(self%nrows) = blk
      do c = 1_I4P, ncols
         self%nvalues = self%nvalues + 1_I4P
         self%values(self%nvalues) = rows(c, r)
      enddo
      self%first(self%nrows + 1_I4P) = self%nvalues + 1_I4P
   enddo
   if (self%nrows > 0_I4P) then
      allocate(header%cells(0))
      call push(self%headers, header)
   endif
   endsubroutine load_rows

   pure subroutine default_using(self, ux, uy)
   !< gnuplot default columns: `1:2`, or `0:1` for single-column data.
   class(datafile_object), intent(in)  :: self !< Data.
   integer(I4P),           intent(out) :: ux   !< Abscissa column.
   integer(I4P),           intent(out) :: uy   !< Ordinate column.

   ux = 1_I4P
   uy = 2_I4P
   if (self%nrows > 0_I4P) then
      if (self%first(2) - self%first(1) < 2_I4P) then
         ux = 0_I4P
         uy = 1_I4P
      endif
   endif
   endsubroutine default_using

   pure function leading_cells(self) result(n)
   !< The cells of the first data row, 0 without data.
   class(datafile_object), intent(in) :: self !< Data.
   integer(I4P)                       :: n    !< Cells.

   n = 0_I4P
   if (self%nrows > 0_I4P) n = self%first(2) - self%first(1)
   endfunction leading_cells

   subroutine columns(self, ux, uy, index, every, x, y)
   !< Series of columns (`ux`, `uy`) of dataset `index` (all if negative), one point every `every` in each block.
   class(datafile_object), intent(in)  :: self      !< Data.
   integer(I4P),           intent(in)  :: ux        !< Abscissa column, 0 for the point number.
   integer(I4P),           intent(in)  :: uy        !< Ordinate column, 0 for the point number.
   integer(I4P),           intent(in)  :: index     !< Dataset, 0-based; negative for all.
   integer(I4P),           intent(in)  :: every     !< Point stride within each block.
   real(R8P), allocatable, intent(out) :: x(:)      !< Abscissae.
   real(R8P), allocatable, intent(out) :: y(:)      !< Ordinates.
   type(expression_object)             :: fields(2) !< Plain columns.
   real(R8P), allocatable              :: values(:,:) !< Points.

   call fields(1)%set_column(ux)
   call fields(2)%set_column(uy)
   call self%table(fields, index, [every, 1_I4P, 0_I4P, 0_I4P, -1_I4P, -1_I4P], values)
   x = values(:, 1)
   y = values(:, 2)
   endsubroutine columns

   subroutine table(self, fields, index, every, values, header, labels, label, sets, host)
   !< Values of the `using` `fields` on the rows of dataset `index` (all if negative) selected by `every`:
   !< `values(point, field)`.
   !<
   !< With `header` the first row of each dataset names the columns: it is skipped, neither a point nor counted, and
   !< the column header names of the fields are resolved on the header of each dataset. `labels` returns the text of
   !< the label column (see `load`) of each point, blank for breaks or without a label column; with `label` they are
   !< the texts of that field instead (`evaluate_text`: `xtic(strcol(1))`, the text of labels).
   !<
   !< `every` is gnuplot's `point_incr:block_incr:start_point:start_block:end_point:end_block`, an end negative for
   !< none. Points are numbered within their block, blocks within their dataset, from 0.
   !<
   !< A NaN point is inserted where a block or dataset changes, so that lines are broken as in gnuplot. Missing cells,
   !< rows too short for a column and undefined expressions give NaN values (gaps). `host` runs the function blocks
   !< and keeps the variables the fields assign (foresight_expression's `expression_host`).
   class(datafile_object),  intent(in)  :: self        !< Data.
   type(expression_object), intent(in)  :: fields(:)   !< `using` fields.
   integer(I4P),            intent(in)  :: index       !< Dataset, 0-based; negative for all.
   integer(I4P),            intent(in)  :: every(6)    !< gnuplot `every` fields.
   real(R8P), allocatable,  intent(out) :: values(:,:) !< Points.
   logical,                 intent(in), optional :: header !< The first row of each dataset is a header.
   character(len=:), allocatable, intent(out), optional :: labels(:) !< Text labels of the points.
   type(expression_object), intent(in), optional :: label  !< Field of the labels.
   integer(I4P), allocatable, intent(out), optional :: sets(:) !< Dataset of each point (from 0), -1 for the breaks
                                                               !< (gnuplot's scans of splot are the runs between them).
   class(expression_host), intent(inout), optional :: host !< Interpreter of the fields.
   logical                              :: headed      !< Headers in use.
   integer(I4P), allocatable            :: row_sets(:) !< `sets`, filled by store_points (a local: nvfortran 26.9
                                                       !< misreads host optional dummies in internal procedures).
   integer(I4P)                         :: width       !< Label length.
   integer(I4P)                         :: r           !< Row counter.
   integer(I4P)                         :: stored      !< Points stored.
   real(R8P),        allocatable        :: kept(:,:)   !< Points kept.
   character(len=:), allocatable        :: texts(:)    !< Labels of the points kept.
   type(text_object), allocatable       :: words(:)    !< Labels of the `label` field.
   integer(I4P)                         :: k           !< Point counter.

   headed = .false.
   if (present(header)) headed = header .and. .not. self%no_header
   allocate(values(count_points(), size(fields)))
   allocate(row_sets(size(values, 1)))
   if (present(label)) allocate(words(size(values, 1)))
   if (present(labels)) then
      ! the longest row label, at least 1
      width = 1_I4P
      if (self%label_column > 0_I4P) then
         do r = 1_I4P, self%nrows
            width = max(width, len(self%labels(r)%text, kind=I4P))
         enddo
      endif
      if (.not. present(label)) then
         allocate(character(len=width) :: labels(size(values, 1)))
         ! a section: `labels = ''` would reallocate them to length 0 (F2018 10.2.1.3), as ifx does
         labels(:) = ''
      endif
   endif
   call store_points(row_sets, host)
   ! fewer points when some were left out, through temporaries (nvfortran 26.9: see foresight_tokens push), here and
   ! not in store_points (it breaks a host's rank-2 array reallocated in an internal procedure)
   if (stored < size(values, 1)) then
      allocate(kept(stored, size(values, 2)))
      kept(:, :) = values(1:stored, :)
      call move_alloc(kept, values)
      if (present(labels) .and. .not. present(label)) then
         allocate(character(len=len(labels)) :: texts(stored))
         texts(:) = labels(1:stored)
         call move_alloc(texts, labels)
      endif
   endif
   if (present(sets)) sets = row_sets(1:stored)
   ! the labels of the `label` field, at their final length and number
   if (present(labels) .and. present(label)) then
      width = 1_I4P
      do k = 1_I4P, stored
         if (allocated(words(k)%text)) width = max(width, len(words(k)%text, kind=I4P))
      enddo
      allocate(character(len=width) :: labels(stored))
      labels(:) = ''
      do k = 1_I4P, stored
         if (allocated(words(k)%text)) labels(k) = words(k)%text
      enddo
   endif
   contains
      pure function is_header(r) result(yes)
      !< Whether row `r` is a header: the first of its dataset, with headers in use.
      integer(I4P), intent(in) :: r   !< Row.
      logical                  :: yes !< Header row.

      yes = headed
      if (yes .and. r > 1_I4P) yes = self%dataset(r) /= self%dataset(r - 1_I4P)
      endfunction is_header

      pure function count_points() result(total)
      !< Number of points, breaks included.
      integer(I4P) :: total    !< Points.
      integer(I4P) :: r        !< Row counter.
      integer(I4P) :: in_block !< Point number within the block.
      integer(I4P) :: in_set_block !< Block number within the dataset.
      integer(I4P) :: last_blk !< Block of the last selected point.

      total = 0_I4P
      in_block = -1_I4P
      in_set_block = -1_I4P
      last_blk = -1_I4P
      do r = 1_I4P, self%nrows
         call advance(r, in_block, in_set_block)
         if (is_header(r)) then
            ! the next row is the first point of the block
            in_block = -1_I4P
            cycle
         endif
         if (.not. selected(r, in_block, in_set_block)) cycle
         if (last_blk >= 0_I4P .and. self%block(r) /= last_blk) total = total + 1_I4P
         last_blk = self%block(r)
         total = total + 1_I4P
      enddo
      endfunction count_points

      subroutine store_points(marks, host)
      !< Store the points, NaN breaks between blocks; `marks` the dataset of each, -1 for the breaks (an argument:
      !< nvfortran 26.9 misplaces a second host array written here); `host` the fields' interpreter (an argument too:
      !< nvfortran 26.9 misreads host optional dummies).
      integer(I4P),           intent(inout)           :: marks(:) !< Dataset of each point, -1 for the breaks.
      class(expression_host), intent(inout), optional :: host     !< Interpreter of the fields.
      integer(I4P) :: r        !< Row counter.
      integer(I4P) :: k        !< Point counter.
      integer(I4P) :: f        !< Field counter.
      integer(I4P) :: in_block !< Point number within the block.
      integer(I4P) :: in_set_block !< Block number within the dataset.
      integer(I4P) :: last_blk !< Block of the last selected point.
      integer(I4P) :: picked   !< Selected point number within the dataset: gnuplot's column 0.
      integer(I4P) :: set      !< Dataset of the last selected point.
      integer(I4P) :: m        !< Next missing cell.
      integer(I4P) :: v        !< Next invalid cell.
      integer(I4P) :: c        !< Column of a missing cell.
      logical      :: dropped  !< The row reads a missing cell.
      integer(I4P) :: place(2) !< Block within the dataset and dataset of the row.
      type(expression_object) :: resolved(size(fields)) !< Fields on the header of the current dataset.
      character(len=:), allocatable :: names(:) !< Header names of the current dataset.

      resolved = fields
      m = 1_I4P
      v = 1_I4P
      k = 0_I4P
      in_block = -1_I4P
      in_set_block = -1_I4P
      last_blk = -1_I4P
      picked = -1_I4P
      set = -1_I4P
      do r = 1_I4P, self%nrows
         call advance(r, in_block, in_set_block)
         if (is_header(r)) then
            in_block = -1_I4P
            call self%header_names(self%dataset(r), names)
            do f = 1_I4P, size(fields, kind=I4P)
               resolved(f) = fields(f)%resolve(names)
            enddo
            cycle
         endif
         if (.not. selected(r, in_block, in_set_block)) cycle
         ! a point reading a missing data cell is left out, the line not broken (gnuplot `set datafile missing`)
         dropped = .false.
         if (allocated(self%missing_cells)) then
            do while (m <= size(self%missing_cells, kind=I4P))
               if (self%missing_cells(m) >= self%first(r)) exit
               m = m + 1_I4P
            enddo
            c = m
            do while (c <= size(self%missing_cells, kind=I4P))
               if (self%missing_cells(c) >= self%first(r + 1_I4P)) exit
               if (any([(resolved(f)%reads_column(self%missing_cells(c) - self%first(r) + 1_I4P), &
                         f = 1_I4P, size(fields, kind=I4P))])) dropped = .true.
               c = c + 1_I4P
            enddo
         endif
         ! a plain column (not an expression) with no number or past the end of the row: skipped, as gnuplot
         do while (v <= size(self%invalid_cells, kind=I4P))
            if (self%invalid_cells(v) >= self%first(r)) exit
            v = v + 1_I4P
         enddo
         do f = 1_I4P, size(fields, kind=I4P)
            if (dropped) exit
            c = resolved(f)%plain_column()
            if (c == 0_I4P) cycle
            if (self%first(r) + c - 1_I4P >= self%first(r + 1_I4P)) then
               dropped = .true.
            elseif (v <= size(self%invalid_cells, kind=I4P)) then
               ! the invalid cells of this row are the next ones, at most c of them up to column c
               dropped = any(self%invalid_cells(v:min(v + c - 1_I4P, size(self%invalid_cells, kind=I4P))) == &
                             self%first(r) + c - 1_I4P)
            endif
         enddo
         if (dropped) then
            if (self%dataset(r) /= set) picked = -1_I4P
            set = self%dataset(r)
            picked = picked + 1_I4P
            cycle
         endif
         if (last_blk >= 0_I4P .and. self%block(r) /= last_blk) then
            k = k + 1_I4P
            values(k, :) = ieee_value(1.0_R8P, ieee_quiet_nan)
            marks(k) = -1_I4P
         endif
         last_blk = self%block(r)
         if (self%dataset(r) /= set) picked = -1_I4P
         set = self%dataset(r)
         picked = picked + 1_I4P
         k = k + 1_I4P
         marks(k) = self%dataset(r)
         place = [in_set_block, self%dataset(r)]
         if (self%has_text) then
            associate(cells => self%texts(self%first(r):self%first(r + 1_I4P) - 1_I4P), &
                      heads => self%headers(self%dataset(r) + 1_I4P)%cells)
               do f = 1_I4P, size(fields, kind=I4P)
                  values(k, f) = resolved(f)%evaluate(self%values(self%first(r):self%first(r + 1_I4P) - 1_I4P), &
                                                      picked, cells=cells, heads=heads, place=place, host=host)
               enddo
               if (present(label)) words(k)%text = label%evaluate_text(self%values(self%first(r):self%first(r + 1_I4P) &
                                                                       - 1_I4P), picked, cells=cells, heads=heads, &
                                                                       place=place, host=host)
            endassociate
         else
            associate(heads => self%headers(self%dataset(r) + 1_I4P)%cells)
               do f = 1_I4P, size(fields, kind=I4P)
                  values(k, f) = resolved(f)%evaluate(self%values(self%first(r):self%first(r + 1_I4P) - 1_I4P), &
                                                      picked, heads=heads, place=place, host=host)
               enddo
               if (present(label)) words(k)%text = label%evaluate_text(self%values(self%first(r):self%first(r + 1_I4P) &
                                                                       - 1_I4P), picked, heads=heads, place=place, host=host)
            endassociate
         endif
         if (present(labels) .and. self%label_column > 0_I4P .and. .not. present(label)) &
            labels(k) = self%labels(r)%text
      enddo
      stored = k
      endsubroutine store_points

      pure subroutine advance(r, in_block, in_set_block)
      !< Update the point number within the block and the block number within the dataset for row `r`.
      integer(I4P), intent(in)    :: r            !< Row.
      integer(I4P), intent(inout) :: in_block     !< Point number within the block.
      integer(I4P), intent(inout) :: in_set_block !< Block number within the dataset.

      if (r == 1_I4P) then
         in_set_block = 0_I4P
      elseif (self%dataset(r) /= self%dataset(r - 1_I4P)) then
         in_block = -1_I4P
         in_set_block = 0_I4P
      elseif (self%block(r) /= self%block(r - 1_I4P)) then
         in_block = -1_I4P
         in_set_block = in_set_block + 1_I4P
      endif
      in_block = in_block + 1_I4P
      endsubroutine advance

      pure function selected(r, in_block, in_set_block) result(yes)
      !< Whether row `r` belongs to the selected dataset and to the `every` selection.
      integer(I4P), intent(in) :: r            !< Row.
      integer(I4P), intent(in) :: in_block     !< Point number within the block.
      integer(I4P), intent(in) :: in_set_block !< Block number within the dataset.
      logical                  :: yes          !< Row selected.

      yes = in_loop(in_block, every(3), every(1), every(5)) .and. in_loop(in_set_block, every(4), every(2), every(6))
      if (index >= 0_I4P) yes = yes .and. self%dataset(r) == index
      endfunction selected

      pure function in_loop(k, first, increment, last) result(yes)
      !< Whether `k` is visited by the loop `first, last, increment` (no end if `last` is negative).
      integer(I4P), intent(in) :: k         !< Number.
      integer(I4P), intent(in) :: first     !< Loop start.
      integer(I4P), intent(in) :: increment !< Loop increment.
      integer(I4P), intent(in) :: last      !< Loop end, negative for none.
      logical                  :: yes       !< Visited.

      yes = k >= first
      if (yes) yes = modulo(k - first, max(1_I4P, increment)) == 0_I4P
      if (yes .and. last >= 0_I4P) yes = k <= last
      endfunction in_loop
   endsubroutine table

   subroutine table_lines(self, fields, index, every, header, separator, block, text, condition, markdown, titles, host)
   !< gnuplot's `plot ... with table`: a line per row of dataset `index` (all if negative) selected by `every`, headers
   !< skipped (`header`), with `condition` true if given (`if COND`), the `using` `fields` each a string as it is, a
   !< number as `%g`, `nan` if undefined; no `fields`, the leading numeric cells of the row. As gnuplot, each field is
   !< written after a blank and joined by `separator`, for a datablock (`block`) a string field without the blank and the
   !< separator after one. Blank lines and comments are not written, no row is left out for a bad cell.
   !< With `markdown` (foresight's `with table markdown`) the rows are a Markdown pipe table: its header the column
   !< names of the header row (`header`) for the plain column fields, else the field as written (`titles`), else the
   !< column number; numbers right aligned (the first row's); written by BARUCH's tree writer (foresight_markdown), the
   !< cells and names as text, escaped where Markdown would read them otherwise; a blank line after the table.
   class(datafile_object),  intent(in)           :: self      !< Data.
   type(expression_object), intent(in)           :: fields(:) !< `using` fields, none for the leading numeric cells.
   integer(I4P),            intent(in)           :: index     !< Dataset, 0-based; negative for all.
   integer(I4P),            intent(in)           :: every(6)  !< gnuplot `every` fields.
   logical,                 intent(in)           :: header    !< The first row of each dataset is a header.
   character(len=1),        intent(in)           :: separator !< Field separator.
   logical,                 intent(in)           :: block     !< Written to a datablock.
   character(len=:), allocatable, intent(out)    :: text      !< Lines, each ended by a new line.
   type(expression_object), intent(in), optional :: condition !< `if` condition.
   logical,                 intent(in), optional :: markdown  !< A Markdown pipe table.
   character(len=*),        intent(in), optional :: titles(:) !< The fields as written, a Markdown header.
   class(expression_host),  intent(inout), optional :: host   !< Interpreter of the fields and the condition.
   logical                       :: md                        !< A Markdown table.
   integer(I4P)                  :: rows                      !< Rows written.
   integer(I4P)                  :: col                       !< A field's data column.
   character(len=:), allocatable :: head                      !< Markdown header row.
   logical, allocatable          :: right(:)                  !< Markdown: right-aligned columns.
   type(markdown_builder)        :: mdt                       !< Markdown: the table.
   character(len=:), allocatable :: title                     !< A column's title.
   type(expression_object)       :: resolved(size(fields))    !< Fields on the header of the current dataset.
   type(expression_object)       :: test                      !< Condition on that header.
   type(expression_object)       :: plain                     !< A plain column, the default fields.
   character(len=:), allocatable :: names(:)                  !< Header names of the current dataset.
   character(len=:), allocatable :: cell                      !< A field's text.
   character(len=:), allocatable :: line                      !< A row's line.
   type(text_object), allocatable :: none(:)                  !< No cell texts.
   integer(I4P)                  :: r                         !< Row counter.
   integer(I4P)                  :: f                         !< Field counter.
   integer(I4P)                  :: in_block                  !< Point number within the block.
   integer(I4P)                  :: in_set_block              !< Block number within the dataset.
   integer(I4P)                  :: picked                    !< Selected point within the dataset: column 0.
   integer(I4P)                  :: set                       !< Dataset of the last selected point.
   integer(I4P)                  :: place(2)                  !< Block within the dataset and dataset of the row.
   integer(I4P)                  :: n                         !< Fields of the row.
   character(len=:), allocatable :: buffer                    !< Lines, valid up to `used`.
   character(len=:), allocatable :: bigger                    !< Grown buffer.
   integer(I4P)                  :: used                      !< Characters of the lines.
   logical                       :: is_string                 !< A string field.
   real(R8P)                     :: v                         !< Condition value.

   text = ''
   buffer = repeat(' ', 4096)
   used = 0_I4P
   md = .false.
   if (present(markdown)) md = markdown
   rows = 0_I4P
   resolved = fields
   if (present(condition)) test = condition
   allocate(none(0))
   in_block = -1_I4P
   in_set_block = -1_I4P
   picked = -1_I4P
   set = -1_I4P
   do r = 1_I4P, self%nrows
      if (r == 1_I4P) then
         in_set_block = 0_I4P
      elseif (self%dataset(r) /= self%dataset(r - 1_I4P)) then
         in_block = -1_I4P
         in_set_block = 0_I4P
      elseif (self%block(r) /= self%block(r - 1_I4P)) then
         in_block = -1_I4P
         in_set_block = in_set_block + 1_I4P
      endif
      in_block = in_block + 1_I4P
      if (header .and. .not. self%no_header .and. (r == 1_I4P .or. self%dataset(r) /= self%dataset(max(1_I4P, r - 1_I4P)))) then
         in_block = -1_I4P
         call self%header_names(self%dataset(r), names)
         do f = 1_I4P, size(fields, kind=I4P)
            resolved(f) = fields(f)%resolve(names)
         enddo
         if (present(condition)) test = condition%resolve(names)
         cycle
      endif
      if (.not. (in_loop(in_block, every(3), every(1), every(5)) .and. &
                 in_loop(in_set_block, every(4), every(2), every(6)))) cycle
      if (index >= 0_I4P .and. self%dataset(r) /= index) cycle
      if (self%dataset(r) /= set) picked = -1_I4P
      set = self%dataset(r)
      picked = picked + 1_I4P
      place = [in_set_block, self%dataset(r)]
      associate(row => self%values(self%first(r):self%first(r + 1_I4P) - 1_I4P), &
                heads => self%headers(self%dataset(r) + 1_I4P)%cells)
         if (present(condition)) then
            if (self%has_text) then
               v = test%evaluate(row, picked, cells=self%texts(self%first(r):self%first(r + 1_I4P) - 1_I4P), &
                                 heads=heads, place=place, host=host)
            else
               v = test%evaluate(row, picked, heads=heads, place=place, host=host)
            endif
            if (ieee_is_nan(v)) cycle
            if (v == 0.0_R8P) cycle
         endif
         n = size(fields, kind=I4P)
         if (n == 0_I4P) then
            ! the leading numeric cells
            do while (n < size(row, kind=I4P))
               if (ieee_is_nan(row(n + 1_I4P))) exit
               n = n + 1_I4P
            enddo
         endif
         line = ''
         head = ''
         if (md .and. rows == 0_I4P) then
            allocate(right(n))
            right = .false.
         endif
         do f = 1_I4P, n
            if (size(fields) == 0) then
               call plain%set_column(f)
               if (self%has_text) then
                  call plain%table_cell(row, picked, cell, is_string, &
                                        cells=self%texts(self%first(r):self%first(r + 1_I4P) - 1_I4P), heads=heads, &
                                        place=place, host=host)
               else
                  call plain%table_cell(row, picked, cell, is_string, heads=heads, place=place, host=host)
               endif
            elseif (self%has_text) then
               call resolved(f)%table_cell(row, picked, cell, is_string, &
                                           cells=self%texts(self%first(r):self%first(r + 1_I4P) - 1_I4P), &
                                           heads=heads, place=place, host=host)
            else
               call resolved(f)%table_cell(row, picked, cell, is_string, heads=heads, place=place, host=host)
            endif
            if (md) then
               ! the fields joined by a unit separator (a cell may hold blanks), split by the builder
               if (f > 1_I4P) line = line//achar(31)
               line = line//trim(adjustl(cell))
               if (rows == 0_I4P) then
                  ! the header: the column's name, else the field as written, else the column number
                  if (size(fields) == 0) then
                     col = f
                  else
                     col = resolved(f)%plain_column()
                     ! a column read as text or by name: `strcol(N)`, `column("name")`, `$N`
                     if (col < 1_I4P .and. present(titles) .and. allocated(names)) then
                        if (f <= size(titles, kind=I4P)) col = column_of(titles(f), names)
                     endif
                  endif
                  title = ''
                  if (allocated(names) .and. col >= 1_I4P) then
                     if (col <= size(names, kind=I4P)) title = trim(names(col))
                  endif
                  if (len(title) == 0 .and. present(titles) .and. size(fields) > 0) then
                     if (f <= size(titles, kind=I4P)) title = trim(titles(f))
                  endif
                  if (len(title) == 0) title = int_text(f)
                  if (f > 1_I4P) head = head//achar(31)
                  head = head//title
                  right(f) = .not. is_string
               endif
               cycle
            endif
            if (f > 1_I4P) then
               if (block) line = line//' '
               line = line//separator
            endif
            if (block .and. is_string) then
               line = line//cell
            else
               line = line//' '//cell
            endif
         enddo
      endassociate
      if (md) then
         if (rows == 0_I4P) call mdt%begin_table_fields(head, achar(31), right)
         call mdt%row_fields(line, achar(31))
         rows = rows + 1_I4P
         cycle
      endif
      rows = rows + 1_I4P
      ! the lines in a buffer doubled when full: a slice of a mesh is a table of many rows
      if (used + len(line, kind=I4P) + 1_I4P > len(buffer, kind=I4P)) then
         bigger = repeat(' ', 2 * (used + len(line) + 1))
         bigger(1:used) = buffer(1:used)
         buffer = bigger
      endif
      buffer(used + 1:used + len(line)) = line
      used = used + len(line, kind=I4P) + 1_I4P
      buffer(used:used) = new_line('a')
   enddo
   text = buffer(1:used)
   ! the table ends with a blank line (BARUCH's writer, then foresight_markdown's)
   if (md .and. rows > 0_I4P) text = mdt%markdown()
   contains

      pure function column_of(field, heads) result(c)
      !< The data column a `using` field reads whole (`$N`, `strcol(N)`, `stringcolumn(N)`, `column(N)`, with N a number
      !< or a quoted header name), 0 otherwise.
      character(len=*), intent(in) :: field    !< Field as written.
      character(len=*), intent(in) :: heads(:) !< Header names.
      integer(I4P)                 :: c        !< Column, 0 if none.
      character(len=:), allocatable :: t       !< The field without blanks and outer parentheses.
      character(len=:), allocatable :: arg     !< The function's argument.
      integer(I4P)                 :: k        !< Counter.
      integer(I4P)                 :: ios      !< Read status.

      c = 0_I4P
      t = ''
      do k = 1_I4P, len(field, kind=I4P)
         if (field(k:k) /= ' ') t = t//field(k:k)
      enddo
      do while (len(t) > 2)
         if (t(1:1) /= '(' .or. t(len(t):len(t)) /= ')') exit
         t = t(2:len(t) - 1)
      enddo
      arg = ''
      if (len(t) > 1) then
         if (t(1:1) == '$') arg = t(2:)
      endif
      if (len(arg) == 0) then
         ! (`index` is table_lines' dataset here)
         if (t(len(t):len(t)) == ')') then
            if (t(1:min(len(t), 7)) == 'strcol(') arg = t(8:len(t) - 1)
            if (t(1:min(len(t), 13)) == 'stringcolumn(') arg = t(14:len(t) - 1)
            if (t(1:min(len(t), 7)) == 'column(') arg = t(8:len(t) - 1)
         endif
      endif
      if (len(arg) == 0) return
      if (len(arg) > 2 .and. (arg(1:1) == '"' .or. arg(1:1) == "'")) then
         if (arg(len(arg):len(arg)) /= arg(1:1)) return
         do k = 1_I4P, size(heads, kind=I4P)
            if (trim(heads(k)) == arg(2:len(arg) - 1)) then
               c = k
               return
            endif
         enddo
         return
      endif
      if (verify(arg, '0123456789') /= 0) return
      read(arg, *, iostat=ios) c
      if (ios /= 0) c = 0_I4P
      endfunction column_of

      pure function int_text(i) result(t)
      !< `i` as text.
      integer(I4P), intent(in)      :: i   !< Integer.
      character(len=:), allocatable :: t   !< Text.
      character(len=12)             :: buf !< Buffer.

      write(buf, '(I0)') i
      t = trim(buf)
      endfunction int_text

      pure function in_loop(k, first, increment, last) result(yes)
      !< Whether `k` is visited by the loop `first, last, increment` (no end if `last` is negative).
      integer(I4P), intent(in) :: k         !< Number.
      integer(I4P), intent(in) :: first     !< Loop start.
      integer(I4P), intent(in) :: increment !< Loop increment.
      integer(I4P), intent(in) :: last      !< Loop end, negative for none.
      logical                  :: yes       !< Visited.

      yes = k >= first
      if (yes) yes = modulo(k - first, max(1_I4P, increment)) == 0_I4P
      if (yes .and. last >= 0_I4P) yes = k <= last
      endfunction in_loop
   endsubroutine table_lines

   pure subroutine matrix(self, index, z, message)
   !< Values of dataset `index` (all if negative) as gnuplot `matrix` data: `z(column, row)`, the column the x index
   !< and the row the y index, both from 0 in the file order; every row must have the same number of values. A file
   !< of one dataset whose matrices are apart by a blank line: `index` the matrix, as gnuplot (a blank line ends one).
   class(datafile_object),  intent(in)  :: self    !< Data.
   integer(I4P),            intent(in)  :: index   !< Dataset, 0-based; negative for all.
   real(R8P), allocatable,  intent(out) :: z(:,:)  !< Values.
   character(len=:), allocatable, intent(out) :: message !< Problem, empty if none.
   integer(I4P)                         :: r       !< Row counter.
   integer(I4P)                         :: n       !< Rows selected.
   integer(I4P)                         :: m       !< Values per row.

   integer(I4P), allocatable            :: set(:)  !< The matrix of each row: its dataset, or its block when the
                                                       !< file is one dataset.

   message = ''
   allocate(set(self%nrows))
   set = 0_I4P
   if (self%nrows > 0_I4P) set = self%dataset(1:self%nrows)
   if (index >= 0_I4P .and. self%nrows > 0_I4P) then
      if (all(set == 0_I4P)) then
         do r = 2_I4P, self%nrows
            set(r) = set(r - 1_I4P)
            if (self%block(r) /= self%block(r - 1_I4P)) set(r) = set(r) + 1_I4P
         enddo
      endif
   endif
   n = 0_I4P
   m = -1_I4P
   do r = 1_I4P, self%nrows
      if (index >= 0_I4P .and. set(r) /= index) cycle
      if (m < 0_I4P) m = self%first(r + 1_I4P) - self%first(r)
      if (self%first(r + 1_I4P) - self%first(r) /= m) then
         message = 'matrix: every row needs the same number of values'
         allocate(z(0, 0))
         return
      endif
      n = n + 1_I4P
   enddo
   allocate(z(max(0_I4P, m), n))
   n = 0_I4P
   do r = 1_I4P, self%nrows
      if (index >= 0_I4P .and. set(r) /= index) cycle
      n = n + 1_I4P
      z(:, n) = self%values(self%first(r):self%first(r + 1_I4P) - 1_I4P)
   enddo
   endsubroutine matrix

   pure function column_header(self, set, c) result(name)
   !< Header name of column `c` (from 1) of dataset `set` (from 0), empty if none.
   class(datafile_object), intent(in) :: self !< Data.
   integer(I4P),           intent(in) :: set  !< Dataset.
   integer(I4P),           intent(in) :: c    !< Column.
   character(len=:), allocatable      :: name !< Header name.

   name = ''
   if (set < 0_I4P .or. set >= size(self%headers, kind=I4P)) return
   associate(header => self%headers(set + 1_I4P))
      if (c >= 1_I4P .and. c <= size(header%cells, kind=I4P)) name = header%cells(c)%text
   endassociate
   endfunction column_header

   pure subroutine header_names(self, set, names)
   !< Header names of the columns of dataset `set` (from 0), blank padded; none if no such dataset.
   !<
   !< A subroutine: a function with this deferred length array result, called in an internal procedure, is an internal
   !< compiler error of gfortran 16.
   class(datafile_object),        intent(in)  :: self     !< Data.
   integer(I4P),                  intent(in)  :: set      !< Dataset.
   character(len=:), allocatable, intent(out) :: names(:) !< Names of columns 1, 2, ...
   integer(I4P)                       :: c        !< Column counter.
   integer(I4P)                       :: width    !< Longest name.

   if (set < 0_I4P .or. set >= size(self%headers, kind=I4P)) then
      allocate(character(len=0) :: names(0))
      return
   endif
   associate(header => self%headers(set + 1_I4P))
      width = 0_I4P
      do c = 1_I4P, size(header%cells, kind=I4P)
         width = max(width, len(header%cells(c)%text, kind=I4P))
      enddo
      allocate(character(len=width) :: names(size(header%cells)))
      do c = 1_I4P, size(header%cells, kind=I4P)
         names(c) = header%cells(c)%text
      enddo
   endassociate
   endsubroutine header_names

   pure function missing_name(self, fields, index) result(name)
   !< First column header name of the `fields` that no header of dataset `index` (all if negative) has, empty if none.
   class(datafile_object),  intent(in) :: self      !< Data.
   type(expression_object), intent(in) :: fields(:) !< `using` fields.
   integer(I4P),            intent(in) :: index     !< Dataset, 0-based; negative for all.
   character(len=:), allocatable       :: name      !< Missing name.
   integer(I4P)                        :: f         !< Field counter.
   integer(I4P)                        :: k         !< Name counter.
   integer(I4P)                        :: set       !< Dataset counter.
   logical                             :: found     !< Name found.
   character(len=:), allocatable       :: names(:)  !< Header names of a dataset.

   do f = 1_I4P, size(fields, kind=I4P)
      do k = 1_I4P, fields(f)%name_count()
         name = fields(f)%name_of(k)
         found = .false.
         do set = 0_I4P, size(self%headers, kind=I4P) - 1_I4P
            if (index >= 0_I4P .and. set /= index) cycle
            call self%header_names(set, names)
            if (any(names == name)) then
               found = .true.
               exit
            endif
         enddo
         if (.not. found) return
      enddo
   enddo
   name = ''
   endfunction missing_name

   ! private procedures
   pure function clean(cell) result(text)
   !< `cell` without the blanks around it and its double quotes.
   character(len=*), intent(in)  :: cell  !< Cell text.
   character(len=:), allocatable :: text  !< Clean text.
   integer(I4P)                  :: first !< First character kept.
   integer(I4P)                  :: last  !< Last character kept.

   first = verify(cell, ' '//TAB, kind=I4P)
   last = verify(cell, ' '//TAB, back=.true., kind=I4P)
   if (first == 0_I4P) then
      first = 1_I4P
      last = 0_I4P
   elseif (last > first .and. cell(first:first) == '"' .and. cell(last:last) == '"') then
      first = first + 1_I4P
      last = last - 1_I4P
   endif
   text = cell(first:last)
   endfunction clean

   subroutine read_line(unit, line, eof, iostat)
   !< Read a whole line of any length; `eof` is set on the last one, which may still carry text.
   integer(I4P),                  intent(in)  :: unit   !< File unit.
   character(len=:), allocatable, intent(out) :: line   !< Line.
   logical,                       intent(out) :: eof    !< End of file reached.
   integer(I4P),                  intent(out) :: iostat !< 0, or an I/O error code.
   character(len=512)                         :: buffer !< Read buffer.
   integer(I4P)                               :: nread  !< Characters read.

   line = ''
   eof = .false.
   do
      read(unit, '(A)', advance='no', iostat=iostat, size=nread) buffer
      line = line//buffer(1:nread)
      if (iostat == iostat_eor) then
         iostat = 0_I4P
         exit
      elseif (iostat == iostat_end) then
         iostat = 0_I4P
         eof = .true.
         exit
      elseif (iostat /= 0_I4P) then
         exit
      endif
   enddo
   endsubroutine read_line

   function cell_value(cell) result(v)
   !< Number in a separated `cell`: blanks around it ignored, then double quotes around it; NaN if empty or not a number.
   character(len=*), intent(in) :: cell  !< Cell text.
   real(R8P)                    :: v     !< Value.
   integer(I4P)                 :: first !< First character of the trimmed cell.
   integer(I4P)                 :: last  !< Last character of the trimmed cell.

   first = verify(cell, ' '//TAB, kind=I4P)
   last = verify(cell, ' '//TAB, back=.true., kind=I4P)
   if (first == 0_I4P) then
      v = ieee_value(1.0_R8P, ieee_quiet_nan)
      return
   endif
   if (last > first .and. cell(first:first) == '"' .and. cell(last:last) == '"') then
      first = first + 1_I4P
      last = last - 1_I4P
   endif
   v = to_real(cell(first:last))
   endfunction cell_value

   pure function no_number(token) result(none)
   !< Whether `token` starts with no number, as C `strtod` reads it: neither a decimal nor a hexadecimal one, nor
   !< `nan` or `inf` (which are numbers, undefined); empty included. gnuplot skips such a cell in a plain column.
   character(len=*), intent(in) :: token !< Cell text.
   logical                      :: none  !< No number.
   character(len=3)             :: word  !< First letters, lower case.
   integer(I4P)                 :: body  !< First character after the sign.
   integer(I4P)                 :: k     !< Letter counter.

   none = .true.
   body = 1_I4P
   if (len(token) > 0) then
      if (token(1:1) == '+' .or. token(1:1) == '-') body = 2_I4P
   endif
   if (body > len(token)) return
   word = token(body:min(len(token), body + 2_I4P))
   do k = 1_I4P, 3_I4P
      if (word(k:k) >= 'A' .and. word(k:k) <= 'Z') word(k:k) = achar(iachar(word(k:k)) + 32)
   enddo
   if (word == 'nan' .or. word == 'inf') then
      none = .false.
   elseif (scan(token(body:body), '0123456789') > 0) then
      none = .false.
   elseif (token(body:body) == '.' .and. body < len(token)) then
      none = scan(token(body + 1_I4P:body + 1_I4P), '0123456789') == 0
   endif
   endfunction no_number

   function to_real(token) result(v)
   !< Value of the longest number at the start of `token`, as C `strtod`: `[+-]` then decimal `D[.D][e[+-]D]` or `.D...`,
   !< or hexadecimal `0xH[.H][p[+-]D]`, or `inf` (signed infinities); NaN if there is none (empty, `?`, `NaN`) or it is
   !< out of range.
   character(len=*), intent(in) :: token !< Cell text.
   real(R8P)                    :: v     !< Value.
   integer(I4P)                 :: n     !< Token length.
   integer(I4P)                 :: i     !< Character counter.
   integer(I4P)                 :: last  !< End of the decimal mantissa.
   integer(I4P)                 :: body  !< First character after the sign.
   logical                      :: ok    !< Conversion succeeded.

   v = ieee_value(1.0_R8P, ieee_quiet_nan)
   n = len(token, kind=I4P)
   body = 1_I4P
   if (n > 0_I4P) then
      if (token(1:1) == '+' .or. token(1:1) == '-') body = 2_I4P
   endif
   ! `inf`, `infinity` (any case): strtod's infinities, signed (gnuplot paints them in an image at the palette's ends)
   if (body + 2_I4P <= n) then
      if (index('iI', token(body:body)) > 0 .and. index('nN', token(body + 1_I4P:body + 1_I4P)) > 0 .and. &
          index('fF', token(body + 2_I4P:body + 2_I4P)) > 0) then
         v = ieee_value(1.0_R8P, ieee_positive_inf)
         if (token(1:1) == '-') v = -v
         return
      endif
   endif
   if (body + 2_I4P <= n) then
      if (token(body:body) == '0' .and. (token(body + 1_I4P:body + 1_I4P) == 'x' .or. &
                                         token(body + 1_I4P:body + 1_I4P) == 'X')) then
         if (hexadecimal(token(body + 2_I4P:), v)) then
            if (token(1:1) == '-') v = -v
            return
         endif
      endif
   endif
   ! decimal mantissa: digits, a point, digits; at least one digit
   i = skip_digits(token, body)
   if (i <= n) then
      if (token(i:i) == '.') i = skip_digits(token, i + 1_I4P)
   endif
   last = i - 1_I4P
   if (verify(token(body:last), '.') == 0) return
   ! exponent, only if digits follow it
   if (i < n) then
      if (token(i:i) == 'e' .or. token(i:i) == 'E') then
         i = i + 1_I4P
         if (token(i:i) == '+' .or. token(i:i) == '-') i = i + 1_I4P
         if (i <= n) then
            if (scan(token(i:i), '0123456789') > 0) last = skip_digits(token, i) - 1_I4P
         endif
      endif
   endif
   call real_from_decimal(token(1:last), v, ok)
   if (.not. ok) v = ieee_value(1.0_R8P, ieee_quiet_nan)
   contains
      pure function skip_digits(text, from) result(next)
      !< First position from `from` on that is not a decimal digit.
      character(len=*), intent(in) :: text !< Text.
      integer(I4P),     intent(in) :: from !< Start.
      integer(I4P)                 :: next !< Position after the digits.

      next = from
      do while (next <= len(text))
         if (scan(text(next:next), '0123456789') == 0) exit
         next = next + 1_I4P
      enddo
      endfunction skip_digits
   endfunction to_real

   function hexadecimal(text, v) result(found)
   !< Value of the hexadecimal number at the start of `text` (after `0x`): digits, an optional point and digits, an
   !< optional binary exponent `p[+-]D`; false if no digit follows the `0x`. Out of range is NaN, never an IEEE overflow.
   character(len=*), intent(in)  :: text   !< Text after `0x`.
   real(R8P),        intent(out) :: v      !< Value.
   logical                       :: found  !< A hexadecimal digit was found.
   character(len=*), parameter   :: HEX = '0123456789abcdef'
   integer(I4P)                  :: i      !< Character counter.
   integer(I4P)                  :: d      !< Digit value.
   integer(I4P)                  :: shift  !< Binary exponent of the fraction digits.
   integer(I4P)                  :: p      !< Binary exponent.
   integer(I4P)                  :: ndig   !< Integer digits.
   integer(I4P)                  :: sgn    !< Exponent sign.
   logical                       :: point  !< After the point.

   v = 0.0_R8P
   found = .false.
   shift = 0_I4P
   ndig = 0_I4P
   point = .false.
   i = 1_I4P
   do while (i <= len(text))
      if (text(i:i) == '.' .and. .not. point) then
         point = .true.
      else
         d = index(HEX, lower(text(i:i)), kind=I4P) - 1_I4P
         if (d < 0_I4P) exit
         found = .true.
         ! digits beyond the precision cannot change the value: the integer ones only scale it
         if (v < 2.0_R8P**60) then
            v = 16.0_R8P * v + real(d, R8P)
            if (point) shift = shift - 4_I4P
         elseif (.not. point) then
            ndig = ndig + 1_I4P
         endif
      endif
      i = i + 1_I4P
   enddo
   if (.not. found) return
   shift = shift + 4_I4P * ndig
   ! binary exponent, only if digits follow it
   if (i < len(text)) then
      if (lower(text(i:i)) == 'p') then
         sgn = 1_I4P
         i = i + 1_I4P
         if (text(i:i) == '+' .or. text(i:i) == '-') then
            if (text(i:i) == '-') sgn = -1_I4P
            i = i + 1_I4P
         endif
         p = 0_I4P
         do while (i <= len(text))
            if (scan(text(i:i), '0123456789') == 0) exit
            ! clamped: far beyond any real exponent either way
            p = min(100000_I4P, 10_I4P * p + iachar(text(i:i)) - iachar('0'))
            i = i + 1_I4P
         enddo
         shift = shift + sgn * p
      endif
   endif
   if (v == 0.0_R8P) return
   if (exponent(v) + shift > maxexponent(v)) then
      v = ieee_value(1.0_R8P, ieee_quiet_nan)
   elseif (exponent(v) + shift < minexponent(v) - digits(v)) then
      v = 0.0_R8P
   else
      v = scale(v, shift)
   endif
   contains
      pure function lower(c) result(l)
      !< Lower case of the letter `c`.
      character(len=1), intent(in) :: c !< Character.
      character(len=1)             :: l !< Lower case.

      l = c
      if (c >= 'A' .and. c <= 'Z') l = achar(iachar(c) + 32)
      endfunction lower
   endfunction hexadecimal

   pure subroutine push_header(list, item)
   !< Append `item` to `list` (an unallocated `list` is empty), through a temporary: see `push`.
   type(header_object), allocatable, intent(inout) :: list(:)  !< List.
   type(header_object),              intent(in)    :: item     !< New item.
   type(header_object), allocatable                :: grown(:) !< List, one more.
   integer(I4P)                                    :: n        !< Items before the push.

   n = 0_I4P
   if (allocated(list)) n = size(list, kind=I4P)
   allocate(grown(n + 1_I4P))
   if (n > 0_I4P) grown(1_I4P:n) = list
   grown(n + 1_I4P) = item
   call move_alloc(grown, list)
   endsubroutine push_header

   pure subroutine push_text(list, item)
   !< Append `item` to `list` (an unallocated `list` is empty), through a temporary: see `push`.
   type(text_object), allocatable, intent(inout) :: list(:)  !< List.
   type(text_object),              intent(in)    :: item     !< New item.
   type(text_object), allocatable                :: grown(:) !< List, one more.
   integer(I4P)                                  :: n        !< Items before the push.

   n = 0_I4P
   if (allocated(list)) n = size(list, kind=I4P)
   allocate(grown(n + 1_I4P))
   if (n > 0_I4P) grown(1_I4P:n) = list
   grown(n + 1_I4P) = item
   call move_alloc(grown, list)
   endsubroutine push_text
endmodule foresight_datafile
