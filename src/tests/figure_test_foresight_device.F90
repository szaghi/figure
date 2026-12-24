!< figure_test_foresight_device, foresight's primitives drawn by FIGURE's device, headless (szaghi/figure#17 1.2).
program figure_test_foresight_device
!< figure_test_foresight_device, foresight's primitives drawn by FIGURE's device, headless (szaghi/figure#17 1.2).
!<
!< One page of foresight_device, its origin at (20, 20) on the screen, each primitive in a colour of its own, found by
!< `test_drawn_extent` where foresight's page puts it: a filled rectangle, a stroked one, a polyline and the same line
!< dashed (more pieces, the same span), round dots, gnuplot's plus and filled circle markers, a text (its width the
!< device's `text_width`, within the glyphs' own), the same text rotated 90 degrees (taller than wide), a line
!< through the plot area (its pixels inside it only), error bars, an arrow, a data label and a readout. A group drawn
!< hidden leaves nothing. The frame captured (the CPU renderer): a pentagram filled by the even-odd rule has its centre
!< empty and its points filled; a 2 x 2 image shows its pixels (the page drawn on two frames, as a widget draws it: a
!< texture made on a frame shows from the next). A gallery figure (foresight's script interpreter) is drawn whole
!< by `fig%draw(device)`: every bracket closed, no FIGURE error. The faces are foresight's own (szaghi/figure#17 D4): the
!< nine bundled faces load, and a sans and a serif text are each as wide as foresight measures them (within 10 %).
use, intrinsic :: iso_fortran_env, only : int8, int32, real64, output_unit
use figure, only : app_object, figure_last_error, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use, intrinsic :: iso_c_binding, only : c_associated
use figure_foresight_device, only : foresight_device
use figure_font_registry, only : get_font
use figure_testing, only : test_capture, test_drawn_extent
use figure_texture, only : fig_read_image
use foresight, only : I4P, R8P, script_object

implicit none
character(len=*), parameter :: PNG = 'figure_test_foresight_device.png' !< The captured frame.
real(real64),     parameter :: TOL = 1.5_real64                          !< Tolerance of an extent [pixels].
integer(int32),   parameter :: NC = 18_int32                             !< Checks.
real(R8P),        parameter :: PI5 = acos(-1.0_R8P) / 5.0_R8P              !< A fifth of pi.
type(app_object)            :: app           !< Application.
type(foresight_device)      :: dev           !< The device.
type(foresight_device)      :: gal           !< The gallery figure's.
type(script_object)         :: script        !< foresight's interpreter.
character(len=:), allocatable :: iomsg       !< A script's message.
integer(int8), allocatable  :: frame(:,:,:)  !< The captured frame.
integer(I4P)                :: rgba(4, 2, 2) !< The image's pixels.
integer(I4P)                :: iostat        !< A script's status.
integer(int32)              :: nv_solid      !< Vertices of the solid line.
integer(int32)              :: nv_dashed     !< ... of the dashed one.
integer(int32)              :: s             !< Status.
real(real64)                :: e(4)          !< An extent.
real(real64)                :: text_ext(4)   !< The text's.
real(real64)                :: rot_ext(4)    !< The rotated text's.
real(R8P)                   :: text_w        !< The device's width of the text [px].
real(R8P)                   :: serif_w       !< ... of the serif one.
real(R8P)                   :: sans_w        !< ... of that text in the sans face.
character(len=:), allocatable :: err         !< A font's failure.
character(len=*), parameter :: FACES(9) = [character(len=30) :: 'liberation-sans', 'liberation-sans-bold', &
                                           'liberation-sans-italic', 'liberation-sans-bold-italic', 'latin-modern-roman', &
                                           'latin-modern-roman-bold', 'latin-modern-roman-italic', &
                                           'latin-modern-roman-bold-italic', 'latin-modern-math'] !< foresight's faces.
logical                     :: ok(NC)        !< Per check.
logical                     :: found         !< Something drawn.
integer(I4P)                :: gallery_calls !< Primitives of the gallery figure.
integer(int32)              :: k             !< Check.
integer(int32)              :: f             !< Frame.

ok = .false.
call app%init_headless(640_int32, 360_int32)
! the page drawn on two frames (a texture made on a frame shows from the next: a widget draws its page each frame)
do f = 1_int32, 2_int32
if (.not. app%next_frame()) error stop 'figure_test_foresight_device: next_frame returned false'
call ig_set_next_window(0.0_real64, 0.0_real64, 640.0_real64, 360.0_real64, always=.true.)
if (ig_begin('device', flags=ImGuiWindowFlags_NoDecoration)) then
   dev%origin = [20.0_R8P, 20.0_R8P]
   dev%zoom = 1.0_R8P
   call dev%begin_page('', 600.0_R8P, 320.0_R8P, 12.0_R8P)
   call dev%rect(10.0_R8P, 10.0_R8P, 40.0_R8P, 20.0_R8P, 'none', '#ff0000', 0.0_R8P)
   call dev%rect(60.0_R8P, 10.0_R8P, 40.0_R8P, 20.0_R8P, '#00ff00', 'none', 2.0_R8P)
   call dev%polyline([10.0_R8P, 110.0_R8P], [40.0_R8P, 40.0_R8P], '#0000ff', 2.0_R8P, '')
   call dev%polyline([10.0_R8P, 110.0_R8P], [50.0_R8P, 50.0_R8P], '#0000fe', 2.0_R8P, '5,5')
   call dev%dots([130.0_R8P], [20.0_R8P], '#ff00ff', 6.0_R8P)
   call dev%dots([160.0_R8P], [20.0_R8P], '#00ffff', 10.0_R8P, pt=1_I4P)
   call dev%dots([190.0_R8P], [20.0_R8P], '#808000', 10.0_R8P, pt=7_I4P)
   call dev%polygon(60.0_R8P + 40.0_R8P * sin([0.0_R8P, 4.0_R8P, 8.0_R8P, 2.0_R8P, 6.0_R8P] * PI5), &
                    110.0_R8P - 40.0_R8P * cos([0.0_R8P, 4.0_R8P, 8.0_R8P, 2.0_R8P, 6.0_R8P] * PI5), &
                    '#ff8000', 1.0_R8P, 'none', 0.0_R8P)
   call dev%text(10.0_R8P, 180.0_R8P, 'Abcdef', 'start', color='#123456')
   ! the widths foresight measures at the size the texts are drawn at (its font's, `text_size` in points)
   text_w = dev%text_width('Abcdef', '', dev%font%size_px(dev%text_size))
   ! 'Pressure': 48.0 px in Liberation Sans, 44.4 in Latin Modern Roman at 12 px
   sans_w = dev%text_width('Pressure', '', dev%font%size_px(dev%text_size))
   dev%font%family = 'serif'
   call dev%text(10.0_R8P, 230.0_R8P, 'Pressure', 'start', color='#2468ac')
   serif_w = dev%text_width('Pressure', '', dev%font%size_px(dev%text_size))
   dev%font%family = ''
   call dev%text(250.0_R8P, 200.0_R8P, 'Rotated', 'start', rotate=90.0_R8P, color='#654321')
   ! a plot area at (300, 10) 60 x 60: a line beyond it on both sides, clipped
   call dev%begin_plot_area(300.0_R8P, 10.0_R8P, 60.0_R8P, 60.0_R8P)
   call dev%data_polyline([-0.5_R8P, 1.5_R8P], [0.5_R8P, 0.5_R8P], '#aa0055', 2.0_R8P, '')
   call dev%data_bars([0.2_R8P], [0.2_R8P], [0.2_R8P], [0.8_R8P], '#00aa55', 1.0_R8P, 6.0_R8P, .true.)
   call dev%data_arrows([0.1_R8P], [0.9_R8P], [0.9_R8P], [0.1_R8P], '#5500aa', 1.0_R8P, 1_I4P, .true.)
   call dev%data_label(0.5_R8P, 0.2_R8P, 'L', 'middle', 0.0_R8P, '#0055aa', 0.0_R8P, 0.0_R8P)
   call dev%end_plot_area()
   call dev%readout(400.0_R8P, 10.0_R8P, 20.0_R8P, [127_I4P, 6_I4P], '', '', '', '#ff0055', 12.0_R8P)
   call dev%begin_group('hidden', visible=.false.)
   call dev%rect(10.0_R8P, 250.0_R8P, 40.0_R8P, 20.0_R8P, 'none', '#aaaaaa', 0.0_R8P)
   call dev%end_group()
   rgba(:, 1, 1) = [255_I4P, 0_I4P, 0_I4P, 255_I4P]
   rgba(:, 2, 1) = [0_I4P, 255_I4P, 0_I4P, 255_I4P]
   rgba(:, 1, 2) = [0_I4P, 0_I4P, 255_I4P, 255_I4P]
   rgba(:, 2, 2) = [255_I4P, 255_I4P, 0_I4P, 255_I4P]
   call dev%image(450.0_R8P, 100.0_R8P, 490.0_R8P, 140.0_R8P, rgba)
   call dev%end_page()
endif
if (f == 2_int32) then
   ok(1) = near(extent([1.0_real64, 0.0_real64, 0.0_real64, 1.0_real64]), &
                [30.0_real64, 30.0_real64, 70.0_real64, 50.0_real64])
   ok(2) = near(extent([0.0_real64, 1.0_real64, 0.0_real64, 1.0_real64]), &
                [79.0_real64, 29.0_real64, 121.0_real64, 51.0_real64])
   e = extent([0.0_real64, 0.0_real64, 1.0_real64, 1.0_real64], nv_solid)
   ok(3) = near(e, [30.0_real64, 59.0_real64, 130.0_real64, 61.0_real64])
   e = extent([0.0_real64, 0.0_real64, 254.0_real64 / 255.0_real64, 1.0_real64], nv_dashed)
   ok(3) = ok(3) .and. abs(e(1) - 30.0_real64) <= TOL .and. e(3) <= 130.0_real64 + TOL .and. e(3) >= 120.0_real64 &
           .and. nv_dashed > nv_solid
   ok(4) = near(extent([1.0_real64, 0.0_real64, 1.0_real64, 1.0_real64]), &
                [147.0_real64, 37.0_real64, 153.0_real64, 43.0_real64], 2.0_real64)
   ok(5) = near(extent([0.0_real64, 1.0_real64, 1.0_real64, 1.0_real64]), &
                [175.0_real64, 35.0_real64, 185.0_real64, 45.0_real64], 2.0_real64)
   ok(6) = near(extent([128.0_real64, 128.0_real64, 0.0_real64, 255.0_real64] / 255.0_real64), &
                [205.0_real64, 35.0_real64, 215.0_real64, 45.0_real64], 2.0_real64)
   text_ext = extent([18.0_real64, 52.0_real64, 86.0_real64, 255.0_real64] / 255.0_real64)
   ! the glyphs from x 30, their baseline at y 200: the ink inside [30, 30 + width], above the baseline (descenders aside)
   ok(7) = text_ext(1) >= 30.0_real64 - TOL .and. text_ext(1) <= 32.0_real64 .and. &
           abs(text_ext(3) - (30.0_real64 + text_w)) <= 0.10_real64 * text_w .and. &
           text_ext(4) <= 200.0_real64 + 3.0_real64 .and. text_ext(2) >= 200.0_real64 - 14.0_real64
   ! the serif text in Latin Modern Roman: as wide as foresight measures it in that face, not as in the sans one
   e = extent([36.0_real64, 104.0_real64, 172.0_real64, 255.0_real64] / 255.0_real64)
   ok(17) = abs(e(3) - e(1) - serif_w) <= 0.05_real64 * serif_w .and. &
            abs(e(3) - e(1) - serif_w) < abs(e(3) - e(1) - sans_w) .and. abs(serif_w - sans_w) > 3.0_real64
   rot_ext = extent([101.0_real64, 67.0_real64, 33.0_real64, 255.0_real64] / 255.0_real64)
   ! clockwise 90 degrees about (270, 220): the text runs down from y 220, the glyphs' tops facing right (as SVG's
   ! rotate(90)): the ink right of x 270, a descent at most left of it
   ok(8) = rot_ext(4) - rot_ext(2) > 2.0_real64 * (rot_ext(3) - rot_ext(1)) .and. rot_ext(2) >= 220.0_real64 - TOL &
           .and. rot_ext(1) >= 270.0_real64 - 4.0_real64 .and. rot_ext(1) <= 270.0_real64 + TOL
   ! the line's vertices reach beyond the plot area (300, 380 on the screen): its clipping is checked on the frame
   e = extent([170.0_real64, 0.0_real64, 85.0_real64, 255.0_real64] / 255.0_real64)
   ok(9) = abs(e(1) - 290.0_real64) <= 2.0_real64 .and. abs(e(3) - 410.0_real64) <= 2.0_real64
   e = extent([0.0_real64, 170.0_real64, 85.0_real64, 255.0_real64] / 255.0_real64)
   ok(10) = near(e, [329.0_real64, 41.5_real64, 335.0_real64, 78.5_real64], 2.0_real64) ! the bar and its caps
   e = extent([85.0_real64, 0.0_real64, 170.0_real64, 255.0_real64] / 255.0_real64)
   ! from (326, 36) to (374, 84), the stroke's width and the filled head's corner at the tip
   ok(11) = e(1) >= 325.0_real64 - TOL .and. e(3) <= 374.0_real64 + 3.0_real64 .and. e(2) >= 35.0_real64 - TOL .and. &
            e(4) <= 84.0_real64 + 3.0_real64 .and. e(3) - e(1) > 40.0_real64
   e = extent([0.0_real64, 85.0_real64, 170.0_real64, 255.0_real64] / 255.0_real64)
   ok(12) = e(1) > 340.0_real64 .and. e(3) < 360.0_real64 .and. e(4) <= 78.0_real64 + TOL
   e = extent([255.0_real64, 0.0_real64, 85.0_real64, 255.0_real64] / 255.0_real64)
   ok(13) = e(1) >= 420.0_real64 .and. e(3) <= 470.0_real64 .and. e(2) >= 30.0_real64 .and. e(4) <= 56.0_real64
   call test_drawn_extent([170.0_real64, 170.0_real64, 170.0_real64, 255.0_real64] / 255.0_real64, e(1), e(2), e(3), &
                          e(4), found)
   ok(14) = .not. found
   ! the whole calls tallied, the brackets closed
   ok(15) = dev%calls(1) == 1_I4P .and. dev%calls(2) == 1_I4P .and. dev%calls(13) == 1_I4P .and. dev%calls(14) == 1_I4P
   ! a gallery figure drawn whole
   call script%init('figure_test_foresight_device.svg')
   call script%run_text('set title "Gallery"'//new_line('a')//'set key top left'//new_line('a')// &
                        'set xlabel "x"; set ylabel "sin(x)"'//new_line('a')// &
                        'plot [0:6.3] sin(x) w lp pt 7 t "sin", cos(x) w l dt 2 t "cos"', iostat, iomsg)
   gal%origin = [20.0_R8P, 200.0_R8P]
   gal%zoom = 0.25_R8P
   gallery_calls = -1_I4P
   if (iostat == 0_I4P) then
      call script%figure%draw(gal, iostat=iostat, iomsg=iomsg)
      if (iostat == 0_I4P) gallery_calls = sum(gal%calls)
   endif
   ok(16) = gallery_calls > 20_I4P .and. gal%calls(1) == gal%calls(2) .and. gal%calls(13) == gal%calls(14) .and. &
            gal%calls(5) == gal%calls(6) .and. len(figure_last_error()) == 0
   ! the nine faces bundled for foresight's figures load
   ok(18) = .true.
   do k = 1_int32, size(FACES)
      ok(18) = ok(18) .and. c_associated(get_font(trim(FACES(k)), err))
   enddo
   call test_capture(PNG, s)
endif
call ig_end()
enddo
if (.not. app%next_frame()) error stop 'figure_test_foresight_device: next_frame returned false'
call dev%release()
call gal%release()
! the captured frame: the pentagram's centre (80, 130) empty, a point (80, 95) filled; the image's quarters
call fig_read_image(PNG, frame, s)
if (s == 0_int32) then
   ok(14) = ok(14) .and. .not. orange(80, 130) .and. orange(80, 95)
   ok(9) = ok(9) .and. pixel_is(365, 60, [170, 0, 85]) .and. .not. pixel_is(310, 60, [170, 0, 85]) .and. &
           .not. pixel_is(390, 60, [170, 0, 85])
   ok(14) = ok(14) .and. pixel_is(480, 130, [255, 0, 0]) .and. pixel_is(500, 130, [0, 255, 0]) .and. &
            pixel_is(480, 150, [0, 0, 255]) .and. pixel_is(500, 150, [255, 255, 0])
else
   ok(14) = .false.
endif
call app%destroy()
! the capture and the script's page removed
open(newunit=k, file=PNG)
close(k, status='delete')
open(newunit=k, file='figure_test_foresight_device.svg')
close(k, status='delete')

do k = 1_int32, NC
   write(output_unit, '(A,I0,A,L1)') 'check ', k, ': ', ok(k)
enddo
write(output_unit, '(A,I0)') 'gallery figure primitives: ', gallery_calls
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   function extent(color, vertices) result(e)
   !< The extent drawn in `color` [screen pixels], all -1 if nothing.
   real(real64),   intent(in)            :: color(4) !< Colour, RGBA in [0, 1].
   integer(int32), intent(out), optional :: vertices !< Its vertices.
   real(real64)                          :: e(4)     !< Left, top, right, bottom.
   logical                               :: f        !< Found.

   call test_drawn_extent(color, e(1), e(2), e(3), e(4), f, vertices=vertices)
   if (.not. f) e = -1.0_real64
   endfunction extent

   pure function near(a, b, within) result(is)
   !< Whether the extents are within `within` pixels, side by side.
   real(real64), intent(in)           :: a(4) !< An extent.
   real(real64), intent(in)           :: b(4) !< The expected one.
   real(real64), intent(in), optional :: within !< Tolerance [pixels] (default TOL).
   logical                            :: is   !< Near.
   real(real64)                       :: t    !< Tolerance.

   t = TOL
   if (present(within)) t = within
   is = all(abs(a - b) <= t)
   endfunction near

   function value_of(b) result(v)
   !< A byte's value, 0..255.
   integer(int8), intent(in) :: b !< Byte.
   integer(int32)            :: v !< Value.

   v = int(b, int32)
   if (v < 0_int32) v = v + 256_int32
   endfunction value_of

   function pixel_is(i, j, rgb) result(is)
   !< Whether the frame's pixel (`i`, `j`) [screen pixels from 0] is `rgb`, within 8 a channel.
   integer, intent(in) :: i, j   !< Pixel.
   integer, intent(in) :: rgb(3) !< Colour.
   logical             :: is     !< Its colour.

   is = .false.
   if (i + 1 > size(frame, 2) .or. j + 1 > size(frame, 3)) return
   is = abs(value_of(frame(1, i + 1, j + 1)) - rgb(1)) <= 8 .and. abs(value_of(frame(2, i + 1, j + 1)) - rgb(2)) <= 8 &
        .and. abs(value_of(frame(3, i + 1, j + 1)) - rgb(3)) <= 8
   endfunction pixel_is

   function orange(i, j) result(is)
   !< Whether the frame's pixel (`i`, `j`) is the pentagram's orange.
   integer, intent(in) :: i, j !< Pixel.
   logical             :: is   !< Orange.

   is = pixel_is(i, j, [255, 128, 0])
   endfunction orange
endprogram figure_test_foresight_device
