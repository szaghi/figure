!< figure_test_hub_window_paths_lib, the script of figure_test_hub_window_paths: one window session through either loop.
module figure_test_hub_window_paths_lib
!< figure_test_hub_window_paths_lib, the script of figure_test_hub_window_paths: one window session through either loop.
!<
!< `impl` 1 runs native/figure_native.cpp's window loop (figure_hub_loop_ref: `fig_init`, `fig_begin_frame`, ...; the
!< Fortran path's OpenGL 3 renderer installed into it, as `app%init` installs it), 2 the Fortran path's
!< (figure_hub_loop and figure_hub_window). Both run on SDL's offscreen video driver (EGL on the device platform: Mesa's
!< llvmpipe here), set by the program: the suite needs no display. Every answer is logged (`note`): statuses and
!< messages, the title, the content scale, the icons' statuses, textures, the pictures' state, each frame's running
!< flag, and per frame either the draw data's hash (a capture: a fixed clock) or the io's state through Dear ImGui (the
!< mouse's position and buttons, keys down, the interface's state: a button's clicks, a checkbox, a text field typed
!< into, the window's scroll, the paths dropped, quit requests). The files each run writes (the capture's PPMs read
!< back from the GPU, test_capture's and save_image's PNGs) are compared byte for byte; what each run writes on
!< standard error (FIGURE_DEBUG_WAKE's and FIGURE_DEBUG_REDRAW's lines) is compared line by line with its decimal
!< numbers (times) masked. The plain sessions' input is SDL events pushed with the window's ID (`SDL_PushEvent`):
!< motion, buttons, wheel, keys, text, a file dropped, SDL's user event, the window's close with and without
!< confirm_quit, another window's close, SDL's quit. Last, the heap allocations the main thread makes in steady frames
!< (figure_test_plot_alloc_counter): the Fortran loop's no more than the C++ loop's (the GL driver and Dear ImGui
!< allocate the same on both).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_int,        &
                                        c_int16_t, c_int32_t, c_int64_t, c_int8_t, c_loc, c_long_long, c_null_char, &
                                        c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : error_unit, int8, int32, int64, output_unit, real64
use figure, only : figure_last_error, ICON_CHART_LINE, ig_begin, ig_button, ig_checkbox, ig_end, ig_image,        &
                   ig_input_text, ig_item_rect, ig_set_next_window, ig_text, task_handle_object, task_object,      &
                   texture_object
use figure_app_layer, only : ap_attach
use figure_cimgui, only : igGetDrawData, igGetMousePos, igGetScrollY, igIsKeyDown_Nil, igIsMouseDown_Nil, im_vec2
use figure_cimgui_core, only : figure_ImDrawData_cmd, figure_ImDrawData_get, figure_ImDrawData_list
use figure_cimgui_enums, only : ImGuiKey_A, ImGuiKey_Backspace, ImGuiKey_LeftCtrl
use figure_font_registry, only : font_attach
use figure_hub_frame, only : frame_set_icon_glyph, frame_set_icon_rgba
use figure_hub_leaves, only : hub_attach
use figure_hub_loop, only : f_begin => loop_begin_frame, f_content_scale => loop_content_scale,                      &
   f_dropped => loop_dropped, f_dropped_path => loop_dropped_path, f_end => loop_end_frame,                          &
   f_frame_options => loop_frame_options, f_image_result => loop_image_result, f_init => loop_init,                  &
   f_quit => loop_quit, f_quit_requested => loop_quit_requested, f_save_image => loop_save_image,                    &
   f_set_confirm_quit => loop_set_confirm_quit, f_set_lazy => loop_set_lazy, f_set_title => loop_set_title,          &
   f_shutdown => loop_shutdown, f_test_capture => loop_test_capture, f_title => loop_title,                          &
   f_app_wake => loop_app_wake
use figure_hub_loop_ref, only : r_begin => loop_begin_frame, r_content_scale => loop_content_scale,                  &
   r_dropped => loop_dropped, r_dropped_path => loop_dropped_path, r_end => loop_end_frame,                          &
   r_frame_options => loop_frame_options, r_image_result => loop_image_result, r_init => loop_init,                  &
   r_quit => loop_quit, r_quit_requested => loop_quit_requested, r_save_image => loop_save_image,                    &
   r_set_confirm_quit => loop_set_confirm_quit, r_set_lazy => loop_set_lazy, r_set_title => loop_set_title,          &
   r_shutdown => loop_shutdown, r_test_capture => loop_test_capture, r_title => loop_title,                          &
   r_app_wake => loop_app_wake
use figure_hub_state, only : hub_window_handle
use figure_hub_window, only : win_drop_event, win_event, win_window_event, WIN_EVENT_DROP_FILE, WIN_EVENT_QUIT, &
                              WIN_EVENT_USER, WIN_EVENT_WINDOW_CLOSE_REQUESTED
use figure_plot_hooks, only : plot_native_install
use figure_renderer, only : renderer_install
use figure_scope_record, only : sc_attach
use figure_style_engine, only : style_attach
use figure_test_plot_alloc_counter, only : alloc_arm, alloc_count, alloc_disarm
use figure_ui_sdl3, only : sdl3_keyboard_event, sdl3_mouse_button_event, sdl3_mouse_motion_event, &
                           sdl3_mouse_wheel_event, sdl3_text_input_event, SDL3_EVENT_KEY_DOWN, SDL3_EVENT_KEY_UP, &
                           SDL3_EVENT_MOUSE_BUTTON_DOWN, SDL3_EVENT_MOUSE_BUTTON_UP, SDL3_EVENT_MOUSE_MOTION,     &
                           SDL3_EVENT_MOUSE_WHEEL, SDL3_EVENT_TEXT_INPUT

implicit none
private
public :: impl, nlog, lg, line, note, set_run, compare, same_file, remove_file, write_text, write_log
public :: capture_session, plain_session, wake_session, alloc_session, stderr_to, stderr_back, setenv, unsetenv
public :: same_masked
public :: drop_layout_ok

integer, parameter :: MAX_LINES = 5000 !< Log lines per run.
integer(c_int), parameter :: OK = 0_c_int !< FIG_OK.

type :: line
   !< A log line.
   character(len=:), allocatable :: s !< Text.
endtype line

type :: ui_t
   !< The interface's state.
   integer                       :: go = 0          !< "Go" pressed.
   logical                       :: check = .false. !< The checkbox.
   character(len=:), allocatable :: name            !< The text field.
   real(real64)                  :: go_rect(4) = 0.0_real64   !< The button's rectangle.
   real(real64)                  :: check_rect(4) = 0.0_real64 !< The checkbox's.
   real(real64)                  :: name_rect(4) = 0.0_real64 !< The text field's.
   real(c_float)                 :: scroll = 0.0_c_float      !< The window's scroll.
endtype ui_t

interface
   function SDL_setenv_unsafe(name, value, overwrite) result(ok) bind(C, name='SDL_setenv_unsafe')
   !< An environment variable set.
   import :: c_bool, c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)   !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*)  !< Value, NUL-terminated.
   integer(c_int), value              :: overwrite !< 1: replace.
   logical(c_bool)                    :: ok        !< Set.
   endfunction SDL_setenv_unsafe

   function SDL_unsetenv_unsafe(name) result(ok) bind(C, name='SDL_unsetenv_unsafe')
   !< An environment variable removed.
   import :: c_bool, c_char
   implicit none
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   logical(c_bool)                    :: ok      !< Removed.
   endfunction SDL_unsetenv_unsafe

   subroutine SDL_Delay(ms) bind(C, name='SDL_Delay')
   !< Sleep.
   import :: c_int
   implicit none
   integer(c_int), value :: ms !< Milliseconds.
   endsubroutine SDL_Delay

   function SDL_PushEvent(event) result(ok) bind(C, name='SDL_PushEvent')
   !< An event queued.
   import :: c_bool, win_event
   implicit none
   type(win_event), intent(inout) :: event !< The event.
   logical(c_bool)                :: ok    !< Queued.
   endfunction SDL_PushEvent

   function SDL_GetWindowID(window) result(id) bind(C, name='SDL_GetWindowID')
   !< A window's ID.
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   integer(c_int32_t) :: id     !< Its ID.
   endfunction SDL_GetWindowID

#ifdef _WIN32
   function c_dup(fd) result(r) bind(C, name='_dup')
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< Its copy.
   endfunction c_dup
   function c_dup2(fd, fd2) result(r) bind(C, name='_dup2')
   import :: c_int
   implicit none
   integer(c_int), value :: fd, fd2 !< Descriptors.
   integer(c_int)        :: r       !< Status.
   endfunction c_dup2
   function c_creat(path, mode) result(fd) bind(C, name='_creat')
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File.
   integer(c_int), value              :: mode    !< Permissions.
   integer(c_int)                     :: fd      !< Descriptor.
   endfunction c_creat
   function c_close(fd) result(r) bind(C, name='_close')
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< Status.
   endfunction c_close
#else
   function c_dup(fd) result(r) bind(C, name='dup')
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< Its copy.
   endfunction c_dup
   function c_dup2(fd, fd2) result(r) bind(C, name='dup2')
   import :: c_int
   implicit none
   integer(c_int), value :: fd, fd2 !< Descriptors.
   integer(c_int)        :: r       !< Status.
   endfunction c_dup2
   function c_creat(path, mode) result(fd) bind(C, name='creat')
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File.
   integer(c_int), value              :: mode    !< Permissions.
   integer(c_int)                     :: fd      !< Descriptor.
   endfunction c_creat
   function c_close(fd) result(r) bind(C, name='close')
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< Status.
   endfunction c_close
#endif
endinterface

integer        :: impl = 1                 !< The loop running: 1 C++, 2 Fortran.
integer        :: run = 1                  !< The log written.
integer        :: nlog(8) = 0              !< Lines per log.
type(line)     :: lg(MAX_LINES, 8)         !< The logs.
integer(c_int) :: saved_err = -1_c_int     !< Standard error while redirected.
type(texture_object), save :: tex_near    !< A nearest-filtered texture.
type(texture_object), save :: tex_lin     !< A linear one.
type(task_object),    save :: task        !< The wait's busy work.
! the pushed events' strings: they must live until the events are handled
character(kind=c_char, len=8),  target, save :: typed = c_char_'h'//char(195, c_char)//char(169, c_char)//c_null_char
character(kind=c_char, len=32), target, save :: dropped_path = c_char_'/tmp/figure drop test.txt'//c_null_char

contains
   subroutine set_run(which, log)
   !< The loop of the next run, its log; the path's parts attached as `app%init*` attaches them (the Fortran renderers
   !< installed into the C++ loop too).
   integer, intent(in) :: which !< 1 C++, 2 Fortran.
   integer, intent(in) :: log   !< Log.

   impl = which
   run = log
   nlog(log) = 0
   call renderer_install()
   call plot_native_install()
   call sc_attach()
   call hub_attach()
   call style_attach()
   call font_attach()
   call ap_attach()
   endsubroutine set_run

   ! ---- the capture session --------------------------------------------------------------------------------------------
   subroutine capture_session(prefix, script)
   !< A window captured (FIGURE_CAPTURE without HEADLESS: the GPU's frames read back): FIGURE's frame with an icon glyph
   !< then an image (their statuses: the offscreen driver refuses a window's icon), a title change, a texture of each
   !< filter (one destroyed midway), test_capture's and save_image's PNGs, the scripted input; the draw data's hash each
   !< frame until FIGURE_CAPTURE_FRAMES end the loop.
   character(len=*), intent(in) :: prefix !< FIGURE_CAPTURE.
   character(len=*), intent(in) :: script !< FIGURE_CAPTURE_INPUT.
   type(ui_t)                   :: s      !< The interface.
   integer(c_int)               :: st, running !< Status, flag.
   integer                      :: f      !< Frame.
   integer(int32)               :: k      !< Status.
   integer(int8)                :: px(4, 8, 8), icon(4, 16, 16) !< Pixels.
   integer                      :: i, j   !< Pixel.
   character(len=:), allocatable :: t     !< The title.

   s%name = 'cap'//repeat(' ', 13) ! room to type
   call setenv('FIGURE_CAPTURE', prefix)
   call setenv('FIGURE_CAPTURE_FPS', '30')
   call setenv('FIGURE_CAPTURE_FRAMES', '12')
   call setenv('FIGURE_CAPTURE_INPUT', script)
   st = x_frame_options(1_c_int, 1_c_int);                  call said('frame options', st)
   st = x_init('Capture title', 0_c_int, 10_c_int, 0_c_int); call said('init 0x10', st)
   st = x_init('Capture title', 320_c_int, 240_c_int, 0_c_int); call said('init', st)
   st = x_init('Capture title', 320_c_int, 240_c_int, 0_c_int); call said('init again', st)
   call unsetenv_capture()
   call x_title(t)
   call note('title "'//t//'" scale '//ftoa(x_content_scale()))
   st = frame_set_icon_glyph('ab');                         call said('icon glyph "ab"', st)
   st = frame_set_icon_glyph(ICON_CHART_LINE);              call said('icon glyph', st)
   do j = 1, 8
      do i = 1, 8
         px(1, i, j) = int(32 * i - 1, int8)
         px(2, i, j) = int(32 * j - 1, int8)
         px(3, i, j) = int(-128 + 16 * (i + j), int8)
         px(4, i, j) = -1_int8
      enddo
   enddo
   do j = 1, 16
      do i = 1, 16
         icon(1, i, j) = int(16 * i - 1, int8)
         icon(2, i, j) = int(-128 + 8 * (i + j), int8)
         icon(3, i, j) = int(16 * j - 1, int8)
         icon(4, i, j) = -1_int8
      enddo
   enddo
   call tex_near%init(8_int32, 8_int32, smooth=.false., stat=k); call said('texture nearest', int(k, c_int))
   call tex_near%update(px, stat=k);                         call said('texture nearest update', int(k, c_int))
   call tex_lin%init(8_int32, 8_int32, smooth=.true., stat=k);   call said('texture linear', int(k, c_int))
   call tex_lin%update(px, stat=k);                          call said('texture linear update', int(k, c_int))
   f = 0
   do
      st = x_begin(running)
      call note('capture begin '//itoa(int(f, int64))//' '//itoa(int(running, int64))//' '//said_text(st))
      if (st /= OK .or. running == 0_c_int) exit
      call ui(s)
      select case (f)
      case (2)
         st = x_test_capture(prefix//'test.png');           call said('test_capture', st)
         st = frame_set_icon_rgba(c_loc_i8(icon), 16_c_int, 16_c_int); call said('icon image', st)
         st = frame_set_icon_rgba(c_loc_i8(icon), 0_c_int, 16_c_int);  call said('icon image 0x16', st)
      case (4)
         st = x_save_image(prefix//'img.png', 10.0_c_double, 30.0_c_double, 200.0_c_double, 120.0_c_double)
         call said('save_image', st)
         st = x_set_title('Capture title 2');               call said('set_title', st)
      case (5)
         call image_state()
         call tex_near%destroy()
         st = frame_set_icon_glyph(ICON_CHART_LINE);        call said('icon glyph again', st)
      endselect
      st = x_end()
      call note('capture end '//said_text(st)//' '//draw_hash()//' go '//itoa(int(s%go, int64))//' name "'// &
                trim(s%name)//'"')
      f = f + 1
      if (f > 40) exit
   enddo
   call note('capture frames '//itoa(int(f, int64)))
   call x_title(t)
   call note('title "'//t//'"')
   call tex_lin%destroy()
   call x_shutdown()
   contains
      function c_loc_i8(a) result(p)
      !< The address of an icon's pixels.
      integer(int8), target, intent(in) :: a(:, :, :) !< Pixels.
      type(c_ptr)                       :: p          !< Address.

      p = c_loc(a)
      endfunction c_loc_i8
   endsubroutine capture_session

   ! ---- the plain session: SDL's events ------------------------------------------------------------------------------
   subroutine plain_session()
   !< A window without a capture, not lazy: SDL events pushed before each begin (with the window's ID), the io's state
   !< and the interface's logged after each.
   type(ui_t)         :: s       !< The interface.
   integer(c_int)     :: st, running !< Status, flag.
   integer            :: f       !< Frame.
   integer(c_int32_t) :: id      !< The window's ID.
   real(c_float)      :: x, y    !< A point.

   s%name = 'win'//repeat(' ', 13) ! room to type
   st = x_frame_options(0_c_int, 0_c_int);                  call said('frame options', st)
   st = x_init('Plain', 300_c_int, 260_c_int, 0_c_int);     call said('init', st)
   call x_set_lazy(.false., 0.5_c_double)
   id = SDL_GetWindowID(hub_window_handle())
   call note('window id known '//merge('T', 'F', id /= 0_c_int32_t))
   do f = 0, 22
      select case (f) ! frames 0 and 1: the window settles (hidden to the mouse in its first frame)
      case (2) ! onto the button
         call push_motion(id, mid(s%go_rect, 1), mid(s%go_rect, 2))
      case (3) ! pressed
         call push_button(id, 1_c_int8_t, .true., mid(s%go_rect, 1), mid(s%go_rect, 2))
      case (4) ! released: a click
         call push_button(id, 1_c_int8_t, .false., mid(s%go_rect, 1), mid(s%go_rect, 2))
      case (5) ! onto the checkbox's box, pressed and released in one frame
         x = real(s%check_rect(1), c_float) + 5.0_c_float
         y = mid(s%check_rect, 2)
         call push_motion(id, x, y)
      case (6)
         x = real(s%check_rect(1), c_float) + 5.0_c_float
         y = mid(s%check_rect, 2)
         call push_button(id, 1_c_int8_t, .true., x, y)
         call push_button(id, 1_c_int8_t, .false., x, y)
      case (7) ! onto the text field
         call push_motion(id, mid(s%name_rect, 1), mid(s%name_rect, 2))
      case (8) ! pressed: the field active
         call push_button(id, 1_c_int8_t, .true., mid(s%name_rect, 1), mid(s%name_rect, 2))
      case (9) ! released; text typed, a key pressed
         call push_button(id, 1_c_int8_t, .false., mid(s%name_rect, 1), mid(s%name_rect, 2))
         call push_text(id)
         call push_key(id, 97_c_int32_t, 4_c_int32_t, .true.)
      case (10) ! the key released, backspace pressed
         call push_key(id, 97_c_int32_t, 4_c_int32_t, .false.)
         call push_key(id, 8_c_int32_t, 42_c_int32_t, .true.)
      case (11) ! backspace released; the right button; the wheel over the window
         call push_key(id, 8_c_int32_t, 42_c_int32_t, .false.)
         call push_motion(id, 150.0_c_float, 150.0_c_float)
         call push_button(id, 3_c_int8_t, .true., 150.0_c_float, 150.0_c_float)
         call push_wheel(id, -2.0_c_float, 150.0_c_float, 150.0_c_float)
      case (12) ! a file dropped
         call push_button(id, 3_c_int8_t, .false., 150.0_c_float, 150.0_c_float)
         call push_drop(id, 12.5_c_float, 20.25_c_float)
      case (13) ! SDL's user event (a wake-up)
         call push_plain(WIN_EVENT_USER)
      case (14) ! the window's close, confirmed first
         call x_set_confirm_quit(.true.)
         call push_window(WIN_EVENT_WINDOW_CLOSE_REQUESTED, id)
      case (15) ! another window's close: not this one's
         call push_window(WIN_EVENT_WINDOW_CLOSE_REQUESTED, id + 1_c_int32_t)
      case (16) ! SDL's quit, confirmed first
         call push_plain(WIN_EVENT_QUIT)
      case (18) ! the window's close: the loop ends
         call x_set_confirm_quit(.false.)
         call push_window(WIN_EVENT_WINDOW_CLOSE_REQUESTED, id)
      endselect
      st = x_begin(running)
      call note('begin '//itoa(int(f, int64))//' '//itoa(int(running, int64))//' '//said_text(st)//' quit requested '// &
                merge('T', 'F', x_quit_requested()))
      if (st /= OK .or. running == 0_c_int) exit
      call ui(s)
      call note('  '//io_state()//' ui go '//itoa(int(s%go, int64))//' check '//merge('T', 'F', s%check)//' name "'// &
                trim(s%name)//'" scroll '//ftoa(real(s%scroll, real64)))
      st = x_end()
      if (st /= OK) call said('end', st)
   enddo
   call note('plain frames '//itoa(int(f, int64)))
   call x_shutdown()
   st = x_init('Plain', 300_c_int, 260_c_int, 0_c_int);     call said('init after', st)
   call x_shutdown()
   endsubroutine plain_session

   ! ---- the wake session: lazy waits, FIGURE_DEBUG_WAKE, FIGURE_DEBUG_REDRAW ---------------------------------------------
   subroutine wake_session()
   !< A lazy window: frames until settled, waits ended by max_wait, a second's statistics, a wake-up from the loop's
   !< thread, a wait ended by a task's end (another thread's wake-up), the loop ended by `quit`.
   type(ui_t)            :: s       !< The interface.
   integer(c_int)        :: st, running !< Status, flag.
   integer               :: f       !< Frame.
   integer(int32)        :: k       !< Status.
   class(*), allocatable :: data    !< The task's result.

   s%name = 'wake'
   st = x_frame_options(0_c_int, 0_c_int);                  call said('frame options', st)
   st = x_init('Wake', 200_c_int, 160_c_int, 0_c_int);      call said('init', st)
   call x_set_lazy(.true., 0.02_c_double)
   do f = 0, 7 ! settled: then each begin waits max_wait
      call one_frame(f)
   enddo
   call SDL_Delay(1100_c_int) ! a second of statistics
   call one_frame(8)
   call x_app_wake() ! from the loop's thread: the next frame without a wait
   call one_frame(9)
   call one_frame(10)
   call x_set_lazy(.true., 5.0_c_double)
   call task%start(sleeper, 300_int32, k);                  call said('task start', int(k, c_int))
   call one_frame(11) ! the wait ended by the task's end
   call note('task done '//merge('T', 'F', task%done()))
   if (task%done()) call task%result(data, k)
   call x_quit()
   st = x_begin(running)
   call note('begin after quit '//itoa(int(running, int64))//' '//said_text(st))
   call x_shutdown()
   contains
      subroutine one_frame(n)
      !< A frame: begin, the interface, end.
      integer, intent(in) :: n !< Its number.

      st = x_begin(running)
      call note('begin '//itoa(int(n, int64))//' '//itoa(int(running, int64))//' '//said_text(st))
      if (st /= OK .or. running == 0_c_int) return
      call ui(s)
      st = x_end()
      if (st /= OK) call said('end', st)
      endsubroutine one_frame
   endsubroutine wake_session

   ! ---- the allocations of steady frames -----------------------------------------------------------------------------
   function alloc_session() result(n)
   !< A window not lazy, settled, then the heap allocations the main thread makes in 10 frames without an interface
   !< (begin to end: the loop, Dear ImGui, the GL driver's calls on this thread).
   integer(int64) :: n           !< Allocations.
   integer(c_int) :: st, running !< Status, flag.
   integer        :: f           !< Frame.

   n = 0_int64
   st = x_frame_options(0_c_int, 0_c_int)
   st = x_init('Allocs', 200_c_int, 160_c_int, 0_c_int);    call said('init', st)
   if (st /= OK) return
   call x_set_lazy(.false., 0.5_c_double)
   do f = 1, 18
      if (f > 8) call alloc_arm()
      st = x_begin(running)
      if (st == OK .and. running /= 0_c_int) st = x_end()
      if (f > 8) then
         call alloc_disarm()
         n = n + alloc_count()
      endif
   enddo
   call x_shutdown()
   endfunction alloc_session

   subroutine sleeper(h, data)
   !< The busy work a wait waits for: a sleep.
   type(task_handle_object), intent(inout) :: h    !< Handle.
   class(*),                 intent(inout) :: data !< Milliseconds.

   select type (data)
   type is (integer(int32))
      call SDL_Delay(int(data, c_int))
   endselect
   endsubroutine sleeper

   ! ---- the interface ------------------------------------------------------------------------------------------------
   subroutine ui(s)
   !< One frame of the interface: a window with a text, a button, a checkbox, a text field, the textures, lines to
   !< scroll, the drops; the button's and the field's rectangles kept for the next frame's events.
   type(ui_t), intent(inout) :: s    !< State.
   logical                   :: b    !< A change.
   integer(c_int)            :: n, st !< Drops, status.
   real(c_float)             :: x, y !< Where.
   integer(c_int)            :: k, m !< Drop, length.
   character(len=256)        :: buf  !< A dropped path.
   integer                   :: i    !< Line.

   call ig_set_next_window(10.0_real64, 40.0_real64, 260.0_real64, 180.0_real64, always=.true.)
   if (ig_begin('Main')) then
      call ig_text('go '//itoa(int(s%go, int64)))
      if (ig_button('Go')) s%go = s%go + 1
      call ig_item_rect(s%go_rect(1), s%go_rect(2), s%go_rect(3), s%go_rect(4))
      b = ig_checkbox('Check', s%check)
      call ig_item_rect(s%check_rect(1), s%check_rect(2), s%check_rect(3), s%check_rect(4))
      b = ig_input_text('Name', s%name)
      call ig_item_rect(s%name_rect(1), s%name_rect(2), s%name_rect(3), s%name_rect(4))
      if (tex_near%width() > 0) call ig_image(tex_near, 32.0_real64, 32.0_real64)
      if (tex_lin%width() > 0) call ig_image(tex_lin, 32.0_real64, 32.0_real64)
      st = x_dropped(n, x, y)
      if (n > 0_c_int) then
         call note('dropped '//itoa(int(n, int64))//' at '//ftoa(real(x, real64))//' '//ftoa(real(y, real64)))
         do k = 1_c_int, n
            buf = ''
            m = x_dropped_path(k, buf)
            call note('  '//buf(1:min(m, len(buf, c_int))))
         enddo
      endif
      do i = 1, 20
         call ig_text('line '//itoa(int(i, int64)))
      enddo
      s%scroll = igGetScrollY()
   endif
   call ig_end()
   endsubroutine ui

   function io_state() result(t)
   !< The io's state Dear ImGui reads this frame: the mouse's position and buttons, keys down.
   character(len=:), allocatable :: t !< Text.
   type(im_vec2)                 :: m !< The mouse.

   m = igGetMousePos()
   t = 'mouse '//ftoa(real(m%x, real64))//' '//ftoa(real(m%y, real64))//' buttons '// &
       merge('1', '0', logical(igIsMouseDown_Nil(0_c_int)))//merge('1', '0', logical(igIsMouseDown_Nil(1_c_int)))// &
       merge('1', '0', logical(igIsMouseDown_Nil(2_c_int)))//' keys A '// &
       merge('1', '0', logical(igIsKeyDown_Nil(ImGuiKey_A)))//' backspace '// &
       merge('1', '0', logical(igIsKeyDown_Nil(ImGuiKey_Backspace)))//' ctrl '// &
       merge('1', '0', logical(igIsKeyDown_Nil(ImGuiKey_LeftCtrl)))
   endfunction io_state

   pure function mid(r, k) result(c)
   !< The middle of a rectangle's side: k 1 abscissa, 2 ordinate.
   real(real64), intent(in) :: r(4) !< Rectangle: xmin, ymin, xmax, ymax.
   integer,      intent(in) :: k    !< Coordinate.
   real(c_float)            :: c    !< Its middle.

   c = real(0.5_real64 * (r(k) + r(k + 2)), c_float)
   endfunction mid

   subroutine image_state()
   !< save_image's outcome logged (the path's file name only).
   character(len=512) :: buf          !< Path.
   integer(c_int)     :: st, state, n !< Status, state, length.
   integer            :: m, k         !< The path's length, its last slash.

   buf = ''
   st = x_image_result(buf, state, n)
   m = max(0, min(int(n), 512))
   k = index(buf(1:m), '_', back=.true.)
   call said('image_result state '//itoa(int(state, int64))//' "'//buf(k + 1:m)//'"', st)
   endsubroutine image_state

   function draw_hash() result(h)
   !< The frame's draw data: lists, vertices, indices, commands, and the FNV-1a hash of their bytes (textures'
   !< identities left out), as text.
   character(len=:), allocatable :: h     !< Text.
   type(c_ptr)                   :: dd    !< ImDrawData*.
   real(c_float)                 :: view(6) !< View.
   integer(c_int)                :: nl, l, c !< Lists, list, command.
   type(c_ptr)                   :: vtx, idx, tex_data !< Buffers, texture.
   integer(c_int)                :: n_vtx, n_idx, n_cmd, kind !< Counts, command kind.
   integer(c_int8_t), pointer    :: b(:)  !< Bytes.
   real(c_float)                 :: clip(4) !< Clip rectangle.
   integer(c_long_long)          :: tex_id !< Texture id (not hashed).
   integer(c_int)                :: offsets(3) !< Vertex, index offsets, count.
   integer(int64)                :: hv    !< Hash.
   integer(int64)                :: nv, ni, nc !< Totals.

   hv = int(z'CBF29CE484222325', int64)
   nv = 0_int64
   ni = 0_int64
   nc = 0_int64
   dd = igGetDrawData()
   nl = -1_c_int
   if (c_associated(dd)) nl = figure_ImDrawData_get(dd, view)
   do l = 0_c_int, nl - 1_c_int
      call figure_ImDrawData_list(dd, l, vtx, n_vtx, idx, n_idx, n_cmd)
      if (n_vtx > 0_c_int) then
         call c_f_pointer(vtx, b, [20 * n_vtx])
         call fnv(b)
      endif
      if (n_idx > 0_c_int) then
         call c_f_pointer(idx, b, [2 * n_idx])
         call fnv(b)
      endif
      do c = 0_c_int, n_cmd - 1_c_int
         kind = figure_ImDrawData_cmd(dd, l, c, clip, tex_data, tex_id, offsets)
         call fnv(transfer(clip, [0_c_int8_t]))
         call fnv(transfer([offsets, kind], [0_c_int8_t]))
      enddo
      nv = nv + n_vtx
      ni = ni + n_idx
      nc = nc + n_cmd
   enddo
   h = itoa(int(nl, int64))//' lists, '//itoa(nv)//' vertices, '//itoa(ni)//' indices, '//itoa(nc)//' commands, hash '// &
       hex(hv)
   contains
      subroutine fnv(bytes)
      !< Bytes added to the hash.
      integer(c_int8_t), intent(in) :: bytes(:) !< Bytes.
      integer                       :: i        !< Byte.

      do i = 1, size(bytes)
         hv = ieor(hv, iand(int(bytes(i), int64), 255_int64))
         hv = hv * 1099511628211_int64
      enddo
      endsubroutine fnv
   endfunction draw_hash

   ! ---- SDL's events pushed ------------------------------------------------------------------------------------------
   subroutine push(bytes)
   !< An event queued: its bytes at the start of a zeroed `SDL_Event`.
   integer(int8), intent(in) :: bytes(:) !< The event's structure.
   integer(int8)             :: b(128)   !< The union.
   type(win_event)           :: e        !< The event.
   logical(c_bool)           :: ok       !< Queued.

   b = 0_int8
   b(1:size(bytes)) = bytes
   e = transfer(b, e)
   ok = SDL_PushEvent(e)
   if (.not. ok) call note('SDL_PushEvent failed')
   endsubroutine push

   subroutine push_plain(type)
   !< An event with its type alone.
   integer(c_int32_t), intent(in) :: type !< Event type.
   type(win_event)                :: e    !< The event.

   e%type = type
   e%reserved = 0_c_int32_t
   e%timestamp = 0_c_int64_t
   e%padding = 0_c_int64_t
   call push(transfer(e, [0_int8]))
   endsubroutine push_plain

   subroutine push_window(type, id)
   !< A window's event.
   integer(c_int32_t), intent(in) :: type !< Event type.
   integer(c_int32_t), intent(in) :: id   !< The window's ID.
   type(win_window_event)         :: e    !< The event.

   e = win_window_event(type, 0_c_int32_t, 0_c_int64_t, id, 0_c_int32_t, 0_c_int32_t)
   call push(transfer(e, [0_int8]))
   endsubroutine push_window

   subroutine push_motion(id, x, y)
   !< The mouse moved to (x, y).
   integer(c_int32_t), intent(in) :: id   !< The window's ID.
   real(c_float),      intent(in) :: x, y !< Position [pixels].
   type(sdl3_mouse_motion_event)  :: e    !< The event.

   e = sdl3_mouse_motion_event(SDL3_EVENT_MOUSE_MOTION, 0_c_int32_t, 0_c_int64_t, id, 0_c_int32_t, 0_c_int32_t, x, y, &
                               0.0_c_float, 0.0_c_float)
   call push(transfer(e, [0_int8]))
   endsubroutine push_motion

   subroutine push_button(id, button, down, x, y)
   !< A mouse button pressed or released at (x, y).
   integer(c_int32_t), intent(in) :: id     !< The window's ID.
   integer(c_int8_t),  intent(in) :: button !< 1 left, 2 middle, 3 right.
   logical,            intent(in) :: down   !< Pressed.
   real(c_float),      intent(in) :: x, y   !< Position [pixels].
   type(sdl3_mouse_button_event)  :: e      !< The event.

   e = sdl3_mouse_button_event(merge(SDL3_EVENT_MOUSE_BUTTON_DOWN, SDL3_EVENT_MOUSE_BUTTON_UP, down), 0_c_int32_t, &
                               0_c_int64_t, id, 0_c_int32_t, button, logical(down, c_bool), 1_c_int8_t, 0_c_int8_t, x, y)
   call push(transfer(e, [0_int8]))
   endsubroutine push_button

   subroutine push_wheel(id, dy, x, y)
   !< The wheel turned (vertically) over (x, y).
   integer(c_int32_t), intent(in) :: id   !< The window's ID.
   real(c_float),      intent(in) :: dy   !< Amount (positive away from the user).
   real(c_float),      intent(in) :: x, y !< Position [pixels].
   type(sdl3_mouse_wheel_event)   :: e    !< The event.

   e = sdl3_mouse_wheel_event(SDL3_EVENT_MOUSE_WHEEL, 0_c_int32_t, 0_c_int64_t, id, 0_c_int32_t, 0.0_c_float, dy, &
                              0_c_int32_t, x, y, 0_c_int32_t, int(dy, c_int32_t))
   call push(transfer(e, [0_int8]))
   endsubroutine push_wheel

   subroutine push_key(id, key, scancode, down)
   !< A key pressed or released.
   integer(c_int32_t), intent(in) :: id       !< The window's ID.
   integer(c_int32_t), intent(in) :: key      !< SDL_Keycode.
   integer(c_int32_t), intent(in) :: scancode !< SDL_Scancode.
   logical,            intent(in) :: down     !< Pressed.
   type(sdl3_keyboard_event)      :: e        !< The event.

   e = sdl3_keyboard_event(merge(SDL3_EVENT_KEY_DOWN, SDL3_EVENT_KEY_UP, down), 0_c_int32_t, 0_c_int64_t, id, &
                           0_c_int32_t, scancode, key, 0_c_int16_t, 0_c_int16_t, logical(down, c_bool), .false._c_bool)
   call push(transfer(e, [0_int8]))
   endsubroutine push_key

   subroutine push_text(id)
   !< Text typed ('hé').
   integer(c_int32_t), intent(in) :: id !< The window's ID.
   type(sdl3_text_input_event)    :: e  !< The event.

   e = sdl3_text_input_event(SDL3_EVENT_TEXT_INPUT, 0_c_int32_t, 0_c_int64_t, id, c_loc(typed))
   call push(transfer(e, [0_int8]))
   endsubroutine push_text

   subroutine push_drop(id, x, y)
   !< A file dropped at (x, y).
   integer(c_int32_t), intent(in) :: id   !< The window's ID.
   real(c_float),      intent(in) :: x, y !< Position [pixels].
   type(win_drop_event)           :: e    !< The event.

   e = win_drop_event(WIN_EVENT_DROP_FILE, 0_c_int32_t, 0_c_int64_t, id, x, y, c_null_ptr, c_loc(dropped_path))
   call push(transfer(e, [0_int8]))
   endsubroutine push_drop

   function drop_layout_ok() result(ok)
   !< `win_drop_event` as SDL 3's `SDL_DropEvent`: 48 bytes, windowID at 16, x at 20, y at 24, source at 32, data at 40.
   logical                      :: ok !< As SDL's.
   type(win_drop_event), target :: e  !< An event.
   type(win_event),      target :: u  !< The union.

   ok = storage_size(e) / 8 == 48 .and. storage_size(u) / 8 == 128
   ok = ok .and. offset(c_loc(e%window_id)) == 16 .and. offset(c_loc(e%x)) == 20 .and. offset(c_loc(e%y)) == 24
   ok = ok .and. offset(c_loc(e%source)) == 32 .and. offset(c_loc(e%data)) == 40
   write(output_unit, '(A,L1)') 'SDL_DropEvent layout: ', ok
   contains
      function offset(p) result(o)
      !< A member's offset in `e`.
      type(c_ptr), intent(in) :: p !< The member's address.
      integer                 :: o !< Offset [bytes].

      o = int(transfer(p, 0_int64) - transfer(c_loc(e), 0_int64))
      endfunction offset
   endfunction drop_layout_ok

   ! ---- the two loops ---------------------------------------------------------------------------------------------------
   function x_frame_options(d, b) result(st)
   integer(c_int), intent(in) :: d, b !< Options.
   integer(c_int)             :: st   !< Status.
   if (impl == 1) then
      st = r_frame_options(d, b)
   else
      st = f_frame_options(d, b)
   endif
   endfunction x_frame_options

   function x_init(title, w, h, vsync) result(st)
   character(len=*), intent(in) :: title !< Title.
   integer(c_int),   intent(in) :: w, h, vsync !< Size, vsync.
   integer(c_int)               :: st    !< Status.
   if (impl == 1) then
      st = r_init(title, w, h, vsync)
   else
      st = f_init(title, w, h, vsync)
   endif
   endfunction x_init

   function x_begin(running) result(st)
   integer(c_int), intent(out) :: running !< Flag.
   integer(c_int)              :: st      !< Status.
   if (impl == 1) then
      st = r_begin(running)
   else
      st = f_begin(running)
   endif
   endfunction x_begin

   function x_end() result(st)
   integer(c_int) :: st !< Status.
   if (impl == 1) then
      st = r_end()
   else
      st = f_end()
   endif
   endfunction x_end

   subroutine x_shutdown()
   if (impl == 1) then
      call r_shutdown()
   else
      call f_shutdown()
   endif
   endsubroutine x_shutdown

   subroutine x_set_lazy(on, w)
   logical,        intent(in) :: on !< Lazy.
   real(c_double), intent(in) :: w  !< Longest wait [s].
   if (impl == 1) then
      call r_set_lazy(on, w)
   else
      call f_set_lazy(on, w)
   endif
   endsubroutine x_set_lazy

   subroutine x_set_confirm_quit(on)
   logical, intent(in) :: on !< Confirm.
   if (impl == 1) then
      call r_set_confirm_quit(on)
   else
      call f_set_confirm_quit(on)
   endif
   endsubroutine x_set_confirm_quit

   function x_quit_requested() result(q)
   logical :: q !< Requested.
   if (impl == 1) then
      q = r_quit_requested()
   else
      q = f_quit_requested()
   endif
   endfunction x_quit_requested

   subroutine x_quit()
   if (impl == 1) then
      call r_quit()
   else
      call f_quit()
   endif
   endsubroutine x_quit

   subroutine x_app_wake()
   if (impl == 1) then
      call r_app_wake()
   else
      call f_app_wake()
   endif
   endsubroutine x_app_wake

   function x_set_title(t) result(st)
   character(len=*), intent(in) :: t  !< Title.
   integer(c_int)               :: st !< Status.
   if (impl == 1) then
      st = r_set_title(t)
   else
      st = f_set_title(t)
   endif
   endfunction x_set_title

   subroutine x_title(t)
   character(len=:), allocatable, intent(out) :: t !< Title.
   if (impl == 1) then
      call r_title(t)
   else
      call f_title(t)
   endif
   endsubroutine x_title

   function x_content_scale() result(c)
   real(real64) :: c !< Scale.
   if (impl == 1) then
      c = real(r_content_scale(), real64)
   else
      c = real(f_content_scale(), real64)
   endif
   endfunction x_content_scale

   function x_save_image(path, x0, y0, x1, y1) result(st)
   character(len=*), intent(in) :: path !< File.
   real(c_double),   intent(in) :: x0, y0, x1, y1 !< Rectangle.
   integer(c_int)               :: st   !< Status.
   if (impl == 1) then
      st = r_save_image(path, x0, y0, x1, y1)
   else
      st = f_save_image(path, x0, y0, x1, y1)
   endif
   endfunction x_save_image

   function x_image_result(buf, state, n) result(st)
   character(len=*), intent(inout) :: buf      !< Path.
   integer(c_int),   intent(out)   :: state, n !< State, length.
   integer(c_int)                  :: st       !< Status.
   if (impl == 1) then
      st = r_image_result(buf, state, n)
   else
      st = f_image_result(buf, state, n)
   endif
   endfunction x_image_result

   function x_test_capture(path) result(st)
   character(len=*), intent(in) :: path !< File.
   integer(c_int)               :: st   !< Status.
   if (impl == 1) then
      st = r_test_capture(path)
   else
      st = f_test_capture(path)
   endif
   endfunction x_test_capture

   function x_dropped(n, x, y) result(st)
   integer(c_int), intent(out) :: n    !< Paths.
   real(c_float),  intent(out) :: x, y !< Where.
   integer(c_int)              :: st   !< Status.
   if (impl == 1) then
      st = r_dropped(n, x, y)
   else
      st = f_dropped(n, x, y)
   endif
   endfunction x_dropped

   function x_dropped_path(k, buf) result(n)
   integer(c_int),   intent(in)    :: k   !< Path.
   character(len=*), intent(inout) :: buf !< Buffer.
   integer(c_int)                  :: n   !< Length.
   if (impl == 1) then
      n = r_dropped_path(k, buf)
   else
      n = f_dropped_path(k, buf)
   endif
   endfunction x_dropped_path

   ! ---- the logs, the files, the environment --------------------------------------------------------------------------
   subroutine note(text)
   !< A log line.
   character(len=*), intent(in) :: text !< Text.

   if (nlog(run) >= MAX_LINES) return
   nlog(run) = nlog(run) + 1
   lg(nlog(run), run)%s = text
   endsubroutine note

   subroutine said(what, st)
   !< A status logged, with the message of a failure.
   character(len=*), intent(in) :: what !< What was done.
   integer(c_int),   intent(in) :: st   !< Its status.

   call note(what//': '//said_text(st))
   endsubroutine said

   function said_text(st) result(t)
   !< A status as text: 'ok', or the status and the last error.
   integer(c_int), intent(in)    :: st !< Status.
   character(len=:), allocatable :: t  !< Text.

   if (st == OK) then
      t = 'ok'
   else
      t = 'status '//itoa(int(st, int64))//' "'//figure_last_error()//'"'
   endif
   endfunction said_text

   function compare(a, b, what) result(same)
   !< Logs a and b line by line; the first difference printed.
   integer,          intent(in) :: a, b !< Logs.
   character(len=*), intent(in) :: what !< Name.
   logical                      :: same !< Equal.
   integer                      :: i    !< Line.

   same = nlog(a) == nlog(b) .and. nlog(a) > 0
   do i = 1, min(nlog(a), nlog(b))
      if (lg(i, a)%s /= lg(i, b)%s .or. len(lg(i, a)%s) /= len(lg(i, b)%s)) then
         same = .false.
         write(output_unit, '(A)') what//': line '//itoa(int(i, int64))//' differs'
         write(output_unit, '(A)') '  C++     '//lg(i, a)%s
         write(output_unit, '(A)') '  Fortran '//lg(i, b)%s
         exit
      endif
   enddo
   if (nlog(a) /= nlog(b)) write(output_unit, '(A)') what//': '//itoa(int(nlog(a), int64))//' and '// &
                                                     itoa(int(nlog(b), int64))//' lines'
   write(output_unit, '(A)') what//': '//itoa(int(nlog(a), int64))//' lines, '//merge('same     ', 'different', same)
   endfunction compare

   subroutine write_log(log, path)
   !< A log written to a file, a line each.
   integer,          intent(in) :: log  !< Log.
   character(len=*), intent(in) :: path !< File.
   integer(int32)               :: u    !< Unit.
   integer                      :: i    !< Line.

   open(newunit=u, file=path, status='replace', action='write')
   do i = 1, nlog(log)
      write(u, '(A)') lg(i, log)%s
   enddo
   close(u)
   endsubroutine write_log

   function read_bytes(path) result(bytes)
   !< A file's bytes (none if it cannot be read).
   character(len=*), intent(in) :: path     !< File.
   integer(int8), allocatable   :: bytes(:) !< Bytes.
   integer(int32)               :: u, ios, n !< Unit, status, size.

   allocate(bytes(0))
   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0_int32) return
   inquire(unit=u, size=n)
   deallocate(bytes)
   allocate(bytes(max(n, 0_int32)))
   if (n > 0_int32) read(u, iostat=ios) bytes
   close(u)
   endfunction read_bytes

   function same_file(a, b, empty_ok) result(same)
   !< Two files equal byte for byte (and not empty, unless `empty_ok`).
   character(len=*), intent(in)           :: a, b     !< Files.
   logical,          intent(in), optional :: empty_ok !< Both empty (or missing) is a match.
   logical                                :: same     !< Equal.
   integer(int8), allocatable             :: x(:), y(:) !< Contents.

   x = read_bytes(a)
   y = read_bytes(b)
   same = size(x) == size(y) .and. size(x) > 0
   if (present(empty_ok)) then
      if (empty_ok .and. size(x) == 0 .and. size(y) == 0) same = .true.
   endif
   if (same .and. size(x) > 0) same = all(x == y)
   write(output_unit, '(A,I0,A,I0,A,L1)') 'files '//a//' (', size(x), ' bytes), '//b//' (', size(y), &
                                          ' bytes): the same ', same
   endfunction same_file

   function same_masked(a, b, min_lines) result(same)
   !< Two text files equal line by line once each decimal number with a point (a time) is masked; at least
   !< `min_lines` lines. The first difference printed.
   character(len=*), intent(in)  :: a, b      !< Files.
   integer,          intent(in)  :: min_lines !< Lines expected at least.
   logical                       :: same      !< Equal.
   character(len=:), allocatable :: x, y      !< Their texts, masked.
   integer                       :: nx, ny    !< Their lines.

   x = masked(read_bytes(a), nx)
   y = masked(read_bytes(b), ny)
   same = x == y .and. len(x) == len(y) .and. nx >= min_lines
   write(output_unit, '(A,I0,A,I0,A,L1)') 'stderr '//a//' (', nx, ' lines), '//b//' (', ny, ' lines): the same ', same
   if (.not. same) then
      write(output_unit, '(A)') '--- C++'
      write(output_unit, '(A)') x
      write(output_unit, '(A)') '--- Fortran'
      write(output_unit, '(A)') y
   endif
   endfunction same_masked

   function masked(bytes, lines) result(t)
   !< A text with every `digits.digits` replaced by `#`, its lines counted.
   integer(int8), intent(in)     :: bytes(:) !< The text's bytes.
   integer,       intent(out)    :: lines    !< Lines.
   character(len=:), allocatable :: t        !< The text masked.
   character(len=size(bytes))    :: s        !< The text.
   integer                       :: i, j, k  !< Characters.

   do i = 1, size(bytes)
      s(i:i) = achar(iand(int(bytes(i)), 255))
   enddo
   t = ''
   lines = 0
   i = 1
   do while (i <= len(s))
      if (s(i:i) == achar(10)) lines = lines + 1
      if (is_digit(s(i:i))) then
         j = i
         do while (j < len(s))
            if (.not. is_digit(s(j + 1:j + 1))) exit
            j = j + 1
         enddo
         if (j + 2 <= len(s)) then
            if (s(j + 1:j + 1) == '.' .and. is_digit(s(j + 2:j + 2))) then
               k = j + 2
               do while (k < len(s))
                  if (.not. is_digit(s(k + 1:k + 1))) exit
                  k = k + 1
               enddo
               t = t//'#'
               i = k + 1
               cycle
            endif
         endif
         t = t//s(i:j)
         i = j + 1
         cycle
      endif
      t = t//s(i:i)
      i = i + 1
   enddo
   contains
      pure logical function is_digit(c)
      character(len=1), intent(in) :: c !< Character.
      is_digit = c >= '0' .and. c <= '9'
      endfunction is_digit
   endfunction masked

   subroutine write_text(path, text)
   !< A text file written (stream: the bytes as given).
   character(len=*), intent(in) :: path !< File.
   character(len=*), intent(in) :: text !< Contents.
   integer(int32)               :: u    !< Unit.

   open(newunit=u, file=path, access='stream', form='unformatted', status='replace', action='write')
   write(u) text
   close(u)
   endsubroutine write_text

   subroutine remove_file(path)
   !< Remove the file `path` if it exists.
   character(len=*), intent(in) :: path   !< File.
   integer(int32)               :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete', iostat=ios)
   endsubroutine remove_file

   subroutine stderr_to(path)
   !< Standard error (descriptor 2) into the file `path` until `stderr_back`.
   character(len=*), intent(in) :: path !< File.
   integer(c_int)               :: fd, r !< Descriptor, status.

   flush(error_unit)
   saved_err = c_dup(2_c_int)
   fd = c_creat(path//c_null_char, int(o'644', c_int))
   r = c_dup2(fd, 2_c_int)
   r = c_close(fd)
   endsubroutine stderr_to

   subroutine stderr_back()
   !< Standard error back to where it was.
   integer(c_int) :: r !< Status.

   flush(error_unit)
   if (saved_err < 0_c_int) return
   r = c_dup2(saved_err, 2_c_int)
   r = c_close(saved_err)
   saved_err = -1_c_int
   endsubroutine stderr_back

   subroutine setenv(name, value)
   !< An environment variable set (C's environment, as the loops and SDL read it).
   character(len=*), intent(in) :: name, value !< Name, value.
   logical(c_bool)              :: ok          !< Set.

   ok = SDL_setenv_unsafe(name//c_null_char, value//c_null_char, 1_c_int)
   endsubroutine setenv

   subroutine unsetenv(name)
   !< An environment variable removed.
   character(len=*), intent(in) :: name !< Name.
   logical(c_bool)              :: ok   !< Removed.

   ok = SDL_unsetenv_unsafe(name//c_null_char)
   endsubroutine unsetenv

   subroutine unsetenv_capture()
   !< The capture's variables removed (read by the init).

   call unsetenv('FIGURE_CAPTURE')
   call unsetenv('FIGURE_CAPTURE_FPS')
   call unsetenv('FIGURE_CAPTURE_FRAMES')
   call unsetenv('FIGURE_CAPTURE_INPUT')
   endsubroutine unsetenv_capture

   pure function itoa(n) result(s)
   !< An integer as text.
   integer(int64), intent(in)    :: n   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=24)             :: buf !< Digits.

   write(buf, '(I0)') n
   s = trim(buf)
   endfunction itoa

   pure function ftoa(x) result(s)
   !< A real as text.
   real(real64), intent(in)      :: x   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=32)             :: buf !< Digits.

   write(buf, '(ES24.16)') x
   s = trim(adjustl(buf))
   endfunction ftoa

   pure function hex(v) result(s)
   !< A 64-bit value in hexadecimal.
   integer(int64), intent(in)    :: v   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Digits.

   write(buf, '(Z16.16)') v
   s = buf
   endfunction hex
endmodule figure_test_hub_window_paths_lib

program figure_test_hub_window_paths
!< The window frame loop on both paths, side by side (szaghi/figure#15 G3, H5): the same window sessions through
!< native/figure_native.cpp's loop and through the Fortran path's figure_hub_loop and figure_hub_window, on SDL's
!< offscreen video driver; their logs, files and standard error compared line by line and byte by byte. When the
!< offscreen driver has no GL here (no EGL device), both loops fail alike at their init: that is checked and passes.
use, intrinsic :: iso_fortran_env, only : int64, output_unit
use figure_test_hub_window_paths_lib

implicit none
character(len=*), parameter :: SCRIPT = 'figure_test_hub_window_script.txt' !< The capture's input script.
logical          :: ok(9)  !< Checks.
integer(int64)   :: allocs(2) !< The steady frames' allocations: C++, Fortran.
integer          :: k, nf  !< Counters.
character(len=5) :: num    !< A frame's number.

ok = .false.
call setenv('SDL_VIDEO_DRIVER', 'offscreen') ! SDL 3's name (SDL 2's SDL_VIDEODRIVER is not read)
ok(8) = drop_layout_ok()

! 1-3: a captured window: its log, its standard error, the GPU's frames and the pictures
call write_text(SCRIPT, '1 move 29 98'//new_line('a')// &
   '2 down'//new_line('a')// &
   '3 up left'//new_line('a')// &
   '4 move 100 148 2'//new_line('a')// &
   '6 down'//new_line('a')// &
   '7 up left'//new_line('a')// &
   '8 text typed'//new_line('a')// &
   '9 wheel 0 -1'//new_line('a')// &
   '10 drop 10 20 /tmp/figure capture drop.txt'//new_line('a'))
call set_run(1, 1)
call stderr_to('hubwin_err_1.txt')
call capture_session('hubwin_cap_1_', SCRIPT)
call stderr_back()
call set_run(2, 2)
call stderr_to('hubwin_err_2.txt')
call capture_session('hubwin_cap_2_', SCRIPT)
call stderr_back()
ok(1) = compare(1, 2, 'capture')
ok(2) = same_file('hubwin_err_1.txt', 'hubwin_err_2.txt', empty_ok=.true.)
ok(3) = .true.
nf = 0
do k = 0, 99
   write(num, '(I5.5)') k
   if (.not. exists('hubwin_cap_1_'//num//'.ppm') .and. .not. exists('hubwin_cap_2_'//num//'.ppm')) exit
   ok(3) = same_file('hubwin_cap_1_'//num//'.ppm', 'hubwin_cap_2_'//num//'.ppm') .and. ok(3)
   nf = nf + 1
enddo
write(output_unit, '(A,I0)') 'GPU frames compared: ', nf
if (nf > 0) then
   ok(3) = ok(3) .and. nf == 12 .and. same_file('hubwin_cap_1_test.png', 'hubwin_cap_2_test.png') .and. &
           same_file('hubwin_cap_1_img.png', 'hubwin_cap_2_img.png')
else
   write(output_unit, '(A)') 'no GPU frame: the offscreen driver has no GL here (both inits must fail alike)'
   ok(3) = nlog(1) > 0 .and. index(lg(min(3, nlog(1)), 1)%s, 'init: ok') == 0
endif

! 4-5: SDL's events, the io's state
call set_run(1, 3)
call stderr_to('hubwin_err_3.txt')
call plain_session()
call stderr_back()
call set_run(2, 4)
call stderr_to('hubwin_err_4.txt')
call plain_session()
call stderr_back()
ok(4) = compare(3, 4, 'events')
ok(5) = same_file('hubwin_err_3.txt', 'hubwin_err_4.txt', empty_ok=.true.)

! 6-7: lazy waits, wake-ups, FIGURE_DEBUG_WAKE and FIGURE_DEBUG_REDRAW
call setenv('FIGURE_DEBUG_WAKE', '1')
call setenv('FIGURE_DEBUG_REDRAW', '1')
call set_run(1, 5)
call stderr_to('hubwin_err_5.txt')
call wake_session()
call stderr_back()
call set_run(2, 6)
call stderr_to('hubwin_err_6.txt')
call wake_session()
call stderr_back()
call unsetenv('FIGURE_DEBUG_WAKE')
call unsetenv('FIGURE_DEBUG_REDRAW')
ok(6) = compare(5, 6, 'waits')
ok(7) = same_masked('hubwin_err_5.txt', 'hubwin_err_6.txt', merge(12, 0, nf > 0))

! 9: no more allocations a steady frame than the C++ loop (the allocation counter's traces on a file not compared)
call set_run(1, 7)
call stderr_to('hubwin_err_7.txt')
allocs(1) = alloc_session()
call stderr_back()
call set_run(2, 8)
call stderr_to('hubwin_err_8.txt')
allocs(2) = alloc_session()
call stderr_back()
write(output_unit, '(A,I0,A,I0)') 'allocations in 10 steady frames: C++ ', allocs(1), ', Fortran ', allocs(2)
ok(9) = allocs(2) <= allocs(1)

do k = 1, 8
   write(num, '(I1)') k
   call write_log(k, 'hubwin_log_'//trim(num)//'.txt')
enddo
do k = 1, size(ok)
   write(output_unit, '(A,I0,A,L1)') 'check ', k, ': ', ok(k)
enddo
call get_environment_variable('FIGURE_TEST_KEEP', status=k)
if (all(ok)) then
   if (k /= 0) call clean() ! FIGURE_TEST_KEEP set: the files kept to be read
   write(output_unit, '(A)') 'figure_test_hub_window_paths: all checks passed'
else
   error stop 'figure_test_hub_window_paths: the two window loops differ'
endif

contains
   logical function exists(path)
   !< A file exists.
   character(len=*), intent(in) :: path !< File.

   inquire(file=path, exist=exists)
   endfunction exists

   subroutine clean()
   !< The files written removed.
   integer :: j, r !< File, run.

   call remove_file(SCRIPT)
   do r = 1, 8
      write(num, '(I1)') r
      call remove_file('hubwin_log_'//trim(num)//'.txt')
      call remove_file('hubwin_err_'//trim(num)//'.txt')
   enddo
   do r = 1, 2
      write(num, '(I1)') r
      call remove_file('hubwin_cap_'//trim(num)//'_test.png')
      call remove_file('hubwin_cap_'//trim(num)//'_img.png')
      do j = 0, 99
         call remove_file('hubwin_cap_'//trim(num)//'_'//five(j)//'.ppm')
      enddo
   enddo
   endsubroutine clean

   function five(j) result(s)
   !< A number on five digits.
   integer, intent(in) :: j !< Number.
   character(len=5)    :: s !< Digits.

   write(s, '(I5.5)') j
   endfunction five
endprogram figure_test_hub_window_paths
