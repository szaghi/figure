!< figure_hub_frame, the window frame's content on the Fortran path, in Fortran: the title bar, the icon, the notifications.
module figure_hub_frame
!< figure_hub_frame, the window frame's content on the Fortran path, in Fortran: the title bar, the icon, the notifications.
!<
!< szaghi/figure#15 G3, the hub map's H4 (S2). The same names, arguments, statuses and messages as v0.9.0's src/paths/imgui/hub/
!< (native/figure_native.cpp's `fig_set_icon_rgba`, `fig_set_icon_glyph`, `fig_frame_hit`, `fig_frame_rect`,
!< `fig_frame_state`, `fig_notify`, `fig_notification_count`, `fig_notification_get`, `fig_notification_alpha` and
!< `fig_notification_rect`), here in Fortran over figure_core (implementation A until H9):
!<
!< - the title bar of `decorations='figure'` (frame_bar_open, frame_bar_close of figure_native.cpp 1965-2161): Dear
!<   ImGui's main menu bar opened first in the frame at the bar's height (a look's TitleBarHeight, scaled, or the menu
!<   bar's), in the palette's surface colour, with the space of the buttons when they are on the left and the icon
!<   (a glyph in the accent colour, or an image's texture); opened again after the program's menus for the title,
!<   centred where it covers neither the menus nor the buttons, and the minimize, maximize (restore) and close buttons,
!<   drawn shapes; a double-click on the empty bar toggles maximize. The rectangles are kept as the hit test's geometry
!<   (figure_hub_leaves' `hub_frame_hit`, packed as `fig_frame_hit_at`'s floats). Minimize and maximize act on the
!<   window in window mode, else they are recorded as state; close is `hub_quit_click` (a request with confirm_quit,
!<   else the end of the loop). The title is always drawn as focused but in window mode outside a capture;
!< - the notifications (draw_notifications, 1886-1963): the last 100 kept, oldest first, in a ring of preallocated
!<   records (each text and icon kept NUL-terminated as given, so that a frame draws them with no copy); those still
!<   shown drawn after the program's windows, newest at the bottom-right corner of the work area, stacked upwards, each
!<   in its kind's role with its icon; their age grows by Dear ImGui's frame time; in the last half second of their
!<   time they fade out (and ask two more frames); a click dismisses one. Their rectangles and largest vertex alphas
!<   (the tests') go to preallocated arrays; each window's name is built in a fixed buffer with a hand-written integer
!<   conversion: a frame neither allocates nor formats;
!< - the icon: its checks and messages (2167-2181: one code point, a glyph of the bundled Lucide font), then, for a
!<   window's program captured headless (FIGURE_CAPTURE_HEADLESS), the bar's icon (the glyph, or a texture of the
!<   image); in window mode (H5, 2782-2850) the window's icon for the system (figure_hub_window's `win_set_icon`:
!<   `SDL_SetWindowIcon`), an image's or a glyph's rendered as `render_icon_glyph` renders it (2183-2227: the glyph in
!<   the palette's text on accent colour on a rounded square of its accent), and the bar's icon (the glyph drawn as
!<   text, or a GL texture of the image: `win_icon_texture`), released with the GL objects at the loop's shutdown
!<   (`frame_release_gl`); the window's hit test reads the bar's geometry (`frame_hit_test`, SDL's callback).
!<
!< The Fortran frame owns these between `frame_init` and `frame_reset` (path-only procedures of the Fortran loop, with
!< `frame_bar_open`, `frame_bar_close` and `frame_notes_draw`, which it calls where the hub calls its own: the bar's
!< start after `NewFrame`, its end after the scope record's end, the notifications after the program's message
!< boxes). Outside them, where the C++ hub answers (figure_core_refloop's `REF_C_HUB`, implementation A), every entry
!< calls its C entry (the C++ loop's frame), so that the public API is unchanged until the Fortran loop owns the
!< session; without it (implementation B) the Fortran frame answers in any state, its state fresh outside a session as
!< the C++'s is before init ("figure is not initialized", no icon without a window, no notification). The hub's state the frame reads (mode, capture, content scale, window, the
!< style's derived state, frames asked, quit) is figure_hub_state's. Main thread only (the hub's: notify refuses a
!< task; the queries are the tests'). Every procedure is `recursive` (ifx keeps a non-recursive procedure's locals in
!< static memory).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_float, c_int, c_int64_t, c_int8_t, &
                                        c_loc, c_long_long, c_null_char, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_STATE, FIG_OK
use figure_core_refloop, only : REF_C_HUB, ref_frame_hit, ref_frame_rect, ref_frame_state, ref_notification_alpha, &
                                ref_notification_count, ref_notification_get, ref_notification_rect, ref_notify,   &
                                ref_set_icon_glyph, ref_set_icon_rgba
use figure_hub_error, only : hub_last_error_set
use figure_cimgui_enums, only : ImGuiCol_Border, ImGuiCol_Button, ImGuiCol_CheckMark, ImGuiCol_FrameBg, ImGuiCol_Header, &
                                ImGuiCol_MenuBarBg, ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCol_WindowBg, &
                                ImGuiCond_Always, ImGuiStyleVar_Alpha, ImGuiStyleVar_ItemSpacing, &
                                ImGuiStyleVar_WindowBorderSize, ImGuiStyleVar_WindowPadding, &
                                ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoDecoration, &
                                ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoMove, &
                                ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoSavedSettings
use figure_core, only : core_delta_time, core_end_window, core_item_active, core_push_style_var, core_style_vec2, &
                        core_text_size
use figure_core_app, only : core_app_next_window_pos, core_app_pop_text_wrap_pos, core_app_push_text_wrap_pos, &
                            core_app_work_rect
use figure_core_frame, only : core_begin_window_flags, core_current_window_rect, core_display_size, &
                              core_draw_text_clipped, core_main_menu_bar_begin, core_main_menu_bar_end, &
                              core_main_menu_bar_reopen, core_next_window_size_constraints, core_text_unformatted_z, &
                              core_window_max_vertex_alpha
use figure_core_layout, only : cl_color_u32_rgba, cl_cursor_screen_pos, cl_draw_line, cl_draw_rect, cl_draw_rect_filled, &
                               cl_dummy, cl_font_size, cl_frame_height, cl_image, cl_item_hovered, cl_item_rect_max, &
                               cl_item_rect_min, cl_pop_style_color, cl_push_style_color
use figure_core_text, only : ct_bring_to_front, ct_invisible_button, ct_mouse_clicked, ct_mouse_double_clicked, &
                             ct_mouse_pos, ct_pop_id, ct_pop_style_var, ct_push_id_int, ct_same_line, &
                             ct_set_cursor_screen_pos, ct_style_color, ct_window_hovered, ct_window_pos, ct_window_size
use figure_font_bytes, only : FONT_LUCIDE, font_bytes
use figure_hub_leaves, only : hub_frame_hit, hub_theme_contrast
use figure_hub_state, only : HUB_MODE_HEADLESS, HUB_MODE_NONE, HUB_MODE_WINDOW, hub_capture_on, hub_content_scale, &
                             hub_frames_at_least, hub_mode, hub_quit_click, hub_style_get, hub_wake, hub_window_handle
use figure_hub_textures, only : loop_texture_create, loop_texture_destroy, loop_texture_update
use figure_hub_window, only : win_icon_texture, win_set_icon, win_texture_destroy
use figure_hub_types, only : FRAME_BAR, FRAME_CLOSE, FRAME_GEOM_FLOATS, FRAME_ICON, FRAME_MAXIMIZE, FRAME_MENUS, &
                             FRAME_MINIMIZE, FRAME_PARTS, FRAME_TITLE, HIT_DRAG, ROLE_ACCENT, ROLE_BACKGROUND, ROLE_BORDER, &
                             ROLE_COUNT, ROLE_DIMMED_TEXT, ROLE_ERROR, ROLE_RAISED_SURFACE, ROLE_SELECTION, ROLE_SUCCESS, &
                             ROLE_SURFACE, ROLE_TEXT, ROLE_TEXT_ON_ACCENT, ROLE_WARNING, theme_color
use figure_os_task, only : os_task_refuse
use figure_ui_font, only : text_char_from_utf8
use figure_ui_stb, only : fig_stbtt_find_glyph, fig_stbtt_font_offset, fig_stbtt_fontinfo_size, fig_stbtt_glyph_box, &
                          fig_stbtt_init_font, fig_stbtt_make_glyph_prefilter, fig_stbtt_scale_for_pixel_height

implicit none
private
public :: frame_set_icon_rgba, frame_set_icon_glyph, frame_hit, frame_rect, frame_state
public :: notify, notification_count, notification_get, notification_alpha, notification_rect
public :: frame_init, frame_bar_open, frame_bar_close, frame_notes_draw, frame_reset, frame_release_gl, frame_hit_test

integer,          parameter :: NOTE_KEEP = 100                  !< Notifications kept.
real(c_float),    parameter :: NOTE_FADE = 0.5_c_float          !< Their fade [s].
character(len=*), parameter :: NOTE_NAME = '##figure notification ' !< Their windows' names, before the id.
integer(c_int),   parameter :: NOTE_FLAGS = ior(ior(ior(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize), &
                                                    ior(ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoFocusOnAppearing)), &
                                                ior(ior(ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoDocking), &
                                                    ImGuiWindowFlags_NoMove)) !< Their windows' flags.
integer(c_int),   parameter :: ROLE_OF(0:3) = [ROLE_ACCENT, ROLE_SUCCESS, ROLE_WARNING, ROLE_ERROR] !< A kind's role.
real(c_float),    parameter :: BORDER_FRESH = 6.0_c_float       !< frame_geom_t's border before a bar is drawn.
integer(c_int64_t), parameter :: SDL_WINDOW_MINIMIZED   = int(z'40', c_int64_t)  !< SDL_WINDOW_MINIMIZED.
integer(c_int64_t), parameter :: SDL_WINDOW_MAXIMIZED   = int(z'80', c_int64_t)  !< SDL_WINDOW_MAXIMIZED.
integer(c_int64_t), parameter :: SDL_WINDOW_INPUT_FOCUS = int(z'200', c_int64_t) !< SDL_WINDOW_INPUT_FOCUS.
integer(c_int),   parameter :: ICON_SIDE_MAX = 1024_c_int       !< An icon image's largest side [pixels].
integer(c_int),   parameter :: ICON_GLYPH_SIDE = 64_c_int       !< A glyph's icon for the system [pixels].

type, bind(C) :: sdl_point
   !< `SDL_Point`: the hit test's point.
   integer(c_int) :: x !< Abscissa [pixels].
   integer(c_int) :: y !< Ordinate [pixels].
endtype sdl_point

type :: note_t
   !< A notification (figure_native.cpp's note_t).
   integer(c_int)                :: id = 0_c_int          !< Its number (from 1, never reused).
   integer(c_int)                :: kind = 0_c_int        !< 0 info, 1 success, 2 warning, 3 error.
   character(len=:), allocatable :: text                  !< Its text as given, then a NUL.
   character(len=:), allocatable :: icon                  !< Its icon as given, then a NUL.
   real(c_float)                 :: seconds = 5.0_c_float !< Time shown [s] (<= 0: until dismissed).
   real(c_float)                 :: age = 0.0_c_float     !< Time shown so far [s].
   logical                       :: shown = .true.        !< Still shown.
endtype note_t

interface
   function SDL_GetWindowFlags(window) result(flags) bind(C, name='SDL_GetWindowFlags')
   !< The window's flags (SDL_WindowFlags, Uint64).
   import :: c_int64_t, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   integer(c_int64_t) :: flags  !< Flags.
   endfunction SDL_GetWindowFlags

   function SDL_MinimizeWindow(window) result(ok) bind(C, name='SDL_MinimizeWindow')
   !< The window minimized.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   logical(c_bool)    :: ok     !< Done.
   endfunction SDL_MinimizeWindow

   function SDL_MaximizeWindow(window) result(ok) bind(C, name='SDL_MaximizeWindow')
   !< The window maximized.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   logical(c_bool)    :: ok     !< Done.
   endfunction SDL_MaximizeWindow

   function SDL_RestoreWindow(window) result(ok) bind(C, name='SDL_RestoreWindow')
   !< The window restored.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   logical(c_bool)    :: ok     !< Done.
   endfunction SDL_RestoreWindow
endinterface

! The frame (figure_native.cpp's st.frame), owned between frame_init and frame_reset
logical,              save :: owned = .false.          !< The Fortran frame answers (else the hub's C entries).
logical,              save :: bar_on = .false.         !< `st.frame.on`: the title bar is drawn.
logical,              save :: buttons_left = .false.   !< `st.frame.buttons_left`.
logical,              save :: window_capture = .false. !< `st.window_capture`: a window's program captured headless.
logical,              save :: minimized = .false.      !< `st.frame.minimized`: recorded (not window mode).
logical,              save :: maximized = .false.      !< `st.frame.maximized`: recorded (not window mode).
character(len=:), allocatable, save :: icon_glyph      !< `st.frame.icon_glyph`, then a NUL ('' none).
integer(c_long_long), save :: icon_tex = 0_c_long_long !< `st.frame.icon_tex`: the bar's texture (0 none).
integer(c_int),       save :: icon_w = 0_c_int         !< Its width [pixels].
integer(c_int),       save :: icon_h = 0_c_int         !< Its height [pixels].
real(c_float),        save :: geom(FRAME_GEOM_FLOATS) = 0.0_c_float !< `st.frame.geom`, packed (`frame_pack`; fresh
                                                                    !< from `frame_init`).
! The notifications (figure_native.cpp's notes, next_note, note_rects, note_alphas)
type(note_t),  target, save :: notes(NOTE_KEEP)       !< The ring, `n_notes` from slot `first` (the oldest).
integer,               save :: first = 1              !< The oldest's slot.
integer,               save :: n_notes = 0            !< Kept.
integer(c_int),        save :: next_note = 1_c_int    !< The next one's number (never reset, as the hub's).
real(c_float),         save :: note_rects(4, NOTE_KEEP) = 0.0_c_float !< The last frame's shown, newest first.
real(c_float),         save :: note_alphas(NOTE_KEEP) = 0.0_c_float   !< ... their largest vertex alpha.
integer,               save :: n_rects = 0            !< Shown in the last frame.

contains
   ! ---- the Fortran loop's (path-only) -------------------------------------------------------------------------------
   recursive subroutine frame_init(on, left, captured)
   !< The Fortran frame owns the bar and the notifications from now (the loop's init: `st.frame.on`,
   !< `st.frame.buttons_left`, `st.window_capture`), fresh: no notification, no icon, nothing recorded.
   logical, intent(in) :: on       !< The title bar is drawn (`decorations='figure'`).
   logical, intent(in) :: left     !< Its buttons on the left.
   logical, intent(in) :: captured !< A window's program captured headless (its set_icon gives the bar its icon).

   call frame_reset()
   owned = .true.
   bar_on = on
   buttons_left = left
   window_capture = captured
   endsubroutine frame_init

   recursive subroutine frame_reset()
   !< The Fortran frame forgotten (the loop's shutdown: `st = state_t{}`, `notes.clear()`, `note_rects.clear()`): every
   !< entry the hub's again. The bar's texture is not destroyed: the loop's shutdown releases every texture.
   integer :: k !< Slot.

   owned = .false.
   bar_on = .false.
   buttons_left = .false.
   window_capture = .false.
   minimized = .false.
   maximized = .false.
   icon_glyph = ''
   icon_tex = 0_c_long_long
   icon_w = 0_c_int
   icon_h = 0_c_int
   call geom_clear(geom)
   do k = 1, NOTE_KEEP
      if (allocated(notes(k)%text)) deallocate(notes(k)%text)
      if (allocated(notes(k)%icon)) deallocate(notes(k)%icon)
   enddo
   first = 1
   n_notes = 0
   n_rects = 0
   note_alphas = 0.0_c_float
   endsubroutine frame_reset

   recursive subroutine frame_release_gl()
   !< A window's GL objects of the frame released while its context is current (the loop's shutdown, before the
   !< program's textures: `p_glDeleteTextures(1, &st.frame.icon_tex)`): the bar's icon texture. Nothing outside window
   !< mode (a window's program captured headless has its bar's icon among the program's textures).

   if (.not. owned) return
   if (hub_mode() /= HUB_MODE_WINDOW .or. window_capture) return
   if (icon_tex /= 0_c_long_long) call win_texture_destroy(icon_tex)
   icon_tex = 0_c_long_long
   endsubroutine frame_release_gl

   recursive function frame_hit_test(window, point, data) result(hit) bind(C)
   !< SDL's hit test of a window with FIGURE's frame (`frame_hit_test`, SDL_SetWindowHitTest's callback): the class of
   !< the point from the last frame's bar (`SDL_HitTestResult`). On the main thread during the event pump; nothing
   !< allocated.
   type(c_ptr),     value      :: window !< SDL_Window* (not used).
   type(sdl_point), intent(in) :: point  !< The point [pixels].
   type(c_ptr),     value      :: data   !< Not used.
   integer(c_int)              :: hit    !< SDL_HitTestResult.

   hit = hub_frame_hit(geom, real(point%x, c_float), real(point%y, c_float))
   endfunction frame_hit_test

   recursive subroutine frame_bar_open()
   !< The start of the bar (`frame_bar_open`), the frame's first drawing: Dear ImGui's main menu bar in the palette's
   !< surface colour at the bar's height, the space of the buttons when they are on the left, and the icon; its
   !< rectangle kept for the hit test.
   type(theme_color) :: r(0:ROLE_COUNT - 1) !< The roles.
   real(c_float)     :: x, y, w, h          !< The bar.
   real(c_float)     :: icon(4)             !< The icon's rectangle.
   real(c_float)     :: side                !< The image's side.
   logical           :: open                !< The bar is open.

   if (.not. (owned .and. bar_on)) return
   call roles_in_effect(r)
   call cl_push_style_color(ImGuiCol_MenuBarBg, v4(r(ROLE_SURFACE)))
   call cl_push_style_color(ImGuiCol_WindowBg, v4(r(ROLE_SURFACE)))
   open = core_main_menu_bar_begin(bar_height())
   call cl_pop_style_color(2_c_int)
   if (.not. open) return
   call core_current_window_rect(x, y, w, h)
   if (buttons_left) call cl_dummy((3.0_c_float * 1.6_c_float) * h, h)
   icon = 0.0_c_float
   if (len(icon_glyph) > 0) then
      call cl_push_style_color(ImGuiCol_Text, v4(r(ROLE_ACCENT))) ! TextColored
      call core_text_unformatted_z(icon_glyph)
      call cl_pop_style_color(1_c_int)
   elseif (icon_tex /= 0_c_long_long) then
      side = cl_font_size()
      call cl_image(icon_tex, side, side, 0.0_c_float, 0.0_c_float, 1.0_c_float, 1.0_c_float)
   endif
   if (len(icon_glyph) > 0 .or. icon_tex /= 0_c_long_long) then
      call cl_item_rect_min(icon(1), icon(2))
      call cl_item_rect_max(icon(3), icon(4))
   endif
   call part_set(geom, FRAME_ICON, icon(1), icon(2), icon(3), icon(4))
   call core_main_menu_bar_end()
   endsubroutine frame_bar_open

   recursive subroutine frame_bar_close(title)
   !< The end of the bar (`frame_bar_close`), after the program's menus: the title, centred where it covers neither
   !< the menus nor the buttons, the minimize, maximize (restore) and close buttons and their actions, a double-click
   !< on the empty bar toggling maximize; then the geometry for the hit test.
   character(len=*), intent(in) :: title !< The window's title.
   type(theme_color)  :: r(0:ROLE_COUNT - 1) !< The roles.
   real(c_float)      :: g(FRAME_GEOM_FLOATS) !< The new geometry.
   real(c_float)      :: px, py, sx, sy       !< The bar.
   real(c_float)      :: h, bw, b0            !< Its height, a button's width, the buttons' left edge.
   real(c_float)      :: menus_end, menus_start, unused !< The program's menus.
   real(c_float)      :: tsx, tsy             !< The title's size.
   real(c_float)      :: free0, free1, tx, ty !< Where the title may go, where it goes.
   real(c_float)      :: spacing              !< ItemSpacing.x.
   real(c_float)      :: dw, dh               !< The display.
   real(c_float)      :: t, s, q, cx, cy      !< Line thickness, a shape's half side, restore offset, its centre.
   real(c_float)      :: rc(4)                !< A button.
   real(c_float)      :: mx, my               !< The mouse.
   real(real64)       :: d1, d2               !< Doubles from the core.
   type(theme_color)  :: on_error, ink, fill  !< Colours.
   integer(c_int)     :: col                  !< Packed colour.
   integer(c_int)     :: k, p                 !< Button, part.
   integer(c_int), parameter :: ORDER(0:2) = [FRAME_MINIMIZE, FRAME_MAXIMIZE, FRAME_CLOSE] !< The buttons' order.
   integer(c_int), parameter :: LEFT_ORDER(0:2) = [FRAME_CLOSE, FRAME_MINIMIZE, FRAME_MAXIMIZE] !< macOS: close first.
   logical            :: focused, clicked, hovered, held, is_max !< State.

   if (.not. (owned .and. bar_on)) return
   call roles_in_effect(r)
   if (.not. core_main_menu_bar_reopen()) return
   call core_current_window_rect(px, py, sx, sy)
   h = sy
   bw = 1.6_c_float * h
   call cl_cursor_screen_pos(menus_end, unused) ! where the next menu would go: after the program's
   g = 0.0_c_float
   g(1) = 1.0_c_float
   call core_display_size(dw, dh)
   g(2) = dw
   g(3) = dh
   g(4) = 6.0_c_float * scale()
   is_max = frame_maximized()
   g(5) = merge(1.0_c_float, 0.0_c_float, is_max)
   call part_set(g, FRAME_BAR, px, py, px + sx, py + sy)
   call part_set(g, FRAME_ICON, part(geom, FRAME_ICON, 1), part(geom, FRAME_ICON, 2), part(geom, FRAME_ICON, 3), &
                 part(geom, FRAME_ICON, 4))
   if (buttons_left) then
      b0 = px
   else
      b0 = (px + sx) - (3.0_c_float * bw)
   endif
   do k = 0_c_int, 2_c_int
      if (buttons_left) then
         p = LEFT_ORDER(k)
      else
         p = ORDER(k)
      endif
      call part_set(g, p, b0 + (real(k, c_float) * bw), py, b0 + (real(k + 1_c_int, c_float) * bw), py + h)
   enddo
   if (buttons_left) then
      menus_start = b0 + (3.0_c_float * bw)
   else
      menus_start = px
   endif
   call part_set(g, FRAME_MENUS, max(menus_start, part(g, FRAME_ICON, 3)), py, menus_end, py + h)
   ! the title, centred in the bar; moved right of the menus or clipped before the buttons when they are in the way
   focused = frame_focused()
   call core_text_size(title, d1, d2)
   tsx = real(d1, c_float)
   tsy = real(d2, c_float)
   call core_style_vec2(ImGuiStyleVar_ItemSpacing, d1, d2)
   spacing = real(d1, c_float)
   free0 = menus_end + (spacing * 2.0_c_float)
   if (buttons_left) then
      free1 = (px + sx) - spacing
   else
      free1 = b0
   endif
   tx = px + (0.5_c_float * (sx - tsx))
   if (tx < free0) tx = free0
   ty = py + (0.5_c_float * (h - tsy))
   if (free1 > tx) then
      if (focused) then
         col = cl_color_u32_rgba(v4(r(ROLE_TEXT)))
      else
         col = cl_color_u32_rgba(v4(r(ROLE_DIMMED_TEXT)))
      endif
      call core_draw_text_clipped(tx, ty, col, title, tx, py, free1, py + h)
      call part_set(g, FRAME_TITLE, tx, py, min(tx + tsx, free1), py + h)
   endif
   ! the buttons: drawn shapes, hovered in a mix of the surface toward the text, close in the error colour
   if (hub_theme_contrast(r(ROLE_TEXT), r(ROLE_ERROR)) >= hub_theme_contrast(r(ROLE_BACKGROUND), r(ROLE_ERROR))) then
      on_error = r(ROLE_TEXT)
   else
      on_error = r(ROLE_BACKGROUND)
   endif
   t = max(1.0_c_float, anint(scale()))
   do k = 0_c_int, 2_c_int
      p = ORDER(k)
      rc(1) = part(g, p, 1)
      rc(2) = part(g, p, 2)
      rc(3) = part(g, p, 3)
      rc(4) = part(g, p, 4)
      call ct_set_cursor_screen_pos(rc(1), rc(2))
      call ct_push_id_int(p)
      clicked = ct_invisible_button('##frame_button', rc(3) - rc(1), rc(4) - rc(2))
      hovered = cl_item_hovered()
      held = core_item_active()
      call ct_pop_id()
      ink = r(ROLE_TEXT)
      if (hovered .or. held) then
         if (p == FRAME_CLOSE) then
            fill = r(ROLE_ERROR)
         elseif (held) then
            fill = mix(r(ROLE_SURFACE), r(ROLE_TEXT), 0.24_c_float)
         else
            fill = mix(r(ROLE_SURFACE), r(ROLE_TEXT), 0.14_c_float)
         endif
         call cl_draw_rect_filled(rc(1), rc(2), rc(3), rc(4), cl_color_u32_rgba(v4(fill)), 0.0_c_float)
         if (p == FRAME_CLOSE) ink = on_error
      endif
      col = cl_color_u32_rgba(v4(ink))
      cx = anint(0.5_c_float * (rc(1) + rc(3))) + 0.5_c_float
      cy = anint(0.5_c_float * (rc(2) + rc(4))) + 0.5_c_float
      s = anint(0.22_c_float * h)
      if (p == FRAME_MINIMIZE) then
         call cl_draw_line(cx - s, cy, cx + s, cy, col, t)
      elseif (p == FRAME_MAXIMIZE) then
         if (is_max) then ! restore: two overlapping squares
            q = anint(0.3_c_float * s)
            call cl_draw_rect(cx - s, (cy - s) + q, (cx + s) - q, cy + s, col, 0.0_c_float, t)
            call cl_draw_line((cx - s) + q, (cy - s) + q, (cx - s) + q, cy - s, col, t)
            call cl_draw_line((cx - s) + q, cy - s, cx + s, cy - s, col, t)
            call cl_draw_line(cx + s, cy - s, cx + s, (cy + s) - q, col, t)
            call cl_draw_line(cx + s, (cy + s) - q, (cx + s) - q, (cy + s) - q, col, t)
         else
            call cl_draw_rect(cx - s, cy - s, cx + s, cy + s, col, 0.0_c_float, t)
         endif
      else
         call cl_draw_line(cx - s, cy - s, cx + s, cy + s, col, t)
         call cl_draw_line(cx - s, cy + s, cx + s, cy - s, col, t)
      endif
      if (clicked) then
         if (p == FRAME_MINIMIZE) then
            call bar_minimize()
         elseif (p == FRAME_MAXIMIZE) then
            call bar_toggle_maximize()
         else
            call hub_quit_click()
         endif
      endif
   enddo
   ! a double-click on the bar where it drags the window toggles maximize (Windows does it itself for its caption area,
   ! which then sends no click to the program)
   call ct_mouse_pos(mx, my)
   if (ct_window_hovered()) then
      if (ct_mouse_double_clicked(0_c_int)) then
         if (hub_frame_hit(g, mx, my) == HIT_DRAG) call bar_toggle_maximize()
      endif
   endif
   call core_main_menu_bar_end()
   geom = g
   endsubroutine frame_bar_close

   recursive subroutine frame_notes_draw()
   !< The notifications still shown (`draw_notifications`), after the program's windows: newest at the bottom-right
   !< corner of the work area, stacked upwards; their age grown by the frame time, the timed-out ones hidden, the last
   !< half second faded (two more frames asked), a click dismissing one; their rectangles and largest vertex alphas
   !< kept for the tests. No allocation, no formatted I/O.
   type(theme_color)    :: r(0:ROLE_COUNT - 1) !< The roles.
   type(theme_color)    :: c                   !< A kind's colour.
   real(c_float)        :: kc(4)               !< ... opaque.
   real(c_float)        :: dt                  !< The frame time [s].
   real(c_float)        :: wx, wy, ww, wh      !< The work area.
   real(c_float)        :: fs, width, margin, gap, bottom !< Sizes [pixels].
   real(c_float)        :: alpha               !< The fade.
   real(c_float)        :: pos_x, pos_y, size_x, size_y !< A notification's window.
   real(real64)         :: pad_x, pad_y        !< WindowPadding.
   integer(c_int)       :: top                 !< The largest alpha drawn.
   integer              :: k, i                !< Notification (newest first), slot.
   integer              :: nn                  !< The name's length.
   logical              :: animate             !< A fade is drawn.
   character(len=len(NOTE_NAME) + 12) :: name  !< A window's name.

   n_rects = 0
   if (.not. owned .or. n_notes == 0) return
   dt = real(core_delta_time(), c_float)
   call roles_in_effect(r)
   call core_app_work_rect(wx, wy, ww, wh)
   fs = cl_font_size()
   width = 22.0_c_float * fs
   margin = 0.75_c_float * fs
   gap = 0.5_c_float * fs
   bottom = (wy + wh) - margin
   animate = .false.
   do k = n_notes, 1, -1
      i = slot(k)
      if (.not. notes(i)%shown) cycle
      notes(i)%age = notes(i)%age + dt
      if (notes(i)%seconds > 0.0_c_float .and. notes(i)%age >= notes(i)%seconds) then
         notes(i)%shown = .false.
         cycle
      endif
      alpha = 1.0_c_float
      if (notes(i)%seconds > 0.0_c_float .and. (notes(i)%seconds - notes(i)%age) < NOTE_FADE) then
         alpha = max(0.0_c_float, (notes(i)%seconds - notes(i)%age) / NOTE_FADE)
         animate = .true.
      endif
      c = r(ROLE_OF(notes(i)%kind))
      kc(1) = c%r
      kc(2) = c%g
      kc(3) = c%b
      kc(4) = 1.0_c_float
      call core_app_next_window_pos((wx + ww) - margin, bottom, ImGuiCond_Always, 1.0_c_float, 1.0_c_float)
      call core_next_window_size_constraints(width, 0.0_c_float, width, wh)
      call core_push_style_var(ImGuiStyleVar_Alpha, real(alpha, real64))
      call core_push_style_var(ImGuiStyleVar_WindowBorderSize, 1.0_real64)
      call cl_push_style_color(ImGuiCol_Border, kc)
      name(1:len(NOTE_NAME)) = NOTE_NAME
      nn = len(NOTE_NAME)
      call put_int(name, nn, notes(i)%id)
      if (core_begin_window_flags(name(1:nn), NOTE_FLAGS)) continue
      call ct_bring_to_front()
      call cl_push_style_color(ImGuiCol_Text, kc) ! TextColored
      call core_text_unformatted_z(notes(i)%icon)
      call cl_pop_style_color(1_c_int)
      call ct_same_line()
      call core_style_vec2(ImGuiStyleVar_WindowPadding, pad_x, pad_y)
      call core_app_push_text_wrap_pos(width - real(pad_x, c_float))
      call core_text_unformatted_z(notes(i)%text)
      call core_app_pop_text_wrap_pos()
      if (ct_window_hovered()) then
         if (ct_mouse_clicked(0_c_int)) notes(i)%shown = .false.
      endif
      call ct_window_pos(pos_x, pos_y)
      call ct_window_size(size_x, size_y)
      top = core_window_max_vertex_alpha() ! the window's opaque colours times the fade
      n_rects = n_rects + 1
      note_alphas(n_rects) = real(top, c_float) / 255.0_c_float
      call core_end_window()
      call cl_pop_style_color(1_c_int)
      call ct_pop_style_var(2_c_int)
      note_rects(1, n_rects) = pos_x
      note_rects(2, n_rects) = pos_y
      note_rects(3, n_rects) = pos_x + size_x
      note_rects(4, n_rects) = pos_y + size_y
      bottom = pos_y - gap
   enddo
   if (animate) call hub_frames_at_least(2_c_int) ! the fade is drawn frame by frame
   endsubroutine frame_notes_draw

   ! ---- the window's icon --------------------------------------------------------------------------------------------
   recursive function frame_set_icon_rgba(rgba, width, height) result(status)
   !< The window's icon from RGBA pixels, rows from the top (`fig_set_icon_rgba`): for a window's program captured
   !< headless, the bar's icon, a texture of the image (the one before destroyed); in window mode the bar's icon a GL
   !< texture of the image (with FIGURE's frame), then the window's icon for the system. Statuses: `FIG_ERR_STATE`
   !< without a window, `FIG_ERR_ARGUMENT` outside 1 to 1024 pixels a side, the texture's status, `FIG_ERR_FAILED` when
   !< the system refuses the icon (its message).
   type(c_ptr),    intent(in) :: rgba   !< Pixels, 4 bytes each (read during the call only).
   integer(c_int), intent(in) :: width  !< Width [pixels].
   integer(c_int), intent(in) :: height !< Height [pixels].
   integer(c_int)             :: status !< Status.
   integer(c_long_long)       :: id     !< The texture.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_set_icon_rgba(rgba, width, height)
      return
   endif
   if (window_capture) then ! the bar's icon only, a texture of the CPU renderer
      if (width <= 0_c_int .or. height <= 0_c_int .or. width > ICON_SIDE_MAX .or. height > ICON_SIDE_MAX) then
         status = fail(FIG_ERR_ARGUMENT, 'set_icon: the image is rgba(4, width, height), 1 to 1024 pixels a side')
         return
      endif
      if (icon_tex /= 0_c_long_long) call loop_texture_destroy(icon_tex)
      id = 0_c_long_long
      status = loop_texture_create(width, height, 1_c_int, id)
      if (status /= FIG_OK) return
      if (loop_texture_update(id, width, height, rgba) /= FIG_OK) continue
      icon_tex = id
      icon_w = width
      icon_h = height
      icon_glyph = ''
      status = FIG_OK
      return
   endif
   if (hub_mode() /= HUB_MODE_WINDOW) then
      status = no_window()
      return
   endif
   if (width <= 0_c_int .or. height <= 0_c_int .or. width > ICON_SIDE_MAX .or. height > ICON_SIDE_MAX) then
      status = fail(FIG_ERR_ARGUMENT, 'set_icon: the image is rgba(4, width, height), 1 to 1024 pixels a side')
      return
   endif
   if (bar_on) then ! the bar's icon: a texture of the image (even where the system refuses the window's)
      call win_icon_texture(rgba, width, height, icon_tex)
      icon_w = width
      icon_h = height
   endif
   icon_glyph = ''
   status = win_set_icon(rgba, width, height)
   endfunction frame_set_icon_rgba

   recursive function frame_set_icon_glyph(icon) result(status)
   !< The window's icon from one `ICON_*` glyph (`fig_set_icon_glyph`): its checks (one code point, a glyph of the
   !< bundled icon font), then, for a window's program captured headless, the bar's icon (the image's texture
   !< destroyed); in window mode the bar's icon the glyph (an image's GL texture released), then the window's icon for
   !< the system, the glyph rendered 64 x 64. Statuses: `FIG_ERR_STATE` without a window, `FIG_ERR_ARGUMENT` for
   !< anything but one icon, `FIG_ERR_FAILED` when the system refuses the icon (its message).
   character(len=*), intent(in)           :: icon    !< UTF-8 glyph.
   integer(c_int)                         :: status  !< Status.
   integer(c_int8_t), allocatable, target :: rgba(:) !< The icon for the system, RGBA.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_set_icon_glyph(icon, len(icon, c_int))
      return
   endif
   if (window_capture) then ! the bar's icon only
      status = glyph_check(icon)
      if (status /= FIG_OK) return
      if (icon_tex /= 0_c_long_long) call loop_texture_destroy(icon_tex)
      icon_tex = 0_c_long_long
      icon_glyph = icon//c_null_char
      return
   endif
   if (hub_mode() /= HUB_MODE_WINDOW) then
      status = no_window()
      return
   endif
   status = render_icon_glyph(icon, ICON_GLYPH_SIDE, rgba)
   if (status /= FIG_OK) return
   if (icon_tex /= 0_c_long_long) then ! the bar's icon first: kept even where the system refuses the window's
      call win_texture_destroy(icon_tex)
      icon_tex = 0_c_long_long
   endif
   icon_glyph = icon//c_null_char
   status = win_set_icon(c_loc(rgba), ICON_GLYPH_SIDE, ICON_GLYPH_SIDE)
   endfunction frame_set_icon_glyph

   ! ---- the title bar's queries --------------------------------------------------------------------------------------
   recursive function frame_hit(x, y, hit) result(status)
   !< The hit-test class of (x, y) from the last frame's bar (`fig_frame_hit`: 0 client, 1 drag, 2 to 9 the resize
   !< edges and corners, SDL_HitTestResult); client everywhere without the bar.
   real(c_float),  intent(in)  :: x      !< Abscissa [pixels].
   real(c_float),  intent(in)  :: y      !< Ordinate [pixels].
   integer(c_int), intent(out) :: hit    !< Class.
   integer(c_int)              :: status !< Status: `FIG_OK`.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_frame_hit(x, y, hit)
      return
   endif
   hit = hub_frame_hit(geom, x, y)
   status = FIG_OK
   endfunction frame_hit

   recursive function frame_rect(part_index, rect, found) result(status)
   !< A part of the last frame's bar (`fig_frame_rect`: 0 bar, 1 icon, 2 menus, 3 title, 4 minimize, 5 maximize,
   !< 6 close): x0, y0, x1, y1 [pixels]; `found` 0 when not drawn. `FIG_ERR_ARGUMENT` for an unknown part.
   integer(c_int), intent(in)  :: part_index !< Part.
   real(c_float),  intent(out) :: rect(4)    !< Rectangle.
   integer(c_int), intent(out) :: found      !< 1 if drawn.
   integer(c_int)              :: status     !< Status.
   integer                     :: k          !< Coordinate.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_frame_rect(part_index, rect, found)
      return
   endif
   if (part_index < 0_c_int .or. part_index >= FRAME_PARTS) then
      status = fail(FIG_ERR_ARGUMENT, 'frame rectangle: unknown part')
      return
   endif
   do k = 1, 4
      rect(k) = part(geom, part_index, k)
   enddo
   found = merge(1_c_int, 0_c_int, geom(1) /= 0.0_c_float .and. rect(3) > rect(1))
   status = FIG_OK
   endfunction frame_rect

   recursive function frame_state(is_minimized, is_maximized) result(status)
   !< The window minimized, maximized (`fig_frame_state`): the system's in window mode, as the bar's buttons recorded
   !< them otherwise. `FIG_ERR_STATE` before init.
   integer(c_int), intent(out) :: is_minimized !< 1 if minimized.
   integer(c_int), intent(out) :: is_maximized !< 1 if maximized.
   integer(c_int)              :: status       !< Status.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_frame_state(is_minimized, is_maximized)
      return
   endif
   if (hub_mode() == HUB_MODE_NONE) then
      status = fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   is_minimized = merge(1_c_int, 0_c_int, frame_minimized())
   is_maximized = merge(1_c_int, 0_c_int, frame_maximized())
   status = FIG_OK
   endfunction frame_state

   ! ---- notifications ------------------------------------------------------------------------------------------------
   recursive function notify(text, kind, icon, seconds) result(status)
   !< A notification kept (`fig_notify`: the last 100) and drawn from the next frame, at once even with lazy redraw:
   !< `kind` 0 info, 1 success, 2 warning, 3 error, with its icon, for `seconds` (<= 0: until clicked).
   !< `FIG_ERR_STATE` before init or from a task, `FIG_ERR_ARGUMENT` for an unknown kind.
   character(len=*), intent(in) :: text    !< Text (UTF-8).
   integer(c_int),   intent(in) :: kind    !< Kind.
   character(len=*), intent(in) :: icon    !< Icon glyph (UTF-8).
   real(c_double),   intent(in) :: seconds !< Time shown [s].
   integer(c_int)               :: status  !< Status.
   integer                      :: i       !< Its slot.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_notify(text, len(text, c_int), kind, icon, len(icon, c_int), seconds)
      return
   endif
   if (os_task_refuse('app%notify', 10_c_int) /= 0_c_int) then ! a task does not draw
      status = FIG_ERR_STATE
      return
   endif
   if (hub_mode() == HUB_MODE_NONE) then
      status = fail(FIG_ERR_STATE, 'notify: figure is not initialized')
      return
   endif
   if (kind < 0_c_int .or. kind > 3_c_int) then
      status = fail(FIG_ERR_ARGUMENT, "notify: kind is 'info', 'success', 'warning' or 'error'")
      return
   endif
   if (n_notes == NOTE_KEEP) then ! the oldest dropped
      first = mod(first, NOTE_KEEP) + 1
      n_notes = n_notes - 1
   endif
   n_notes = n_notes + 1
   i = slot(n_notes)
   notes(i)%id = next_note
   next_note = next_note + 1_c_int
   notes(i)%kind = kind
   notes(i)%text = text//c_null_char
   notes(i)%icon = icon//c_null_char
   notes(i)%seconds = real(seconds, c_float)
   notes(i)%age = 0.0_c_float
   notes(i)%shown = .true.
   call hub_frames_at_least(3_c_int) ! drawn at once, even with lazy redraw
   call hub_wake()
   status = FIG_OK
   endfunction notify

   recursive function notification_count(count) result(status)
   !< The notifications kept (`fig_notification_count`).
   integer(c_int), intent(out) :: count  !< Kept (at most 100).
   integer(c_int)              :: status !< Status: `FIG_OK`.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_notification_count(count)
      return
   endif
   count = int(n_notes, c_int)
   status = FIG_OK
   endfunction notification_count

   recursive function notification_get(index, buf, length, kind, shown) result(status)
   !< A kept notification, 1 the oldest (`fig_notification_get`): its text's first `len(buf)` bytes in `buf` (the rest
   !< of `buf` untouched), its length, kind and whether it is still shown. `FIG_ERR_ARGUMENT` for no such index.
   integer(c_int),                intent(in)    :: index  !< Index.
   character(kind=c_char, len=*), intent(inout) :: buf    !< Text.
   integer(c_int),                intent(out)   :: length !< Text length [bytes].
   integer(c_int),                intent(out)   :: kind   !< Kind.
   integer(c_int),                intent(out)   :: shown  !< 1 while shown.
   integer(c_int)                               :: status !< Status.
   integer                                      :: i, n   !< Slot, bytes copied.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_notification_get(index, buf, len(buf, c_int), length, kind, shown)
      return
   endif
   length = 0_c_int
   kind = 0_c_int
   shown = 0_c_int
   if (index < 1_c_int .or. index > n_notes) then
      status = fail(FIG_ERR_ARGUMENT, 'notification: no such index')
      return
   endif
   i = slot(int(index))
   length = int(len(notes(i)%text) - 1, c_int)
   n = min(int(length), len(buf))
   if (n > 0) buf(1:n) = notes(i)%text(1:n)
   kind = notes(i)%kind
   shown = merge(1_c_int, 0_c_int, notes(i)%shown)
   status = FIG_OK
   endfunction notification_get

   recursive function notification_alpha(index, alpha) result(status)
   !< The largest vertex alpha of a notification shown in the last frame, 1 the newest (`fig_notification_alpha`); 0
   !< past the last shown.
   integer(c_int), intent(in)  :: index  !< Index.
   real(c_float),  intent(out) :: alpha  !< Alpha, in [0, 1].
   integer(c_int)              :: status !< Status: `FIG_OK`.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_notification_alpha(index, alpha)
      return
   endif
   alpha = 0.0_c_float
   if (index >= 1_c_int .and. index <= n_rects) alpha = note_alphas(index)
   status = FIG_OK
   endfunction notification_alpha

   recursive function notification_rect(index, rect, found) result(status)
   !< The rectangle of a notification shown in the last frame, 1 the newest (`fig_notification_rect`); `found` 0 past
   !< the last shown.
   integer(c_int), intent(in)  :: index   !< Index.
   real(c_float),  intent(out) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   integer(c_int), intent(out) :: found   !< 1 if shown.
   integer(c_int)              :: status  !< Status: `FIG_OK`.

   if (REF_C_HUB .and. .not. owned) then
      status = ref_notification_rect(index, rect, found)
      return
   endif
   status = FIG_OK
   found = 0_c_int
   if (index < 1_c_int .or. index > n_rects) return
   rect = note_rects(:, index)
   found = 1_c_int
   endfunction notification_rect

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   recursive subroutine roles_in_effect(r)
   !< The roles in effect (`roles_in_effect`): the palette's (the style engine's last commit), or read from Dear ImGui's
   !< colours (`infer_roles`; success, warning and error Okabe and Ito's bluish green, orange and vermilion).
   type(theme_color), intent(out) :: r(0:ROLE_COUNT - 1) !< Roles.
   real(c_float)                  :: clear(3)            !< The window's background (not read).
   real(c_float)                  :: title_bar           !< The title bar's height (not read).
   logical                        :: has_roles           !< The roles are a palette's.

   call hub_style_get(clear, r, has_roles, title_bar)
   if (has_roles) return
   r(ROLE_BACKGROUND) = opaque(ImGuiCol_WindowBg)
   r(ROLE_SURFACE) = opaque(ImGuiCol_FrameBg)
   r(ROLE_RAISED_SURFACE) = opaque(ImGuiCol_Button)
   r(ROLE_BORDER) = opaque(ImGuiCol_Border)
   r(ROLE_TEXT) = opaque(ImGuiCol_Text)
   r(ROLE_DIMMED_TEXT) = opaque(ImGuiCol_TextDisabled)
   r(ROLE_ACCENT) = opaque(ImGuiCol_CheckMark)
   if (hub_theme_contrast(r(ROLE_TEXT), r(ROLE_ACCENT)) >= hub_theme_contrast(r(ROLE_BACKGROUND), r(ROLE_ACCENT))) then
      r(ROLE_TEXT_ON_ACCENT) = r(ROLE_TEXT)
   else
      r(ROLE_TEXT_ON_ACCENT) = r(ROLE_BACKGROUND)
   endif
   r(ROLE_SELECTION) = opaque(ImGuiCol_Header)
   r(ROLE_SUCCESS) = theme_color(0.0_c_float, 158.0_c_float / 255.0_c_float, 115.0_c_float / 255.0_c_float, 1.0_c_float)
   r(ROLE_WARNING) = theme_color(230.0_c_float / 255.0_c_float, 159.0_c_float / 255.0_c_float, 0.0_c_float, 1.0_c_float)
   r(ROLE_ERROR) = theme_color(213.0_c_float / 255.0_c_float, 94.0_c_float / 255.0_c_float, 0.0_c_float, 1.0_c_float)
   endsubroutine roles_in_effect

   recursive function opaque(idx) result(c)
   !< A colour of Dear ImGui's style, opaque.
   integer(c_int), intent(in) :: idx     !< ImGuiCol_.
   type(theme_color)          :: c       !< Colour.
   real(c_float)              :: rgba(4) !< Its channels.

   call ct_style_color(idx, rgba)
   c = theme_color(rgba(1), rgba(2), rgba(3), 1.0_c_float)
   endfunction opaque

   pure recursive function v4(c) result(rgba)
   !< `vec4`: a colour as ImVec4's channels.
   type(theme_color), intent(in) :: c       !< Colour.
   real(c_float)                 :: rgba(4) !< Channels.

   rgba(1) = c%r
   rgba(2) = c%g
   rgba(3) = c%b
   rgba(4) = c%a
   endfunction v4

   pure recursive function mix(a, b, t) result(c)
   !< `mix_color`: `a + (b - a) * t` per channel in single precision, opaque.
   type(theme_color), intent(in) :: a !< A colour.
   type(theme_color), intent(in) :: b !< Another.
   real(c_float),     intent(in) :: t !< Fraction.
   type(theme_color)             :: c !< Mix.

   c%r = a%r + ((b%r - a%r) * t)
   c%g = a%g + ((b%g - a%g) * t)
   c%b = a%b + ((b%b - a%b) * t)
   c%a = 1.0_c_float
   endfunction mix

   recursive function scale() result(s)
   !< `st.scale`: the content scale, single precision.
   real(c_float) :: s !< Scale.

   s = real(hub_content_scale(), c_float)
   endfunction scale

   recursive function bar_height() result(h)
   !< `frame_bar_height`: the look's title bar height (scaled), or the menu bar's (Dear ImGui's frame height).
   real(c_float)     :: h                   !< Height [pixels].
   real(c_float)     :: menu                !< The menu bar's.
   real(c_float)     :: clear(3)            !< The window's background (not read).
   type(theme_color) :: r(0:ROLE_COUNT - 1) !< The roles (not read).
   real(c_float)     :: title_bar           !< The look's title bar height [logical pixels].
   logical           :: has_roles           !< Not read.

   menu = cl_frame_height()
   call hub_style_get(clear, r, has_roles, title_bar)
   h = menu
   if (title_bar > 0.0_c_float) h = max(menu, anint(title_bar * scale()))
   endfunction bar_height

   recursive function frame_focused() result(focused)
   !< The window has the input focus, for the title's colour: always but in window mode outside a capture.
   logical :: focused !< Focused.

   focused = hub_mode() /= HUB_MODE_WINDOW .or. hub_capture_on()
   if (focused) return
   focused = iand(SDL_GetWindowFlags(hub_window_handle()), SDL_WINDOW_INPUT_FOCUS) /= 0_c_int64_t
   endfunction frame_focused

   recursive function frame_maximized() result(yes)
   !< `frame_maximized`: the window's state in window mode, else the recorded one.
   logical     :: yes !< Maximized.
   type(c_ptr) :: w   !< The window.

   yes = maximized
   if (hub_mode() /= HUB_MODE_WINDOW) return
   w = hub_window_handle()
   if (c_associated(w)) yes = iand(SDL_GetWindowFlags(w), SDL_WINDOW_MAXIMIZED) /= 0_c_int64_t
   endfunction frame_maximized

   recursive function frame_minimized() result(yes)
   !< `frame_minimized`: the window's state in window mode, else the recorded one.
   logical     :: yes !< Minimized.
   type(c_ptr) :: w   !< The window.

   yes = minimized
   if (hub_mode() /= HUB_MODE_WINDOW) return
   w = hub_window_handle()
   if (c_associated(w)) yes = iand(SDL_GetWindowFlags(w), SDL_WINDOW_MINIMIZED) /= 0_c_int64_t
   endfunction frame_minimized

   recursive subroutine bar_minimize()
   !< `frame_minimize`: the window's in window mode, else recorded.
   type(c_ptr) :: w !< The window.

   w = hub_window_handle()
   if (hub_mode() == HUB_MODE_WINDOW .and. c_associated(w)) then
      if (SDL_MinimizeWindow(w)) continue
   else
      minimized = .true.
   endif
   endsubroutine bar_minimize

   recursive subroutine bar_toggle_maximize()
   !< `frame_toggle_maximize`: the window's in window mode, else recorded; three more frames.
   type(c_ptr) :: w !< The window.

   w = hub_window_handle()
   if (hub_mode() == HUB_MODE_WINDOW .and. c_associated(w)) then
      if (frame_maximized()) then
         if (SDL_RestoreWindow(w)) continue
      else
         if (SDL_MaximizeWindow(w)) continue
      endif
   else
      maximized = .not. maximized
   endif
   call hub_frames_at_least(3_c_int)
   endsubroutine bar_toggle_maximize

   recursive function glyph_check(icon) result(status)
   !< `render_icon_glyph`'s checks: one code point (`ImTextCharFromUtf8` consuming every byte) that the bundled icon
   !< font has.
   character(len=*), intent(in)   :: icon  !< UTF-8 glyph.
   integer(c_int)                 :: status !< Status.
   integer(c_int8_t), allocatable :: info(:) !< A `stbtt_fontinfo`.
   integer(c_int)                 :: glyph !< Its glyph.

   status = glyph_find(icon, info, glyph)
   endfunction glyph_check

   recursive function glyph_find(icon, info, glyph) result(status)
   !< The checks of `render_icon_glyph` (2183-2199): one code point that the bundled icon font has; the font read
   !< into `info`, the glyph's index.
   character(len=*),               intent(in)  :: icon      !< UTF-8 glyph.
   integer(c_int8_t), allocatable, intent(out) :: info(:)   !< A `stbtt_fontinfo` of the icon font.
   integer(c_int),                 intent(out) :: glyph     !< The glyph's index.
   integer(c_int)                              :: status    !< Status.
   integer(int32)                              :: cp        !< Its code point.
   integer(c_int8_t), pointer                  :: lucide(:) !< The icon font's bytes.

   glyph = 0_c_int
   if (len(icon) == 0) then
      status = fail(FIG_ERR_ARGUMENT, 'set_icon: the icon is one ICON_* character')
      return
   endif
   if (text_char_from_utf8(icon, 1_int32, len(icon, int32), cp) /= len(icon, int32)) then
      status = fail(FIG_ERR_ARGUMENT, 'set_icon: the icon is one ICON_* character')
      return
   endif
   lucide => font_bytes(FONT_LUCIDE)
   allocate(info(fig_stbtt_fontinfo_size()))
   if (fig_stbtt_init_font(info, lucide, fig_stbtt_font_offset(lucide, 0_c_int)) == 0_c_int) then
      status = fail(FIG_ERR_ARGUMENT, 'set_icon: the icon font cannot be read')
      return
   endif
   glyph = fig_stbtt_find_glyph(info, int(cp, c_int))
   if (glyph == 0_c_int) then
      status = fail(FIG_ERR_ARGUMENT, 'set_icon: no icon has this code point (an ICON_* constant is expected)')
      return
   endif
   status = FIG_OK
   endfunction glyph_find

   recursive function render_icon_glyph(icon, side, rgba) result(status)
   !< `render_icon_glyph` (2183-2227): a Lucide icon (UTF-8, one code point) rendered with the bundled icon font,
   !< `side` x `side` RGBA pixels, rows from the top: the glyph in the palette's text on accent colour on a rounded
   !< square of its accent (one pixel of anti-aliasing at the corners), so that it reads on any task bar or dock.
   !< Single precision, in the C++'s order.
   character(len=*),               intent(in)  :: icon    !< UTF-8 glyph.
   integer(c_int),                 intent(in)  :: side    !< Side [pixels].
   integer(c_int8_t), allocatable, intent(out) :: rgba(:) !< Pixels, 4 * side * side bytes.
   integer(c_int)                              :: status  !< Status.
   integer(c_int8_t), allocatable              :: info(:) !< The icon font.
   integer(c_int8_t), allocatable              :: alpha(:) !< The glyph's coverage, gw x gh.
   integer(c_int)                              :: glyph   !< Its index.
   real(c_float)                               :: sc      !< The font's scale.
   integer(c_int)                              :: x0, y0, x1, y1, gw, gh !< Its box [pixels].
   type(theme_color)                           :: r(0:ROLE_COUNT - 1)    !< The roles.
   type(theme_color)                           :: bg, fg  !< Accent, text on accent.
   real(c_float)                               :: radius, ox, oy, cx, cy, d, cover, a, fs, sub_x, sub_y
   integer(c_int)                              :: i, j, gi, gj, rox, roy !< Pixels.
   integer                                     :: p       !< A pixel's first byte.

   status = glyph_find(icon, info, glyph)
   if (status /= FIG_OK) return
   fs = real(side, c_float)
   sc = fig_stbtt_scale_for_pixel_height(info, 0.72_c_float * fs)
   call fig_stbtt_glyph_box(info, glyph, sc, sc, x0, y0, x1, y1)
   gw = x1 - x0
   gh = y1 - y0
   allocate(alpha(max(gw, 1_c_int) * max(gh, 1_c_int)))
   alpha = 0_c_int8_t
   if (gw > 0_c_int .and. gh > 0_c_int) & ! stbtt_MakeGlyphBitmap: no oversampling, no shift
      call fig_stbtt_make_glyph_prefilter(info, alpha, gw, gh, gw, sc, sc, 0.0_c_float, 0.0_c_float, 1_c_int, 1_c_int, &
                                          sub_x, sub_y, glyph)
   call roles_in_effect(r)
   bg = r(ROLE_ACCENT)
   fg = r(ROLE_TEXT_ON_ACCENT)
   allocate(rgba(4 * side * side))
   rgba = 0_c_int8_t
   radius = 0.2_c_float * fs
   ox = 0.5_c_float * real(side - gw, c_float)
   oy = 0.5_c_float * real(side - gh, c_float)
   rox = int(anint(ox), c_int) ! std::round: half away from zero
   roy = int(anint(oy), c_int)
   do j = 0_c_int, side - 1_c_int
      do i = 0_c_int, side - 1_c_int
         ! coverage of the rounded square (one pixel of anti-aliasing at the corners)
         cx = min(max(real(i, c_float) + 0.5_c_float, radius), fs - radius)
         cy = min(max(real(j, c_float) + 0.5_c_float, radius), fs - radius)
         d = sqrt((real(i, c_float) + 0.5_c_float - cx) * (real(i, c_float) + 0.5_c_float - cx) + &
                  (real(j, c_float) + 0.5_c_float - cy) * (real(j, c_float) + 0.5_c_float - cy))
         cover = min(1.0_c_float, max(0.0_c_float, (radius - d) + 0.5_c_float))
         gi = i - rox
         gj = j - roy
         a = 0.0_c_float
         if (gi >= 0_c_int .and. gi < gw .and. gj >= 0_c_int .and. gj < gh) &
            a = real(iand(int(alpha(gj * gw + gi + 1), c_int), 255_c_int), c_float) / 255.0_c_float
         p = 4 * (j * side + i)
         rgba(p + 1) = byte(255.0_c_float * (bg%r + (fg%r - bg%r) * a))
         rgba(p + 2) = byte(255.0_c_float * (bg%g + (fg%g - bg%g) * a))
         rgba(p + 3) = byte(255.0_c_float * (bg%b + (fg%b - bg%b) * a))
         rgba(p + 4) = byte(255.0_c_float * cover)
      enddo
   enddo
   status = FIG_OK
   endfunction render_icon_glyph

   pure recursive function byte(v) result(b)
   !< `static_cast<unsigned char>(std::lround(v))` for `v` in [0, 255]: rounded half away from zero.
   real(c_float), intent(in) :: v !< Value.
   integer(c_int8_t)         :: b !< Its byte.
   integer(c_int)            :: k !< Its value, 0 to 255.

   k = nint(v, c_int)
   if (k > 127_c_int) k = k - 256_c_int ! the byte's bits
   b = int(k, c_int8_t)
   endfunction byte

   recursive function no_window() result(status)
   !< `set_icon` without a window: `FIG_ERR_STATE`, the mode named.
   integer(c_int) :: status !< Status.

   select case (hub_mode())
   case (HUB_MODE_NONE)
      status = fail(FIG_ERR_STATE, 'set_icon: there is no window in no mode (before init)')
   case (HUB_MODE_HEADLESS)
      status = fail(FIG_ERR_STATE, 'set_icon: there is no window in headless mode')
   case default
      status = fail(FIG_ERR_STATE, 'set_icon: there is no window in remote mode')
   endselect
   endfunction no_window

   recursive function fail(code, msg) result(status)
   !< The hub's `fail`: the calling thread's last error set, the code returned.
   integer(c_int),   intent(in) :: code   !< FIG_ERR_*.
   character(len=*), intent(in) :: msg    !< Message.
   integer(c_int)               :: status !< `code`.

   call hub_last_error_set(msg)
   status = code
   endfunction fail

   pure recursive function slot(k) result(i)
   !< The slot of the k-th notification kept (1 the oldest).
   integer, intent(in) :: k !< Index.
   integer             :: i !< Slot.

   i = mod(first - 1 + k - 1, NOTE_KEEP) + 1
   endfunction slot

   pure recursive function part(g, p, k) result(v)
   !< Coordinate k (1 x0, 2 y0, 3 x1, 4 y1) of part p in a packed geometry.
   real(c_float),  intent(in) :: g(FRAME_GEOM_FLOATS) !< Geometry.
   integer(c_int), intent(in) :: p                    !< FRAME_*.
   integer,        intent(in) :: k                    !< Coordinate.
   real(c_float)              :: v                    !< Value.

   v = g(5 + 4 * p + k)
   endfunction part

   pure recursive subroutine part_set(g, p, x0, y0, x1, y1)
   !< Part p of a packed geometry set.
   real(c_float),  intent(inout) :: g(FRAME_GEOM_FLOATS) !< Geometry.
   integer(c_int), intent(in)    :: p                    !< FRAME_*.
   real(c_float),  intent(in)    :: x0, y0, x1, y1       !< Rectangle.

   g(6 + 4 * p) = x0
   g(7 + 4 * p) = y0
   g(8 + 4 * p) = x1
   g(9 + 4 * p) = y1
   endsubroutine part_set

   pure recursive subroutine geom_clear(g)
   !< A fresh frame_geom_t: no bar, the border 6, nothing maximized, every part empty.
   real(c_float), intent(out) :: g(FRAME_GEOM_FLOATS) !< Geometry.

   g = 0.0_c_float
   g(4) = BORDER_FRESH
   endsubroutine geom_clear

   pure recursive subroutine put_int(buf, n, v)
   !< The decimal digits of `v` (>= 0) appended to `buf` at `n`, without formatted I/O.
   character(len=*), intent(inout) :: buf !< Buffer.
   integer,          intent(inout) :: n   !< Characters in use.
   integer(c_int),   intent(in)    :: v   !< Value.
   character(len=11)               :: dig !< Digits, from the right.
   integer                         :: nd  !< How many.
   integer(c_int)                  :: w   !< What is left.

   w = max(v, 0_c_int)
   nd = 0
   do
      nd = nd + 1
      dig(nd:nd) = achar(48 + int(mod(w, 10_c_int)))
      w = w / 10_c_int
      if (w == 0_c_int) exit
   enddo
   do while (nd > 0)
      n = n + 1
      buf(n:n) = dig(nd:nd)
      nd = nd - 1
   enddo
   endsubroutine put_int
endmodule figure_hub_frame
