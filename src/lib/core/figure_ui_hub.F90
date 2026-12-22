!< figure_ui_hub, the native hub's own logic over the core's widgets: clipper handles, table codes, item status, layouts.
module figure_ui_hub
!< figure_ui_hub, the native hub's own logic over the core's widgets: clipper handles, table codes, item status, layouts.
!<
!< szaghi/figure#15 G3 H2, implementation B of the core: the entries of native/figure_native.cpp (the hub) that add
!< logic of their own over Dear ImGui's calls, the same logic over B's procedures, so that the core's seam
!< (figure_core_widgets, figure_core_query, figure_core_dock: implementation A calls the hub's entries) has B's
!< counterpart when the Fortran path moves to B:
!<
!< - the list clipper as the hub hands it out (`fig_clipper_step`, `fig_clipper_delete`): `ui_fig_clipper_step` (the
!<   next rows from 1 and the row height once measured, 0 before), `ui_fig_clipper_end` (`End` when left early);
!< - the current table's queries with the hub's codes (0 done, 1 no table, 2 not sortable or not hideable, 3 a column
!<   out of range, 4 no row begun, 5 columns not all declared): `ui_fig_table_sort` (`fig_table_sort`: the first key,
!<   the dirty flag read and cleared), `ui_fig_table_row_color` (`fig_table_row_color`), `ui_fig_table_column_enabled`
!<   (`fig_table_column_enabled`), `ui_fig_table_hovered_column` (`fig_table_hovered_column`);
!< - the item drawn last in one call (`fig_last_item`: `ui_fig_last_item`, a `ui_fig_item_status`), marked edited
!<   (`fig_mark_last_item_edited`: `ui_fig_mark_last_item_edited`);
!< - the multi-line text field over a text the caller owns, a text set while the field is edited reloaded with its
!<   selection kept (`fig_widget_input_text_multiline`: `ui_fig_input_text_multiline`, the generation of the text and
!<   the generation the field showed last, as the hub's text buffers keep them);
!< - the tests' queries: the innermost open popup's rectangle (`fig_popup_rect`: `ui_fig_popup_rect`), a window's by its
!<   name (`fig_window_rect`: `ui_fig_window_rect`), the extent of a style colour's vertices in the current window's list
!<   (`fig_drawn_extent`: `ui_fig_drawn_extent`), one glyph of a font at the current size with its bitmap's pixels and
!<   FNV-1a hash (`fig_test_glyph`: `ui_fig_test_glyph`; the font as B's handle: the names of `set_font` are the font
!<   registry's, szaghi/figure#15 G3 H3);
!< - layouts (`fig_save_layout`, `fig_load_layout`, the hub's `apply_layout`): `ui_fig_save_layout` (the program's
!<   comment lines, each led by `'; '`, then the settings: FIGURE's INI, K8, where the hub writes Dear ImGui's ini text),
!<   `ui_fig_load_layout` (the file read and checked for a layout's section, `[window.` or `[dock.` in K8's format as
!<   the hub checks `[Window][` or `[Docking][`; the text kept by the caller, as the hub keeps it until the next frame),
!<   `ui_fig_apply_layout` (between frames: the settings cleared, the text's read, `ClearIniSettings` and
!<   `LoadIniSettingsFromMemory`).
!<
!< Statuses are the hub's (`UI_FIG_OK`, `UI_FIG_ERR_STATE`, `UI_FIG_ERR_ARGUMENT`, `UI_FIG_ERR_FAILED`: figure_c_native's
!< `FIG_OK`, `FIG_ERR_*` values), without its messages (the core's caller sets them). The entries the hub implements as
!< plain calls of Dear ImGui have B's general procedures as counterparts and are not repeated here (src/lib/
!< core/README.md lists them). Side by side with the hub on Dear ImGui: src/tests/recorded/figure_test_ui_hub.F90.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int, c_int32_t, c_int8_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure_ui_clipper, only : ui_list_clipper, ui_clipper_end, ui_clipper_step
use figure_ui_context

implicit none
private
public :: ui_fig_item_status
public :: ui_fig_clipper_step, ui_fig_clipper_end
public :: ui_fig_table_sort, ui_fig_table_row_color, ui_fig_table_column_enabled, ui_fig_table_hovered_column
public :: ui_fig_last_item, ui_fig_mark_last_item_edited, ui_fig_input_text_multiline
public :: ui_fig_popup_rect, ui_fig_window_rect, ui_fig_drawn_extent, ui_fig_test_glyph
public :: ui_fig_save_layout, ui_fig_load_layout, ui_fig_apply_layout
public :: UI_FIG_OK, UI_FIG_ERR_STATE, UI_FIG_ERR_ARGUMENT, UI_FIG_ERR_FAILED

integer(int32), parameter :: UI_FIG_OK = 0_int32           !< The hub's FIG_OK.
integer(int32), parameter :: UI_FIG_ERR_STATE = 1_int32    !< The hub's FIG_ERR_STATE: a call out of place.
integer(int32), parameter :: UI_FIG_ERR_ARGUMENT = 2_int32 !< The hub's FIG_ERR_ARGUMENT: a bad argument.
integer(int32), parameter :: UI_FIG_ERR_FAILED = 3_int32   !< The hub's FIG_ERR_FAILED: a file not read or written.

type :: ui_fig_item_status
   !< The status of the item drawn last (the hub's `fig_item_status`).
   logical        :: hovered = .false.                !< IsItemHovered.
   logical        :: active = .false.                 !< IsItemActive.
   logical        :: focused = .false.                !< IsItemFocused.
   logical        :: visible = .false.                !< IsItemVisible.
   logical        :: activated = .false.              !< IsItemActivated.
   logical        :: edited = .false.                 !< IsItemEdited.
   logical        :: deactivated = .false.            !< IsItemDeactivated.
   logical        :: deactivated_after_edit = .false. !< IsItemDeactivatedAfterEdit.
   logical        :: toggled_open = .false.           !< IsItemToggledOpen.
   logical        :: clicked(3) = .false.             !< IsItemClicked, per button (left, right, middle).
   logical        :: double_clicked(3) = .false.      !< Double-clicked over the item, per button.
   real(c_double) :: rect(4) = 0.0_c_double           !< x, y, width, height [pixels].
endtype ui_fig_item_status

interface
   module function ui_fig_clipper_step(ctx, clip, first, last, item_height) result(more)
   !< `fig_clipper_step`: the next rows to draw, `first` to `last` from 1 (`Step`), true while there are some (false:
   !< the clipper ended); `item_height` the height of a row with its spacing once known (0 before).
   type(ui_context),      intent(inout) :: ctx         !< Context.
   type(ui_list_clipper), intent(inout) :: clip        !< Clipper.
   integer(int32),        intent(inout) :: first       !< First row (unchanged at the end).
   integer(int32),        intent(inout) :: last        !< Last row (unchanged at the end).
   real(real64),          intent(out)   :: item_height !< Row height [pixels] (0: not known yet).
   logical                              :: more        !< Draw first..last.
   endfunction ui_fig_clipper_step

   module subroutine ui_fig_clipper_end(ctx, clip)
   !< `fig_clipper_delete`: a clipper left before its end ended (`End`); nothing once ended.
   type(ui_context),      intent(inout) :: ctx  !< Context.
   type(ui_list_clipper), intent(inout) :: clip !< Clipper.
   endsubroutine ui_fig_clipper_end

   module function ui_fig_table_sort(ctx, column, descending, changed) result(code)
   !< `fig_table_sort`: the current table's first sort key (its column from 1, 0 none; descending), whether the order is
   !< new on this frame (the specs' dirty flag, cleared). Codes: 0 done, 1 no table, 2 not sortable, 5 the columns not
   !< all declared while the layout is not locked.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(out)   :: column     !< Column, from 1 (0: no order).
   logical,          intent(out)   :: descending !< Descending.
   logical,          intent(out)   :: changed    !< A new order on this frame.
   integer(int32)                  :: code       !< Code.
   endfunction ui_fig_table_sort

   module function ui_fig_table_row_color(ctx, rgba, column) result(code)
   !< `fig_table_row_color`: a colour behind the current row (`column` 0: `RowBg1`, over the alternating background) or
   !< behind a cell of it (from 1: `CellBg`), packed as `GetColorU32(ImVec4)`. Codes: 0 done, 1 no table, 3 a column out
   !< of range, 4 no row begun.
   type(ui_context), intent(inout) :: ctx     !< Context.
   real(real64),     intent(in)    :: rgba(4) !< Colour, RGBA in [0, 1].
   integer(int32),   intent(in)    :: column  !< 0 the row, else the cell's column.
   integer(int32)                  :: code    !< Code.
   endfunction ui_fig_table_row_color

   module function ui_fig_table_column_enabled(ctx, column, enabled) result(code)
   !< `fig_table_column_enabled`: a column (from 1) shown or hidden from the next frame. Codes: 0 done, 1 no table, 2
   !< not hideable, 3 a column out of range.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: column  !< Column.
   logical,          intent(in)    :: enabled !< Shown.
   integer(int32)                  :: code    !< Code.
   endfunction ui_fig_table_column_enabled

   module function ui_fig_table_hovered_column(ctx, column) result(code)
   !< `fig_table_hovered_column`: the column of the current table under the pointer, from 1 (0: none, the space right
   !< of the last column included). Codes: 0 done, 1 no table.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(out)   :: column !< Column.
   integer(int32)                  :: code   !< Code.
   endfunction ui_fig_table_hovered_column

   module function ui_fig_last_item(ctx) result(s)
   !< `fig_last_item`: the status of the item drawn last, the queries in the hub's order (a double click counted over
   !< the item: `IsMouseDoubleClicked(b) && IsItemHovered()`), its rectangle as its minimum and its size.
   type(ui_context), intent(inout) :: ctx !< Context.
   type(ui_fig_item_status)        :: s   !< Status.
   endfunction ui_fig_last_item

   module subroutine ui_fig_mark_last_item_edited(ctx)
   !< `fig_mark_last_item_edited`: the item drawn last marked edited (`MarkItemEdited`), nothing without one.
   type(ui_context), intent(inout) :: ctx !< Context.
   endsubroutine ui_fig_mark_last_item_edited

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
   endfunction ui_fig_input_text_multiline

   module subroutine ui_fig_popup_rect(ctx, rect, found)
   !< `fig_popup_rect`: the rectangle of the innermost open popup (the window at the top of the open popups) as drawn in
   !< the last frame; `found` false (`rect` untouched) when none is open or it has no window yet.
   type(ui_context), intent(in)    :: ctx     !< Context.
   real(c_float),    intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,          intent(out)   :: found   !< A popup is open.
   endsubroutine ui_fig_popup_rect

   module subroutine ui_fig_window_rect(ctx, name, rect, found)
   !< `fig_window_rect`: the rectangle of the window `name` (as passed to Begin) as drawn in the last frame; `found`
   !< false (`rect` untouched) when there is none.
   type(ui_context), intent(in)    :: ctx     !< Context.
   character(len=*), intent(in)    :: name    !< Window name.
   real(c_float),    intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,          intent(out)   :: found   !< The window exists.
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
   endfunction ui_fig_test_glyph

   module function ui_fig_save_layout(ctx, path, comment) result(status)
   !< `fig_save_layout`: the settings (FIGURE's INI, `ui_settings_save_string`) written to `path` after the lines of
   !< `comment` (separated by `new_line('a')`; a line ends at a NUL, as C's `%s`), each led by `'; '`.
   !< `UI_FIG_ERR_ARGUMENT` without a path, `UI_FIG_ERR_FAILED` if it cannot be written.
   type(ui_context), intent(inout) :: ctx     !< Context.
   character(len=*), intent(in)    :: path    !< File.
   character(len=*), intent(in)    :: comment !< Lines kept with it ('' none).
   integer(int32)                  :: status  !< Status.
   endfunction ui_fig_save_layout

   module function ui_fig_load_layout(path, text) result(status)
   !< `fig_load_layout`: the text of `path`, kept for `ui_fig_apply_layout` between two frames, if it holds a layout's
   !< section (`[window.` or `[dock.`, FIGURE's INI). `UI_FIG_ERR_ARGUMENT` without a path or without such a section,
   !< `UI_FIG_ERR_FAILED` if it cannot be read; `text` unallocated then.
   character(len=*),              intent(in)  :: path   !< File.
   character(len=:), allocatable, intent(out) :: text   !< The layout's text.
   integer(int32)                             :: status !< Status.
   endfunction ui_fig_load_layout

   module subroutine ui_fig_apply_layout(ctx, text)
   !< The hub's `apply_layout`, between two frames: the settings in effect cleared (`ui_settings_clear`,
   !< `ClearIniSettings`), then `text`'s read and applied to the windows that exist (`ui_settings_load_string`,
   !< `LoadIniSettingsFromMemory`; a text it refuses leaves the settings cleared, as Dear ImGui's).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: text !< The layout's text.
   endsubroutine ui_fig_apply_layout
endinterface
endmodule figure_ui_hub
