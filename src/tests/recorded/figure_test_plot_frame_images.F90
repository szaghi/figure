!< figure_test_plot_frame_images, the Fortran plot frame's images and field images, as recorded.
program figure_test_plot_frame_images
!< figure_test_plot_frame_images, the Fortran plot frame's images and field images, as recorded.
!<
!< szaghi/figure#15 P11, group (d), P27 (K12). Each case is a plot of the Fortran frame (`pf_image`,
!< `pf_field_image`: figure_plot_field's colouring) drawn on NF frames in a headless window, 40 frames apart. Checked
!< against the values recorded where the frame equalled ImPlot through FIGURE's API (`ip_image`, `ip_field_image`:
!< native/figure_field.cpp's colouring; figure_test_expect): the ranges of X1-Y1 on every frame and the fields'
!< applied ranges to the bit, and the last pictures (|d| <= 2 on every channel, no pixel failing):
!<
!< 1. a 4 x 3 texture scaled up, nearest (the texture's own filter, `core_texture_sampling`);
!< 2. the same texture smooth (linear filtering);
!< 3. a field, linear, its range from the data, NaNs in a given colour;
!< 4. a field on a log scale (values <= 0 and NaN masked), vmin given, Jet;
!< 5. a field on a symlog scale across zero, single precision, Plasma;
!< 6. a 400 x 400 field on a log scale (the bit table: 160 000 values);
!< 7. the fit (no limits) of an image and a field;
!< 8. the cache: a field drawn on every frame of the case uploaded once (`changed` absent), then once more with
!<    `changed=.true.`;
!< 9. two windows, each a plot whose first item is the nearest texture, the right one ending with `ig_image`: the
!<    texture-filter callback before the plot's setup is locked goes to the window's list, as ImPlot's
!<    (`GetPlotDrawList`), not to the list figure_core bound last (the other window's, or the previous frame's, whose
!<    last command is then a callback: Dear ImGui's `AddCallback` asserted, tut24 and tut25 on the Fortran path).
!< After the cases: 700 frames without fields (past the 10 s idle time), then one field: the caches hold one colouring
!< (the idle ones released).
!<
!< The captures are `figure_test_plot_frame_images.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_image, ig_set_next_window, texture_object, &
                   ImGuiWindowFlags_NoDecoration
use figure_plot_frame, only : pf_begin_plot, pf_colormap, pf_end_plot, pf_plot_limits, pf_setup_axes_limits
use figure_plot_items, only : pf_field_count, pf_field_image, pf_field_uploads, pf_image
use figure_test_expect, only : expect, expect_done
use figure_test_expect_plot, only : expect_capture, expect_close
use figure_testing, only : test_capture, test_field_textures, test_mouse_move

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 440_int32      !< Display height [pixels].
integer(int32), parameter :: NCASE = 9_int32    !< Cases.
integer(int32), parameter :: NF = 3_int32       !< Frames of a case.
integer(int32), parameter :: NB = 400_int32     !< The large field's side.
real(real64),   parameter :: RED(4) = [1.0_real64, 0.0_real64, 0.0_real64, 1.0_real64] !< NaN colour.
type(app_object)          :: app                !< Application.
type(texture_object)      :: sharp, smooth      !< Textures: nearest, linear.
integer(int8)             :: pixels(4, 4, 3)    !< Their pixels.
real(real64)              :: fa(8, 6), fl(7, 5), big(NB, NB) !< Fields.
real(real32)              :: fs(9, 7)           !< ... single precision.
real(real64)              :: ranges(2)          !< A field's applied range.
integer(int64)            :: up0                !< Uploads before a case.
real(real64)              :: lim(4, NF)         !< Ranges per frame.
logical                   :: test_passed(3)     !< The cache's uploads, the idle release, the recorded checks.
integer(int32)            :: cs, f, s, i, j     !< Case, frame, status, counters.

call app%init_headless(W, H)
test_passed = .true.
call test_mouse_move(-100.0_real64, -100.0_real64)
do j = 1_int32, 3_int32
   do i = 1_int32, 4_int32
      pixels(1, i, j) = byte(mod(60 * i, 256))
      pixels(2, i, j) = byte(mod(80 * j, 256))
      pixels(3, i, j) = byte(mod(40 * (i + j), 256))
      pixels(4, i, j) = byte(255)
   enddo
enddo
call sharp%init(4_int32, 3_int32)
call sharp%update(pixels)
call smooth%init(4_int32, 3_int32, smooth=.true.)
call smooth%update(pixels)
do j = 1_int32, 6_int32
   do i = 1_int32, 8_int32
      fa(i, j) = sin(0.6_real64 * real(i, real64)) + cos(0.9_real64 * real(j, real64))
   enddo
enddo
fa(3, 2) = ieee_value(fa(3, 2), ieee_quiet_nan)
do j = 1_int32, 5_int32
   do i = 1_int32, 7_int32
      fl(i, j) = 10.0_real64**(real(i + j, real64) * 0.4_real64 - 2.0_real64)
   enddo
enddo
fl(1, 1) = 0.0_real64
fl(2, 3) = -1.0_real64
fl(5, 4) = ieee_value(fl(5, 4), ieee_quiet_nan)
do j = 1_int32, 7_int32
   do i = 1_int32, 9_int32
      fs(i, j) = real((i - 5) * (j - 3), real32) * 2.5_real32
   enddo
enddo
do j = 1_int32, NB
   do i = 1_int32, NB
      big(i, j) = exp(real(i, real64) * 0.03_real64) * (1.0_real64 + sin(real(j, real64) * 0.05_real64)) + 1.0e-3_real64
   enddo
enddo
do cs = 1_int32, NCASE
   lim = 0.0_real64
   ranges = 0.0_real64
   up0 = pf_field_uploads()
   do f = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_images: next_frame returned false headless'
      if (cs == 9_int32) then
         call two_windows(f)
      else
         call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
         if (ig_begin('plot frame images', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(cs, f)
         call ig_end()
      endif
      if (f == NF) call test_capture(picture(cs), s)
   enddo
   do i = 1_int32, 40_int32 ! the cases apart
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_images: next_frame returned false headless'
   enddo
   if (cs == 8_int32) then ! uploaded once over the frames, once more when changed
      test_passed(1) = pf_field_uploads() - up0 == 2_int64
      if (.not. test_passed(1)) write(output_unit, '(A,I0)') 'case 8: uploads ', pf_field_uploads() - up0
   endif
   call expect_case(cs)
enddo
do i = 1_int32, 700_int32 ! past the idle time (10 s at 1/60 s a frame)
   if (.not. app%next_frame()) error stop 'figure_test_plot_frame_images: next_frame returned false headless'
enddo
if (.not. app%next_frame()) error stop 'figure_test_plot_frame_images: next_frame returned false headless'
call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
if (ig_begin('plot frame images', flags=ImGuiWindowFlags_NoDecoration)) call draw_case(NCASE + 1_int32, 1_int32)
call ig_end()
if (.not. app%next_frame()) error stop 'figure_test_plot_frame_images: next_frame returned false headless' ! sweeps
test_passed(2) = pf_field_count() == 1_int32 .and. test_field_textures() == 1_int32
if (.not. test_passed(2)) write(output_unit, '(A,2I4)') 'idle release: cached fields (frame, textures) ', &
                                                        pf_field_count(), test_field_textures()
call sharp%destroy()
call smooth%destroy()
call app%destroy()
call expect_done(test_passed(3))

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_images checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine expect_case(k)
   !< A case's checks: each frame's ranges, the field's applied range, the picture.
   integer(int32), intent(in) :: k     !< Case.
   integer(int32)             :: fr    !< Frame.
   character(len=48)          :: label !< Label.

   do fr = 1_int32, NF
      write(label, '(A,I0,A,I0,A)') 'case ', k, ' frame ', fr, ' ranges'
      call expect_close(trim(label), lim(:, fr))
   enddo
   write(label, '(A,I0,A)') 'case ', k, ' field range'
   call expect_close(trim(label), ranges)
   write(label, '(A,I0,A)') 'case ', k, ' picture'
   call expect_capture(trim(label), picture(k))
   endsubroutine expect_case

   pure function byte(v) result(b)
   !< A channel 0-255 as a signed byte.
   integer, intent(in) :: v !< Value.
   integer(int8)       :: b !< Byte.

   b = int(merge(v - 256, v, v > 127), int8)
   endfunction byte

   subroutine draw_case(k, fr)
   !< A case's plot on a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.

   if (.not. begin(k)) return
   select case (k)
   case (1_int32)
      call limits(0.0_real64, 4.0_real64, 0.0_real64, 3.0_real64)
      call image('sharp', sharp)
   case (2_int32)
      call limits(0.0_real64, 4.0_real64, 0.0_real64, 3.0_real64)
      call image('smooth', smooth)
   case (3_int32)
      call limits(0.0_real64, 8.0_real64, 0.0_real64, 6.0_real64)
      call pf_field_image('linear', fa, 0.0_real64, 8.0_real64, 0.0_real64, 6.0_real64, nan_color=RED, &
                          range=ranges)
   case (4_int32)
      call limits(0.0_real64, 7.0_real64, 0.0_real64, 5.0_real64)
      call pf_field_image('log', fl, 0.0_real64, 7.0_real64, 0.0_real64, 5.0_real64, colormap=pf_colormap('Jet'), &
                          vmin=1.0e-2_real64, scale='log', nan_color=RED, range=ranges)
   case (5_int32)
      call limits(-1.0_real64, 10.0_real64, -1.0_real64, 8.0_real64)
      call pf_field_image('symlog', fs, 0.0_real64, 9.0_real64, 0.0_real64, 7.0_real64, &
                          colormap=pf_colormap('Plasma'), scale='symlog', range=ranges)
   case (6_int32)
      call limits(0.0_real64, 1.0_real64, 0.0_real64, 1.0_real64)
      call pf_field_image('large', big, 0.0_real64, 1.0_real64, 0.0_real64, 1.0_real64, scale='log', &
                          range=ranges)
   case (7_int32)
      call image('fit image', sharp, -2.0_real64, 3.0_real64, 1.0_real64, 4.0_real64)
      call pf_field_image('fit field', fa, 4.0_real64, 9.0_real64, -1.0_real64, 2.0_real64, range=ranges)
   case (8_int32)
      call limits(0.0_real64, 8.0_real64, 0.0_real64, 6.0_real64)
      call pf_field_image('cached', fa, 0.0_real64, 8.0_real64, 0.0_real64, 6.0_real64, changed=fr == NF, &
                          range=ranges)
   case default ! the idle probe
      call pf_field_image('probe', fs, 0.0_real64, 1.0_real64, 0.0_real64, 1.0_real64)
   endselect
   call finish(k, fr)
   endsubroutine draw_case

   subroutine two_windows(fr)
   !< Case 9 on a frame: two windows side by side, each a plot whose first item is the nearest texture; the right
   !< window's list ends with `ig_image`'s callbacks.
   integer(int32), intent(in) :: fr !< Frame.
   real(real64)               :: hw !< Half the display's width [pixels].

   hw = 0.5_real64 * real(W, real64)
   call ig_set_next_window(0.0_real64, 0.0_real64, hw, real(H, real64), always=.true.)
   if (ig_begin('plot frame images left', flags=ImGuiWindowFlags_NoDecoration)) then
      if (begin(9_int32, 300.0_real64)) then
         call limits(0.0_real64, 4.0_real64, 0.0_real64, 3.0_real64)
         call image('left', sharp)
         call finish(9_int32, fr)
      endif
   endif
   call ig_end()
   call ig_set_next_window(hw, 0.0_real64, hw, real(H, real64), always=.true.)
   if (ig_begin('plot frame images right', flags=ImGuiWindowFlags_NoDecoration)) then
      if (begin(9_int32, 300.0_real64)) then
         call limits(0.0_real64, 4.0_real64, 0.0_real64, 3.0_real64)
         call image('right', sharp)
         call finish(9_int32, fr)
      endif
      call ig_image(sharp, 40.0_real64, 30.0_real64) ! the window's last commands: the sampler callbacks
   endif
   call ig_end()
   endsubroutine two_windows

   subroutine image(label, tex, x0, x1, y0, y1)
   !< `pf_image` (default: over the plot's limits [0, 4] x [0, 3]).
   character(len=*),     intent(in)           :: label  !< Label.
   type(texture_object), intent(in)           :: tex    !< Texture.
   real(real64),         intent(in), optional :: x0, x1, y0, y1 !< Edges.
   real(real64)                               :: e(4)   !< Edges.

   e = [0.0_real64, 4.0_real64, 0.0_real64, 3.0_real64]
   if (present(x0)) e = [x0, x1, y0, y1]
   call pf_image(label, tex, e(1), e(2), e(3), e(4))
   endsubroutine image

   function begin(k, side) result(visible)
   !< `pf_begin_plot`, 600 x 400 (or `side` x `side`), one ID per case.
   integer(int32), intent(in)           :: k       !< Case.
   real(real64),   intent(in), optional :: side    !< Width and height [pixels].
   logical                              :: visible !< Plot visible.
   character(len=8)                     :: tag     !< The case's number.
   real(real64)                         :: e(2)    !< Width, height.

   write(tag, '(A,I0)') '##im', k
   e = [600.0_real64, 400.0_real64]
   if (present(side)) e = side
   visible = pf_begin_plot(trim(tag), width=e(1), height=e(2))
   endfunction begin

   subroutine limits(xmin, xmax, ymin, ymax)
   !< X1 and Y1's ranges, every frame.
   real(real64), intent(in) :: xmin, xmax, ymin, ymax !< Ranges.

   call pf_setup_axes_limits(xmin, xmax, ymin, ymax, always=.true.)
   endsubroutine limits

   subroutine finish(k, fr)
   !< The frame's ranges kept and the plot ended.
   integer(int32), intent(in) :: k, fr !< Case, frame.

   if (k < 0_int32) return
   associate(v => lim(:, fr))
      call pf_plot_limits(v(1), v(2), v(3), v(4), 'x1', 'y1')
      call pf_end_plot()
   endassociate
   endsubroutine finish

   function picture(k) result(name)
   !< A case's picture.
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.
   character(len=8)              :: tag  !< The case's number.

   write(tag, '(I0)') k
   name = 'figure_test_plot_frame_images.'//trim(tag)//'.png.tmp'
   endfunction picture
endprogram figure_test_plot_frame_images
