!< figure_test_plot_capture, a plot's items copied on the frame a save asks for, as a foresight figure, headless.
program figure_test_plot_capture
!< figure_test_plot_capture, a plot's items copied on the frame a save asks for, as a foresight figure, headless.
!<
!< szaghi/figure#17 3.1 and 3.2. Each case draws one plot; a request (figure_plot_capture's `cap_request`, no file: the
!< capture kept) is made at the start of a frame, the frame's plot copies its items, and the capture is taken after
!< the plot's end. Case 1 (3.1): a line of 20000 points (decimated on screen), a hidden line, a scatter and a heatmap
!< on fixed limits: the line and the scatter are copied undecimated and exactly, the hidden line is not copied, the
!< heatmap's values are its field, the axes' ranges are the limits; the foresight figure built from it holds the same
!< numbers (its series, its image grid, its ranges); a frame without a request copies nothing. The other cases (3.2)
!< take one item kind each (stairs, stems, shaded, bars, bar groups, a histogram, error bars, infinite lines, a pie,
!< bubbles, a digital signal, a text, an annotation, a 2-D histogram, a field image) and the axes' settings (X2, Y2,
!< log, time, inverted): each kind is copied, mapped to the figure or listed as unmapped with its reason, and saved
!< as an SVG that foresight writes without error.
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ip_annotation, ip_bar_groups, ip_bars, &
                   ip_begin_plot, ip_bubbles, ip_digital, ip_end_plot, ip_error_bars, ip_field_image, ip_heatmap, &
                   ip_hide_next_item, ip_histogram, ip_histogram2d, ip_inf_lines, ip_line, ip_pie_chart, ip_scatter, &
                   ip_set_axes, ip_setup_axes_limits, ip_setup_axis, ip_setup_axis_limits, ip_shaded, ip_stairs, &
                   ip_stems, ip_text
use figure_core, only : core_frame_count
use figure_plot_capture, only : plot_capture, cap_request, cap_take, CAP_BARS, CAP_BUBBLES, CAP_DIGITAL, &
                                CAP_ERROR_BARS, CAP_HEATMAP, CAP_INF_LINES, CAP_LINE, CAP_PIE, CAP_SCALE_LOG, &
                                CAP_SCALE_TIME, CAP_SCATTER, CAP_SHADED, CAP_STAIRS, CAP_STEMS, CAP_TEXT
use figure_foresight_export, only : foresight_capture_figure, foresight_capture_save
use foresight_figure, only : figure_object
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
integer(int32),    parameter :: NL = 20000_int32  !< Points of the long line.
integer(int32),    parameter :: NS = 50_int32     !< Points of the scatter.
integer(int32),    parameter :: NCASES = 18_int32 !< Cases.
character(len=12), parameter :: NAMES(NCASES) = [character(len=12) :: 'items', 'stairs', 'stems', 'shaded', 'bars', &
   'bar groups', 'histogram', 'error bars', 'inf lines', 'pie', 'bubbles', 'digital', 'text', 'annotation', &
   'histogram2d', 'field image', 'axes', 'no request'] !< Their names.
character(len=*),  parameter :: DIR = 'build/test_plot_capture' !< Where the SVGs go.
type(app_object)             :: app              !< Application.
real(real64)                 :: xl(NL), yl(NL)   !< The long line.
real(real64)                 :: xs(NS), ys(NS)   !< The scatter.
real(real64)                 :: f(6, 4)          !< A field.
real(real64)                 :: v(12)            !< A few values.
type(plot_capture)           :: cap              !< A capture.
type(figure_object)          :: fig              !< Its figure.
character(len=:), allocatable :: unmapped, msg   !< Unmapped list, a message.
integer(int32)               :: c, i, st, fails  !< Case, counter, status, failures.
logical                      :: found            !< A capture was kept.

do i = 1_int32, NL
   xl(i) = real(i - 1_int32, real64) * 1.0e-3_real64
   yl(i) = sin(xl(i) * 7.0_real64) + 0.001_real64 * real(mod(i * 7919_int32, 1000_int32), real64)
enddo
do i = 1_int32, NS
   xs(i) = real(i, real64) * 0.37_real64
   ys(i) = cos(xs(i)) * real(i, real64) / 7.0_real64
enddo
do i = 1_int32, 24_int32
   f(mod(i - 1_int32, 6_int32) + 1_int32, (i - 1_int32) / 6_int32 + 1_int32) = real(i * i, real64) / 10.0_real64
enddo
v = [3.0_real64, 1.0_real64, 4.0_real64, 1.0_real64, 5.0_real64, 9.0_real64, 2.0_real64, 6.0_real64, 5.0_real64, &
     3.0_real64, 5.0_real64, 8.0_real64]
call make_dir('build')
call make_dir(DIR)
fails = 0_int32
call app%init_headless(900_int32, 700_int32)
do c = 1_int32, NCASES
   if (.not. app%next_frame()) error stop 'figure_test_plot_capture: next_frame returned false in headless mode'
   if (c /= NCASES) then ! the last case asks for nothing: nothing is copied
      call cap_request('Case##capture', '', 0.0_real64, 0.0_real64, '', core_frame_count(), st, msg)
      call check(st == 0_int32, 'the request is taken ('//msg//')')
   endif
   call ig_set_next_window(0.0_real64, 0.0_real64, 880.0_real64, 680.0_real64)
   if (ig_begin('Capture')) then
      if (ip_begin_plot('Case##capture', 840.0_real64, 620.0_real64)) then
         call draw(c)
         call ip_end_plot()
      endif
   endif
   call ig_end()
   call cap_take(cap, found)
   call verify(c)
enddo
if (app%next_frame()) continue
call app%destroy()
if (fails > 0_int32) then
   write(output_unit, '(A,I0,A)') 'figure_test_plot_capture: ', fails, ' check(s) failed'
   error stop 1
endif
write(output_unit, '(A)') 'figure_test_plot_capture: all checks passed'

contains
   subroutine remove(file)
   !< A file removed, if it exists.
   character(len=*), intent(in) :: file   !< File.
   integer                      :: u, ios !< Unit, status.

   open(newunit=u, file=file, status='old', iostat=ios)
   if (ios == 0) close(u, status='delete')
   endsubroutine remove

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

   subroutine draw(c)
   !< A case's plot content.
   integer(int32), intent(in) :: c !< Case.
   character(len=8)           :: labels(4) !< Labels.

   labels = [character(len=8) :: 'alpha', 'beta', 'gamma', 'delta']
   select case (c)
   case (1_int32)
      call ip_setup_axes_limits(-1.0_real64, 21.0_real64, -3.0_real64, 9.0_real64, always=.true.)
      call ip_line('long', xl, yl)
      call ip_hide_next_item()
      call ip_line('hidden', xs, ys)
      call ip_scatter('points', xs, ys)
      call ip_heatmap('field', f, 10.0_real64, 16.0_real64, 0.0_real64, 4.0_real64)
   case (2_int32)
      call ip_stairs('stairs', xs, ys)
   case (3_int32)
      call ip_stems('stems', xs, ys, ref=0.5_real64)
   case (4_int32)
      call ip_shaded('shaded', xs, ys, ys + 1.0_real64)
   case (5_int32)
      call ip_bars('bars', xs(1:10), ys(1:10), 0.2_real64)
   case (6_int32)
      call ip_bar_groups(labels(1:3), reshape(v, [4, 3]))
   case (7_int32)
      call ip_histogram('histogram', yl(1:2000), bins=12_int32)
   case (8_int32)
      call ip_error_bars('errors', xs(1:10), ys(1:10), abs(ys(1:10)) * 0.1_real64 + 0.05_real64)
   case (9_int32)
      call ip_inf_lines('inf', [1.0_real64, 2.5_real64, 4.0_real64])
   case (10_int32)
      call ip_setup_axes_limits(0.0_real64, 1.0_real64, 0.0_real64, 1.0_real64, always=.true.)
      call ip_pie_chart(labels, v(1:4), 0.5_real64, 0.5_real64, 0.4_real64)
   case (11_int32)
      call ip_bubbles('bubbles', xs(1:10), ys(1:10), abs(ys(1:10)) * 0.1_real64 + 0.1_real64)
   case (12_int32)
      call ip_digital('digital', xs(1:10), [(real(mod(i, 2_int32), real64), i = 1_int32, 10_int32)])
   case (13_int32)
      call ip_line('carrier', xs, ys)
      call ip_text('a text', 2.0_real64, 1.0_real64)
   case (14_int32)
      call ip_line('carrier', xs, ys)
      call ip_annotation(3.0_real64, 1.5_real64, 'an annotation')
   case (15_int32)
      call ip_histogram2d('h2d', xl(1:3000), yl(1:3000), xbins=8_int32, ybins=6_int32)
   case (16_int32)
      call ip_field_image('fieldimage', f, 0.0_real64, 6.0_real64, 0.0_real64, 4.0_real64)
   case (17_int32)
      call ip_setup_axis('x1', label='time', scale='time')
      call ip_setup_axis('y1', label='log y', scale='log', invert=.true.)
      call ip_setup_axis('x2', label='second x')
      call ip_setup_axis('y2', label='second y')
      call ip_setup_axis_limits('x1', 1.7e9_real64, 1.7e9_real64 + 86400.0_real64, always=.true.)
      call ip_setup_axis_limits('y1', 0.1_real64, 1000.0_real64, always=.true.)
      call ip_setup_axis_limits('x2', 0.0_real64, 1.0_real64, always=.true.)
      call ip_setup_axis_limits('y2', -5.0_real64, 5.0_real64, always=.true.)
      call ip_line('main', 1.7e9_real64 + xs * 1000.0_real64, abs(ys) + 0.5_real64)
      call ip_set_axes('x2', 'y2')
      call ip_line('second', xs / 20.0_real64, ys)
   case default
      call ip_line('long', xl, yl)
   endselect
   endsubroutine draw

   subroutine verify(c)
   !< A case's checks.
   integer(int32), intent(in) :: c    !< Case.
   integer(int32)             :: k    !< Item.
   character(len=:), allocatable :: file !< SVG.

   if (c == NCASES) then
      call check(.not. found, 'a frame without a request copies nothing')
      return
   endif
   call check(found, 'the capture is kept')
   if (.not. found) return
   call foresight_capture_figure(cap, fig, unmapped)
   file = DIR//'/case'//trim(int_str(c))//'.svg'
   call remove(file) ! (foresight renames its .tmp over the file: Windows refuses when the file exists)
   call foresight_capture_save(cap, file, 0.0_real64, 0.0_real64, '', st, msg)
   call check(st == 0_int32, 'foresight writes '//file//' ('//msg//')')
   call check(svg_ok(file), file//' holds drawing')
   select case (c)
   case (1_int32)
      call check(cap%n == 3_int32, 'three items copied (the hidden one left out): '//int_str(cap%n))
      if (cap%n /= 3_int32) return
      call check(cap%items(1)%kind == CAP_LINE .and. cap%items(1)%label == 'long', 'item 1 is the line')
      call check(size(cap%items(1)%x) == NL, 'the line copied undecimated: '//int_str(size(cap%items(1)%x, kind=int32)))
      if (size(cap%items(1)%x) == NL) then
         call check(all(cap%items(1)%x == xl) .and. all(cap%items(1)%y == yl), 'the line copied exactly')
      endif
      call check(cap%items(2)%kind == CAP_SCATTER .and. size(cap%items(2)%x) == NS, 'item 2 is the scatter')
      if (size(cap%items(2)%x) == NS) then
         call check(all(cap%items(2)%x == xs) .and. all(cap%items(2)%y == ys), 'the scatter copied exactly')
      endif
      call check(cap%items(3)%kind == CAP_HEATMAP, 'item 3 is the heatmap')
      if (allocated(cap%items(3)%z)) then
         call check(all(shape(cap%items(3)%z) == [6, 4]), 'the heatmap is 6 x 4')
         if (all(shape(cap%items(3)%z) == [6, 4])) call check(all(cap%items(3)%z == f), 'the heatmap holds the field')
      else
         call check(.false., 'the heatmap holds values')
      endif
      call check(all(cap%items(3)%bounds == [10.0_real64, 16.0_real64, 0.0_real64, 4.0_real64]), 'the heatmap bounds')
      call check(cap%axes(1)%min == -1.0_real64 .and. cap%axes(1)%max == 21.0_real64, 'x range as drawn')
      call check(cap%axes(4)%min == -3.0_real64 .and. cap%axes(4)%max == 9.0_real64, 'y range as drawn')
      ! the foresight figure holds the same numbers
      associate(pn => fig%panels(1))
         call check(size(pn%series) == 3, 'the figure has three series: '//int_str(size(pn%series, kind=int32)))
         if (size(pn%series) == 3) then
            call check(size(pn%series(1)%x) == NL, "the figure's line has every point")
            if (size(pn%series(1)%x) == NL) &
               call check(all(pn%series(1)%x == xl) .and. all(pn%series(1)%y == yl), "the figure's line is exact")
            call check(all(pn%series(2)%x == xs) .and. all(pn%series(2)%y == ys), "the figure's scatter is exact")
            if (allocated(pn%series(3)%grid)) then
               call check(all(pn%series(3)%grid == f), "the figure's image grid is the field")
            else
               call check(.false., "the figure's image has a grid")
            endif
         endif
         call check(pn%xaxis%min_user == -1.0_real64 .and. pn%xaxis%max_user == 21.0_real64, "the figure's x range")
         call check(pn%yaxis%min_user == -3.0_real64 .and. pn%yaxis%max_user == 9.0_real64, "the figure's y range")
      endassociate
   case (2_int32)
      call kind_is(CAP_STAIRS, 1_int32)
   case (3_int32)
      call kind_is(CAP_STEMS, 1_int32)
      call check(cap%items(1)%ref == 0.5_real64, 'the stems keep their base')
   case (4_int32)
      call kind_is(CAP_SHADED, 1_int32)
      call check(all(cap%items(1)%y2 == ys + 1.0_real64), 'the second curve copied')
   case (5_int32)
      call kind_is(CAP_BARS, 1_int32)
      call check(cap%items(1)%size == 0.2_real64 .and. all(cap%items(1)%y2 == 0.0_real64), 'bars: width and bases')
   case (6_int32)
      call kind_is(CAP_BARS, 3_int32)
   case (7_int32)
      call kind_is(CAP_BARS, 1_int32)
      call check(size(cap%items(1)%x) == 12, 'the histogram as its 12 bars')
   case (8_int32)
      call kind_is(CAP_ERROR_BARS, 1_int32)
   case (9_int32)
      call kind_is(CAP_INF_LINES, 1_int32)
      call check(all(cap%items(1)%x == [1.0_real64, 2.5_real64, 4.0_real64]), 'the lines at their positions')
   case (10_int32)
      call kind_is(CAP_PIE, 4_int32)
   case (11_int32)
      call kind_is(CAP_BUBBLES, 1_int32)
   case (12_int32)
      call kind_is(CAP_DIGITAL, 1_int32)
      call check(index(unmapped, 'digital') > 0, 'the digital signal is listed as unmapped')
   case (13_int32, 14_int32)
      call check(cap%n == 2_int32, NAMES(c)//': the line and the text: '//int_str(cap%n))
      if (cap%n == 2_int32) call check(cap%items(2)%kind == CAP_TEXT, NAMES(c)//' copied as a text')
   case (15_int32)
      call kind_is(CAP_HEATMAP, 1_int32)
      call check(all(shape(cap%items(1)%z) == [8, 6]), 'the 2-D histogram as its 8 x 6 counts')
   case (16_int32)
      call kind_is(CAP_HEATMAP, 1_int32)
      if (allocated(cap%items(1)%z)) call check(all(cap%items(1)%z == f), "the field image's values")
   case (17_int32)
      call check(cap%axes(1)%scale == CAP_SCALE_TIME .and. cap%axes(4)%scale == CAP_SCALE_LOG, 'time and log scales')
      call check(cap%axes(4)%inverted, 'y inverted')
      call check(cap%axes(2)%enabled .and. cap%axes(5)%enabled, 'X2 and Y2 in use')
      call check(cap%n == 2_int32, 'two lines')
      if (cap%n == 2_int32) call check(cap%items(2)%x_axis == 2_int32 .and. cap%items(2)%y_axis == 2_int32, &
                                       'the second line on X2, Y2')
      associate(pn => fig%panels(1))
         call check(pn%yaxis%min_user == 1000.0_real64 .and. pn%yaxis%max_user == 0.1_real64, &
                    "the figure's y range reversed")
         call check(pn%y2axis%min_user == -5.0_real64 .and. pn%y2axis%max_user == 5.0_real64, "the figure's y2 range")
      endassociate
   endselect
   do k = 1_int32, cap%n
      if (cap%items(k)%kind == CAP_DIGITAL) cycle
      call check(index(unmapped, '"'//cap%items(k)%label//'"') == 0, NAMES(c)//': item "'//cap%items(k)%label// &
                 '" mapped ('//unmapped//')')
   enddo
   endsubroutine verify

   subroutine kind_is(kind, count)
   !< The case's items: `count`, each of `kind`.
   integer(int32), intent(in) :: kind  !< Kind.
   integer(int32), intent(in) :: count !< Items.

   call check(cap%n == count, NAMES(c)//': '//int_str(count)//' item(s) copied: '//int_str(cap%n))
   if (cap%n /= count) return
   call check(all(cap%items(1:count)%kind == kind), NAMES(c)//': of its kind')
   endsubroutine kind_is

   function svg_ok(file) result(ok)
   !< An SVG file that holds drawing (a path, a polyline or an image).
   character(len=*), intent(in) :: file !< File.
   logical                      :: ok   !< It does.
   character(len=:), allocatable :: s   !< Its text.
   integer                      :: u, n, ios !< Unit, size, status.

   ok = .false.
   open(newunit=u, file=file, access='stream', form='unformatted', status='old', iostat=ios)
   if (ios /= 0) return
   inquire(unit=u, size=n)
   if (n <= 0) then
      close(u)
      return
   endif
   allocate(character(len=n) :: s)
   read(u, iostat=ios) s
   close(u)
   ok = ios == 0 .and. index(s, '<svg') > 0 .and. (index(s, '<path') > 0 .or. index(s, '<polyline') > 0 .or. &
                                                   index(s, '<image') > 0)
   endfunction svg_ok

   subroutine check(cond, what)
   !< A check: a failure written and counted.
   logical,          intent(in) :: cond !< Passed.
   character(len=*), intent(in) :: what !< What.

   if (cond) return
   fails = fails + 1_int32
   write(output_unit, '(A)') 'FAIL: '//what
   endsubroutine check

   pure function int_str(n) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: n !< Integer.
   character(len=:), allocatable :: s !< Text.
   character(len=12)             :: b !< Buffer.

   write(b, '(I0)') n
   s = trim(b)
   endfunction int_str
endprogram figure_test_plot_capture
