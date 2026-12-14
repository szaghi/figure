!< figure_test_hub_loop_paths_lib, the script of figure_test_hub_loop_paths: sessions through the frame loop, logged.
module figure_test_hub_loop_paths_lib
!< figure_test_hub_loop_paths_lib, the script of figure_test_hub_loop_paths: sessions through the frame loop, logged.
!<
!< The Fortran path's frame loop (the seam figure_hub_loop: `loop_init_headless`, `loop_begin_frame`, ...). Every
!< answer is logged (`note`): statuses and messages, titles, quit flags, drops, the link opened, the pictures' state;
!< each frame's draw data are checked as the frame ends (`expect_drawdata`, label `f<frame> frame`; the log says
!< `drawn`). The recorded checks (`expect_log`, `expect_text_file`, `expect_image`) check a run's log line by line, a
!< text file (standard error) and a picture file (test_capture's and save_image's PNG, the capture's PPM and PGM). This
!< session uses neither FIGURE's title bar nor the notifications (decorations 'native', no notify).
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_double, c_f_pointer, c_float, c_int, c_loc, c_long_long, &
                                        c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : error_unit, int8, int32, int64, output_unit, real64
use figure, only : figure_last_error, ig_begin, ig_begin_disabled, ig_begin_main_menu_bar, ig_begin_menu, ig_button, &
                   ig_checkbox, ig_end, ig_end_disabled, ig_end_main_menu_bar, ig_end_menu, ig_image, ig_input_text,  &
                   ig_menu_item, ig_set_next_window, ig_slider, ig_text, ig_text_link_url, task_handle_object,        &
                   task_object, texture_object
use figure_app_layer, only : ap_attach
use figure_font_registry, only : font_attach
use figure_hub_leaves, only : hub_attach
use figure_hub_loop, only : f_app_wake => loop_app_wake, f_begin => loop_begin_frame, f_content_scale => loop_content_scale, &
   f_dropped => loop_dropped, f_dropped_path => loop_dropped_path, f_end => loop_end_frame, f_image_result => loop_image_result, &
   f_init => loop_init, f_init_headless => loop_init_headless, f_input_drop => loop_input_drop, f_input_key => loop_input_key, &
   f_input_mouse_button => loop_input_mouse_button, f_input_mouse_pos => loop_input_mouse_pos,                                 &
   f_input_next_frame => loop_input_next_frame, f_input_quit => loop_input_quit, f_input_text => loop_input_text,             &
   f_input_wheel => loop_input_wheel, f_item_click => loop_item_click, f_item_type => loop_item_type,                         &
   f_menu_click => loop_menu_click, f_opened_url => loop_opened_url, f_quit_requested => loop_quit_requested,                 &
   f_request_frames => loop_request_frames, f_save_image => loop_save_image, f_set_confirm_quit => loop_set_confirm_quit,     &
   f_set_lazy => loop_set_lazy, f_set_title => loop_set_title, f_shutdown => loop_shutdown, f_test_capture => loop_test_capture, &
   f_test_run => loop_test_run, f_texture_create => loop_texture_create, f_texture_destroy => loop_texture_destroy,           &
   f_texture_update => loop_texture_update, f_title => loop_title, f_frame_options => loop_frame_options
use figure_plot_hooks, only : plot_native_install
use figure_renderer, only : renderer_install
use figure_scope_record, only : sc_attach
use figure_style_engine, only : style_attach
use figure_core_render, only : core_render_frame
use figure_image_files, only : img_free, img_read
use figure_render, only : render_frame
use figure_test_expect, only : expect, expect_drawdata, expect_picture

implicit none
private
public :: impl, nlog, lg, line, note, set_run, remove_file, write_text, write_log
public :: session, capture_session, window_session, stderr_to, stderr_back
public :: expect_log, expect_text_file, expect_image

integer, parameter :: MAX_LINES = 20000 !< Log lines per run.
integer(c_int), parameter :: OK = 0_c_int !< FIG_OK.

type :: line
   !< A log line.
   character(len=:), allocatable :: s !< Text.
endtype line

type :: ui_t
   !< The interface's state.
   integer               :: go = 0                !< "Go" pressed.
   logical               :: check = .false.       !< The checkbox.
   character(len=:), allocatable :: name          !< The text field.
   real(real64)          :: value = 0.5_real64     !< The slider.
   integer               :: opened = 0            !< File/Open picked.
   integer               :: one = 0               !< File/Recent/One picked.
   logical               :: done = .false.        !< The task's work done (the capture's wait).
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

integer    :: impl = 2                  !< The loop running: 2, the Fortran path's (the logs' numbering).
integer    :: run = 1                   !< The log written.
integer    :: nlog(6) = 0               !< Lines per log.
type(line) :: lg(MAX_LINES, 6)          !< The logs.
integer(c_int) :: saved_err = -1_c_int  !< Standard error while redirected.
type(texture_object), save :: tex       !< The program's texture.
type(task_object),    save :: task      !< The capture's busy work.
integer,              save :: nfr = 0   !< The runs' frames.
type(render_frame),   save :: rf        !< A frame's draw data.

contains
   subroutine set_run(which, log)
   !< The next run, its log: the path's parts attached as `app%init*` attaches them.
   integer, intent(in) :: which !< 2 (the Fortran path's loop).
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

   ! ---- the basic session ----------------------------------------------------------------------------------------------
   subroutine session(tag)
   !< Init errors and init, the small state, textures, pictures, every input kind and key name, item clicks, typing,
   !< menu clicks with waits and failures, test_run's limits, drops, links, quit with and without confirmation.
   character(len=*), intent(in) :: tag  !< File names' tag.
   type(ui_t)                   :: s    !< The interface.
   integer(c_int)               :: st, running, more !< Status, flags.
   integer(c_long_long)         :: id   !< A texture.
   integer(int8), target        :: px(4, 8, 8) !< Its pixels.
   integer(int8), target        :: wrong(4, 2, 2) !< Pixels of another size.
   character(len=:), allocatable :: t   !< A title.
   integer                      :: i, k !< Counters.
   character(len=12), parameter :: NAMES(30) = [character(len=12) :: 'a', 'z', 'm', '0', '9', '5', 'f1', 'f12', 'f7', &
      'f13', 'f0', 'enter', 'tab', 'backspace', 'delete', 'escape', 'space', 'left', 'right', 'up', 'down', 'home', &
      'end', 'pageup', 'pagedown', 'ctrl', 'shift', 'alt', 'super', 'shortcut'] !< Key names.

   s%name = 'abc'
   ! before init
   st = x_input_mouse_pos(1.0_c_float, 2.0_c_float);  call said('mouse_pos before init', st)
   st = x_test_run(5_c_int, more);                    call said('test_run before init', st)
   st = x_frame_options(2_c_int, 0_c_int);            call said('frame_options 2', st)
   st = x_frame_options(0_c_int, 3_c_int);            call said('frame_options 0 3', st)
   st = x_frame_options(0_c_int, 1_c_int);            call said('frame_options 0 1', st)
   st = x_init_headless(0_c_int, 10_c_int);           call said('init 0x10', st)
   st = x_init_headless(400_c_int, 300_c_int);        call said('init', st)
   st = x_init_headless(400_c_int, 300_c_int);        call said('init again', st)
   st = x_frame_options(1_c_int, 2_c_int);            call said('frame_options after init', st)
   call x_title(t);                                   call note('title "'//t//'"')
   st = x_set_title('Doc 1');                         call said('set_title', st)
   call x_title(t);                                   call note('title "'//t//'"')
   call x_set_lazy(.false., 0.25_c_double)
   call note('content scale '//ftoa(real(x_content_scale(), real64)))
   ! textures
   do k = 1, 8
      do i = 1, 8
         px(:, i, k) = int([mod(i * 31, 256) - 128, mod(k * 47, 256) - 128, mod((i + k) * 13, 256) - 128, 127], int8)
      enddo
   enddo
   call tex%init(8_int32, 8_int32, stat=k);           call said('texture init', int(k, c_int))
   call tex%update(px, stat=k);                       call said('texture update', int(k, c_int))
   st = x_texture_create(0_c_int, 4_c_int, 0_c_int, id); call said('texture 0x4', st)
   call note('its id '//itoa(int(id, int64)))
   st = x_texture_create(2_c_int, 2_c_int, 1_c_int, id); call said('texture 2x2', st)
   call note('its id '//itoa(int(id, int64)))
   st = x_texture_update(id, 3_c_int, 2_c_int, c_null_ptr); call said('texture update 3x2', st)
   wrong = 1_int8
   st = x_texture_update(id, 2_c_int, 2_c_int, c_loc(wrong)); call said('texture update 2x2', st)
   call x_texture_destroy(id)
   st = x_texture_update(id, 2_c_int, 2_c_int, c_loc(wrong)); call said('texture update destroyed', st)
   call x_texture_destroy(999_c_long_long)
   ! frames
   st = x_end();                                      call said('end before begin', st)
   st = x_begin(running);                             call said('begin '//itoa(int(running, int64)), st)
   call ui(s)
   st = x_begin(running);                             call said('begin twice', st)
   st = x_test_capture('');                           call said('test_capture no name', st)
   st = x_test_capture(tag//'_capture.png');          call said('test_capture', st)
   st = x_save_image('', 0.0_c_double, 0.0_c_double, 1.0_c_double, 1.0_c_double); call said('save_image no name', st)
   st = x_save_image(tag//'_img.png', 5.0_c_double, 5.0_c_double, 5.0_c_double, 9.0_c_double)
   call said('save_image empty', st)
   st = x_save_image(tag//'_img.png', 10.5_c_double, 12.25_c_double, 210.7_c_double, 160.2_c_double)
   call said('save_image', st)
   call image_state(tag)
   call frame(s)
   call image_state(tag)
   call image_state(tag)
   st = x_test_capture(tag//'_capture2.png');         call said('test_capture 2', st)
   st = x_save_image(tag//'_out.png', 1000.0_c_double, 1000.0_c_double, 1100.0_c_double, 1100.0_c_double)
   call said('save_image outside', st)
   call frame(s)
   call image_state(tag)
   call settle(s, 30_c_int)
   ! every input kind and key name
   st = x_input_mouse_button(3_c_int, 1_c_int);       call said('mouse button 3', st)
   st = x_input_mouse_pos(100.0_c_float, 80.0_c_float); call said('mouse pos', st)
   st = x_input_mouse_button(1_c_int, 1_c_int);       call said('mouse button 1 down', st)
   st = x_input_mouse_button(1_c_int, 0_c_int);       call said('mouse button 1 up', st)
   st = x_input_mouse_button(2_c_int, 7_c_int);       call said('mouse button 2 down', st)
   st = x_input_mouse_button(2_c_int, 0_c_int);       call said('mouse button 2 up', st)
   st = x_input_wheel(0.0_c_float, -1.5_c_float);     call said('wheel', st)
   st = x_input_next_frame();                         call said('next frame', st)
   do k = 1, size(NAMES)
      st = x_input_key(trim(NAMES(k)), 1_c_int);      call said('key '//trim(NAMES(k)), st)
      st = x_input_key(trim(NAMES(k)), 0_c_int)
   enddo
   st = x_input_key('', 1_c_int);                     call said('key empty', st)
   st = x_input_key('Enter', 1_c_int);                call said('key Enter', st)
   st = x_input_text('typed '//achar(195)//achar(169)); call said('text', st)
   st = x_input_drop('', 1.0_c_float, 1.0_c_float);   call said('drop empty', st)
   st = x_input_drop('/tmp/one file.txt', 12.5_c_float, 30.0_c_float); call said('drop', st)
   st = x_input_drop('/tmp/two', 40.0_c_float, 50.0_c_float); call said('drop 2', st)
   call settle(s, 60_c_int)
   call frame(s)
   ! items
   st = x_item_click('Main/Go', 3_c_int);             call said('item_click button 3', st)
   st = x_item_click('Main/Nowhere', 0_c_int);        call said('item_click missing', st)
   st = x_item_click('Main/Off', 0_c_int);            call said('item_click disabled', st)
   st = x_item_click('Main//', 0_c_int);              call said('item_click malformed', st)
   st = x_item_type('Main/Go', 'x');                  call said('item_type button', st)
   st = x_item_type('Main/Nowhere', 'x');             call said('item_type missing', st)
   st = x_item_click('Main/Go', 0_c_int);             call said('item_click Go', st)
   call settle(s, 60_c_int)
   st = x_item_click('Main/Check', 1_c_int);          call said('item_click Check right', st)
   st = x_item_click('Main/Check', 0_c_int);          call said('item_click Check', st)
   call settle(s, 60_c_int)
   st = x_item_type('Main/Name', 'hello world');      call said('item_type Name', st)
   call settle(s, 60_c_int)
   st = x_item_type('Main/Value', '0.25');            call said('item_type Value', st)
   call settle(s, 60_c_int)
   st = x_item_click('Main/docs', 0_c_int);           call said('item_click link', st)
   call settle(s, 60_c_int)
   call note('opened url "'//opened()//'"')
   ! menus: waiting levels, failures
   st = x_menu_click('Main');                         call said('menu_click window', st)
   st = x_menu_click('File//x');                      call said('menu_click malformed', st)
   st = x_menu_click('Nothing/At all');               call said('menu_click missing', st)
   st = x_menu_click('File/Open');                    call said('menu_click File/Open', st)
   call settle(s, 60_c_int)
   st = x_menu_click('File/Recent/One');              call said('menu_click File/Recent/One', st)
   call settle(s, 60_c_int)
   st = x_menu_click('File/Recent/Nothing');          call said('menu_click File/Recent/Nothing', st)
   call settle(s, 60_c_int)
   st = x_menu_click('File');                         call said('menu_click File', st)
   call settle(s, 60_c_int)
   st = x_menu_click('File/Locked');                  call said('menu_click File/Locked', st)
   call settle(s, 60_c_int)
   ! test_run's limits
   st = x_test_run(0_c_int, more);                    call said('test_run 0', st)
   call x_request_frames(50_c_int)
   call settle(s, 3_c_int)
   call settle(s, 60_c_int)
   st = x_input_mouse_pos(5.0_c_float, 5.0_c_float)
   do k = 1, 10
      st = x_input_next_frame()
   enddo
   call settle(s, 2_c_int)
   call settle(s, 60_c_int)
   call x_app_wake()
   call settle(s, 60_c_int)
   ! quit: confirmed, then not
   call x_set_confirm_quit(.true.)
   st = x_input_quit();                               call said('input_quit confirm', st)
   call note('quit requested '//merge('T', 'F', x_quit_requested()))
   call note('quit requested '//merge('T', 'F', x_quit_requested()))
   call settle(s, 60_c_int)
   call x_set_confirm_quit(.false.)
   st = x_input_quit();                               call said('input_quit', st)
   st = x_end();                                      call said('end', st)
   st = x_begin(running);                             call said('begin '//itoa(int(running, int64)), st)
   st = x_end();                                      call said('end after the loop ended', st)
   call tex%destroy()
   call x_shutdown()
   call x_title(t);                                   call note('title after shutdown "'//t//'"')
   st = x_input_mouse_pos(1.0_c_float, 2.0_c_float);  call said('mouse_pos after shutdown', st)
   call x_shutdown()
   endsubroutine session

   ! ---- the capture session -------------------------------------------------------------------------------------------
   subroutine capture_session(prefix, script)
   !< A capture (FIGURE_CAPTURE*: the frame time, the frames skipped and written, the atlas, the input script with every
   !< event, comments, malformed lines, a line longer than fgets' buffer, a wait while a task is busy); the frames until
   !< the script's close ends the loop.
   character(len=*), intent(in) :: prefix !< FIGURE_CAPTURE.
   character(len=*), intent(in) :: script !< FIGURE_CAPTURE_INPUT.
   type(ui_t)                   :: s      !< The interface.
   integer(c_int)               :: st, running !< Status, flag.
   integer                      :: f      !< Frame.
   integer(int32)               :: k      !< Status.
   class(*), allocatable        :: data   !< The task's result.

   s%name = 'abc'
   call setenv('FIGURE_CAPTURE', prefix)
   call setenv('FIGURE_CAPTURE_FPS', '25')
   call setenv('FIGURE_CAPTURE_FROM', '1')
   call setenv('FIGURE_CAPTURE_FRAMES', '40')
   call setenv('FIGURE_CAPTURE_ATLAS', '0')
   call setenv('FIGURE_CAPTURE_INPUT', script)
   st = x_init_headless(320_c_int, 240_c_int);        call said('capture init', st)
   call unsetenv_all()
   call task%start(sleeper, 250_int32, k);            call said('task start', int(k, c_int))
   f = 0
   do
      st = x_begin(running)
      call note('capture begin '//itoa(int(f, int64))//' '//itoa(int(running, int64))//' '//said_text(st))
      if (st /= OK .or. running == 0_c_int) exit
      s%done = task%done()
      call ui(s)
      st = x_end()
      call note('capture end '//said_text(st)//' '//draw_hash())
      f = f + 1
      if (f > 200) exit
   enddo
   call note('capture frames '//itoa(int(f, int64)))
   if (task%done()) call task%result(data, k)
   call x_shutdown()
   endsubroutine capture_session

   subroutine window_session(prefix)
   !< A window's program captured headless (FIGURE_CAPTURE_HEADLESS): the window's size checked first, the title kept,
   !< the frames until FIGURE_CAPTURE_FRAMES are written.
   character(len=*), intent(in)  :: prefix !< FIGURE_CAPTURE.
   type(ui_t)                    :: s      !< The interface.
   integer(c_int)                :: st, running !< Status, flag.
   integer                       :: f      !< Frame.
   character(len=:), allocatable :: t      !< The title.

   s%name = 'win'
   call setenv('FIGURE_CAPTURE', prefix)
   call setenv('FIGURE_CAPTURE_HEADLESS', '1')
   call setenv('FIGURE_CAPTURE_FRAMES', '2')
   st = x_init('Window title', 0_c_int, 0_c_int, 1_c_int); call said('window init 0x0', st)
   st = x_init('Window title', 300_c_int, 200_c_int, 1_c_int); call said('window init', st)
   call x_title(t)
   call note('window title "'//t//'"')
   f = 0
   do
      st = x_begin(running)
      call note('window begin '//itoa(int(running, int64))//' '//said_text(st))
      if (st /= OK .or. running == 0_c_int) exit
      call ui(s)
      st = x_end()
      call note('window end '//said_text(st)//' '//draw_hash())
      f = f + 1
      if (f > 20) exit
   enddo
   call x_shutdown()
   call unsetenv_all()
   endsubroutine window_session

   subroutine sleeper(h, data)
   !< The busy work a capture's wait waits for: a sleep.
   type(task_handle_object), intent(inout) :: h    !< Handle.
   class(*),                 intent(inout) :: data !< Milliseconds.

   select type (data)
   type is (integer(int32))
      call SDL_Delay(int(data, c_int))
   endselect
   endsubroutine sleeper

   ! ---- the interface, the frames ------------------------------------------------------------------------------------
   subroutine ui(s)
   !< One frame of the interface: a main menu bar (File: Open, Recent: One, Locked disabled), a window with a text, a
   !< button, a disabled button, a checkbox, a text field, a slider, a link, the program's texture, the drops.
   type(ui_t), intent(inout)     :: s    !< State.
   logical                       :: b    !< A change.
   integer(c_int)                :: n, st !< Drops, status.
   real(c_float)                 :: x, y !< Where.
   integer(c_int)                :: k, m !< Drop, length.
   character(len=256)            :: buf  !< A dropped path.

   if (ig_begin_main_menu_bar()) then
      if (ig_begin_menu('File')) then
         if (ig_menu_item('Open')) s%opened = s%opened + 1
         if (ig_begin_menu('Recent')) then
            if (ig_menu_item('One')) s%one = s%one + 1
            call ig_end_menu()
         endif
         if (ig_menu_item('Locked', enabled=.false.)) s%opened = -1
         call ig_end_menu()
      endif
      call ig_end_main_menu_bar()
   endif
   call ig_set_next_window(10.0_real64, 30.0_real64, 280.0_real64, 250.0_real64, always=.true.)
   if (ig_begin('Main')) then
      call ig_text('go '//itoa(int(s%go, int64))//' open '//itoa(int(s%opened, int64))//' one '// &
                   itoa(int(s%one, int64))//merge(' done', ' busy', s%done))
      if (ig_button('Go')) s%go = s%go + 1
      call ig_begin_disabled(.true.)
      if (ig_button('Off')) s%go = -100
      call ig_end_disabled()
      b = ig_checkbox('Check', s%check)
      b = ig_input_text('Name', s%name)
      b = ig_slider('Value', s%value, 0.0_real64, 1.0_real64)
      call ig_text_link_url('docs', 'https://example.org/figure')
      if (tex%width() > 0) call ig_image(tex, 32.0_real64, 24.0_real64)
      st = x_dropped(n, x, y)
      if (n > 0_c_int) then
         call note('dropped '//itoa(int(n, int64))//' at '//ftoa(real(x, real64))//' '//ftoa(real(y, real64)))
         do k = 1_c_int, n
            buf = ''
            m = x_dropped_path(k, buf)
            call note('  '//buf(1:min(m, len(buf, c_int))))
            call ig_text(buf(1:min(m, len(buf, c_int))))
         enddo
      endif
   endif
   call ig_end()
   endsubroutine ui

   subroutine frame(s)
   !< The frame ended (its draw data logged), the next begun and drawn.
   type(ui_t), intent(inout) :: s           !< State.
   integer(c_int)            :: st, running !< Status, flag.

   st = x_end()
   call note('end '//said_text(st)//' '//draw_hash())
   st = x_begin(running)
   call note('begin '//itoa(int(running, int64))//' '//said_text(st))
   call ui(s)
   call note('ui go '//itoa(int(s%go, int64))//' check '//merge('T', 'F', s%check)//' name "'//s%name//'" value '// &
             ftoa(s%value)//' open '//itoa(int(s%opened, int64))//' one '//itoa(int(s%one, int64)))
   endsubroutine frame

   subroutine settle(s, max_frames)
   !< Frames while test_run asks for more (each logged), then its answer.
   type(ui_t),     intent(inout) :: s          !< State.
   integer(c_int), intent(in)    :: max_frames !< test_run's limit.
   integer(c_int)                :: st, more   !< Status, flag.
   integer                       :: k          !< Frame.

   do k = 1, 500
      st = x_test_run(max_frames, more)
      if (st /= OK) then
         call said('test_run', st)
         exit
      endif
      if (more == 0_c_int) exit
      call frame(s)
   enddo
   call note('settled after '//itoa(int(k, int64)))
   endsubroutine settle

   subroutine image_state(tag)
   !< save_image's outcome logged (the path without the run's tag).
   character(len=*), intent(in) :: tag   !< The run's tag, the paths' start.
   character(len=512)           :: buf   !< Path.
   integer(c_int)               :: st, state, n !< Status, state, length.
   integer                      :: m     !< The path's length.

   buf = ''
   st = x_image_result(buf, state, n)
   m = max(0, min(int(n), 512))
   if (m >= len(tag)) then
      if (buf(1:len(tag)) == tag) then
         buf = '<tag>'//buf(len(tag) + 1:m)
         m = m - len(tag) + 5
      endif
   endif
   call said('image_result state '//itoa(int(state, int64))//' "'//buf(1:m)//'"', st)
   endsubroutine image_state

   function opened() result(url)
   !< The last link opened.
   character(len=:), allocatable :: url   !< URL.
   character(len=0)              :: probe !< A length alone.
   integer(c_long_long)          :: n     !< Its length.

   n = x_opened_url(probe)
   allocate(character(len=n) :: url)
   if (n > 0_c_long_long) n = x_opened_url(url)
   endfunction opened

   function draw_hash() result(h)
   !< The frame's draw data checked (`expect_drawdata`, label `f<frame> frame`); `drawn` for the log.
   character(len=:), allocatable :: h !< Text.

   nfr = nfr + 1
   call core_render_frame(rf)
   call expect_drawdata('f'//itoa(int(nfr, int64))//' frame', rf)
   h = 'drawn'
   endfunction draw_hash

   ! ---- the loop ---------------------------------------------------------------------------------------------------
   function x_frame_options(d, b) result(st)
   integer(c_int), intent(in) :: d, b !< Options.
   integer(c_int)             :: st   !< Status.
   st = f_frame_options(d, b)
   endfunction x_frame_options

   function x_init(title, w, h, vsync) result(st)
   character(len=*), intent(in) :: title !< Title.
   integer(c_int),   intent(in) :: w, h, vsync !< Size, vsync.
   integer(c_int)               :: st    !< Status.
   st = f_init(title, w, h, vsync)
   endfunction x_init

   function x_init_headless(w, h) result(st)
   integer(c_int), intent(in) :: w, h !< Size.
   integer(c_int)             :: st   !< Status.
   st = f_init_headless(w, h)
   endfunction x_init_headless

   function x_begin(running) result(st)
   integer(c_int), intent(out) :: running !< Running.
   integer(c_int)              :: st      !< Status.
   running = 0_c_int
   st = f_begin(running)
   endfunction x_begin

   function x_end() result(st)
   integer(c_int) :: st !< Status.
   st = f_end()
   endfunction x_end

   subroutine x_shutdown()
   call f_shutdown()
   endsubroutine x_shutdown

   subroutine x_set_lazy(on, w)
   logical,        intent(in) :: on !< Lazy.
   real(c_double), intent(in) :: w  !< Wait.
   call f_set_lazy(on, w)
   endsubroutine x_set_lazy

   subroutine x_set_confirm_quit(on)
   logical, intent(in) :: on !< Confirm.
   call f_set_confirm_quit(on)
   endsubroutine x_set_confirm_quit

   function x_quit_requested() result(q)
   logical :: q !< Requested.
   q = f_quit_requested()
   endfunction x_quit_requested

   function x_set_title(t) result(st)
   character(len=*), intent(in) :: t  !< Title.
   integer(c_int)               :: st !< Status.
   st = f_set_title(t)
   endfunction x_set_title

   subroutine x_title(t)
   character(len=:), allocatable, intent(out) :: t !< Title.
   call f_title(t)
   endsubroutine x_title

   function x_input_quit() result(st)
   integer(c_int) :: st !< Status.
   st = f_input_quit()
   endfunction x_input_quit

   subroutine x_request_frames(n)
   integer(c_int), intent(in) :: n !< Frames.
   call f_request_frames(n)
   endsubroutine x_request_frames

   subroutine x_app_wake()
   call f_app_wake()
   endsubroutine x_app_wake

   function x_content_scale() result(c)
   real(c_double) :: c !< Scale.
   c = f_content_scale()
   endfunction x_content_scale

   function x_save_image(path, x0, y0, x1, y1) result(st)
   character(len=*), intent(in) :: path !< File.
   real(c_double),   intent(in) :: x0, y0, x1, y1 !< Rectangle.
   integer(c_int)               :: st   !< Status.
   st = f_save_image(path, x0, y0, x1, y1)
   endfunction x_save_image

   function x_image_result(buf, state, n) result(st)
   character(len=*), intent(inout) :: buf      !< Path.
   integer(c_int),   intent(out)   :: state, n !< State, length.
   integer(c_int)                  :: st       !< Status.
   st = f_image_result(buf, state, n)
   endfunction x_image_result

   function x_test_capture(path) result(st)
   character(len=*), intent(in) :: path !< File.
   integer(c_int)               :: st   !< Status.
   st = f_test_capture(path)
   endfunction x_test_capture

   function x_texture_create(w, h, smooth, id) result(st)
   integer(c_int),       intent(in)  :: w, h, smooth !< Size, filter.
   integer(c_long_long), intent(out) :: id           !< Id.
   integer(c_int)                    :: st           !< Status.
   st = f_texture_create(w, h, smooth, id)
   endfunction x_texture_create

   function x_texture_update(id, w, h, rgba) result(st)
   integer(c_long_long), intent(in) :: id   !< Id.
   integer(c_int),       intent(in) :: w, h !< Size.
   type(c_ptr),          intent(in) :: rgba !< Pixels.
   integer(c_int)                   :: st   !< Status.
   st = f_texture_update(id, w, h, rgba)
   endfunction x_texture_update

   subroutine x_texture_destroy(id)
   integer(c_long_long), intent(in) :: id !< Id.
   call f_texture_destroy(id)
   endsubroutine x_texture_destroy

   function x_dropped(n, x, y) result(st)
   integer(c_int), intent(out) :: n    !< Paths.
   real(c_float),  intent(out) :: x, y !< Where.
   integer(c_int)              :: st   !< Status.
   st = f_dropped(n, x, y)
   endfunction x_dropped

   function x_dropped_path(k, buf) result(n)
   integer(c_int),   intent(in)    :: k   !< Path.
   character(len=*), intent(inout) :: buf !< Buffer.
   integer(c_int)                  :: n   !< Length.
   n = f_dropped_path(k, buf)
   endfunction x_dropped_path

   function x_input_next_frame() result(st)
   integer(c_int) :: st !< Status.
   st = f_input_next_frame()
   endfunction x_input_next_frame

   function x_input_mouse_pos(x, y) result(st)
   real(c_float), intent(in) :: x, y !< Position.
   integer(c_int)            :: st   !< Status.
   st = f_input_mouse_pos(x, y)
   endfunction x_input_mouse_pos

   function x_input_mouse_button(b, d) result(st)
   integer(c_int), intent(in) :: b, d !< Button, down.
   integer(c_int)             :: st   !< Status.
   st = f_input_mouse_button(b, d)
   endfunction x_input_mouse_button

   function x_input_wheel(dx, dy) result(st)
   real(c_float), intent(in) :: dx, dy !< Wheel.
   integer(c_int)            :: st     !< Status.
   st = f_input_wheel(dx, dy)
   endfunction x_input_wheel

   function x_input_key(name, d) result(st)
   character(len=*), intent(in) :: name !< Key.
   integer(c_int),   intent(in) :: d    !< Down.
   integer(c_int)               :: st   !< Status.
   st = f_input_key(name, d)
   endfunction x_input_key

   function x_input_text(t) result(st)
   character(len=*), intent(in) :: t  !< Text.
   integer(c_int)               :: st !< Status.
   st = f_input_text(t)
   endfunction x_input_text

   function x_input_drop(p, x, y) result(st)
   character(len=*), intent(in) :: p    !< Path.
   real(c_float),    intent(in) :: x, y !< Where.
   integer(c_int)               :: st   !< Status.
   st = f_input_drop(p, x, y)
   endfunction x_input_drop

   function x_item_click(p, b) result(st)
   character(len=*), intent(in) :: p  !< Path.
   integer(c_int),   intent(in) :: b  !< Button.
   integer(c_int)               :: st !< Status.
   st = f_item_click(p, b)
   endfunction x_item_click

   function x_item_type(p, t) result(st)
   character(len=*), intent(in) :: p, t !< Path, text.
   integer(c_int)               :: st   !< Status.
   st = f_item_type(p, t)
   endfunction x_item_type

   function x_menu_click(p) result(st)
   character(len=*), intent(in) :: p  !< Path.
   integer(c_int)               :: st !< Status.
   st = f_menu_click(p)
   endfunction x_menu_click

   function x_test_run(m, more) result(st)
   integer(c_int), intent(in)  :: m    !< Limit.
   integer(c_int), intent(out) :: more !< More.
   integer(c_int)              :: st   !< Status.
   st = f_test_run(m, more)
   endfunction x_test_run

   function x_opened_url(buf) result(n)
   character(len=*), intent(inout) :: buf !< Buffer.
   integer(c_long_long)            :: n   !< Length.
   n = f_opened_url(buf)
   endfunction x_opened_url

   ! ---- the recorded checks ------------------------------------------------------------------------------------------
   subroutine expect_log(log, label)
   !< A run's log checked line by line (a frame's draw data, checked apart, as `drawn`).
   integer,          intent(in) :: log   !< Log.
   character(len=*), intent(in) :: label !< Label.
   integer                      :: i, n  !< Line, lines checked.

   n = 0
   do i = 1, nlog(log)
      if (index(lg(i, log)%s, 'hook ') == 1 .or. index(lg(i, log)%s, 'render threads ') == 1) cycle
      call expect(label, drawn_masked(lg(i, log)%s))
      n = n + 1
   enddo
   call expect(label//' lines', n)
   endsubroutine expect_log

   function drawn_masked(text) result(m)
   !< `text` with a frame's draw data hash ("<n> lists, ... commands, hash <16 digits>") as `drawn`.
   character(len=*), intent(in)  :: text !< Text.
   character(len=:), allocatable :: m    !< Masked.
   integer                       :: i, j !< Positions.

   m = text
   i = index(text, ' lists, ')
   j = index(text, ' commands, hash ')
   if (i == 0 .or. j == 0) return
   do while (i > 1)
      if (index('-0123456789', text(i - 1:i - 1)) == 0) exit
      i = i - 1
   enddo
   m = text(1:i - 1)//'drawn'//text(min(j + 32, len(text) + 1):)
   endfunction drawn_masked

   subroutine expect_text_file(path, label)
   !< A text file checked: its size and each line (`label`, carriage returns dropped).
   character(len=*), intent(in)  :: path  !< File.
   character(len=*), intent(in)  :: label !< Label.
   integer(int8), allocatable    :: x(:)  !< Contents.
   character(len=:), allocatable :: t     !< Its text.
   integer                       :: i, b, n !< Byte, a line's first byte, text length.

   x = read_bytes(path)
   allocate(character(len=size(x)) :: t)
   n = 0
   do i = 1, size(x)
      if (x(i) == 13_int8) cycle
      n = n + 1
      t(n:n) = achar(iand(int(x(i)), 255))
   enddo
   call expect(label//' bytes', n)
   b = 1
   do i = 1, n
      if (t(i:i) == achar(10)) then
         call expect(label, t(b:i - 1))
         b = i + 1
      endif
   enddo
   if (b <= n) call expect(label, t(b:n))
   endsubroutine expect_text_file

   subroutine expect_image(path, label)
   !< A picture file checked (PNG, or the capture's binary PPM and PGM): its pixels (`expect_picture`).
   character(len=*), intent(in)       :: path  !< File.
   character(len=*), intent(in)       :: label !< Label.
   type(c_ptr)                        :: px    !< Decoded PNG.
   integer(c_int)                     :: w, h, st !< Size, status.
   integer(int8), pointer, contiguous :: p(:)  !< Its pixels.
   integer(int8), allocatable         :: x(:)  !< A PPM's or PGM's bytes.
   integer                            :: k, v(3), ch, i !< Position, header numbers, channels, number.

   if (index(path, '.png') > 0) then
      st = img_read(path, px, w, h)
      call expect(label//' read', int(st))
      if (st /= 0_c_int) return
      call c_f_pointer(px, p, [4 * w * h])
      call expect(label//' size', [int(w, int32), int(h, int32)])
      call expect_picture(label, p, int(w, int32), int(h, int32), channels=4_int32)
      call img_free(px)
      return
   endif
   x = read_bytes(path)
   call expect(label//' bytes', size(x))
   if (size(x) < 3) return
   ch = merge(3, 1, achar(x(2)) == '6')
   k = 3
   do i = 1, 3 ! width, height, maximum: decimal numbers after white space
      do while (k <= size(x))
         if (index(' '//achar(9)//achar(10)//achar(13), achar(x(k))) == 0) exit
         k = k + 1
      enddo
      v(i) = 0
      do while (k <= size(x))
         if (index('0123456789', achar(x(k))) == 0) exit
         v(i) = 10 * v(i) + (iachar(achar(x(k))) - 48)
         k = k + 1
      enddo
   enddo
   k = k + 1 ! the one white space after the maximum
   call expect(label//' size', [int(v(1), int32), int(v(2), int32)])
   if (size(x) - k + 1 < ch * v(1) * v(2)) return
   call expect_picture(label, x(k:k + ch * v(1) * v(2) - 1), int(v(1), int32), int(v(2), int32), &
                       channels=int(ch, int32))
   endsubroutine expect_image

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
   !< An environment variable set (C's environment, as the loops read it).
   character(len=*), intent(in) :: name, value !< Name, value.
   logical(c_bool)              :: ok          !< Set.

   ok = SDL_setenv_unsafe(name//c_null_char, value//c_null_char, 1_c_int)
   endsubroutine setenv

   subroutine unsetenv_all()
   !< The capture's variables removed.
   logical(c_bool) :: ok !< Removed.

   ok = SDL_unsetenv_unsafe('FIGURE_CAPTURE'//c_null_char)
   ok = SDL_unsetenv_unsafe('FIGURE_CAPTURE_FPS'//c_null_char)
   ok = SDL_unsetenv_unsafe('FIGURE_CAPTURE_FROM'//c_null_char)
   ok = SDL_unsetenv_unsafe('FIGURE_CAPTURE_FRAMES'//c_null_char)
   ok = SDL_unsetenv_unsafe('FIGURE_CAPTURE_ATLAS'//c_null_char)
   ok = SDL_unsetenv_unsafe('FIGURE_CAPTURE_INPUT'//c_null_char)
   ok = SDL_unsetenv_unsafe('FIGURE_CAPTURE_HEADLESS'//c_null_char)
   endsubroutine unsetenv_all

   pure function itoa(n) result(s)
   !< An integer as text.
   integer(int64), intent(in)    :: n   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=24)             :: buf !< Digits.

   write(buf, '(I0)') n
   s = trim(buf)
   endfunction itoa

   pure function ftoa(x) result(s)
   !< A real as text, every bit shown (its hexadecimal bits after a rounded value).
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
endmodule figure_test_hub_loop_paths_lib

program figure_test_hub_loop_paths
!< The headless frame loop (figure_hub_loop) against the values recorded from it (szaghi/figure#15 G3 H4, P27 K12).
!<
!< Once a side-by-side test: the same sessions through native/figure_native.cpp's loop and through the Fortran path's
!< figure_hub_loop, their logs, files and standard error compared line by line and byte by byte. The C++ loop goes with
!< the C++ hub (P27), so the values are recorded from the Fortran loop where it equalled the C++ one
!< (figure_test_expect, src/tests/data/sbs) and the test replays them:
!<
!< - the basic session (init errors and init, the small state, textures, pictures, every input kind and key name,
!<   item clicks, typing, menu clicks with waits and failures, test_run's limits, drops, links, quit with and without
!<   confirmation): its log (`session`), its standard error, test_capture's and save_image's pictures;
!< - a capture (FIGURE_CAPTURE*: an input script with every event, comments, malformed lines, a line longer than
!<   fgets' buffer, a wait while a task is busy): its log (`capture`), its standard error (the script's malformed
!<   lines), every frame written (more than 5) and the atlas;
!< - a window's program captured headless (FIGURE_CAPTURE_HEADLESS): its log (`window`) and its two frames.
!<
!< Every frame's draw data are checked too (`f<frame> frame`). The C++ hub's test hooks (`fig_set_frame_hook`,
!< `fig_render_threads`) went with it: their log lines are not part of the recording.
use, intrinsic :: iso_fortran_env, only : output_unit
use figure_test_hub_loop_paths_lib
use figure_test_expect, only : expect, expect_done

implicit none
character(len=*), parameter :: SCRIPT = 'figure_test_hub_loop_script.txt' !< The capture's input script.
character(len=:), allocatable :: long                                    !< A line longer than fgets' buffer.
integer :: k, nf                                                         !< Counters.
character(len=5) :: num                                                  !< A frame's number.

! the basic session: its log, its standard error, its pictures
call set_run(2, 2)
call stderr_to('hubloop_err_2.txt')
call session('hubloop_2')
call stderr_back()
call expect_log(2, 'session')
call expect_text_file('hubloop_err_2.txt', 'session stderr')
call expect_image('hubloop_2_capture.png', 'session capture')
call expect_image('hubloop_2_capture2.png', 'session capture 2')
call expect_image('hubloop_2_img.png', 'session save_image')

! the capture: its log, its standard error (the script's malformed lines), its files
allocate(character(len=1100) :: long)
long = repeat('x', 1100)
call write_text(SCRIPT, '# a comment'//new_line('a')// &
   '   # an indented comment'//new_line('a')// &
   achar(9)//'# not a comment: a tab before it'//new_line('a')// &
   '0 move 50 60 3'//new_line('a')// &
   '1 down'//new_line('a')// &
   '2 up left'//new_line('a')// &
   '2 key a'//new_line('a')// &
   '2 key shortcut down'//new_line('a')// &
   '3 key shortcut up'//new_line('a')// &
   '3 key-nope'//new_line('a')// &
   '3 text hello world'//new_line('a')// &
   '3 wheel 0 -1'//new_line('a')// &
   '4 drop 10 20 /tmp/some path.txt'//new_line('a')// &
   '4 wait'//new_line('a')// &
   '5 move 100 70'//new_line('a')// &
   'x move 1 2'//new_line('a')// &
   '5 bogus'//new_line('a')// &
   '5 key nokey'//new_line('a')// &
   '5 wheel 1'//new_line('a')// &
   '5 drop 1 2'//new_line('a')// &
   '5 drop 1 2   '//new_line('a')// &
   '5 move 1'//new_line('a')// &
   '5'//new_line('a')// &
   '  '//achar(9)//'  '//new_line('a')// &
   '6 text '//long//new_line('a')// &
   '7 down right'//achar(13)//new_line('a')// &
   '7 up middle'//new_line('a')// &
   '7 move 20 20 0'//new_line('a')// &
   '8 key f5'//new_line('a')// &
   '6 move 30 30 2'//new_line('a')// &
   '9 move 25.5e0 4e1 1 extra'//new_line('a')// &
   '20 close'//new_line('a')// &
   '12 wait'//new_line('a'))
call set_run(2, 4)
call stderr_to('hubloop_err_4.txt')
call capture_session('hubloop_cap_2_', SCRIPT)
call stderr_back()
nf = 0
do k = 0, 99
   write(num, '(I5.5)') k
   if (.not. exists('hubloop_cap_2_'//num//'.ppm')) exit
   nf = nf + 1
enddo
write(output_unit, '(A,I0)') 'capture frames: ', nf
call expect_log(4, 'capture')
call expect_text_file('hubloop_err_4.txt', 'capture stderr')
do k = 0, nf - 1
   write(num, '(I5.5)') k
   call expect_image('hubloop_cap_2_'//num//'.ppm', 'capture frame')
enddo
call expect('capture frames', nf)
call expect_image('hubloop_cap_2_00000-atlas0.pgm', 'capture atlas')

! a window's program captured headless
call set_run(2, 6)
call window_session('hubloop_win_2_')
call expect_log(6, 'window')
call expect_image('hubloop_win_2_00000.ppm', 'window frame')
call expect_image('hubloop_win_2_00001.ppm', 'window frame')

call get_environment_variable('FIGURE_TEST_KEEP', status=k)
if (k /= 0) then ! FIGURE_TEST_KEEP not set: the files removed
   call clean()
else
   do k = 1, 6, 2
      write(num, '(I1)') k + 1
      call write_log(k + 1, 'hubloop_log_'//trim(num)//'.txt')
   enddo
endif
if (nf <= 5) write(output_unit, '(A)') 'figure_test_hub_loop_paths: the capture wrote 5 frames or fewer'
call expect_done()
if (nf <= 5) error stop 1
write(output_unit, '(A)') 'figure_test_hub_loop_paths: all checks passed'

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
   do r = 1, 6
      write(num, '(I1)') r
      call remove_file('hubloop_log_'//trim(num)//'.txt')
   enddo
   do r = 1, 4
      write(num, '(I1)') r
      call remove_file('hubloop_err_'//trim(num)//'.txt')
   enddo
   do r = 1, 2
      write(num, '(I1)') r
      call remove_file('hubloop_'//trim(num)//'_capture.png')
      call remove_file('hubloop_'//trim(num)//'_capture2.png')
      call remove_file('hubloop_'//trim(num)//'_img.png')
      call remove_file('hubloop_'//trim(num)//'_out.png')
      call remove_file('hubloop_cap_'//trim(num)//'_00000-atlas0.pgm')
      call remove_file('hubloop_cap_'//trim(num)//'_00000-atlas1.pgm')
      do j = 0, 99
         call remove_file('hubloop_cap_'//trim(num)//'_'//five(j)//'.ppm')
         call remove_file('hubloop_win_'//trim(num)//'_'//five(j)//'.ppm')
      enddo
   enddo
   endsubroutine clean

   function five(j) result(s)
   !< A number on five digits.
   integer, intent(in) :: j !< Number.
   character(len=5)    :: s !< Digits.

   write(s, '(I5.5)') j
   endfunction five
endprogram figure_test_hub_loop_paths
