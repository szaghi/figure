!< figure_test_save_plot, a plot saved as SVG, PDF and LaTeX by app%save_plot and by its menu, headless.
program figure_test_save_plot
!< figure_test_save_plot, a plot saved as SVG, PDF and LaTeX by app%save_plot and by its menu, headless.
!<
!< szaghi/figure#17 3.3. One plot ('Saved'): a line and a scatter. `app%save_plot` writes it as `.svg`, `.pdf` and
!< `.tex` (with its graphics' `.pdf`; its own name, not the PDF save's), after `enable_plot_saves` (before it: refused,
!< `FIG_ERR_STATE`), each answered once by `plot_result` on the frame that drew the plot; the files
!< hold an SVG, a PDF (`%PDF` ... `%%EOF`) and a LaTeX picture. Refused: an unknown extension and an empty title
!< (`FIG_ERR_ARGUMENT`), a second save while one waits (`FIG_ERR_STATE`); a title no plot has fails within two frames
!< (`FIG_ERR_FAILED`, the reason given). A digital signal is reported as not saved. The plot's menu (a right click,
!< Settings > Save as SVG) writes `Saved.svg` in the current folder and notifies it (the file removed after). The files
!< stay in build/test_save_plot for the gate's `pdfinfo` and foresight's `check_cairolatex.py`.
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK, ig_begin, ig_end, &
                   ig_set_next_window, ip_begin_plot, ip_digital, ip_end_plot, ip_line, ip_scatter
use figure_testing, only : test_item_click, test_mouse_button, test_mouse_move
use figure_foresight, only : enable_plot_saves
use, intrinsic :: iso_c_binding, only : c_char, c_int, c_null_char

implicit none
interface
#ifdef _WIN32
   function c_mkdir(path) result(r) bind(C, name='_mkdir')
   !< Make a folder (MSVCRT).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Folder, NUL-terminated.
   integer(c_int)                     :: r       !< 0 on success.
   endfunction c_mkdir
#else
   function c_mkdir(path, mode) result(r) bind(C, name='mkdir')
   !< Make a folder (POSIX).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Folder, NUL-terminated.
   integer(c_int), value              :: mode    !< Permissions.
   integer(c_int)                     :: r       !< 0 on success.
   endfunction c_mkdir
#endif
endinterface
character(len=*), parameter   :: DIR = 'build/test_save_plot' !< Where the files go.
integer(int32),   parameter   :: N = 400_int32 !< Points.
character(len=16), parameter  :: OUTPUTS(7) = [character(len=16) :: 'saved.svg', 'saved.pdf', 'saved-latex.tex', &
                                              'saved-latex.pdf', 'twice.svg', 'digital.svg', 'nowhere.svg'] !< Files.
type(app_object)              :: app          !< Application.
real(real64)                  :: x(N), y(N)   !< The line.
character(len=:), allocatable :: path, msg    !< A result.
character(len=:), allocatable :: list(:)      !< Notifications.
logical                       :: done         !< Answered.
integer(int32)                :: i, st, fails, fr !< Counter, status, failures, frame.

do i = 1_int32, N
   x(i) = real(i, real64) * 0.05_real64
   y(i) = sin(x(i)) * exp(-x(i) / 10.0_real64)
enddo
call make_dir('build')
call make_dir(DIR)
call remove('Saved.svg')
do i = 1_int32, size(OUTPUTS) ! (foresight renames its .tmp over a file: Windows refuses when the file exists)
   call remove(DIR//'/'//trim(OUTPUTS(i)))
enddo
fails = 0_int32
call app%init_headless(800_int32, 600_int32)
call app%save_plot('Saved', DIR//'/saved.svg', stat=st)
call check(st == FIG_ERR_STATE, 'no save before enable_plot_saves')
call enable_plot_saves()
call frame(.false.)
! the three formats, each answered once
call save_one(DIR//'/saved.svg', '<svg')
call save_one(DIR//'/saved.pdf', '%PDF')
call save_one(DIR//'/saved-latex.tex', achar(92)//'begin{picture}')
call check(holds(DIR//'/saved-latex.pdf', '%PDF'), "the LaTeX picture's graphics written")
! refusals
call app%save_plot('Saved', DIR//'/saved.png', stat=st)
call check(st == FIG_ERR_ARGUMENT, 'an unknown extension refused')
call app%save_plot('', DIR//'/x.svg', stat=st)
call check(st == FIG_ERR_ARGUMENT, 'an empty title refused')
call app%save_plot('Saved', DIR//'/twice.svg', stat=st)
call check(st == FIG_OK, 'a save asked')
call app%save_plot('Saved', DIR//'/again.svg', stat=st)
call check(st == FIG_ERR_STATE, 'a second save while one waits refused')
call frame(.false.)
call app%plot_result(path, done, msg, st)
call check(done .and. st == FIG_OK .and. path == DIR//'/twice.svg', 'the waiting save answered')
! a title no plot has
call app%save_plot('Nowhere', DIR//'/nowhere.svg', stat=st)
done = .false.
do fr = 1_int32, 4_int32
   call frame(.false.)
   call app%plot_result(path, done, msg, st)
   if (done) exit
enddo
call check(done .and. st == FIG_ERR_FAILED .and. index(msg, 'Nowhere') > 0, 'a plot never drawn fails: '//msg)
! what is not saved is reported
call app%save_plot('Saved', DIR//'/digital.svg', stat=st)
call frame(.true.)
call app%plot_result(path, done, msg, st)
call check(done .and. st == FIG_OK .and. index(msg, 'digital') > 0, 'the digital signal reported: '//msg)
! the plot's menu: right click, Settings, Save as SVG
call test_mouse_move(200.0_real64, 150.0_real64)
call frame(.false.)
call test_mouse_button(.true., 'right')
call frame(.false.)
call test_mouse_button(.false., 'right')
do fr = 1_int32, 4_int32 ! the popup sized on its first frame, shown on the next
   call frame(.false.)
enddo
call test_item_click('Settings')
call frame(.false.)
call frame(.false.)
call frame(.false.)
call test_item_click('Save as SVG')
do fr = 1_int32, 5_int32
   call frame(.false.)
enddo
call check(exists('Saved.svg'), "the menu wrote Saved.svg")
call check(holds('Saved.svg', '<svg'), 'Saved.svg is an SVG')
call app%notifications(list)
call check(any(index(list, 'Saved Saved.svg') > 0), 'the menu notified the save')
call remove('Saved.svg')
call app%destroy()
if (fails > 0_int32) then
   write(output_unit, '(A,I0,A)') 'figure_test_save_plot: ', fails, ' check(s) failed'
   error stop 1
endif
write(output_unit, '(A)') 'figure_test_save_plot: all checks passed'

contains
   subroutine make_dir(path)
   !< A folder made, if it does not exist (the C library's mkdir: no shell, the same on Windows).
   character(len=*), intent(in) :: path !< Folder.
   integer(c_int)               :: r    !< Status (an existing folder: not 0, ignored).

#ifdef _WIN32
   r = c_mkdir(path//c_null_char)
#else
   r = c_mkdir(path//c_null_char, int(o'755', c_int))
#endif
   endsubroutine make_dir

   subroutine frame(digital)
   !< A frame: the plot (with a digital signal when asked).
   logical, intent(in) :: digital !< Add a digital signal.

   if (.not. app%next_frame()) error stop 'figure_test_save_plot: next_frame returned false in headless mode'
   call ig_set_next_window(0.0_real64, 0.0_real64, 800.0_real64, 600.0_real64)
   if (ig_begin('Plots')) then
      if (ip_begin_plot('Saved', 760.0_real64, 540.0_real64)) then
         call ip_line('damped', x, y)
         call ip_scatter('every 20th', x(1:N:20), y(1:N:20))
         if (digital) call ip_digital('bits', x(1:20), [(real(mod(i, 2_int32), real64), i = 1_int32, 20_int32)])
         call ip_end_plot()
      endif
   endif
   call ig_end()
   endsubroutine frame

   subroutine save_one(file, head)
   !< A save asked, answered once on the next frame, the file holding `head`.
   character(len=*), intent(in) :: file !< File.
   character(len=*), intent(in) :: head !< Text it holds.

   call app%save_plot('Saved', file, stat=st)
   call check(st == FIG_OK, 'save_plot '//file)
   call frame(.false.)
   call app%plot_result(path, done, msg, st)
   call check(done .and. st == FIG_OK .and. path == file, file//' answered (msg: '//msg//')')
   call app%plot_result(path, done, msg, st)
   call check(.not. done, file//' answered once')
   call check(holds(file, head), file//' holds '//head)
   if (head == '%PDF') call check(holds(file, '%%EOF'), file//' ends')
   endsubroutine save_one

   function exists(file) result(yes)
   !< A file exists.
   character(len=*), intent(in) :: file !< File.
   logical                      :: yes  !< It does.

   inquire(file=file, exist=yes)
   endfunction exists

   function holds(file, text) result(yes)
   !< A file holds `text`.
   character(len=*), intent(in)  :: file !< File.
   character(len=*), intent(in)  :: text !< Text.
   logical                       :: yes  !< It does.
   character(len=:), allocatable :: s    !< Its bytes.
   integer                       :: u, n, ios !< Unit, size, status.

   yes = .false.
   open(newunit=u, file=file, access='stream', form='unformatted', status='old', iostat=ios)
   if (ios /= 0) return
   inquire(unit=u, size=n)
   if (n > 0) then
      allocate(character(len=n) :: s)
      read(u, iostat=ios) s
      yes = ios == 0 .and. index(s, text) > 0
   endif
   close(u)
   endfunction holds

   subroutine remove(file)
   !< A file removed, if it exists.
   character(len=*), intent(in) :: file !< File.
   integer                      :: u, ios !< Unit, status.

   open(newunit=u, file=file, status='old', iostat=ios)
   if (ios == 0) close(u, status='delete')
   endsubroutine remove

   subroutine check(cond, what)
   !< A check: a failure written and counted.
   logical,          intent(in) :: cond !< Passed.
   character(len=*), intent(in) :: what !< What.

   if (cond) return
   fails = fails + 1_int32
   write(output_unit, '(A)') 'FAIL: '//what
   endsubroutine check
endprogram figure_test_save_plot
