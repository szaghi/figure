!< figure_test_gizmo_gradient_field, a field drawn after the gradient editor (`ig_gradient_edit`) on both paths.
program figure_test_gizmo_gradient_field
!< figure_test_gizmo_gradient_field, a field drawn after the gradient editor (`ig_gradient_edit`) on both paths.
!<
!< szaghi/figure#15 G3. docs/examples/src/cb_gradient.F90's window (the editor of cool-warm, a 121 x 121 field drawn
!< with it, its legend), first by FIGURE's current path (`figure_implot_ref`: native/figure_colormap.cpp's editor over
!< ImGradient, native/figure_field.cpp's field, ImPlot), then by FIGURE's API on the Fortran path (figure_gradient_edit,
!< figure_plot_field, the Fortran plot frame), 40 frames apart, with the same scripted input: the middle stop dragged
!< right, another stop selected by a click, a click on the strip (nothing). Checked on every frame, to the bit: whether
!< the editor reported a change, and the colour of every value of the field (native `fig_field_pixel` against
!< `test_field_pixel`); the pictures of four frames at FIGURE's oracle rule (|d| <= 2, no pixel failing), the first
!< before any input. Each side in a window of its own (the same title): an editor keeps its selection in its window's
!< storage.
!<
!< The pictures are what the colours alone do not show: the field's texture sampled nearest (`ip_field_image`'s
!< texture is not smooth), between the sampler callbacks the plot's image item puts on the plot's draw list. The
!< editor draws its stops in a child window; the plot's first item used to put the "texture's own filter" callback on
!< that child's list (the last bound), so the field was sampled linearly after an editor (cb_gradient's recording).
!<
!< The pictures are `figure_test_gizmo_gradient_field.*.png.tmp`, removed at the end (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, int64, real64, output_unit
use figure, only : app_object, figure_last_error, ig_begin, ig_end, ig_gradient_edit, ig_same_line, &
                   ig_set_next_window, ip_begin_plot, ip_colormap, ip_colormap_legend, ip_end_plot, ip_field_image
use figure_c_native, only : fig_field_pixel
use figure_implot_ref, only : ref_begin_plot => ip_begin_plot, ref_colormap => ip_colormap,                    &
                              ref_colormap_legend => ip_colormap_legend, ref_colormap_stops => ip_colormap_stops, &
                              ref_end_plot => ip_end_plot, ref_field_image => ip_field_image,                  &
                              ref_gradient_edit => ig_gradient_edit
use figure_testing, only : test_capture, test_compare_image, test_field_pixel, test_item_rect, test_mouse_button, &
                           test_mouse_move

implicit none
integer(int32), parameter :: N = 121_int32       !< Values a side of the field.
integer(int32), parameter :: NF = 24_int32       !< Frames per side.
integer(int32), parameter :: SHOTS(4) = [1_int32, 12_int32, 17_int32, 24_int32] !< Frames pictured.
type(app_object)          :: app                 !< Application.
real(real64), target      :: p(N, N)             !< cb_gradient's field, in [-1, 1].
real(real64)              :: col(3, N, N, NF, 2) !< The field's colours per frame and side [0-255].
logical                   :: edited(NF, 2)       !< The editor reported a change, per frame and side.
real(real64)              :: rx, ry, rw, rh      !< The stops' row (`##points`) [pixels].
real(real64)              :: mid, other          !< The middle stop's and another stop's positions.
logical                   :: test_passed(3)      !< Changes, colours, pictures.
integer(int32)            :: f, sd, i, j, st     !< Frame, side, counters, status.
character(len=16)         :: keep                !< FIGURE_TEST_KEEP.

do j = 1_int32, N
   do i = 1_int32, N
      p(i, j) = cos(3.0_real64 * (-1.0_real64 + (i - 1) * (2.0_real64 / (N - 1)))) * &
                sin(2.0_real64 * (-1.0_real64 + (j - 1) * (2.0_real64 / (N - 1))))
   enddo
enddo
call app%init_headless(620_int32, 600_int32)
call test_mouse_move(-100.0_real64, -100.0_real64)
test_passed = .true.
edited = .false.
col = 0.0_real64
do sd = 1_int32, 2_int32 ! 1 the current path's (native), 2 the Fortran path's
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_gizmo_gradient_field: next_frame returned false headless'
      call draw(sd, f)
      if (any(SHOTS == f)) call test_capture(picture(f, sd), st)
      call colours(sd, f)
      if (sd == 1_int32 .and. f == 2_int32) call layout() ! the items of frame 1 (the last one drawn)
      call pointer(f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! the last picture written, a double click's time past
      if (.not. app%next_frame()) error stop 'figure_test_gizmo_gradient_field: next_frame returned false headless'
   enddo
enddo
call app%destroy()
do f = 1_int32, NF
   if (edited(f, 1) .neqv. edited(f, 2)) then
      test_passed(1) = .false.
      write(output_unit, '(A,I0,A,2L2)') 'frame ', f, ': the editor reported a change (ref, fortran):', edited(f, :)
   endif
   if (any(col(:, :, :, f, 1) /= col(:, :, :, f, 2))) then
      test_passed(2) = .false.
      write(output_unit, '(A,I0,A,F6.1,A)') 'frame ', f, ': the field''s colours differ, by ', &
                                            maxval(abs(col(:, :, :, f, 1) - col(:, :, :, f, 2))), ' of 255 at most'
   endif
enddo
if (count(edited(:, 1)) == 0_int32) then ! the input edited the map (no test for nothing)
   test_passed(1) = .false.
   write(output_unit, '(A)') 'the input changed nothing'
endif
if (all(col(:, :, :, SHOTS(1), 1) == col(:, :, :, NF, 1))) then ! the field followed the edit
   test_passed(2) = .false.
   write(output_unit, '(A)') 'the field kept its colours through the edit'
endif
do i = 1_int32, size(SHOTS)
   test_passed(3) = test_passed(3) .and. pictures_equal(SHOTS(i))
enddo
call get_environment_variable('FIGURE_TEST_KEEP', keep)
if (len_trim(keep) == 0) call remove_files()

write(output_unit, '(A,*(L2))') 'figure_test_gizmo_gradient_field checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine draw(side, fr)
   !< cb_gradient's window by a side on a frame: the editor, the field and its legend.
   integer(int32), intent(in) :: side, fr !< Side, frame.
   logical                    :: changed  !< The map changed.

   call ig_set_next_window(10.0_real64, 10.0_real64, 600.0_real64, 580.0_real64)
   if (ig_begin(trim(merge('Colormap##ref    ', 'Colormap##fortran', side == 1_int32)))) then ! the editors' storage apart
      if (side == 1_int32) then
         changed = ref_gradient_edit('stops', 'cool-warm', width=-90.0_real64)
         if (ref_begin_plot('pressure', width=480.0_real64, height=440.0_real64, equal=.true.)) then
            call ref_field_image('p', p, -1.0_real64, 1.0_real64, -1.0_real64, 1.0_real64, &
                                 colormap=ref_colormap('cool-warm'), vmin=-1.0_real64, vmax=1.0_real64)
            call ref_end_plot()
         endif
         call ig_same_line()
         call ref_colormap_legend('p', ref_colormap('cool-warm'), -1.0_real64, 1.0_real64, height=440.0_real64)
      else
         changed = ig_gradient_edit('stops', 'cool-warm', width=-90.0_real64)
         if (ip_begin_plot('pressure', width=480.0_real64, height=440.0_real64, equal=.true.)) then
            call ip_field_image('p', p, -1.0_real64, 1.0_real64, -1.0_real64, 1.0_real64, &
                                colormap=ip_colormap('cool-warm'), vmin=-1.0_real64, vmax=1.0_real64)
            call ip_end_plot()
         endif
         call ig_same_line()
         call ip_colormap_legend('p', ip_colormap('cool-warm'), -1.0_real64, 1.0_real64, height=440.0_real64)
      endif
      edited(fr, side) = changed
   endif
   call ig_end()
   endsubroutine draw

   subroutine colours(side, fr)
   !< The colour of every value of the field as a side coloured it last [0-255].
   integer(int32), intent(in) :: side, fr !< Side, frame.
   real(c_float)              :: c(4)     !< Native colour.
   real(real64)               :: d(4)     !< Fortran colour.
   integer(int32)             :: a, b, s  !< Counters, status.

   do b = 1_int32, N
      do a = 1_int32, N
         if (side == 1_int32) then
            s = int(fig_field_pixel('p', 1_c_int, int(a, c_int), int(b, c_int), c), int32)
            col(:, a, b, fr, side) = real(c(1:3), real64) * 255.0_real64
         else
            call test_field_pixel('p', a, b, d, s)
            col(:, a, b, fr, side) = d(1:3) * 255.0_real64
         endif
         if (s /= 0_int32) error stop 'figure_test_gizmo_gradient_field: no colour of the field'
      enddo
   enddo
   endsubroutine colours

   subroutine layout()
   !< The stops' row and the positions of the middle stop and of the one before it (the same on both sides).
   real(real64), allocatable :: pos(:), rgb(:,:) !< The map's stops.
   integer(int32)            :: s                !< Status.

   if (.not. test_item_rect('##points', rx, ry, rw, rh)) error stop 'figure_test_gizmo_gradient_field: no stops row'
   call ref_colormap_stops('cool-warm', pos, rgb, s)
   if (s /= 0_int32 .or. size(pos) < 4) error stop 'figure_test_gizmo_gradient_field: no stops'
   mid = pos((size(pos) + 1) / 2)
   other = pos((size(pos) + 1) / 2 - 2)
   endsubroutine layout

   pure function stop_x(t) result(x)
   !< The centre of the square of a stop at t (ImGradient's `DrawPoint`) [pixels].
   real(real64), intent(in) :: t !< Position.
   real(real64)             :: x !< Abscissa.

   x = rx + t * (rw - rh) + 0.5_real64 * rh
   endfunction stop_x

   subroutine pointer(fr)
   !< The input after frame fr, the same on both sides.
   integer(int32), intent(in) :: fr !< Frame.
   real(real64)               :: cy !< The stops' row's middle.

   cy = ry + 0.5_real64 * rh
   select case (fr)
   case (2_int32)
      call test_mouse_move(stop_x(mid), cy)
   case (3_int32)
      call test_mouse_button(.true.)
   case (5_int32:8_int32) ! dragged right, 9 pixels a frame
      call test_mouse_move(stop_x(mid) + 9.0_real64 * real(fr - 4_int32, real64), cy)
   case (10_int32)
      call test_mouse_button(.false.)
   case (13_int32) ! another stop selected
      call test_mouse_move(stop_x(other), cy)
   case (14_int32)
      call test_mouse_button(.true.)
   case (15_int32)
      call test_mouse_button(.false.)
   case (18_int32) ! the strip: nothing
      call test_mouse_move(rx + 0.3_real64 * rw, ry - 0.5_real64 * rh)
   case (19_int32)
      call test_mouse_button(.true.)
   case (20_int32)
      call test_mouse_button(.false.)
   endselect
   endsubroutine pointer

   function pictures_equal(fr) result(ok)
   !< A frame's pictures of both sides equal at the oracle's rule.
   integer(int32), intent(in) :: fr  !< Frame.
   logical                    :: ok  !< Equal.
   integer(int64)             :: nf_ !< Pixels that failed.
   integer(int32)             :: s   !< Status.

   ok = test_compare_image(picture(fr, 2_int32), picture(fr, 1_int32), threshold=2_int32, max_failed=0_int32, &
                           failed=nf_, stat=s)
   if (.not. ok) write(output_unit, '(A,I0,A,I0,A,A)') 'frame ', fr, ': ', nf_, ' pixels failed: ', figure_last_error()
   endfunction pictures_equal

   function picture(fr, side) result(name)
   !< A frame's picture by a side.
   integer(int32), intent(in)    :: fr, side !< Frame, side.
   character(len=:), allocatable :: name     !< File name.
   character(len=8)              :: tag      !< The frame's number.

   write(tag, '(I0)') fr
   if (side == 2_int32) then
      name = 'figure_test_gizmo_gradient_field.'//trim(tag)//'.fortran.png.tmp'
   else
      name = 'figure_test_gizmo_gradient_field.'//trim(tag)//'.ref.png.tmp'
   endif
   endfunction picture

   subroutine remove_files()
   !< The pictures removed (and a mismatch's .new.png and .diff.png, left only on a failure).
   integer(int32) :: k, s !< Shot, side.

   do k = 1_int32, size(SHOTS)
      do s = 1_int32, 2_int32
         call remove(picture(SHOTS(k), s))
      enddo
   enddo
   endsubroutine remove_files

   subroutine remove(name)
   !< A file removed if it exists.
   character(len=*), intent(in) :: name   !< File.
   integer(int32)               :: u, ios !< Unit, status.

   open(newunit=u, file=name, status='old', iostat=ios)
   if (ios == 0) close(u, status='delete')
   endsubroutine remove
endprogram figure_test_gizmo_gradient_field
