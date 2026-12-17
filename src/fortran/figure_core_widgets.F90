!< figure_core_widgets, the core's list clipper, table queries, FIGURE's own widgets and the last item's status.
module figure_core_widgets
!< figure_core_widgets, the core's list clipper, table queries, FIGURE's own widgets and the last item's status.
!<
!< szaghi/figure#15 G3 H9, implementation B (the same names and interface as implementation A,
!< v0.9.0's src/paths/imgui/core/figure_core_widgets.F90), over the Fortran core and the seam's context (figure_core_state's
!< `cs_ctx`): the native layer's entries A calls are figure_ui_hub's, figure_ui_nav's and figure_ui_widgets_figure's
!< `ui_fig_*` (the core's README, "The hub's own logic"), with the native entries' statuses and messages (the calling
!< thread's last error, figure_hub_error; a chord's by figure_hub_leaves' `hub_parse_chord`):
!<
!< - the list clipper (`core_clipper` holds a `ui_list_clipper`: `core_clipper_begin`, `core_clipper_include`,
!<   `core_clipper_step` with 1-based rows and the measured row height, `core_clipper_end` ending it when left early);
!< - the current table's sort order, a row's or a cell's background, a column shown or hidden, the column under the
!<   pointer, with the native layer's codes;
!< - key chords routed by name and scope (`core_shortcut`, `core_set_next_item_shortcut`);
!< - FIGURE's widgets: `core_drag_range` (of `S32`, `S64`, `Float`, `Double` values: the ends and bounds read through
!<   their addresses as A passes them), `core_list_box`, `core_tool_button`, the aligned groups (`core_align_end`
!<   asking one more frame, the hub's `hub_frames_at_least`, when a group's width changed), the text fields
!<   (`core_input_text` over the caller's NUL-terminated buffer, `core_input_text_multiline_owned` over a
!<   `core_text_owned`, the text copied to and from the field's resizable text: a work text of the module, reallocated
!<   only when the text's length changes);
!< - the item drawn last, the clipboard and the samplers' callbacks around a user image.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_float, c_int, c_int64_t, &
                                        c_null_char, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_cimgui_enums, only : ImGuiDataType_Double, ImGuiDataType_Float, ImGuiDataType_S32, ImGuiDataType_S64
use figure_core_state, only : core_b_missing, cs_ctx
use figure_hub_error, only : hub_last_error_set
use figure_hub_leaves, only : hub_parse_chord
use figure_hub_state, only : hub_frames_at_least
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_STATE, FIG_OK
use figure_ui_clipper, only : ui_list_clipper, ui_clipper_begin, ui_clipper_include_item
use figure_ui_hub, only : ui_fig_clipper_end, ui_fig_clipper_step, ui_fig_input_text_multiline, ui_fig_item_status,      &
                          ui_fig_last_item, ui_fig_mark_last_item_edited, ui_fig_table_column_enabled,                &
                          ui_fig_table_hovered_column, ui_fig_table_row_color, ui_fig_table_sort
use figure_ui_nav, only : ui_fig_set_next_item_shortcut, ui_fig_shortcut
use figure_ui_render, only : ui_fig_texture_sampling
use figure_ui_widgets_figure, only : ui_fig_align_begin, ui_fig_align_end, ui_fig_align_next, ui_fig_drag_range, &
                                     ui_fig_list_box, ui_fig_tool_button
use figure_ui_widgets_text, only : ui_get_clipboard_text, ui_input_text, ui_input_text_with_hint, ui_set_clipboard_text

implicit none
private
public :: core_clipper, core_clipper_begin, core_clipper_include, core_clipper_step, core_clipper_end
public :: core_clipper_active
public :: core_table_sort, core_table_row_color, core_table_column_enabled, core_table_hovered_column
public :: core_shortcut, core_set_next_item_shortcut
public :: core_drag_range, core_list_box, core_tool_button, core_align_begin, core_align_end, core_align_next
public :: core_input_text, core_input_text_multiline_owned, core_text_owned
public :: core_item_status, core_last_item, core_mark_last_item_edited
public :: core_set_clipboard, core_get_clipboard, core_image_sampling

type :: core_clipper
   !< A list clipper (`ImGuiListClipper`: B's `ui_list_clipper`, between its begin and its end).
   type(ui_list_clipper), private :: c                !< The clipper.
   logical,               private :: begun = .false.  !< Begun and not freed.
endtype core_clipper

type, bind(C) :: core_item_status
   !< The status of the item drawn last (native/figure_native.h's `fig_item_status`): 1 or 0 each.
   integer(c_int) :: hovered = 0_c_int                !< IsItemHovered.
   integer(c_int) :: active = 0_c_int                 !< IsItemActive.
   integer(c_int) :: focused = 0_c_int                !< IsItemFocused.
   integer(c_int) :: visible = 0_c_int                !< IsItemVisible.
   integer(c_int) :: activated = 0_c_int              !< IsItemActivated.
   integer(c_int) :: edited = 0_c_int                 !< IsItemEdited.
   integer(c_int) :: deactivated = 0_c_int            !< IsItemDeactivated.
   integer(c_int) :: deactivated_after_edit = 0_c_int !< IsItemDeactivatedAfterEdit.
   integer(c_int) :: toggled_open = 0_c_int           !< IsItemToggledOpen.
   integer(c_int) :: clicked(3) = 0_c_int             !< IsItemClicked, per button (left, right, middle).
   integer(c_int) :: double_clicked(3) = 0_c_int      !< Double-clicked over the item, per button.
   real(c_double) :: rect(4) = 0.0_c_double           !< x, y, width, height [pixels].
endtype core_item_status

type :: core_text_owned
   !< A multi-line field's text, owned by the caller (the hub's `text_buffer_t`): `bytes(1:len)` and a NUL, in `bytes`
   !< whose whole size is the capacity the field is given, so that it edits in place and asks its resize callback for
   !< more (grown ×1.5, not by the byte); `gen` counts the caller's sets, `shown` is the `gen` the field drew last (a
   !< field being edited reloads a text set since). Unallocated `bytes`: an empty text (one NUL at the first draw).
   character(kind=c_char), allocatable :: bytes(:)           !< The text, NUL-terminated; its size the capacity.
   integer(int64)                      :: len = 0_int64      !< The text's length [bytes].
   integer(int64)                      :: gen = 0_int64      !< Sets so far.
   integer(int64)                      :: shown = 0_int64    !< `gen` when the field drew last.
endtype core_text_owned

character(len=:), allocatable, save :: work !< A field's text (`core_input_text`'s buffer, the owned field's text).

contains
   ! the list clipper

   recursive subroutine core_clipper_begin(clip, count, item_height)
   !< Clipping of `count` rows begun (`ImGuiListClipper::Begin`), a clipper left before its end ended first;
   !< `item_height` [pixels] the height of a row with its spacing (<= 0: measured on the first row).
   type(core_clipper), intent(inout) :: clip        !< Clipper.
   integer(c_int),     intent(in)    :: count       !< Rows.
   real(real64),       intent(in)    :: item_height !< Row height.
   type(ui_list_clipper)             :: fresh       !< A new clipper.

   call core_clipper_end(clip)
   clip%c = fresh
   clip%begun = .true.
   call ui_clipper_begin(clip%c, cs_ctx, int(count, int32), real(item_height, c_float))
   endsubroutine core_clipper_begin

   recursive subroutine core_clipper_include(clip, index)
   !< Row `index` (from 0) drawn whether in view or not (`IncludeItemByIndex`); nothing without a clipper begun.
   type(core_clipper), intent(inout) :: clip  !< Clipper.
   integer(c_int),     intent(in)    :: index !< Row, from 0.

   if (clip%begun) call ui_clipper_include_item(clip%c, int(index, int32))
   endsubroutine core_clipper_include

   recursive function core_clipper_step(clip, first, last, item_height) result(more)
   !< The next rows to draw, `first` to `last` (from 1): true while there are some (`Step`); `item_height` the
   !< height of a row with its spacing once known (0 before). False without a clipper begun.
   type(core_clipper), intent(inout) :: clip        !< Clipper.
   integer(c_int),     intent(out)   :: first       !< First row.
   integer(c_int),     intent(out)   :: last        !< Last row.
   real(real64),       intent(out)   :: item_height !< Row height [pixels] (0: not known yet).
   logical                           :: more        !< Draw first..last.

   more = .false.
   first = 1_c_int
   last = 0_c_int
   item_height = 0.0_real64
   if (.not. clip%begun) return
   more = ui_fig_clipper_step(cs_ctx, clip%c, first, last, item_height)
   endfunction core_clipper_step

   recursive subroutine core_clipper_end(clip)
   !< The clipper freed, ended first when left before its end; nothing without one.
   type(core_clipper), intent(inout) :: clip !< Clipper.

   if (clip%begun .and. allocated(cs_ctx)) call ui_fig_clipper_end(cs_ctx, clip%c)
   clip%begun = .false.
   endsubroutine core_clipper_end

   function core_clipper_active(clip) result(yes)
   !< A clipper is begun and not freed.
   type(core_clipper), intent(in) :: clip !< Clipper.
   logical                        :: yes  !< Begun.

   yes = clip%begun
   endfunction core_clipper_active

   ! tables

   recursive function core_table_sort(column, descending, changed) result(code)
   !< The current table's sort order: its first key's column (from 1; 0 none) and direction, and whether it is new on
   !< this frame (the dirty flag, cleared). Codes: 0 done, 1 no table, 2 not sortable, 5 columns not all declared.
   integer(c_int), intent(out) :: column     !< Column, from 1 (0: no order).
   logical,        intent(out) :: descending !< Descending.
   logical,        intent(out) :: changed    !< A new order on this frame.
   integer(c_int)              :: code       !< Code.

   column = 0_c_int
   descending = .false.
   changed = .false.
   code = 1_c_int
   if (.not. allocated(cs_ctx)) return
   code = int(ui_fig_table_sort(cs_ctx, column, descending, changed), c_int)
   endfunction core_table_sort

   recursive function core_table_row_color(rgba, column) result(code)
   !< A colour behind the current row (`column` 0: `TableSetBgColor` of `RowBg1`) or a cell of it (from 1: `CellBg`).
   !< Codes: 0 done, 1 no table, 3 a column out of range, 4 no row begun.
   real(real64),   intent(in) :: rgba(4) !< Colour, RGBA in [0, 1].
   integer(c_int), intent(in) :: column  !< 0 the row, else the cell's column.
   integer(c_int)             :: code    !< Code.

   code = 1_c_int
   if (.not. allocated(cs_ctx)) return
   code = int(ui_fig_table_row_color(cs_ctx, rgba, int(column, int32)), c_int)
   endfunction core_table_row_color

   recursive function core_table_column_enabled(column, enabled) result(code)
   !< A column (from 1) of the current table shown or hidden from the next frame (`TableSetColumnEnabled`). Codes: 0
   !< done, 1 no table, 2 not hideable, 3 a column out of range.
   integer(c_int), intent(in) :: column  !< Column.
   logical,        intent(in) :: enabled !< Shown.
   integer(c_int)             :: code    !< Code.

   code = 1_c_int
   if (.not. allocated(cs_ctx)) return
   code = int(ui_fig_table_column_enabled(cs_ctx, int(column, int32), enabled), c_int)
   endfunction core_table_column_enabled

   recursive function core_table_hovered_column(column) result(code)
   !< The column of the current table under the pointer (`TableGetHoveredColumn`), from 1 (0 none). Codes: 0 done, 1
   !< no table.
   integer(c_int), intent(out) :: column !< Column.
   integer(c_int)              :: code   !< Code.

   column = 0_c_int
   code = 1_c_int
   if (.not. allocated(cs_ctx)) return
   code = int(ui_fig_table_hovered_column(cs_ctx, column), c_int)
   endfunction core_table_hovered_column

   ! key chords

   recursive function core_shortcut(keys, scope, repeat, pressed) result(status)
   !< The chord `keys` (FIGURE's names, `'ctrl+s'`) routed in `scope` (`'focused'`, `'global'`, `'item'` or
   !< `'always'`): `pressed` on the frame it fires; `FIG_ERR_ARGUMENT` for an unknown key or scope.
   character(len=*), intent(in)  :: keys    !< Chord.
   character(len=*), intent(in)  :: scope   !< Scope.
   logical,          intent(in)  :: repeat  !< Fire again while held.
   logical,          intent(out) :: pressed !< Fired this frame.
   integer(c_int)                :: status  !< Status.
   integer(c_int)                :: chord   !< The chord read.

   pressed = .false.
   status = hub_parse_chord(keys, 'ig_shortcut', chord)
   if (status /= FIG_OK) return
   if (scope /= 'focused' .and. scope /= 'global' .and. scope /= 'item' .and. scope /= 'always') then
      status = FIG_ERR_ARGUMENT
      call hub_last_error_set('ig_shortcut: unknown scope "' // scope // '" (''focused'', ''global'', ''item'' or ''always'')')
      return
   endif
   pressed = ui_fig_shortcut(cs_ctx, keys, scope, repeat)
   endfunction core_shortcut

   recursive function core_set_next_item_shortcut(keys, scope) result(status)
   !< The next item owns the chord `keys` in `scope` (`'focused'` or `'global'`; `SetNextItemShortcut` with its
   !< tooltip); `FIG_ERR_ARGUMENT` for an unknown key or scope.
   character(len=*), intent(in) :: keys   !< Chord.
   character(len=*), intent(in) :: scope  !< Scope.
   integer(c_int)               :: status !< Status.
   integer(c_int)               :: chord  !< The chord read.

   status = hub_parse_chord(keys, 'ig_set_next_item_shortcut', chord)
   if (status /= FIG_OK) return
   if (scope /= 'focused' .and. scope /= 'global') then
      status = FIG_ERR_ARGUMENT
      call hub_last_error_set('ig_set_next_item_shortcut: unknown scope "' // scope // '" (''focused'' or ''global'')')
      return
   endif
   call ui_fig_set_next_item_shortcut(cs_ctx, keys, scope)
   endfunction core_set_next_item_shortcut

   ! FIGURE's widgets

   recursive function core_drag_range(label, data_type, lo, hi, speed, vmin, vmax, format, flags) result(changed)
   !< Two drags side by side for the ends of a range, then the label (`DragFloatRange2` for any data type): each end
   !< bounded by the other and by the outer bound; true when either changed. B: `S32`, `S64`, `Float`, `Double`.
   character(len=*), intent(in) :: label     !< Label (also the ID).
   integer(c_int),   intent(in) :: data_type !< ImGuiDataType of the four values.
   type(c_ptr),      intent(in) :: lo        !< Lower end.
   type(c_ptr),      intent(in) :: hi        !< Upper end.
   real(c_float),    intent(in) :: speed     !< Change per pixel dragged.
   type(c_ptr),      intent(in) :: vmin      !< Lower bound of the lower end.
   type(c_ptr),      intent(in) :: vmax      !< Upper bound of the upper end.
   type(c_ptr),      intent(in) :: format    !< printf format (NUL-terminated), or null: Dear ImGui's default.
   integer(c_int),   intent(in) :: flags     !< ImGuiSliderFlags.
   logical                      :: changed   !< Changed this frame.
   integer(int32),  pointer     :: i_lo, i_hi, i_min, i_max !< `S32` values.
   integer(int64),  pointer     :: l_lo, l_hi, l_min, l_max !< `S64` values.
   real(real32),    pointer     :: f_lo, f_hi, f_min, f_max !< `Float` values.
   real(real64),    pointer     :: d_lo, d_hi, d_min, d_max !< `Double` values.
   integer(int32)               :: nf        !< The format's length (-1: none).

   nf = format_length(format)
   select case (data_type)
   case (ImGuiDataType_S32)
      call c_f_pointer(lo, i_lo)
      call c_f_pointer(hi, i_hi)
      call c_f_pointer(vmin, i_min)
      call c_f_pointer(vmax, i_max)
      if (nf >= 0_int32) then
         changed = ui_fig_drag_range(cs_ctx, label, i_lo, i_hi, speed, i_min, i_max, format_text(format, nf), flags)
      else
         changed = ui_fig_drag_range(cs_ctx, label, i_lo, i_hi, speed, i_min, i_max, flags=flags)
      endif
   case (ImGuiDataType_S64)
      call c_f_pointer(lo, l_lo)
      call c_f_pointer(hi, l_hi)
      call c_f_pointer(vmin, l_min)
      call c_f_pointer(vmax, l_max)
      if (nf >= 0_int32) then
         changed = ui_fig_drag_range(cs_ctx, label, l_lo, l_hi, speed, l_min, l_max, format_text(format, nf), flags)
      else
         changed = ui_fig_drag_range(cs_ctx, label, l_lo, l_hi, speed, l_min, l_max, flags=flags)
      endif
   case (ImGuiDataType_Float)
      call c_f_pointer(lo, f_lo)
      call c_f_pointer(hi, f_hi)
      call c_f_pointer(vmin, f_min)
      call c_f_pointer(vmax, f_max)
      if (nf >= 0_int32) then
         changed = ui_fig_drag_range(cs_ctx, label, f_lo, f_hi, speed, f_min, f_max, format_text(format, nf), flags)
      else
         changed = ui_fig_drag_range(cs_ctx, label, f_lo, f_hi, speed, f_min, f_max, flags=flags)
      endif
   case (ImGuiDataType_Double)
      call c_f_pointer(lo, d_lo)
      call c_f_pointer(hi, d_hi)
      call c_f_pointer(vmin, d_min)
      call c_f_pointer(vmax, d_max)
      if (nf >= 0_int32) then
         changed = ui_fig_drag_range(cs_ctx, label, d_lo, d_hi, speed, d_min, d_max, format_text(format, nf), flags)
      else
         changed = ui_fig_drag_range(cs_ctx, label, d_lo, d_hi, speed, d_min, d_max, flags=flags)
      endif
   case default
      call core_b_missing('core_drag_range (a data type other than S32, S64, Float, Double)')
      changed = .false.
   endselect
   endfunction core_drag_range

   recursive function core_list_box(label, current, items, height) result(changed)
   !< A list box of `items` (blank-padded: trailing blanks not shown) with a height in pixels (0: up to 7 items; < 0
   !< the height left less it), its rows clipped, `current` (from 0; another value: none) always drawn; true on the
   !< frame an item is picked (`current` then).
   character(len=*), intent(in)    :: label    !< Label (also the ID).
   integer(c_int),   intent(inout) :: current  !< The chosen item, from 0.
   character(len=*), intent(in)    :: items(:) !< Items.
   real(real64),     intent(in)    :: height   !< Height [pixels].
   logical                         :: changed  !< Picked this frame.

   changed = ui_fig_list_box(cs_ctx, label, current, items, height)
   endfunction core_list_box

   recursive function core_tool_button(label, icon, width, height, selected, accent) result(clicked)
   !< FIGURE's workspace button: `icon` above the label (its text before `##`; all of it the ID), framed and tinted in
   !< `accent` when `selected` (`accent(4) < 0`: the style's `CheckMark`); `width`, `height` <= 0 the defaults. True on
   !< the frame it is clicked.
   character(len=*), intent(in) :: label     !< Label.
   character(len=*), intent(in) :: icon      !< Icon (UTF-8).
   real(real64),     intent(in) :: width     !< Width [pixels].
   real(real64),     intent(in) :: height    !< Height [pixels].
   logical,          intent(in) :: selected  !< Selected.
   real(real64),     intent(in) :: accent(4) !< Accent, RGB and a fourth value (< 0: the style's).
   logical                      :: clicked   !< Clicked this frame.

   clicked = ui_fig_tool_button(cs_ctx, label, icon, width, height, selected, accent)
   endfunction core_tool_button

   recursive function core_align_begin(id, where) result(status)
   !< An aligned group begun: moved right by the space left on the line less its width on the previous frame (`where`
   !< 1 half of it, 2 all of it, 0 not moved), kept in the window's storage under `id`; `FIG_ERR_STATE` outside a frame.
   character(len=*), intent(in) :: id     !< Name of the group, unique in its window.
   integer(c_int),   intent(in) :: where  !< 1 centre, 2 right, 0 not moved.
   integer(c_int)               :: status !< Status.

   status = FIG_OK
   if (allocated(cs_ctx)) then
      if (ui_fig_align_begin(cs_ctx, id, int(where, int32))) return
   endif
   status = FIG_ERR_STATE
   call hub_last_error_set('no frame open')
   endfunction core_align_begin

   recursive subroutine core_align_end()
   !< The aligned group begun last ended, its width kept (one more frame asked when it changed).
   logical :: redraw !< One more frame wanted.

   if (.not. allocated(cs_ctx)) return
   call ui_fig_align_end(cs_ctx, redraw)
   if (redraw) call hub_frames_at_least(1_int32)
   endsubroutine core_align_end

   recursive subroutine core_align_next(width, where)
   !< The next item, `width` pixels wide, centred (`where` 1) or right-aligned (2) in the space left on the line.
   real(real64),   intent(in) :: width !< Its width [pixels].
   integer(c_int), intent(in) :: where !< 1 centre, 2 right.

   if (.not. allocated(cs_ctx)) return
   if (.not. cs_ctx%within_frame_scope) return
   call ui_fig_align_next(cs_ctx, width, int(where, int32))
   endsubroutine core_align_next

   recursive function core_input_text(label, hint, buf, flags) result(edited)
   !< A text field over `buf` (NUL-terminated; its size the capacity, NUL included): `InputTextWithHint` when `hint`
   !< is not empty, else `InputText`; true when the user edited it this frame.
   character(len=*),       intent(in)                :: label  !< Label.
   character(len=*),       intent(in)                :: hint   !< Hint shown while empty ('': none).
   character(kind=c_char), intent(inout), contiguous :: buf(:) !< Text, NUL-terminated.
   integer(c_int),         intent(in)                :: flags  !< ImGuiInputTextFlags.
   logical                                           :: edited !< Edited this frame.
   integer(int32)                                    :: n      !< Capacity.

   edited = .false.
   n = size(buf, kind=int32)
   if (.not. allocated(cs_ctx) .or. n < 1_int32) return
   call work_room(n)
   call bytes_to_text(n, buf, work(1:n))
   if (len(hint) > 0) then
      edited = ui_input_text_with_hint(cs_ctx, label, hint, work(1:n), int(flags, int32))
   else
      edited = ui_input_text(cs_ctx, label, work(1:n), int(flags, int32))
   endif
   call text_to_bytes(n, work(1:n), buf)
   endfunction core_input_text

   recursive pure subroutine bytes_to_text(n, b, t)
   !< n bytes copied into a text (`core_input_text`'s copies: explicit-shape and explicit-length dummies, a byte at a
   !< time with no descriptor read again a byte on nvfortran).
   integer(int32),         intent(in)    :: n    !< Bytes.
   character(kind=c_char), intent(in)    :: b(n) !< Bytes.
   character(len=n),       intent(inout) :: t    !< Text.
   integer(int32)                        :: k    !< Byte.

   do k = 1_int32, n
      t(k:k) = b(k)
   enddo
   endsubroutine bytes_to_text

   recursive pure subroutine text_to_bytes(n, t, b)
   !< `bytes_to_text` the other way.
   integer(int32),         intent(in)    :: n    !< Bytes.
   character(len=n),       intent(in)    :: t    !< Text.
   character(kind=c_char), intent(inout) :: b(n) !< Bytes.
   integer(int32)                        :: k    !< Byte.

   do k = 1_int32, n
      b(k) = t(k:k)
   enddo
   endsubroutine text_to_bytes

   recursive function core_input_text_multiline_owned(label, store, width, height, flags) result(edited)
   !< A multi-line text field (`InputTextMultiline`) over `store`, a text its caller owns, grown as the text grows; a
   !< text set since the field was drawn last (`gen` /= `shown`) reloaded while it is edited, its selection and undo
   !< history kept. `width`, `height` [pixels] (0 the defaults). True when the user edited it this frame (`store%len`
   !< then the text's new length). The hub's `fig_widget_input_text_multiline` after its lookup.
   character(len=*),      intent(in)            :: label  !< Label (also the ID; up to a NUL, as a C string).
   type(core_text_owned), intent(inout), target :: store  !< The text.
   real(real64),          intent(in)            :: width  !< Width.
   real(real64),          intent(in)            :: height !< Height.
   integer(c_int),        intent(in)            :: flags  !< ImGuiInputTextFlags.
   logical                                      :: edited !< Edited this frame.
   integer(int32)                               :: gen, shown !< A set since the last draw: 1 and 0.
   integer(int64)                               :: k, n, have !< Byte, length, capacity.
   character(kind=c_char), allocatable          :: room(:)    !< The bytes, grown.

   if (.not. allocated(store%bytes)) then ! the hub's text_buffer_t: one NUL, no text
      allocate(store%bytes(1))
      store%bytes(1) = c_null_char
      store%len = 0_int64
   endif
   n = store%len
   if (allocated(work)) then
      if (len(work, kind=int64) /= n) deallocate(work)
   endif
   if (.not. allocated(work)) allocate(character(len=n) :: work)
   do k = 1_int64, n
      work(k:k) = store%bytes(k)
   enddo
   gen = 0_int32
   shown = 0_int32
   if (store%gen /= store%shown) gen = 1_int32
   edited = ui_fig_input_text_multiline(cs_ctx, label, work, gen, shown, width, height, int(flags, int32))
   store%shown = store%gen
   n = len(work, kind=int64)
   have = size(store%bytes, kind=int64)
   if (n + 1_int64 > have) then ! grown as std::vector's resize: the larger of the size asked and 1.5 times the size
      allocate(room(max(n + 1_int64, have + have / 2_int64)))
      room(1:have) = store%bytes
      room(have + 1_int64:) = c_null_char
      call move_alloc(room, store%bytes)
   endif
   do k = 1_int64, n
      store%bytes(k) = work(k:k)
   enddo
   store%bytes(n + 1_int64) = c_null_char
   store%len = n
   endfunction core_input_text_multiline_owned

   ! the item drawn last

   recursive function core_last_item(s) result(status)
   !< The status of the item drawn last, in one call (`IsItem*`, `IsMouseDoubleClicked` over it, its rectangle);
   !< `FIG_ERR_STATE` without a context.
   type(core_item_status), intent(out) :: s      !< Status.
   integer(c_int)                      :: status !< Status of the call.
   type(ui_fig_item_status)            :: b      !< B's status.

   status = FIG_ERR_STATE
   if (.not. allocated(cs_ctx)) then
      call hub_last_error_set('figure is not initialized')
      return
   endif
   status = FIG_OK
   b = ui_fig_last_item(cs_ctx)
   s%hovered = merge(1_c_int, 0_c_int, b%hovered)
   s%active = merge(1_c_int, 0_c_int, b%active)
   s%focused = merge(1_c_int, 0_c_int, b%focused)
   s%visible = merge(1_c_int, 0_c_int, b%visible)
   s%activated = merge(1_c_int, 0_c_int, b%activated)
   s%edited = merge(1_c_int, 0_c_int, b%edited)
   s%deactivated = merge(1_c_int, 0_c_int, b%deactivated)
   s%deactivated_after_edit = merge(1_c_int, 0_c_int, b%deactivated_after_edit)
   s%toggled_open = merge(1_c_int, 0_c_int, b%toggled_open)
   s%clicked = merge(1_c_int, 0_c_int, b%clicked)
   s%double_clicked = merge(1_c_int, 0_c_int, b%double_clicked)
   s%rect = b%rect
   endfunction core_last_item

   recursive subroutine core_mark_last_item_edited()
   !< The item drawn last marked edited (`MarkItemEdited` of its ID; nothing without one).

   if (allocated(cs_ctx)) call ui_fig_mark_last_item_edited(cs_ctx)
   endsubroutine core_mark_last_item_edited

   ! clipboard and samplers

   recursive function core_set_clipboard(text) result(status)
   !< `text` on the clipboard (`SetClipboardText`); `FIG_ERR_STATE` without a context.
   character(len=*), intent(in) :: text   !< Text.
   integer(c_int)               :: status !< Status.

   status = FIG_ERR_STATE
   if (.not. allocated(cs_ctx)) then
      call hub_last_error_set('ig_set_clipboard: figure is not initialized')
      return
   endif
   status = FIG_OK
   call ui_set_clipboard_text(cs_ctx, text)
   endfunction core_set_clipboard

   recursive function core_get_clipboard(buf) result(length)
   !< The clipboard's text (`GetClipboardText`), its first `len(buf)` bytes copied into `buf`; its whole length (0
   !< without a context or a text).
   character(len=*), intent(out) :: buf    !< Buffer.
   integer(int64)                :: length !< The text's length [bytes].
   character(len=:), allocatable :: text   !< The text.
   logical                       :: has    !< A text was read.
   integer(int64)                :: k      !< Byte.

   length = 0_int64
   if (.not. allocated(cs_ctx)) return
   call ui_get_clipboard_text(cs_ctx, text, has)
   if (.not. has) return
   length = len(text, kind=int64)
   do k = 1_int64, min(length, len(buf, kind=int64))
      buf(k:k) = text(k:k)
   enddo
   endfunction core_get_clipboard

   recursive subroutine core_image_sampling(from_texture)
   !< Around a user image in the current window: the renderer's sampler from the texture's own filter (true) or its
   !< render state again (false), the platform io's callback added to the window's list (none registered: nothing).
   logical, intent(in) :: from_texture !< The texture's own filter.

   if (allocated(cs_ctx)) call ui_fig_texture_sampling(cs_ctx, from_texture)
   endsubroutine core_image_sampling

   ! helpers

   recursive subroutine work_room(n)
   !< The work text at least `n` bytes long (grown, never shrunk).
   integer(int32), intent(in) :: n !< Bytes.

   if (allocated(work)) then
      if (len(work, kind=int32) >= n) return
      deallocate(work)
   endif
   allocate(character(len=max(n, 256_int32)) :: work)
   endsubroutine work_room

   recursive function format_length(format) result(n)
   !< The length of a NUL-terminated C format (-1: a null pointer).
   type(c_ptr), intent(in)         :: format !< Format.
   integer(int32)                  :: n      !< Length.
   character(kind=c_char), pointer :: c(:)   !< Its bytes.

   n = -1_int32
   if (.not. c_associated(format)) return
   call c_f_pointer(format, c, [huge(0_int32)])
   n = 0_int32
   do while (c(n + 1_int32) /= c_null_char)
      n = n + 1_int32
   enddo
   endfunction format_length

   recursive function format_text(format, n) result(s)
   !< A C format's `n` bytes as a Fortran text.
   type(c_ptr),    intent(in)      :: format !< Format.
   integer(int32), intent(in)      :: n      !< Its length.
   character(len=n)                :: s      !< Text.
   character(kind=c_char), pointer :: c(:)   !< Its bytes.
   integer(int32)                  :: k      !< Byte.

   call c_f_pointer(format, c, [n + 1_int32])
   do k = 1_int32, n
      s(k:k) = c(k)
   enddo
   endfunction format_text
endmodule figure_core_widgets
