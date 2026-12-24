!< cb_turn, cookbook: a foresight 3-D figure turned with the mouse.
program cb_turn
!< cb_turn, cookbook: a foresight 3-D figure turned with the mouse.
!<
!< A pressure field over a wing section as a pm3d surface with its contours (foresight's `splot`, built with its
!< calls through its script interpreter's `run_text`), drawn by `ig_foresight`: a drag with the left button turns it
!< (gnuplot's `set view`), the wheel scales it, a double click restores the view. `cb_turn --check` opens no window:
!< it drags across the figure headless and prints the view's angles.
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window
use figure_foresight, only : ig_foresight
use figure_testing, only : test_drag
use foresight, only : I4P, script_object
implicit none
type(app_object)              :: app    !< Application.
type(script_object)           :: sc     !< The figure's script.
character(len=:), allocatable :: iomsg  !< A script's message.
integer(I4P)                  :: iostat !< A script's status.
integer(int32)                :: frame  !< Frame.
logical                       :: check  !< --check: headless.
character(len=16)             :: arg    !< Command argument.

call get_command_argument(1, arg)
check = trim(arg) == '--check'
!region figure
call sc%init('cb_turn.svg')
call sc%run_text('set title "pressure"; set view 55, 35; set isosamples 40; set pm3d at s; set contour base'// &
                 new_line('a')//'set xrange [-2:2]; set yrange [-2:2]; set xlabel "x"; set ylabel "y"'//         &
                 new_line('a')//'splot exp(-(x**2 + 2*y**2)/2) * cos(2*x) w pm3d t "p"', iostat, iomsg)
!endregion figure
if (check) then
   call app%init_headless(900_int32, 640_int32)
else
   call app%init('A turning surface', 900_int32, 640_int32)
endif
frame = 0_int32
!run cb_turn ./cb_turn --check
do while (app%next_frame())
   frame = frame + 1_int32
   call ig_set_next_window(20.0_real64, 20.0_real64, 860.0_real64, 600.0_real64)
   if (ig_begin('Surface')) then
      !region widget
      call ig_foresight('surface', sc%figure, width=0.0_real64, height=0.0_real64)
      !endregion widget
   endif
   call ig_end()
   if (check .and. frame == 5_int32) call test_drag(450.0_real64, 340.0_real64, 530.0_real64, 380.0_real64)
   if (check .and. frame == 15_int32) exit
enddo
if (check) write(output_unit, '(A,2(F0.0,A))') 'after a drag of (80, 40) pixels: set view ', &
                                                sc%figure%panels(1)%view3d%rot_x, ', ', sc%figure%panels(1)%view3d%rot_z, ''
call app%destroy()
endprogram cb_turn
