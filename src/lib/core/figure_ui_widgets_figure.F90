!< figure_ui_widgets_figure, the core's last widgets of FIGURE's public API: text links, the splitter, FIGURE's own.
module figure_ui_widgets_figure
!< figure_ui_widgets_figure, the core's last widgets of FIGURE's public API: text links, the splitter, FIGURE's own.
!<
!< szaghi/figure#15 P19, Implementation B of the core, over figure_ui_layout, figure_ui_render and the widget modules:
!< the widgets behind FIGURE's public `ig_*` names that the other modules lack, laid out (`ItemSize`, `ItemAdd`), driven
!< (`ButtonBehavior`) and drawn as Dear ImGui 1.93 and FIGURE's native layer do, the arithmetic in `real(c_float)` in
!< the same order:
!<
!< - Dear ImGui's (imgui_widgets.cpp): `ui_text_link` (`TextLink`: the label underlined in the style's `TextLink`
!<   colour, lighter and shifted in hue while hovered or held, the hand cursor), `ui_text_link_open_url`
!<   (`TextLinkOpenURL`: the link, its URL's tooltip and its `Copy Link` context menu), `ui_splitter_behavior`
!<   (`SplitterBehavior`: a bar dragged between two sizes, each kept at its least, its hover extended, its highlight
!<   after a delay);
!< - FIGURE's own, the native layer's compositions of Dear ImGui's widgets (native/figure_app.cpp, figure_native.cpp,
!<   figure_canvas.cpp), with the same arguments: `ui_fig_splitter` (`fig_splitter`: `ig_splitter`'s bar at the cursor
!<   across the available space), `ui_fig_tool_button` (`fig_tool_button`: `ig_tool_button`'s workspace button, an
!<   icon at 1.8 font sizes above its label on a rounded button, tinted in an accent colour when selected),
!<   `ui_fig_drag_range` (`fig_drag_range`: `ig_drag_range`'s two drags of an `int32`, `int64`, `real32` or `real64`
!<   range, each end bounded by the other, then the label), `ui_fig_list_box` (`fig_list_box`: `ig_list_box`'s list box
!<   of a height in pixels, its rows clipped), `ui_fig_canvas` (`fig_canvas`: `ig_canvas`'s area taking the three mouse
!<   buttons and the wheel, and its event of the frame, `ui_canvas_event`);
!< - FIGURE's aligned groups (P18), the native glue `fig_align_*` behind `ig_align_begin`, `ig_align_end`,
!<   `ig_align_next`: `ui_fig_align_begin` (a group moved right by the space left on the line, all of it or half,
!<   less its width on the previous frame, kept in the window's state storage under the group's ID; the open groups
!<   on the context's stack `align_stack`, window, key and frame, never a pointer), `ui_fig_align_end` (the width
!<   kept, and whether one more frame is wanted to draw the group in place), `ui_fig_align_next` (the next item of a
!<   known width moved the same way);
!< - the last item's key (G3 H9): `ui_set_item_key_owner` (`SetItemKeyOwner(key, flags)`: the key owned by the last
!<   item while it is hovered or active, as the conditions ask, unless another owner holds it);
!< - FIGURE's drag and drop of text payloads (G3 H9, native/figure_dnd.cpp over figure_ui_dragdrop, with its
!<   statuses: 0 done, 2 a bad type, whose message `ui_fig_dnd_type_error` gives): `ui_fig_dnd_source`
!<   (`fig_dnd_source`: the last item, an ID or not, a source of the text under a type, the text or a preview shown
!<   under the pointer), `ui_fig_dnd_target` (`fig_dnd_target`: the last item a target of a type, the payload delivered
!<   kept until `ui_fig_dnd_payload` reads it), `ui_fig_dnd_dragging` (`fig_dnd_dragging`: a payload of a type is being
!<   dragged). One delivered payload per program, as the native layer's (main thread only).
!<
!< `TextLinkOpenURL` opens its URL through the context's `open_in_shell` (`Platform_OpenInShellFn`, G3) and copies it
!< through `set_clipboard_text` (`SetClipboardText`), nothing without them, as Dear ImGui's.
!<
!< Not modelled: the keyboard paths (P23); `fig_canvas`'s texture drawn over the area (the image with the renderer's
!< sampler callbacks around it: figure_ui_render's `ui_fig_texture_sampling`). `ui_fig_tool_button` names its item for
!< paths (`figure_items::name_last`: figure_ui_items' `ui_items_name_last`, G3 H8). All act on the context's current
!< window and return at once when it skips its items.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real32, real64
use figure_ui_context

implicit none
private
public :: ui_text_link, ui_text_link_open_url, ui_splitter_behavior
public :: ui_fig_splitter, ui_fig_tool_button, ui_fig_drag_range, ui_fig_list_box, ui_fig_canvas, ui_canvas_event
public :: ui_fig_align_begin, ui_fig_align_end, ui_fig_align_next
public :: ui_set_item_key_owner
public :: ui_fig_dnd_source, ui_fig_dnd_target, ui_fig_dnd_payload, ui_fig_dnd_dragging, ui_fig_dnd_type_error
public :: UI_AXIS_X, UI_AXIS_Y, UI_ALIGN_CENTRE, UI_ALIGN_RIGHT

integer(int32), parameter :: UI_AXIS_X = 0_int32 !< ImGuiAxis_X.
integer(int32), parameter :: UI_AXIS_Y = 1_int32 !< ImGuiAxis_Y.
integer(int32), parameter :: UI_ALIGN_CENTRE = 1_int32 !< `ig_align_*`'s `where='centre'` (`fig_align_*`'s 1).
integer(int32), parameter :: UI_ALIGN_RIGHT = 2_int32  !< `ig_align_*`'s `where='right'` (`fig_align_*`'s 2).


type :: ui_canvas_event
   !< The event of a canvas in a frame (`fig_canvas_event`), per button (left, right, middle).
   logical       :: hovered = .false.           !< The pointer is over it.
   logical       :: active = .false.            !< A button pressed over it is held.
   logical       :: clicked(3) = .false.        !< Pressed over it on this frame.
   logical       :: double_clicked(3) = .false. !< Double-clicked over it on this frame.
   logical       :: down(3) = .false.           !< Held, pressed over it.
   logical       :: released(3) = .false.       !< Released on this frame, pressed over it.
   logical       :: ctrl = .false.              !< Ctrl held.
   logical       :: shift = .false.             !< Shift held.
   logical       :: alt = .false.               !< Alt held.
   logical       :: super = .false.             !< Super held.
   real(c_float) :: mouse(2) = 0.0_c_float      !< The pointer from the canvas's top-left [pixels].
   real(c_float) :: drag(2) = 0.0_c_float       !< The pointer from where the held button was pressed [pixels].
   real(c_float) :: delta(2) = 0.0_c_float      !< The pointer's motion this frame, while held [pixels].
   real(c_float) :: wheel = 0.0_c_float         !< Vertical wheel steps this frame, while hovered.
   real(c_float) :: wheel_h = 0.0_c_float       !< Horizontal wheel steps this frame, while hovered.
   real(c_float) :: origin(2) = 0.0_c_float     !< The canvas's top-left on the screen [pixels].
   real(c_float) :: size(2) = 0.0_c_float       !< Its width and height [pixels].
endtype ui_canvas_event

interface ui_fig_drag_range
   !< `fig_drag_range(label, data_type, lo, hi, speed, vmin, vmax, format, flags)`: two drags side by side for the ends
   !< of a range, then the label; true when either end changed.
   module procedure drag_range_i32, drag_range_i64, drag_range_r32, drag_range_r64
endinterface ui_fig_drag_range

interface
   pure function c_fmodf(x, y) result(r) bind(C, name='fmodf')
   !< C's `fmodf` (`ImFmod`).
   import :: c_float
   implicit none
   real(c_float), value :: x !< Dividend.
   real(c_float), value :: y !< Divisor.
   real(c_float)        :: r !< Remainder.
   endfunction c_fmodf
endinterface

interface
   module function ui_text_link(ctx, label) result(pressed)
   !< `TextLink(label)`: the label (up to `##`) as a link: underlined, in the style's `TextLink` colour (its value
   !< raised and its hue shifted while hovered or held), the hand cursor over it; true when clicked.
   type(ui_context), intent(inout) :: ctx      !< Context.
   character(len=*), intent(in)    :: label    !< Label (shown up to `##`, hashed whole).
   logical                         :: pressed  !< Clicked.
   endfunction ui_text_link

   module function ui_text_link_open_url(ctx, label, url, copy_link) result(pressed)
   !< `TextLinkOpenURL(label, url)` (`url` absent: the label): the link, true when clicked, the URL then opened by the
   !< platform (`ctx%open_in_shell`, Dear ImGui's `Platform_OpenInShellFn`, if set); its tooltip `Open '<url>'`
   !< (`SetItemTooltip`, P22); its right click's context popup with the item `Copy Link` (`BeginPopupContextItem`,
   !< `MenuItem`, P22), `copy_link` true when picked, the URL then copied (`SetClipboardText`: `ctx%set_clipboard_text`,
   !< if set).
   type(ui_context), intent(inout)         :: ctx       !< Context.
   character(len=*), intent(in)            :: label     !< Label.
   character(len=*), intent(in),  optional :: url       !< URL.
   logical,          intent(out), optional :: copy_link !< `Copy Link` picked.
   logical                                 :: pressed   !< Clicked.
   endfunction ui_text_link_open_url

   module function ui_splitter_behavior(ctx, bb, id, axis, size1, size2, min_size1, min_size2, hover_extend, &
                                 hover_visibility_delay, bg_col) result(held)
   !< `SplitterBehavior(bb, id, axis, &size1, &size2, min_size1, min_size2, hover_extend, hover_visibility_delay,
   !< bg_col)`: a bar (`bb`) that the left button drags along `axis`, moving size from one pane to the other (each kept
   !< at its least), hovered within `hover_extend` of it, highlighted after `hover_visibility_delay`; true while held.
   type(ui_context),   intent(inout)        :: ctx                    !< Context.
   real(c_float),      intent(in)           :: bb(4)                  !< The bar's rect.
   integer(int32),     intent(in)           :: id                     !< Its ID.
   integer(int32),     intent(in)           :: axis                   !< `UI_AXIS_X` or `UI_AXIS_Y`.
   real(c_float),      intent(inout)        :: size1                  !< The first pane's size [pixels].
   real(c_float),      intent(inout)        :: size2                  !< The second pane's size [pixels].
   real(c_float),      intent(in)           :: min_size1              !< The first pane's least size [pixels].
   real(c_float),      intent(in)           :: min_size2              !< The second pane's least size [pixels].
   real(c_float),      intent(in), optional :: hover_extend           !< Hover extent past the bar (default 0) [pixels].
   real(c_float),      intent(in), optional :: hover_visibility_delay !< Highlight delay (default 0) [s].
   integer(c_int32_t), intent(in), optional :: bg_col                 !< Background colour (default 0: none).
   logical                                  :: held                   !< Held.
   endfunction ui_splitter_behavior

   module function ui_fig_splitter(ctx, str_id, vertical, sizes, min_size) result(changed)
   !< `fig_splitter(id, vertical, sizes, min_size)`: a bar at the cursor, as thick as the item spacing (at least 2
   !< pixels), across the available width (`vertical`: the panes one above the other) or down the available height,
   !< moving size between the two panes (`SplitterBehavior`, hover extent 4, delay 0.04 s); true when dragged.
   type(ui_context), intent(inout) :: ctx      !< Context.
   character(len=*), intent(in)    :: str_id   !< Identifier.
   logical,          intent(in)    :: vertical !< The panes one above the other.
   real(real64),     intent(inout) :: sizes(2) !< The panes' sizes [pixels].
   real(real64),     intent(in)    :: min_size !< A pane's least size [pixels] (< 0: the frame height).
   logical                         :: changed  !< Dragged.
   endfunction ui_fig_splitter

   module function ui_fig_tool_button(ctx, label, icon, width, height, selected, accent) result(clicked)
   !< `fig_tool_button(label, icon, width, height, selected, accent)`: a workspace button, `icon` at 1.8 font sizes
   !< above the label (up to `##`), on a rounded framed button (`Button("##" label)`) shaded under the pointer; selected,
   !< framed and tinted in the accent colour (`accent(4) < 0`: the style's `CheckMark`), the icon in it. A width or a
   !< height <= 0: the default (as wide as the label and 1.2 font sizes, at least 4.6; the icon's room and 2 font sizes
   !< high). True on the frame it is clicked.
   type(ui_context), intent(inout) :: ctx       !< Context.
   character(len=*), intent(in)    :: label     !< Label (shown up to `##`, hashed whole after `##`).
   character(len=*), intent(in)    :: icon      !< Icon (UTF-8).
   real(real64),     intent(in)    :: width     !< Width [pixels] (<= 0: the default).
   real(real64),     intent(in)    :: height    !< Height [pixels] (<= 0: the default).
   logical,          intent(in)    :: selected  !< Framed and tinted in the accent.
   real(real64),     intent(in)    :: accent(4) !< Accent r, g, b (`accent(4) < 0`: the style's `CheckMark`).
   logical                         :: clicked   !< Clicked.
   endfunction ui_fig_tool_button

   module function drag_range_i32(ctx, label, lo, hi, speed, vmin, vmax, format, flags) result(changed)
   !< `fig_drag_range` of `S32` (`int32`) ends.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int32),   intent(inout)        :: lo, hi  !< The range's ends.
   real(c_float),    intent(in)           :: speed   !< Change per pixel dragged.
   integer(int32),   intent(in)           :: vmin    !< Lower bound of the lower end.
   integer(int32),   intent(in)           :: vmax    !< Upper bound of the upper end.
   character(len=*), intent(in), optional :: format  !< printf format (default: the data type's).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< An end changed.
   endfunction drag_range_i32

   module function drag_range_i64(ctx, label, lo, hi, speed, vmin, vmax, format, flags) result(changed)
   !< `fig_drag_range` of `S64` (`int64`) ends.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   integer(int64),   intent(inout)        :: lo, hi  !< The range's ends.
   real(c_float),    intent(in)           :: speed   !< Change per pixel dragged.
   integer(int64),   intent(in)           :: vmin    !< Lower bound of the lower end.
   integer(int64),   intent(in)           :: vmax    !< Upper bound of the upper end.
   character(len=*), intent(in), optional :: format  !< printf format (default: the data type's).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< An end changed.
   endfunction drag_range_i64

   module function drag_range_r32(ctx, label, lo, hi, speed, vmin, vmax, format, flags) result(changed)
   !< `fig_drag_range` of `Float` (`real32`) ends.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real32),     intent(inout)        :: lo, hi  !< The range's ends.
   real(c_float),    intent(in)           :: speed   !< Change per pixel dragged.
   real(real32),     intent(in)           :: vmin    !< Lower bound of the lower end.
   real(real32),     intent(in)           :: vmax    !< Upper bound of the upper end.
   character(len=*), intent(in), optional :: format  !< printf format (default: the data type's).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< An end changed.
   endfunction drag_range_r32

   module function drag_range_r64(ctx, label, lo, hi, speed, vmin, vmax, format, flags) result(changed)
   !< `fig_drag_range` of `Double` (`real64`) ends.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(real64),     intent(inout)        :: lo, hi  !< The range's ends.
   real(c_float),    intent(in)           :: speed   !< Change per pixel dragged.
   real(real64),     intent(in)           :: vmin    !< Lower bound of the lower end.
   real(real64),     intent(in)           :: vmax    !< Upper bound of the upper end.
   character(len=*), intent(in), optional :: format  !< printf format (default: the data type's).
   integer(int32),   intent(in), optional :: flags   !< Slider flags (default 0).
   logical                                :: changed !< An end changed.
   endfunction drag_range_r64

   module function ui_fig_list_box(ctx, label, current, items, height) result(changed)
   !< `fig_list_box(label, current, items, height)`: a list box (`BeginListBox`) of the items (each trimmed of its
   !< trailing blanks), `height` pixels high (0: up to 7 rows and a quarter; < 0: the available less it), the rows out of
   !< view clipped (the current one always submitted), each a selectable under its index's ID; true when an item is
   !< picked (`current` set to it, the list box marked edited).
   type(ui_context), intent(inout) :: ctx      !< Context.
   character(len=*), intent(in)    :: label    !< Label.
   integer(int32),   intent(inout) :: current  !< The current item, 0-based (any other value: none).
   character(len=*), intent(in)    :: items(:) !< Items.
   real(real64),     intent(in)    :: height   !< Height [pixels] (0: the default).
   logical                         :: changed  !< An item picked.
   endfunction ui_fig_list_box

   module subroutine ui_fig_canvas(ctx, str_id, width, height, ev)
   !< `fig_canvas(id, width, height, 0, ev)`: an area at the cursor (a width or a height <= 0: the available space plus
   !< it, at least 1) taking the three mouse buttons (`InvisibleButton`) and the wheel while hovered or held
   !< (`SetItemKeyOwner`), and its event of the frame.
   type(ui_context),      intent(inout) :: ctx    !< Context.
   character(len=*),      intent(in)    :: str_id !< Identifier.
   real(real64),          intent(in)    :: width  !< Width [pixels].
   real(real64),          intent(in)    :: height !< Height [pixels].
   type(ui_canvas_event), intent(out)   :: ev     !< Its event.
   endsubroutine ui_fig_canvas

   module function ui_set_item_key_owner(ctx, key, flags) result(owned)
   !< `SetItemKeyOwner(key, flags)`: the last item (an ID) takes the key while it is hovered (`ImGuiInputFlags_CondHovered`)
   !< or active (`_CondActive`; neither given: both), unless another owner holds it (`TestKeyOwner`); the lock flags
   !< passed on to `SetKeyOwner`. True when it took it.
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in)           :: key   !< `ImGuiKey` (a key, a mouse button or wheel, a modifier).
   integer(int32),   intent(in), optional :: flags !< `ImGuiInputFlags`: the conditions and the lock flags (default 0).
   logical                                :: owned !< The key taken.
   endfunction ui_set_item_key_owner

   module function ui_fig_dnd_source(ctx, type, payload, dragging, preview) result(status)
   !< `fig_dnd_source`: the last item (with an ID or not: `SourceAllowNullID`) a drag source of the text `payload`
   !< under `type` (copied while dragged), `preview` (absent: the payload) shown under the pointer; `dragging` while
   !< it is dragged. Status 2 (nothing done) for a type of no or more than 32 characters or starting with `_` (Dear
   !< ImGui's own).
   type(ui_context), intent(inout)        :: ctx      !< Context.
   character(len=*), intent(in)           :: type     !< Type of the payload.
   character(len=*), intent(in)           :: payload  !< Payload.
   logical,          intent(out)          :: dragging !< Dragged this frame.
   character(len=*), intent(in), optional :: preview  !< Text under the pointer.
   integer(int32)                         :: status   !< Status (0 done, 2 a bad type).
   endfunction ui_fig_dnd_source

   module function ui_fig_dnd_target(ctx, type, n) result(status)
   !< `fig_dnd_target`: the last item a drop target of payloads of `type`; `n` the length of the payload delivered
   !< this frame (kept: `ui_fig_dnd_payload` reads it), -1 when none is. Status 2 (nothing done) for a bad type.
   type(ui_context), intent(inout) :: ctx    !< Context.
   character(len=*), intent(in)    :: type   !< Type accepted.
   integer(int32),   intent(out)   :: n      !< Payload length, -1 when nothing is delivered.
   integer(int32)                  :: status !< Status (0 done, 2 a bad type).
   endfunction ui_fig_dnd_target

   module subroutine ui_fig_dnd_payload(payload)
   !< `fig_dnd_payload`: the payload delivered last, its first `len(payload)` bytes copied into `payload` (the rest of
   !< it untouched), then forgotten.
   character(len=*), intent(inout) :: payload !< Payload.
   endsubroutine ui_fig_dnd_payload

   module function ui_fig_dnd_dragging(ctx, type) result(dragging)
   !< `fig_dnd_dragging`: a payload of `type` is being dragged (anywhere).
   type(ui_context), intent(in) :: ctx      !< Context.
   character(len=*), intent(in) :: type     !< Type.
   logical                      :: dragging !< Dragged.
   endfunction ui_fig_dnd_dragging

   module function ui_fig_dnd_type_error(type, who) result(msg)
   !< The native layer's message for a type `ui_fig_dnd_source` (`who` `ig_drag_source`) or `ui_fig_dnd_target`
   !< (`ig_drop_target`) refuses ('' for a good one).
   character(len=*), intent(in)  :: type !< Type.
   character(len=*), intent(in)  :: who  !< The public procedure.
   character(len=:), allocatable :: msg  !< Message.
   endfunction ui_fig_dnd_type_error

   module function ui_fig_align_begin(ctx, id, where) result(begun)
   !< `fig_align_begin(id, where)` (`ig_align_begin`): a group begun after the cursor moved right by the space left on
   !< the line (`UI_ALIGN_RIGHT`: all of it, `UI_ALIGN_CENTRE`: half), less the group's width on the previous frame,
   !< kept in the window's state storage under `id`'s ID (none on the first frame: the group starts at the cursor); the
   !< cursor moved as `Indent` moves it. Another `where`: the group begun, not moved. Outside a frame: nothing begun,
   !< false (the native function's `FIG_ERR_STATE`). Always paired with `ui_fig_align_end`; groups left open by an
   !< earlier frame are forgotten.
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: id    !< Name of the group, unique in its window.
   integer(int32),   intent(in)    :: where !< `UI_ALIGN_CENTRE` or `UI_ALIGN_RIGHT`.
   logical                         :: begun !< Begun (a frame is open).
   endfunction ui_fig_align_begin

   module subroutine ui_fig_align_end(ctx, redraw)
   !< `fig_align_end()` (`ig_align_end`): the group ended; its width (the item's) kept for the next frame when it is
   !< the first or changed by more than half a pixel, `redraw` then true (the native layer asks for one more frame,
   !< `frames_at_least(1)`, which draws the group where it belongs).
   type(ui_context), intent(inout)         :: ctx    !< Context.
   logical,          intent(out), optional :: redraw !< One more frame wanted.
   endsubroutine ui_fig_align_end

   module subroutine ui_fig_align_next(ctx, width, where)
   !< `fig_align_next(width, where)` (`ig_align_next`): the cursor moved right for an item `width` pixels wide to be
   !< centred (`UI_ALIGN_CENTRE`) or right-aligned (`UI_ALIGN_RIGHT`) in the space left on the line; nothing when the
   !< item is wider than the space, for another `where`, or outside a frame.
   type(ui_context), intent(inout) :: ctx   !< Context.
   real(real64),     intent(in)    :: width !< Width of the next item [pixels].
   integer(int32),   intent(in)    :: where !< `UI_ALIGN_CENTRE` or `UI_ALIGN_RIGHT`.
   endsubroutine ui_fig_align_next
endinterface
endmodule figure_ui_widgets_figure
