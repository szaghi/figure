!< figure_test_plot_frame_rest, the Fortran plot frame's series cache, device lines and last item colour, as recorded.
program figure_test_plot_frame_rest
!< figure_test_plot_frame_rest, the Fortran plot frame's series cache, device lines and last item colour, as recorded.
!<
!< szaghi/figure#15 P11, the rest, P27 (K12). Cases drawn by the Fortran frame on NF frames in one headless window,
!< then 40 frames apart. Checked against the values recorded from the frame where it equalled ImPlot's
!< (figure_test_expect): the ranges of every frame, to the bit, the last picture (|d| <= 2 on every channel, no pixel
!< failing), and:
!<
!< 1. the series cache (`pf_cache_next_item`): a 400 000-point line and a shaded area drawn on every frame, their data
!<    changed on the first frame only: the caches built and reused as many times as ImPlot's side of FIGURE built
!<    and reused them (`pf_cache_counts`, recorded);
!< 2. lines of arrays "on a device" (`pf_line_device`: in these modes FUNDAL's CPU mode, the device is the host): a
!<    400 000-point series decimated there, a short unsorted one copied whole, single and double precision;
!< 3. `pf_last_item_color`: after a line of a given colour, that colour as Dear ImGui packs and unpacks it; after a
!<    hidden item, its colour; zeros after the plot's end (checked against those values, not recorded).
!<
!< Under OpenACC (tests-nvf-acc) case 2 draws no device line (figure_test_plot_frame_device draws them on the GPU), so
!< its data are `figure_test_plot_frame_rest_acc.*`, recorded with that mode.
!<
!< The captures are `figure_test_plot_frame_rest.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_end_plot, pf_hide_next_item, pf_last_item_color, pf_plot_limits, &
                              pf_setup_axes_limits
use figure_plot_items, only : pf_cache_counts, pf_cache_next_item, pf_line, pf_line_device, pf_shaded, pf_spec
use figure_test_expect, only : expect, expect_done, expect_init
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 3_int32    !< Cases.
integer(int32), parameter :: NF = 4_int32       !< Frames of a case.
integer(int32), parameter :: NBIG = 400000_int32 !< Points of a long series.
real(real64),   parameter :: C1(4) = [0.91_real64, 0.40_real64, 0.30_real64, 1.0_real64] !< A colour.
real(real64),   parameter :: C2(4) = [0.30_real64, 0.62_real64, 0.85_real64, 0.8_real64] !< Another.
type(app_object)          :: app                !< Application.
real(real64), allocatable :: xb(:), yb(:), yb2(:) !< Long series.
real(real32), allocatable :: xb32(:), yb32(:)   !< ... single precision.
real(real64)              :: xu(7), yu(7)       !< A short unsorted series.
integer(int64)            :: counts(2)          !< Cache builds, hits of a case.
integer(int64)            :: b0, h0             !< Counters before a case.
real(real64)              :: lim(4, NF)         !< Ranges per frame.
logical                   :: colours_ok         !< pf_last_item_color's checks.
logical                   :: ok                 !< The recorded checks passed.
integer(int32)            :: cs, f, s, i        !< Case, frame, status, counter.

#if defined DEV_OAC
call expect_init('figure_test_plot_frame_rest_acc') ! case 2 has no device lines there: data of their own
#endif
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
allocate(xb(NBIG), yb(NBIG), yb2(NBIG), xb32(NBIG), yb32(NBIG))
do i = 1_int32, NBIG
   xb(i) = 1.0_real64 + real(i - 1_int32, real64) * 1.0e-4_real64
   yb(i) = sin(xb(i) * 3.0_real64) + 0.3_real64 * sin(xb(i) * 401.0_real64)
   yb2(i) = yb(i) - 0.4_real64
enddo
xb32 = real(xb, real32)
yb32 = real(yb, real32) * 0.5_real32
xu = [5.0_real64, 1.0_real64, 30.0_real64, 12.0_real64, 22.0_real64, 8.0_real64, 40.0_real64]
yu = [0.5_real64, -1.0_real64, 1.2_real64, 0.1_real64, -0.6_real64, 0.9_real64, 0.0_real64]
colours_ok = .true.
do cs = 1_int32, NCASE
   lim = 0.0_real64
   call pf_cache_counts(b0, h0)
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_rest: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('plot frame rest', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(cs, f)
      call ig_end()
      if (f == NF) call test_capture(picture(cs), s)
   enddo
   call pf_cache_counts(counts(1), counts(2))
   counts = counts - [b0, h0]
   do i = 1_int32, 40_int32 ! the cases apart
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_rest: next_frame returned false headless'
   enddo
   call expect_case(cs)
enddo
call app%destroy()
call expect_done(ok)
if (.not. colours_ok) write(output_unit, '(A)') 'figure_test_plot_frame_rest: pf_last_item_color failed'
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok .and. colours_ok
if (.not. (ok .and. colours_ok)) error stop 1

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's ranges, the cache's counts, the picture.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr    !< Frame.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' ranges'
      call expect_close(trim(label), lim(:, fr))
   enddo
   write(label, '(A,I0,A)') 'case ', k, ' cache builds, hits'
   call expect(trim(label), int(counts, int32))
   write(label, '(A,I0,A)') 'case ', k, ' picture'
   call expect_capture(trim(label), picture(k))
   endsubroutine expect_case

   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k, fr  !< Case, frame.
   real(real64)               :: got(4) !< A last item colour.
   character(len=8)           :: tag    !< The plot's ID.

   write(tag, '(A,I0)') '##re', k
   if (.not. pf_begin_plot(trim(tag), width=600.0_real64, height=400.0_real64)) return
   select case (k)
   case (1_int32)
      call pf_setup_axes_limits(1.0_real64, 41.0_real64, -2.0_real64, 2.0_real64, always=.true.)
      call pf_cache_next_item(changed=fr == 1_int32)
      call pf_line('cached line', xb, yb, spec=pf_spec(line_color=C1))
      call pf_cache_next_item(changed=fr == 1_int32)
      call pf_shaded('cached area', xb, yb, yb2, spec=pf_spec(fill_color=C2, fill_alpha=0.4_real64))
   case (2_int32)
      call pf_setup_axes_limits(0.0_real64, 42.0_real64, -2.0_real64, 2.0_real64, always=.true.)
#if !defined DEV_OAC
      ! host arrays as device arrays: FUNDAL's CPU mode only (under OpenACC, figure_test_plot_frame_device's GPU lines)
      call pf_line_device('device', xb, yb, spec=pf_spec(line_color=C1))
      call pf_line_device('device r32', xb32, yb32, spec=pf_spec(line_color=C2))
      call pf_line_device('unsorted', xu, yu)
#endif
   case default
      call pf_setup_axes_limits(0.0_real64, 42.0_real64, -2.0_real64, 2.0_real64, always=.true.)
      call pf_line('first', xu, yu, spec=pf_spec(line_color=C1))
      got = pf_last_item_color()
      colours_ok = colours_ok .and. all(got == packed(C1))
      call pf_hide_next_item()
      call pf_line('hidden', xu, yu * 0.5_real64, spec=pf_spec(line_color=C2))
      got = pf_last_item_color()
      colours_ok = colours_ok .and. all(got == packed(C2))
   endselect
   call pf_plot_limits(lim(1, fr), lim(2, fr), lim(3, fr), lim(4, fr), 'x1', 'y1')
   call pf_end_plot()
   if (k == 3_int32) then
      got = pf_last_item_color()
      colours_ok = colours_ok .and. all(got == 0.0_real64)
      if (.not. colours_ok) write(output_unit, '(A,4F12.8)') 'last item colour ', got
   endif
   endsubroutine draw_case

   pure function packed(c) result(v)
   !< A colour as Dear ImGui packs it (`ColorConvertFloat4ToU32`) and unpacks it (`ColorConvertU32ToFloat4`).
   real(real64), intent(in) :: c(4) !< RGBA.
   real(real64)             :: v(4) !< Through the bytes.
   integer(int32)           :: k    !< Channel.
   integer(int32)           :: b    !< Byte.

   do k = 1_int32, 4_int32
      b = int(min(max(real(c(k), real32), 0.0_real32), 1.0_real32) * 255.0_real32 + 0.5_real32, int32)
      v(k) = real(real(b, real32) * (1.0_real32 / 255.0_real32), real64)
   enddo
   endfunction packed

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_rest.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_rest
