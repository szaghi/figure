!< cb_foresight, cookbook: a gnuplot figure in a window (foresight's figure_object drawn by FIGURE).
program cb_foresight
!< cb_foresight, cookbook: a gnuplot figure in a window (foresight's figure_object drawn by FIGURE).
!<
!< A residual history as a foresight figure: two series on a log axis, a title, axis labels and a key, built with
!< foresight's calls (gnuplot's `set` and `plot`) and drawn in a window by `ig_foresight`, at the space the window
!< gives it. The figure is laid out once and drawn again from what its page drew while nothing changes; the program
!< says when it changes (a button adds iterations). `cb_foresight --check` opens no window: it draws the figure over 60
!< frames with a `foresight_view`, resizes it, changes it, invalidates it, and prints how many times it was laid out.
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_button, ig_end, ig_set_next_window
!region uses
use figure_foresight, only : foresight_view, ig_foresight
use foresight, only : figure_object
!endregion uses
implicit none
type(app_object)          :: app     !< Application.
type(figure_object)       :: fig     !< The figure.
type(foresight_view)      :: view    !< Its view (--check).
integer(int32)            :: n       !< Iterations shown.
integer(int32)            :: frame   !< Frame (--check).
logical                   :: changed !< The figure changed on this frame.
character(len=16)         :: arg     !< Command argument.

n = 200_int32
call build(fig, n)
call get_command_argument(1, arg)
if (trim(arg) == '--check') then
   call app%init_headless(720_int32, 480_int32)
   !region view
   do frame = 1_int32, 60_int32
      if (.not. app%next_frame()) exit
      call ig_set_next_window(0.0_real64, 0.0_real64, 720.0_real64, 480.0_real64, always=.true.)
      if (ig_begin('Residuals')) call view%draw('history', fig, width=0.0_real64, height=0.0_real64)
      call ig_end()
   enddo
   write(output_unit, '(A,I0,A)') '60 frames: laid out ', view%renders, ' time(s)'
   !endregion view
   if (app%next_frame()) then
      call ig_set_next_window(0.0_real64, 0.0_real64, 600.0_real64, 400.0_real64, always=.true.)
      if (ig_begin('Residuals')) call view%draw('history', fig, width=0.0_real64, height=0.0_real64)
      call ig_end()
   endif
   write(output_unit, '(A,I0,A)') 'window resized: laid out ', view%renders, ' time(s)'
   n = 400_int32
   call build(fig, n)
   if (app%next_frame()) then
      call ig_set_next_window(0.0_real64, 0.0_real64, 600.0_real64, 400.0_real64, always=.true.)
      if (ig_begin('Residuals')) call view%draw('history', fig, width=0.0_real64, height=0.0_real64, changed=.true.)
      call ig_end()
   endif
   write(output_unit, '(A,I0,A)') 'figure changed: laid out ', view%renders, ' time(s)'
   call view%invalidate()
   if (app%next_frame()) then
      call ig_set_next_window(0.0_real64, 0.0_real64, 600.0_real64, 400.0_real64, always=.true.)
      if (ig_begin('Residuals')) call view%draw('history', fig, width=0.0_real64, height=0.0_real64)
      call ig_end()
   endif
   write(output_unit, '(A,I0,A)') 'view invalidated: laid out ', view%renders, ' time(s)'
   call view%release()
   call app%destroy()
   stop
endif
!run cb_foresight ./cb_foresight --check
call app%init('Residuals', 900_int32, 600_int32)
do while (app%next_frame())
   call ig_set_next_window(20.0_real64, 20.0_real64, 860.0_real64, 560.0_real64)
   if (ig_begin('Residuals')) then
      !region widget
      changed = ig_button('200 more iterations')
      if (changed) then
         n = n + 200_int32
         call build(fig, n)
      endif
      ! the figure in the space left, laid out again when that space or the figure changes
      call ig_foresight('history', fig, width=0.0_real64, height=0.0_real64, changed=changed)
      !endregion widget
   endif
   call ig_end()
enddo
call app%destroy()

contains
   subroutine build(fig, n)
   !< The figure of the first `n` iterations: two residuals decaying with a ripple, on a log axis.
   !region build
   type(figure_object), intent(inout) :: fig   !< The figure.
   integer(int32),      intent(in)    :: n     !< Iterations.
   real(real64)                       :: it(n) !< Iteration.
   integer(int32)                     :: i     !< Counter.

   it = [(real(i, real64), i = 1_int32, n)]
   call fig%init()
   call fig%set_title('Residuals')
   call fig%set_xlabel('iteration')
   call fig%set_ylabel('residual')
   call fig%set_logscale('y')
   call fig%set_grid()
   call fig%set_key(position='top right', box=.true.)
   call fig%plot(it, exp(-it / 90.0_real64) * (1.0_real64 + 0.3_real64 * sin(it / 7.0_real64)), title='continuity', &
                 with='lines', lw=2.0_real64)
   call fig%plot(it, 0.3_real64 * exp(-it / 120.0_real64), title='momentum', with='lines', lw=2.0_real64, dt=2)
   !endregion build
   endsubroutine build
endprogram cb_foresight
