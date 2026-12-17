!< figure_test_before_init, the hub's entries before init and after shutdown, and the settings made before init.
program figure_test_before_init
!< figure_test_before_init, the hub's entries before init and after shutdown, and the settings made before init.
!<
!< szaghi/figure#15 G3 H9 (R3-6a, R3-6b). Every entry of the hub's seams (figure_hub_loop, figure_hub_frame: the same
!< names on both paths) called before any init answers the C++'s status and message (native/figure_native.cpp before
!< its init: "figure is not initialized" and the like, an argument checked first where the C++ checks it first, the
!< queries' empty answers), and again after a session's shutdown. The settings made before init are kept into the
!< session, as the C++'s `st` keeps them (it is reset only at shutdown): confirm-quit (a quit request reported, the
!< loop going on), a quit (the first frame ends the loop), the frames asked for (headless: test_run draws them), the
!< remote access token; and a shutdown without a session forgets them. The expected texts are the C++'s, so that the
!< Dear ImGui build (where the C++ answers) and the Fortran path (A: the C++ hub answers through figure_core_refloop; B:
!< the hub's Fortran arms) are held to the same answers.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int, c_loc, c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, output_unit
use figure, only : app_object, FIG_ERR_ARGUMENT, FIG_ERR_STATE, FIG_OK, ICON_PLAY, figure_last_error
use figure_hub_frame, only : frame_hit, frame_rect, frame_set_icon_glyph, frame_set_icon_rgba, frame_state, notify, &
                             notification_alpha, notification_count, notification_get, notification_rect
use figure_hub_loop, only : loop_begin_frame, loop_cpu_texture, loop_dropped, loop_dropped_path, loop_end_frame,   &
                            loop_frame_options, loop_image_result, loop_input_drop, loop_input_key,               &
                            loop_input_mouse_button, loop_input_mouse_pos, loop_input_next_frame, loop_input_quit, &
                            loop_input_text, loop_input_wheel, loop_item_click, loop_item_type, loop_menu_click,   &
                            loop_opened_url, loop_remote_token, loop_render_threads, loop_save_image,              &
                            loop_set_remote_token, loop_set_title, loop_test_capture, loop_test_run,               &
                            loop_texture_create, loop_texture_update, loop_title
use figure_testing, only : test_quit, test_run, test_system_theme

implicit none
character(len=*), parameter :: NOT_INIT = 'figure is not initialized' !< The C++'s message before init.
type(app_object)            :: app             !< Application (headless).
logical                     :: test_passed(8)  !< Per-check outcome.
integer(int32)              :: frames_fresh    !< Frames test_run draws after an init with nothing asked.
integer(int32)              :: frames_asked    !< ... with 20 frames asked before init.
logical                     :: running         !< A frame's outcome.
integer(int32)              :: stat            !< Status.

test_passed = .false.

! 1-3. every entry before any init, as the C++ answers before its init
test_passed(1) = loop_entries('before init')
test_passed(2) = frame_entries('before init')
test_passed(3) = app_entries('before init')

! 4. after a session's shutdown, the same answers
call app%init_headless(320_int32, 240_int32)
call settle()
call app%destroy()
test_passed(4) = loop_entries('after shutdown') .and. frame_entries('after shutdown') .and. &
                 app_entries('after shutdown')

! 5. confirm-quit set before init: a quit request is reported, the loop goes on until app%quit
call app%set_confirm_quit(.true.)
call app%init_headless(320_int32, 240_int32)
running = app%next_frame()
call test_quit(stat)
running = running .and. stat == FIG_OK .and. app%next_frame()
test_passed(5) = running .and. app%quit_requested()
call app%quit()
test_passed(5) = test_passed(5) .and. .not. app%next_frame()
call app%destroy()
write(output_unit, '(A,L2)') 'confirm-quit before init kept:', test_passed(5)

! 6. a quit before init: the first frame ends the loop; the next session runs again (the quit taken by the first)
call app%quit()
call app%init_headless(320_int32, 240_int32)
test_passed(6) = .not. app%next_frame()
call app%destroy()
call app%init_headless(320_int32, 240_int32)
test_passed(6) = test_passed(6) .and. app%next_frame()
call app%destroy()
write(output_unit, '(A,L2)') 'quit before init kept:', test_passed(6)

! 7. frames asked before a headless init: test_run draws them; the remote access token set before init kept
frames_fresh = frames_drawn(0_int32)
frames_asked = frames_drawn(20_int32)
test_passed(7) = frames_asked - frames_fresh == 17_int32 .and. token_kept()
write(output_unit, '(A,2I4,L2)') 'frames drawn, nothing asked and 20 asked before init, and the token kept:', &
                                 frames_fresh, frames_asked, test_passed(7)

! 8. a shutdown without a session forgets the settings made before it: confirm-quit off again
call app%set_confirm_quit(.true.)
call app%destroy()
call app%init_headless(320_int32, 240_int32)
running = app%next_frame()
call test_quit(stat)
test_passed(8) = running .and. stat == FIG_OK .and. .not. app%next_frame() .and. .not. app%quit_requested()
call app%destroy()
write(output_unit, '(A,L2)') 'settings forgotten by a shutdown before init:', test_passed(8)

write(output_unit, '(A,8L2)') 'figure_test_before_init checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   function said(what, status, want, message) result(ok)
   !< A status as the C++ answers it, and the last error's text with it for a failure; a line on a difference.
   character(len=*), intent(in) :: what    !< The call.
   integer(c_int),   intent(in) :: status  !< Its status.
   integer(c_int),   intent(in) :: want    !< The C++'s status.
   character(len=*), intent(in) :: message !< The C++'s message ('' for FIG_OK).
   logical                      :: ok      !< Same.

   ok = status == want
   if (ok .and. want /= FIG_OK) ok = figure_last_error() == message
   if (.not. ok) write(output_unit, '(A,I3,A,I3,5A)') 'differs: '//what//': status ', status, ' (C++ ', want, &
                                                     '), message "', figure_last_error(), '" (C++ "', message, '")'
   endfunction said

   function loop_entries(when) result(ok)
   !< The frame loop's entries (figure_hub_loop) without a session.
   character(len=*), intent(in) :: when          !< 'before init' or 'after shutdown'.
   logical                      :: ok            !< All as the C++'s.
   integer(c_int)               :: r, more, n    !< Running, more, a count.
   integer(c_int)               :: state, plen   !< save_image's outcome.
   integer(c_int)               :: w, h, ch, sm  !< A texture's pixels.
   integer(c_long_long)         :: id, nurl      !< A texture, a length.
   real(c_float)                :: x, y          !< A drop's point.
   type(c_ptr)                  :: px            !< Pixels.
   integer(int8), target        :: rgba(4, 2, 2) !< A texture's pixels.
   character(len=16)            :: buf           !< A buffer.
   character(len=:), allocatable :: t            !< The title.

   rgba = 0_int8
   ok = .true.
   r = 7_c_int
   ok = said(when//' begin_frame', loop_begin_frame(r), FIG_ERR_STATE, NOT_INIT) .and. r == 0_c_int .and. ok
   ok = said(when//' end_frame', loop_end_frame(), FIG_ERR_STATE, 'end_frame without begin_frame') .and. ok
   ok = said(when//' set_title', loop_set_title('T'), FIG_ERR_STATE, NOT_INIT) .and. ok
   call loop_title(t)
   ok = ok .and. t == ''
   ok = said(when//' input_quit', loop_input_quit(), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' save_image', loop_save_image('x.png', 0.0_c_double, 0.0_c_double, 1.0_c_double, 1.0_c_double), &
             FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' image_result', loop_image_result(buf, state, plen), FIG_OK, '') .and. state == 0_c_int .and. &
        plen == 0_c_int .and. ok
   ok = said(when//' test_capture', loop_test_capture('x.png'), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' dropped', loop_dropped(n, x, y), FIG_ERR_STATE, NOT_INIT) .and. n == 0_c_int .and. ok
   ok = ok .and. loop_dropped_path(1_c_int, buf) == 0_c_int
   ok = said(when//' input_next_frame', loop_input_next_frame(), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' input_mouse_pos', loop_input_mouse_pos(1.0_c_float, 2.0_c_float), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' input_mouse_button 5', loop_input_mouse_button(5_c_int, 1_c_int), FIG_ERR_ARGUMENT, &
             'mouse button: 0 left, 1 right, 2 middle') .and. ok
   ok = said(when//' input_mouse_button', loop_input_mouse_button(0_c_int, 1_c_int), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' input_wheel', loop_input_wheel(0.0_c_float, 1.0_c_float), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' input_key', loop_input_key('a', 1_c_int), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' input_text', loop_input_text('ab'), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' input_drop empty', loop_input_drop('', 1.0_c_float, 1.0_c_float), FIG_ERR_ARGUMENT, &
             'test_drop: a path is empty') .and. ok
   ok = said(when//' input_drop', loop_input_drop('/tmp', 1.0_c_float, 1.0_c_float), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' item_click 3', loop_item_click('a', 3_c_int), FIG_ERR_ARGUMENT, &
             'test_item_click: button 0 left, 1 right, 2 middle') .and. ok
   ok = said(when//' item_click', loop_item_click('a', 0_c_int), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' item_type', loop_item_type('a', 'b'), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' menu_click', loop_menu_click('File/Quit'), FIG_ERR_STATE, NOT_INIT) .and. ok
   more = 7_c_int
   ok = said(when//' test_run', loop_test_run(5_c_int, more), FIG_ERR_STATE, NOT_INIT) .and. more == 0_c_int .and. ok
   nurl = loop_opened_url(buf)
   ok = ok .and. nurl == 0_c_long_long
   ok = said(when//' frame_options 2 0', loop_frame_options(2_c_int, 0_c_int), FIG_ERR_ARGUMENT, &
             "init: decorations is 'native' or 'figure'") .and. ok
   ok = said(when//' frame_options 0 3', loop_frame_options(0_c_int, 3_c_int), FIG_ERR_ARGUMENT, &
             "init: buttons is 'right' or 'left'") .and. ok
   ok = said(when//' frame_options 0 0', loop_frame_options(0_c_int, 0_c_int), FIG_OK, '') .and. ok
   ok = said(when//' render_threads 65', loop_render_threads(65_c_int), FIG_ERR_ARGUMENT, &
             'render threads must be in [0, 64]') .and. ok
   ok = said(when//' render_threads 0', loop_render_threads(0_c_int), FIG_OK, '') .and. ok
   id = 5_c_long_long
   ok = said(when//' texture_create', loop_texture_create(2_c_int, 2_c_int, 1_c_int, id), FIG_ERR_STATE, NOT_INIT) &
        .and. id == 0_c_long_long .and. ok
   ok = said(when//' texture_update', loop_texture_update(1_c_long_long, 2_c_int, 2_c_int, c_loc(rgba)), &
             FIG_ERR_STATE, NOT_INIT) .and. ok
   px = c_null_ptr
   ok = ok .and. loop_cpu_texture(1_c_long_long, w, h, ch, px, sm) == 0_c_int
   if (.not. ok) write(output_unit, '(A)') 'the frame loop''s entries '//when//' differ from the C++''s'
   endfunction loop_entries

   function frame_entries(when) result(ok)
   !< The title bar's and the notifications' entries (figure_hub_frame) without a session.
   character(len=*), intent(in) :: when          !< 'before init' or 'after shutdown'.
   logical                      :: ok            !< All as the C++'s.
   integer(c_int)               :: hit, found    !< The hit test, a part drawn.
   integer(c_int)               :: n, k, sh, mn  !< A count, a kind, shown, minimized.
   integer(c_int)               :: mx            !< Maximized.
   real(c_float)                :: rect(4)       !< A rectangle.
   real(c_float)                :: alpha         !< A notification's alpha.
   integer(int8), target        :: rgba(4, 2, 2) !< An icon's pixels.
   character(len=8)             :: buf           !< A notification's text.
   character(len=*), parameter  :: NO_WINDOW = 'set_icon: there is no window in no mode (before init)' !< Message.

   rgba = 0_int8
   ok = said(when//' set_icon_rgba', frame_set_icon_rgba(c_loc(rgba), 2_c_int, 2_c_int), FIG_ERR_STATE, NO_WINDOW)
   ok = said(when//' set_icon_glyph', frame_set_icon_glyph(ICON_PLAY), FIG_ERR_STATE, NO_WINDOW) .and. ok
   hit = 9_c_int
   ok = said(when//' frame_hit', frame_hit(10.0_c_float, 10.0_c_float, hit), FIG_OK, '') .and. hit == 0_c_int .and. ok
   found = 7_c_int
   ok = said(when//' frame_rect', frame_rect(0_c_int, rect, found), FIG_OK, '') .and. found == 0_c_int .and. ok
   ok = said(when//' frame_rect 9', frame_rect(9_c_int, rect, found), FIG_ERR_ARGUMENT, &
             'frame rectangle: unknown part') .and. ok
   ok = said(when//' frame_state', frame_state(mn, mx), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = said(when//' notify', notify('hi', 0_c_int, '', 1.0_c_double), FIG_ERR_STATE, &
             'notify: figure is not initialized') .and. ok
   n = 7_c_int
   ok = said(when//' notification_count', notification_count(n), FIG_OK, '') .and. n == 0_c_int .and. ok
   ok = said(when//' notification_get', notification_get(1_c_int, buf, n, k, sh), FIG_ERR_ARGUMENT, &
             'notification: no such index') .and. ok
   alpha = 1.0_c_float
   ok = said(when//' notification_alpha', notification_alpha(1_c_int, alpha), FIG_OK, '') .and. &
        alpha == 0.0_c_float .and. ok
   found = 7_c_int
   ok = said(when//' notification_rect', notification_rect(1_c_int, rect, found), FIG_OK, '') .and. &
        found == 0_c_int .and. ok
   if (.not. ok) write(output_unit, '(A)') 'the frame''s entries '//when//' differ from the C++''s'
   endfunction frame_entries

   function app_entries(when) result(ok)
   !< The public API's answers without a session: the title, the requests, a test's input.
   character(len=*), intent(in) :: when   !< 'before init' or 'after shutdown'.
   logical                      :: ok     !< All as the C++'s.
   integer(int32)               :: status !< Status.

   ok = app%title() == '' .and. .not. app%quit_requested()
   call app%set_title('T', status)
   ok = said(when//' app%set_title', int(status, c_int), FIG_ERR_STATE, NOT_INIT) .and. ok
   call test_quit(status)
   ok = said(when//' test_quit', int(status, c_int), FIG_ERR_STATE, NOT_INIT) .and. ok
   call test_system_theme('dark', status)
   ok = said(when//' test_system_theme', int(status, c_int), FIG_ERR_STATE, NOT_INIT) .and. ok
   ok = ok .and. abs(app%content_scale() - 1.0d0) < 1.0d-12
   if (.not. ok) write(output_unit, '(A)') 'the public API '//when//' differs from the C++''s'
   endfunction app_entries

   subroutine settle()
   !< Frames until test_run finds the interface idle (at most 60).

   do while (app%next_frame())
      if (.not. test_run(60_int32)) exit
   enddo
   endsubroutine settle

   function frames_drawn(asked) result(n)
   !< The frames test_run draws after a headless init, `asked` frames requested before it (none: 0).
   integer(int32), intent(in) :: asked !< Frames requested before init.
   integer(int32)             :: n     !< Frames drawn until idle.

   if (asked > 0_int32) call app%request_frames(asked)
   call app%init_headless(320_int32, 240_int32)
   n = 0_int32
   do while (app%next_frame())
      n = n + 1_int32
      if (.not. test_run(60_int32)) exit
   enddo
   call app%destroy()
   endfunction frames_drawn

   function token_kept() result(ok)
   !< The remote access token set before a headless init, read in the session.
   logical           :: ok  !< Kept.
   character(len=16) :: buf !< The token.
   integer(c_int)    :: n   !< Its length.

   call loop_set_remote_token('abc')
   call app%init_headless(320_int32, 240_int32)
   buf = ''
   n = loop_remote_token(buf)
   ok = n == 3_c_int .and. buf(1:3) == 'abc'
   call app%destroy()
   if (.not. ok) write(output_unit, '(A,I4,3A)') 'remote token: length ', n, ' "', trim(buf), '" (set "abc")'
   endfunction token_kept
endprogram figure_test_before_init
