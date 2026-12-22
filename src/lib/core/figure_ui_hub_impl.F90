!< figure_ui_hub_impl, the procedures of figure_ui_hub.
submodule (figure_ui_hub) figure_ui_hub_impl
!< figure_ui_hub_impl, the procedures of figure_ui_hub.
!< A submodule, so that a use of the module reads its interfaces only (szaghi/figure#18: nvfortran reads
!< every module a module uses, its private uses too).
use figure_cimgui_enums, only : ImGuiSortDirection_Descending, ImGuiTableBgTarget_CellBg, ImGuiTableBgTarget_RowBg1, &
                                ImGuiTableFlags_Hideable, ImGuiTableFlags_Sortable
use figure_ui_atlas, only : atlas_baked, atlas_find_glyph_no_fallback, atlas_rect, RECT_INVALID, UNICODE_INVALID, &
                            UNICODE_MAX
use figure_ui_font, only : text_char_from_utf8
use figure_ui_render, only : ui_color_u32, ui_color_vec_u32
use figure_ui_settings, only : ui_settings_clear, ui_settings_load_string, ui_settings_save_string
use figure_ui_style, only : style_color_index
use figure_ui_table, only : ui_table_get_sort_specs, ui_table_set_column_enabled, ui_table_get_hovered_column
use figure_ui_table_core, only : ui_table_set_bg_color
use figure_ui_widgets_text, only : ui_input_text_multiline_resizable, ui_input_text_reload_keep_selection

implicit none

integer(int64), parameter :: FNV_OFFSET = 1469598103934665603_int64 !< The hub's offset basis (FNV-1a's standard one,
                                                                     !< 14695981039346656037, less its last digit).
integer(int64), parameter :: M32 = 4294967295_int64                   !< The low 32 bits.

contains
   ! the list clipper

   module function ui_fig_clipper_step(ctx, clip, first, last, item_height) result(more)
   !< `fig_clipper_step`: the next rows to draw, `first` to `last` from 1 (`Step`), true while there are some (false:
   !< the clipper ended); `item_height` the height of a row with its spacing once known (0 before).
   type(ui_context),      intent(inout) :: ctx         !< Context.
   type(ui_list_clipper), intent(inout) :: clip        !< Clipper.
   integer(int32),        intent(inout) :: first       !< First row (unchanged at the end).
   integer(int32),        intent(inout) :: last        !< Last row (unchanged at the end).
   real(real64),          intent(out)   :: item_height !< Row height [pixels] (0: not known yet).
   logical                              :: more        !< Draw first..last.

   more = ui_clipper_step(clip, ctx)
   item_height = 0.0_real64
   if (clip%items_height > 0.0_c_float) item_height = real(clip%items_height, real64)
   if (.not. more) return
   first = clip%display_start + 1_int32
   last = clip%display_end
   endfunction ui_fig_clipper_step

   module subroutine ui_fig_clipper_end(ctx, clip)
   !< `fig_clipper_delete`: a clipper left before its end ended (`End`); nothing once ended.
   type(ui_context),      intent(inout) :: ctx  !< Context.
   type(ui_list_clipper), intent(inout) :: clip !< Clipper.

   if (clip%items_count >= 0_int32) call ui_clipper_end(clip, ctx)
   endsubroutine ui_fig_clipper_end

   ! tables

   module function ui_fig_table_sort(ctx, column, descending, changed) result(code)
   !< `fig_table_sort`: the current table's first sort key (its column from 1, 0 none; descending), whether the order is
   !< new on this frame (the specs' dirty flag, cleared). Codes: 0 done, 1 no table, 2 not sortable, 5 the columns not
   !< all declared while the layout is not locked.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(out)   :: column     !< Column, from 1 (0: no order).
   logical,          intent(out)   :: descending !< Descending.
   logical,          intent(out)   :: changed    !< A new order on this frame.
   integer(int32)                  :: code       !< Code.
   integer(int32)                  :: t          !< Table.

   column = 0_int32
   descending = .false.
   changed = .false.
   code = 1_int32
   t = ui_current_table(ctx)
   if (t == 0_int32) return
   code = 2_int32
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_Sortable) == 0_int32) return
   code = 5_int32
   associate(tb => ctx%tables(t))
   if (.not. tb%is_layout_locked .and. tb%decl_columns_count > 0_int32 .and. &
       tb%decl_columns_count < tb%columns_count) return
   endassociate
   code = 2_int32
   t = ui_table_get_sort_specs(ctx) ! locks the layout when the headers row did not
   if (t == 0_int32) return
   code = 0_int32
   associate(tb => ctx%tables(t))
   if (tb%specs_count > 0_int32) then
      column = tb%spec_column(0) + 1_int32
      descending = tb%spec_direction(0) == ImGuiSortDirection_Descending
   endif
   changed = tb%specs_dirty
   tb%specs_dirty = .false.
   endassociate
   endfunction ui_fig_table_sort

   module function ui_fig_table_row_color(ctx, rgba, column) result(code)
   !< `fig_table_row_color`: a colour behind the current row (`column` 0: `RowBg1`, over the alternating background) or
   !< behind a cell of it (from 1: `CellBg`), packed as `GetColorU32(ImVec4)`. Codes: 0 done, 1 no table, 3 a column out
   !< of range, 4 no row begun.
   type(ui_context), intent(inout) :: ctx     !< Context.
   real(real64),     intent(in)    :: rgba(4) !< Colour, RGBA in [0, 1].
   integer(int32),   intent(in)    :: column  !< 0 the row, else the cell's column.
   integer(int32)                  :: code    !< Code.
   integer(int32)                  :: t       !< Table.
   integer(c_int32_t)              :: c       !< Packed colour.
   real(c_float)                   :: c4(4)   !< The colour in single precision.

   code = 1_int32
   t = ui_current_table(ctx)
   if (t == 0_int32) return
   code = 3_int32
   if (column < 0_int32 .or. column > ctx%tables(t)%columns_count) return
   code = 4_int32
   if (ctx%tables(t)%current_row < 0_int32 .or. .not. ctx%tables(t)%is_inside_row) return
   code = 0_int32
   c4 = real(rgba, c_float)
   c = ui_color_vec_u32(ctx, c4)
   if (column == 0_int32) then
      call ui_table_set_bg_color(ctx, int(ImGuiTableBgTarget_RowBg1, int32), c, -1_int32)
   else
      call ui_table_set_bg_color(ctx, int(ImGuiTableBgTarget_CellBg, int32), c, column - 1_int32)
   endif
   endfunction ui_fig_table_row_color

   module function ui_fig_table_column_enabled(ctx, column, enabled) result(code)
   !< `fig_table_column_enabled`: a column (from 1) shown or hidden from the next frame. Codes: 0 done, 1 no table, 2
   !< not hideable, 3 a column out of range.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: column  !< Column.
   logical,          intent(in)    :: enabled !< Shown.
   integer(int32)                  :: code    !< Code.
   integer(int32)                  :: t       !< Table.

   code = 1_int32
   t = ui_current_table(ctx)
   if (t == 0_int32) return
   code = 2_int32
   if (iand(ctx%tables(t)%flags, ImGuiTableFlags_Hideable) == 0_int32) return
   code = 3_int32
   if (column < 1_int32 .or. column > ctx%tables(t)%columns_count) return
   code = 0_int32
   call ui_table_set_column_enabled(ctx, column - 1_int32, enabled)
   endfunction ui_fig_table_column_enabled

   module function ui_fig_table_hovered_column(ctx, column) result(code)
   !< `fig_table_hovered_column`: the column of the current table under the pointer, from 1 (0: none, the space right
   !< of the last column included). Codes: 0 done, 1 no table.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(out)   :: column !< Column.
   integer(int32)                  :: code   !< Code.
   integer(int32)                  :: t, h   !< Table, hovered column.

   column = 0_int32
   code = 1_int32
   t = ui_current_table(ctx)
   if (t == 0_int32) return
   code = 0_int32
   h = ui_table_get_hovered_column(ctx)
   if (h >= 0_int32 .and. h < ctx%tables(t)%columns_count) column = h + 1_int32
   endfunction ui_fig_table_hovered_column

   ! the item drawn last

   module function ui_fig_last_item(ctx) result(s)
   !< `fig_last_item`: the status of the item drawn last, the queries in the hub's order (a double click counted over
   !< the item: `IsMouseDoubleClicked(b) && IsItemHovered()`), its rectangle as its minimum and its size.
   type(ui_context), intent(inout) :: ctx !< Context.
   type(ui_fig_item_status)        :: s   !< Status.
   integer(int32)                  :: b   !< Button.

   s%hovered = ui_is_item_hovered(ctx)
   s%active = ui_is_item_active(ctx)
   s%focused = ui_is_item_focused(ctx)
   s%visible = ui_is_item_visible(ctx)
   s%activated = ui_is_item_activated(ctx)
   s%edited = ui_is_item_edited(ctx)
   s%deactivated = ui_is_item_deactivated(ctx)
   s%deactivated_after_edit = ui_is_item_deactivated_after_edit(ctx)
   s%toggled_open = ui_is_item_toggled_open(ctx)
   do b = 0_int32, 2_int32
      s%clicked(b + 1_int32) = ui_is_item_clicked(ctx, b)
      s%double_clicked(b + 1_int32) = .false.
      if (ui_is_mouse_double_clicked(ctx, b)) s%double_clicked(b + 1_int32) = ui_is_item_hovered(ctx)
   enddo
   s%rect(1) = real(ctx%last_item_rect(1), c_double)
   s%rect(2) = real(ctx%last_item_rect(2), c_double)
   s%rect(3) = real(ctx%last_item_rect(3) - ctx%last_item_rect(1), c_double)
   s%rect(4) = real(ctx%last_item_rect(4) - ctx%last_item_rect(2), c_double)
   endfunction ui_fig_last_item

   module subroutine ui_fig_mark_last_item_edited(ctx)
   !< `fig_mark_last_item_edited`: the item drawn last marked edited (`MarkItemEdited`), nothing without one.
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%last_item_id /= 0_int32) call ui_mark_item_edited(ctx, ctx%last_item_id)
   endsubroutine ui_fig_mark_last_item_edited

   ! the multi-line text field

   module function ui_fig_input_text_multiline(ctx, label, text, gen, shown, width, height, flags) result(edited)
   !< `fig_widget_input_text_multiline`: a multi-line field over `text` (grown as it grows); when the text was set since
   !< the field was drawn last (`gen` /= `shown`) and the field is being edited, its state reloads the text keeping the
   !< selection and the undo history (`ReloadUserBufAndKeepSelection`); `shown` then `gen`. True when edited.
   type(ui_context),              intent(inout) :: ctx    !< Context.
   character(len=*),              intent(in)    :: label  !< Label.
   character(len=:), allocatable, intent(inout) :: text   !< Text.
   integer(int32),                intent(in)    :: gen    !< The text's generation (counts the sets).
   integer(int32),                intent(inout) :: shown  !< The generation the field showed last.
   real(real64),                  intent(in)    :: width  !< Width [pixels] (0: the default).
   real(real64),                  intent(in)    :: height !< Height [pixels] (0: the default).
   integer(int32),                intent(in)    :: flags  !< ImGuiInputTextFlags.
   logical                                      :: edited !< Edited this frame.
   integer(int32)                               :: id     !< The field's ID.
   integer(int32)                               :: n      !< The label's bytes up to a NUL (C's string).

   n = c_length(label)
   if (.not. allocated(text)) allocate(character(len=0) :: text)
   if (gen /= shown) then
      id = ui_get_id(ctx, label(1:n))
      if (ctx%active_id == id) call ui_input_text_reload_keep_selection(ctx, id)
      shown = gen
   endif
   edited = ui_input_text_multiline_resizable(ctx, label(1:n), text, real(width, c_float), real(height, c_float), flags)
   endfunction ui_fig_input_text_multiline

   ! the tests' queries

   module subroutine ui_fig_popup_rect(ctx, rect, found)
   !< `fig_popup_rect`: the rectangle of the innermost open popup (the window at the top of the open popups) as drawn in
   !< the last frame; `found` false (`rect` untouched) when none is open or it has no window yet.
   type(ui_context), intent(in)    :: ctx     !< Context.
   real(c_float),    intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,          intent(out)   :: found   !< A popup is open.
   integer(int32)                  :: w       !< Its window.

   found = .false.
   if (ctx%n_open_popups <= 0_int32) return
   w = ctx%open_popups(ctx%n_open_popups)%window
   found = w > 0_int32
   if (found) call window_rect(ctx%windows(w), rect)
   endsubroutine ui_fig_popup_rect

   module subroutine ui_fig_window_rect(ctx, name, rect, found)
   !< `fig_window_rect`: the rectangle of the window `name` (as passed to Begin) as drawn in the last frame; `found`
   !< false (`rect` untouched) when there is none.
   type(ui_context), intent(in)    :: ctx     !< Context.
   character(len=*), intent(in)    :: name    !< Window name.
   real(c_float),    intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,          intent(out)   :: found   !< The window exists.
   integer(int32)                  :: w       !< The window.

   w = ui_find_window_by_name(ctx, name(1:c_length(name)))
   found = w > 0_int32
   if (found) call window_rect(ctx%windows(w), rect)
   endsubroutine ui_fig_window_rect

   module function ui_fig_drawn_extent(ctx, color, rect, found) result(status)
   !< `fig_drawn_extent`: the extent of the vertices of the style colour `color` (Dear ImGui's name), packed as
   !< `GetColorU32(idx)`, in the current window's list so far; `found` false (`rect` untouched) when none is.
   !< `UI_FIG_ERR_STATE` outside a window, `UI_FIG_ERR_ARGUMENT` for an unknown colour.
   type(ui_context), intent(in)    :: ctx     !< Context.
   character(len=*), intent(in)    :: color   !< Colour name.
   real(c_float),    intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,          intent(out)   :: found   !< Something was drawn in it.
   integer(int32)                  :: status  !< Status.
   integer(int32)                  :: idx, k  !< Colour, vertex.
   integer(c_int32_t)              :: c       !< Packed colour.

   found = .false.
   status = UI_FIG_ERR_STATE
   if (ctx%current_window <= 0_int32) return
   status = UI_FIG_ERR_ARGUMENT
   if (len_trim(color) /= len(color)) return ! the names are compared whole, as C++'s std::string (no blank padding)
   idx = style_color_index(color(1:c_length(color)))
   if (c_length(color) /= len(color)) idx = -1_int32 ! a NUL inside: no name
   if (idx < 0_int32) return
   status = UI_FIG_OK
   c = ui_color_u32(ctx, int(idx, c_int))
   associate(dl => ctx%windows(ctx%windows(ctx%current_window)%dl_window)%draw_list%dl)
   do k = 1_int32, dl%nvtx
      if (dl%vtx(k)%col /= c) cycle
      if (.not. found) then
         rect = [dl%vtx(k)%x, dl%vtx(k)%y, dl%vtx(k)%x, dl%vtx(k)%y]
         found = .true.
      endif
      rect(1) = min(rect(1), dl%vtx(k)%x)
      rect(2) = min(rect(2), dl%vtx(k)%y)
      rect(3) = max(rect(3), dl%vtx(k)%x)
      rect(4) = max(rect(4), dl%vtx(k)%y)
   enddo
   endassociate
   endfunction ui_fig_drawn_extent

   module function ui_fig_test_glyph(ctx, font, text, source, source_len, pixels, width, height, checksum) result(status)
   !< `fig_test_glyph`: the glyph of `text` (one UTF-8 character of the Basic Multilingual Plane) in the font `font` at
   !< the current font size, rasterized if it was not: the name of the source that gives it (`source_len` 0 when none
   !< has it), its advance and height, the pixels of its bitmap whose coverage is not 0 and the coverage's FNV-1a hash
   !< (64 bits, row by row). `UI_FIG_ERR_ARGUMENT` for not one such character or a font that does not exist.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: font       !< Font (B's handle).
   character(len=*), intent(in)    :: text       !< One character, UTF-8.
   character(len=*), intent(out)   :: source     !< The source font's name (its first `len(source)` bytes).
   integer(int32),   intent(out)   :: source_len !< Its length [bytes] (0: no source has the glyph).
   integer(int64),   intent(out)   :: pixels     !< Pixels of the bitmap that are not empty.
   real(real64),     intent(out)   :: width      !< Advance [pixels].
   real(real64),     intent(out)   :: height     !< Height of the bitmap [pixels].
   integer(int64),   intent(out)   :: checksum   !< FNV-1a of the bitmap's coverage values.
   integer(int32)                  :: status     !< Status.
   integer(int32)                  :: c, used    !< Code point, bytes it takes.
   integer(int32)                  :: bk, g      !< Baked size, glyph.
   integer(int32)                  :: x, y, w, h !< The glyph's rectangle in the texture [pixels].
   integer(int32)                  :: i, j, p    !< Pixel, its alpha byte (from 1).
   integer(int64)                  :: hash, a    !< Hash, coverage.
   logical                         :: ok         !< The rectangle exists.

   source = ''
   source_len = 0_int32
   pixels = 0_int64
   width = 0.0_real64
   height = 0.0_real64
   checksum = 0_int64
   status = UI_FIG_ERR_ARGUMENT
   if (font < 1_int32 .or. font > ctx%atlas%nfont) return
   c = 0_int32
   used = 0_int32
   if (len(text) > 0) used = text_char_from_utf8(text, 1_int32, len(text, kind=int32), c)
   if (used <= 0_int32 .or. used /= len(text, kind=int32) .or. c == UNICODE_INVALID .or. c > UNICODE_MAX) return
   status = UI_FIG_OK
   bk = atlas_baked(ctx%atlas, font, ctx%font_size)
   if (bk <= 0_int32) return
   g = atlas_find_glyph_no_fallback(ctx%atlas, bk, c)
   if (g <= 0_int32) return ! no source has it: the fallback glyph is drawn
   associate(at => ctx%atlas, bf => ctx%atlas%baked(bk))
   if (bf%g_src(g) < at%font(font)%nsrc) then
      source_len = min(len_trim(at%src(at%font(font)%src(bf%g_src(g) + 1_int32))%cfg%name), len(source))
      source = at%src(at%font(font)%src(bf%g_src(g) + 1_int32))%cfg%name(1:source_len)
   endif
   width = real(bf%g_adv(g), real64)
   height = real(bf%g_box(4, g) - bf%g_box(2, g), real64)
   if (.not. bf%g_visible(g) .or. bf%g_pack(g) == RECT_INVALID .or. bf%g_pack(g) < 0_int32) return
   call atlas_rect(at, bf%g_pack(g), x, y, w, h, ok)
   if (.not. ok .or. at%tex_cur <= 0_int32) return
   if (.not. allocated(at%tex(at%tex_cur)%pixels)) return
   hash = FNV_OFFSET
   do j = y, y + h - 1_int32
      do i = x, x + w - 1_int32
         p = (j * at%tex_w + i) * at%bpp + at%bpp ! the alpha byte: the only one (alpha), the fourth (RGBA)
         a = iand(int(at%tex(at%tex_cur)%pixels(p), int64), 255_int64)
         if (a /= 0_int64) pixels = pixels + 1_int64
         hash = fnv_step(hash, a)
      enddo
   enddo
   checksum = hash
   endassociate
   endfunction ui_fig_test_glyph

   ! layouts

   module function ui_fig_save_layout(ctx, path, comment) result(status)
   !< `fig_save_layout`: the settings (FIGURE's INI, `ui_settings_save_string`) written to `path` after the lines of
   !< `comment` (separated by `new_line('a')`; a line ends at a NUL, as C's `%s`), each led by `'; '`.
   !< `UI_FIG_ERR_ARGUMENT` without a path, `UI_FIG_ERR_FAILED` if it cannot be written.
   type(ui_context), intent(inout) :: ctx     !< Context.
   character(len=*), intent(in)    :: path    !< File.
   character(len=*), intent(in)    :: comment !< Lines kept with it ('' none).
   integer(int32)                  :: status  !< Status.
   character(len=:), allocatable   :: ini     !< The settings.
   integer(int32)                  :: u, ios  !< Unit, status.
   integer(int32)                  :: s, e, z !< A line's first byte, its end (excluded), a NUL in it.
   integer(int32)                  :: fios    !< Status of the flush.

   status = UI_FIG_ERR_ARGUMENT
   if (len(path) == 0) return
   call ui_settings_save_string(ctx, ini)
   status = UI_FIG_ERR_FAILED
   open(newunit=u, file=path, access='stream', form='unformatted', status='replace', action='write', iostat=ios)
   if (ios /= 0_int32) return
   s = 1_int32
   do while (s <= len(comment, kind=int32))
      e = index(comment(s:), new_line('a'), kind=int32)
      if (e == 0_int32) then
         e = len(comment, kind=int32) + 1_int32
      else
         e = s + e - 1_int32
      endif
      z = index(comment(s:e - 1_int32), achar(0), kind=int32)
      if (z > 0_int32) then
         write(u, iostat=ios) '; ', comment(s:s + z - 2_int32), new_line('a')
      else
         write(u, iostat=ios) '; ', comment(s:e - 1_int32), new_line('a')
      endif
      if (ios /= 0_int32) exit
      s = e + 1_int32
   enddo
   if (ios == 0_int32) write(u, iostat=ios) ini
   flush(u, iostat=fios) ! nvfortran: a close that cannot write its bytes frees its buffer twice (#21)
   if (ios == 0_int32) ios = fios
   close(u)
   if (ios == 0_int32) status = UI_FIG_OK
   endfunction ui_fig_save_layout

   module function ui_fig_load_layout(path, text) result(status)
   !< `fig_load_layout`: the text of `path`, kept for `ui_fig_apply_layout` between two frames, if it holds a layout's
   !< section (`[window.` or `[dock.`, FIGURE's INI). `UI_FIG_ERR_ARGUMENT` without a path or without such a section,
   !< `UI_FIG_ERR_FAILED` if it cannot be read; `text` unallocated then.
   character(len=*),              intent(in)  :: path   !< File.
   character(len=:), allocatable, intent(out) :: text   !< The layout's text.
   integer(int32)                             :: status !< Status.
   integer(int32)                             :: u, ios !< Unit, status.
   integer(int64)                             :: n      !< Bytes.

   status = UI_FIG_ERR_ARGUMENT
   if (len(path) == 0) return
   status = UI_FIG_ERR_FAILED
   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0_int32) return
   inquire(unit=u, size=n)
   if (n < 0_int64) n = 0_int64
   allocate(character(len=n) :: text)
   if (n > 0_int64) read(u, iostat=ios) text
   close(u)
   if (ios /= 0_int32) then
      deallocate(text)
      return
   endif
   status = UI_FIG_OK
   if (index(text, '[window.') > 0 .or. index(text, '[dock.') > 0) return
   status = UI_FIG_ERR_ARGUMENT
   deallocate(text)
   endfunction ui_fig_load_layout

   module subroutine ui_fig_apply_layout(ctx, text)
   !< The hub's `apply_layout`, between two frames: the settings in effect cleared (`ui_settings_clear`,
   !< `ClearIniSettings`), then `text`'s read and applied to the windows that exist (`ui_settings_load_string`,
   !< `LoadIniSettingsFromMemory`; a text it refuses leaves the settings cleared, as Dear ImGui's).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: text !< The layout's text.
   integer(int32)                  :: st   !< Status (not reported).

   call ui_settings_clear(ctx)
   call ui_settings_load_string(ctx, text, st)
   endsubroutine ui_fig_apply_layout

   ! helpers

   pure function c_length(s) result(n)
   !< The length of `s` as a C string made of it (`std::string(p, n).c_str()`): up to its first NUL.
   character(len=*), intent(in) :: s !< Text.
   integer(int32)               :: n !< Its bytes before a NUL.

   n = index(s, achar(0), kind=int32) - 1_int32
   if (n < 0_int32) n = len(s, kind=int32)
   endfunction c_length

   pure function fnv_step(hash, byte) result(next)
   !< One step of FNV-1a over 64 bits: `(hash xor byte) * 1099511628211` modulo 2**64, as C's unsigned arithmetic, the
   !< product made of 32-bit halves (no signed overflow): the prime is 2**40 + 435, its halves 256 and 435.
   integer(int64), intent(in) :: hash   !< Hash so far (its 64 bits).
   integer(int64), intent(in) :: byte   !< The next byte, 0 to 255.
   integer(int64)             :: next   !< The hash after it.
   integer(int64)             :: lo, hi !< The halves of `hash xor byte`.
   integer(int64)             :: t0, t1 !< The product's low half with its carry, its high half.

   lo = iand(ieor(hash, byte), M32)
   hi = iand(ishft(ieor(hash, byte), -32), M32)
   t0 = lo * 435_int64
   t1 = lo * 256_int64 + hi * 435_int64 + ishft(t0, -32)
   next = ior(ishft(iand(t1, M32), 32), iand(t0, M32))
   endfunction fnv_step

   pure subroutine window_rect(win, rect)
   !< A window's rectangle: its position, its position plus its size.
   type(ui_window), intent(in)  :: win     !< Window.
   real(c_float),   intent(out) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].

   rect(1) = win%pos(1)
   rect(2) = win%pos(2)
   rect(3) = win%pos(1) + win%size(1)
   rect(4) = win%pos(2) + win%size(2)
   endsubroutine window_rect
endsubmodule figure_ui_hub_impl
