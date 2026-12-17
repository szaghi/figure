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
use figure_cimgui_enums, only : ImGuiCol_Text, ImGuiCol_TextLink, ImGuiCol_Separator, ImGuiCol_SeparatorHovered,      &
                                ImGuiCol_SeparatorActive, ImGuiCol_Button, ImGuiCol_ButtonHovered, ImGuiCol_ButtonActive, &
                                ImGuiCol_Border, ImGuiCol_CheckMark, ImGuiItemFlags_NoNav, ImGuiMouseCursor_Hand,       &
                                ImGuiMouseCursor_ResizeNS, ImGuiMouseCursor_ResizeEW, ImGuiButtonFlags_MouseButtonLeft, &
                                ImGuiButtonFlags_MouseButtonRight, ImGuiButtonFlags_MouseButtonMiddle, &
                                ImGuiDragDropFlags_SourceAllowNullID
use figure_cimgui_core_enums, only : ImGuiButtonFlags_FlattenChildren
use figure_ui_atlas, only : atlas_baked
use figure_ui_clipper, only : ui_list_clipper, ui_clipper_begin, ui_clipper_include_item, ui_clipper_step
use figure_ui_context
use figure_ui_dragdrop, only : ui_begin_drag_drop_source, ui_set_drag_drop_payload, ui_end_drag_drop_source, &
                               ui_begin_drag_drop_target, ui_accept_drag_drop_payload, ui_end_drag_drop_target, &
                               ui_get_drag_drop_payload
use figure_ui_drawlist, only : ui_dl_add_rect_filled, ui_dl_add_line_h
use figure_ui_font, only : text_size
use figure_ui_io, only : io_mouse_pos_valid
use figure_ui_items, only : ui_items_name_last
use figure_ui_keys, only : ui_key_set_owner, ui_key_test_owner
use figure_ui_layout, only : ui_begin_group, ui_end_group, ui_calc_item_width, ui_pop_item_width, ui_get_frame_height, &
                             ui_push_multi_items_widths, ui_same_line, ui_text_item, ui_invisible_button,             &
                             ui_get_text_line_height_with_spacing
use figure_ui_popup, only : ui_set_item_default_focus, ui_begin_popup_context_item, ui_end_popup
use figure_ui_menu, only : ui_menu_item
use figure_ui_window, only : ui_set_item_tooltip
use figure_ui_render, only : ui_color_u32, ui_color_vec_u32, ui_render_nav_cursor, ui_render_text, ui_add_text
use figure_ui_scalar, only : UI_SLIDER_FLAGS_READ_ONLY
use figure_ui_storage, only : storage_get_float, storage_set_float
use figure_ui_widgets, only : ui_button, ui_text
use figure_ui_widgets_basic, only : ui_selectable, ui_color_convert_hsv_to_rgb
use figure_ui_widgets_color, only : ui_color_convert_rgb_to_hsv
use figure_ui_widgets_combo, only : ui_begin_list_box, ui_end_list_box
use figure_ui_widgets_value, only : ui_drag_scalar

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
integer(int32), parameter :: ALIGN_FIRST = 8_int32     !< Aligned groups of the first allocation.
integer(int32), parameter :: COND_HOVERED = 4194304_int32 !< ImGuiInputFlags_CondHovered (1 << 22).
integer(int32), parameter :: COND_ACTIVE = 8388608_int32  !< ImGuiInputFlags_CondActive (1 << 23).
integer(int32), parameter :: DND_OK = 0_int32            !< The native layer's FIG_OK.
integer(int32), parameter :: DND_ERR_ARGUMENT = 2_int32  !< The native layer's FIG_ERR_ARGUMENT.
integer(int32), parameter :: DND_TYPE_MAX = 32_int32     !< A payload type's length at most (Dear ImGui's).

integer(int8),    allocatable, save :: dnd_bytes(:)            !< A source's text as bytes (grown, never shrunk).
character(len=:), allocatable, save :: dnd_delivered           !< The last payload delivered (grown, never shrunk).
integer(int32),                save :: dnd_n_delivered = 0_int32 !< ... its length [bytes] (0: none, or read).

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

contains
   ! Dear ImGui's

   function ui_text_link(ctx, label) result(pressed)
   !< `TextLink(label)`: the label (up to `##`) as a link: underlined, in the style's `TextLink` colour (its value
   !< raised and its hue shifted while hovered or held), the hand cursor over it; true when clicked.
   type(ui_context), intent(inout) :: ctx      !< Context.
   character(len=*), intent(in)    :: label    !< Label (shown up to `##`, hashed whole).
   logical                         :: pressed  !< Clicked.
   real(c_float)                   :: pos(2)   !< Position.
   real(c_float)                   :: sz(2)    !< Size.
   real(c_float)                   :: bb(4)    !< Rect.
   real(c_float)                   :: tc(4)    !< Text colour.
   real(c_float)                   :: lc(4)    !< Line colour.
   real(c_float)                   :: kept(4)  !< The style's text colour kept.
   real(c_float)                   :: h, s, v  !< Hue, saturation, value.
   real(c_float)                   :: line_y   !< The line's ordinate.
   integer(int32)                  :: w, id, n !< Window, ID, label shown.
   integer(int32)                  :: bk       !< The font's bake at its size.
   logical                         :: hovered  !< Hovered.
   logical                         :: held     !< Held.

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   id = ui_window_get_id(ctx%windows(w), label)
   n = ui_find_rendered_text_end(label)
   pos = [ctx%windows(w)%cursor_pos(1), ctx%windows(w)%cursor_pos(2) + ctx%windows(w)%curr_line_text_base_offset]
   sz = ui_calc_text_size(ctx, label(1:n))
   bb = [pos(1), pos(2), pos(1) + sz(1), pos(2) + sz(2)]
   call ui_item_size(ctx, sz(1), sz(2), 0.0_c_float)
   if (.not. ui_item_add(ctx, bb, id)) return
   pressed = ui_button_behavior(ctx, bb, id, hovered, held)
   call ui_render_nav_cursor(ctx, bb, id)
   if (hovered) call ui_set_mouse_cursor(ctx, int(ImGuiMouseCursor_Hand, int32))
   tc = ctx%style%colors(:, ImGuiCol_TextLink)
   lc = tc
   call ui_color_convert_rgb_to_hsv(tc(1), tc(2), tc(3), h, s, v)
   if (held .or. hovered) then
      if (held) then
         v = im_saturate(v + 0.4_c_float)
      else
         v = im_saturate(v + 0.3_c_float)
      endif
      h = c_fmodf(h + 0.02_c_float, 1.0_c_float)
   endif
   call ui_color_convert_hsv_to_rgb(h, s, v, tc(1), tc(2), tc(3))
   v = im_saturate(v - 0.20_c_float)
   call ui_color_convert_hsv_to_rgb(h, s, v, lc(1), lc(2), lc(3))
   bk = atlas_baked(ctx%atlas, ctx%font, ctx%font_size)
   line_y = bb(4) + im_floor(ctx%atlas%baked(bk)%descent * (ctx%font_size / ctx%atlas%baked(bk)%size) * 0.20_c_float)
   call ui_dl_add_line_h(ctx%windows(ctx%windows(w)%dl_window)%draw_list, bb(1), bb(3), line_y, ui_color_vec_u32(ctx, lc), &
                         1.0_c_float * real(int(ctx%style%main_scale, int32), c_float), 0_c_int)
   kept = ctx%style%colors(:, ImGuiCol_Text)
   ctx%style%colors(:, ImGuiCol_Text) = u32_to_float4(ui_color_vec_u32(ctx, tc))
   call ui_render_text(ctx, bb(1), bb(2), label(1:n), .false.)
   ctx%style%colors(:, ImGuiCol_Text) = kept
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, label, ctx%last_item_status) ! G3 H8
   endfunction ui_text_link

   function ui_text_link_open_url(ctx, label, url, copy_link) result(pressed)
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
   logical                                 :: picked    !< `Copy Link` picked.
   logical                                 :: opened    !< The platform's result (unused, as Dear ImGui's).

   pressed = ui_text_link(ctx, label)
   if (pressed .and. associated(ctx%open_in_shell)) then
      if (present(url)) then
         opened = ctx%open_in_shell(url)
      else
         opened = ctx%open_in_shell(label)
      endif
   endif
   if (present(url)) then
      call ui_set_item_tooltip(ctx, "Open '" // url // "'")
   else
      call ui_set_item_tooltip(ctx, "Open '" // label // "'")
   endif
   picked = .false.
   if (ui_begin_popup_context_item(ctx)) then
      picked = ui_menu_item(ctx, 'Copy Link###CopyLink')
      if (picked .and. associated(ctx%set_clipboard_text)) then
         if (present(url)) then
            call ctx%set_clipboard_text(url)
         else
            call ctx%set_clipboard_text(label)
         endif
      endif
      call ui_end_popup(ctx)
   endif
   if (present(copy_link)) copy_link = picked
   endfunction ui_text_link_open_url

   function ui_splitter_behavior(ctx, bb, id, axis, size1, size2, min_size1, min_size2, hover_extend, &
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
   real(c_float)                            :: bi(4), br(4)           !< Interaction and render rects.
   real(c_float)                            :: ext, delay, md, m1, m2 !< Extent, delay, mouse delta, largest deltas.
   integer(c_int32_t)                       :: bgc, col               !< Colours.
   integer(int32)                           :: w, k                   !< Window, axis component.
   logical                                  :: hovered                !< Hovered.

   held = .false.
   w = ctx%current_window
   ext = 0.0_c_float
   if (present(hover_extend)) ext = hover_extend
   delay = 0.0_c_float
   if (present(hover_visibility_delay)) delay = hover_visibility_delay
   bgc = 0_c_int32_t
   if (present(bg_col)) bgc = bg_col
   if (.not. ui_item_add(ctx, bb, id, int(ImGuiItemFlags_NoNav, int32))) return
   bi = bb
   if (axis == UI_AXIS_Y) then
      bi(2) = bi(2) - ext
      bi(4) = bi(4) + ext
   else
      bi(1) = bi(1) - ext
      bi(3) = bi(3) + ext
   endif
   if (ui_button_behavior(ctx, bi, id, hovered, held, int(ImGuiButtonFlags_FlattenChildren, int32))) continue
   if (hovered) ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HOVERED_RECT)
   if (held) then
      call splitter_cursor()
   elseif (hovered) then
      if (ctx%hovered_id_previous_frame == id) then
         if (ctx%hovered_id_timer >= delay) call splitter_cursor()
      endif
   endif
   br = bb
   if (held) then
      k = axis + 1_int32
      md = (ctx%io%mouse_pos(k) - ctx%active_id_click_offset(k)) - bi(k)
      m1 = max(0.0_c_float, size1 - min_size1)
      m2 = max(0.0_c_float, size2 - min_size2)
      if (md < -m1) md = -m1
      if (md > m2) md = m2
      if (md /= 0.0_c_float) then
         size1 = max(size1 + md, min_size1)
         size2 = max(size2 - md, min_size2)
         br(k) = br(k) + md
         br(k + 2_int32) = br(k + 2_int32) + md
         call ui_mark_item_edited(ctx, id)
      endif
   endif
   associate(l => ctx%windows(ctx%windows(w)%dl_window)%draw_list)
   if (iand(ishft(bgc, -24), 255_c_int32_t) /= 0_c_int32_t) &
      call ui_dl_add_rect_filled(l, br(1), br(2), br(3), br(4), bgc, 0.0_c_float, 0_c_int)
   if (held) then
      col = ui_color_u32(ctx, ImGuiCol_SeparatorActive)
   elseif (hovered .and. ctx%hovered_id_timer >= delay) then
      col = ui_color_u32(ctx, ImGuiCol_SeparatorHovered)
   else
      col = ui_color_u32(ctx, ImGuiCol_Separator)
   endif
   call ui_dl_add_rect_filled(l, br(1), br(2), br(3), br(4), col, 0.0_c_float, 0_c_int)
   endassociate
   contains
      subroutine splitter_cursor()
      !< The resize cursor of the axis.

      if (axis == UI_AXIS_Y) then
         call ui_set_mouse_cursor(ctx, int(ImGuiMouseCursor_ResizeNS, int32))
      else
         call ui_set_mouse_cursor(ctx, int(ImGuiMouseCursor_ResizeEW, int32))
      endif
      endsubroutine splitter_cursor
   endfunction ui_splitter_behavior

   ! FIGURE's own

   function ui_fig_splitter(ctx, str_id, vertical, sizes, min_size) result(changed)
   !< `fig_splitter(id, vertical, sizes, min_size)`: a bar at the cursor, as thick as the item spacing (at least 2
   !< pixels), across the available width (`vertical`: the panes one above the other) or down the available height,
   !< moving size between the two panes (`SplitterBehavior`, hover extent 4, delay 0.04 s); true when dragged.
   type(ui_context), intent(inout) :: ctx      !< Context.
   character(len=*), intent(in)    :: str_id   !< Identifier.
   logical,          intent(in)    :: vertical !< The panes one above the other.
   real(real64),     intent(inout) :: sizes(2) !< The panes' sizes [pixels].
   real(real64),     intent(in)    :: min_size !< A pane's least size [pixels] (< 0: the frame height).
   logical                         :: changed  !< Dragged.
   real(c_float)                   :: p(2), av(2), bb(4) !< Cursor, available space, bar.
   real(c_float)                   :: t, a, b, m !< Thickness, sizes, least size.
   integer(int32)                  :: w, id    !< Window, ID.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   id = ui_window_get_id(ctx%windows(w), str_id)
   p = ctx%windows(w)%cursor_pos
   av = ui_get_content_region_avail(ctx)
   if (vertical) then
      t = max(2.0_c_float, ctx%style%item_spacing(2))
      bb = [p(1), p(2), p(1) + av(1), p(2) + t]
   else
      t = max(2.0_c_float, ctx%style%item_spacing(1))
      bb = [p(1), p(2), p(1) + t, p(2) + max(av(2), t)]
   endif
   call ui_item_size(ctx, bb(3) - bb(1), bb(4) - bb(2), 0.0_c_float)
   a = real(sizes(1), c_float)
   b = real(sizes(2), c_float)
   if (min_size >= 0.0_real64) then
      m = real(min_size, c_float)
   else
      m = ui_get_frame_height(ctx)
   endif
   if (vertical) then
      if (ui_splitter_behavior(ctx, bb, id, UI_AXIS_Y, a, b, m, m, 4.0_c_float, 0.04_c_float)) continue
   else
      if (ui_splitter_behavior(ctx, bb, id, UI_AXIS_X, a, b, m, m, 4.0_c_float, 0.04_c_float)) continue
   endif
   if (a /= real(sizes(1), c_float) .or. b /= real(sizes(2), c_float)) then
      sizes = [real(a, real64), real(b, real64)]
      changed = .true.
   endif
   endfunction ui_fig_splitter

   function ui_fig_tool_button(ctx, label, icon, width, height, selected, accent) result(clicked)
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
   real(c_float)                   :: fs, icon_px, bw, bh !< Font size, icon size, button size.
   real(c_float)                   :: ts(2), isz(2), at(2) !< Label size, icon size, the button's corner.
   real(c_float)                   :: acc(4), ink(4)       !< Accent, text colour.
   real(c_float)                   :: kv(2), kc(4, 4)      !< Style variables and colours kept.
   integer(int32)                  :: n                    !< Label shown.

   fs = ctx%font_size
   n = ui_find_rendered_text_end(label)
   ts = ui_calc_text_size(ctx, label(1:n))
   icon_px = 1.8_c_float * fs
   if (width > 0.0_real64) then
      bw = real(width, c_float)
   else
      bw = max(4.6_c_float * fs, ts(1) + 1.2_c_float * fs)
   endif
   if (height > 0.0_real64) then
      bh = real(height, c_float)
   else
      bh = icon_px + 2.0_c_float * fs
   endif
   if (accent(4) < 0.0_real64) then
      acc = ctx%style%colors(:, ImGuiCol_CheckMark)
   else
      acc = [real(accent(1), c_float), real(accent(2), c_float), real(accent(3), c_float), 1.0_c_float]
   endif
   ink = ctx%style%colors(:, ImGuiCol_Text)
   kv = [ctx%style%frame_rounding, ctx%style%frame_border_size]
   kc(:, 1) = ctx%style%colors(:, ImGuiCol_Button)
   kc(:, 2) = ctx%style%colors(:, ImGuiCol_ButtonHovered)
   kc(:, 3) = ctx%style%colors(:, ImGuiCol_ButtonActive)
   kc(:, 4) = ctx%style%colors(:, ImGuiCol_Border)
   ctx%style%frame_rounding = 0.35_c_float * fs
   if (selected) then
      ctx%style%frame_border_size = 2.0_c_float * max(1.0_c_float, fs / 15.0_c_float)
      ctx%style%colors(:, ImGuiCol_Button) = [acc(1), acc(2), acc(3), 0.22_c_float]
      ctx%style%colors(:, ImGuiCol_ButtonHovered) = [acc(1), acc(2), acc(3), 0.32_c_float]
      ctx%style%colors(:, ImGuiCol_ButtonActive) = [acc(1), acc(2), acc(3), 0.42_c_float]
      ctx%style%colors(:, ImGuiCol_Border) = acc
   else
      ctx%style%frame_border_size = 1.0_c_float * max(1.0_c_float, fs / 15.0_c_float)
      ctx%style%colors(:, ImGuiCol_Button) = [ink(1), ink(2), ink(3), 0.0_c_float]
      ctx%style%colors(:, ImGuiCol_ButtonHovered) = [ink(1), ink(2), ink(3), 0.10_c_float]
      ctx%style%colors(:, ImGuiCol_ButtonActive) = [ink(1), ink(2), ink(3), 0.18_c_float]
   endif
   clicked = ui_button(ctx, '##' // label, bw, bh)
   call ui_items_name_last(ctx, label(1:n)) ! G3 H8: its name for paths, the label it draws itself
   ctx%style%colors(:, ImGuiCol_Button) = kc(:, 1)
   ctx%style%colors(:, ImGuiCol_ButtonHovered) = kc(:, 2)
   ctx%style%colors(:, ImGuiCol_ButtonActive) = kc(:, 3)
   ctx%style%colors(:, ImGuiCol_Border) = kc(:, 4)
   ctx%style%frame_rounding = kv(1)
   ctx%style%frame_border_size = kv(2)
   at = ctx%last_item_rect(1:2)
   if (ctx%font <= 0_int32) return
   isz = 0.0_c_float
   if (len(icon) > 0) then
      isz = text_size(ctx%atlas, ctx%font, icon_px, FLT_MAX, 0.0_c_float, icon)
      call ui_atlas_sync(ctx)
   endif
   if (selected) then
      call ui_add_text(ctx, at(1) + 0.5_c_float * (bw - isz(1)), at(2) + 0.3_c_float * fs, ui_color_vec_u32(ctx, acc), icon, &
                       icon_px)
   else
      call ui_add_text(ctx, at(1) + 0.5_c_float * (bw - isz(1)), at(2) + 0.3_c_float * fs, ui_color_vec_u32(ctx, ink), icon, &
                       icon_px)
   endif
   call ui_add_text(ctx, at(1) + 0.5_c_float * (bw - ts(1)), at(2) + bh - 1.45_c_float * fs, ui_color_vec_u32(ctx, ink), &
                    label(1:n), fs)
   endfunction ui_fig_tool_button

   function drag_range_i32(ctx, label, lo, hi, speed, vmin, vmax, format, flags) result(changed)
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
   integer(int32)                         :: bound   !< The other end's bound.
   integer(int32)                         :: f, fe   !< Flags, an end's flags.

   changed = .false.
   f = 0_int32
   if (present(flags)) f = flags
   if (.not. range_begin(ctx, label)) return
   bound = hi
   if (hi > vmax) bound = vmax
   fe = f
   if (vmin == bound) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   changed = ui_drag_scalar(ctx, '##min', lo, speed, vmin, bound, format, fe)
   call range_next(ctx)
   bound = lo
   if (lo < vmin) bound = vmin
   fe = f
   if (bound == vmax) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   if (ui_drag_scalar(ctx, '##max', hi, speed, bound, vmax, format, fe)) changed = .true.
   call range_end(ctx, label)
   endfunction drag_range_i32

   function drag_range_i64(ctx, label, lo, hi, speed, vmin, vmax, format, flags) result(changed)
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
   integer(int64)                         :: bound   !< The other end's bound.
   integer(int32)                         :: f, fe   !< Flags, an end's flags.

   changed = .false.
   f = 0_int32
   if (present(flags)) f = flags
   if (.not. range_begin(ctx, label)) return
   bound = hi
   if (hi > vmax) bound = vmax
   fe = f
   if (vmin == bound) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   changed = ui_drag_scalar(ctx, '##min', lo, speed, vmin, bound, format, fe)
   call range_next(ctx)
   bound = lo
   if (lo < vmin) bound = vmin
   fe = f
   if (bound == vmax) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   if (ui_drag_scalar(ctx, '##max', hi, speed, bound, vmax, format, fe)) changed = .true.
   call range_end(ctx, label)
   endfunction drag_range_i64

   function drag_range_r32(ctx, label, lo, hi, speed, vmin, vmax, format, flags) result(changed)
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
   real(real32)                           :: bound   !< The other end's bound.
   integer(int32)                         :: f, fe   !< Flags, an end's flags.

   changed = .false.
   f = 0_int32
   if (present(flags)) f = flags
   if (.not. range_begin(ctx, label)) return
   bound = hi
   if (hi > vmax) bound = vmax
   fe = f
   if (.not. (vmin < bound .or. vmin > bound)) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY) ! DataTypeCompare: 0
   changed = ui_drag_scalar(ctx, '##min', lo, speed, vmin, bound, format, fe)
   call range_next(ctx)
   bound = lo
   if (lo < vmin) bound = vmin
   fe = f
   if (.not. (bound < vmax .or. bound > vmax)) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   if (ui_drag_scalar(ctx, '##max', hi, speed, bound, vmax, format, fe)) changed = .true.
   call range_end(ctx, label)
   endfunction drag_range_r32

   function drag_range_r64(ctx, label, lo, hi, speed, vmin, vmax, format, flags) result(changed)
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
   real(real64)                           :: bound   !< The other end's bound.
   integer(int32)                         :: f, fe   !< Flags, an end's flags.

   changed = .false.
   f = 0_int32
   if (present(flags)) f = flags
   if (.not. range_begin(ctx, label)) return
   bound = hi
   if (hi > vmax) bound = vmax
   fe = f
   if (.not. (vmin < bound .or. vmin > bound)) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY) ! DataTypeCompare: 0
   changed = ui_drag_scalar(ctx, '##min', lo, speed, vmin, bound, format, fe)
   call range_next(ctx)
   bound = lo
   if (lo < vmin) bound = vmin
   fe = f
   if (.not. (bound < vmax .or. bound > vmax)) fe = ior(f, UI_SLIDER_FLAGS_READ_ONLY)
   if (ui_drag_scalar(ctx, '##max', hi, speed, bound, vmax, format, fe)) changed = .true.
   call range_end(ctx, label)
   endfunction drag_range_r64

   function range_begin(ctx, label) result(go)
   !< A range's start: the label's ID pushed, a group begun, the item width split in two (false: the window skips).
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: label !< Label.
   logical                         :: go    !< Drawn.
   integer(int32)                  :: w     !< Window.

   w = ui_write_window(ctx)
   go = .not. ctx%windows(w)%skip_items
   if (.not. go) return
   call ui_push_id(ctx, label)
   call ui_begin_group(ctx)
   call ui_push_multi_items_widths(ctx, 2_int32, ui_calc_item_width(ctx))
   endfunction range_begin

   subroutine range_next(ctx)
   !< Between a range's drags: the first's width popped, the second on the same line.
   type(ui_context), intent(inout) :: ctx !< Context.

   call ui_pop_item_width(ctx)
   call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
   endsubroutine range_next

   subroutine range_end(ctx, label)
   !< A range's end: the second's width popped, the label (`TextEx`) on the same line, the group ended, the ID popped.
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: label !< Label.

   call ui_pop_item_width(ctx)
   call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
   call ui_text_item(ctx, label(1:ui_find_rendered_text_end(label)))
   call ui_end_group(ctx)
   call ui_pop_id(ctx)
   endsubroutine range_end

   function ui_fig_list_box(ctx, label, current, items, height) result(changed)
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
   type(ui_list_clipper)           :: clip     !< Clipper.
   real(c_float)                   :: row, h   !< Row height, list box height.
   integer(int32)                  :: count, i !< Items, item.
   logical                         :: chosen   !< The item is the current one.

   changed = .false.
   count = size(items, kind=int32)
   row = ui_get_text_line_height_with_spacing(ctx)
   if (height /= 0.0_real64) then
      h = real(height, c_float)
   else
      h = im_trunc(row * (real(min(count, 7_int32), c_float) + 0.25_c_float) + ctx%style%frame_padding(2) * 2.0_c_float)
   endif
   if (.not. ui_begin_list_box(ctx, label, 0.0_c_float, h)) return
   call ui_clipper_begin(clip, ctx, count, row)
   if (current >= 0_int32 .and. current < count) call ui_clipper_include_item(clip, current)
   do while (ui_clipper_step(clip, ctx))
      do i = clip%display_start, clip%display_end - 1_int32
         chosen = i == current
         call ui_push_id_int(ctx, i)
         if (ui_selectable(ctx, items(i + 1_int32)(1:len_trim(items(i + 1_int32))), chosen)) then
            current = i
            changed = .true.
         endif
         if (chosen) call ui_set_item_default_focus(ctx)
         call ui_pop_id(ctx)
      enddo
   enddo
   call ui_end_list_box(ctx)
   if (changed) call ui_mark_item_edited(ctx, ctx%last_item_id)
   endfunction ui_fig_list_box

   subroutine ui_fig_canvas(ctx, str_id, width, height, ev)
   !< `fig_canvas(id, width, height, 0, ev)`: an area at the cursor (a width or a height <= 0: the available space plus
   !< it, at least 1) taking the three mouse buttons (`InvisibleButton`) and the wheel while hovered or held
   !< (`SetItemKeyOwner`), and its event of the frame.
   type(ui_context),      intent(inout) :: ctx    !< Context.
   character(len=*),      intent(in)    :: str_id !< Identifier.
   real(real64),          intent(in)    :: width  !< Width [pixels].
   real(real64),          intent(in)    :: height !< Height [pixels].
   type(ui_canvas_event), intent(out)   :: ev     !< Its event.
   real(c_float)                        :: av(2), p0(2), p1(2), wh(2) !< Available space, corners, size.
   integer(int32)                       :: b      !< Button.
   logical                              :: deactivated !< Deactivated this frame.

   av = ui_get_content_region_avail(ctx)
   wh = [real(width, c_float), real(height, c_float)]
   if (wh(1) <= 0.0_c_float) wh(1) = max(1.0_c_float, av(1) + wh(1))
   if (wh(2) <= 0.0_c_float) wh(2) = max(1.0_c_float, av(2) + wh(2))
   p0 = ctx%windows(ctx%current_window)%cursor_pos
   if (ui_invisible_button(ctx, str_id, wh(1), wh(2), int(ior(ior(ImGuiButtonFlags_MouseButtonLeft,                    &
                                                                 ImGuiButtonFlags_MouseButtonRight),                   &
                                                             ImGuiButtonFlags_MouseButtonMiddle), int32))) continue
   call set_item_key_owner(ctx, UI_SLOT_WHEEL_Y)
   call set_item_key_owner(ctx, UI_SLOT_WHEEL_X)
   ev%hovered = ui_is_item_hovered(ctx)
   ev%active = ui_is_item_active(ctx)
   deactivated = ui_is_item_deactivated(ctx)
   do b = 1_int32, 3_int32
      ev%clicked(b) = ui_is_item_clicked(ctx, b - 1_int32)
      ev%double_clicked(b) = ev%hovered
      if (ev%double_clicked(b)) ev%double_clicked(b) = ui_is_mouse_double_clicked(ctx, b - 1_int32)
      ev%down(b) = ev%active
      if (ev%down(b)) ev%down(b) = ui_is_mouse_down(ctx, b - 1_int32)
      ev%released(b) = ev%active .or. deactivated
      if (ev%released(b)) ev%released(b) = ui_is_mouse_released(ctx, b - 1_int32)
   enddo
   do b = 1_int32, 3_int32
      if (ev%down(b) .or. ev%released(b)) then
         ev%drag = ctx%io%mouse_pos - ctx%io%mouse_clicked_pos(:, b - 1_int32)
         exit
      endif
   enddo
   if (ev%active .and. io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))) ev%delta = ctx%io%mouse_delta
   if (ev%hovered) then
      ev%wheel = ctx%io%mouse_wheel
      ev%wheel_h = ctx%io%mouse_wheel_h
   endif
   if (io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))) ev%mouse = ctx%io%mouse_pos - p0
   ev%ctrl = ctx%io%key_ctrl
   ev%shift = ctx%io%key_shift
   ev%alt = ctx%io%key_alt
   ev%super = ctx%io%key_super
   p1 = ctx%last_item_rect(3:4)
   ev%origin = p0
   ev%size = p1 - p0
   endsubroutine ui_fig_canvas

   ! the last item's key

   function ui_set_item_key_owner(ctx, key, flags) result(owned)
   !< `SetItemKeyOwner(key, flags)`: the last item (an ID) takes the key while it is hovered (`ImGuiInputFlags_CondHovered`)
   !< or active (`_CondActive`; neither given: both), unless another owner holds it (`TestKeyOwner`); the lock flags
   !< passed on to `SetKeyOwner`. True when it took it.
   type(ui_context), intent(inout)        :: ctx   !< Context.
   integer(int32),   intent(in)           :: key   !< `ImGuiKey` (a key, a mouse button or wheel, a modifier).
   integer(int32),   intent(in), optional :: flags !< `ImGuiInputFlags`: the conditions and the lock flags (default 0).
   logical                                :: owned !< The key taken.
   integer(int32)                         :: id    !< The last item.
   integer(int32)                         :: f     !< Flags.

   owned = .false.
   id = ctx%last_item_id
   if (id == 0_int32) return
   if (ctx%hovered_id /= id .and. ctx%active_id /= id) return
   f = 0_int32
   if (present(flags)) f = flags
   if (iand(f, ior(COND_HOVERED, COND_ACTIVE)) == 0_int32) f = ior(f, ior(COND_HOVERED, COND_ACTIVE))
   if ((ctx%hovered_id == id .and. iand(f, COND_HOVERED) /= 0_int32) .or. &
       (ctx%active_id == id .and. iand(f, COND_ACTIVE) /= 0_int32)) then
      if (.not. ui_key_test_owner(ctx, key, id)) return
      call ui_key_set_owner(ctx, key, id, iand(f, not(ior(COND_HOVERED, COND_ACTIVE))))
      owned = .true.
   endif
   endfunction ui_set_item_key_owner

   ! FIGURE's drag and drop of text payloads (native/figure_dnd.cpp)

   function ui_fig_dnd_source(ctx, type, payload, dragging, preview) result(status)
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
   integer(int32)                         :: n, k     !< Bytes, counter.

   dragging = .false.
   status = dnd_type_status(type)
   if (status /= DND_OK) return
   if (.not. ui_begin_drag_drop_source(ctx, int(ImGuiDragDropFlags_SourceAllowNullID, int32))) return
   n = len(payload, kind=int32)
   if (.not. allocated(dnd_bytes)) allocate(dnd_bytes(max(64_int32, n)))
   if (size(dnd_bytes, kind=int32) < n) then
      deallocate(dnd_bytes)
      allocate(dnd_bytes(2_int32 * n))
   endif
   do k = 1_int32, n
      dnd_bytes(k) = int(ichar(payload(k:k)), int8)
   enddo
   if (ui_set_drag_drop_payload(ctx, type, dnd_bytes(1:n))) continue
   if (present(preview)) then
      call ui_text(ctx, preview)
   else
      call ui_text(ctx, payload)
   endif
   call ui_end_drag_drop_source(ctx)
   dragging = .true.
   endfunction ui_fig_dnd_source

   function ui_fig_dnd_target(ctx, type, n) result(status)
   !< `fig_dnd_target`: the last item a drop target of payloads of `type`; `n` the length of the payload delivered
   !< this frame (kept: `ui_fig_dnd_payload` reads it), -1 when none is. Status 2 (nothing done) for a bad type.
   type(ui_context), intent(inout) :: ctx    !< Context.
   character(len=*), intent(in)    :: type   !< Type accepted.
   integer(int32),   intent(out)   :: n      !< Payload length, -1 when nothing is delivered.
   integer(int32)                  :: status !< Status (0 done, 2 a bad type).
   integer(int32)                  :: k      !< Byte.

   n = -1_int32
   status = dnd_type_status(type)
   if (status /= DND_OK) return
   if (.not. ui_begin_drag_drop_target(ctx)) return
   if (ui_accept_drag_drop_payload(ctx, type)) then
      n = ctx%dd_payload_data_size
      if (.not. allocated(dnd_delivered)) allocate(character(len=max(64_int32, n)) :: dnd_delivered)
      if (len(dnd_delivered, kind=int32) < n) then
         deallocate(dnd_delivered)
         allocate(character(len=2_int32 * n) :: dnd_delivered)
      endif
      do k = 1_int32, n
         dnd_delivered(k:k) = achar(iand(int(ctx%dd_payload_data(k), int32), 255_int32))
      enddo
      dnd_n_delivered = n
   endif
   call ui_end_drag_drop_target(ctx)
   endfunction ui_fig_dnd_target

   subroutine ui_fig_dnd_payload(payload)
   !< `fig_dnd_payload`: the payload delivered last, its first `len(payload)` bytes copied into `payload` (the rest of
   !< it untouched), then forgotten.
   character(len=*), intent(inout) :: payload !< Payload.
   integer(int32)                  :: k       !< Byte.

   do k = 1_int32, min(len(payload, kind=int32), dnd_n_delivered)
      payload(k:k) = dnd_delivered(k:k)
   enddo
   dnd_n_delivered = 0_int32
   endsubroutine ui_fig_dnd_payload

   function ui_fig_dnd_dragging(ctx, type) result(dragging)
   !< `fig_dnd_dragging`: a payload of `type` is being dragged (anywhere).
   type(ui_context), intent(in) :: ctx      !< Context.
   character(len=*), intent(in) :: type     !< Type.
   logical                      :: dragging !< Dragged.
   integer(int32)               :: n        !< The payload type's length.

   dragging = .false.
   if (.not. ui_get_drag_drop_payload(ctx)) return
   n = len_trim(ctx%dd_payload_data_type, kind=int32)
   if (len(type, kind=int32) /= n) return
   dragging = type == ctx%dd_payload_data_type(1:n)
   endfunction ui_fig_dnd_dragging

   function ui_fig_dnd_type_error(type, who) result(msg)
   !< The native layer's message for a type `ui_fig_dnd_source` (`who` `ig_drag_source`) or `ui_fig_dnd_target`
   !< (`ig_drop_target`) refuses ('' for a good one).
   character(len=*), intent(in)  :: type !< Type.
   character(len=*), intent(in)  :: who  !< The public procedure.
   character(len=:), allocatable :: msg  !< Message.

   msg = ''
   if (len(type) == 0 .or. len(type) > DND_TYPE_MAX) then
      msg = who // ': type ''' // type // ''' must have 1 to 32 characters'
   elseif (type(1:1) == '_') then
      msg = who // ': type ''' // type // ''' starts with ''_'' (Dear ImGui''s own types)'
   endif
   endfunction ui_fig_dnd_type_error

   ! private

   subroutine set_item_key_owner(ctx, slot)
   !< `SetItemKeyOwner(key)` (the default conditions: the last item hovered or active): the key owned by the item.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: slot !< The key's owner slot.
   integer(int32)                  :: id   !< The last item.

   id = ctx%last_item_id
   if (id == 0_int32) return
   if (ctx%hovered_id /= id .and. ctx%active_id /= id) return
   call ui_set_key_owner(ctx, slot, id)
   endsubroutine set_item_key_owner

   pure function dnd_type_status(type) result(status)
   !< `figure_dnd_type_ok`'s test: 0 for a type of 1 to 32 characters not starting with `_`, else 2.
   character(len=*), intent(in) :: type   !< Type.
   integer(int32)               :: status !< Status.

   status = DND_OK
   if (len(type) == 0 .or. len(type) > DND_TYPE_MAX) then
      status = DND_ERR_ARGUMENT
   elseif (type(1:1) == '_') then
      status = DND_ERR_ARGUMENT
   endif
   endfunction dnd_type_status

   ! FIGURE's aligned groups (native/figure_native.cpp's fig_align_*)

   function ui_fig_align_begin(ctx, id, where) result(begun)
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
   integer(int32), allocatable     :: grown(:,:) !< The stack grown (only when full).
   integer(int32)                  :: w     !< Window.
   integer(int32)                  :: key   !< ID.
   real(c_float)                   :: width !< The group's width on the previous frame (-1: none).

   begun = .false.
   if (.not. ctx%within_frame_scope) return
   begun = .true.
   do while (ctx%n_align > 0_int32)
      if (ctx%align_stack(3, ctx%n_align) == ctx%frame_count) exit
      ctx%n_align = ctx%n_align - 1_int32
   enddo
   w = ctx%current_window
   key = ui_get_id(ctx, id)
   width = storage_get_float(ctx%windows(w)%state_storage, key, -1.0_c_float)
   if (width >= 0.0_c_float) call align_shift(ctx, width, where)
   call ui_begin_group(ctx)
   if (.not. allocated(ctx%align_stack)) allocate(ctx%align_stack(3, ALIGN_FIRST))
   if (ctx%n_align >= size(ctx%align_stack, 2, kind=int32)) then
      allocate(grown(3, 2_int32 * ctx%n_align))
      grown(:, 1:ctx%n_align) = ctx%align_stack(:, 1:ctx%n_align)
      call move_alloc(grown, ctx%align_stack)
   endif
   ctx%n_align = ctx%n_align + 1_int32
   ctx%align_stack(:, ctx%n_align) = [w, key, ctx%frame_count]
   endfunction ui_fig_align_begin

   subroutine ui_fig_align_end(ctx, redraw)
   !< `fig_align_end()` (`ig_align_end`): the group ended; its width (the item's) kept for the next frame when it is
   !< the first or changed by more than half a pixel, `redraw` then true (the native layer asks for one more frame,
   !< `frames_at_least(1)`, which draws the group where it belongs).
   type(ui_context), intent(inout)         :: ctx    !< Context.
   logical,          intent(out), optional :: redraw !< One more frame wanted.
   integer(int32)                          :: w      !< Window.
   integer(int32)                          :: key    !< ID.
   integer(int32)                          :: frame  !< Frame it began on.
   real(c_float)                           :: width  !< The group's width.

   if (present(redraw)) redraw = .false.
   call ui_end_group(ctx)
   if (ctx%n_align <= 0_int32) return
   w = ctx%align_stack(1, ctx%n_align)
   key = ctx%align_stack(2, ctx%n_align)
   frame = ctx%align_stack(3, ctx%n_align)
   ctx%n_align = ctx%n_align - 1_int32
   if (frame /= ctx%frame_count) return
   width = ctx%last_item_rect(3) - ctx%last_item_rect(1)
   if (abs(storage_get_float(ctx%windows(w)%state_storage, key, -1.0_c_float) - width) > 0.5_c_float) then
      call storage_set_float(ctx%windows(w)%state_storage, key, width)
      if (present(redraw)) redraw = .true.
   endif
   endsubroutine ui_fig_align_end

   subroutine ui_fig_align_next(ctx, width, where)
   !< `fig_align_next(width, where)` (`ig_align_next`): the cursor moved right for an item `width` pixels wide to be
   !< centred (`UI_ALIGN_CENTRE`) or right-aligned (`UI_ALIGN_RIGHT`) in the space left on the line; nothing when the
   !< item is wider than the space, for another `where`, or outside a frame.
   type(ui_context), intent(inout) :: ctx   !< Context.
   real(real64),     intent(in)    :: width !< Width of the next item [pixels].
   integer(int32),   intent(in)    :: where !< `UI_ALIGN_CENTRE` or `UI_ALIGN_RIGHT`.

   if (.not. ctx%within_frame_scope) return
   call align_shift(ctx, real(width, c_float), where)
   endsubroutine ui_fig_align_next

   subroutine align_shift(ctx, width, where)
   !< The cursor moved right by the space left on the line less `width` (`UI_ALIGN_RIGHT`) or half of it
   !< (`UI_ALIGN_CENTRE`), truncated, when positive (figure_native.cpp's `align_shift`).
   type(ui_context), intent(inout) :: ctx      !< Context.
   real(c_float),    intent(in)    :: width    !< Width to align [pixels].
   integer(int32),   intent(in)    :: where    !< `UI_ALIGN_CENTRE` or `UI_ALIGN_RIGHT`.
   real(c_float)                   :: avail(2) !< Space left.
   real(c_float)                   :: off      !< Shift.
   integer(int32)                  :: w        !< Window.

   if (where /= UI_ALIGN_CENTRE .and. where /= UI_ALIGN_RIGHT) return
   avail = ui_get_content_region_avail(ctx)
   if (where == UI_ALIGN_CENTRE) then
      off = (avail(1) - width) * 0.5_c_float
   else
      off = avail(1) - width
   endif
   w = ctx%current_window
   if (off > 0.0_c_float) ctx%windows(w)%cursor_pos(1) = ctx%windows(w)%cursor_pos(1) + im_trunc(off)
   endsubroutine align_shift

   pure function u32_to_float4(col) result(c)
   !< `ColorConvertU32ToFloat4(col)`: a packed colour's components times 1/255.
   integer(c_int32_t), intent(in) :: col  !< Packed colour (`IM_COL32`: R in the low byte).
   real(c_float)                  :: c(4) !< r, g, b, a.
   real(c_float), parameter       :: S = 1.0_c_float / 255.0_c_float !< 1/255.
   integer(int32)                 :: k    !< Component.

   do k = 1_int32, 4_int32
      c(k) = real(iand(ishft(col, -8_int32 * (k - 1_int32)), 255_c_int32_t), c_float) * S
   enddo
   endfunction u32_to_float4
endmodule figure_ui_widgets_figure
