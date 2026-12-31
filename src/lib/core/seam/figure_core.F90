!< figure_core, the inner seam: what the layers above the core need from it (implementation B, the Fortran core).
module figure_core
!< figure_core, the inner seam: what the layers above the core need from it (implementation B, the Fortran core).
!<
!< szaghi/figure#15 G3 H9: the same module name and public interface as implementation A
!< (v0.9.0's src/paths/imgui/core/figure_core.F90, over Dear ImGui), each procedure over the Fortran core
!< (src/lib/core/, its README) and the seam's one context (figure_core_state's `cs_ctx`). The groups and the
!< procedures' documentation are A's; what B does differently:
!<
!< - **The draw lists are written in place.** A builds the primitives figure_drawlist tessellates in a list of its own
!<   and appends them to Dear ImGui's at the end of an item; B's lists (`ui_draw_list`, figure_ui_drawlist) are
!<   figure_drawlist's, so every primitive goes into the target list at once (`ui_dl_*`, the indices counted in its draw
!<   command) and nothing is pending: `core_draw_end` only binds the list bound before a layer's again. The target is
!<   the current window's list (`window->DrawList`: its `dl_window`'s, bound by `core_draw_begin` as A binds Dear
!<   ImGui's pointer, or at the first drawing call), or the viewport's foreground or background list (`CORE_LAYER_*`,
!<   figure_core_state's `cs_layer`). `core_prim_reserve`, `core_prim_unreserve`, `core_prim_vtx_current` and
!<   `core_prim_list` are the target's own (`dl_reserve` in `core_prim_list()`, the list itself).
!< - **The plot items' runs** (`core_run_reserve`, szaghi/figure#16 D2): the vertices are the target's (`draw_vert`, its
!<   buffer itself); the indices are handed out as Dear ImGui's 16-bit `ImDrawIdx` (the interface A's callers write),
!<   B's being 32-bit: in the target's own 16-bit buffer, the one its draw data hands to a renderer (`l%idx16`, at the
!<   same places as its 32-bit indices), claimed there (figure_ui_drawlist's `ui_dl_idx16_mark`: not converted again,
!<   copied into the 32-bit indices only if the list's indices move) by the next drawing call that is not a run's,
!<   `core_draw_begin` or `core_draw_end`. A run is therefore ended by one of them before the frame is rendered, as
!<   the plot frame's `EndPlot` does.
!< - A text goes through figure_ui_font's `text_add` with the context's font and size (`AddText(pos, col, text)`), the
!<   atlas' texture moved as figure_ui_render's `add_text` moves it.
!< - Not modelled (no caller on the Fortran path, R1 §1.5 DROP): `core_draw_callback` (a program's C callback) and
!<   `core_draw_list` (a Dear ImGui `ImDrawList*`): both stop at `core_b_missing`. `core_want_capture_mouse` sets
!<   nothing (no reader of io.WantCaptureMouse on the path).
!<
!< Coordinates are screen pixels (`real(real64)`, converted to `real(c_float)` as A converts them for Dear ImGui);
!< colours packed `ImU32` in an `integer(int32)`, red in the low byte (`core_color`). No allocation per item: a long
!< polygon only (as A) and the target's 16-bit indices, grown by half, never shrunk.
use, intrinsic :: iso_c_binding, only : c_float, c_funptr, c_int, c_int16_t, c_int32_t, c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_cimgui_enums, only : ImDrawFlags_Closed, ImDrawFlags_AALines, ImGuiInputFlags_Repeat
use figure_core_state, only : core_b_missing, cs_ctx, cs_layer
use figure_drawlist, only : draw_list, draw_vert, dl_prims, dl_reserve, dl_vtx_current
use figure_render, only : render_frame, RENDER_DRAW
use figure_style_engine, only : style_var
use figure_ui_atlas, only : atlas_baked, atlas_find_glyph, ATLAS_MAX_TEXTURES
use figure_ui_context, only : ui_atlas_retarget, ui_atlas_sync, ui_button_behavior, ui_calc_text_size,                    &
                              ui_clear_active_id, ui_get_active_id, ui_get_content_region_avail, ui_get_hovered_id,       &
                              ui_get_id, ui_get_item_rect_max, ui_is_any_item_active, ui_is_any_item_hovered,             &
                              ui_is_item_active, ui_is_item_deactivated, ui_is_item_hovered, ui_is_mouse_clicked,         &
                              ui_is_mouse_double_clicked, ui_is_mouse_down, ui_is_mouse_hovering_rect,                    &
                              ui_is_mouse_released, ui_is_window_hovered, ui_item_add, ui_item_size, ui_keep_alive_id,    &
                              ui_pop_id, ui_pop_item_flag, ui_push_id, ui_push_id_int, ui_push_item_flag,                 &
                              ui_set_active_id, ui_set_mouse_cursor, ui_write_window, ui_begin_disabled, ui_end_disabled
use figure_ui_drawlist, only : ui_draw_list, ui_dl_add_circle, ui_dl_add_circle_filled, ui_dl_add_concave_poly_filled,    &
                               ui_dl_add_convex_poly_filled, ui_dl_add_image, ui_dl_add_line, ui_dl_add_line_h,             &
                               ui_dl_add_line_v, ui_dl_add_polyline, ui_dl_add_rect, ui_dl_add_rect_filled,                 &
                               ui_dl_add_rect_filled_multicolor, ui_dl_add_triangle_filled, ui_dl_add_callback,             &
                               ui_dl_pop_clip_rect, ui_dl_pop_texture, ui_dl_prim_done, ui_dl_push_clip_rect,               &
                               ui_dl_push_texture, ui_dl_vtx_current, ui_dl_idx16_mark, ui_dl_idx16_room,     &
                               ui_dl_prim_unreserve, ui_draw_data_add, ui_draw_data_begin, ui_dl_reset,       &
                               ui_dl_set_pixel_density
use figure_ui_dragdrop, only : ui_accept_drag_drop_payload, ui_begin_drag_drop_target, ui_end_drag_drop_target
use figure_ui_font, only : text_add
use figure_ui_idstack, only : ids_push_override
use figure_ui_io, only : io_get_mouse_drag_delta, io_mouse_pos_valid
use figure_ui_keys, only : ui_is_key_down_ex, ui_is_key_pressed_ex, ui_key_set_owner
use figure_ui_layout, only : ui_begin_group, ui_dummy, ui_end_group, ui_get_cursor_screen_pos, ui_get_frame_height,    &
                             ui_get_window_pos, ui_get_window_size, ui_invisible_button, ui_push_item_width, ui_same_line, &
                             ui_set_cursor_screen_pos
use figure_ui_popup, only : ui_begin_popup, ui_begin_popup_ex, ui_end_popup, ui_open_popup, ui_open_popup_ex
use figure_ui_render, only : ui_add_text, ui_background_draw_list, ui_color_u32, ui_foreground_draw_list, &
                             ui_sampler_callback, ui_texture_of
use figure_ui_stack, only : ui_pop_style_var, ui_push_style_var, ui_style_var_field
use figure_ui_storage, only : storage_get_int, storage_set_int
use figure_ui_style, only : style_get_var
use figure_ui_widgets, only : ui_arrow_button, ui_button, ui_text
use figure_ui_widgets_basic, only : ui_radio_button
use figure_ui_widgets_color, only : ui_color_edit3, ui_color_edit4
use figure_ui_widgets_combo, only : ui_begin_combo, ui_end_combo
use figure_ui_widgets_figure, only : ui_set_item_key_owner
use figure_ui_widgets_value, only : ui_drag_scalar, ui_drag_scalar_n
use figure_ui_window, only : ui_begin, ui_begin_child_id, ui_end, ui_end_child

implicit none
private
public :: core_get_id, core_push_id, core_pop_id
public :: core_item_size, core_item_add, core_button_behavior, core_keep_alive, core_item_hovered, core_item_active
public :: core_active_id, core_hovered_id
public :: core_cursor_screen_pos, core_set_cursor_screen_pos, core_content_region_avail, core_window_pos, core_window_size
public :: core_frame_count, core_time, core_font_size, core_frame_height, core_text_size
public :: core_style_color, core_style_var, core_color
public :: core_mouse_pos, core_mouse_down, core_mouse_clicked, core_mouse_released, core_mouse_hovering_rect
public :: core_key_down, core_key_pressed
public :: core_draw_begin, core_draw_end, core_draw_line, core_draw_rect_filled, core_draw_rect, core_draw_triangle_filled
public :: core_draw_convex_poly_filled, core_draw_polyline, core_draw_circle, core_draw_text, core_draw_image
public :: core_push_clip_rect, core_pop_clip_rect, core_draw_callback
public :: core_draw_line_h, core_draw_line_v, core_line_texture, core_draw_quad_uv
public :: core_font_glyph, core_draw_rect_filled_multicolor
public :: core_io_input, core_mouse_drag_delta, core_mouse_double_clicked, core_mouse_pos_valid, core_window_hovered
public :: core_begin_child, core_end_child, core_begin_group, core_end_group, core_dummy, core_same_line   ! P14
public :: core_begin_disabled, core_end_disabled, core_button, core_color_edit3, core_storage_int, core_set_storage_int
public :: core_any_item_hovered, core_any_item_active, core_set_active_id, core_clear_active_id, core_want_capture_mouse
public :: core_window_hover_state
public :: core_window_id ! G3 step 05
public :: core_set_key_owner, core_set_mouse_cursor, core_push_override_id, core_push_id_int
public :: core_push_item_width, core_push_item_flag, core_pop_item_flag, core_push_style_var, core_pop_style_var
public :: core_drag_double, core_radio_button, core_invisible_button, core_text_unformatted
public :: core_open_popup, core_begin_popup, core_end_popup, core_open_popup_id, core_begin_popup_id
public :: core_style_vec2, core_drop_target, core_end_drop_target, core_window_collapsed
public :: core_white_pixel, core_framebuffer_scale, core_texture_sampling
public :: core_draw_prims, core_delta_time, core_style_color_rgba
public :: core_draw_list
public :: core_draw_concave_poly_filled
public :: core_arrow_button, core_begin_combo, core_end_combo
public :: core_window_skip_items
public :: core_prim_reserve, core_prim_unreserve, core_prim_vtx_current, core_prim_list
public :: core_run_reserve, core_run_unreserve, core_run_vtx_current
public :: CORE_LAYER_WINDOW, CORE_LAYER_FOREGROUND, CORE_LAYER_BACKGROUND, core_draw_vertices  ! szaghi/figure#15 G3
public :: CORE_LAYER_OFFSCREEN, core_offscreen_begin, core_offscreen_frame ! szaghi/figure#17 2.6
public :: core_has_context, core_has_window, core_set_item_key_owner, core_item_deactivated, core_item_rect_max
public :: core_mouse_clicked_pos
public :: core_begin_window, core_end_window, core_color_edit4, core_drag_float ! G3 H7

integer(int32), parameter :: BUF_LEN = 4096_int32 !< A's buffer: labels cut to it where A cuts them.
integer(int32), parameter :: CORE_LAYER_WINDOW = 1_int32     !< The current window's draw list.
integer(int32), parameter :: CORE_LAYER_FOREGROUND = 2_int32 !< The foreground list of its viewport (over every window).
integer(int32), parameter :: CORE_LAYER_BACKGROUND = 3_int32 !< The background list of its viewport (under every window).
integer(int32), parameter :: CORE_LAYER_OFFSCREEN = 4_int32  !< A list of its own, drawn by no frame: a picture's
                                                             !< (`core_offscreen_begin`, `core_offscreen_frame`).
integer(int32), parameter :: TEX_LINES_WIDTH_MAX = 32_int32     !< IM_DRAWLIST_TEX_LINES_WIDTH_MAX.
integer(int32), parameter :: TEX_LINES_DETAILED_WIDTH = 4_int32 !< IM_DRAWLIST_TEX_LINES_DETAILED_WIDTH.
integer(int32), parameter :: TEX_LINES_SAMPLE_COUNT = 4_int32   !< IM_DRAWLIST_TEX_LINES_SAMPLE_COUNT.

integer(int32), save :: bound_w = 0_int32        !< The window whose list `CORE_LAYER_WINDOW` draws into (0: none yet).
logical,        save :: layer_bound = .false.    !< A layer's list is bound (`core_draw_begin(layer)`).
integer(int32), save :: saved_layer = CORE_LAYER_WINDOW !< The target bound before a layer's: its layer ...
integer(int32), save :: saved_w = 0_int32        !< ... and window.
integer(int32), save :: run_from = 0_int32       !< The first place a run's indices wait at (0: none waiting).
integer(int32), save :: run_layer = 0_int32      !< The target of the indices waiting: its layer ...
integer(int32), save :: run_w = 0_int32          !< ... and window.
type(ui_draw_list), target, save :: off_list     !< The offscreen layer's list (`CORE_LAYER_OFFSCREEN`).

contains
   ! IDs

   function core_get_id(label) result(id)
   !< The ID of a label in the current ID stack (`##` and `###` as Dear ImGui reads them).
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: id    !< ID (`ImGuiID`, an unsigned 32-bit value in its bits).

   id = ui_get_id(cs_ctx, label)
   endfunction core_get_id

   subroutine core_push_id(label)
   !< Push a label on the ID stack.
   character(len=*), intent(in) :: label !< Label.

   call ui_push_id(cs_ctx, label)
   endsubroutine core_push_id

   subroutine core_pop_id()
   !< Pop the ID stack.

   call ui_pop_id(cs_ctx)
   endsubroutine core_pop_id

   subroutine core_push_override_id(id)
   !< Push an ID on the ID stack as it is, not hashed (`PushOverrideID`).
   integer(int32), intent(in) :: id !< ID.

   call ids_push_override(cs_ctx%windows(cs_ctx%current_window)%ids, id)
   endsubroutine core_push_override_id

   subroutine core_push_id_int(i)
   !< Push an integer on the ID stack (`PushID(int)`: its own hash, not a string's).
   integer(int32), intent(in) :: i !< Integer.

   call ui_push_id_int(cs_ctx, i)
   endsubroutine core_push_id_int

   ! items

   subroutine core_item_size(w, h, baseline)
   !< Reserve an item's room in the layout (`ItemSize`), its text baseline `baseline` pixels from its top (default:
   !< none, -1).
   real(real64), intent(in)           :: w, h     !< Size [pixels].
   real(real64), intent(in), optional :: baseline !< Text baseline [pixels].

   if (present(baseline)) then
      call ui_item_size(cs_ctx, real(w, c_float), real(h, c_float), real(baseline, c_float))
   else
      call ui_item_size(cs_ctx, real(w, c_float), real(h, c_float), -1.0_c_float)
   endif
   endsubroutine core_item_size

   function core_item_add(x0, y0, x1, y1, id) result(visible)
   !< Register an item of ID `id` on the rectangle (x0, y0)-(x1, y1) (`ItemAdd`): false when clipped (draw nothing).
   real(real64),   intent(in) :: x0, y0, x1, y1 !< Rectangle [pixels].
   integer(int32), intent(in) :: id             !< ID (0: an item without one).
   logical                    :: visible        !< Not clipped.

   visible = ui_item_add(cs_ctx, rect(x0, y0, x1, y1), id)
   endfunction core_item_add

   function core_button_behavior(x0, y0, x1, y1, id, hovered, held, flags) result(pressed)
   !< A button's behaviour on the rectangle (`ButtonBehavior`): pressed this frame, and whether it is hovered and held.
   real(real64),   intent(in)            :: x0, y0, x1, y1 !< Rectangle [pixels].
   integer(int32), intent(in)            :: id             !< The item's ID.
   logical,        intent(out)           :: hovered        !< Hovered.
   logical,        intent(out)           :: held           !< Held.
   integer(int32), intent(in), optional  :: flags          !< `ImGuiButtonFlags` (default 0).
   logical                               :: pressed        !< Pressed.
   integer(int32)                        :: f              !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   pressed = ui_button_behavior(cs_ctx, rect(x0, y0, x1, y1), id, hovered, held, f)
   endfunction core_button_behavior

   subroutine core_keep_alive(id)
   !< Keep an ID alive this frame without an item (`KeepAliveID`).
   integer(int32), intent(in) :: id !< ID.

   call ui_keep_alive_id(cs_ctx, id)
   endsubroutine core_keep_alive

   function core_item_hovered() result(yes)
   !< The last item is hovered.
   logical :: yes !< Hovered.

   yes = ui_is_item_hovered(cs_ctx, 0_int32)
   endfunction core_item_hovered

   function core_item_active() result(yes)
   !< The last item is active.
   logical :: yes !< Active.

   yes = ui_is_item_active(cs_ctx)
   endfunction core_item_active

   function core_item_deactivated() result(yes)
   !< The last item was active on the previous frame and is not any more (`IsItemDeactivated`).
   logical :: yes !< Deactivated.

   yes = ui_is_item_deactivated(cs_ctx)
   endfunction core_item_deactivated

   subroutine core_item_rect_max(x, y)
   !< The last item's bottom-right corner [screen pixels] (`GetItemRectMax`).
   real(real64), intent(out) :: x, y !< Corner.
   real(c_float)             :: p(2) !< Corner.

   p = ui_get_item_rect_max(cs_ctx)
   x = real(p(1), real64)
   y = real(p(2), real64)
   endsubroutine core_item_rect_max

   subroutine core_set_item_key_owner(key)
   !< The last item takes a key while it is hovered or active (`SetItemKeyOwner(key)`: the wheel kept from the
   !< window's scroll).
   integer(int32), intent(in) :: key !< `ImGuiKey`.

   if (ui_set_item_key_owner(cs_ctx, key)) continue
   endsubroutine core_set_item_key_owner

   function core_has_context() result(yes)
   !< Dear ImGui's context exists (`GetCurrentContext`): B's, made by `core_context_create`.
   logical :: yes !< A context.

   yes = allocated(cs_ctx)
   endfunction core_has_context

   function core_window_id() result(id)
   !< The current window's ID (`GetCurrentWindow()->ID`; 0 outside a window).
   integer(int32) :: id !< ID (`ImGuiID` bits).
   integer(int32) :: w  !< The window.

   id = 0_int32
   w = ui_write_window(cs_ctx)
   if (w > 0_int32) id = cs_ctx%windows(w)%id
   endfunction core_window_id

   function core_has_window() result(yes)
   !< A context and a current window, without marking the window as written (`GetCurrentWindowRead`).
   logical :: yes !< A window.

   yes = .false.
   if (.not. allocated(cs_ctx)) return
   yes = cs_ctx%current_window > 0_int32
   endfunction core_has_window

   function core_active_id() result(id)
   !< The active item's ID (0: none).
   integer(int32) :: id !< ID.

   id = ui_get_active_id(cs_ctx)
   endfunction core_active_id

   function core_hovered_id() result(id)
   !< The hovered item's ID (0: none).
   integer(int32) :: id !< ID.

   id = ui_get_hovered_id(cs_ctx)
   endfunction core_hovered_id

   ! the window and the frame

   subroutine core_cursor_screen_pos(x, y)
   !< The layout cursor [screen pixels].
   real(real64), intent(out) :: x, y !< Position.
   real(c_float)             :: p(2) !< Position.

   p = ui_get_cursor_screen_pos(cs_ctx)
   x = real(p(1), real64)
   y = real(p(2), real64)
   endsubroutine core_cursor_screen_pos

   subroutine core_set_cursor_screen_pos(x, y)
   !< Move the layout cursor [screen pixels].
   real(real64), intent(in) :: x, y !< Position.

   call ui_set_cursor_screen_pos(cs_ctx, real(x, c_float), real(y, c_float))
   endsubroutine core_set_cursor_screen_pos

   subroutine core_content_region_avail(w, h)
   !< The room left in the window from the cursor [pixels].
   real(real64), intent(out) :: w, h !< Size.
   real(c_float)             :: p(2) !< Size.

   p = ui_get_content_region_avail(cs_ctx)
   w = real(p(1), real64)
   h = real(p(2), real64)
   endsubroutine core_content_region_avail

   subroutine core_window_pos(x, y)
   !< The current window's position [screen pixels].
   real(real64), intent(out) :: x, y !< Position.
   real(c_float)             :: p(2) !< Position.

   p = ui_get_window_pos(cs_ctx)
   x = real(p(1), real64)
   y = real(p(2), real64)
   endsubroutine core_window_pos

   subroutine core_window_size(w, h)
   !< The current window's size [pixels].
   real(real64), intent(out) :: w, h !< Size.
   real(c_float)             :: p(2) !< Size.

   p = ui_get_window_size(cs_ctx)
   w = real(p(1), real64)
   h = real(p(2), real64)
   endsubroutine core_window_size

   function core_frame_count() result(n)
   !< Frames since the start.
   integer(int32) :: n !< Frames.

   n = cs_ctx%frame_count
   endfunction core_frame_count

   function core_time() result(t)
   !< Time since the start [s].
   real(real64) :: t !< Time.

   t = cs_ctx%io%time
   endfunction core_time

   function core_font_size() result(s)
   !< The current font's size [pixels].
   real(real64) :: s !< Size.

   s = real(cs_ctx%font_size, real64)
   endfunction core_font_size

   function core_frame_height() result(h)
   !< The height of a framed item (font size and frame padding) [pixels].
   real(real64) :: h !< Height.

   h = real(ui_get_frame_height(cs_ctx), real64)
   endfunction core_frame_height

   subroutine core_text_size(text, w, h, hide_after_hash)
   !< The size of a text in the current font [pixels] (`hide_after_hash`: the part before `##` only, default false).
   character(len=*), intent(in)           :: text            !< Text (UTF-8).
   real(real64),     intent(out)          :: w, h            !< Size.
   logical,          intent(in), optional :: hide_after_hash !< Measure the part before `##`.
   real(c_float)                          :: p(2)            !< Size.
   logical                                :: hide            !< Cut at `##`.

   hide = .false.
   if (present(hide_after_hash)) hide = hide_after_hash
   p = ui_calc_text_size(cs_ctx, text, hide, -1.0_c_float)
   w = real(p(1), real64)
   h = real(p(2), real64)
   endsubroutine core_text_size

   ! style colours

   function core_style_color(idx, alpha_mul) result(col)
   !< A style colour (`ImGuiCol_*`) as a packed colour, its alpha times the style's and `alpha_mul` (default 1).
   integer(int32), intent(in)           :: idx       !< Colour (`ImGuiCol_*`).
   real(real64),   intent(in), optional :: alpha_mul !< Alpha factor.
   integer(int32)                       :: col       !< Packed colour.
   real(c_float)                        :: a         !< Alpha factor.

   a = 1.0_c_float
   if (present(alpha_mul)) a = real(alpha_mul, c_float)
   col = int(ui_color_u32(cs_ctx, int(idx, c_int), a), int32)
   endfunction core_style_color

   function core_drop_target(x0, y0, x1, y1, type, payload, n) result(open)
   !< A drop target on a rectangle (ImPlot's `BeginDragDropTargetPlot`, `...Axis`, `...Legend`: Dear ImGui's
   !< `BeginDragDropTargetCustom`, here an item without an ID on it, `ItemAdd`, then `BeginDragDropTarget`, which the
   !< public API gives), and when open the payload of `type` accepted (`AcceptDragDropPayload`, drawing the target's
   !< highlight): `n` its length on the frame it is delivered (`payload` then allocated and holding it: a frame of a
   !< drop only), else -1 and `payload` untouched. End it with `core_end_drop_target` when true.
   real(real64),     intent(in)    :: x0, y0, x1, y1 !< Rectangle [pixels].
   character(len=*), intent(in)    :: type           !< Payload type (at most 32 characters).
   character(len=:), allocatable, intent(inout) :: payload !< The payload delivered.
   integer(int32),   intent(out)   :: n              !< Its length, or -1.
   logical                         :: open           !< The target opened: end it.
   integer(int32)                  :: k              !< Counter.

   n = -1_int32
   open = .false.
   if (.not. ui_item_add(cs_ctx, rect(x0, y0, x1, y1), 0_int32)) return
   open = ui_begin_drag_drop_target(cs_ctx)
   if (.not. open) return
   if (.not. ui_accept_drag_drop_payload(cs_ctx, type(1:min(len(type), BUF_LEN)))) return
   n = cs_ctx%dd_payload_data_size
   if (allocated(payload)) deallocate(payload)
   allocate(character(len=max(n, 0_int32)) :: payload)
   do k = 1_int32, n
      payload(k:k) = achar(iand(int(cs_ctx%dd_payload_data(k), int32), 255_int32))
   enddo
   endfunction core_drop_target

   function core_window_collapsed() result(yes)
   !< The current window skips its items (`ImGuiWindow::SkipItems`, through `core_window_skip_items`): collapsed, or
   !< hidden for its first frames while an auto-resizing window measures itself, as ImPlot's BeginPlot tests.
   logical :: yes !< Items skipped.

   yes = core_window_skip_items()
   endfunction core_window_collapsed

   subroutine core_end_drop_target()
   !< `EndDragDropTarget` (after `core_drop_target` returned true).

   call ui_end_drag_drop_target(cs_ctx)
   endsubroutine core_end_drop_target

   subroutine core_style_vec2(idx, x, y)
   !< A pair of the style by its `ImGuiStyleVar` (`GetStyleVarInfo(idx)->GetVarPtr(&GetStyle())`): the style's field
   !< of that variable (figure_ui_stack's `ui_style_var_field`).
   integer(int32), intent(in)  :: idx  !< `ImGuiStyleVar` of an `ImVec2` (`ImGuiStyleVar_ItemInnerSpacing`, ...).
   real(real64),   intent(out) :: x, y !< Its components.
   real(c_float)               :: v(2) !< Its value.

   call style_get_var(cs_ctx%style, ui_style_var_field(idx), v)
   x = real(v(1), real64)
   y = real(v(2), real64)
   endsubroutine core_style_vec2

   subroutine core_style_var(name, values, n)
   !< A style variable by its `ImGuiStyle` name (`'FramePadding'`, `'FrameRounding'`, ...): its value(s) and how many
   !< (1, or 2 for a pair; 0 for an unknown name).
   character(len=*), intent(in)  :: name      !< Name.
   real(real64),     intent(out) :: values(2) !< Values.
   integer(int32),   intent(out) :: n         !< 1 or 2 (0: unknown).
   real(real64)                  :: v(2)      !< Values.
   integer(c_int)                :: c         !< Their number.
   integer(c_int)                :: s         !< Status (an unknown name: n = 0).

   v = 0.0_real64 ! the style engine's reading, as A's (the engine reads the style through figure_core_style)
   c = 0_c_int
   s = style_var(0_c_int, name(1:len_trim(name)), 0_c_int, v, c)
   values = v
   n = int(c, int32)
   endsubroutine core_style_var

   pure function core_color(r, g, b, a) result(col)
   !< A colour [0, 1] packed as Dear ImGui packs it (`ColorConvertFloat4ToU32`: each channel saturated, times 255,
   !< rounded half up; red in the low byte, alpha in the high one).
   real(real64), intent(in) :: r, g, b, a !< Channels.
   integer(int32)           :: col        !< Packed colour.
   integer(int64)           :: u          !< Unsigned value.

   u = ior(ior(byte(r), ishft(byte(g), 8)), ior(ishft(byte(b), 16), ishft(byte(a), 24)))
   if (u >= 2147483648_int64) u = u - 4294967296_int64
   col = int(u, int32)
   contains
      pure function byte(x) result(v)
      !< A channel as a byte (`IM_F32_TO_INT8_SAT`, in C float).
      real(real64), intent(in) :: x !< Channel.
      integer(int64)           :: v !< Byte.

      v = int(min(max(real(x, c_float), 0.0_c_float), 1.0_c_float) * 255.0_c_float + 0.5_c_float, int64)
      endfunction byte
   endfunction core_color

   ! input

   subroutine core_mouse_pos(x, y)
   !< The pointer [screen pixels].
   real(real64), intent(out) :: x, y !< Position.

   x = real(cs_ctx%io%mouse_pos(1), real64)
   y = real(cs_ctx%io%mouse_pos(2), real64)
   endsubroutine core_mouse_pos

   function core_mouse_down(button) result(yes)
   !< A mouse button (0 left, 1 right, 2 middle) is down.
   integer(int32), intent(in) :: button !< Button.
   logical                    :: yes    !< Down.

   yes = ui_is_mouse_down(cs_ctx, button)
   endfunction core_mouse_down

   function core_mouse_clicked(button) result(yes)
   !< A mouse button was clicked this frame.
   integer(int32), intent(in) :: button !< Button.
   logical                    :: yes    !< Clicked.

   yes = ui_is_mouse_clicked(cs_ctx, button, .false.)
   endfunction core_mouse_clicked

   function core_mouse_released(button) result(yes)
   !< A mouse button was released this frame.
   integer(int32), intent(in) :: button !< Button.
   logical                    :: yes    !< Released.

   yes = ui_is_mouse_released(cs_ctx, button)
   endfunction core_mouse_released

   subroutine core_mouse_clicked_pos(button, x, y)
   !< Where a mouse button (0 left, 1 right, 2 middle, 3, 4) was last pressed [screen pixels] (io.MouseClickedPos).
   integer(int32), intent(in)  :: button !< Button.
   real(real64),   intent(out) :: x, y   !< Position.

   x = real(cs_ctx%io%mouse_clicked_pos(1, button), real64)
   y = real(cs_ctx%io%mouse_clicked_pos(2, button), real64)
   endsubroutine core_mouse_clicked_pos

   function core_mouse_hovering_rect(x0, y0, x1, y1, clip) result(yes)
   !< The pointer is in the rectangle (and in the current clip rectangle, `clip` default true).
   real(real64), intent(in)           :: x0, y0, x1, y1 !< Rectangle [pixels].
   logical,      intent(in), optional :: clip           !< Clipped by the clip rectangle.
   logical                            :: yes            !< Hovering.
   logical                            :: c              !< Clipped.

   c = .true.
   if (present(clip)) c = clip
   yes = ui_is_mouse_hovering_rect(cs_ctx, real(x0, c_float), real(y0, c_float), real(x1, c_float), real(y1, c_float), c)
   endfunction core_mouse_hovering_rect

   function core_key_down(key) result(yes)
   !< A key (`ImGuiKey_*`) is down.
   integer(int32), intent(in) :: key !< Key.
   logical                    :: yes !< Down.

   yes = ui_is_key_down_ex(cs_ctx, key)
   endfunction core_key_down

   function core_key_pressed(key, repeat) result(yes)
   !< A key was pressed this frame (`repeat`: the key's repeats too, default true).
   integer(int32), intent(in)           :: key    !< Key.
   logical,        intent(in), optional :: repeat !< Count repeats.
   logical                              :: yes    !< Pressed.
   logical                              :: r      !< Count repeats.

   r = .true.
   if (present(repeat)) r = repeat
   if (r) then
      yes = ui_is_key_pressed_ex(cs_ctx, key, int(ImGuiInputFlags_Repeat, int32))
   else
      yes = ui_is_key_pressed_ex(cs_ctx, key, 0_int32)
   endif
   endfunction core_key_pressed

   subroutine core_io_input(dx, dy, wheel, wheel_h, drag_max_sqr, key_mods, drag_drop)
   !< The input state of this frame no C API function gives (Dear ImGui's io and context): the mouse's delta, the
   !< wheels, each button's squared travel since its click, the key mods (`ImGuiMod_*` bits), a drag and drop active.
   real(real64),   intent(out) :: dx, dy          !< io.MouseDelta [pixels].
   real(real64),   intent(out) :: wheel, wheel_h  !< io.MouseWheel, MouseWheelH.
   real(real64),   intent(out) :: drag_max_sqr(5) !< io.MouseDragMaxDistanceSqr [pixels^2].
   integer(int32), intent(out) :: key_mods        !< io.KeyMods.
   logical,        intent(out) :: drag_drop       !< g.DragDropActive.

   dx = real(cs_ctx%io%mouse_delta(1), real64)
   dy = real(cs_ctx%io%mouse_delta(2), real64)
   wheel = real(cs_ctx%io%mouse_wheel, real64)
   wheel_h = real(cs_ctx%io%mouse_wheel_h, real64)
   drag_max_sqr = real(cs_ctx%io%mouse_drag_max_distance_sqr(0:4), real64)
   key_mods = cs_ctx%io%key_mods
   drag_drop = cs_ctx%drag_drop_active
   endsubroutine core_io_input

   subroutine core_mouse_drag_delta(button, dx, dy, lock)
   !< The mouse's travel since the button was clicked, while it is down or on its release frame, once it passed `lock`
   !< pixels (`GetMouseDragDelta(button, lock)`; default -1: io.MouseDragThreshold).
   integer(int32), intent(in)           :: button !< Button (0 left, 1 right, 2 middle).
   real(real64),   intent(out)          :: dx, dy !< Travel [pixels].
   real(real64),   intent(in), optional :: lock   !< Lock threshold [pixels].
   real(c_float)                        :: d(2)   !< Travel.
   real(c_float)                        :: l      !< Threshold.

   l = -1.0_c_float
   if (present(lock)) l = real(lock, c_float)
   d = io_get_mouse_drag_delta(cs_ctx%io, button, l)
   dx = real(d(1), real64)
   dy = real(d(2), real64)
   endsubroutine core_mouse_drag_delta

   function core_mouse_double_clicked(button) result(yes)
   !< A button double-clicked on this frame (`IsMouseDoubleClicked`).
   integer(int32), intent(in) :: button !< Button.
   logical                    :: yes    !< Double-clicked.

   yes = ui_is_mouse_double_clicked(cs_ctx, button)
   endfunction core_mouse_double_clicked

   function core_mouse_pos_valid() result(yes)
   !< The pointer's position is known (`IsMousePosValid`).
   logical :: yes !< Valid.

   yes = io_mouse_pos_valid(cs_ctx%io%mouse_pos(1), cs_ctx%io%mouse_pos(2))
   endfunction core_mouse_pos_valid

   function core_window_hovered(flags) result(yes)
   !< The current window is hovered (`IsWindowHovered`).
   integer(int32), intent(in), optional :: flags !< `ImGuiHoveredFlags` (default 0).
   logical                              :: yes   !< Hovered.
   integer(int32)                       :: f     !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   yes = ui_is_window_hovered(cs_ctx, f)
   endfunction core_window_hovered

   subroutine core_set_key_owner(key, id)
   !< Take a key for an ID on this frame (`SetKeyOwner(key, id, 0)`: the wheel kept from the window's scroll).
   integer(int32), intent(in) :: key !< `ImGuiKey`.
   integer(int32), intent(in) :: id  !< Owner ID.

   call ui_key_set_owner(cs_ctx, key, id, 0_int32)
   endsubroutine core_set_key_owner

   subroutine core_set_mouse_cursor(cursor)
   !< The mouse cursor's shape for this frame (`SetMouseCursor`).
   integer(int32), intent(in) :: cursor !< `ImGuiMouseCursor`.

   call ui_set_mouse_cursor(cs_ctx, cursor)
   endsubroutine core_set_mouse_cursor

   subroutine core_push_item_width(width)
   !< `PushItemWidth`, as ImPlot calls it (no FIGURE scope: the window's end pops it).
   real(real64), intent(in) :: width !< Width [pixels].

   call ui_push_item_width(cs_ctx, real(width, c_float))
   endsubroutine core_push_item_width

   subroutine core_push_item_flag(flag, on)
   !< `PushItemFlag`.
   integer(int32), intent(in) :: flag !< `ImGuiItemFlags`.
   logical,        intent(in) :: on   !< Set.

   call ui_push_item_flag(cs_ctx, flag, on)
   endsubroutine core_push_item_flag

   subroutine core_pop_item_flag()
   !< `PopItemFlag`.

   call ui_pop_item_flag(cs_ctx)
   endsubroutine core_pop_item_flag

   subroutine core_push_style_var(idx, x, y)
   !< `PushStyleVar` of a float (`x`) or a vector (`x`, `y`).
   integer(int32), intent(in)           :: idx !< `ImGuiStyleVar`.
   real(real64),   intent(in)           :: x   !< Value (first component).
   real(real64),   intent(in), optional :: y   !< Second component.
   real(c_float)                        :: v(2) !< Pair.

   if (present(y)) then
      v(1) = real(x, c_float)
      v(2) = real(y, c_float)
      call ui_push_style_var(cs_ctx, idx, v)
   else
      call ui_push_style_var(cs_ctx, idx, real(x, c_float))
   endif
   endsubroutine core_push_style_var

   subroutine core_pop_style_var(count)
   !< `PopStyleVar`.
   integer(int32), intent(in), optional :: count !< Variables (default 1).

   if (present(count)) then
      call ui_pop_style_var(cs_ctx, count)
   else
      call ui_pop_style_var(cs_ctx, 1_int32)
   endif
   endsubroutine core_pop_style_var

   function core_drag_double(label, v, speed, vmin, vmax, format, flags) result(changed)
   !< `DragScalar` of a double (ImPlot's `DragFloat<double>`).
   character(len=*), intent(in)    :: label  !< Label.
   real(real64),     intent(inout) :: v      !< Value.
   real(real64),     intent(in)    :: speed  !< Speed (as a float).
   real(real64),     intent(in)    :: vmin   !< Minimum.
   real(real64),     intent(in)    :: vmax   !< Maximum.
   character(len=*), intent(in)    :: format !< printf format.
   integer(int32),   intent(in)    :: flags  !< `ImGuiSliderFlags`.
   logical                         :: changed !< Changed.

   changed = ui_drag_scalar(cs_ctx, label, v, real(speed, c_float), vmin, vmax, format, flags)
   endfunction core_drag_double

   function core_arrow_button(id, dir, w, h) result(pressed)
   !< `ArrowButtonEx(id, dir, ImVec2(w, h), 0)`: a button with an arrow, of a given size (ImPlot's date picker).
   character(len=*), intent(in) :: id      !< ID (`##...`).
   integer(int32),   intent(in) :: dir     !< `ImGuiDir`.
   real(real64),     intent(in) :: w, h    !< Size [pixels].
   logical                      :: pressed !< Clicked this frame.

   pressed = ui_arrow_button(cs_ctx, id(1:min(len(id), BUF_LEN)), dir, real(w, c_float), real(h, c_float), 0_int32)
   endfunction core_arrow_button

   function core_begin_combo(label, preview, flags) result(open)
   !< `BeginCombo(label, preview, flags)`; when true, its lines (`ig_selectable`), then `core_end_combo`.
   character(len=*), intent(in) :: label   !< Label.
   character(len=*), intent(in) :: preview !< The text shown closed.
   integer(int32),   intent(in) :: flags   !< `ImGuiComboFlags`.
   logical                      :: open    !< Open.

   if (len(label) + 1 + len(preview) > BUF_LEN) error stop 'figure_core: core_begin_combo: texts too long'
   open = ui_begin_combo(cs_ctx, label, preview, flags)
   endfunction core_begin_combo

   subroutine core_end_combo()
   !< `EndCombo` (after `core_begin_combo` returned true).

   call ui_end_combo(cs_ctx)
   endsubroutine core_end_combo

   function core_window_skip_items() result(yes)
   !< The current window skips its items (`ImGuiWindow::SkipItems`): collapsed, or hidden for its first frames while an
   !< auto-resizing window measures itself (what `IsWindowCollapsed` does not tell). ImPlot's `BeginPlot` and
   !< `BeginSubplots` return false then.
   logical :: yes !< Skipped.

   yes = .false.
   if (.not. allocated(cs_ctx)) return
   if (cs_ctx%current_window <= 0_int32) return
   yes = cs_ctx%windows(cs_ctx%current_window)%skip_items
   endfunction core_window_skip_items

   function core_radio_button(label, active) result(pressed)
   !< `RadioButton(label, active)`.
   character(len=*), intent(in) :: label   !< Label.
   logical,          intent(in) :: active  !< Selected.
   logical                      :: pressed !< Pressed.

   pressed = ui_radio_button(cs_ctx, label, active)
   endfunction core_radio_button

   function core_invisible_button(id, w, h, flags) result(pressed)
   !< `InvisibleButton(id, (w, h), flags)`.
   character(len=*), intent(in)           :: id      !< ID.
   real(real64),     intent(in)           :: w, h    !< Size [pixels].
   integer(int32),   intent(in), optional :: flags   !< `ImGuiButtonFlags` (default 0: the left button).
   logical                                :: pressed !< Pressed.
   integer(int32)                         :: f       !< Flags.

   f = 0_int32
   if (present(flags)) f = flags
   pressed = ui_invisible_button(cs_ctx, id, real(w, c_float), real(h, c_float), f)
   endfunction core_invisible_button

   subroutine core_text_unformatted(text)
   !< `TextUnformatted`.
   character(len=*), intent(in) :: text !< Text.

   call ui_text(cs_ctx, text)
   endsubroutine core_text_unformatted

   subroutine core_open_popup(id)
   !< `OpenPopup(id)` (ImPlot's context menus: Dear ImGui's call, without FIGURE's scope record of `ig_open_popup`).
   character(len=*), intent(in) :: id !< Popup id.

   call ui_open_popup(cs_ctx, id, 0_int32)
   endsubroutine core_open_popup

   function core_begin_popup(id) result(open)
   !< `BeginPopup(id, 0)`, every frame (ImPlot's context menus; `ig_begin_popup` without FIGURE's scope record: end it
   !< with `core_end_popup`, only when true).
   character(len=*), intent(in) :: id   !< Popup id.
   logical                      :: open !< Open.

   open = ui_begin_popup(cs_ctx, id, 0_int32)
   endfunction core_begin_popup

   subroutine core_open_popup_id(id)
   !< `OpenPopupEx(id, ImGuiPopupFlags_None)`: the popup of an ID (ImPlot's `BeginLegendPopup`).
   integer(int32), intent(in) :: id !< Popup's ID.

   if (ui_open_popup_ex(cs_ctx, id, 0_int32)) continue
   endsubroutine core_open_popup_id

   function core_begin_popup_id(id, flags) result(open)
   !< `BeginPopupEx(id, flags)`, every frame (ImPlot's `BeginLegendPopup`; end it with `core_end_popup`, only when
   !< true).
   integer(int32), intent(in) :: id    !< Popup's ID.
   integer(int32), intent(in) :: flags !< ImGuiWindowFlags added.
   logical                    :: open  !< Open.

   open = ui_begin_popup_ex(cs_ctx, id, flags)
   endfunction core_begin_popup_id

   subroutine core_end_popup()
   !< `EndPopup` (after `core_begin_popup` returned true).

   call ui_end_popup(cs_ctx)
   endsubroutine core_end_popup

   ! the gradient editor's widgets (szaghi/figure#15 P14: ImGradient and its FIGURE glue)

   function core_begin_child(id, w, h, flags) result(visible)
   !< `BeginChild(id, (w, h), flags, 0)`: a child window of a given ID; `core_end_child` after it, whatever the result.
   integer(int32), intent(in) :: id      !< ID.
   real(real64),   intent(in) :: w, h    !< Size [pixels].
   integer(int32), intent(in) :: flags   !< `ImGuiChildFlags`.
   logical                    :: visible !< Visible.

   visible = ui_begin_child_id(cs_ctx, id, real(w, c_float), real(h, c_float), flags, 0_int32)
   endfunction core_begin_child

   subroutine core_end_child()
   !< `EndChild`.

   call ui_end_child(cs_ctx)
   endsubroutine core_end_child

   subroutine core_begin_group()
   !< `BeginGroup`.

   call ui_begin_group(cs_ctx)
   endsubroutine core_begin_group

   subroutine core_end_group()
   !< `EndGroup`.

   call ui_end_group(cs_ctx)
   endsubroutine core_end_group

   subroutine core_dummy(w, h)
   !< `Dummy((w, h))`: room in the layout, no item.
   real(real64), intent(in) :: w, h !< Size [pixels].

   call ui_dummy(cs_ctx, real(w, c_float), real(h, c_float))
   endsubroutine core_dummy

   subroutine core_same_line()
   !< `SameLine()`.

   call ui_same_line(cs_ctx, 0.0_c_float, -1.0_c_float)
   endsubroutine core_same_line

   subroutine core_begin_disabled(disabled)
   !< `BeginDisabled(disabled)`; `core_end_disabled` after it.
   logical, intent(in) :: disabled !< Disabled.

   call ui_begin_disabled(cs_ctx, disabled)
   endsubroutine core_begin_disabled

   subroutine core_end_disabled()
   !< `EndDisabled`.

   call ui_end_disabled(cs_ctx)
   endsubroutine core_end_disabled

   function core_button(label) result(pressed)
   !< `Button(label)`, of its text's size.
   character(len=*), intent(in) :: label   !< Label.
   logical                      :: pressed !< Pressed.

   pressed = ui_button(cs_ctx, label(1:min(len(label), BUF_LEN)), 0.0_c_float, 0.0_c_float)
   endfunction core_button

   function core_color_edit3(label, rgb, flags) result(changed)
   !< `ColorEdit3(label, rgb, flags)`.
   character(len=*),      intent(in)    :: label   !< Label.
   real(real32), target,  intent(inout) :: rgb(3)  !< Colour (as floats).
   integer(int32),        intent(in)    :: flags   !< `ImGuiColorEditFlags`.
   logical                              :: changed !< Changed.

   changed = ui_color_edit3(cs_ctx, label(1:min(len(label), BUF_LEN)), rgb, flags)
   endfunction core_color_edit3

   ! FIGURE's style editor (szaghi/figure#15 G3 H7)

   function core_begin_window(name, open) result(visible)
   !< `Begin(name, p_open, 0)`: a window; with `open`, a close button that sets it false. `core_end_window` after it,
   !< whatever the result.
   character(len=*), intent(in)              :: name    !< Title (and ID).
   logical,          intent(inout), optional :: open    !< Open (absent: no close button).
   logical                                   :: visible !< Not collapsed nor clipped: its items are to be drawn.

   visible = ui_begin(cs_ctx, name(1:min(len(name), BUF_LEN)), 0_int32, open)
   endfunction core_begin_window

   subroutine core_end_window()
   !< `End` (after `core_begin_window`, whatever it returned).

   call ui_end(cs_ctx)
   endsubroutine core_end_window

   function core_color_edit4(label, rgba, flags) result(changed)
   !< `ColorEdit4(label, rgba, flags)`.
   character(len=*),      intent(in)    :: label   !< Label.
   real(real32), target,  intent(inout) :: rgba(4) !< Colour (as floats).
   integer(int32),        intent(in)    :: flags   !< `ImGuiColorEditFlags`.
   logical                              :: changed !< Changed.

   changed = ui_color_edit4(cs_ctx, label(1:min(len(label), BUF_LEN)), rgba, flags)
   endfunction core_color_edit4

   function core_drag_float(label, n, v, speed, vmin, vmax, format, flags) result(changed)
   !< `n` floats dragged on one line, each in [vmin, vmax]: `DragFloat` (`DragScalar` of `ImGuiDataType_Float`) for one,
   !< `DragFloat2`, ... (`DragScalarN`) for more.
   character(len=*), intent(in)            :: label   !< Label.
   integer(int32),   intent(in)            :: n       !< Components.
   real(real32),     intent(inout), target :: v(n)    !< Values.
   real(real32),     intent(in)            :: speed   !< Speed [per pixel].
   real(real32),     intent(in)            :: vmin    !< Minimum.
   real(real32),     intent(in)            :: vmax    !< Maximum.
   character(len=*), intent(in)            :: format  !< printf format.
   integer(int32),   intent(in)            :: flags   !< `ImGuiSliderFlags`.
   logical                                 :: changed !< Changed.

   if (n == 1_int32) then
      changed = ui_drag_scalar(cs_ctx, label, v(1), speed, vmin, vmax, format, flags)
   else
      changed = ui_drag_scalar_n(cs_ctx, label, v, speed, vmin, vmax, format, flags)
   endif
   endfunction core_drag_float

   function core_storage_int(id, default) result(v)
   !< An integer kept in the current window's storage (`GetStateStorage()->GetInt(id, default)`).
   integer(int32), intent(in) :: id      !< Key.
   integer(int32), intent(in) :: default !< Value when none is kept.
   integer(int32)             :: v       !< Value.

   v = storage_get_int(cs_ctx%windows(cs_ctx%current_window)%state_storage, id, default)
   endfunction core_storage_int

   subroutine core_set_storage_int(id, v)
   !< An integer kept in the current window's storage (`GetStateStorage()->SetInt(id, v)`).
   integer(int32), intent(in) :: id !< Key.
   integer(int32), intent(in) :: v  !< Value.

   call storage_set_int(cs_ctx%windows(cs_ctx%current_window)%state_storage, id, v)
   endsubroutine core_set_storage_int

   ! the gizmos' (szaghi/figure#15 P14: ImGuizmo and its FIGURE glue)

   function core_any_item_hovered() result(yes)
   !< `IsAnyItemHovered`.
   logical :: yes !< An item is hovered.

   yes = ui_is_any_item_hovered(cs_ctx)
   endfunction core_any_item_hovered

   function core_any_item_active() result(yes)
   !< `IsAnyItemActive`.
   logical :: yes !< An item is active.

   yes = ui_is_any_item_active(cs_ctx)
   endfunction core_any_item_active

   subroutine core_set_active_id(id)
   !< `SetActiveID(id, the current window)`.
   integer(int32), intent(in) :: id !< ID.

   call ui_set_active_id(cs_ctx, id, ui_write_window(cs_ctx))
   endsubroutine core_set_active_id

   subroutine core_clear_active_id()
   !< `ClearActiveID`.

   call ui_clear_active_id(cs_ctx)
   endsubroutine core_clear_active_id

   subroutine core_want_capture_mouse()
   !< `SetNextFrameWantCaptureMouse(true)`: nothing on B (no reader of io.WantCaptureMouse on the Fortran path).

   endsubroutine core_want_capture_mouse

   subroutine core_window_hover_state(state, inner)
   !< The current window as ImGuizmo's `IsHoveringWindow` sees it: `state` 1 Dear ImGui's hovered window, 2 no window
   !< hovered, 0 another one; `inner` its inner rectangle (min x, y, max x, y) [pixels].
   integer(int32), intent(out) :: state    !< State.
   real(real64),   intent(out) :: inner(4) !< Inner rectangle.
   integer(int32)              :: w        !< The current window.

   state = 0_int32
   inner = 0.0_real64
   if (.not. allocated(cs_ctx)) return
   w = cs_ctx%current_window
   if (w <= 0_int32) return
   inner = real(cs_ctx%windows(w)%inner_rect, real64)
   if (cs_ctx%hovered_window == w) then
      state = 1_int32
   elseif (cs_ctx%hovered_window == 0_int32) then
      state = 2_int32
   endif
   endsubroutine core_window_hover_state

   ! the draw list

   subroutine core_draw_begin(layer)
   !< Start drawing into the current window's list, or with `layer` into the foreground or background list of the
   !< current window's viewport (`GetForegroundDrawList()`, `GetBackgroundDrawList()`: the window's list not touched;
   !< `core_draw_end` binds the list bound before again), or into the offscreen list (`CORE_LAYER_OFFSCREEN`, set up
   !< by `core_offscreen_begin`).
   integer(int32), intent(in), optional :: layer !< `CORE_LAYER_WINDOW` (default), `_FOREGROUND`, `_BACKGROUND`.
   integer(int32)                       :: l     !< Layer.
   integer(int32)                       :: w     !< The current window.

   call run_flush()
   l = CORE_LAYER_WINDOW
   if (present(layer)) l = layer
   select case (l)
   case (CORE_LAYER_FOREGROUND, CORE_LAYER_BACKGROUND, CORE_LAYER_OFFSCREEN)
      if (.not. layer_bound) then
         saved_layer = cs_layer
         saved_w = bound_w
      endif
      layer_bound = .true.
      cs_layer = l
   case default
      layer_bound = .false.
      cs_layer = CORE_LAYER_WINDOW
      w = ui_write_window(cs_ctx) ! GetWindowDrawList: GetCurrentWindow
      if (w > 0_int32) bound_w = cs_ctx%windows(w)%dl_window
   endselect
   endsubroutine core_draw_begin

   subroutine core_draw_end()
   !< The drawing ended (nothing pending on B: the indices of a run waiting copied); after a layer's
   !< `core_draw_begin`, the list bound before it bound again.

   call run_flush()
   if (layer_bound) then
      cs_layer = saved_layer
      bound_w = saved_w
      layer_bound = .false.
   endif
   endsubroutine core_draw_end

   function core_draw_list() result(p)
   !< The Dear ImGui list the drawing goes to (for a layer that hands it to Dear ImGui itself): none on B (no caller).
   type(c_ptr) :: p !< `ImDrawList*`.

   call core_b_missing('core_draw_list')
   p = c_null_ptr
   endfunction core_draw_list

   subroutine core_draw_line(x1, y1, x2, y2, col, thickness)
   !< A segment (Dear ImGui's `AddLine`), `thickness` pixels wide (default 1).
   real(real64),   intent(in)           :: x1, y1, x2, y2 !< Ends [pixels].
   integer(int32), intent(in)           :: col            !< Packed colour.
   real(real64),   intent(in), optional :: thickness      !< Thickness [pixels].

   call ui_dl_add_line(target_list(), real(x1, c_float), real(y1, c_float), real(x2, c_float), real(y2, c_float), &
                       int(col, c_int32_t), opt(thickness, 1.0_real64), 0_c_int)
   endsubroutine core_draw_line

   subroutine core_draw_rect_filled(x0, y0, x1, y1, col, rounding)
   !< A filled rectangle (`AddRectFilled`), its corners rounded by `rounding` pixels (default 0).
   real(real64),   intent(in)           :: x0, y0, x1, y1 !< Corners [pixels].
   integer(int32), intent(in)           :: col            !< Packed colour.
   real(real64),   intent(in), optional :: rounding       !< Rounding [pixels].

   call ui_dl_add_rect_filled(target_list(), real(x0, c_float), real(y0, c_float), real(x1, c_float), real(y1, c_float), &
                              int(col, c_int32_t), opt(rounding, 0.0_real64), 0_c_int)
   endsubroutine core_draw_rect_filled

   subroutine core_draw_rect_filled_multicolor(x0, y0, x1, y1, col_ul, col_ur, col_br, col_bl)
   !< A filled rectangle of four corner colours blended across it (`AddRectFilledMultiColor`).
   real(real64),   intent(in) :: x0, y0, x1, y1 !< Corners [pixels].
   integer(int32), intent(in) :: col_ul, col_ur !< Packed colours: upper left, upper right.
   integer(int32), intent(in) :: col_br, col_bl !< ... bottom right, bottom left.

   call ui_dl_add_rect_filled_multicolor(target_list(), real(x0, c_float), real(y0, c_float), real(x1, c_float), &
                                         real(y1, c_float), int(col_ul, c_int32_t), int(col_ur, c_int32_t),     &
                                         int(col_br, c_int32_t), int(col_bl, c_int32_t))
   endsubroutine core_draw_rect_filled_multicolor

   subroutine core_draw_rect(x0, y0, x1, y1, col, rounding, thickness)
   !< A rectangle's outline (`AddRect`).
   real(real64),   intent(in)           :: x0, y0, x1, y1 !< Corners [pixels].
   integer(int32), intent(in)           :: col            !< Packed colour.
   real(real64),   intent(in), optional :: rounding       !< Rounding [pixels] (default 0).
   real(real64),   intent(in), optional :: thickness      !< Thickness [pixels] (default 1).

   call ui_dl_add_rect(target_list(), real(x0, c_float), real(y0, c_float), real(x1, c_float), real(y1, c_float), &
                       int(col, c_int32_t), opt(rounding, 0.0_real64), opt(thickness, 1.0_real64), 0_c_int)
   endsubroutine core_draw_rect

   subroutine core_draw_triangle_filled(x1, y1, x2, y2, x3, y3, col)
   !< A filled triangle (`AddTriangleFilled`).
   real(real64),   intent(in) :: x1, y1, x2, y2, x3, y3 !< Vertices [pixels].
   integer(int32), intent(in) :: col                    !< Packed colour.

   call ui_dl_add_triangle_filled(target_list(), real(x1, c_float), real(y1, c_float), real(x2, c_float), &
                                  real(y2, c_float), real(x3, c_float), real(y3, c_float), int(col, c_int32_t))
   endsubroutine core_draw_triangle_filled

   subroutine core_draw_convex_poly_filled(x, y, col)
   !< A filled convex polygon, its points in either winding (`AddConvexPolyFilled`); up to 16 points without a heap
   !< allocation (the 3-D frame's quads, every frame).
   real(real64),   intent(in) :: x(:), y(:) !< Points [pixels].
   integer(int32), intent(in) :: col        !< Packed colour.
   integer(int32), parameter  :: NFIX = 16_int32 !< Points converted in fixed arrays.
   real(c_float)              :: fx(NFIX), fy(NFIX) !< Points, C kind.
   integer(int32)             :: n          !< Points.

   n = size(x, kind=int32)
   if (n <= NFIX) then
      fx(1:n) = real(x, c_float)
      fy(1:n) = real(y, c_float)
      call ui_dl_add_convex_poly_filled(target_list(), fx(1:n), fy(1:n), int(col, c_int32_t), 0_c_int)
      return
   endif
   call ui_dl_add_convex_poly_filled(target_list(), real(x, c_float), real(y, c_float), int(col, c_int32_t), & ! nvf-ok: > NFIX
                                     0_c_int)
   endsubroutine core_draw_convex_poly_filled

   subroutine core_draw_polyline(x, y, col, thickness, closed)
   !< A polyline (`AddPolyline`), closed or not (default not); up to 256 points without a heap allocation.
   real(real64),   intent(in)           :: x(:), y(:) !< Points [pixels].
   integer(int32), intent(in)           :: col        !< Packed colour.
   real(real64),   intent(in), optional :: thickness  !< Thickness [pixels] (default 1).
   logical,        intent(in), optional :: closed     !< Closed.
   integer(int32), parameter            :: NFIX = 256_int32 !< Points converted in fixed arrays (no heap allocation).
   real(c_float)                        :: fx(NFIX), fy(NFIX) !< Points, C kind.
   real(c_float), allocatable           :: px(:), py(:) !< ... beyond NFIX.
   integer(c_int)                       :: f          !< Flags.
   integer(int32)                       :: k, n       !< Counter, points.

   f = 0_c_int
   if (present(closed)) then
      if (closed) f = ImDrawFlags_Closed
   endif
   n = size(x, kind=int32)
   if (n <= NFIX) then
      do k = 1_int32, n
         fx(k) = real(x(k), c_float)
         fy(k) = real(y(k), c_float)
      enddo
      call ui_dl_add_polyline(target_list(), fx(1:n), fy(1:n), int(col, c_int32_t), opt(thickness, 1.0_real64), f)
      return
   endif
   allocate(px(n), py(n))
   do k = 1_int32, n
      px(k) = real(x(k), c_float)
      py(k) = real(y(k), c_float)
   enddo
   call ui_dl_add_polyline(target_list(), px, py, int(col, c_int32_t), opt(thickness, 1.0_real64), f)
   endsubroutine core_draw_polyline

   subroutine core_draw_concave_poly_filled(x, y, col)
   !< A filled polygon, convex or not, not self-intersecting (`AddConcavePolyFilled`), in either winding (the draw list
   !< triangulates a counter-clockwise ring reversed, szaghi/figure#23); up to 64 points without a heap allocation.
   real(real64),   intent(in)  :: x(:), y(:) !< Points [pixels].
   integer(int32), intent(in)  :: col        !< Packed colour.
   integer(int32), parameter   :: NFIX = 64_int32 !< Points converted in fixed arrays.
   real(c_float)               :: fx(NFIX), fy(NFIX) !< Points, C kind.
   real(c_float), allocatable  :: px(:), py(:) !< ... beyond NFIX.
   integer(int32)              :: k, n       !< Counter, points.

   n = size(x, kind=int32)
   if (n <= NFIX) then
      do k = 1_int32, n
         fx(k) = real(x(k), c_float)
         fy(k) = real(y(k), c_float)
      enddo
      call ui_dl_add_concave_poly_filled(target_list(), fx(1:n), fy(1:n), int(col, c_int32_t))
      return
   endif
   allocate(px(n), py(n))
   do k = 1_int32, n
      px(k) = real(x(k), c_float)
      py(k) = real(y(k), c_float)
   enddo
   call ui_dl_add_concave_poly_filled(target_list(), px, py, int(col, c_int32_t))
   endsubroutine core_draw_concave_poly_filled

   subroutine core_draw_circle(x, y, radius, col, filled, thickness, segments)
   !< A circle (`AddCircle`, `AddCircleFilled`), `segments` 0 for Dear ImGui's automatic count (default).
   real(real64),   intent(in)           :: x, y, radius !< Centre, radius [pixels].
   integer(int32), intent(in)           :: col          !< Packed colour.
   logical,        intent(in), optional :: filled       !< Filled (default false).
   real(real64),   intent(in), optional :: thickness    !< Outline thickness [pixels] (default 1).
   integer(int32), intent(in), optional :: segments     !< Segments.
   integer(int32)                       :: s            !< Segments.
   logical                              :: fill         !< Filled.

   s = 0_int32
   if (present(segments)) s = segments
   fill = .false.
   if (present(filled)) fill = filled
   if (fill) then
      call ui_dl_add_circle_filled(target_list(), real(x, c_float), real(y, c_float), real(radius, c_float), &
                                   int(col, c_int32_t), s)
   else
      call ui_dl_add_circle(target_list(), real(x, c_float), real(y, c_float), real(radius, c_float), &
                            int(col, c_int32_t), s, opt(thickness, 1.0_real64), 0_c_int)
   endif
   endsubroutine core_draw_circle

   subroutine core_draw_text(x, y, col, text)
   !< A text in the current font, its top-left corner at (x, y) (`AddText`).
   real(real64),     intent(in) :: x, y !< Position [pixels].
   integer(int32),   intent(in) :: col  !< Packed colour.
   character(len=*), intent(in) :: text !< Text (UTF-8).
   type(ui_draw_list), pointer  :: l    !< The target.
   integer(int32)               :: lw   !< Its window (0: a layer's).
   integer(int32)               :: nb, ni !< Batches, indices before.
   integer(int32)               :: tr, nr, k !< Texture at the reservation, passes drawn again, counter.
   integer(int32)               :: rt(ATLAS_MAX_TEXTURES) !< The texture after each pass drawn again.

   if (len(text) == 0) return
   if (cs_ctx%font <= 0_int32) return
   l => target_list()
   lw = 0_int32
   if (cs_layer == CORE_LAYER_WINDOW) lw = bound_w
   nb = l%dl%nbatch
   ni = l%dl%nidx
   call text_add(cs_ctx%atlas, l%dl, cs_ctx%font, cs_ctx%font_size, real(x, c_float), real(y, c_float), &
                 int(col, c_int32_t), text, l%hdr_clip, 0.0_c_float, tex_at_reserve=tr, restart_tex=rt, n_restart=nr)
   ! the atlas' texture replaced by the text's glyphs: the lists moved as figure_ui_render's add_text moves them (a
   ! layer's list as any list but the one drawing)
   if (tr > 0_int32) call ui_atlas_retarget(cs_ctx, tr, lw, ni)
   do k = 1_int32, min(nr, ATLAS_MAX_TEXTURES)
      call ui_atlas_retarget(cs_ctx, rt(k), lw, ni, restart=.true.)
   enddo
   l => target_list()
   call ui_dl_prim_done(l, nb, ni)
   call ui_atlas_sync(cs_ctx)
   endsubroutine core_draw_text

   subroutine core_draw_image(texture, x0, y0, x1, y1, u0, v0, u1, v1, col)
   !< A texture on a rectangle (`AddImage`), texture coordinates (u0, v0)-(u1, v1) (default 0-1), tinted by `col`
   !< (default opaque white).
   integer(int64), intent(in)           :: texture        !< Texture (`ImTextureID`).
   real(real64),   intent(in)           :: x0, y0, x1, y1 !< Rectangle [pixels].
   real(real64),   intent(in), optional :: u0, v0, u1, v1 !< Texture coordinates.
   integer(int32), intent(in), optional :: col            !< Packed colour.
   integer(c_int32_t)                   :: c              !< Colour.

   c = -1_c_int32_t ! 0xFFFFFFFF, opaque white
   if (present(col)) c = int(col, c_int32_t)
   call ui_dl_add_image(target_list(), c_null_ptr, int(texture, c_long_long), real(x0, c_float), real(y0, c_float), &
                        real(x1, c_float), real(y1, c_float), opt(u0, 0.0_real64), opt(v0, 0.0_real64),              &
                        opt(u1, 1.0_real64), opt(v1, 1.0_real64), c)
   endsubroutine core_draw_image

   subroutine core_push_clip_rect(x0, y0, x1, y1, intersect)
   !< Clip what follows to a rectangle (`PushClipRect`), intersected with the current one (default true).
   real(real64), intent(in)           :: x0, y0, x1, y1 !< Rectangle [pixels].
   logical,      intent(in), optional :: intersect      !< Intersect with the current clip rectangle.
   logical                            :: i              !< Intersect.

   i = .true.
   if (present(intersect)) i = intersect
   call ui_dl_push_clip_rect(target_list(), real(x0, c_float), real(y0, c_float), real(x1, c_float), real(y1, c_float), i)
   endsubroutine core_push_clip_rect

   subroutine core_pop_clip_rect()
   !< Restore the clip rectangle (`PopClipRect`).

   call ui_dl_pop_clip_rect(target_list())
   endsubroutine core_pop_clip_rect

   subroutine core_draw_callback(callback, data)
   !< A callback the renderer calls at this point of the list (`AddCallback`, no copied data): not on B (B's commands
   !< carry the renderer's sampler callbacks only; no caller on the Fortran path).
   type(c_funptr), intent(in) :: callback !< `void (*)(const ImDrawList*, const ImDrawCmd*)`.
   type(c_ptr),    intent(in) :: data     !< Its user data.

   call core_b_missing('core_draw_callback')
   endsubroutine core_draw_callback

   subroutine core_draw_line_h(x0, x1, y, col, thickness)
   !< A horizontal line from x0 to x1 (Dear ImGui 1.93's `AddLineH`, flags 0): the stroke below `y` (inside), drawn as
   !< a rectangle when pixel-aligned, `thickness` pixels wide (default 1).
   real(real64),   intent(in)           :: x0, x1, y !< Ends and ordinate [pixels].
   integer(int32), intent(in)           :: col       !< Packed colour.
   real(real64),   intent(in), optional :: thickness !< Thickness [pixels].

   call ui_dl_add_line_h(target_list(), real(x0, c_float), real(x1, c_float), real(y, c_float), int(col, c_int32_t), &
                         opt(thickness, 1.0_real64), 0_c_int)
   endsubroutine core_draw_line_h

   subroutine core_draw_line_v(x, y0, y1, col, thickness)
   !< A vertical line from y0 to y1 (Dear ImGui 1.93's `AddLineV`, flags 0): the stroke right of `x` (inside), drawn as
   !< a rectangle when pixel-aligned, `thickness` pixels wide (default 1).
   real(real64),   intent(in)           :: x, y0, y1 !< Abscissa and ends [pixels].
   integer(int32), intent(in)           :: col       !< Packed colour.
   real(real64),   intent(in), optional :: thickness !< Thickness [pixels].

   call ui_dl_add_line_v(target_list(), real(x, c_float), real(y0, c_float), real(y1, c_float), int(col, c_int32_t), &
                         opt(thickness, 1.0_real64), 0_c_int)
   endsubroutine core_draw_line_v

   subroutine core_white_pixel(u, v)
   !< The texture coordinates of the font atlas's white pixel (`_Data->TexUvWhitePixel`, the target list's): what
   !< filled primitives written vertex by vertex take (the plot frame's items, `core_draw_quad_uv`).
   real(real64), intent(out) :: u, v !< Texture coordinates.
   type(ui_draw_list), pointer :: l  !< The target.

   l => target_list()
   u = real(l%dl%uv_white(1), real64)
   v = real(l%dl%uv_white(2), real64)
   endsubroutine core_white_pixel

   subroutine core_texture_sampling(from_texture)
   !< Around a user image (the plot frame's `pf_image`, `pf_field_image`, the canvas's images): the renderer samples
   !< with the texture's own filter (`from_texture` true) or its default again (false): the platform io's callback
   !< (`DrawCallback_SetSamplerFromTex`, `DrawCallback_ResetRenderState`; none registered: nothing, figure_ui_render's
   !< `ui_sampler_callback`) on the list bound (the window's, or a layer's).
   logical, intent(in) :: from_texture !< The texture's own filter.
   integer(int32)      :: kind         !< The callback's kind.

   kind = ui_sampler_callback(cs_ctx, from_texture)
   if (kind == RENDER_DRAW) return
   call ui_dl_add_callback(target_list(), kind)
   endsubroutine core_texture_sampling

   subroutine core_draw_vertices(layer, vtx, n)
   !< The vertices drawn so far on a layer's list (`CORE_LAYER_WINDOW`: the current window's; `_FOREGROUND`,
   !< `_BACKGROUND`: its viewport's): read only, valid until the next drawing call; `vtx` not associated when `n` is
   !< 0. The list bound does not change.
   integer(int32),  intent(in)                       :: layer  !< `CORE_LAYER_*`.
   type(draw_vert), intent(out), pointer, contiguous :: vtx(:) !< Its vertices.
   integer(int32),  intent(out)                      :: n      !< How many.
   type(ui_draw_list), pointer                       :: l      !< The list.
   integer(int32)                                    :: w      !< The current window.

   call run_flush()
   select case (layer)
   case (CORE_LAYER_FOREGROUND)
      call ui_foreground_draw_list(cs_ctx)
      l => cs_ctx%fg_list
   case (CORE_LAYER_BACKGROUND)
      call ui_background_draw_list(cs_ctx)
      l => cs_ctx%bg_list
   case default
      w = ui_write_window(cs_ctx)
      l => cs_ctx%windows(cs_ctx%windows(w)%dl_window)%draw_list
   endselect
   n = l%dl%nvtx
   nullify(vtx)
   if (n > 0_int32) vtx => l%dl%vtx(1:n)
   endsubroutine core_draw_vertices

   subroutine core_offscreen_begin(x0, y0, x1, y1)
   !< The offscreen list (`CORE_LAYER_OFFSCREEN`) emptied for a picture of the box (x0, y0)-(x1, y1) [pixels]: set up as
   !< a viewport's list (the atlas' texture, the pixel density), its clip rectangle the box. Drawn into after
   !< `core_draw_begin(CORE_LAYER_OFFSCREEN)`, handed to a renderer by `core_offscreen_frame`; no frame draws it
   !< (szaghi/figure#17 2.6: a foresight page drawn once into a texture).
   real(real64), intent(in) :: x0, y0, x1, y1 !< Box [pixels].

   call run_flush()
   call ui_dl_reset(off_list, cs_ctx%draw_shared)
   call ui_dl_set_pixel_density(off_list, cs_ctx%fb_scale(1))
   call ui_dl_push_texture(off_list, cs_ctx%atlas_ref, 0_c_long_long)
   call ui_dl_push_clip_rect(off_list, real(x0, c_float), real(y0, c_float), real(x1, c_float), real(y1, c_float), &
                             .false.)
   endsubroutine core_offscreen_begin

   subroutine core_offscreen_frame(frame)
   !< The offscreen list as a frame of one list (no list when nothing was drawn), in the view of the frames the core
   !< renders (the display's position, size and framebuffer scale: a part of the picture drawn from it is that part
   !< of the frame's, figure_render_cpu's `view` and `offset`), with the atlas' textures. The frame reads the list in
   !< place: valid until the next `core_offscreen_begin`.
   type(render_frame), intent(inout) :: frame !< Frame.

   call run_flush()
   call ui_draw_data_begin(frame, 1_int32, [0.0_c_float, 0.0_c_float], cs_ctx%display_size, cs_ctx%fb_scale)
   frame%texture_of => ui_texture_of
   call ui_draw_data_add(frame, off_list)
   endsubroutine core_offscreen_frame

   function core_delta_time() result(dt)
   !< io.DeltaTime: the time since the last frame [s] (the 3-D plots' rotation animation).
   real(real64) :: dt !< Time [s].

   dt = real(cs_ctx%io%delta_time, real64)
   endfunction core_delta_time

   subroutine core_style_color_rgba(idx, rgba)
   !< A style colour (`ImGuiCol_*`) as its four float channels (`GetStyleColorVec4`, no alpha factor).
   integer(int32), intent(in)  :: idx     !< Colour.
   real(real64),   intent(out) :: rgba(4) !< Channels.

   rgba = real(cs_ctx%style%colors(:, idx), real64)
   endsubroutine core_style_color_rgba

   subroutine core_framebuffer_scale(sx, sy)
   !< io.DisplayFramebufferScale: display pixels per pixel (the plot frame's decimation, as figure_implot's).
   real(real64), intent(out) :: sx, sy !< Scale.

   sx = real(cs_ctx%fb_scale(1), real64)
   sy = real(cs_ctx%fb_scale(2), real64)
   endsubroutine core_framebuffer_scale

   subroutine core_line_texture(thickness, uv0, uv1, fringe)
   !< The texture coordinates of the two sides of an anti-aliased line `thickness` screen pixels wide (at least 1), and
   !< its fringe [pixels] (`_SelectLineTexture` with the list's flags; without anti-aliased lines: the white pixel, 0).
   real(real64), intent(in)  :: thickness !< Thickness [screen pixels].
   real(real64), intent(out) :: uv0(2)    !< One side's (u, v).
   real(real64), intent(out) :: uv1(2)    !< The other's.
   real(real64), intent(out) :: fringe    !< Fringe [pixels].
   type(ui_draw_list), pointer :: l       !< The target.
   real(c_float)             :: st        !< Thickness.
   integer(int32)            :: k         !< Texture, 0-based.

   l => target_list()
   st = real(thickness, c_float)
   if (iand(l%flags, ImDrawFlags_AALines) /= 0_c_int .and. l%sh%n_lines > 0_int32) then
      if (st <= real(TEX_LINES_DETAILED_WIDTH, c_float)) then
         k = int((st - 1.0_c_float) * real(TEX_LINES_SAMPLE_COUNT, c_float) + 0.5_c_float, int32) + &
             (TEX_LINES_WIDTH_MAX + 1_int32)
      elseif (st < real(TEX_LINES_WIDTH_MAX, c_float) - 1.5_c_float) then
         k = int(st + 0.5_c_float, int32)
      else
         k = TEX_LINES_WIDTH_MAX - 1_int32
      endif
      k = min(k, l%sh%n_lines - 1_int32)
      uv0(1) = real(l%sh%uv_lines(1, k + 1_int32), real64)
      uv0(2) = real(l%sh%uv_lines(3, k + 1_int32), real64)
      uv1(1) = real(l%sh%uv_lines(2, k + 1_int32), real64)
      uv1(2) = uv0(2)
      fringe = real((l%dl%fringe * st) * l%sh%uv_lines(4, k + 1_int32), real64)
   else
      uv0(1) = real(l%dl%uv_white(1), real64)
      uv0(2) = real(l%dl%uv_white(2), real64)
      uv1 = uv0
      fringe = 0.0_real64
   endif
   endsubroutine core_line_texture

   subroutine core_draw_prims(x, y, u, v, col, idx, texture)
   !< Vertices and triangles as given, appended in order (the 3-D plots' depth-sorted triangles: ImPlot3D's
   !< `SortedMoveToImGuiDrawList`, `PrimReserve` and its 16-bit indices included): positions [pixels] and texture
   !< coordinates in single precision, packed colours, three 0-based vertex indices per triangle; with `texture`
   !< (an `ImTextureID`), drawn with it (`PushTexture`, `PopTexture` around them).
   real(real32),   intent(in)           :: x(:), y(:) !< Positions.
   real(real32),   intent(in)           :: u(:), v(:) !< Texture coordinates.
   integer(int32), intent(in)           :: col(:)     !< Colours.
   integer(int32), intent(in)           :: idx(:)     !< Triangles.
   integer(int64), intent(in), optional :: texture    !< Texture.
   type(ui_draw_list), pointer          :: l          !< The target.
   integer(int32)                       :: nb, ni     !< Batches, indices before.

   l => target_list()
   if (present(texture)) call ui_dl_push_texture(l, c_null_ptr, int(texture, c_long_long))
   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_prims(l%dl, x, y, u, v, col, idx)
   call ui_dl_prim_done(l, nb, ni)
   if (present(texture)) call ui_dl_pop_texture(l)
   endsubroutine core_draw_prims

   subroutine core_draw_quad_uv(x, y, u, v, col)
   !< A quad of four textured vertices, triangles (1, 2, 3) and (1, 3, 4) (`PrimReserve(6, 4)` and `PrimQuadUV`): the
   !< texture is the list's current one (the font atlas: its white pixel, a line's texture).
   real(real64),   intent(in) :: x(4), y(4)   !< Vertices [pixels].
   real(real64),   intent(in) :: u(4), v(4)   !< Their texture coordinates.
   integer(int32), intent(in) :: col          !< Packed colour.
   type(ui_draw_list), pointer :: l           !< The target.
   integer(int32)             :: nb, ni, b, iv, ii, k !< Batches, indices before, first vertex, places, corner.

   l => target_list()
   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_reserve(l%dl, 4_int32, 6_int32, b)
   iv = l%dl%nvtx - 3_int32
   ii = l%dl%nidx - 5_int32
   l%dl%idx(ii) = int(b, c_int)
   l%dl%idx(ii + 1_int32) = int(b + 1_int32, c_int)
   l%dl%idx(ii + 2_int32) = int(b + 2_int32, c_int)
   l%dl%idx(ii + 3_int32) = int(b, c_int)
   l%dl%idx(ii + 4_int32) = int(b + 2_int32, c_int)
   l%dl%idx(ii + 5_int32) = int(b + 3_int32, c_int)
   do k = 1_int32, 4_int32
      l%dl%vtx(iv + k - 1_int32)%x = real(x(k), c_float)
      l%dl%vtx(iv + k - 1_int32)%y = real(y(k), c_float)
      l%dl%vtx(iv + k - 1_int32)%u = real(u(k), c_float)
      l%dl%vtx(iv + k - 1_int32)%v = real(v(k), c_float)
      l%dl%vtx(iv + k - 1_int32)%col = int(col, c_int32_t)
   enddo
   call ui_dl_prim_done(l, nb, ni)
   endsubroutine core_draw_quad_uv

   subroutine core_prim_reserve(nvtx, nidx, iv, ii, base)
   !< `PrimReserve(nidx, nvtx)` on the target list (`dl_reserve`, the indices counted in its draw command): room for nvtx
   !< vertices and nidx indices, written in place by the caller into `core_prim_list()`: the vertices at
   !< `%vtx(iv:iv + nvtx - 1)`, the indices at `%idx(ii:ii + nidx - 1)`, 0-based in the batch from `base` (the first
   !< vertex's).
   integer(int32), intent(in)  :: nvtx !< Vertices.
   integer(int32), intent(in)  :: nidx !< Indices.
   integer(int32), intent(out) :: iv   !< First vertex's place in the list's `vtx`.
   integer(int32), intent(out) :: ii   !< First index's place in the list's `idx`.
   integer(int32), intent(out) :: base !< First vertex, 0-based in its batch.
   type(ui_draw_list), pointer :: l    !< The target.
   integer(int32)              :: nb, ni !< Batches, indices before.

   l => target_list()
   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_reserve(l%dl, nvtx, nidx, base)
   call ui_dl_prim_done(l, nb, ni)
   iv = l%dl%nvtx - nvtx + 1_int32
   ii = l%dl%nidx - nidx + 1_int32
   endsubroutine core_prim_reserve

   subroutine core_prim_unreserve(nvtx, nidx)
   !< `PrimUnreserve(nidx, nvtx)` on the target list (`ui_dl_prim_unreserve`): the last room reserved and not written
   !< given back, its indices no longer counted.
   integer(int32), intent(in) :: nvtx !< Vertices.
   integer(int32), intent(in) :: nidx !< Indices.

   call ui_dl_prim_unreserve(target_list(), nvtx, nidx)
   endsubroutine core_prim_unreserve

   function core_prim_vtx_current() result(n)
   !< The target's draw command's vertices as Dear ImGui's `_VtxCurrentIdx` counts them, the reserved ones included
   !< (`dl_vtx_current`): what ImPlot sizes a run of primitives by.
   integer(int32) :: n !< Vertices.

   n = ui_dl_vtx_current(target_list())
   endfunction core_prim_vtx_current

   function core_prim_list() result(dl)
   !< The draw list the primitives go to (the target's own), for a loop that writes its reservations in place.
   type(draw_list), pointer :: dl !< List.
   type(ui_draw_list), pointer :: l !< The target.

   l => target_list()
   dl => l%dl
   endfunction core_prim_list

   subroutine core_run_reserve(nvtx, nidx, iv, ii, base, vtx, idx)
   !< `PrimReserve(nidx, nvtx)` in the target list itself (szaghi/figure#16 D2), for a run of primitives written in
   !< place; `vtx` and `idx` cover the target's buffers (valid until the next reservation, which may move them), the
   !< room at `vtx(iv:iv + nvtx - 1)` and `idx(ii:ii + nidx - 1)`. The vertices are the target's own; the indices are
   !< Dear ImGui's 16-bit `ImDrawIdx` (the target's 16-bit buffer, claimed by the next drawing call that is not a
   !< run's), absolute in the draw command from `base`, the first vertex's (a new command started where `PrimReserve`
   !< starts one, base 0): a vertex number v (0 to 65535) is stored as `v - ishft(iand(v, 32768), 1)`, its 16-bit
   !< pattern. The target's vertex count moves past the room as if written:
   !< what is not written is given back with `core_run_unreserve` before the next reservation or draw.
   integer(int32),     intent(in)                         :: nvtx   !< Vertices.
   integer(int32),     intent(in)                         :: nidx   !< Indices.
   integer(int32),     intent(out)                        :: iv     !< First vertex's place in vtx.
   integer(int32),     intent(out)                        :: ii     !< First index's place in idx.
   integer(int32),     intent(out)                        :: base   !< First vertex's index in the draw command.
   type(draw_vert),    intent(inout), pointer, contiguous :: vtx(:) !< The target's vertices.
   integer(c_int16_t), intent(inout), pointer, contiguous :: idx(:) !< The target's indices.
   type(ui_draw_list), pointer                            :: l      !< The target.
   integer(int32)                                         :: nb, ni !< Batches, indices before.

   if (run_from > 0_int32 .and. (run_layer /= cs_layer .or. run_w /= bound_w)) call run_flush()
   l => target_list(.false.)
   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_reserve(l%dl, nvtx, nidx, base)
   call ui_dl_prim_done(l, nb, ni)
   if (run_from == 0_int32) then
      run_from = ni + 1_int32
      run_layer = cs_layer
      run_w = bound_w
   endif
   call ui_dl_idx16_room(l, l%dl%nidx)
   iv = l%dl%nvtx - nvtx + 1_int32
   ii = l%dl%nidx - nidx + 1_int32
   vtx => l%dl%vtx(1:l%dl%nvtx)
   idx => l%idx16(1:l%dl%nidx)
   endsubroutine core_run_reserve

   subroutine core_run_unreserve(nvtx, nidx)
   !< `PrimUnreserve(nidx, nvtx)` in the target list (szaghi/figure#16 D2): the end of the last room of
   !< `core_run_reserve` given back unwritten, the target's vertex count moved back.
   integer(int32), intent(in) :: nvtx !< Vertices.
   integer(int32), intent(in) :: nidx !< Indices.
   type(ui_draw_list), pointer :: l   !< The target.

   l => target_list(.false.)
   call ui_dl_prim_unreserve(l, nvtx, nidx)
   if (run_from > l%dl%nidx) run_from = 0_int32
   endsubroutine core_run_unreserve

   function core_run_vtx_current() result(n)
   !< The target's draw command's vertices (Dear ImGui's `_VtxCurrentIdx`, the room of `core_run_reserve` not given
   !< back included): what ImPlot sizes a run of primitives by.
   integer(int32) :: n !< Vertices.

   n = ui_dl_vtx_current(target_list(.false.))
   endfunction core_run_vtx_current

   subroutine core_font_glyph(c, found, scale, advance, x0, y0, x1, y1, u0, v0, u1, v1, ascent, wide)
   !< A glyph of the current font at the current size (`g.Font->GetFontBaked(g.FontSize)`, `FindGlyph((ImWchar)c)`:
   !< the fallback glyph when the font has none), in the baked font's units: its corners from the pen (x0, y0)-(x1, y1),
   !< its texture coordinates in the font atlas, its advance, and `scale`, the current size over the baked one (what
   !< ImPlot's `AddTextVertical` multiplies them by). `found` false: no glyph (the values 0). With `wide`, the code
   !< point is taken whole, above U+FFFF too (TeX math's alphanumerics, U+1D400 to U+1D7FF: foresight's figures,
   !< szaghi/figure#17), as the atlas loads it; else modulo 2**16, as Dear ImGui's 16-bit `ImWchar`.
   integer(int32), intent(in)           :: c              !< Code point (taken modulo 2**16, as `ImWchar`, unless `wide`).
   logical,        intent(out)          :: found          !< A glyph.
   real(real64),   intent(out)          :: scale          !< Font size over the baked size.
   real(real64),   intent(out)          :: advance        !< AdvanceX.
   real(real64),   intent(out)          :: x0, y0, x1, y1 !< Corners.
   real(real64),   intent(out)          :: u0, v0, u1, v1 !< Texture coordinates.
   real(real64),   intent(out), optional :: ascent        !< The baked font's ascent, the baseline below the line's top.
   logical,        intent(in),  optional :: wide          !< The code point whole (default false).
   integer(int32)                       :: bk, g          !< Baked size, glyph.
   integer(int32)                       :: cp             !< The code point looked up.

   found = .false.
   scale = 0.0_real64
   advance = 0.0_real64
   x0 = 0.0_real64
   y0 = 0.0_real64
   x1 = 0.0_real64
   y1 = 0.0_real64
   u0 = 0.0_real64
   v0 = 0.0_real64
   u1 = 0.0_real64
   v1 = 0.0_real64
   if (present(ascent)) ascent = 0.0_real64
   if (cs_ctx%font <= 0_int32) return
   bk = atlas_baked(cs_ctx%atlas, cs_ctx%font, cs_ctx%font_size, -1.0_c_float)
   if (bk <= 0_int32) return
   if (present(ascent)) ascent = real(cs_ctx%atlas%baked(bk)%ascent, real64)
   cp = iand(c, 65535_int32)
   if (present(wide)) then
      if (wide .and. c >= 0_int32 .and. c <= 1114111_int32) cp = c
   endif
   g = atlas_find_glyph(cs_ctx%atlas, bk, cp)
   call ui_atlas_sync(cs_ctx)
   if (g <= 0_int32) return
   found = .true.
   associate(b => cs_ctx%atlas%baked(bk))
      scale = real(cs_ctx%font_size / b%size, real64)
      advance = real(b%g_adv(g), real64)
      x0 = real(b%g_box(1, g), real64)
      y0 = real(b%g_box(2, g), real64)
      x1 = real(b%g_box(3, g), real64)
      y1 = real(b%g_box(4, g), real64)
      u0 = real(b%g_uv(1, g), real64)
      v0 = real(b%g_uv(2, g), real64)
      u1 = real(b%g_uv(3, g), real64)
      v1 = real(b%g_uv(4, g), real64)
   endassociate
   endsubroutine core_font_glyph

   ! private

   recursive function target_list(flush) result(l)
   !< The list the drawing goes to (`cs_layer`: the bound window's, bound at the first drawing call when none is; or the
   !< viewport's foreground or background list, set up for this frame); the indices of a run waiting copied into it
   !< first unless `flush` is false (the runs' own calls). The usual case first, with no call (a window bound, no run
   !< waiting): ifx saves no register for it.
   logical, intent(in), optional :: flush !< Copy the indices waiting (default true).
   type(ui_draw_list), pointer   :: l     !< List.

   if (run_from == 0_int32 .and. cs_layer == CORE_LAYER_WINDOW .and. &
       bound_w > 0_int32 .and. bound_w <= cs_ctx%n_windows) then
      l => cs_ctx%windows(bound_w)%draw_list
      return
   endif
   l => target_list_any(flush)
   endfunction target_list

   recursive function target_list_any(flush) result(l)
   !< `target_list`'s general case.
   logical, intent(in), optional :: flush !< Copy the indices waiting (default true).
   type(ui_draw_list), pointer   :: l     !< List.
   integer(int32)                :: w     !< The current window.
   logical                       :: fl    !< Copy.

   fl = .true.
   if (present(flush)) fl = flush
   if (fl .and. run_from > 0_int32) call run_flush()
   select case (cs_layer)
   case (CORE_LAYER_FOREGROUND)
      call ui_foreground_draw_list(cs_ctx)
      l => cs_ctx%fg_list
   case (CORE_LAYER_BACKGROUND)
      call ui_background_draw_list(cs_ctx)
      l => cs_ctx%bg_list
   case (CORE_LAYER_OFFSCREEN)
      l => off_list
   case default
      if (bound_w <= 0_int32 .or. bound_w > cs_ctx%n_windows) then ! none bound yet: the current window's
         w = ui_write_window(cs_ctx)
         bound_w = cs_ctx%windows(w)%dl_window
      endif
      l => cs_ctx%windows(bound_w)%draw_list
   endselect
   endfunction target_list_any

   subroutine run_flush()
   !< The indices of the runs waiting claimed in their target's 16-bit buffer (`ui_dl_idx16_mark`).
   type(ui_draw_list), pointer :: l          !< The target.
   integer(int32)              :: kl, kw     !< The target bound now.

   if (run_from == 0_int32) return
   kl = cs_layer
   kw = bound_w
   cs_layer = run_layer
   bound_w = run_w
   l => target_list(.false.)
   call ui_dl_idx16_mark(l, run_from, l%dl%nidx)
   cs_layer = kl
   bound_w = kw
   run_from = 0_int32
   endsubroutine run_flush

   pure function rect(x0, y0, x1, y1) result(r)
   !< A rectangle (`ImRect`) in single precision.
   real(real64), intent(in) :: x0, y0, x1, y1 !< Corners [pixels].
   real(c_float)            :: r(4)           !< Rectangle.

   r(1) = real(x0, c_float)
   r(2) = real(y0, c_float)
   r(3) = real(x1, c_float)
   r(4) = real(y1, c_float)
   endfunction rect

   pure function opt(x, default) result(v)
   !< An optional value as a C float.
   real(real64), intent(in), optional :: x       !< Value.
   real(real64), intent(in)           :: default !< Default.
   real(c_float)                      :: v       !< C value.

   v = real(default, c_float)
   if (present(x)) v = real(x, c_float)
   endfunction opt
endmodule figure_core
