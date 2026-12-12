!< figure_test_hub_state_paths_work, the threads of figure_test_hub_state_paths: wake-ups, requests, quits and frame
!< requests sent from another thread than the loop's.
module figure_test_hub_state_paths_work
!< figure_test_hub_state_paths_work, the threads of figure_test_hub_state_paths: wake-ups, requests, quits and frame
!< requests sent from another thread than the loop's.
!<
!< A job names what its thread does through figure_hub_state; whichever arm answers (the hub's C entries while the
!< C++ loop runs, the module's own state while the test runs it as the Fortran loop's) is the main program's choice.
use, intrinsic :: iso_c_binding, only : c_f_pointer, c_float, c_int, c_ptr
use figure_hub_state, only : hub_app_wake, hub_frames_at_least, hub_quit, hub_request_frames, hub_wake

implicit none
private
public :: job_t, job_main, JOB_WAKE_TWICE, JOB_REQUEST, JOB_APP_WAKE, JOB_RAISE, JOB_QUIT
public :: count_wake, wakes, listen, heard

integer(c_int), parameter :: JOB_WAKE_TWICE = 1_c_int !< Two wake-ups (`fig_wake`).
integer(c_int), parameter :: JOB_REQUEST    = 2_c_int !< `fig_request_frames(2)`.
integer(c_int), parameter :: JOB_APP_WAKE   = 3_c_int !< `fig_app_wake`.
integer(c_int), parameter :: JOB_RAISE      = 4_c_int !< `frames_at_least(1)`, ..., `frames_at_least(value)`.
integer(c_int), parameter :: JOB_QUIT       = 5_c_int !< `fig_quit`.

type, bind(C) :: job_t
   !< A thread's job.
   integer(c_int) :: what = 0_c_int  !< JOB_*.
   integer(c_int) :: value = 0_c_int !< Its argument.
endtype job_t

integer,       save :: wakes = 0              !< `count_wake`'s calls (the loop's thread only).
real(c_float), save :: heard(3) = -1.0_c_float !< The last background `listen` was told.

contains
   recursive subroutine count_wake()
   !< A waker (figure_hub_state's `hub_waker_fn`): its calls counted.

   wakes = wakes + 1
   endsubroutine count_wake

   recursive subroutine listen(clear)
   !< A style listener (figure_hub_state's `hub_style_listener_fn`): the background kept.
   real(c_float), intent(in) :: clear(3) !< The window's background.

   heard = clear
   endsubroutine listen

   recursive function job_main(arg) result(r) bind(C, name='figure_test_hub_state_paths_job_main')
   !< The thread (SDL_ThreadFunction): the job's calls.
   type(c_ptr), value   :: arg !< The job.
   integer(c_int)       :: r   !< 0.
   type(job_t), pointer :: j   !< Job.
   integer(c_int)       :: v   !< A request.

   call c_f_pointer(arg, j)
   select case (j%what)
   case (JOB_WAKE_TWICE)
      call hub_wake()
      call hub_wake()
   case (JOB_REQUEST)
      call hub_request_frames(2_c_int)
   case (JOB_APP_WAKE)
      call hub_app_wake()
   case (JOB_RAISE)
      do v = 1_c_int, j%value
         call hub_frames_at_least(v)
      enddo
   case (JOB_QUIT)
      call hub_quit()
   endselect
   r = 0_c_int
   endfunction job_main
endmodule figure_test_hub_state_paths_work

!< figure_test_hub_state_paths, figure_hub_state (the Fortran path's loop state) side by side with the hub's C++.
program figure_test_hub_state_paths
!< figure_test_hub_state_paths, figure_hub_state (the Fortran path's loop state) side by side with the hub's C++.
!<
!< szaghi/figure#15 G3, H4 (S0). figure_hub_state answers from the hub's C entries while the C++ loop runs and from its
!< own state while the Fortran loop runs (`hub_loop_start` ... `hub_loop_stop`). The C++ loop's arm runs the hub's loop
!< (figure_hub_loop_ref's `ref_app_init_headless`: `app%init_headless` starts the Fortran loop on this path); the
!< Fortran arm's state is started and stopped by the test itself, without a context. Checked:
!<
!< 1. `hub_seconds_text` (the wake log's `%.6f`) and `hub_fixed_text` (`%.1f`, `%.2f`, `%.3f`, `%.6f`) against glibc's
!<    `strfromd` to the byte: zeros, infinities, NaNs, dyadic fractions (the exact ties: ties to even), the halves of
!<    each last decimal and their neighbours, subnormals, and random doubles below 2**62 (any bits, and exponents
!<    around 1);
!< 2. while the C++ loop runs (before `init_headless`, after it, between and inside frames) the mode, the window, the
!<    capture, the content scale and a frame open are the hub's (`fig_mode`, `fig_window_handle`, `fig_capture_on`,
!<    `fig_content_scale`, Dear ImGui's frame scope); the loop's direct calls `tasks_busy` and `processes_busy` agree
!<    with the hub's queries through the hooks;
!< 3. the style engine's push: after the initial style, every bundled theme, look and palette, and palette "auto" as a
!<    test's system setting changes (handled by the C++ loop, through the engine's hook, `style_input_system_theme`
!<    reaching `fig_input_system_theme` through figure_hub_state), the derived state figure_hub_state holds is the
!<    hub's (`fig_style_state`) to the bit;
!< 4. quit: one script of close clicks, confirmations, quits (one from another thread) and reads, run on the C++ loop
!<    (the hub's `fig_input_quit`, `fig_set_confirm_quit`, `fig_quit`, `fig_quit_requested`, next_frame's end) and on
!<    the Fortran state (`hub_quit_now_take` for the begin's exchange): the same outcomes, the expected ones;
!< 5. wake-ups: FIGURE_DEBUG_WAKE's lines on standard error (captured) for one script of wake-ups, requests and app
!<    wakes from the loop's thread and from other threads, a wait's reset between: the C++ loop's and the Fortran
!<    state's are the same lines but for the time, each time a `%.6f` text of the same clock, in order;
!< 6. frames: the fresh count (3), `frames_at_least` a maximum (a lower request kept out), `frame_without_event` down
!<    to 0 and never below, eight threads raising it concurrently (the largest request kept), four raising it while
!<    the loop counts it down (never negative);
!< 7. the Fortran state's setters, a test's system setting and its change flag, and its reset at `hub_loop_stop`: the
!<    hub answers again, the style's derived state fresh;
!< 8. what the window and remote loops register: a waker called by `hub_wake` once per wait (a merged wake-up not), a
!<    quit request of the window system (`hub_request_quit`: the loop ends, or the request is recorded and read once
!<    when the program confirms first), a style listener told each commit and forgotten at `hub_loop_stop`.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_float, c_funloc, c_int, c_int32_t, c_loc, &
                                        c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : error_unit, int32, int64, output_unit, real64
use, intrinsic :: ieee_arithmetic, only : ieee_negative_inf, ieee_positive_inf, ieee_quiet_nan, ieee_value
use figure, only : app_object, FIG_OK
use figure_c_native, only : fig_content_scale
use figure_core_scope, only : core_scope_in_frame
use figure_hub_leaves, only : hub_theme_count, hub_theme_name, hub_time
use figure_hub_loop_ref, only : ref_app_init_headless
use figure_hub_state, only : HUB_MODE_HEADLESS, HUB_SECONDS_LEN, hub_capture_on, hub_content_scale, hub_frames_at_least, &
                             hub_frame_without_event, hub_frames_left, hub_in_frame, hub_input_system_theme,         &
                             hub_loop_active, hub_loop_start, hub_loop_stop, hub_mode, hub_quit, hub_quit_click,     &
                             hub_quit_now_take, hub_quit_requested, hub_request_frames, hub_app_wake,              &
                             hub_fixed_text, hub_seconds_text, hub_set_capture_on, hub_set_confirm_quit,            &
                             hub_set_content_scale, hub_request_quit, hub_set_style_listener, hub_set_waker,         &
                             hub_style_put,                                                                          &
                             hub_set_in_frame, hub_style_get, hub_system_theme, hub_system_theme_take, hub_wake,    &
                             hub_wake_reset, hub_window_handle
use figure_hub_types, only : ROLE_COUNT, THEME_KIND_LOOKS, THEME_KIND_PALETTES, THEME_KIND_THEMES, theme_color
use figure_os_process, only : processes_busy
use figure_os_sdl, only : os_begin_thread, os_cstr, os_end_thread, SDL_CreateProperties,                          &
                          SDL_CreateThreadWithPropertiesRuntime, SDL_DestroyProperties, SDL_SetPointerProperty,  &
                          SDL_WaitThread, SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER,                         &
                          SDL_PROP_THREAD_CREATE_USERDATA_POINTER
use figure_os_task, only : tasks_busy
use figure_style_engine, only : style_input_system_theme
use figure_test_hub_state_paths_work, only : job_t, job_main, JOB_APP_WAKE, JOB_QUIT, JOB_RAISE, JOB_REQUEST, &
                                             JOB_WAKE_TWICE, count_wake, heard, listen, wakes

implicit none

interface
   function fig_mode() result(m) bind(C, name='fig_mode')
   !< The hub's mode: 0 none, 1 window, 2 headless, 3 remote.
   import :: c_int
   implicit none
   integer(c_int) :: m !< Mode.
   endfunction fig_mode

   function fig_window_handle() result(w) bind(C, name='fig_window_handle')
   !< The hub's SDL window, or NULL.
   import :: c_ptr
   implicit none
   type(c_ptr) :: w !< SDL_Window*.
   endfunction fig_window_handle

   function fig_capture_on() result(on) bind(C, name='fig_capture_on')
   !< 1 while the hub's capture runs.
   import :: c_int
   implicit none
   integer(c_int) :: on !< 1: on.
   endfunction fig_capture_on

   function fig_style_state(set, clear, roles, has_roles, title_bar) result(status) bind(C, name='fig_style_state')
   !< The hub's derived style state.
   import :: c_float, c_int
   implicit none
   integer(c_int), value         :: set       !< 1 set, 0 get.
   real(c_float),  intent(inout) :: clear(3)  !< Background.
   real(c_float),  intent(inout) :: roles(48) !< Roles.
   integer(c_int), intent(inout) :: has_roles !< A palette's.
   real(c_float),  intent(inout) :: title_bar !< Title bar.
   integer(c_int)                :: status    !< Status.
   endfunction fig_style_state

   function fig_tasks_busy() result(n) bind(C, name='fig_tasks_busy')
   !< The hub's capture query: tasks at work (the Fortran ones through the hook).
   import :: c_int
   implicit none
   integer(c_int) :: n !< Tasks.
   endfunction fig_tasks_busy

   function fig_processes_busy(output) result(n) bind(C, name='fig_processes_busy')
   !< The hub's capture query: processes at work (the Fortran ones through the hook).
   import :: c_int
   implicit none
   integer(c_int), value :: output !< Count output not taken.
   integer(c_int)        :: n      !< Processes.
   endfunction fig_processes_busy

   function strfromd(str, n, format, fp) result(r) bind(C, name='strfromd')
   !< C23 `strfromd`: `snprintf(str, n, format, fp)` for a format `%[.precision]{a,e,f,g}`.
   import :: c_char, c_double, c_int, c_size_t
   implicit none
   character(kind=c_char), intent(out) :: str(*)    !< Buffer.
   integer(c_size_t), value            :: n         !< Its size.
   character(kind=c_char), intent(in)  :: format(*) !< Format, NUL-terminated.
   real(c_double), value               :: fp        !< Value.
   integer(c_int)                      :: r         !< Characters the text needs.
   endfunction strfromd

   function c_setenv(name, value, overwrite) result(r) bind(C, name='setenv')
   !< POSIX setenv.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)   !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*)  !< Value, NUL-terminated.
   integer(c_int),         value      :: overwrite !< Overwrite.
   integer(c_int)                     :: r         !< 0.
   endfunction c_setenv

   function c_unsetenv(name) result(r) bind(C, name='unsetenv')
   !< POSIX unsetenv.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   integer(c_int)                     :: r       !< 0.
   endfunction c_unsetenv

   function c_dup(fd) result(r) bind(C, name='dup')
   !< POSIX dup.
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< Its copy, -1 on an error.
   endfunction c_dup

   function c_dup2(fd, fd2) result(r) bind(C, name='dup2')
   !< POSIX dup2.
   import :: c_int
   implicit none
   integer(c_int), value :: fd  !< Descriptor.
   integer(c_int), value :: fd2 !< Made a copy of it.
   integer(c_int)        :: r   !< fd2, -1 on an error.
   endfunction c_dup2

   function c_close(fd) result(r) bind(C, name='close')
   !< POSIX close.
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< 0.
   endfunction c_close

   function c_creat(path, mode) result(fd) bind(C, name='creat')
   !< POSIX creat (open's O_CREAT | O_WRONLY | O_TRUNC, not variadic).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Path, NUL-terminated.
   integer(c_int),         value      :: mode    !< Permissions (mode_t).
   integer(c_int)                     :: fd      !< Descriptor, -1 on an error.
   endfunction c_creat
endinterface

character(len=*), parameter :: CAPTURE_FILE = 'figure_test_hub_state_paths.stderr.tmp' !< Standard error, captured.
integer, parameter          :: MAX_LINES = 32 !< Captured lines kept.
integer, parameter          :: WAKE_LINES = 9 !< The wake script's lines.
character(len=*), parameter :: MAIN = 'send from the loop''s thread' !< A wake-up sent from the loop's thread.
character(len=*), parameter :: OTHER = 'send from another thread'    !< ... from another.
character(len=*), parameter :: MERGED = ', merged (one is on its way)' !< ... merged.
character(len=64), parameter :: WAKE_EXPECTED(WAKE_LINES) = [character(len=64) :: MAIN, MAIN//MERGED, MAIN, &
                                                             OTHER//MERGED, OTHER//MERGED, OTHER, OTHER//MERGED, &
                                                             OTHER//MERGED, OTHER//MERGED] !< The wake script's lines.
logical, parameter :: QUIT_EXPECTED(14) = [.false., .true., .false., .true., .false., .false., .false., .false., &
                                           .false., .true., .true., .false., .true., .false.] !< The quit script's.
type(app_object)   :: app                  !< Application (the C++ loop).
logical            :: test_passed(8)       !< Per-check outcome.
integer(c_int)     :: saved_fd = -1_c_int  !< Standard error while captured.
logical            :: cpp_quit(14)         !< The C++ loop's quit script.
character(len=256) :: cpp_lines(MAX_LINES) !< The C++ loop's wake lines.
integer            :: cpp_n = 0            !< How many.
integer(int64)     :: nbad = 0_int64       !< `seconds_text`'s mismatches.
integer(int64)     :: ncheck = 0_int64     !< ... values checked.

test_passed = .false.
call seconds_text(test_passed(1))
call cpp_loop(test_passed(2), test_passed(3))
call fortran_state(test_passed(4), test_passed(5), test_passed(6), test_passed(7))
call registrations(test_passed(8))

write(output_unit, '(A,*(L2))') 'figure_test_hub_state_paths checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! ---- 1. %.6f --------------------------------------------------------------------------------------------------------
   subroutine seconds_text(ok)
   !< `hub_seconds_text` and `hub_fixed_text` against glibc's `strfromd(..., "%.<d>f", ...)`, d = 1, 2, 3, 6.
   logical, intent(out) :: ok      !< Passed.
   integer(int64)       :: x       !< The generator's state.
   integer(int64)       :: bits    !< A value's bits.
   real(real64)         :: v       !< A value.
   integer(int32)       :: j, k    !< Counters.
   integer(int32)       :: d       !< Decimals.

   nbad = 0_int64
   ncheck = 0_int64
   call one(0.0_real64)
   call one(sign(0.0_real64, -1.0_real64))
   call one(ieee_value(1.0_real64, ieee_positive_inf))
   call one(ieee_value(1.0_real64, ieee_negative_inf))
   v = ieee_value(1.0_real64, ieee_quiet_nan)
   call one(v)
   call one(-v)
   do j = 1_int32, 40_int32 ! dyadic fractions: the exact ties of %.6f among them (k / 2**7, ...)
      do k = 0_int32, 400_int32
         v = real(k, real64) / 2.0_real64**j
         call one(v)
         call one(-v)
         call one(v + 1234.0_real64)
      enddo
   enddo
   do d = 1_int32, 6_int32 ! the halves of each last decimal and their neighbours
      do k = 0_int32, 40000_int32
         v = (real(k, real64) + 0.5_real64) * 10.0_real64**(-d) + real(k / 7_int32, real64)
         call one(v)
         call one(nearest(v, 1.0_real64))
         call one(nearest(v, -1.0_real64))
      enddo
   enddo
   do k = 1_int32, 2000_int32 ! subnormals and the smallest normals
      call one(transfer(int(k, int64) * 1234567_int64, 0.0_real64))
      call one(real(k, real64) * tiny(1.0_real64))
   enddo
   x = 88172645463325252_int64
   do k = 1_int32, 400000_int32 ! random doubles below 2**62: any bits, then exponents around 1
      call xorshift(x)
      bits = x
      if (mod(k, 2_int32) == 0_int32) bits = ior(iand(bits, not(ishft(2047_int64, 52))), &
                                                 ishft(int(1023 + mod(abs(x / 4096_int64), 80_int64) - 40, int64), 52))
      v = transfer(bits, v)
      if (.not. (abs(v) < 2.0_real64**62)) cycle
      call one(v)
   enddo
   ok = nbad == 0_int64
   write(output_unit, '(A,I0,A,I0)') '%.1f %.2f %.3f %.6f: texts checked ', ncheck, ', mismatches ', nbad
   endsubroutine seconds_text

   subroutine one(w)
   !< One value through `hub_seconds_text` (`%.6f`) and `hub_fixed_text` (`%.1f`, `%.2f`, `%.3f`, `%.6f`) and through
   !< `strfromd`, counted in `nbad` and `ncheck` (`seconds_text`'s).
   real(real64), intent(in)        :: w          !< Value.
   integer(int32), parameter       :: DS(4) = [1_int32, 2_int32, 3_int32, 6_int32] !< The decimals checked.
   character(len=HUB_SECONDS_LEN)  :: f          !< Fortran's text.
   character(len=64)               :: c          !< C's text.
   integer(int32)                  :: n          !< Its length.
   integer(c_int)                  :: r          !< C's length.
   integer(int32)                  :: i          !< Decimals' index (0: hub_seconds_text).
   integer(int32)                  :: d          !< Decimals.
   character(len=5)                :: fmt        !< `%.<d>f`, NUL-terminated.

   do i = 0_int32, size(DS, kind=int32)
      f = ''
      n = 0_int32
      if (i == 0_int32) then
         d = 6_int32
         call hub_seconds_text(w, f, n)
      else
         d = DS(i)
         call hub_fixed_text(w, d, f, n)
      endif
      fmt = '%.'//achar(48 + d)//'f'//c_null_char
      c = ''
      r = strfromd(c, 64_c_size_t, fmt, w)
      ncheck = ncheck + 1_int64
      if (r < 0_c_int .or. r > 63_c_int) then
         nbad = nbad + 1_int64
      elseif (f(1:n) /= c(1:r)) then
         nbad = nbad + 1_int64
         if (nbad <= 5_int64) write(error_unit, '(A)') 'hub_fixed_text '//fmt(1:4)//' '//f(1:n)//', strfromd '//c(1:r)
      endif
   enddo
   endsubroutine one

   subroutine xorshift(x)
   !< Marsaglia's xorshift64.
   integer(int64), intent(inout) :: x !< State.

   x = ieor(x, ishft(x, 13))
   x = ieor(x, ishft(x, -7))
   x = ieor(x, ishft(x, 17))
   endsubroutine xorshift

   ! ---- 2-5. while the C++ loop runs ----------------------------------------------------------------------------------
   subroutine cpp_loop(ok_state, ok_style)
   !< The C++ loop's arm: the state queries and the style's derived state checked here; the quit and wake scripts run
   !< (FIGURE_DEBUG_WAKE set at the init, which reads it) and kept for `fortran_state` to compare.
   logical, intent(out) :: ok_state !< Check 2.
   logical, intent(out) :: ok_style !< Check 3.
   logical              :: running  !< A frame open.
   integer(c_int)       :: s        !< A status.

   ok_state = .not. hub_loop_active()
   call same_state(ok_state)
   ok_state = ok_state .and. .not. hub_in_frame()
   s = c_setenv('FIGURE_DEBUG_WAKE'//c_null_char, '1'//c_null_char, 1_c_int)
   if (ref_app_init_headless(320_c_int, 200_c_int) /= FIG_OK) ok_state = .false. ! the hub's loop
   s = c_unsetenv('FIGURE_DEBUG_WAKE'//c_null_char)
   ok_state = ok_state .and. hub_mode() == 2_c_int
   call same_state(ok_state)
   ok_state = ok_state .and. .not. hub_in_frame()
   running = app%next_frame()
   ok_state = ok_state .and. running .and. hub_in_frame() .and. core_scope_in_frame()
   call same_state(ok_state)
   ok_state = ok_state .and. tasks_busy() == fig_tasks_busy() .and. processes_busy(1_c_int) == fig_processes_busy(1_c_int)
   ok_state = ok_state .and. .not. hub_loop_active()
   call wake_script(.true., cpp_lines, cpp_n)
   call style_pushes(ok_style)
   call quit_script(.true., cpp_quit)
   call app%destroy()
   ok_state = ok_state .and. hub_mode() == 0_c_int
   call same_state(ok_state)
   if (.not. ok_state) write(error_unit, '(A)') 'the state queries differ from the hub''s'
   endsubroutine cpp_loop

   subroutine same_state(ok)
   !< figure_hub_state's queries are the hub's (the C++ loop runs).
   logical, intent(inout) :: ok !< Still passed.

   ok = ok .and. hub_mode() == fig_mode()
   ok = ok .and. (hub_capture_on() .eqv. fig_capture_on() /= 0_c_int)
   ok = ok .and. (c_associated(hub_window_handle()) .eqv. c_associated(fig_window_handle()))
   ok = ok .and. hub_content_scale() == fig_content_scale()
   ok = ok .and. (hub_in_frame() .eqv. core_scope_in_frame())
   endsubroutine same_state

   subroutine style_pushes(ok)
   !< The style engine's commits reach figure_hub_state as they reach the hub.
   logical, intent(out) :: ok      !< Passed.
   real(c_float)        :: light(3) !< The clear colour with palette "auto" on a light system.
   real(c_float)        :: dark(3)  !< ... on a dark one.
   type(theme_color)    :: roles(0:ROLE_COUNT - 1) !< The roles held.
   logical              :: has      !< A palette's.
   real(c_float)        :: tb       !< Title bar.
   logical              :: running  !< A frame open.
   integer(c_int)       :: i, s     !< Counter, status.
   integer(int32)       :: ncase    !< Cases compared.

   ok = .true.
   ncase = 0_int32
   call same_style(ok, ncase) ! the initial style
   do i = 0_c_int, hub_theme_count(THEME_KIND_THEMES) - 1_c_int
      call app%set_style(hub_theme_name(THEME_KIND_THEMES, i))
      call same_style(ok, ncase)
   enddo
   do i = 0_c_int, hub_theme_count(THEME_KIND_LOOKS) - 1_c_int
      call app%set_style(look=hub_theme_name(THEME_KIND_LOOKS, i))
      call same_style(ok, ncase)
   enddo
   do i = 0_c_int, hub_theme_count(THEME_KIND_PALETTES) - 1_c_int
      call app%set_style(palette=hub_theme_name(THEME_KIND_PALETTES, i))
      call same_style(ok, ncase)
   enddo
   call app%set_style(palette='auto')
   call same_style(ok, ncase)
   s = style_input_system_theme(1_c_int) ! through hub_input_system_theme to the hub: handled at the next begin
   ok = ok .and. s == 0_c_int
   running = app%next_frame()
   call same_style(ok, ncase)
   call hub_style_get(light, roles, has, tb)
   s = style_input_system_theme(2_c_int)
   running = app%next_frame()
   call same_style(ok, ncase)
   call hub_style_get(dark, roles, has, tb)
   ok = ok .and. any(light /= dark) ! the system's change reached the copy (through the C++ loop and the engine's hook)
   s = style_input_system_theme(0_c_int)
   running = app%next_frame()
   call same_style(ok, ncase)
   write(output_unit, '(A,I0)') 'style pushes compared: ', ncase
   if (.not. ok) write(error_unit, '(A)') 'the style''s derived state differs from the hub''s'
   endsubroutine style_pushes

   subroutine same_style(ok, ncase)
   !< figure_hub_state's derived style state is the hub's, to the bit.
   logical,        intent(inout) :: ok    !< Still passed.
   integer(int32), intent(inout) :: ncase !< Cases compared.
   real(c_float)                 :: c1(3), c2(3)  !< Clear colours: the hub's, the copy.
   real(c_float)                 :: r1(48)        !< The hub's roles.
   type(theme_color)             :: r2(0:ROLE_COUNT - 1) !< The copy's.
   integer(c_int)                :: h1            !< The hub's has_roles.
   logical                       :: h2            !< The copy's.
   real(c_float)                 :: t1, t2        !< Title bars.
   integer(c_int)                :: s, k          !< Status, role.

   s = fig_style_state(0_c_int, c1, r1, h1, t1)
   call hub_style_get(c2, r2, h2, t2)
   ncase = ncase + 1_int32
   ok = ok .and. s == 0_c_int .and. bits_equal(c1, c2) .and. ((h1 /= 0_c_int) .eqv. h2)
   ok = ok .and. transfer(t1, 0_c_int32_t) == transfer(t2, 0_c_int32_t)
   do k = 0_c_int, ROLE_COUNT - 1_c_int
      ok = ok .and. bits_equal(r1(4 * k + 1:4 * k + 4), [r2(k)%r, r2(k)%g, r2(k)%b, r2(k)%a])
   enddo
   endsubroutine same_style

   pure function bits_equal(a, b) result(same)
   !< The same floats, bit for bit.
   real(c_float), intent(in) :: a(:) !< One.
   real(c_float), intent(in) :: b(:) !< The other.
   logical                   :: same !< Equal.
   integer                   :: k    !< Counter.

   same = size(a) == size(b)
   if (.not. same) return
   do k = 1, size(a)
      same = same .and. transfer(a(k), 0_c_int32_t) == transfer(b(k), 0_c_int32_t)
   enddo
   endfunction bits_equal

   ! ---- 4. quit ------------------------------------------------------------------------------------------------------
   subroutine quit_script(cpp, seen)
   !< One script of quit calls; on the C++ loop (`cpp`) a begin is next_frame (its end: `.false.`), on the Fortran
   !< state `hub_quit_now_take`. Standard error is captured and dropped (the quit from another thread wakes the loop).
   logical, intent(in)  :: cpp      !< The C++ loop runs.
   logical, intent(out) :: seen(14) !< What was seen.
   character(len=256)   :: lines(MAX_LINES) !< Standard error's lines (dropped).
   integer              :: n        !< How many.

   call capture_begin()
   call hub_set_confirm_quit(.false.)
   call hub_quit_click()                   ! the close button: the loop ends
   seen(1) = hub_quit_requested()
   seen(2) = ends(cpp)
   seen(3) = ends(cpp)                     ! once
   call hub_set_confirm_quit(.true.)
   call hub_quit_click()                   ! reported, once
   seen(4) = hub_quit_requested()
   seen(5) = hub_quit_requested()
   seen(6) = ends(cpp)
   call hub_quit_click()
   call hub_set_confirm_quit(.false.)      ! drops the request not read
   seen(7) = hub_quit_requested()
   seen(8) = ends(cpp)
   call hub_set_confirm_quit(.true.)
   call hub_quit()                         ! app%quit ends the loop even when confirming
   seen(9) = hub_quit_requested()
   seen(10) = ends(cpp)
   call run_threads(JOB_QUIT, 0_c_int, 1)  ! from another thread
   seen(11) = ends(cpp)
   seen(12) = ends(cpp)
   call close_twice()
   seen(13) = hub_quit_requested()
   seen(14) = ends(cpp)
   call hub_set_confirm_quit(.false.)
   call capture_end(lines, n)
   endsubroutine quit_script

   subroutine close_twice()
   !< Two close clicks while confirming: one request.
   call hub_quit_click()
   call hub_quit_click()
   endsubroutine close_twice

   function ends(cpp) result(quit)
   !< A begin ends the loop: next_frame returns `.false.` (the C++ loop), `hub_quit_now_take` (the Fortran state).
   logical, intent(in) :: cpp  !< The C++ loop runs.
   logical             :: quit !< The loop ends.

   if (cpp) then
      quit = .not. app%next_frame()
   else
      quit = hub_quit_now_take()
   endif
   endfunction ends

   ! ---- 5. wake-ups --------------------------------------------------------------------------------------------------
   subroutine wake_script(cpp, lines, n)
   !< One script of wake-ups, standard error captured; on the C++ loop a wait's reset is next_frame's begin (headless:
   !< `woken = false`), on the Fortran state `hub_wake_reset`.
   logical,           intent(in)  :: cpp              !< The C++ loop runs.
   character(len=256), intent(out) :: lines(MAX_LINES) !< The lines.
   integer,           intent(out) :: n                !< How many.
   logical                        :: running          !< A frame open.

   call capture_begin()
   if (cpp) then                                ! a wait begins: the next wake-up is sent
      running = app%next_frame()
   else
      call hub_wake_reset()
   endif
   call hub_wake()                              ! send
   call hub_wake()                              ! merged
   if (cpp) then
      running = app%next_frame()
   else
      call hub_wake_reset()
   endif
   call hub_wake()                              ! send
   call run_threads(JOB_WAKE_TWICE, 0_c_int, 1) ! merged, merged
   if (cpp) then
      running = app%next_frame()
   else
      call hub_wake_reset()
   endif
   call run_threads(JOB_WAKE_TWICE, 0_c_int, 1) ! send, merged
   call run_threads(JOB_REQUEST, 0_c_int, 1)    ! merged
   call run_threads(JOB_APP_WAKE, 0_c_int, 1)   ! merged
   call hub_app_wake()                          ! the loop's thread: a frame, no wake-up
   call hub_request_frames(1_c_int)             ! the same
   call capture_end(lines, n)
   endsubroutine wake_script

   subroutine capture_begin()
   !< Standard error into CAPTURE_FILE.
   integer(c_int) :: fd, r !< Descriptor, status.

   flush(error_unit)
   saved_fd = c_dup(2_c_int)
   fd = c_creat(CAPTURE_FILE//c_null_char, int(o'644', c_int))
   r = c_dup2(fd, 2_c_int)
   r = c_close(fd)
   endsubroutine capture_begin

   subroutine capture_end(lines, n)
   !< Standard error back; the captured lines.
   character(len=256), intent(out) :: lines(MAX_LINES) !< The lines.
   integer,            intent(out) :: n                !< How many.
   character(len=256)              :: line             !< A line.
   integer                         :: u, ios           !< Unit, status.
   integer(c_int)                  :: r                !< Status.

   r = c_dup2(saved_fd, 2_c_int)
   r = c_close(saved_fd)
   lines = ''
   n = 0
   open(newunit=u, file=CAPTURE_FILE, status='old', action='read', iostat=ios)
   if (ios /= 0) return
   do
      read(u, '(A)', iostat=ios) line
      if (ios /= 0) exit
      if (n < MAX_LINES) then
         n = n + 1
         lines(n) = line
      endif
   enddo
   close(u, status='delete')
   endsubroutine capture_end

   subroutine split_line(line, t, rest, ok)
   !< A wake log line: its time and what follows it; ok when it is `figure wake: <digits>.<6 digits> ...`.
   character(len=*),  intent(in)  :: line !< The line.
   real(real64),      intent(out) :: t    !< Its time.
   character(len=256), intent(out) :: rest !< What follows.
   logical,           intent(out) :: ok   !< Well formed.
   integer                        :: sp, dot, k, ios !< Positions, counter, status.

   t = -1.0_real64
   rest = ''
   ok = index(line, 'figure wake: ') == 1
   if (.not. ok) return
   sp = index(line(14:), ' ') + 13
   dot = index(line(14:sp - 1), '.') + 13
   ok = sp > 14 .and. dot > 14 .and. sp - 1 - dot == 6
   if (.not. ok) return
   do k = 14, sp - 1
      if (k == dot) cycle
      ok = ok .and. index('0123456789', line(k:k)) > 0
   enddo
   read(line(14:sp - 1), *, iostat=ios) t
   ok = ok .and. ios == 0
   rest = line(sp + 1:)
   endsubroutine split_line

   ! ---- threads -------------------------------------------------------------------------------------------------------
   subroutine run_threads(what, value, n)
   !< `n` threads run one job each at once (`value`: JOB_RAISE's top, plus 100 for each thread), all waited for.
   integer(c_int), intent(in) :: what  !< JOB_*.
   integer(c_int), intent(in) :: value !< Its argument.
   integer,        intent(in) :: n     !< Threads (8 at most).
   type(job_t), target        :: jobs(8) !< The jobs.
   type(c_ptr)                :: th(8)   !< The threads.
   integer(c_int32_t)         :: props   !< Their properties.
   logical                    :: done    !< A property set.
   integer                    :: k       !< Thread.

   do k = 1, n
      jobs(k)%what = what
      jobs(k)%value = value + 100_c_int * int(k, c_int)
      th(k) = c_null_ptr
      props = SDL_CreateProperties()
      if (props == 0_c_int32_t) cycle
      done = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER), &
                                    transfer(c_funloc(job_main), c_null_ptr))
      done = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_USERDATA_POINTER), c_loc(jobs(k)))
      th(k) = SDL_CreateThreadWithPropertiesRuntime(props, os_begin_thread(), os_end_thread())
      call SDL_DestroyProperties(props)
   enddo
   do k = 1, n
      if (c_associated(th(k))) then
         call SDL_WaitThread(th(k), c_null_ptr)
      else
         write(error_unit, '(A)') 'a thread could not start'
      endif
   enddo
   endsubroutine run_threads

   ! ---- 4-7. the Fortran state --------------------------------------------------------------------------------------
   subroutine fortran_state(ok_quit, ok_wake, ok_frames, ok_state)
   !< The Fortran state's arm: quit and wake-ups compared with the C++ loop's, frames, setters, the system setting.
   logical, intent(out) :: ok_quit    !< Check 4.
   logical, intent(out) :: ok_wake    !< Check 5.
   logical, intent(out) :: ok_frames  !< Check 6.
   logical, intent(out) :: ok_state   !< Check 7.
   logical              :: f_quit(14) !< The Fortran state's quit script.
   character(len=256)   :: f_lines(MAX_LINES) !< Its wake lines.
   integer              :: f_n        !< How many.
   integer(c_int)       :: s          !< A status.
   integer(c_int)       :: low        !< The lowest count seen.
   integer(c_int)       :: fresh      !< The count at the start.
   integer              :: k          !< Counter.
   type(theme_color)    :: roles(0:ROLE_COUNT - 1) !< The roles held.
   real(c_float)        :: clear(3)   !< The clear colour held.
   logical              :: has        !< A palette's.
   real(c_float)        :: tb         !< Title bar.

   s = c_setenv('FIGURE_DEBUG_WAKE'//c_null_char, '1'//c_null_char, 1_c_int)
   call hub_loop_start(HUB_MODE_HEADLESS, hub_time)
   s = c_unsetenv('FIGURE_DEBUG_WAKE'//c_null_char)
   ok_state = hub_loop_active() .and. hub_mode() == HUB_MODE_HEADLESS .and. fig_mode() == 0_c_int
   ok_state = ok_state .and. .not. hub_capture_on() .and. .not. c_associated(hub_window_handle())
   ok_state = ok_state .and. hub_content_scale() == 1.0_c_double .and. .not. hub_in_frame()
   fresh = hub_frames_left()

   ! 5. wake-ups, against the C++ loop's
   call wake_script(.false., f_lines, f_n)
   ok_wake = same_wake_lines(f_lines, f_n)

   ! 4. quit, against the C++ loop's
   call quit_script(.false., f_quit)
   ok_quit = all(f_quit .eqv. cpp_quit) .and. all(cpp_quit .eqv. QUIT_EXPECTED)
   if (.not. ok_quit) then
      write(error_unit, '(A,14L2)') 'quit, the C++ loop:     ', cpp_quit
      write(error_unit, '(A,14L2)') 'quit, the Fortran state:', f_quit
      write(error_unit, '(A,14L2)') 'quit, expected:         ', QUIT_EXPECTED
   endif

   ! 6. frames
   do while (hub_frames_left() > 0_c_int) ! the quit script's requests drawn
      call hub_frame_without_event()
   enddo
   call hub_frames_at_least(3_c_int)
   ok_frames = fresh == 3_c_int .and. hub_frames_left() == 3_c_int
   call hub_frames_at_least(1_c_int)
   ok_frames = ok_frames .and. hub_frames_left() == 3_c_int
   call hub_frames_at_least(5_c_int)
   ok_frames = ok_frames .and. hub_frames_left() == 5_c_int
   do k = 1, 7
      call hub_frame_without_event()
   enddo
   ok_frames = ok_frames .and. hub_frames_left() == 0_c_int
   call run_threads(JOB_RAISE, 1000_c_int, 8) ! each up to 1000 + 100 k
   ok_frames = ok_frames .and. hub_frames_left() == 1800_c_int
   do while (hub_frames_left() > 0_c_int)
      call hub_frame_without_event()
   enddo
   low = huge(low)
   call raise_while_counting(low)
   ok_frames = ok_frames .and. low >= 0_c_int .and. hub_frames_left() >= 0_c_int .and. hub_frames_left() <= 900_c_int
   if (.not. ok_frames) write(error_unit, '(A,I0)') 'frames: wrong count, now ', hub_frames_left()

   ! 7. setters, the system setting, the reset
   call hub_set_capture_on(.true.)
   call hub_set_content_scale(1.5_c_float)
   call hub_set_in_frame(.true.)
   ok_state = ok_state .and. hub_capture_on() .and. hub_content_scale() == 1.5_c_double .and. hub_in_frame()
   ok_state = ok_state .and. hub_system_theme() == -1_c_int .and. .not. hub_system_theme_take()
   s = hub_input_system_theme(1_c_int)
   ok_state = ok_state .and. s == 0_c_int .and. hub_system_theme() == 1_c_int
   ok_state = ok_state .and. hub_system_theme_take() .and. .not. hub_system_theme_take()
   s = hub_input_system_theme(0_c_int)
   ok_state = ok_state .and. hub_system_theme() == -1_c_int .and. hub_system_theme_take()
   call hub_loop_stop()
   ok_state = ok_state .and. .not. hub_loop_active() .and. hub_mode() == fig_mode() .and. hub_mode() == 0_c_int
   ok_state = ok_state .and. .not. hub_capture_on() .and. .not. hub_in_frame()
   ok_state = ok_state .and. hub_content_scale() == fig_content_scale()
   call hub_style_get(clear, roles, has, tb)
   ok_state = ok_state .and. bits_equal(clear, [0.10_c_float, 0.10_c_float, 0.11_c_float]) .and. .not. has
   ok_state = ok_state .and. tb == 0.0_c_float
   if (.not. ok_state) write(error_unit, '(A)') 'the Fortran state''s queries are wrong'
   endsubroutine fortran_state

   subroutine registrations(ok)
   !< 8. The waker, the window system's quit request, the style listener, on the Fortran state.
   logical, intent(out) :: ok                       !< Passed.
   type(theme_color)    :: roles(0:ROLE_COUNT - 1)  !< Roles.
   real(c_float), parameter :: BG(3) = [0.25_c_float, 0.5_c_float, 0.75_c_float] !< A background.

   call hub_loop_start(HUB_MODE_HEADLESS, hub_time)
   ! the waker: one call per wait, a merged wake-up none
   call hub_set_waker(count_wake)
   wakes = 0
   call hub_wake_reset()
   call hub_wake()
   call hub_wake()
   ok = wakes == 1
   call hub_wake_reset()
   call hub_wake()
   ok = ok .and. wakes == 2
   if (.not. ok) write(error_unit, '(A,I0)') 'registrations: the waker called ', wakes
   ! a quit request of the window system
   call hub_set_confirm_quit(.false.)
   ok = ok .and. hub_request_quit() .and. .not. hub_quit_requested()
   call hub_set_confirm_quit(.true.)
   ok = ok .and. .not. hub_request_quit()
   ok = ok .and. hub_quit_requested() .and. .not. hub_quit_requested() .and. .not. hub_quit_now_take()
   call hub_set_confirm_quit(.false.)
   if (.not. ok) write(error_unit, '(A)') 'registrations: hub_request_quit is wrong'
   ! the style listener: told each commit, forgotten at the loop's stop
   roles = theme_color()
   call hub_set_style_listener(listen)
   heard = -1.0_c_float
   call hub_style_put(BG, roles, .false., 0.0_c_float)
   ok = ok .and. bits_equal(heard, BG)
   call hub_loop_stop()
   heard = -1.0_c_float
   call hub_style_put(BG, roles, .false., 0.0_c_float)
   ok = ok .and. all(heard == -1.0_c_float)
   call hub_loop_stop() ! the style's derived state fresh again
   if (.not. ok) write(error_unit, '(A)') 'registrations: the style listener is wrong'
   endsubroutine registrations

   subroutine raise_while_counting(low)
   !< Four threads raise the count while this one counts it down: the lowest count seen.
   integer(c_int), intent(inout) :: low !< The lowest count seen.
   type(job_t), target           :: jobs(4) !< The jobs.
   type(c_ptr)                   :: th(4)   !< The threads.
   integer(c_int32_t)            :: props   !< Their properties.
   logical                       :: done    !< A property set.
   integer                       :: k, i    !< Counters.

   do k = 1, 4
      jobs(k)%what = JOB_RAISE
      jobs(k)%value = 500_c_int + 100_c_int * int(k, c_int)
      th(k) = c_null_ptr
      props = SDL_CreateProperties()
      if (props == 0_c_int32_t) cycle
      done = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER), &
                                    transfer(c_funloc(job_main), c_null_ptr))
      done = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_USERDATA_POINTER), c_loc(jobs(k)))
      th(k) = SDL_CreateThreadWithPropertiesRuntime(props, os_begin_thread(), os_end_thread())
      call SDL_DestroyProperties(props)
   enddo
   do i = 1, 20000
      call hub_frame_without_event()
      low = min(low, hub_frames_left())
   enddo
   do k = 1, 4
      if (c_associated(th(k))) call SDL_WaitThread(th(k), c_null_ptr)
   enddo
   low = min(low, hub_frames_left())
   endsubroutine raise_while_counting

   function same_wake_lines(f_lines, f_n) result(same)
   !< The Fortran state's wake lines are the C++ loop's but for the time; every time a `%.6f` text, in order.
   character(len=256), intent(in) :: f_lines(MAX_LINES) !< The Fortran state's lines.
   integer,            intent(in) :: f_n                !< How many.
   logical                        :: same               !< Passed.
   character(len=256)             :: r1, r2             !< What follows the times.
   real(real64)                   :: t1, t2, last, last_f !< Times.
   logical                        :: w1, w2             !< Well formed.
   integer                        :: k                  !< Line.

   same = cpp_n == WAKE_LINES .and. f_n == WAKE_LINES
   last = -1.0_real64
   last_f = -1.0_real64
   do k = 1, min(cpp_n, f_n)
      call split_line(cpp_lines(k), t1, r1, w1)
      call split_line(f_lines(k), t2, r2, w2)
      same = same .and. w1 .and. w2 .and. r1 == r2 .and. r1 == WAKE_EXPECTED(k)
      same = same .and. t1 >= last .and. t2 >= last_f .and. t2 >= t1 ! one clock (fig_time is hub_time on this path)
      last = t1
      last_f = t2
   enddo
   if (.not. same) then
      write(error_unit, '(A,I0,A)') 'wake lines, the C++ loop (', cpp_n, '):'
      do k = 1, cpp_n
         write(error_unit, '(A)') '  '//trim(cpp_lines(k))
      enddo
      write(error_unit, '(A,I0,A)') 'wake lines, the Fortran state (', f_n, '):'
      do k = 1, f_n
         write(error_unit, '(A)') '  '//trim(f_lines(k))
      enddo
   endif
   endfunction same_wake_lines
endprogram figure_test_hub_state_paths
