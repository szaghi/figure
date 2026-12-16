!< foresight_mesh_source, the fields of a simulation as data of a script's `plot`.
module foresight_mesh_source
!< foresight_mesh_source, the fields of a simulation as data of a script's `plot`.
!<
!< `plot 'FILE' mesh [step S] ghosts N [null AXES] field F [slice AXIS P | line (X,Y,Z) to (X,Y,Z)] [contour LEVELS]
!< [points N]` (a foresight extension): the checkpoint FILE belongs to (foresight_mesh_xh5f) becomes rows of numbers, which
!< the rest of the item reads as any data, `using`, `with` and the other options included:
!<
!< - a slice: x, y and the value of each point, a block of rows per row of points (blank lines between them, as gnuplot's
!<   grids); by default `using 1:2:3 with image`. In a 2D run it is the default, and needs no `slice`;
!< - a line: x, y, z, the distance from its start and the value; by default `using 4:5 with lines`;
!< - contours of a slice: x, y and the level along each line, a block per line; by default `using 1:2 with lines`.
!<
!< `ghosts` takes a number of layers, or one per axis, `(3,3,0)`; `null` the axes the run does not vary along, `z`, `yz` or
!< `none`; `field` a string, a string variable or a word: a field or an expression of them (foresight_mesh_fields), which
!< may use the script's variables and functions; `contour` the levels, `(0.5, 1, 1.5)`, or about how many, a number.
!< Positions are expressions. With `step` FILE is a run, what the names of its files start with (`out/wedge`), and S an
!< iteration or `last`, its newest complete checkpoint. An item of an empty file name goes on with the file, the ghosts
!< and the null axes before.
use, intrinsic :: ieee_arithmetic, only : ieee_is_finite, ieee_is_nan, ieee_quiet_nan, ieee_value
use foresight_contour, only : contour_object, LEVELS_AUTO, LEVELS_DISCRETE
use foresight_expression, only : expression_host, symbols_object, value_object
use foresight_format, only : int_str
use foresight_mesh, only : mesh_object
use foresight_mesh_fields, only : field_expression, paint_plane, sample_line
use foresight_mesh_slice, only : mesh_line, mesh_plane, plane_contours
use foresight_mesh_xh5f, only : find_step, STEP_LAST, xh5f_object
use foresight_tokens, only : token_object, TOKEN_COMMA, TOKEN_STRING
use penf, only : I4P, I8P, R8P

implicit none
private
public :: mesh_item

integer(I4P), parameter :: MOST_PLANE   = 16384_I4P !< Most points of a plane along an axis: its rows are counted in
                                                     !< 32 bits.
integer(I4P), parameter :: SHOW_SLICE   = 1_I4P !< The item is a slice.
integer(I4P), parameter :: SHOW_LINE    = 2_I4P !< The item is a line.
integer(I4P), parameter :: SHOW_CONTOUR = 3_I4P !< The item is the contours of a slice.

type :: mesh_item
   !< An item of `plot` on a mesh: what it asks for, then its rows.
   character(len=:), allocatable :: file                  !< Checkpoint.
   logical                       :: has_step = .false.    !< `step`: `file` is a run.
   integer(I8P)                  :: step = STEP_LAST      !< Iteration, STEP_LAST for the newest.
   character(len=:), allocatable :: field                 !< Field or expression.
   integer(I4P)                  :: ghosts(2,3) = 0_I4P   !< Ghost layers.
   logical                       :: has_ghosts = .false.  !< They are given.
   logical                       :: null_axis(3) = .false. !< Axes the run does not vary along.
   logical                       :: has_null = .false.    !< They are given.
   integer(I4P)                  :: show = SHOW_SLICE     !< SHOW_SLICE, SHOW_LINE, SHOW_CONTOUR.
   integer(I4P)                  :: normal = 0_I4P        !< Axis normal to the slice, 0 if not given.
   real(R8P)                     :: position = 0.0_R8P    !< Position along it.
   real(R8P)                     :: ends(3,2) = 0.0_R8P   !< Ends of the line.
   integer(I4P)                  :: points = 0_I4P        !< Points along an axis or the line, 0 if not given.
   type(contour_object)          :: contour               !< Levels.
   real(R8P), allocatable        :: rows(:,:)             !< Numbers (column, row); a row of NaN alone ends a block.
   integer(I4P)                  :: block = 0_I4P         !< Rows of each block, 0 where the rows of NaN tell.
   real(R8P)                     :: time = 0.0_R8P        !< Time of the checkpoint, NaN if unknown.
   integer(I8P)                  :: iteration = -1_I8P    !< Iteration, -1 if unknown.
   logical                       :: one_sided = .false.   !< A derivative was one-sided for want of ghosts.
   type(xh5f_object)             :: checkpoint            !< Its files.
   contains
      procedure, pass(self) :: parse          !< Read the options.
      procedure, pass(self) :: read           !< Read the checkpoint and make the rows.
      procedure, pass(self) :: default_using  !< `using` of the item without one.
      procedure, pass(self) :: default_style  !< Its style without one.
      procedure, pass(self) :: value_column   !< Column of the values.
      procedure, pass(self) :: has_values     !< Whether it holds values, not levels.
endtype mesh_item

contains
   recursive subroutine parse(self, tokens, i, symbols, host, iostat, iomsg)
   !< Read the options of the item, the token `i` the word `mesh`; `i` is then the first token that is none of them.
   class(mesh_item),              intent(inout) :: self      !< Item, its file set.
   type(token_object),            intent(in)    :: tokens(:) !< Tokens of the command.
   integer(I4P),                  intent(inout) :: i         !< Current token.
   type(symbols_object),          intent(inout) :: symbols   !< Variables and functions.
   class(expression_host),        intent(inout) :: host      !< Interpreter.
   integer(I4P),                  intent(out)   :: iostat    !< 0 on success.
   character(len=:), allocatable, intent(out)   :: iomsg     !< Error message.
   character(len=:), allocatable                :: word      !< Option.
   character(len=:), allocatable                :: value     !< Its value.
   real(R8P), allocatable                       :: v(:)      !< Numbers.
   logical                                      :: listed    !< They are in parentheses.
   logical                                      :: found     !< A string variable.
   integer(I4P)                                 :: n         !< Tokens.
   integer(I4P)                                 :: a, k      !< Counters.

   iostat = 0_I4P
   iomsg = ''
   self%field = ''
   self%show = SHOW_SLICE
   self%normal = 0_I4P
   self%points = 0_I4P
   self%has_step = .false.
   n = size(tokens, kind=I4P)
   i = i + 1_I4P
   do while (i <= n)
      if (tokens(i)%kind == TOKEN_COMMA .or. tokens(i)%kind == TOKEN_STRING) exit
      word = tokens(i)%text
      select case (word)
      case ('step', 'ghosts', 'null', 'field', 'slice', 'line', 'contour', 'points')
      case default
         exit
      endselect
      if (i == n) then
         call fail('mesh: '//word//' needs a value', iostat, iomsg)
         return
      endif
      if (tokens(i + 1_I4P)%kind == TOKEN_COMMA) then
         call fail('mesh: '//word//' needs a value', iostat, iomsg)
         return
      endif
      i = i + 1_I4P
      value = tokens(i)%text
      select case (word)
      case ('step')
         self%has_step = .true.
         self%step = STEP_LAST
         if (value /= 'last') then
            call numbers(value, v, listed, symbols, host, iostat, iomsg)
            if (iostat /= 0_I4P) return
            if (size(v) /= 1 .or. v(1) < 0.0_R8P .or. v(1) > 1.0e15_R8P .or. abs(v(1) - anint(v(1))) > 0.0_R8P) then
               call fail('mesh: step takes an iteration or last, not '//value, iostat, iomsg)
               return
            endif
            self%step = nint(v(1), I8P)
         endif
      case ('ghosts')
         call numbers(value, v, listed, symbols, host, iostat, iomsg)
         if (iostat /= 0_I4P) return
         if (.not. (size(v) == 1 .or. size(v) == 3)) then
            call fail('mesh: ghosts takes the layers of every axis, or those of x, y and z: ghosts (3,3,0)', iostat, iomsg)
            return
         endif
         if (any(v < 0.0_R8P) .or. any(v > 1000.0_R8P) .or. any(abs(v - anint(v)) > 0.0_R8P)) then
            call fail('mesh: ghosts '//value//': a number of layers is expected', iostat, iomsg)
            return
         endif
         do a = 1_I4P, 3_I4P
            self%ghosts(:, a) = nint(v(min(a, size(v, kind=I4P))), I4P)
         enddo
         self%has_ghosts = .true.
      case ('null')
         self%null_axis = .false.
         if (value /= 'none') then
            if (verify(value, 'xyz') > 0) then
               call fail('mesh: null takes axes, x, yz, or none, not '//value, iostat, iomsg)
               return
            endif
            self%null_axis = [index(value, 'x') > 0, index(value, 'y') > 0, index(value, 'z') > 0]
         endif
         self%has_null = .true.
      case ('field')
         self%field = value
         if (tokens(i)%kind /= TOKEN_STRING) then
            ! a string variable holding the expression, else the word itself
            call symbols%string_of(value, word, found)
            if (found) self%field = word
         endif
      case ('slice')
         self%normal = index('xyz', value, kind=I4P)
         if (len(value) /= 1 .or. self%normal == 0_I4P) then
            call fail('mesh: slice takes an axis, x, y or z, and a position, not '//value, iostat, iomsg)
            return
         endif
         if (i == n) then
            call fail('mesh: slice '//value//' needs a position', iostat, iomsg)
            return
         endif
         i = i + 1_I4P
         call numbers(tokens(i)%text, v, listed, symbols, host, iostat, iomsg)
         if (iostat /= 0_I4P) return
         if (size(v) /= 1) then
            call fail('mesh: slice '//value//' needs one position', iostat, iomsg)
            return
         endif
         self%position = v(1)
      case ('line')
         self%show = SHOW_LINE
         self%ends = 0.0_R8P
         do k = 1_I4P, 2_I4P
            if (k == 2_I4P) then
               i = i + 1_I4P
               if (i < n) then
                  if (tokens(i)%text == 'to') i = i + 1_I4P
               endif
               if (i > n) then
                  call fail('mesh: line needs two points: line (0,0.5) to (1,0.5)', iostat, iomsg)
                  return
               endif
            endif
            call numbers(tokens(i)%text, v, listed, symbols, host, iostat, iomsg)
            if (iostat /= 0_I4P) return
            if (.not. listed .or. size(v) < 2 .or. size(v) > 3) then
               call fail('mesh: line needs two points of two or three coordinates: line (0,0.5) to (1,0.5)', iostat, iomsg)
               return
            endif
            self%ends(1:size(v), k) = v
         enddo
      case ('contour')
         self%show = SHOW_CONTOUR
         call numbers(value, v, listed, symbols, host, iostat, iomsg)
         if (iostat /= 0_I4P) return
         if (listed) then
            self%contour%levels_kind = LEVELS_DISCRETE
            if (allocated(self%contour%list)) deallocate(self%contour%list)
            allocate(self%contour%list(size(v)))
            self%contour%list = v
         else
            if (v(1) < 1.0_R8P .or. v(1) > 1000.0_R8P) then
               call fail('mesh: contour takes levels, contour (0.5, 1), or about how many, contour 8', iostat, iomsg)
               return
            endif
            self%contour%levels_kind = LEVELS_AUTO
            self%contour%levels = nint(v(1), I4P)
         endif
      case ('points')
         call numbers(value, v, listed, symbols, host, iostat, iomsg)
         if (iostat /= 0_I4P) return
         if (size(v) /= 1 .or. v(1) < 1.0_R8P .or. v(1) > 1.0e6_R8P) then
            call fail('mesh: points '//value//': a number of points is expected', iostat, iomsg)
            return
         endif
         self%points = nint(v(1), I4P)
      endselect
      i = i + 1_I4P
   enddo
   if (len_trim(self%field) == 0) call fail('mesh: what to show is missing: field '//"'r'", iostat, iomsg)
   endsubroutine parse

   recursive subroutine read(self, symbols, host, degrees, iostat, iomsg)
   !< Read what the item needs of the checkpoint and make its rows.
   class(mesh_item),              intent(inout) :: self       !< Item.
   type(symbols_object),          intent(in)    :: symbols    !< Variables and functions.
   class(expression_host),        intent(inout) :: host       !< Interpreter.
   logical,                       intent(in)    :: degrees    !< Angles in degrees.
   integer(I4P),                  intent(out)   :: iostat     !< 0 on success.
   character(len=:), allocatable, intent(out)   :: iomsg      !< Error message.
   type(mesh_object)                            :: mesh       !< Mesh.
   type(field_expression)                       :: expression !< Field.
   type(mesh_plane)                             :: plane      !< Slice.
   type(mesh_line)                              :: line       !< Line.
   integer(I4P)                                 :: points     !< Points.
   character(len=:), allocatable                :: file       !< File of the checkpoint found.
   integer(I8P)                                 :: found      !< Its iteration.

   self%iteration = -1_I8P
   if (self%has_step) then
      call find_step(self%file, self%step, file, found, iostat, iomsg)
      if (iostat /= 0_I4P) return
      self%file = file
      self%iteration = found ! known even if the reading fails: a watch then waits for the next one
   endif
   if (self%has_ghosts .and. self%has_null) then
      call self%checkpoint%open(self%file, mesh, self%ghosts, self%null_axis, iostat, iomsg)
   elseif (self%has_ghosts) then
      call self%checkpoint%open(self%file, mesh, self%ghosts, iostat=iostat, iomsg=iomsg)
   else
      call self%checkpoint%open(self%file, mesh, iostat=iostat, iomsg=iomsg)
   endif
   if (iostat /= 0_I4P) return
   self%time = mesh%time
   self%iteration = mesh%iteration
   if (self%has_step) self%iteration = found
   call expression%compile(self%field, mesh, iostat, iomsg, symbols=symbols, degrees=degrees)
   if (iostat /= 0_I4P) then
      iomsg = self%file//': field '//self%field//': '//iomsg
      return
   endif
   points = self%points
   if (self%show == SHOW_LINE) then
      if (points > 0_I4P) then
         call line%plan(mesh, self%ends(:, 1), self%ends(:, 2), points, iostat, iomsg)
      else
         call line%plan(mesh, self%ends(:, 1), self%ends(:, 2), iostat=iostat, iomsg=iomsg)
      endif
      if (iostat == 0_I4P) call self%checkpoint%load(mesh, expression%needs(), line%cut, iostat, iomsg)
      if (iostat == 0_I4P) call sample_line(mesh, expression, line, iostat, iomsg, host)
      if (iostat == 0_I4P) call line_rows(line, self%rows)
      self%block = 0_I4P
   else
      if (points == 0_I4P) points = 2048_I4P
      if (points > MOST_PLANE) then
         call fail('mesh: points: at most '//int_str(int(MOST_PLANE, I8P))//' along an axis of a plane', iostat, iomsg)
         return
      endif
      if (self%normal > 0_I4P) then
         call plane%plan(mesh, self%normal, self%position, points, iostat, iomsg)
      else
         call plane%plan(mesh, points=points, iostat=iostat, iomsg=iomsg)
      endif
      if (iostat == 0_I4P) call self%checkpoint%load(mesh, expression%needs(), plane%cut, iostat, iomsg)
      if (iostat == 0_I4P) call paint_plane(mesh, expression, plane, iostat, iomsg, host)
      if (iostat == 0_I4P) then
         if (self%show == SHOW_CONTOUR) then
            call contour_rows(plane, self%contour, self%rows)
            self%block = 0_I4P
         else
            call plane_rows(plane, self%rows)
            self%block = plane%n(1)
         endif
      endif
   endif
   if (iostat /= 0_I4P) iomsg = self%file//': '//iomsg
   self%one_sided = expression%one_sided
   endsubroutine read

   pure function default_using(self) result(spec)
   !< The `using` of the item without one.
   class(mesh_item), intent(in)  :: self !< Item.
   character(len=:), allocatable :: spec !< Columns.

   select case (self%show)
   case (SHOW_LINE)
      spec = '4:5'
   case (SHOW_CONTOUR)
      spec = '1:2'
   case default
      spec = '1:2:3'
   endselect
   endfunction default_using

   pure function default_style(self) result(style)
   !< The style of the item without one.
   class(mesh_item), intent(in)  :: self  !< Item.
   character(len=:), allocatable :: style !< Style.

   style = 'lines'
   if (self%show == SHOW_SLICE) style = 'image'
   endfunction default_style

   pure function has_values(self) result(yes)
   !< Whether the rows hold values of the field: those of contours hold levels.
   class(mesh_item), intent(in) :: self !< Item.
   logical                      :: yes  !< They do.

   yes = self%show /= SHOW_CONTOUR
   endfunction has_values

   pure function value_column(self) result(column)
   !< The column of the values.
   class(mesh_item), intent(in) :: self   !< Item.
   integer(I4P)                 :: column !< Column.

   column = merge(5_I4P, 3_I4P, self%show == SHOW_LINE)
   endfunction value_column

   pure subroutine plane_rows(plane, rows)
   !< The points of a slice: x, y, value.
   type(mesh_plane),       intent(in)  :: plane     !< Slice.
   real(R8P), allocatable, intent(out) :: rows(:,:) !< Rows.
   real(R8P), allocatable              :: x(:), y(:) !< Coordinates.
   integer(I4P)                        :: i, j, r   !< Counters.

   x = plane%x(1_I4P)
   y = plane%x(2_I4P)
   allocate(rows(3, size(x) * size(y)))
   r = 0_I4P
   do j = 1_I4P, size(y, kind=I4P)
      do i = 1_I4P, size(x, kind=I4P)
         r = r + 1_I4P
         rows(1, r) = x(i)
         rows(2, r) = y(j)
         rows(3, r) = plane%values(i, j)
      enddo
   enddo
   endsubroutine plane_rows

   pure subroutine line_rows(line, rows)
   !< The points of a line: x, y, z, distance, value.
   type(mesh_line),        intent(in)  :: line      !< Line.
   real(R8P), allocatable, intent(out) :: rows(:,:) !< Rows.
   integer(I4P)                        :: r         !< Counter.

   allocate(rows(5, line%n))
   do r = 1_I4P, line%n
      rows(1:3, r) = line%p(:, r)
      rows(4, r) = line%s(r)
      rows(5, r) = line%values(r)
   enddo
   endsubroutine line_rows

   subroutine contour_rows(plane, settings, rows)
   !< The contour lines of a slice: x, y, level, a row of NaN after each line.
   type(mesh_plane),       intent(in)  :: plane     !< Slice.
   type(contour_object),   intent(in)  :: settings  !< Levels.
   real(R8P), allocatable, intent(out) :: rows(:,:) !< Rows.
   real(R8P), allocatable              :: cx(:), cy(:), cz(:) !< Lines.
   integer(I4P)                        :: r         !< Counter.

   call plane_contours(plane, settings, cx, cy, cz)
   allocate(rows(3, size(cx)))
   do r = 1_I4P, size(cx, kind=I4P)
      rows(1, r) = cx(r)
      rows(2, r) = cy(r)
      rows(3, r) = cz(r)
      if (ieee_is_nan(cx(r))) rows(:, r) = ieee_value(1.0_R8P, ieee_quiet_nan)
   enddo
   endsubroutine contour_rows

   recursive subroutine numbers(text, v, listed, symbols, host, iostat, iomsg)
   !< The numbers of `text`: one expression, or a list of them in parentheses (`listed`), separated by commas.
   character(len=*),              intent(in)    :: text    !< Text.
   real(R8P), allocatable,        intent(out)   :: v(:)    !< Numbers.
   logical,                       intent(out)   :: listed  !< A list.
   type(symbols_object),          intent(inout) :: symbols !< Variables and functions.
   class(expression_host),        intent(inout) :: host    !< Interpreter.
   integer(I4P),                  intent(out)   :: iostat  !< 0 on success.
   character(len=:), allocatable, intent(out)   :: iomsg   !< Error message.
   type(value_object)                           :: typed   !< A value.
   integer(I4P)                                 :: first(1000), last(1000) !< Parts of the text.
   integer(I4P)                                 :: level   !< Parentheses open.
   integer(I4P)                                 :: n       !< Parts.
   integer(I4P)                                 :: i, k    !< Counters.

   iostat = 0_I4P
   iomsg = ''
   listed = .false.
   if (len(text) > 1) listed = text(1:1) == '(' .and. text(len(text):) == ')'
   n = 1_I4P
   first(1) = 1_I4P
   last(1) = len(text, kind=I4P)
   level = 0_I4P
   if (listed) then
      ! a list only if its first parenthesis closes at its end: (a)*(b) is an expression
      do i = 1_I4P, len(text, kind=I4P)
         if (text(i:i) == '(') level = level + 1_I4P
         if (text(i:i) == ')') level = level - 1_I4P
         if (level == 0_I4P .and. i < len(text)) listed = .false.
      enddo
   endif
   if (listed) then
      first(1) = 2_I4P
      level = 0_I4P
      do i = 2_I4P, len(text, kind=I4P) - 1_I4P
         if (text(i:i) == '(') level = level + 1_I4P
         if (text(i:i) == ')') level = level - 1_I4P
         if (text(i:i) /= ',' .or. level > 0_I4P .or. n == size(first)) cycle
         last(n) = i - 1_I4P
         n = n + 1_I4P
         first(n) = i + 1_I4P
      enddo
      last(n) = len(text, kind=I4P) - 1_I4P
   endif
   allocate(v(n))
   v = 0.0_R8P
   do k = 1_I4P, n
      call symbols%evaluate_constant(text(first(k):last(k)), typed, iostat, iomsg, host=host)
      if (iostat /= 0_I4P) then
         iomsg = 'mesh: '//iomsg
         return
      endif
      if (typed%is_string) then
         call fail('mesh: a number is expected, not '//text(first(k):last(k)), iostat, iomsg)
         return
      endif
      v(k) = typed%r
      if (typed%is_int) v(k) = real(typed%i, R8P)
      if (.not. ieee_is_finite(v(k))) then
         call fail('mesh: '//text(first(k):last(k))//' is undefined', iostat, iomsg)
         return
      endif
   enddo
   endsubroutine numbers

   pure subroutine fail(message, iostat, iomsg)
   !< Set an error.
   character(len=*),              intent(in)  :: message !< Message.
   integer(I4P),                  intent(out) :: iostat  !< 1.
   character(len=:), allocatable, intent(out) :: iomsg   !< Message.

   iostat = 1_I4P
   iomsg = message
   endsubroutine fail
endmodule foresight_mesh_source
