!< figure_core_widgets, the core's list clipper, table queries, FIGURE's own widgets and the last item's status.
module figure_core_widgets
!< figure_core_widgets, the core's list clipper, table queries, FIGURE's own widgets and the last item's status.
!<
!< szaghi/figure#15 G3 H2, implementation A (over Dear ImGui, through the native layer's entries of
!< native/figure_native.cpp, with no behaviour of its own): what src/lib's figure_group, figure_imgui, figure_menu and
!< figure_numbers, the Fortran path's file browser and its scope record ask of the core beyond figure_core's items:
!<
!< - the list clipper (`core_clipper`: `ImGuiListClipper` held by the native layer, `core_clipper_begin`,
!<   `core_clipper_include`, `core_clipper_step` with 1-based rows and the measured row height, `core_clipper_end`
!<   ending it when left early);
!< - the current table's sort order (`core_table_sort`: the first key, the dirty flag read and cleared), a row's or a
!<   cell's background (`core_table_row_color`), a column shown or hidden (`core_table_column_enabled`), the column
!<   under the pointer (`core_table_hovered_column`), with the native layer's codes (0 done, 1 no table, 2 not sortable
!<   or not hideable, 3 a column out of range, 4 no row, 5 columns not all declared);
!< - key chords routed by name and scope (`core_shortcut`, `core_set_next_item_shortcut`);
!< - FIGURE's widgets of the native layer: a range of two drags (`core_drag_range`), a list box of blank-padded strings
!<   (`core_list_box`), the workspace button (`core_tool_button`), the aligned groups (`core_align_begin`,
!<   `core_align_end`, `core_align_next`), the text fields (`core_input_text` over the caller's buffer,
!<   `core_input_text_multiline_owned` over a text its caller owns, a `core_text_owned`: grown ×1.5 by the field's
!<   resize callback as the text grows, a text set while it is edited reloaded with its selection and undo kept, as
!<   the hub's `fig_widget_input_text_multiline` does over its text buffers, szaghi/figure#15 G3 H4);
!< - the item drawn last: its status in one call (`core_last_item`, `core_item_status`), marked edited
!<   (`core_mark_last_item_edited`);
!< - the clipboard (`core_set_clipboard`, `core_get_clipboard`) and the samplers' callbacks around a user image in the
!<   current window's list (`core_image_sampling`; figure_core's `core_texture_sampling` acts on the list bound by
!<   `core_draw_begin`).
!<
!< Labels given NUL-terminated to the native layer go through a buffer of the module (no allocation; a longer one is
!< copied with one). Kept beside figure_core (one module per subject, as figure_core_scope): implementation B of the
!< core provides the same names when the Fortran path moves to it (figure_ui_hub's `ui_fig_*` for the native layer's
!< own logic, B's general procedures for the rest: README.md of src/paths/fortran/core).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_float, c_funloc, c_int, &
                                        c_loc, c_long_long, c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure_cimgui, only : igGetID_Str, im_vec2
use figure_cimgui_core, only : figure_input_text_reload, figure_input_text_resize_args, figure_input_text_resized, &
                               igGetActiveID, igInputTextMultiline
use figure_cimgui_enums, only : ImGuiInputTextFlags_CallbackResize
use figure_c_native, only : fig_align_begin, fig_align_end, fig_align_next, fig_clipper_begin, fig_clipper_delete,   &
                            fig_clipper_include, fig_clipper_new, fig_clipper_step, fig_drag_range,                  &
                            fig_get_clipboard, fig_item_status, fig_last_item, fig_list_box, fig_mark_last_item_edited, &
                            fig_set_clipboard, fig_set_next_item_shortcut, fig_shortcut, fig_table_column_enabled,   &
                            fig_table_hovered_column, fig_table_row_color, fig_table_sort, fig_texture_sampling,     &
                            fig_tool_button, fig_widget_input_text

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

integer(int32), parameter :: ZCAP = 512_int32 !< Capacity of the module's label buffer, NUL included.

type :: core_clipper
   !< A list clipper (`ImGuiListClipper`, held by the native layer between its begin and its end).
   type(c_ptr), private :: p = c_null_ptr !< The native clipper (null: none).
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

character(kind=c_char) :: zbuf(ZCAP) !< A label, NUL-terminated (the module's buffer).

contains
   ! the list clipper

   recursive subroutine core_clipper_begin(clip, count, item_height)
   !< Clipping of `count` rows begun (`ImGuiListClipper::Begin`), a clipper left before its end ended first;
   !< `item_height` [pixels] the height of a row with its spacing (<= 0: measured on the first row).
   type(core_clipper), intent(inout) :: clip        !< Clipper.
   integer(c_int),     intent(in)    :: count       !< Rows.
   real(real64),       intent(in)    :: item_height !< Row height.

   call core_clipper_end(clip)
   clip%p = fig_clipper_new()
   call fig_clipper_begin(clip%p, count, real(item_height, c_double))
   endsubroutine core_clipper_begin

   recursive subroutine core_clipper_include(clip, index)
   !< Row `index` (from 0) drawn whether in view or not (`IncludeItemByIndex`); nothing without a clipper begun.
   type(core_clipper), intent(inout) :: clip  !< Clipper.
   integer(c_int),     intent(in)    :: index !< Row, from 0.

   if (c_associated(clip%p)) call fig_clipper_include(clip%p, index)
   endsubroutine core_clipper_include

   recursive function core_clipper_step(clip, first, last, item_height) result(more)
   !< The next rows to draw, `first` to `last` (from 1): true while there are some (`Step`); `item_height` the
   !< height of a row with its spacing once known (0 before). False without a clipper begun.
   type(core_clipper), intent(inout) :: clip        !< Clipper.
   integer(c_int),     intent(out)   :: first       !< First row.
   integer(c_int),     intent(out)   :: last        !< Last row.
   real(real64),       intent(out)   :: item_height !< Row height [pixels] (0: not known yet).
   logical                           :: more        !< Draw first..last.
   real(c_double)                    :: h           !< Row height.

   more = .false.
   first = 1_c_int
   last = 0_c_int
   item_height = 0.0_real64
   if (.not. c_associated(clip%p)) return
   h = 0.0_c_double
   more = fig_clipper_step(clip%p, first, last, h) == 1_c_int
   item_height = real(h, real64)
   endfunction core_clipper_step

   recursive subroutine core_clipper_end(clip)
   !< The clipper freed, ended first when left before its end; nothing without one.
   type(core_clipper), intent(inout) :: clip !< Clipper.

   if (c_associated(clip%p)) call fig_clipper_delete(clip%p)
   clip%p = c_null_ptr
   endsubroutine core_clipper_end

   function core_clipper_active(clip) result(yes)
   !< A clipper is begun and not freed.
   type(core_clipper), intent(in) :: clip !< Clipper.
   logical                        :: yes  !< Begun.

   yes = c_associated(clip%p)
   endfunction core_clipper_active

   ! tables

   recursive function core_table_sort(column, descending, changed) result(code)
   !< The current table's sort order: its first key's column (from 1; 0 none) and direction, and whether it is new on
   !< this frame (the dirty flag, cleared). Codes: 0 done, 1 no table, 2 not sortable, 5 columns not all declared.
   integer(c_int), intent(out) :: column     !< Column, from 1 (0: no order).
   logical,        intent(out) :: descending !< Descending.
   logical,        intent(out) :: changed    !< A new order on this frame.
   integer(c_int)              :: code       !< Code.
   integer(c_int)              :: d, ch      !< Native flags.

   column = 0_c_int
   d = 0_c_int
   ch = 0_c_int
   code = fig_table_sort(column, d, ch)
   descending = d /= 0_c_int
   changed = ch /= 0_c_int
   endfunction core_table_sort

   recursive function core_table_row_color(rgba, column) result(code)
   !< A colour behind the current row (`column` 0: `TableSetBgColor` of `RowBg1`) or a cell of it (from 1: `CellBg`).
   !< Codes: 0 done, 1 no table, 3 a column out of range, 4 no row begun.
   real(real64),   intent(in) :: rgba(4) !< Colour, RGBA in [0, 1].
   integer(c_int), intent(in) :: column  !< 0 the row, else the cell's column.
   integer(c_int)             :: code    !< Code.
   real(c_double)             :: c(4)    !< The colour, C's copy.

   c = real(rgba, c_double)
   code = fig_table_row_color(c, column)
   endfunction core_table_row_color

   recursive function core_table_column_enabled(column, enabled) result(code)
   !< A column (from 1) of the current table shown or hidden from the next frame (`TableSetColumnEnabled`). Codes: 0
   !< done, 1 no table, 2 not hideable, 3 a column out of range.
   integer(c_int), intent(in) :: column  !< Column.
   logical,        intent(in) :: enabled !< Shown.
   integer(c_int)             :: code    !< Code.

   code = fig_table_column_enabled(column, merge(1_c_int, 0_c_int, enabled))
   endfunction core_table_column_enabled

   recursive function core_table_hovered_column(column) result(code)
   !< The column of the current table under the pointer (`TableGetHoveredColumn`), from 1 (0 none). Codes: 0 done, 1
   !< no table.
   integer(c_int), intent(out) :: column !< Column.
   integer(c_int)              :: code   !< Code.

   column = 0_c_int
   code = fig_table_hovered_column(column)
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
   integer(c_int)                :: fired   !< 1: fired.

   fired = 0_c_int
   status = fig_shortcut(keys, len(keys, c_int), scope, len(scope, c_int), merge(1_c_int, 0_c_int, repeat), fired)
   pressed = fired /= 0_c_int
   endfunction core_shortcut

   recursive function core_set_next_item_shortcut(keys, scope) result(status)
   !< The next item owns the chord `keys` in `scope` (`'focused'` or `'global'`; `SetNextItemShortcut` with its
   !< tooltip); `FIG_ERR_ARGUMENT` for an unknown key or scope.
   character(len=*), intent(in) :: keys   !< Chord.
   character(len=*), intent(in) :: scope  !< Scope.
   integer(c_int)               :: status !< Status.

   status = fig_set_next_item_shortcut(keys, len(keys, c_int), scope, len(scope, c_int))
   endfunction core_set_next_item_shortcut

   ! FIGURE's widgets

   recursive function core_drag_range(label, data_type, lo, hi, speed, vmin, vmax, format, flags) result(changed)
   !< Two drags side by side for the ends of a range, then the label (`DragFloatRange2` for any data type): each end
   !< bounded by the other and by the outer bound; true when either changed.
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
   character(kind=c_char), allocatable :: long(:) !< A label longer than the module's buffer.

   if (len(label) < ZCAP) then
      call to_zbuf(label)
      changed = fig_drag_range(zbuf, data_type, lo, hi, speed, vmin, vmax, format, flags) == 1_c_int
   else
      call to_long(label, long)
      changed = fig_drag_range(long, data_type, lo, hi, speed, vmin, vmax, format, flags) == 1_c_int
   endif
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
   character(kind=c_char), allocatable :: long(:) !< A label longer than the module's buffer.

   if (len(label) < ZCAP) then
      call to_zbuf(label)
      changed = fig_list_box(zbuf, current, items, len(items, kind=c_int), size(items, kind=c_int), &
                             real(height, c_double)) == 1_c_int
   else
      call to_long(label, long)
      changed = fig_list_box(long, current, items, len(items, kind=c_int), size(items, kind=c_int), &
                             real(height, c_double)) == 1_c_int
   endif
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
   real(c_double)               :: acc(4)    !< The accent, C's copy.

   acc = real(accent, c_double)
   clicked = fig_tool_button(label, len(label, c_int), icon, len(icon, c_int), real(width, c_double), &
                             real(height, c_double), merge(1_c_int, 0_c_int, selected), acc) == 1_c_int
   endfunction core_tool_button

   recursive function core_align_begin(id, where) result(status)
   !< An aligned group begun: moved right by the space left on the line less its width on the previous frame (`where`
   !< 1 half of it, 2 all of it, 0 not moved), kept in the window's storage under `id`; `FIG_ERR_STATE` outside a frame.
   character(len=*), intent(in) :: id     !< Name of the group, unique in its window.
   integer(c_int),   intent(in) :: where  !< 1 centre, 2 right, 0 not moved.
   integer(c_int)               :: status !< Status.

   status = fig_align_begin(id, len(id, c_int), where)
   endfunction core_align_begin

   recursive subroutine core_align_end()
   !< The aligned group begun last ended, its width kept (one more frame asked when it changed).

   call fig_align_end()
   endsubroutine core_align_end

   recursive subroutine core_align_next(width, where)
   !< The next item, `width` pixels wide, centred (`where` 1) or right-aligned (2) in the space left on the line.
   real(real64),   intent(in) :: width !< Its width [pixels].
   integer(c_int), intent(in) :: where !< 1 centre, 2 right.

   call fig_align_next(real(width, c_double), where)
   endsubroutine core_align_next

   recursive function core_input_text(label, hint, buf, flags) result(edited)
   !< A text field over `buf` (NUL-terminated; its size the capacity, NUL included): `InputTextWithHint` when `hint`
   !< is not empty, else `InputText`; true when the user edited it this frame.
   character(len=*),       intent(in)                :: label  !< Label.
   character(len=*),       intent(in)                :: hint   !< Hint shown while empty ('': none).
   character(kind=c_char), intent(inout), contiguous :: buf(:) !< Text, NUL-terminated.
   integer(c_int),         intent(in)                :: flags  !< ImGuiInputTextFlags.
   logical                                           :: edited !< Edited this frame.

   edited = fig_widget_input_text(label, len(label, c_int), hint, len(hint, c_int), buf, size(buf, kind=c_int), &
                                  flags) == 1_c_int
   endfunction core_input_text

   recursive function core_input_text_multiline_owned(label, store, width, height, flags) result(edited)
   !< A multi-line text field (`InputTextMultiline`) over `store`, a text its caller owns, grown by the field's resize
   !< callback as the text grows; a text set since the field was drawn last (`gen` /= `shown`) reloaded while it is
   !< edited, its selection and undo history kept. `width`, `height` [pixels] (0 the defaults). True when the user
   !< edited it this frame (`store%len` then the text's new length). `store` must stay where it is during the call (a
   !< target: the callback reaches it by address). The hub's `fig_widget_input_text_multiline` after its lookup.
   character(len=*),      intent(in)            :: label  !< Label (also the ID; up to a NUL, as a C string).
   type(core_text_owned), intent(inout), target :: store  !< The text.
   real(real64),          intent(in)            :: width  !< Width.
   real(real64),          intent(in)            :: height !< Height.
   integer(c_int),        intent(in)            :: flags  !< ImGuiInputTextFlags.
   logical                                      :: edited !< Edited this frame.
   character(kind=c_char), allocatable          :: long(:) !< A label longer than the module's buffer.

   if (.not. allocated(store%bytes)) then ! the hub's text_buffer_t: one NUL, no text
      allocate(store%bytes(1))
      store%bytes(1) = c_null_char
      store%len = 0_int64
   endif
   if (len(label) < ZCAP) then
      call to_zbuf(label)
      edited = owned_field(zbuf, store, width, height, flags)
   else
      call to_long(label, long)
      edited = owned_field(long, store, width, height, flags)
   endif
   endfunction core_input_text_multiline_owned

   recursive function owned_field(z, store, width, height, flags) result(edited)
   !< `core_input_text_multiline_owned` with its label NUL-terminated.
   character(kind=c_char), intent(in)            :: z(:)   !< Label, NUL-terminated.
   type(core_text_owned),  intent(inout), target :: store  !< The text.
   real(real64),           intent(in)            :: width  !< Width.
   real(real64),           intent(in)            :: height !< Height.
   integer(c_int),         intent(in)            :: flags  !< ImGuiInputTextFlags.
   logical                                       :: edited !< Edited this frame.
   integer(c_int)                                :: wid    !< The field's ID.
   integer(int64)                                :: k      !< Byte.

   if (store%gen /= store%shown) then ! a set since the last draw: a field being edited shows it (its undo kept)
      wid = igGetID_Str(z)
      if (igGetActiveID() == wid) call figure_input_text_reload(wid)
      store%shown = store%gen
   endif
   edited = igInputTextMultiline(z, bytes_address(store%bytes), int(size(store%bytes, kind=int64), c_size_t),  &
                                 im_vec2(real(width, c_float), real(height, c_float)),                      &
                                 ior(flags, ImGuiInputTextFlags_CallbackResize), c_funloc(owned_resize), &
                                 c_loc(store))
   if (edited) then ! strlen
      store%len = size(store%bytes, kind=int64)
      do k = 1_int64, size(store%bytes, kind=int64)
         if (store%bytes(k) == c_null_char) then
            store%len = k - 1_int64
            exit
         endif
      enddo
   endif
   endfunction owned_field

   recursive function owned_resize(data) result(res) bind(C)
   !< The field's resize request (the hub's `text_resize`): the text is growing past the capacity (`BufSize` at least
   !< its new length + 1), or has a new length (every edit applied). The bytes grow geometrically (as std::vector's
   !< resize: to the larger of the size asked and 1.5 times the size, the new bytes NUL), not by the byte.
   type(c_ptr), value                  :: data     !< C `ImGuiInputTextCallbackData*`.
   integer(c_int)                      :: res      !< 0.
   type(core_text_owned), pointer      :: store    !< The text (`UserData`).
   type(c_ptr)                         :: user     !< `UserData`.
   integer(c_int)                      :: event    !< `EventFlag`.
   integer(c_int)                      :: buf_size !< `BufSize`.
   integer(c_int)                      :: text_len !< `BufTextLen`.
   integer(int64)                      :: have     !< The capacity [bytes].
   character(kind=c_char), allocatable :: room(:)  !< The bytes, grown.

   res = 0_c_int
   user = figure_input_text_resize_args(data, event, buf_size, text_len)
   if (event /= ImGuiInputTextFlags_CallbackResize) return
   call c_f_pointer(user, store)
   have = size(store%bytes, kind=int64)
   if (int(buf_size, int64) > have) then
      allocate(room(max(int(buf_size, int64), have + have / 2_int64)))
      room(1:have) = store%bytes
      room(have + 1_int64:) = c_null_char
      call move_alloc(room, store%bytes)
   endif
   store%len = int(text_len, int64)
   call figure_input_text_resized(data, bytes_address(store%bytes), &
                                  int(min(size(store%bytes, kind=int64), int(huge(0_c_int), int64)), c_int))
   endfunction owned_resize

   recursive function bytes_address(bytes) result(p)
   !< The address of a text's bytes (the actual argument a component of a pointer's target: nvfortran 26.9 refuses
   !< `c_loc` of it through the pointer, S-0468).
   character(kind=c_char), target, intent(in) :: bytes(:) !< The bytes.
   type(c_ptr)                                 :: p        !< Their address.

   p = c_loc(bytes(1))
   endfunction bytes_address

   ! the item drawn last

   recursive function core_last_item(s) result(status)
   !< The status of the item drawn last, in one call (`IsItem*`, `IsMouseDoubleClicked` over it, its rectangle);
   !< `FIG_ERR_STATE` without a context.
   type(core_item_status), intent(out) :: s      !< Status.
   integer(c_int)                      :: status !< Status of the call.
   type(fig_item_status)               :: c      !< Native status.

   status = fig_last_item(c)
   s%hovered = c%hovered
   s%active = c%active
   s%focused = c%focused
   s%visible = c%visible
   s%activated = c%activated
   s%edited = c%edited
   s%deactivated = c%deactivated
   s%deactivated_after_edit = c%deactivated_after_edit
   s%toggled_open = c%toggled_open
   s%clicked = c%clicked
   s%double_clicked = c%double_clicked
   s%rect = c%rect
   endfunction core_last_item

   recursive subroutine core_mark_last_item_edited()
   !< The item drawn last marked edited (`MarkItemEdited` of its ID; nothing without one).

   call fig_mark_last_item_edited()
   endsubroutine core_mark_last_item_edited

   ! clipboard and samplers

   recursive function core_set_clipboard(text) result(status)
   !< `text` on the clipboard (`SetClipboardText`); `FIG_ERR_STATE` without a context.
   character(len=*), intent(in) :: text   !< Text.
   integer(c_int)               :: status !< Status.

   status = fig_set_clipboard(text, len(text, c_int))
   endfunction core_set_clipboard

   recursive function core_get_clipboard(buf) result(length)
   !< The clipboard's text (`GetClipboardText`), its first `len(buf)` bytes copied into `buf`; its whole length (0
   !< without a context or a text).
   character(len=*), intent(out) :: buf    !< Buffer.
   integer(int64)                :: length !< The text's length [bytes].

   length = int(fig_get_clipboard(buf, int(len(buf), c_long_long)), int64)
   endfunction core_get_clipboard

   recursive subroutine core_image_sampling(from_texture)
   !< Around a user image in the current window: the renderer's sampler from the texture's own filter (true) or its
   !< render state again (false), the platform io's callback added to the window's list (none registered: nothing).
   logical, intent(in) :: from_texture !< The texture's own filter.

   call fig_texture_sampling(0_c_int, merge(1_c_int, 0_c_int, from_texture))
   endsubroutine core_image_sampling

   ! helpers

   subroutine to_zbuf(s)
   !< `s` (shorter than the buffer) into the module's buffer, NUL-terminated.
   character(len=*), intent(in) :: s !< Text.
   integer(int32)               :: i !< Byte.

   do i = 1_int32, len(s, kind=int32)
      zbuf(i) = s(i:i)
   enddo
   zbuf(len(s) + 1) = c_null_char
   endsubroutine to_zbuf

   subroutine to_long(s, z)
   !< `s` NUL-terminated in an allocated buffer (a text longer than the module's).
   character(len=*),                    intent(in)  :: s    !< Text.
   character(kind=c_char), allocatable, intent(out) :: z(:) !< Its copy.
   integer(int32)                                   :: i    !< Byte.

   allocate(z(len(s) + 1))
   do i = 1_int32, len(s, kind=int32)
      z(i) = s(i:i)
   enddo
   z(len(s) + 1) = c_null_char
   endsubroutine to_long
endmodule figure_core_widgets
