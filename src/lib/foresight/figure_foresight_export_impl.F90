!< figure_foresight_export's procedures: a captured plot mapped to foresight's calls.
submodule (figure_foresight_export) figure_foresight_export_impl
!< figure_foresight_export's procedures: a captured plot mapped to foresight's calls.
use, intrinsic :: ieee_arithmetic, only : ieee_quiet_nan, ieee_value
use figure_plot_capture, only : capture_item, CAP_BARS, CAP_BUBBLES, CAP_DIGITAL, CAP_ERROR_BARS, CAP_HEATMAP, &
                                CAP_IMAGE, CAP_INF_LINES, CAP_KIND_NAMES, CAP_LINE, CAP_PIE, CAP_SCATTER, &
                                CAP_SCALE_LOG, CAP_SCALE_SYMLOG, CAP_SCALE_TIME, CAP_SHADED, CAP_STAIRS, CAP_STEMS, &
                                CAP_TEXT

implicit none

integer(int32),   parameter :: LINE_SEGMENTS = 1024_int32 !< ImPlotLineFlags_Segments (figure_plot_items').
integer(int32),   parameter :: LINE_LOOP = 2048_int32     !< ImPlotLineFlags_Loop.
character(len=2), parameter :: X_NAMES(3) = ['x ', 'x2', 'x3'] !< The x axes' gnuplot names (x3: none).
character(len=2), parameter :: Y_NAMES(3) = ['y ', 'y2', 'y3'] !< The y axes' gnuplot names (y3: none).

contains
   module subroutine foresight_capture_figure(cap, fig, unmapped)
   !< The capture as a foresight figure; `unmapped` lists what has no equivalent ('' none), a line each.
   type(plot_capture),            intent(in)    :: cap      !< The capture.
   type(figure_object),           intent(inout) :: fig      !< Figure.
   character(len=:), allocatable, intent(out)   :: unmapped !< What was not saved, and why.
   integer(int32)                               :: k        !< Item.
   logical                                      :: palette  !< A heatmap gave the panel's palette.
   logical                                      :: keyed    !< An item is in the legend.

   unmapped = ''
   call fig%init(width=max(1_int32, nint(cap%width, int32)), height=max(1_int32, nint(cap%height, int32)))
   call fig%set_title(as_shown(cap%title))
   call axes(cap, fig, unmapped)
   palette = .false.
   keyed = .false.
   do k = 1_int32, cap%n
      associate(it => cap%items(k))
         if (it%x_axis > 2_int32 .or. it%y_axis > 2_int32) then
            call note(unmapped, it, 'on a third axis (gnuplot has two a direction)')
            cycle
         endif
         if (it%in_legend .and. len(as_shown(it%label)) > 0 .and. it%kind /= CAP_TEXT) keyed = .true.
         select case (it%kind)
         case (CAP_LINE)
            call line(fig, it)
         case (CAP_SCATTER)
            call scatter(fig, it)
         case (CAP_STAIRS)
            call stairs(fig, it)
         case (CAP_STEMS)
            call stems(fig, it)
         case (CAP_SHADED)
            call shaded(fig, it)
         case (CAP_BARS)
            call bars(fig, it)
         case (CAP_ERROR_BARS)
            call error_bars(fig, it)
         case (CAP_INF_LINES)
            call inf_lines(cap, fig, it)
         case (CAP_PIE)
            call pie_slice(fig, it)
         case (CAP_BUBBLES)
            call bubbles(fig, it)
         case (CAP_TEXT)
            call label(fig, it)
         case (CAP_HEATMAP)
            call heatmap(fig, it, palette, unmapped)
         case (CAP_DIGITAL)
            call note(unmapped, it, 'a digital signal is a band in pixels, not data on the axes')
         case (CAP_IMAGE)
            call note(unmapped, it, "an image's pixels are a texture, not values")
         case default ! CAP_NONE
            call note(unmapped, it, 'not copied by its item')
         endselect
      endassociate
   enddo
   call fig%set_key(on=cap%legend .and. keyed, position=key_words(cap%legend_loc, cap%legend_outside))
   endsubroutine foresight_capture_figure

   module subroutine foresight_capture_save(cap, file, width, height, theme, status, message)
   !< The capture saved to `file`: status 0 with `message` the unmapped list, or not 0 with the reason.
   type(plot_capture),            intent(in)  :: cap      !< The capture.
   character(len=*),              intent(in)  :: file     !< File.
   real(real64),                  intent(in)  :: width    !< Page width [pixels] (0: the plot's).
   real(real64),                  intent(in)  :: height   !< Page height [pixels] (0: the plot's).
   character(len=*),              intent(in)  :: theme    !< Theme.
   integer(int32),                intent(out) :: status   !< Status.
   character(len=:), allocatable, intent(out) :: message  !< Unmapped list, or the reason of a failure.
   type(figure_object)                        :: fig      !< Figure.
   character(len=:), allocatable              :: unmapped !< Unmapped list.
   character(len=:), allocatable              :: msg      !< The save's message.
   integer(int32)                             :: w, h     !< Page size [pixels].

   call foresight_capture_figure(cap, fig, unmapped)
   if (width > 0.0_real64 .or. height > 0.0_real64) then
      w = nint(merge(width, cap%width, width > 0.0_real64), int32)
      h = nint(merge(height, cap%height, height > 0.0_real64), int32)
      call fig%set_page_size(real(max(1_int32, w), real64), real(max(1_int32, h), real64), 'px')
   endif
   if (len_trim(theme) > 0) call fig%set_theme(trim(theme))
   call fig%save(file, iostat=status, iomsg=msg)
   if (status /= 0_int32) then
      message = msg
   else
      message = unmapped
   endif
   endsubroutine foresight_capture_save

   ! private: the page and the axes

   subroutine axes(cap, fig, unmapped)
   !< The axes X1, Y1, X2, Y2 as gnuplot's x, y, x2, y2: range shown (inverted: reversed), scale, label; the grid.
   type(plot_capture),            intent(in)    :: cap      !< The capture.
   type(figure_object),           intent(inout) :: fig      !< Figure.
   character(len=:), allocatable, intent(inout) :: unmapped !< What was not saved.
   real(real64)                                 :: lo, hi   !< A range, ordered as drawn.
   integer(int32)                               :: i        !< Axis (1 X1, 2 X2, 3 X3, 4 Y1, 5 Y2, 6 Y3).
   character(len=2)                             :: nm       !< Its gnuplot name.
   logical                                      :: lines(6) !< Grid lines: x, y, x2, y2, mx, my.

   lines = .false.
   do i = 1_int32, 6_int32
      associate(ax => cap%axes(i))
         if (.not. ax%enabled) cycle
         if (i == 3_int32 .or. i == 6_int32) then
            unmapped = unmapped//merge('axis X3', 'axis Y3', i == 3_int32)//': gnuplot has two axes a direction'// &
                       new_line('a')
            cycle
         endif
         if (i <= 3_int32) then ! (not merge: both of its arguments are evaluated, one out of bounds)
            nm = X_NAMES(i)
         else
            nm = Y_NAMES(i - 3_int32)
         endif
         lo = ax%min
         hi = ax%max
         if (ax%inverted) then
            lo = ax%max
            hi = ax%min
         endif
         select case (trim(nm))
         case ('x')
            call fig%set_xrange(lo, hi)
            if (len(ax%label) > 0) call fig%set_xlabel(ax%label)
            lines(1) = ax%grid
         case ('x2')
            call fig%set_x2range(lo, hi)
            call fig%set_x2tics()
            if (len(ax%label) > 0) call fig%set_x2label(ax%label)
            lines(3) = ax%grid
         case ('y')
            call fig%set_yrange(lo, hi)
            if (len(ax%label) > 0) call fig%set_ylabel(ax%label)
            lines(2) = ax%grid
         case ('y2')
            call fig%set_y2range(lo, hi)
            call fig%set_y2tics()
            if (len(ax%label) > 0) call fig%set_y2label(ax%label)
            lines(4) = ax%grid
         endselect
         select case (ax%scale)
         case (CAP_SCALE_LOG)
            call fig%set_logscale(trim(nm))
         case (CAP_SCALE_TIME)
            call fig%set_time_axes(trim(nm))
         case (CAP_SCALE_SYMLOG)
            unmapped = unmapped//'axis '//trim(nm)//': a symmetric log scale, drawn linear'//new_line('a')
         endselect
      endassociate
   enddo
   call fig%set_grid(on=any(lines), lines=lines)
   endsubroutine axes

   function key_words(loc, outside) result(words)
   !< gnuplot's key position words of an ImPlotLocation (Center 0, North 1, South 2, West 4, East 8).
   integer(int32), intent(in)    :: loc     !< Location.
   logical,        intent(in)    :: outside !< Outside the plot area.
   character(len=:), allocatable :: words   !< Words.

   if (iand(loc, 1_int32) /= 0_int32) then
      words = 'top'
   elseif (iand(loc, 2_int32) /= 0_int32) then
      words = 'bottom'
   else
      words = 'center'
   endif
   if (iand(loc, 4_int32) /= 0_int32) then
      words = words//' left'
   elseif (iand(loc, 8_int32) /= 0_int32) then
      words = words//' right'
   else
      words = words//' center'
   endif
   if (outside) words = 'outside '//words
   endfunction key_words

   ! private: the items

   subroutine line(fig, it)
   !< A line: its fill to 0 when shaded, the line (with its markers: `linespoints`; segments and loops as their
   !< points, a NaN between two segments).
   type(figure_object), intent(inout) :: fig !< Figure.
   type(capture_item),  intent(in)    :: it  !< Item.
   real(real64), allocatable          :: x(:), y(:) !< Points.
   integer(int32)                     :: n, i       !< Points, a segment.
   real(real64)                       :: nan        !< A break.

   n = size(it%x, kind=int32)
   if (n == 0_int32) return
   if (iand(it%flags, LINE_SEGMENTS) /= 0_int32) then
      nan = ieee_value(1.0_real64, ieee_quiet_nan)
      allocate(x(0), y(0))
      do i = 1_int32, n - 1_int32, 2_int32
         x = [x, it%x(i), it%x(i + 1_int32), nan]
         y = [y, it%y(i), it%y(i + 1_int32), nan]
      enddo
   elseif (iand(it%flags, LINE_LOOP) /= 0_int32) then
      x = [it%x, it%x(1)]
      y = [it%y, it%y(1)]
   else
      x = it%x
      y = it%y
   endif
   if (it%shaded .and. it%fill(4) > 0.0_real64) &
      call fig%plot(x, y, with='filledcurves', base=0.0_real64, lc=hex(it%fill), fs=fill_words(it%fill(4), .false.), &
                    axes=axes_of(it))
   call styled(fig, x, y, it, 'lines')
   endsubroutine line

   subroutine scatter(fig, it)
   !< Markers at the points.
   type(figure_object), intent(inout) :: fig !< Figure.
   type(capture_item),  intent(in)    :: it  !< Item.

   if (size(it%x) == 0) return
   call fig%plot(it%x, it%y, title=key_title(it), with='points', lc=hex(marker_color(it)), pt=point_type(it), &
                 ps=point_size(it), axes=axes_of(it))
   endsubroutine scatter

   subroutine stairs(fig, it)
   !< A staircase: `steps` (the step after the point), `fsteps` (before), `fillsteps` under it when shaded.
   type(figure_object), intent(inout) :: fig !< Figure.
   type(capture_item),  intent(in)    :: it  !< Item.

   if (size(it%x) == 0) return
   if (it%shaded .and. it%fill(4) > 0.0_real64) &
      call fig%plot(it%x, it%y, with='fillsteps', lc=hex(it%fill), fs=fill_words(it%fill(4), .false.), axes=axes_of(it))
   call styled(fig, it%x, it%y, it, merge('fsteps', 'steps ', it%pre_step))
   endsubroutine stairs

   subroutine stems(fig, it)
   !< Stems from the base to the points (`impulses` from 0, else heads-less vectors), then their markers.
   type(figure_object), intent(inout) :: fig !< Figure.
   type(capture_item),  intent(in)    :: it  !< Item.
   real(real64), allocatable          :: base(:) !< The bases.

   if (size(it%x) == 0) return
   if (it%ref == 0.0_real64 .and. .not. it%horizontal) then
      call fig%plot(it%x, it%y, title=key_title(it), with='impulses', lc=hex(it%line), lw=it%weight, axes=axes_of(it))
   else
      allocate(base(size(it%x)), source=it%ref)
      if (it%horizontal) then ! (ref, y) to (x, y)
         call fig%plot(base, it%y, title=key_title(it), with='vectors', dx=it%x - it%ref, dy=0.0_real64 * it%y, &
                       head='nohead', lc=hex(it%line), lw=it%weight, axes=axes_of(it))
      else
         call fig%plot(it%x, base, title=key_title(it), with='vectors', dx=0.0_real64 * it%x, dy=it%y - it%ref, &
                       head='nohead', lc=hex(it%line), lw=it%weight, axes=axes_of(it))
      endif
   endif
   if (it%marker >= 0_int32) call fig%plot(it%x, it%y, with='points', lc=hex(marker_color(it)), pt=point_type(it), &
                                           ps=point_size(it), axes=axes_of(it))
   endsubroutine stems

   subroutine shaded(fig, it)
   !< The area between two curves (`filledcurves` between y2 and y).
   type(figure_object), intent(inout) :: fig !< Figure.
   type(capture_item),  intent(in)    :: it  !< Item.

   if (size(it%x) == 0) return
   call fig%plot(it%x, it%y, title=key_title(it), with='filledcurves', ylow=it%y2, lc=hex(it%fill), &
                 fs=fill_words(it%fill(4), .false.), axes=axes_of(it))
   endsubroutine shaded

   subroutine bars(fig, it)
   !< Bars as rectangles (`boxxyerror`): from the base y2 to the value y, `size` wide about x (horizontal: along x).
   type(figure_object), intent(inout) :: fig  !< Figure.
   type(capture_item),  intent(in)    :: it   !< Item.
   real(real64), allocatable          :: lo(:), hi(:), a(:), b(:), mid(:) !< The value's ends, the position's, the
                                                                          !< value's middle.
   real(real64)                       :: half !< Half the width.
   logical                            :: border !< Outlined (its line colour differs from the fill's).

   if (size(it%x) == 0) return
   half = 0.5_real64 * it%size
   lo = min(it%y2, it%y)
   hi = max(it%y2, it%y)
   a = it%x - half
   b = it%x + half
   border = it%line(4) > 0.0_real64 .and. any(it%line(1:3) /= it%fill(1:3)) .and. it%weight > 0.0_real64
   mid = 0.5_real64 * (lo + hi)
   if (it%horizontal) then
      call fig%plot(mid, it%x, title=key_title(it), with='boxxyerror', xlow=lo, xhigh=hi, ylow=a, &
                    yhigh=b, lc=hex(it%fill), fs=fill_words(it%fill(4), border), axes=axes_of(it))
   else
      call fig%plot(it%x, mid, title=key_title(it), with='boxxyerror', xlow=a, xhigh=b, ylow=lo, &
                    yhigh=hi, lc=hex(it%fill), fs=fill_words(it%fill(4), border), axes=axes_of(it))
   endif
   endsubroutine bars

   subroutine error_bars(fig, it)
   !< Error bars from y - e1 to y + e2 (`yerrorbars`; `xerrorbars` along x), without a point.
   type(figure_object), intent(inout) :: fig !< Figure.
   type(capture_item),  intent(in)    :: it  !< Item.

   if (size(it%x) == 0) return
   if (it%horizontal) then
      call fig%plot(it%x, it%y, title=key_title(it), with='xerrorbars', xlow=it%x - it%e1, xhigh=it%x + it%e2, &
                    lc=hex(it%line), lw=it%weight, ps=0.0_real64, axes=axes_of(it))
   else
      call fig%plot(it%x, it%y, title=key_title(it), with='yerrorbars', ylow=it%y - it%e1, yhigh=it%y + it%e2, &
                    lc=hex(it%line), lw=it%weight, ps=0.0_real64, axes=axes_of(it))
   endif
   endsubroutine error_bars

   subroutine inf_lines(cap, fig, it)
   !< Lines across the other axis's range shown, at each position (a NaN between two).
   type(plot_capture),  intent(in)    :: cap  !< The capture (the ranges).
   type(figure_object), intent(inout) :: fig  !< Figure.
   type(capture_item),  intent(in)    :: it   !< Item.
   real(real64), allocatable          :: a(:), b(:) !< Points.
   real(real64)                       :: lo, hi, nan !< The range, a break.
   integer(int32)                     :: i    !< Line.

   if (size(it%x) == 0) return
   nan = ieee_value(1.0_real64, ieee_quiet_nan)
   if (it%horizontal) then
      lo = cap%axes(it%x_axis)%min
      hi = cap%axes(it%x_axis)%max
   else
      lo = cap%axes(3_int32 + it%y_axis)%min
      hi = cap%axes(3_int32 + it%y_axis)%max
   endif
   allocate(a(0), b(0))
   do i = 1_int32, size(it%x, kind=int32)
      a = [a, it%x(i), it%x(i), nan]
      b = [b, lo, hi, nan]
   enddo
   if (it%horizontal) then
      call fig%plot(b, a, title=key_title(it), with='lines', lc=hex(it%line), lw=it%weight, axes=axes_of(it))
   else
      call fig%plot(a, b, title=key_title(it), with='lines', lc=hex(it%line), lw=it%weight, axes=axes_of(it))
   endif
   endsubroutine inf_lines

   subroutine pie_slice(fig, it)
   !< A slice of a pie: a `circles` wedge from bounds(1) to bounds(2) degrees, counterclockwise from x.
   type(figure_object), intent(inout) :: fig  !< Figure.
   type(capture_item),  intent(in)    :: it   !< Item.
   real(real64)                       :: w(2, 1) !< The wedge.

   if (it%bounds(2) == it%bounds(1)) return
   w(1, 1) = min(it%bounds(1), it%bounds(2))
   w(2, 1) = max(it%bounds(1), it%bounds(2))
   call fig%plot(it%x(1:1), it%y(1:1), title=key_title(it), with='circles', radius=it%e1(1:1), angles=w, &
                 lc=hex(it%fill), fs=fill_words(max(it%fill(4), 1.0_real64), .false.), axes=axes_of(it))
   endsubroutine pie_slice

   subroutine bubbles(fig, it)
   !< Circles of the radii e1 [x units] at the points.
   type(figure_object), intent(inout) :: fig !< Figure.
   type(capture_item),  intent(in)    :: it  !< Item.

   if (size(it%x) == 0) return
   call fig%plot(it%x, it%y, title=key_title(it), with='circles', radius=it%e1, lc=hex(it%fill), &
                 fs=fill_words(it%fill(4), it%line(4) > 0.0_real64), axes=axes_of(it))
   endsubroutine bubbles

   subroutine label(fig, it)
   !< A text centred at its point (rotated by 90 degrees when vertical), in its axes' coordinates.
   type(figure_object), intent(inout) :: fig !< Figure.
   type(capture_item),  intent(in)    :: it  !< Item.

   if (.not. allocated(it%text)) return
   call fig%set_label(it%text, it%x(1), it%y(1), system=trim(merge('first ', 'second', it%x_axis == 1_int32))//' '// &
                      trim(merge('first ', 'second', it%y_axis == 1_int32)), justify='center',                   &
                      rotate=merge(0.0_real64, 90.0_real64, it%horizontal), color=hex(it%line), front=.true.)
   endsubroutine label

   subroutine heatmap(fig, it, palette, unmapped)
   !< Values as an image (pixel centres from the bounds), the colormap as the panel's palette (the first heatmap's),
   !< the scale as the color range (log10 when logarithmic).
   type(figure_object),           intent(inout) :: fig      !< Figure.
   type(capture_item),            intent(in)    :: it       !< Item.
   logical,                       intent(inout) :: palette  !< The panel's palette given.
   character(len=:), allocatable, intent(inout) :: unmapped !< What was not saved.
   real(real64), allocatable                    :: xc(:), yc(:), pos(:), col(:, :), z(:, :) !< Centres, palette,
                                                                                            !< values reversed.
   real(real64)                                 :: w, h     !< A cell's size.
   integer(int32)                               :: nc, nr, k, ne !< Columns, rows, entry, entries.

   if (.not. allocated(it%z)) return
   nc = size(it%z, 1, kind=int32)
   nr = size(it%z, 2, kind=int32)
   if (nc == 0_int32 .or. nr == 0_int32) return
   w = (it%bounds(2) - it%bounds(1)) / real(nc, real64)
   h = (it%bounds(4) - it%bounds(3)) / real(nr, real64)
   xc = [(it%bounds(1) + (real(k, real64) - 0.5_real64) * w, k = 1_int32, nc)]
   yc = [(it%bounds(3) + (real(k, real64) - 0.5_real64) * h, k = 1_int32, nr)]
   if (.not. palette) then
      if (allocated(it%cmap)) then
         if (size(it%cmap, 2) >= 2) then
            ne = size(it%cmap, 2, kind=int32)
            pos = [(real(k - 1_int32, real64) / real(ne - 1_int32, real64), k = 1_int32, ne)]
            col = it%cmap(1:3, :)
            call fig%set_palette_gradient(pos, col)
         endif
      endif
      if (it%scale(2) > it%scale(1)) call fig%set_cbrange(it%scale(1), it%scale(2))
      if (it%log_scale) call fig%set_logscale('cb')
      palette = .true.
   else
      call note(unmapped, it, "drawn with the first heatmap's colormap and scale (one palette a panel)")
   endif
   if (w > 0.0_real64 .and. h > 0.0_real64) then
      call fig%image(it%z, xc, yc, title=key_title(it))
   else ! decreasing centres (bounds given high to low): the values and centres reversed along that direction
      z = it%z
      if (w < 0.0_real64) then
         z = z(nc:1:-1, :)
         xc = xc(nc:1:-1)
      endif
      if (h < 0.0_real64) then
         z = z(:, nr:1:-1)
         yc = yc(nr:1:-1)
      endif
      call fig%image(z, xc, yc, title=key_title(it))
   endif
   endsubroutine heatmap

   ! private: styles

   subroutine styled(fig, x, y, it, with)
   !< A line-like series (`lines`, `steps`, `fsteps`) with its line and, when it has markers, as `...points`.
   type(figure_object), intent(inout) :: fig  !< Figure.
   real(real64),        intent(in)    :: x(:) !< Abscissae.
   real(real64),        intent(in)    :: y(:) !< Ordinates.
   type(capture_item),  intent(in)    :: it   !< Item.
   character(len=*),    intent(in)    :: with !< Style.
   logical                            :: has_line !< A line drawn.

   has_line = it%line(4) > 0.0_real64 .and. it%weight > 0.0_real64
   if (has_line) then
      if (it%marker >= 0_int32 .and. trim(with) == 'lines') then
         call fig%plot(x, y, title=key_title(it), with='linespoints', lc=hex(it%line), lw=it%weight, &
                       pt=point_type(it), ps=point_size(it), axes=axes_of(it))
      else
         call fig%plot(x, y, title=key_title(it), with=trim(with), lc=hex(it%line), lw=it%weight, axes=axes_of(it))
         if (it%marker >= 0_int32) call fig%plot(x, y, with='points', lc=hex(marker_color(it)), pt=point_type(it), &
                                                 ps=point_size(it), axes=axes_of(it))
      endif
   elseif (it%marker >= 0_int32) then
      call fig%plot(x, y, title=key_title(it), with='points', lc=hex(marker_color(it)), pt=point_type(it), &
                    ps=point_size(it), axes=axes_of(it))
   endif
   endsubroutine styled

   pure function axes_of(it) result(a)
   !< gnuplot's `axes` of an item (x1y1, x1y2, x2y1, x2y2).
   type(capture_item), intent(in) :: it !< Item.
   character(len=4)               :: a  !< Axes.

   a = 'x'//achar(48 + it%x_axis)//'y'//achar(48 + it%y_axis)
   endfunction axes_of

   pure function key_title(it) result(t)
   !< An item's key title: its label as shown, '' when not in the legend.
   type(capture_item), intent(in) :: it !< Item.
   character(len=:), allocatable  :: t  !< Title.

   t = ''
   if (it%in_legend .and. allocated(it%label)) t = as_shown(it%label)
   endfunction key_title

   pure function as_shown(label) result(s)
   !< A label as FIGURE shows it: up to '##' ('###' too).
   character(len=*), intent(in)  :: label !< Label.
   character(len=:), allocatable :: s     !< Shown part.
   integer                       :: k     !< '##'.

   k = index(label, '##')
   if (k > 0) then
      s = label(1:k - 1)
   else
      s = label
   endif
   endfunction as_shown

   pure function hex(c) result(h)
   !< `#rrggbb` of an RGBA colour in [0, 1] (alpha left out).
   real(real64), intent(in) :: c(4) !< Colour.
   character(len=7)         :: h    !< Hex.
   character(len=16), parameter :: D = '0123456789abcdef' !< Digits.
   integer                  :: k, v !< Channel, its value.

   h = '#'
   do k = 1, 3
      v = max(0, min(255, nint(c(k) * 255.0_real64)))
      h(2 * k:2 * k) = D(v / 16 + 1:v / 16 + 1)
      h(2 * k + 1:2 * k + 1) = D(mod(v, 16) + 1:mod(v, 16) + 1)
   enddo
   endfunction hex

   pure function fill_words(alpha, border) result(w)
   !< gnuplot's fill style of a fill's alpha: `solid` when opaque, `transparent solid a` else; a border or none.
   real(real64), intent(in)      :: alpha  !< Alpha.
   logical,      intent(in)      :: border !< Outlined.
   character(len=:), allocatable :: w      !< Words.
   character(len=8)              :: a      !< Alpha, written.

   if (alpha >= 1.0_real64) then
      w = 'solid 1.0'
   else
      write(a, '(F5.3)') max(0.0_real64, alpha)
      w = 'transparent solid '//trim(adjustl(a))
   endif
   w = w//merge(' border  ', ' noborder', border)
   w = trim(w)
   endfunction fill_words

   pure function marker_color(it) result(c)
   !< A marker's colour: its fill's when filled, else its outline's.
   type(capture_item), intent(in) :: it   !< Item.
   real(real64)                   :: c(4) !< Colour.

   c = merge(it%mfill, it%mline, it%mfill(4) > 0.0_real64)
   endfunction marker_color

   pure function point_type(it) result(pt)
   !< gnuplot's point type of an ImPlot marker (filled when its fill is not transparent): circle 7/6, square 5/4,
   !< diamond 13/12, up 9/8, down 11/10, left and right as up and down, cross 2, plus 1, asterisk 3, vertical and
   !< horizontal as plus.
   type(capture_item), intent(in) :: it     !< Item.
   integer(int32)                 :: pt     !< Point type.
   logical                        :: filled !< Filled.

   filled = it%mfill(4) > 0.0_real64
   select case (it%marker)
   case (0_int32)
      pt = merge(7_int32, 6_int32, filled)
   case (1_int32)
      pt = merge(5_int32, 4_int32, filled)
   case (2_int32)
      pt = merge(13_int32, 12_int32, filled)
   case (3_int32, 6_int32)
      pt = merge(9_int32, 8_int32, filled)
   case (4_int32, 5_int32)
      pt = merge(11_int32, 10_int32, filled)
   case (7_int32)
      pt = 2_int32
   case (9_int32)
      pt = 3_int32
   case default
      pt = 1_int32
   endselect
   endfunction point_type

   pure function point_size(it) result(ps)
   !< gnuplot's point size of a marker radius: a point is 9 pixels wide at size 1.
   type(capture_item), intent(in) :: it !< Item.
   real(real64)                   :: ps !< Point size.

   ps = 2.0_real64 * it%marker_size / 9.0_real64
   endfunction point_size

   subroutine note(unmapped, it, reason)
   !< An item not saved, with the reason.
   character(len=:), allocatable, intent(inout) :: unmapped !< The list.
   type(capture_item),            intent(in)    :: it       !< Item.
   character(len=*),              intent(in)    :: reason   !< Why.

   unmapped = unmapped//trim(CAP_KIND_NAMES(it%kind))//' "'//as_shown(it%label)//'": '//reason//new_line('a')
   endsubroutine note
endsubmodule figure_foresight_export_impl
