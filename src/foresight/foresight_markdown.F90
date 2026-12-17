!< foresight_markdown: foresight's Markdown written through BARUCH's tree writer (paragraphs and GFM tables).
module foresight_markdown
!< foresight_markdown: foresight's Markdown written through BARUCH's tree writer (paragraphs and GFM tables).
!<
!< `set table ... markdown` and `with table markdown` build their output with a `markdown_builder`: a paragraph (a
!< series title), then a GFM table (a header, one alignment per column, rows of cells), as BARUCH nodes; `markdown`
!< returns the Markdown BARUCH's writer makes of them, as a `character` (the writers append it to a file, print it or
!< store it in a datablock). Titles and cells are **text**: BARUCH escapes them where reading back would change them
!< (szaghi/foresight#8 D1, D2), so `*fast* run` reads back as those characters and `1. coarse` stays a paragraph. The
!< Markdown ends with a blank line: a paragraph appended right after a table would otherwise be read as its row.
!< Internal to the library: `use foresight` does not export it (#8 D7).
use baruch, only : markdown_document, markdown_options, gfm_table_extension, NODE_PARAGRAPH, NODE_TEXT, NODE_CODE, &
                   NODE_HTML_INLINE, NODE_SOFTBREAK, NODE_LINEBREAK, NODE_HTML_BLOCK, NODE_LINK, NODE_IMAGE,      &
                   NODE_GFM_TABLE, NODE_GFM_TABLE_ROW, NODE_GFM_TABLE_CELL, SLOT_GFM_TABLE_COLUMNS,              &
                   SLOT_GFM_ROW_HEADER, SLOT_GFM_CELL_ALIGN, GFM_ALIGN_NONE, GFM_ALIGN_RIGHT, BARUCH_OK
use penf, only : I4P

implicit none
private
public :: markdown_builder
public :: markdown_rows
public :: caption_html

character, parameter :: LF = achar(10) !< Line feed.

type :: markdown_builder
   !< Markdown blocks built as a BARUCH tree, written as a `character`.
   private
   type(markdown_document)   :: doc               !< The blocks.
   type(markdown_options)    :: options           !< CommonMark and GFM tables.
   integer(I4P)              :: table = 0_I4P     !< The open table, 0 if none.
   integer(I4P), allocatable :: align(:)          !< Its columns' alignments.
   logical                   :: ready = .false.   !< Options and kinds set.
   contains
      procedure, pass(self) :: reset       !< Forget the blocks added.
      procedure, pass(self) :: paragraph   !< Add a paragraph of text.
      procedure, pass(self) :: begin_table !< Add a table: its header and the alignment of its columns.
      procedure, pass(self) :: row         !< Add a row to the table.
      procedure, pass(self) :: begin_table_fields !< Add a table, its header as fields joined by a separator.
      procedure, pass(self) :: row_fields  !< Add a row to the table, its cells as fields joined by a separator.
      procedure, pass(self) :: markdown    !< Return the Markdown of the blocks added.
endtype markdown_builder

contains
   subroutine reset(self)
   !< Forget the blocks added: an empty builder (no empty structure constructor: nvfortran 26.9's fort1 fails on them,
   !< szaghi/foresight#3).
   class(markdown_builder), intent(inout) :: self !< Builder.

   call self%doc%destroy()
   self%table = 0_I4P
   if (self%ready) call self%options%register_kinds(self%doc)
   endsubroutine reset

   subroutine paragraph(self, text)
   !< Add a paragraph of text (ends the table, if any).
   class(markdown_builder), intent(inout) :: self !< Builder.
   character(*),            intent(in)    :: text !< Text.
   integer(I4P)                           :: p    !< The paragraph.

   call prepare(self)
   self%table = 0_I4P
   p = self%doc%new_node(NODE_PARAGRAPH)
   call self%doc%append_child(self%doc%root(), p)
   call append_text(self, p, text)
   endsubroutine paragraph

   subroutine begin_table(self, header, right)
   !< Add a table: the header's cells and, for each column, whether it is right-aligned (numbers, `--:`) or not
   !< aligned (`---`).
   class(markdown_builder), intent(inout) :: self      !< Builder.
   character(*),            intent(in)    :: header(:) !< The header's cells.
   logical,                 intent(in)    :: right(:)  !< Right-aligned columns.

   call prepare(self)
   self%table = self%doc%new_node(NODE_GFM_TABLE)
   call self%doc%append_child(self%doc%root(), self%table)
   call self%doc%set_int_slot(self%table, SLOT_GFM_TABLE_COLUMNS, size(header, kind=I4P))
   ! allocated first: ifx 2026.2 -check all does not allocate on assignment from an elemental merge of scalars
   ! ("attempt to assign a scalar to an unallocated allocatable array")
   if (allocated(self%align)) deallocate(self%align)
   allocate(self%align(size(right)))
   self%align = merge(GFM_ALIGN_RIGHT, GFM_ALIGN_NONE, right)
   call add_row(self, header, .true.)
   endsubroutine begin_table

   subroutine row(self, cells)
   !< Add a row to the open table: as many cells as its header (the missing ones empty, the extra ones dropped).
   class(markdown_builder), intent(inout) :: self     !< Builder.
   character(*),            intent(in)    :: cells(:) !< Cells.

   if (self%table == 0_I4P) return
   call add_row(self, cells, .false.)
   endsubroutine row

   subroutine begin_table_fields(self, header, separator, right)
   !< Add a table whose header's cells are `header`'s fields joined by `separator`.
   class(markdown_builder), intent(inout) :: self      !< Builder.
   character(*),            intent(in)    :: header    !< The header's cells, joined.
   character(1),            intent(in)    :: separator !< Their separator.
   logical,                 intent(in)    :: right(:)  !< Right-aligned columns.
   character(:), allocatable              :: cells(:)  !< The cells.

   call split_fields(header, separator, cells)
   call self%begin_table(cells, right)
   endsubroutine begin_table_fields

   subroutine row_fields(self, fields, separator)
   !< Add a row whose cells are `fields` joined by `separator`.
   class(markdown_builder), intent(inout) :: self      !< Builder.
   character(*),            intent(in)    :: fields    !< The cells, joined.
   character(1),            intent(in)    :: separator !< Their separator.
   character(:), allocatable              :: cells(:)  !< The cells.

   call split_fields(fields, separator, cells)
   call self%row(cells)
   endsubroutine row_fields

   function markdown(self) result(md)
   !< Return the Markdown of the blocks added, ending with a blank line ('' if none).
   class(markdown_builder), intent(in) :: self   !< Builder.
   character(:), allocatable           :: md     !< Markdown.
   integer(I4P)                        :: stat   !< Status.

   md = ''
   if (.not. self%ready) return
   call self%options%write_markdown(self%doc, md, stat=stat)
   if (stat /= BARUCH_OK) return
   if (len(md) > 0) md = md//LF
   endfunction markdown

   subroutine markdown_rows(file, rows, iostat, iomsg, content)
   !< The GFM tables of a Markdown file (or of `content`, a datablock's text), read by BARUCH, as data lines: a line
   !< per row (the header row first), its cells' texts joined by a unit separator (`achar(31)`: a cell may hold
   !< blanks), two blank lines between two tables (gnuplot's datasets). The text around the tables is left out. No
   !< table, or a file BARUCH cannot read, is an error naming the file.
   character(*),              intent(in)           :: file    !< File name.
   character(:), allocatable, intent(out)          :: rows    !< Data lines.
   integer(I4P),              intent(out)          :: iostat  !< 0 on success.
   character(:), allocatable, intent(out)          :: iomsg   !< Error message.
   character(*),              intent(in), optional :: content !< The Markdown, instead of the file's.
   type(markdown_document)                         :: doc     !< The source.
   type(markdown_options)                          :: options !< CommonMark and GFM tables.
   character(:), allocatable                       :: errmsg  !< BARUCH's message.
   integer(I4P)                                    :: sweep   !< 1: the length, 2: the bytes.
   integer(I4P)                                    :: n       !< Bytes so far.
   integer(I4P)                                    :: t, r, c !< A table, a row, a cell.
   integer(I4P)                                    :: tables  !< Tables met.
   integer(I4P)                                    :: stat    !< BARUCH's status.

   iostat = 0_I4P
   iomsg = ''
   rows = ''
   if (present(content)) then
      call doc%load(content)
      stat = BARUCH_OK
   else
      call doc%load_file(file, stat=stat, errmsg=errmsg)
   endif
   if (stat /= BARUCH_OK) then
      iostat = 1_I4P
      iomsg = 'cannot read the Markdown file "'//file//'"'
      return
   endif
   call options%register(gfm_table_extension())
   call options%parse(doc)
   ! two passes, the length then the bytes: a table of 10^5 rows is not grown by concatenation
   do sweep = 1_I4P, 2_I4P
      if (sweep == 2_I4P) then
         deallocate(rows)
         allocate(character(n) :: rows)
      endif
      n = 0_I4P
      tables = 0_I4P
      t = doc%first_child(doc%root())
      do while (t /= 0_I4P)
         if (doc%node_kind(t) == NODE_GFM_TABLE) then
            tables = tables + 1_I4P
            if (tables > 1_I4P) call put(achar(10)//achar(10))
            r = doc%first_child(t)
            do while (r /= 0_I4P)
               c = doc%first_child(r)
               do while (c /= 0_I4P)
                  if (c /= doc%first_child(r)) call put(achar(31))
                  call put(cell_text(doc, c))
                  c = doc%next_sibling(c)
               enddo
               call put(achar(10))
               r = doc%next_sibling(r)
            enddo
         endif
         t = doc%next_sibling(t)
      enddo
   enddo
   if (tables == 0_I4P) then
      iostat = 1_I4P
      iomsg = 'no Markdown table in "'//file//'"'
   endif
   contains
      subroutine put(bytes)
      !< Count, or write, bytes.
      character(*), intent(in) :: bytes !< Bytes.

      if (sweep == 2_I4P) rows(n + 1_I4P:n + len(bytes, kind=I4P)) = bytes
      n = n + len(bytes, kind=I4P)
      endsubroutine put
   endsubroutine markdown_rows

   function cell_text(doc, cell) result(text)
   !< The text of a table cell: its text, code and raw HTML in order, emphasis and links read through, a line break a
   !< blank.
   type(markdown_document), intent(in) :: doc  !< Document.
   integer(I4P),            intent(in) :: cell !< Cell.
   character(:), allocatable           :: text !< Its text.
   integer(I4P)                        :: n    !< A node inside it.

   text = ''
   n = doc%first_child(cell)
   do while (n /= 0_I4P)
      select case (doc%node_kind(n))
      case (NODE_TEXT, NODE_CODE, NODE_HTML_INLINE)
         text = text//doc%literal(n)
      case (NODE_SOFTBREAK, NODE_LINEBREAK)
         text = text//' '
      endselect
      if (doc%first_child(n) /= 0_I4P) then
         n = doc%first_child(n)
         cycle
      endif
      do while (n /= cell)
         if (doc%next_sibling(n) /= 0_I4P) exit
         n = doc%parent(n)
      enddo
      if (n == cell) exit
      n = doc%next_sibling(n)
   enddo
   endfunction cell_text

   function caption_html(text) result(html)
   !< A caption's Markdown rendered as an HTML fragment by BARUCH (CommonMark, no extension), safe in a page: raw HTML
   !< (inline or a block) is shown as its text, escaped, and a link or image whose destination is `javascript:`,
   !< `vbscript:` or `data:` keeps its text but loses the destination ('' for an empty caption).
   character(*), intent(in)  :: text !< Caption, Markdown.
   character(:), allocatable :: html !< HTML fragment.
   type(markdown_document)   :: doc     !< The caption.
   type(markdown_options)    :: options !< CommonMark.
   integer(I4P)              :: n       !< A node.
   integer(I4P)              :: t       !< A text node replacing raw HTML.
   integer(I4P)              :: p       !< A paragraph replacing an HTML block.
   integer(I4P)              :: last    !< The highest node handle before the repairs.
   character(:), allocatable :: dest    !< A destination, lower case and left-trimmed.

   html = ''
   if (len_trim(text) == 0) return
   call doc%load(text)
   call options%parse(doc)
   last = doc%last_node()
   do n = 1_I4P, last
      if (.not. doc%is_node(n)) cycle
      select case (doc%node_kind(n))
      case (NODE_HTML_INLINE)
         t = doc%new_node(NODE_TEXT)
         call doc%set_literal(t, doc%literal(n))
         call doc%insert_before(n, t)
         call doc%unlink(n)
      case (NODE_HTML_BLOCK)
         p = doc%new_node(NODE_PARAGRAPH)
         t = doc%new_node(NODE_TEXT)
         call doc%set_literal(t, trim_newlines(doc%literal(n)))
         call doc%append_child(p, t)
         call doc%insert_before(n, p)
         call doc%unlink(n)
      case (NODE_LINK, NODE_IMAGE)
         dest = lower(adjustl(doc%destination(n)))
         if (index(dest, 'javascript:') == 1 .or. index(dest, 'vbscript:') == 1 .or. index(dest, 'data:') == 1) &
            call doc%set_destination(n, '')
      endselect
   enddo
   call options%render_html(doc, html)
   contains
      pure function lower(s) result(l)
      !< `s` in lower case (ASCII).
      character(*), intent(in) :: s !< Text.
      character(len(s))        :: l !< Lower case.
      integer(I4P)             :: k !< Character.

      l = s
      do k = 1_I4P, len(s, kind=I4P)
         if (s(k:k) >= 'A' .and. s(k:k) <= 'Z') l(k:k) = achar(iachar(s(k:k)) + 32)
      enddo
      endfunction lower

      pure function trim_newlines(s) result(r)
      !< `s` without its trailing line feeds.
      character(*), intent(in)  :: s !< Text.
      character(:), allocatable :: r !< Trimmed.
      integer(I4P)              :: k !< Last kept character.

      k = len(s, kind=I4P)
      do while (k > 0_I4P)
         if (s(k:k) /= achar(10)) exit
         k = k - 1_I4P
      enddo
      r = s(1:k)
      endfunction trim_newlines
   endfunction caption_html

   ! private
   subroutine prepare(self)
   !< Register the GFM table extension and its kinds, once.
   class(markdown_builder), intent(inout) :: self !< Builder.

   if (self%ready) return
   call self%options%register(gfm_table_extension())
   call self%options%register_kinds(self%doc)
   self%ready = .true.
   endsubroutine prepare

   subroutine add_row(self, cells, header)
   !< Add a row of cells to the open table, one per column.
   class(markdown_builder), intent(inout) :: self     !< Builder.
   character(*),            intent(in)    :: cells(:) !< Cells.
   logical,                 intent(in)    :: header   !< The header row.
   integer(I4P)                           :: r, c     !< The row, a cell.
   integer(I4P)                           :: k        !< Column.

   r = self%doc%new_node(NODE_GFM_TABLE_ROW)
   call self%doc%append_child(self%table, r)
   call self%doc%set_int_slot(r, SLOT_GFM_ROW_HEADER, merge(1_I4P, 0_I4P, header))
   do k = 1_I4P, size(self%align, kind=I4P)
      c = self%doc%new_node(NODE_GFM_TABLE_CELL)
      call self%doc%append_child(r, c)
      call self%doc%set_int_slot(c, SLOT_GFM_CELL_ALIGN, self%align(k))
      if (k <= size(cells, kind=I4P)) call append_text(self, c, trim(adjustl(cells(k))))
   enddo
   endsubroutine add_row

   pure subroutine split_fields(fields, separator, cells)
   !< Fields joined by a separator, as an array of cells (trimmed when added).
   character(*),              intent(in)  :: fields    !< Fields.
   character(1),              intent(in)  :: separator !< Their separator.
   character(:), allocatable, intent(out) :: cells(:)  !< Cells.
   integer(I4P)                           :: n, w      !< Cells, the widest.
   integer(I4P)                           :: from, c   !< First character of a field, a character.
   integer(I4P)                           :: k         !< Cell counter.

   ! two passes, the count and width then the cells: no character array grown (nvfortran 26.9, szaghi/foresight#3)
   n = 0_I4P
   w = 0_I4P
   from = 1_I4P
   do c = 1_I4P, len(fields, kind=I4P) + 1_I4P
      if (c <= len(fields, kind=I4P)) then
         if (fields(c:c) /= separator) cycle
      endif
      n = n + 1_I4P
      w = max(w, c - from)
      from = c + 1_I4P
   enddo
   allocate(character(len=w) :: cells(n))
   k = 0_I4P
   from = 1_I4P
   do c = 1_I4P, len(fields, kind=I4P) + 1_I4P
      if (c <= len(fields, kind=I4P)) then
         if (fields(c:c) /= separator) cycle
      endif
      k = k + 1_I4P
      cells(k) = fields(from:c - 1_I4P)
      from = c + 1_I4P
   enddo
   endsubroutine split_fields

   subroutine append_text(self, parent, text)
   !< Append a text node to a block or cell, nothing for an empty text.
   class(markdown_builder), intent(inout) :: self   !< Builder.
   integer(I4P),            intent(in)    :: parent !< Block or cell.
   character(*),            intent(in)    :: text   !< Text.
   integer(I4P)                           :: t      !< The text node.

   if (len(text) == 0) return
   t = self%doc%new_node(NODE_TEXT)
   call self%doc%set_literal(t, text)
   call self%doc%append_child(parent, t)
   endsubroutine append_text
endmodule foresight_markdown
