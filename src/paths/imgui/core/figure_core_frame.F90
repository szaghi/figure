!< figure_core_frame, the core's part of FIGURE's window frame: the title bar and the notifications.
module figure_core_frame
!< figure_core_frame, the core's part of FIGURE's window frame: the title bar and the notifications.
!<
!< szaghi/figure#15 G3 (the hub map's H4), implementation A (over Dear ImGui, through cimgui and the generated glue):
!< what the Fortran path's figure_hub_frame (src/paths/fortran/hub/) asks of the core and figure_core does not give,
!< as native/figure_native.cpp's frame_bar_open, frame_bar_close and draw_notifications ask it of Dear ImGui:
!<
!< - the bar opened first in the frame at its height (`core_main_menu_bar_begin`: the hub's frame_bar_begin, Dear
!<   ImGui's main menu bar or, taller, its side bar with the menu bar's offset, the menus centred), opened again after
!<   the program's menus (`core_main_menu_bar_reopen`) and closed (`core_main_menu_bar_end`);
!< - the current window's rectangle (`core_current_window_rect`), the display's size (`core_display_size`);
!< - a text drawn in the current window clipped to a rectangle, Dear ImGui's font at its size
!<   (`core_draw_text_clipped`);
!< - a window begun with flags (`core_begin_window_flags`) and its size limits (`core_next_window_size_constraints`);
!< - a text item of a text already NUL-terminated, with no copy (`core_text_unformatted_z`: a notification's text and
!<   icon, kept terminated by their store, so that no frame copies nor allocates);
!< - the largest alpha of the current window's vertices so far (`core_window_max_vertex_alpha`: the fade the tests read).
!<
!< Sizes and positions are single precision, as Dear ImGui computes them. Strings go through the module's buffer
!< (NUL-terminated copies, no allocation; a longer one is copied with an allocation). Kept beside figure_core (one
!< module per subject, as figure_core_app): implementation B of the core provides the same names at the switch (H9).
use, intrinsic :: iso_c_binding, only : c_char, c_f_pointer, c_float, c_int, c_loc, c_null_char, c_null_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui, only : im_vec2, igBegin, igBeginMainMenuBar, igEndMainMenuBar, igGetIO_Nil, &
                          igGetWindowDrawList, igGetWindowPos, igGetWindowSize, igTextUnformatted
use figure_cimgui_core, only : ImDrawList_AddText_FontPtr, figure_main_menu_bar_begin, &
                               figure_next_window_size_constraints, figure_window_max_vertex_alpha

implicit none
private
public :: core_main_menu_bar_begin, core_main_menu_bar_reopen, core_main_menu_bar_end
public :: core_current_window_rect, core_display_size, core_draw_text_clipped
public :: core_begin_window_flags, core_next_window_size_constraints, core_text_unformatted_z
public :: core_window_max_vertex_alpha

integer(int32), parameter :: BUF_LEN = 4096_int32 !< Strings copied into the module's buffer up to this length.

type, bind(C) :: io_head
   !< ImGuiIO's first members (imgui.h, 1.93), up to DisplaySize.
   integer(c_int) :: config_flags    !< ConfigFlags.
   integer(c_int) :: backend_flags   !< BackendFlags.
   real(c_float)  :: display_size(2) !< DisplaySize.
endtype io_head

character(kind=c_char, len=BUF_LEN + 1), target, save :: buf !< A string, NUL-terminated.

contains
   ! ---- the title bar ------------------------------------------------------------------------------------------------
   recursive function core_main_menu_bar_begin(h) result(open)
   !< FIGURE's title bar opened first in the frame at height `h` [pixels] (the hub's `frame_bar_begin`): Dear ImGui's
   !< main menu bar when `h` is not taller than it (`BeginMainMenuBar`); else its side bar ("##MainMenuBar",
   !< `BeginViewportSideBar`) of height `h` on the main viewport, the menu bar offset down by half the extra height and
   !< its frame padding grown, so that the menus (FIGURE's icon, the program's own appended later) stay centred, and
   !< the NoSavedSettings flag cleared as `BeginMainMenuBar` clears it. `core_main_menu_bar_end` after it, when true.
   real(c_float), intent(in) :: h    !< Height [pixels].
   logical                   :: open !< Open.

   open = figure_main_menu_bar_begin(h) /= 0_c_int
   endfunction core_main_menu_bar_begin

   recursive function core_main_menu_bar_reopen() result(open)
   !< `BeginMainMenuBar`: the bar opened again (appended to), after the program's menus.
   logical :: open !< Open.

   open = logical(igBeginMainMenuBar())
   endfunction core_main_menu_bar_reopen

   recursive subroutine core_main_menu_bar_end()
   !< `EndMainMenuBar`.

   call igEndMainMenuBar()
   endsubroutine core_main_menu_bar_end

   ! ---- windows ------------------------------------------------------------------------------------------------------
   recursive subroutine core_current_window_rect(x, y, w, h)
   !< The current window's position and size [pixels] (`GetCurrentWindow()->Pos`, `->Size`).
   real(c_float), intent(out) :: x, y !< Position.
   real(c_float), intent(out) :: w, h !< Size.
   type(im_vec2)              :: v    !< C value.

   v = igGetWindowPos()
   x = v%x
   y = v%y
   v = igGetWindowSize()
   w = v%x
   h = v%y
   endsubroutine core_current_window_rect

   recursive subroutine core_display_size(w, h)
   !< The display's size [pixels] (`GetIO().DisplaySize`).
   real(c_float), intent(out) :: w, h !< Size.
   type(io_head), pointer     :: io   !< Dear ImGui's io.

   call c_f_pointer(igGetIO_Nil(), io)
   w = io%display_size(1)
   h = io%display_size(2)
   endsubroutine core_display_size

   recursive function core_begin_window_flags(name, flags) result(visible)
   !< `Begin(name, NULL, flags)`; `End` (figure_core's `core_end_window`) after it, whatever the result.
   character(len=*), intent(in) :: name    !< Title (and ID).
   integer(c_int),   intent(in) :: flags   !< ImGuiWindowFlags.
   logical                      :: visible !< Not collapsed nor clipped.

   if (len(name) <= BUF_LEN) then
      call to_buf(name)
      visible = logical(igBegin(buf, c_null_ptr, flags))
   else
      visible = begin_long(name, flags)
   endif
   endfunction core_begin_window_flags

   recursive subroutine core_next_window_size_constraints(min_w, min_h, max_w, max_h)
   !< `SetNextWindowSizeConstraints(ImVec2(min_w, min_h), ImVec2(max_w, max_h))`, no callback.
   real(c_float), intent(in) :: min_w, min_h !< The least size [pixels].
   real(c_float), intent(in) :: max_w, max_h !< The largest size [pixels].

   call figure_next_window_size_constraints(min_w, min_h, max_w, max_h)
   endsubroutine core_next_window_size_constraints

   recursive function core_window_max_vertex_alpha() result(alpha)
   !< The largest alpha byte (0 to 255) of the vertices in the current window's draw list so far.
   integer(c_int) :: alpha !< Alpha.

   alpha = figure_window_max_vertex_alpha()
   endfunction core_window_max_vertex_alpha

   ! ---- text ---------------------------------------------------------------------------------------------------------
   recursive subroutine core_text_unformatted_z(text)
   !< `TextUnformatted(text)` of a text that ends with a NUL byte (what follows the first NUL is not drawn), passed
   !< as is: no copy.
   character(kind=c_char, len=*), intent(in) :: text !< Text (UTF-8), NUL-terminated.

   call igTextUnformatted(text, c_null_ptr)
   endsubroutine core_text_unformatted_z

   recursive subroutine core_draw_text_clipped(x, y, col, text, x0, y0, x1, y1)
   !< `GetWindowDrawList()->AddText(NULL, 0, ImVec2(x, y), col, text, NULL, 0, &clip)`: a text in the current font at
   !< its size, its top-left corner at (x, y), clipped to the rectangle (x0, y0)-(x1, y1) [pixels].
   real(c_float),    intent(in) :: x, y           !< Position.
   integer(c_int),   intent(in) :: col            !< Packed colour.
   character(len=*), intent(in) :: text           !< Text (UTF-8; up to a NUL byte).
   real(c_float),    intent(in) :: x0, y0, x1, y1 !< Clip rectangle.
   real(c_float), target        :: clip(4)        !< C `ImVec4`.

   clip(1) = x0
   clip(2) = y0
   clip(3) = x1
   clip(4) = y1
   if (len(text) <= BUF_LEN) then
      call to_buf(text)
      call ImDrawList_AddText_FontPtr(igGetWindowDrawList(), c_null_ptr, 0.0_c_float, im_vec2(x, y), col, buf, c_null_ptr, &
                                      0.0_c_float, c_loc(clip))
   else
      call draw_long(x, y, col, text, clip)
   endif
   endsubroutine core_draw_text_clipped

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   recursive subroutine to_buf(s)
   !< `s` copied into the buffer, NUL-terminated (`len(s) <= BUF_LEN`).
   character(len=*), intent(in) :: s !< String.

   buf(1:len(s)) = s
   buf(len(s) + 1:len(s) + 1) = c_null_char
   endsubroutine to_buf

   recursive function begin_long(name, flags) result(visible)
   !< `core_begin_window_flags` of a name longer than the buffer (apart: its allocatable local costs every call a check).
   character(len=*), intent(in) :: name    !< Name.
   integer(c_int),   intent(in) :: flags   !< Flags.
   logical                      :: visible !< Visible.
   character(kind=c_char, len=:), allocatable :: long !< The name, NUL-terminated.

   long = name//c_null_char
   visible = logical(igBegin(long, c_null_ptr, flags))
   endfunction begin_long

   recursive subroutine draw_long(x, y, col, text, clip)
   !< `core_draw_text_clipped` of a text longer than the buffer.
   real(c_float),         intent(in) :: x, y    !< Position.
   integer(c_int),        intent(in) :: col     !< Colour.
   character(len=*),      intent(in) :: text    !< Text.
   real(c_float), target, intent(in) :: clip(4) !< Clip rectangle.
   character(kind=c_char, len=:), allocatable :: long !< The text, NUL-terminated.

   long = text//c_null_char
   call ImDrawList_AddText_FontPtr(igGetWindowDrawList(), c_null_ptr, 0.0_c_float, im_vec2(x, y), col, long, c_null_ptr, &
                                   0.0_c_float, c_loc(clip))
   endsubroutine draw_long
endmodule figure_core_frame
