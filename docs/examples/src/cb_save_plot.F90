!< cb_save_plot, reference example: a plot saved for a paper, as SVG, PDF and LaTeX (window mode; --check headless).
program cb_save_plot
!< cb_save_plot, reference example: a plot saved for a paper, as SVG, PDF and LaTeX (window mode; --check headless).
!<
!< A damped oscillation with its envelope. The button "Save for the paper" asks `app%save_plot` for the three formats,
!< one after the other: each is copied on the next frame that draws the plot (every point, the zoom as shown) and laid
!< out by foresight; `app%plot_result` gives each outcome once. The plot's own menu (right click, Settings) saves it too.
!< `enable_plot_saves` (module figure_foresight) enables both, once.
!< `cb_save_plot --check` opens no window: it saves the three files and prints what was written.
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : app_object, FIG_OK, figure_last_error, ig_begin, ig_button, ig_end, ig_same_line, &
                   ig_set_next_window, ig_text, ip_begin_plot, ip_end_plot, ip_line, ip_setup_axes, ip_shaded
use figure_foresight, only : enable_plot_saves

implicit none
integer(int32),   parameter   :: N = 500_int32 !< Samples.
character(len=*), parameter   :: FILES(3) = [character(len=16) :: 'damped.svg', 'damped.pdf', 'damped-latex.tex'] !< Formats.
type(app_object)              :: app           !< Application.
real(real64)                  :: t(N), x(N), e(N) !< Time, signal, envelope.
character(len=:), allocatable :: written, note !< A file written, what was not saved.
character(len=120)            :: message = ''  !< The last outcome, shown.
character(len=16)             :: arg           !< The command's argument.
integer(int32)                :: next = 0_int32 !< The next format to save (0: none).
integer(int32)                :: i, stat       !< Counter, status.
logical                       :: done          !< An outcome came.
logical                       :: check         !< Headless self-test.

t = [(0.04_real64 * (i - 1), i = 1_int32, N)]
e = exp(-0.15_real64 * t)
x = e * sin(2.0_real64 * t)
call get_command_argument(1, arg)
check = trim(arg) == '--check'
if (check) then
   call app%init_headless(720_int32, 480_int32)
   next = 1_int32
else
   call app%init('FIGURE: save a plot for a paper', 760_int32, 520_int32)
endif
!region enable
call enable_plot_saves()                                        ! app%save_plot and the plots' menu (links foresight)
!endregion enable
done = .false.
do while (app%next_frame())
   call ig_set_next_window(10.0_real64, 10.0_real64, 740.0_real64, 500.0_real64)
   if (ig_begin('Oscillation')) then
      if (ig_button('Save for the paper') .and. next == 0_int32) next = 1_int32
      call ig_same_line()
      call ig_text(trim(message))
      if (ip_begin_plot('Damped oscillation', height=-1.0_real64)) then
         call ip_setup_axes('t [s]', 'x [m]')
         call ip_shaded('envelope', t, -e, e)
         call ip_line('x', t, x)
         call ip_end_plot()
      endif
      !region save
      if (next > 0_int32) then                                  ! a format to save, and none waiting
         call app%save_plot('Damped oscillation', trim(FILES(next)), stat=stat)
         next = -next                                           ! asked: wait for its outcome
      endif
      call app%plot_result(written, done, note, stat)           ! every frame: done once, after the write
      if (done) then
         if (stat == FIG_OK) then
            message = 'saved '//written
         else
            message = figure_last_error()                       ! the file cannot be written
         endif
         next = -next + 1_int32                                 ! the next format
         if (next > size(FILES)) next = 0_int32
      endif
      !endregion save
      if (check .and. done) print '(A)', trim(message)
   endif
   call ig_end()
   if (check .and. next == 0_int32 .and. done) exit             ! --check: the three saved
enddo
call app%destroy()
!run cb_save_plot ./cb_save_plot --check
endprogram cb_save_plot
