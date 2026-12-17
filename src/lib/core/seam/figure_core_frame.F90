!< figure_core_frame, implementation B of the seam: FIGURE's title bar and the notifications' calls, over B's core.
module figure_core_frame
!< figure_core_frame, implementation B of the seam: FIGURE's title bar and the notifications' calls, over B's core.
!<
!< szaghi/figure#15 G3 H9: the same module name and public interface as implementation A
!< (v0.9.0's src/paths/imgui/core/figure_core_frame.F90), over implementation B's core on the seam's context (figure_core_state's
!< `cs_ctx`): the title bar (native/figure_glue_generated.cpp's `figure_main_menu_bar_begin` ported: Dear ImGui's main
!< menu bar, or a taller side bar with the menu bar's offset and padding, as figure_ui_window's
!< `ui_begin_main_menu_bar` builds its own), the current window's rectangle, the display's size, a clipped text on the
!< window's list (figure_ui_render's `ui_add_text` with its fine clip), a window begun with flags and its size limits,
!< a text item up to its NUL byte, and the largest alpha of the window's vertices (B's list holds them as Dear
!< ImGui's `VtxBuffer`). Texts are passed as Fortran strings, cut at their first NUL byte (no copy, no allocation).
use, intrinsic :: iso_c_binding, only : c_char, c_float, c_int, c_int32_t, c_null_char
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiDir_Up, ImGuiStyleVar_FramePadding, ImGuiWindowFlags_MenuBar, &
                                ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoScrollbar
use figure_core_state, only : cs_ctx
use figure_ui_layout, only : ui_get_frame_height, ui_get_window_pos, ui_get_window_size
use figure_ui_render, only : ui_add_text
use figure_ui_stack, only : ui_pop_style_var, ui_push_style_var
use figure_ui_widgets, only : ui_text
use figure_ui_window, only : ui_begin, ui_begin_main_menu_bar, ui_begin_menu_bar, ui_begin_viewport_side_bar, ui_end, &
                             ui_end_main_menu_bar, ui_set_next_window_size_constraints

implicit none
private
public :: core_main_menu_bar_begin, core_main_menu_bar_reopen, core_main_menu_bar_end
public :: core_current_window_rect, core_display_size, core_draw_text_clipped
public :: core_begin_window_flags, core_next_window_size_constraints, core_text_unformatted_z
public :: core_window_max_vertex_alpha

contains
   ! ---- the title bar ------------------------------------------------------------------------------------------------
   recursive function core_main_menu_bar_begin(h) result(open)
   !< FIGURE's title bar opened first in the frame at height `h` [pixels] (the hub's `frame_bar_begin`): Dear ImGui's
   !< main menu bar when `h` is not taller than it (`BeginMainMenuBar`); else its side bar ("##MainMenuBar",
   !< `BeginViewportSideBar`) of height `h` on the main viewport, the menu bar offset down by half the extra height and
   !< its frame padding grown, so that the menus (FIGURE's icon, the program's own appended later) stay centred, and
   !< the NoSavedSettings flag cleared as `BeginMainMenuBar` clears it. `core_main_menu_bar_end` after it, when true.
   real(c_float), intent(in) :: h     !< Height [pixels].
   logical                   :: open  !< Open.
   real(c_float)             :: menu  !< The main menu bar's height.
   real(c_float)             :: extra !< Half the extra height, floored.
   real(c_float)             :: pad   !< The menus' frame padding (y).
   logical                   :: bar   !< BeginMenuBar's result.

   menu = ui_get_frame_height(cs_ctx)
   if (h <= menu) then
      open = ui_begin_main_menu_bar(cs_ctx)
      return
   endif
   extra = real(floor(0.5_c_float * (h - menu)), c_float)
   cs_ctx%nw_menu_bar_offset_min = [cs_ctx%style%display_safe_area_padding(1),                                       &
                                    max(cs_ctx%style%display_safe_area_padding(2) - cs_ctx%style%frame_padding(2), &
                                        0.0_c_float) + extra]
   pad = max(0.0_c_float, 0.5_c_float * (h - cs_ctx%nw_menu_bar_offset_min(2) - cs_ctx%font_size))
   call ui_push_style_var(cs_ctx, int(ImGuiStyleVar_FramePadding, int32), [cs_ctx%style%frame_padding(1), pad])
   open = ui_begin_viewport_side_bar(cs_ctx, '##MainMenuBar', int(ImGuiDir_Up, int32), h,                    &
                                     ior(ior(ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoSavedSettings), &
                                         ImGuiWindowFlags_MenuBar))
   call ui_pop_style_var(cs_ctx)
   cs_ctx%nw_menu_bar_offset_min = 0.0_c_float
   if (.not. open) then
      call ui_end(cs_ctx)
      return
   endif
   cs_ctx%windows(cs_ctx%current_window)%flags = iand(cs_ctx%windows(cs_ctx%current_window)%flags, &
                                                      not(ImGuiWindowFlags_NoSavedSettings))
   bar = ui_begin_menu_bar(cs_ctx)
   endfunction core_main_menu_bar_begin

   recursive function core_main_menu_bar_reopen() result(open)
   !< `BeginMainMenuBar`: the bar opened again (appended to), after the program's menus.
   logical :: open !< Open.

   open = ui_begin_main_menu_bar(cs_ctx)
   endfunction core_main_menu_bar_reopen

   recursive subroutine core_main_menu_bar_end()
   !< `EndMainMenuBar`.

   call ui_end_main_menu_bar(cs_ctx)
   endsubroutine core_main_menu_bar_end

   ! ---- windows ------------------------------------------------------------------------------------------------------
   recursive subroutine core_current_window_rect(x, y, w, h)
   !< The current window's position and size [pixels] (`GetCurrentWindow()->Pos`, `->Size`).
   real(c_float), intent(out) :: x, y !< Position.
   real(c_float), intent(out) :: w, h !< Size.
   real(c_float)              :: v(2) !< A pair.

   v = ui_get_window_pos(cs_ctx)
   x = v(1)
   y = v(2)
   v = ui_get_window_size(cs_ctx)
   w = v(1)
   h = v(2)
   endsubroutine core_current_window_rect

   recursive subroutine core_display_size(w, h)
   !< The display's size [pixels] (`GetIO().DisplaySize`).
   real(c_float), intent(out) :: w, h !< Size.

   w = cs_ctx%display_size(1)
   h = cs_ctx%display_size(2)
   endsubroutine core_display_size

   recursive function core_begin_window_flags(name, flags) result(visible)
   !< `Begin(name, NULL, flags)`; `End` (figure_core's `core_end_window`) after it, whatever the result.
   character(len=*), intent(in) :: name    !< Title (and ID).
   integer(c_int),   intent(in) :: flags   !< ImGuiWindowFlags.
   logical                      :: visible !< Not collapsed nor clipped.

   visible = ui_begin(cs_ctx, name(1:cut(name)), int(flags, int32))
   endfunction core_begin_window_flags

   recursive subroutine core_next_window_size_constraints(min_w, min_h, max_w, max_h)
   !< `SetNextWindowSizeConstraints(ImVec2(min_w, min_h), ImVec2(max_w, max_h))`, no callback.
   real(c_float), intent(in) :: min_w, min_h !< The least size [pixels].
   real(c_float), intent(in) :: max_w, max_h !< The largest size [pixels].

   call ui_set_next_window_size_constraints(cs_ctx, min_w, min_h, max_w, max_h)
   endsubroutine core_next_window_size_constraints

   recursive function core_window_max_vertex_alpha() result(alpha)
   !< The largest alpha byte (0 to 255) of the vertices in the current window's draw list so far.
   integer(c_int) :: alpha !< Alpha.
   integer(int32) :: lw    !< The window whose list is drawn into.
   integer(int32) :: k     !< Vertex.

   alpha = 0_c_int
   if (cs_ctx%current_window <= 0_int32) return
   lw = cs_ctx%windows(cs_ctx%current_window)%dl_window
   if (lw <= 0_int32) return
   associate(dl => cs_ctx%windows(lw)%draw_list%dl)
   do k = 1_int32, dl%nvtx
      alpha = max(alpha, int(iand(ishft(dl%vtx(k)%col, -24), 255_c_int32_t), c_int))
   enddo
   endassociate
   endfunction core_window_max_vertex_alpha

   ! ---- text ---------------------------------------------------------------------------------------------------------
   recursive subroutine core_text_unformatted_z(text)
   !< `TextUnformatted(text)` of a text that ends with a NUL byte (what follows the first NUL is not drawn), passed
   !< as is: no copy.
   character(kind=c_char, len=*), intent(in) :: text !< Text (UTF-8), NUL-terminated.

   call ui_text(cs_ctx, text(1:cut(text)))
   endsubroutine core_text_unformatted_z

   recursive subroutine core_draw_text_clipped(x, y, col, text, x0, y0, x1, y1)
   !< `GetWindowDrawList()->AddText(NULL, 0, ImVec2(x, y), col, text, NULL, 0, &clip)`: a text in the current font at
   !< its size, its top-left corner at (x, y), clipped to the rectangle (x0, y0)-(x1, y1) [pixels].
   real(c_float),    intent(in) :: x, y           !< Position.
   integer(c_int),   intent(in) :: col            !< Packed colour.
   character(len=*), intent(in) :: text           !< Text (UTF-8; up to a NUL byte).
   real(c_float),    intent(in) :: x0, y0, x1, y1 !< Clip rectangle.

   call ui_add_text(cs_ctx, x, y, int(col, c_int32_t), text(1:cut(text)), fine_clip=[x0, y0, x1, y1])
   endsubroutine core_draw_text_clipped

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   pure function cut(s) result(n)
   !< The length of `s` up to its first NUL byte (the C string's).
   character(len=*), intent(in) :: s !< String.
   integer                      :: n !< Length.

   n = index(s, c_null_char) - 1
   if (n < 0) n = len(s)
   endfunction cut
endmodule figure_core_frame
