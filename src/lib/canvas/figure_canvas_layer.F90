!< figure_canvas_layer, the canvas's input and drawing layer on the Fortran path: native/figure_canvas.cpp in Fortran.
module figure_canvas_layer
!< figure_canvas_layer, the canvas's input and drawing layer on the Fortran path: native/figure_canvas.cpp in Fortran.
!<
!< The seam of `figure_canvas` (`ig_canvas`, `ig_draw_*`, `ig_invisible_button`, `ig_cursor_screen_pos`) and of
!< figure_testing's `test_drawn_extent` (szaghi/figure#15 §2, G3): the same names, arguments and statuses on both
!< paths. In the Dear ImGui build (v0.9.0's src/paths/imgui/canvas/) they are native/figure_canvas.cpp's `fig_canvas`, `fig_draw`,
!< `fig_cursor_screen_pos`, `fig_invisible_button`, `fig_drawn_extent_layer`; here the same behaviour in Fortran over
!< figure_core only (no `fig_*` of figure_canvas.cpp, no cimgui call):
!<
!< - `cv_canvas`: an invisible button of the three mouse buttons owning the wheels while hovered or active
!<   (`SetItemKeyOwner`), its event of the frame (`fig_canvas_event`): hovered, active, per button clicked, double
!<   clicked, down, released; the drag from where the first button down or released was pressed (io.MouseClickedPos);
!<   the mouse's delta while active, the wheels while hovered, the mouse from the canvas's corner, Ctrl, Shift, Alt,
!<   Super (io.KeyMods' bits: Dear ImGui 1.93 derives io.KeyCtrl, ... from them, `UpdateKeyboardInputs`); its
!<   origin and size; a texture drawn over it between the sampler callbacks, on the window's list;
!< - `cv_draw`: a primitive on the window's list or the foreground or background list of its viewport
!<   (`core_draw_begin(layer)`), its colour packed as `ImGui::GetColorU32(ImVec4)` (the style's Alpha applied), an
!<   image between the sampler callbacks on the same list; the plot layer (4) is figure_plot_hooks' (`fig_draw` routes
!<   it to ImPlot, this path to the Fortran frame);
!< - `cv_cursor_screen_pos`, `cv_invisible_button`, `cv_drawn_extent_layer` (a test helper: the vertices of a colour
!<   on a layer's list).
!<
!< The C++ computes in single precision: the sizes (a size <= 0 is max(1, room + size)), the mouse and drag
!< differences, the canvas's size; so does this module (`real32`), and the results are its to the bit
!< (src/tests/recorded/figure_test_canvas_paths.F90). Main thread only, inside a frame (figure_canvas refuses the rest).
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int, c_long_long
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_status, only : FIG_ERR_STATE, FIG_OK, fig_canvas_event
use figure_hub_error, only : hub_last_error_set
use figure_cimgui_enums, only : ImGuiButtonFlags_MouseButtonLeft, ImGuiButtonFlags_MouseButtonMiddle,                &
                                ImGuiButtonFlags_MouseButtonRight, ImGuiKey_MouseWheelX, ImGuiKey_MouseWheelY,       &
                                ImGuiMod_Alt, ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Super
use figure_core, only : CORE_LAYER_BACKGROUND, CORE_LAYER_FOREGROUND, CORE_LAYER_WINDOW, core_color,                 &
                        core_content_region_avail, core_cursor_screen_pos, core_draw_begin, core_draw_circle,        &
                        core_draw_concave_poly_filled, core_draw_end, core_draw_image, core_draw_line,               &
                        core_draw_polyline, core_draw_rect, core_draw_rect_filled, core_draw_text, core_draw_vertices, &
                        core_has_context, core_has_window, core_invisible_button, core_io_input, core_item_active,   &
                        core_item_deactivated, core_item_hovered, core_item_rect_max, core_mouse_clicked,            &
                        core_mouse_clicked_pos, core_mouse_double_clicked, core_mouse_down, core_mouse_pos,          &
                        core_mouse_pos_valid, core_mouse_released, core_set_item_key_owner, core_style_var,          &
                        core_texture_sampling
use figure_drawlist, only : draw_vert
use figure_plot_hooks, only : plot_layer_draw

implicit none
private
public :: cv_canvas, cv_draw, cv_cursor_screen_pos, cv_invisible_button, cv_drawn_extent_layer

! Layers and primitives: native/figure_canvas.cpp's layer_t and kind_t, src/lib/figure_canvas.F90's LAYER_*, DRAW_*.
integer(c_int), parameter :: L_FOREGROUND = 2_c_int !< Over every window.
integer(c_int), parameter :: L_BACKGROUND = 3_c_int !< Under every window.
integer(c_int), parameter :: L_PLOT = 4_c_int       !< The current plot, in plot units.
integer(c_int), parameter :: D_LINE = 1_c_int       !< A segment.
integer(c_int), parameter :: D_RECT = 2_c_int       !< A rectangle.
integer(c_int), parameter :: D_CIRCLE = 3_c_int     !< A circle.
integer(c_int), parameter :: D_POLYLINE = 4_c_int   !< A polyline.
integer(c_int), parameter :: D_POLYGON = 5_c_int    !< A polygon.
integer(c_int), parameter :: D_TEXT = 6_c_int       !< Text.
integer(c_int), parameter :: D_IMAGE = 7_c_int      !< A texture.
integer(int32), parameter :: BUTTONS = int(ior(ior(ImGuiButtonFlags_MouseButtonLeft, ImGuiButtonFlags_MouseButtonRight), &
                                               ImGuiButtonFlags_MouseButtonMiddle), int32) !< The canvas's buttons.

contains
   recursive function cv_canvas(id, width, height, texture, ev) result(status)
   !< An area taking the three mouse buttons, owning the wheel while hovered, the texture drawn over it; its event of
   !< the frame (`fig_canvas`).
   character(len=*),       intent(in)  :: id      !< Id (not shown).
   real(c_double),         intent(in)  :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(c_double),         intent(in)  :: height  !< Height [pixels] (<= 0: the space left plus it).
   integer(c_long_long),   intent(in)  :: texture !< ImTextureID drawn over it (0: none).
   type(fig_canvas_event), intent(out) :: ev      !< Its event.
   integer(c_int)                      :: status  !< Status: FIG_OK or FIG_ERR_*.
   real(real32)                        :: w, h    !< Size [pixels], in float as the C++'s.
   real(real64)                        :: ax, ay  !< The room left.
   real(real64)                        :: px, py  !< The canvas's top-left.
   real(real64)                        :: qx, qy  !< Its bottom-right.
   real(real64)                        :: mx, my  !< The mouse.
   real(real64)                        :: cx, cy  !< Where a button was pressed.
   real(real64)                        :: dx, dy  !< The mouse's delta.
   real(real64)                        :: wv, wh  !< The wheels.
   real(real64)                        :: dmax(5) !< The buttons' drag distances (not used).
   integer(int32)                      :: mods    !< io.KeyMods.
   integer(int32)                      :: b       !< Button, 0-based.
   logical                             :: dnd     !< A drag and drop active (not used).
   logical                             :: hovered, active, deactivated !< The item's state.

   status = FIG_OK
   if (.not. core_has_context()) then
      status = fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   call core_content_region_avail(ax, ay)
   w = real(width, real32)
   h = real(height, real32)
   if (w <= 0.0_real32) w = max(1.0_real32, real(ax, real32) + w)
   if (h <= 0.0_real32) h = max(1.0_real32, real(ay, real32) + h)
   call core_cursor_screen_pos(px, py)
   if (core_invisible_button(id, real(w, real64), real(h, real64), flags=BUTTONS)) continue
   ! the wheel is the canvas's while the pointer is over it (Dear ImGui's key ownership, as the C++)
   call core_set_item_key_owner(int(ImGuiKey_MouseWheelY, int32))
   call core_set_item_key_owner(int(ImGuiKey_MouseWheelX, int32))
   hovered = core_item_hovered()
   active = core_item_active()
   deactivated = core_item_deactivated()
   ev%hovered = merge(1_c_int, 0_c_int, hovered)
   ev%active = merge(1_c_int, 0_c_int, active)
   do b = 0_int32, 2_int32 ! (the C++'s short circuits kept: IsItemClicked is IsMouseClicked && IsItemHovered)
      if (core_mouse_clicked(b)) then
         if (core_item_hovered()) ev%clicked(b + 1_int32) = 1_c_int
      endif
      if (hovered) then
         if (core_mouse_double_clicked(b)) ev%double_clicked(b + 1_int32) = 1_c_int
      endif
      if (active) then
         if (core_mouse_down(b)) ev%down(b + 1_int32) = 1_c_int
      endif
      if (active .or. deactivated) then
         if (core_mouse_released(b)) ev%released(b + 1_int32) = 1_c_int
      endif
   enddo
   call core_mouse_pos(mx, my) ! io.MousePos
   call core_io_input(dx, dy, wv, wh, dmax, mods, dnd)
   ! the drag: from where the button that holds the canvas was pressed, while it is held and on its release
   do b = 0_int32, 2_int32
      if (ev%down(b + 1_int32) /= 0_c_int .or. ev%released(b + 1_int32) /= 0_c_int) then
         call core_mouse_clicked_pos(b, cx, cy)
         ev%drag(1) = real(real(mx, real32) - real(cx, real32), c_double)
         ev%drag(2) = real(real(my, real32) - real(cy, real32), c_double)
         exit
      endif
   enddo
   if (active) then
      if (core_mouse_pos_valid()) then
         ev%delta(1) = real(dx, c_double)
         ev%delta(2) = real(dy, c_double)
      endif
   endif
   if (hovered) then
      ev%wheel = real(wv, c_double)
      ev%wheel_h = real(wh, c_double)
   endif
   if (core_mouse_pos_valid()) then
      ev%mouse(1) = real(real(mx, real32) - real(px, real32), c_double)
      ev%mouse(2) = real(real(my, real32) - real(py, real32), c_double)
   endif
   ev%ctrl = merge(1_c_int, 0_c_int, iand(mods, int(ImGuiMod_Ctrl, int32)) /= 0_int32)
   ev%shift = merge(1_c_int, 0_c_int, iand(mods, int(ImGuiMod_Shift, int32)) /= 0_int32)
   ev%alt = merge(1_c_int, 0_c_int, iand(mods, int(ImGuiMod_Alt, int32)) /= 0_int32)
   ev%super = merge(1_c_int, 0_c_int, iand(mods, int(ImGuiMod_Super, int32)) /= 0_int32)
   call core_item_rect_max(qx, qy)
   ev%origin(1) = real(px, c_double)
   ev%origin(2) = real(py, c_double)
   ev%size(1) = real(real(qx, real32) - real(px, real32), c_double)
   ev%size(2) = real(real(qy, real32) - real(py, real32), c_double)
   if (texture /= 0_c_long_long) then ! on the window's list, between the sampler callbacks
      call core_draw_begin()
      call core_texture_sampling(.true.)
      call core_draw_image(int(texture, int64), px, py, qx, qy)
      call core_texture_sampling(.false.)
      call core_draw_end()
   endif
   endfunction cv_canvas

   recursive function cv_draw(kind, layer, x, y, n, rgba, thickness, radius, filled, text, texture) result(status)
   !< One drawing primitive on a layer (`fig_draw`): FIG_OK, -1 for the plot layer outside a plot.
   integer(c_int),       intent(in) :: kind      !< 1 line, 2 rect, 3 circle, 4 polyline, 5 polygon, 6 text, 7 image.
   integer(c_int),       intent(in) :: layer     !< 1 window, 2 foreground, 3 background, 4 plot.
   real(c_double),       intent(in) :: x(*)      !< Abscissae [pixels, or plot units on layer 4].
   real(c_double),       intent(in) :: y(*)      !< Ordinates [pixels, or plot units on layer 4].
   integer(c_int),       intent(in) :: n         !< Points.
   real(c_double),       intent(in) :: rgba(4)   !< Colour, RGBA in [0, 1].
   real(c_double),       intent(in) :: thickness !< Line thickness [pixels].
   real(c_double),       intent(in) :: radius    !< A circle's radius [pixels].
   integer(c_int),       intent(in) :: filled    !< 1: filled (a polyline: closed).
   character(len=*),     intent(in) :: text      !< Text (a text primitive).
   integer(c_long_long), intent(in) :: texture   !< ImTextureID (an image).
   integer(c_int)                   :: status    !< Status.
   integer(int32)                   :: l         !< figure_core's layer.
   integer(int32)                   :: col       !< Packed colour.
   integer(int32)                   :: m         !< Points.

   status = FIG_OK
   if (.not. core_has_context()) then
      status = fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   if (layer == L_PLOT) then ! the plot seam's (figure_plot_hooks: the Fortran frame's open plot)
      status = plot_layer_draw(kind, x, y, n, rgba, thickness, radius, filled, text, len(text, c_int), texture)
      return
   endif
   select case (layer)
   case (L_FOREGROUND)
      l = CORE_LAYER_FOREGROUND
   case (L_BACKGROUND)
      l = CORE_LAYER_BACKGROUND
   case default
      l = CORE_LAYER_WINDOW
   endselect
   m = max(int(n, int32), 0_int32)
   col = packed(real(rgba(1), real32), real(rgba(2), real32), real(rgba(3), real32), real(rgba(4), real32))
   call core_draw_begin(l)
   select case (kind)
   case (D_LINE)
      call core_draw_line(x(1), y(1), x(2), y(2), col, thickness)
   case (D_RECT)
      if (filled /= 0_c_int) then
         call core_draw_rect_filled(min(x(1), x(2)), min(y(1), y(2)), max(x(1), x(2)), max(y(1), y(2)), col)
      else
         call core_draw_rect(min(x(1), x(2)), min(y(1), y(2)), max(x(1), x(2)), max(y(1), y(2)), col, thickness=thickness)
      endif
   case (D_CIRCLE)
      call core_draw_circle(x(1), y(1), radius, col, filled=filled /= 0_c_int, thickness=thickness)
   case (D_POLYLINE)
      call core_draw_polyline(x(1:m), y(1:m), col, thickness=thickness, closed=filled /= 0_c_int)
   case (D_POLYGON)
      if (filled /= 0_c_int) then
         call core_draw_concave_poly_filled(x(1:m), y(1:m), col)
      else
         call core_draw_polyline(x(1:m), y(1:m), col, thickness=thickness, closed=.true.)
      endif
   case (D_TEXT)
      call core_draw_text(x(1), y(1), col, text)
   case (D_IMAGE) ! the texture's row 1 at the top whatever the order of the corners, its own filter around it
      call core_texture_sampling(.true.)
      call core_draw_image(int(texture, int64), min(x(1), x(2)), min(y(1), y(2)), max(x(1), x(2)), max(y(1), y(2)), &
                           col=col)
      call core_texture_sampling(.false.)
   case default
   endselect
   call core_draw_end()
   endfunction cv_draw

   recursive subroutine cv_cursor_screen_pos(x, y)
   !< Where the next item goes, on the screen (`fig_cursor_screen_pos`: zeros without a context).
   real(c_double), intent(out) :: x !< Abscissa [pixels].
   real(c_double), intent(out) :: y !< Ordinate [pixels].
   real(real64)                :: px, py !< Position.

   x = 0.0_c_double
   y = 0.0_c_double
   if (.not. core_has_context()) return
   call core_cursor_screen_pos(px, py)
   x = real(px, c_double)
   y = real(py, c_double)
   endsubroutine cv_cursor_screen_pos

   recursive function cv_invisible_button(id, width, height, pressed) result(status)
   !< An invisible button (`fig_invisible_button`: `InvisibleButton`, the left button).
   character(len=*), intent(in)  :: id      !< Id (not shown).
   real(c_double),   intent(in)  :: width   !< Width [pixels] (<= 0: the space left plus it).
   real(c_double),   intent(in)  :: height  !< Height [pixels] (<= 0: the space left plus it).
   integer(c_int),   intent(out) :: pressed !< 1: clicked on this frame.
   integer(c_int)                :: status  !< Status.
   real(real32)                  :: w, h    !< Size [pixels], in float as the C++'s.
   real(real64)                  :: ax, ay  !< The room left.

   pressed = 0_c_int
   status = FIG_OK
   if (.not. core_has_context()) then
      status = fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   call core_content_region_avail(ax, ay)
   w = real(width, real32)
   h = real(height, real32)
   if (w <= 0.0_real32) w = max(1.0_real32, real(ax, real32) + w)
   if (h <= 0.0_real32) h = max(1.0_real32, real(ay, real32) + h)
   pressed = merge(1_c_int, 0_c_int, core_invisible_button(id, real(w, real64), real(h, real64)))
   endfunction cv_invisible_button

   recursive function cv_drawn_extent_layer(rgba, layer, rect, found, vertices) result(status)
   !< The extent and number of the vertices drawn so far in an RGBA colour on a layer (1 window, 2 foreground, 3
   !< background; `fig_drawn_extent_layer`): `rect` untouched when none is found.
   real(c_float),  intent(in)    :: rgba(4)  !< Colour, RGBA in [0, 1].
   integer(c_int), intent(in)    :: layer    !< Layer.
   real(c_float),  intent(inout) :: rect(4)  !< xmin, ymin, xmax, ymax [pixels].
   integer(c_int), intent(out)   :: found    !< 1: something was drawn in it.
   integer(c_int), intent(out)   :: vertices !< Vertices in it.
   integer(c_int)                :: status   !< Status.
   type(draw_vert), pointer, contiguous :: vtx(:) !< The layer's vertices.
   integer(int32)                :: col      !< Packed colour.
   integer(int32)                :: l        !< figure_core's layer.
   integer(int32)                :: nv, k    !< Vertices, counter.

   found = 0_c_int
   vertices = 0_c_int
   status = FIG_OK
   if (.not. core_has_window()) then
      status = fail(FIG_ERR_STATE, 'test_drawn_extent: call it inside a window, in a frame')
      return
   endif
   select case (layer)
   case (L_FOREGROUND)
      l = CORE_LAYER_FOREGROUND
   case (L_BACKGROUND)
      l = CORE_LAYER_BACKGROUND
   case default
      l = CORE_LAYER_WINDOW
   endselect
   call core_draw_vertices(l, vtx, nv)
   col = packed(rgba(1), rgba(2), rgba(3), rgba(4))
   do k = 1_int32, nv
      if (vtx(k)%col /= col) cycle
      vertices = vertices + 1_c_int
      if (found == 0_c_int) then
         rect(1) = vtx(k)%x
         rect(3) = vtx(k)%x
         rect(2) = vtx(k)%y
         rect(4) = vtx(k)%y
         found = 1_c_int
      endif
      rect(1) = min(rect(1), vtx(k)%x)
      rect(2) = min(rect(2), vtx(k)%y)
      rect(3) = max(rect(3), vtx(k)%x)
      rect(4) = max(rect(4), vtx(k)%y)
   enddo
   endfunction cv_drawn_extent_layer

   ! ---- private ------------------------------------------------------------------------------------------------------
   recursive function packed(r, g, b, a) result(col)
   !< `ImGui::GetColorU32(ImVec4(r, g, b, a))`: the alpha times the style's, in float, packed (`core_color`).
   real(real32), intent(in) :: r, g, b, a !< Channels.
   integer(int32)           :: col        !< Packed colour.
   real(real64)             :: sa(2)      !< The style's Alpha.
   integer(int32)           :: na         !< Its values.

   call core_style_var('Alpha', sa, na)
   col = core_color(real(r, real64), real(g, real64), real(b, real64), real(a * real(sa(1), real32), real64))
   endfunction packed

   recursive function fail(status, message) result(res)
   !< A failure: the message set for `figure_last_error` (as the C++'s `fail`), the status returned.
   integer(c_int),   intent(in) :: status  !< Status.
   character(len=*), intent(in) :: message !< Message.
   integer(c_int)               :: res     !< The status.

   call hub_last_error_set(message)
   res = status
   endfunction fail
endmodule figure_canvas_layer
