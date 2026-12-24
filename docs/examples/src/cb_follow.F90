!< cb_follow, cookbook: follow a solver's log with a gnuplot script (a foresight figure run again as its data grow).
program cb_follow
!< cb_follow, cookbook: follow a solver's log with a gnuplot script (a foresight figure run again as its data grow).
!<
!< A pretend solver appends a row of residuals to `cb_follow.dat` every 5 frames; the gnuplot script `cb_follow.gp`
!< plots them on a log axis. `view%script` runs the script once, `view%show` draws its figure and runs it again when
!< the script or its data change (looked at every 0.25 s), the zoom following the newest rows. `cb_follow --check`
!< opens no window: it appends rows while drawing headless and prints how often the script ran. The two files are
!< removed at the end.
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, figure_time, ig_begin, ig_end, ig_set_next_window, ig_text
use figure_foresight, only : foresight_view
implicit none
type(app_object)     :: app   !< Application.
type(foresight_view) :: view  !< The script's view.
integer(int32)       :: it    !< The solver's iteration.
integer(int32)       :: frame !< Frame.
real(real64)         :: t0    !< A time [s].
real(real64)         :: wrote !< When the solver wrote its last row [s].
logical              :: check !< --check: headless.
character(len=16)    :: arg   !< Command argument.

call get_command_argument(1, arg)
check = trim(arg) == '--check'
!region script
call write_script()
it = 0_int32
call solver_step(40_int32)
!endregion script
if (check) then
   call app%init_headless(900_int32, 600_int32)
else
   call app%init('Residuals', 900_int32, 600_int32)
endif
!region follow
call view%script('cb_follow.gp')
call view%follow('follow')
view%period = 0.25_real64
!endregion follow
frame = 0_int32
t0 = figure_time()
wrote = t0
!run cb_follow ./cb_follow --check
do while (app%next_frame())
   frame = frame + 1_int32
   ! the pretend solver, up to 400 iterations: a row every 5 frames (headless, --check: every tenth of a second,
   ! its frames being much faster than the script's period)
   if (it < 400_int32 .and. ((.not. check .and. mod(frame, 5_int32) == 0_int32) .or. &
                             (check .and. figure_time() - wrote >= 0.1_real64))) then
      call solver_step(1_int32)
      wrote = figure_time()
   endif
   call ig_set_next_window(20.0_real64, 20.0_real64, 860.0_real64, 560.0_real64)
   if (ig_begin('Residuals')) then
      !region show
      call ig_text('iteration '//itoa(it)//', script runs '//itoa(view%runs))
      call view%show('history', width=0.0_real64, height=0.0_real64)
      !endregion show
   endif
   call ig_end()
   if (check .and. figure_time() - t0 > 1.2_real64) exit
enddo
if (check) then
   write(output_unit, '(A,L1)') 'the script ran again as the rows came: ', view%runs > 2_int32 .and. it > 45_int32
   write(output_unit, '(A,L1)') 'laid out once a run: ', view%renders == view%runs
endif
call view%release()
call app%destroy()
call remove('cb_follow.gp')
call remove('cb_follow.dat')

contains
   subroutine write_script()
   !< The gnuplot script: the residuals of the log, on a log axis.
   integer(int32) :: u !< Unit.

   open(newunit=u, file='cb_follow.gp', status='replace', action='write')
   write(u, '(A)') 'set title "Residuals"; set xlabel "iteration"; set ylabel "residual"'
   write(u, '(A)') 'set logscale y; set grid; set key top right box'
   write(u, '(A)') "plot 'cb_follow.dat' u 1:2 w l lw 2 t 'continuity', '' u 1:3 w l lw 2 dt 2 t 'momentum'"
   close(u)
   endsubroutine write_script

   subroutine solver_step(n)
   !< `n` more iterations of the pretend solver, a row each in the log.
   integer(int32), intent(in) :: n    !< Iterations.
   integer(int32)             :: u, k !< Unit, iteration.
   real(real64)               :: x    !< Iteration.

   open(newunit=u, file='cb_follow.dat', position='append', action='write')
   do k = 1_int32, n
      it = it + 1_int32
      x = real(it, real64)
      write(u, '(I0,2(1X,ES13.5))') it, exp(-x / 90.0_real64) * (1.0_real64 + 0.3_real64 * sin(x / 7.0_real64)), &
                                    0.3_real64 * exp(-x / 120.0_real64)
   enddo
   close(u)
   endsubroutine solver_step

   function itoa(n) result(s)
   !< An integer, written.
   integer(int32), intent(in)    :: n !< Integer.
   character(len=:), allocatable :: s !< Its digits.
   character(len=12)             :: b !< Buffer.

   write(b, '(I0)') n
   s = trim(b)
   endfunction itoa

   subroutine remove(path)
   !< Delete a file.
   character(len=*), intent(in) :: path !< File.
   integer(int32)               :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete')
   endsubroutine remove
endprogram cb_follow
