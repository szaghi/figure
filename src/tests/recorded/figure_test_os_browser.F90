!< figure_test_os_browser, the Fortran path's file browser: its frames and texts against the values recorded from it.
program figure_test_os_browser
!< figure_test_os_browser, the Fortran path's file browser: its frames and texts against the values recorded from it.
!<
!< szaghi/figure#15 P25, P27 (K12). Once a side-by-side test of the Fortran path's browser (os_file_browser,
!< src/paths/fortran/browser/) against the native layer's C++ browser (native/figure_files.cpp), every frame equal to
!< the bit; the C++ browser goes with the C++ hub (P27), so the values are recorded from the Fortran browser where it
!< equalled the C++ one (figure_test_expect, src/tests/data/sbs) and the test replays them. A headless program on a
!< folder it writes (its times set) runs a scripted session, driven by clicks, keys and typed text at the parts the
!< browser reports: open a save browser with two filters; sort by size; show the hidden files; a place's tooltip; the
!< other filter; a folder entered by a double-click and left by the parent button; the new folder row with an existing
!< name (its error); a save over an existing file asked and kept; the path field completed by Tab and entered by Enter;
!< cancel. Checked: every frame's draw data (`f<frame> frame`: every list's commands, vertices and indices as digests),
!< the browser's texts (`_get`) at the end of each step, the frames and the steps counted (more than 100 frames, more
!< than 10 steps: the session is not vacuous), and the picture of the step with the new folder's error (drawn by
!< figure_render_cpu). The frames draw absolute paths, so they are fixed: the folder is /tmp/figure_test_os_browser.tmp
!< and HOME is /tmp (the home place's tooltip); the recording is Linux's, and on macOS and Windows the test is skipped.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_float, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : error_unit, int8, int32, output_unit, real64
use figure, only : app_object, figure_make_folder, figure_remove, figure_set_file_time, FIG_OK
use figure_core_render, only : core_render_frame
use figure_os_browser, only : os_file_browser, os_file_browser_get, os_file_browser_rect, os_file_browser_settings
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_testing, only : test_click, test_key, test_mouse_move, test_type
use figure_test_expect, only : expect, expect_done, expect_drawdata, expect_picture

implicit none
interface
   function SDL_setenv_unsafe(name, value, overwrite) result(done) bind(C, name='SDL_setenv_unsafe')
   !< An environment variable set (the C library's and SDL's).
   import :: c_bool, c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*), value(*) !< Name, value (NUL-terminated).
   integer(c_int), value              :: overwrite         !< 1: replace.
   logical(c_bool)                    :: done              !< Set.
   endfunction SDL_setenv_unsafe
endinterface
character(len=*), parameter   :: BASE = '/tmp/figure_test_os_browser.tmp' !< The folder written (a fixed path:
                                                                          !< the frames draw it).
character(len=*), parameter   :: FILTERS = 'Input files|inp'//achar(10)//'All files|*' !< Two filters.
integer(int32),   parameter   :: PW = 1000, PH = 700 !< The display and the picture [pixels].
real(c_float),    parameter   :: CLEAR(3) = [0.1_c_float, 0.1_c_float, 0.12_c_float] !< The picture's clear colour.
type(app_object)              :: app            !< Application (headless).
type(render_frame)            :: rf             !< The frame just rendered.
type(cpu_renderer)            :: cpu            !< The CPU renderer.
integer(int8), allocatable    :: last_rgb(:)    !< The last frame's picture.
logical                       :: checking       !< The session's frames are checked.
integer(int32)                :: nframes        !< Its frames.
integer(int32)                :: nsteps         !< Its steps.
integer(int32)                :: s              !< Status.
integer(int32)                :: frames_fortran !< The session's frames.
logical                       :: ok             !< Not vacuous.
logical(c_bool)               :: done           !< Set.

#if defined(__APPLE__) || defined(_WIN32)
write(output_unit, '(A)') 'figure_test_os_browser: skipped (its recording draws Linux paths: /tmp and HOME=/tmp)'
stop
#endif
nsteps = 0
nframes = 0
checking = .false.
allocate(last_rgb(3 * PW * PH))
done = SDL_setenv_unsafe('HOME'//c_null_char, '/tmp'//c_null_char, 1_c_int) ! the home place's path, drawn
call cleanup()
call make_tree()
call app%init_headless(PW, PH, stat=s)
if (s /= FIG_OK) error stop 'figure_test_os_browser: no init'
s = os_file_browser_settings('', 0_c_int)   ! the recent folders in memory only
call frames(3)
call session(frames_fortran)
call app%destroy()
call cleanup()

call expect('frames', frames_fortran)
call expect('steps', nsteps)
ok = frames_fortran > 100 .and. nsteps > 10
if (.not. ok) write(output_unit, '(A,I0,A,I0)') 'figure_test_os_browser: vacuous: frames ', frames_fortran, &
                                                ', steps ', nsteps
call expect_done()
write(output_unit, '(A,I0,A,I0)') 'figure_test_os_browser: frames ', frames_fortran, ', steps ', nsteps
if (.not. ok) error stop 1

contains
   subroutine session(nf)
   !< The scripted session.
   integer(int32), intent(out) :: nf !< Its frames.
   integer(c_int)              :: st !< Status.

   call test_mouse_move(5.0_real64, 5.0_real64)
   call frames(4)
   nframes = 0
   checking = .true.
   st = os_file_browser(1_c_int, 'fside', 5_c_int, FILTERS, len(FILTERS, c_int), BASE, len(BASE, c_int))
   if (st /= 0_c_int) write(error_unit, '(A,I0)') 'open: status ', st
   call frames(3)
   call step()
   call click('sort:size')
   call step()
   call click('sort:size')                       ! descending
   call step()
   call click('hidden')
   call step()
   call hover('place:home', 40)                  ! its tooltip
   call step()
   call click('filter')
   call click('filter:2')
   call step()
   call double_click('entry:alpha')
   call step()
   call click('parent')
   call step()
   call click('new folder')
   call click('new folder name')
   call test_type('alpha')
   call frames(12)                               ! the typed input applied
   call click('create')                          ! already there: the error
   call step()
   call click('name')
   call test_key('end')
   call test_type('a.inp')
   call test_key('enter')
   call frames(16)
   call step()
   call click('keep')                            ! asked first: kept
   call step()
   call click('path')
   call test_key('end')
   call test_type('/su')
   call test_key('tab')
   call frames(16)
   call step()
   call test_key('enter')
   call frames(8)
   call step()
   call click('entry:deep.inp')
   call step()
   call click('cancel')
   call step()
   call frames(4)
   nf = nframes
   checking = .false.
   endsubroutine session

   subroutine step()
   !< The browser's texts now, checked; the step with the new folder's error, its picture.
   character(len=:), allocatable :: line       !< The texts.
   character(len=:), allocatable :: t          !< One text.
   integer(c_int)                :: count, i   !< List length, entry.

   nsteps = nsteps + 1
   line = ''
   do i = 0_c_int, 6_c_int
      if (i == 5_c_int) cycle
      t = get(i, 1_c_int, count)
      line = line//'|'//t
   enddo
   t = get(1_c_int, 1_c_int, count)
   do i = 2_c_int, count
      line = line//'|'//get(1_c_int, i, count)
   enddo
   call expect('step texts', line)
   if (nsteps == 9) call expect_picture('step 9', last_rgb, PW, PH)
   endsubroutine step

   function get(what, idx, count) result(t)
   !< A text of the browser.
   integer(c_int), intent(in)    :: what  !< Query.
   integer(c_int), intent(in)    :: idx   !< Index.
   integer(c_int), intent(out)   :: count !< List's length.
   character(len=:), allocatable :: t     !< Text.
   character(kind=c_char, len=1024) :: buf !< Buffer.
   integer(c_int)                :: l, st !< Length, status.

   st = os_file_browser_get(what, idx, buf, len(buf, c_int), l, count)
   t = buf(1:min(l, len(buf, c_int)))
   if (st /= 0_c_int) t = '?'
   endfunction get

   subroutine rect(part, r, found)
   !< A part of the browser.
   character(len=*), intent(in)  :: part  !< Part.
   real(real64),     intent(out) :: r(4)  !< Its rectangle.
   logical,          intent(out) :: found !< Drawn.
   real(c_float)                 :: rf4(4) !< ... single precision.
   integer(c_int)                :: f, st !< Found, status.

   st = os_file_browser_rect(part, len(part, c_int), rf4, f)
   found = f == 1_c_int
   r = real(rf4, real64)
   if (.not. found) write(error_unit, '(A)') 'figure_test_os_browser: not drawn: '//part
   endsubroutine rect

   subroutine click(part)
   !< A click on a part of the browser, as drawn in the last frame.
   character(len=*), intent(in) :: part  !< Part.
   real(real64)                 :: r(4)  !< Its rectangle.
   logical                      :: found !< It was drawn.

   call rect(part, r, found)
   if (.not. found) return
   call test_click(0.5_real64 * (r(1) + r(3)), 0.5_real64 * (r(2) + r(4)))
   call frames(6)
   endsubroutine click

   subroutine double_click(part)
   !< A double-click on a part of the browser.
   character(len=*), intent(in) :: part  !< Part.
   real(real64)                 :: r(4)  !< Its rectangle.
   logical                      :: found !< It was drawn.

   call rect(part, r, found)
   if (.not. found) return
   call test_click(0.5_real64 * (r(1) + r(3)), 0.5_real64 * (r(2) + r(4)))
   call test_click(0.5_real64 * (r(1) + r(3)), 0.5_real64 * (r(2) + r(4)))
   call frames(10)
   endsubroutine double_click

   subroutine hover(part, n)
   !< The pointer resting on a part for `n` frames.
   character(len=*), intent(in) :: part  !< Part.
   integer,          intent(in) :: n     !< Frames.
   real(real64)                 :: r(4)  !< Its rectangle.
   logical                      :: found !< It was drawn.

   call rect(part, r, found)
   if (.not. found) return
   call test_mouse_move(0.5_real64 * (r(1) + r(3)), 0.5_real64 * (r(2) + r(4)))
   call frames(n)
   endsubroutine hover

   subroutine frames(n)
   !< Draw `n` frames; in the session each frame rendered is checked (its draw data, its picture kept).
   integer, intent(in) :: n !< Frames.
   integer             :: i !< Frame.
   character(len=16)   :: t !< Text.

   do i = 1, n
      if (.not. app%next_frame()) exit
      if (.not. checking) cycle
      nframes = nframes + 1
      call core_render_frame(rf)
      write(t, '(I0)') nframes
      call expect_drawdata('f'//trim(t)//' frame', rf)
      call cpu%render(rf, PW, PH, CLEAR, last_rgb)
   enddo
   endsubroutine frames

   subroutine make_tree()
   !< The folder: three folders (one with a file), files of known sizes, a hidden one; every time set.
   call figure_make_folder(BASE//'/alpha')
   call figure_make_folder(BASE//'/sub folder')
   call figure_make_folder(BASE//'/zeta')
   call write_file(BASE//'/a.inp', 100)
   call write_file(BASE//'/b.dat', 3000)
   call write_file(BASE//'/c.inp', 1572864)
   call write_file(BASE//'/.hidden.inp', 10)
   call write_file(BASE//'/sub folder/deep.inp', 20)
   call figure_set_file_time(BASE//'/a.inp', '2026-10-15 09:10')
   call figure_set_file_time(BASE//'/b.dat', '2026-01-02 23:59:42')
   call figure_set_file_time(BASE//'/c.inp', '2025-07-04 12:00')
   call figure_set_file_time(BASE//'/.hidden.inp', '2024-02-29 08:00')
   call figure_set_file_time(BASE//'/sub folder/deep.inp', '2026-03-29 03:30')
   call figure_set_file_time(BASE//'/sub folder', '2026-11-30 18:45')
   call figure_set_file_time(BASE//'/alpha', '2026-11-01 01:30')
   call figure_set_file_time(BASE//'/zeta', '2020-12-31 23:59')
   endsubroutine make_tree

   subroutine write_file(path, n)
   !< A file of `n` bytes.
   character(len=*), intent(in) :: path !< File.
   integer,          intent(in) :: n    !< Bytes.
   integer                      :: u    !< Unit.

   open(newunit=u, file=path, access='stream', status='replace', action='write')
   if (n > 0) write(u) repeat('x', n)
   close(u)
   endsubroutine write_file

   subroutine cleanup()
   !< The folder removed.
   integer(int32) :: st !< Status.

   call figure_remove(BASE, recursive=.true., stat=st)
   if (st /= FIG_OK) write(error_unit, '(A)') 'figure_test_os_browser: cleanup failed'
   endsubroutine cleanup

endprogram figure_test_os_browser
