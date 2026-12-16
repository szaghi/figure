!< foresight_backend_svg, SVG output device.
module foresight_backend_svg
!< foresight_backend_svg, SVG output device.
!<
!< The document is streamed to `<file>.tmp` and renamed over `<file>` when the page ends, so a viewer polling `<file>`
!< never reads a partial document. The plot area is a nested `<svg class="fs-plot">` whose `viewBox` is the unit square:
!< data geometry lives in unit coordinates, and `vector-effect="non-scaling-stroke"` keeps its line widths in pixels.
!< Panels are `<g class="fs-axes">` carrying their geometry and axis ranges as `data-*` attributes; decorations the
!< interactive viewer regenerates are `<g class="fs-...">` groups. The second y axis and the mirror settings add their
!< attributes only when active or not the default, so a plain panel reads the same as before them.
use foresight_backend, only : arrow_head, axes_view, backend_object, sized_head
use foresight_enhanced, only : has_markup, markup_svg, markup_width
use foresight_format, only : fixed, int_str, latin1_utf8, real_str, xml_escape
use foresight_png, only : png_base64
use foresight_deflate, only : DEFLATE_FAST
use foresight_style, only : pattern_parts
use foresight_sys, only : publish_file
use foresight_font, only : face_of, font_attributes, font_object, text_advance
use foresight_math, only : any_outline, any_upm
use foresight_textlayout, only : has_math, layout_text, math_text_width, placed_glyph
use penf, only : I4P, I8P, R8P

implicit none
private
public :: backend_svg
! the geometry other vector devices share (foresight_backend_pdf): gnuplot's markers, the readout's segments
public :: marker_line, marker_path, segment_path
public :: DIGIT_PITCH, DIGIT_WIDTH, POINT_OFFSET, SEGMENT_WIDTH, SLANT

integer(I4P),     parameter :: PX_DECIMALS    = 2_I4P                        !< Decimals of pixel coordinates.
integer(I4P),     parameter :: UNIT_DECIMALS  = 6_I4P                        !< Decimals of unit-square coordinates.
integer(I4P),     parameter :: PAIRS_PER_LINE = 8_I4P                        !< Coordinate pairs per output line.
character(len=*), parameter :: FONT_FAMILY    = 'Arial,Helvetica,sans-serif' !< Default font family.
character(len=*), parameter :: IMAGE_ATTRIBUTES = ' xmlns:xlink="http://www.w3.org/1999/xlink"'// &
                                                 ' preserveAspectRatio="none" image-rendering="optimizeSpeed"'// &
                                                 ' style="image-rendering:pixelated"' !< Sharp pixels, any scale;
                                                 !< the xlink namespace declared here, the root kept unchanged.
character(len=*), parameter :: SMOOTH_ATTRIBUTES = ' xmlns:xlink="http://www.w3.org/1999/xlink"'// &
                                                  ' preserveAspectRatio="none" image-rendering="optimizeQuality"' !< An
                                                  !< image the viewer interpolates (`with image interpolate`).
! readout geometry, in digit heights
real(R8P),        parameter :: DIGIT_WIDTH    = 0.52_R8P   !< Digit width, between the vertical segment axes.
real(R8P),        parameter :: DIGIT_PITCH    = 0.86_R8P   !< Distance between the cells.
real(R8P),        parameter :: SEGMENT_WIDTH  = 0.13_R8P   !< Segment thickness, also the decimal point side.
real(R8P),        parameter :: POINT_OFFSET   = 0.64_R8P   !< Decimal point left side, from its cell.
real(R8P),        parameter :: SLANT          = 0.14054_R8P !< Slant: tan(8 deg), the bottom shifted left.
real(R8P),        parameter :: SEGMENT_GAP    = 0.35_R8P   !< Gap between segment ends [segment thickness].

type, extends(backend_object) :: backend_svg
   !< SVG output device.
   private
   logical, public :: glyphs = .false. !< Texts drawn from the compiled-in glyphs (gnuplot-style `fontglyphs`: the same
                                       !< shapes as the PDF), each text kept transparent for selection; else by name.
   integer(I4P), public      :: effort = DEFLATE_FAST !< Compression effort of the images' PNGs (foresight_deflate).
   integer(I4P), allocatable :: glyph_face(:)   !< Face of each glyph drawn (`fontglyphs`).
   integer(I4P), allocatable :: glyph_number(:) !< Its glyph index.
   integer(I4P)              :: nglyphs = 0_I4P !< Glyphs drawn.
   logical, public               :: discard = .false. !< Nothing written: a drawing for its ranges alone (gnuplot's
                                                      !< `unknown`).
   integer(I4P)                  :: unit = -1_I4P !< Output unit.
   character(len=:), allocatable :: file          !< Final output file.
   character(len=:), allocatable :: tmp_file      !< File being written.
   real(R8P)                     :: area(4) = 0.0_R8P !< Current plot area: left, top, width, height [px].
   character(len=:), allocatable :: caps          !< Error bar caps of the current plot area, pixel overlay.
   character(len=:), allocatable :: marks         !< Point type markers of the current plot area, pixel overlay.
   logical                       :: spill = .false. !< A marker of the current plot area crosses its border.
   character(len=:), allocatable :: heads         !< Arrowheads of the current plot area, pixel overlay.
   character(len=:), allocatable :: labels        !< Text labels of the data of the current plot area, pixel overlay.
   integer(I4P)                  :: patterns = 0_I4P !< Fill pattern definitions written.
   character(len=:), allocatable :: pattern_key   !< Key of the last pattern definition (pattern, color, space).
   integer(I4P)                  :: series = 0_I4P !< Series of the open group, 0 for none.
   logical                       :: textbox = .false. !< The textbox filter is defined.
   contains
      ! deferred bindings
      procedure, pass(self) :: begin_page
      procedure, pass(self) :: end_page
      procedure, pass(self) :: begin_axes
      procedure, pass(self) :: end_axes
      procedure, pass(self) :: begin_group
      procedure, pass(self) :: end_group
      procedure, pass(self) :: rect
      procedure, pass(self) :: polyline
      procedure, pass(self) :: dots
      procedure, pass(self) :: polygon
      procedure, pass(self) :: image
      procedure, pass(self) :: text
      procedure, pass(self) :: text_raw !< text without the ISO 8859-1 conversion.
      procedure, pass(self) :: begin_plot_area
      procedure, pass(self) :: end_plot_area
      procedure, pass(self) :: data_polyline
      procedure, pass(self) :: data_dots
      procedure, pass(self) :: data_bars
      procedure, pass(self) :: data_polygon
      procedure, pass(self) :: data_image
      procedure, pass(self) :: text_width
      procedure, pass(self) :: text_face
      procedure, pass(self) :: readout
      procedure, pass(self) :: readout_extent
      procedure, pass(self) :: data_arrows
      procedure, pass(self), private :: pattern_fill !< Fill of a polygon, a pattern defined if needed.
      procedure, pass(self) :: data_label
      procedure, pass(self) :: hover !< Text on mouse-over of a point: a transparent disk with its title.
      procedure, pass(self) :: front_area !< The front layer of the plot area: an svg over the overlays.
      procedure, pass(self) :: pixmap     !< A PNG image: an `<image>` of the file as data.
      procedure, pass(self) :: data_label_raw !< data_label without the ISO 8859-1 conversion.
      ! building blocks for extending devices
      procedure, pass(self) :: close_file  !< Close the stream and publish the file atomically.
      procedure, pass(self) :: open_file   !< Open the stream on `<file>.tmp`.
      procedure, pass(self) :: open_svg    !< Write the root `<svg>` start tag.
      procedure, pass(self) :: output_unit !< Unit of the open stream.
      procedure, pass(self) :: put         !< Write a line.
      procedure, pass(self), private :: put_part    !< Write a part of a line.
      procedure, pass(self), private :: write_pairs !< Write coordinate pairs.
      procedure, pass(self), private :: glyph_group !< A text drawn from the glyphs (`fontglyphs`).
      procedure, pass(self)          :: glyph_defs  !< The definitions of the glyphs drawn (the HTML device's too).
endtype backend_svg

contains
   ! deferred bindings
   subroutine begin_page(self, file, width, height, font_size)
   !< Open the output `file` with a page of `width` x `height` px and the default `font_size` [px].
   class(backend_svg), intent(inout) :: self      !< Device.
   character(len=*),   intent(in)    :: file      !< Output file.
   real(R8P),          intent(in)    :: width     !< Page width [px].
   real(R8P),          intent(in)    :: height    !< Page height [px].
   real(R8P),          intent(in)    :: font_size !< Default font size [px].

   call self%open_file(file)
   self%text_size = font_size
   self%nglyphs = 0_I4P
   call self%put('<?xml version="1.0" encoding="UTF-8" standalone="no"?>')
   call self%open_svg(width, height, font_size)
   endsubroutine begin_page

   subroutine end_page(self)
   !< Close the document and publish it atomically.
   class(backend_svg), intent(inout) :: self !< Device.

   if (self%nglyphs > 0_I4P) call self%glyph_defs
   call self%put('</svg>')
   call self%close_file
   endsubroutine end_page

   subroutine begin_axes(self, view)
   !< Open a panel group carrying geometry and axis ranges as `data-*` attributes.
   class(backend_svg), intent(inout) :: self  !< Device.
   type(axes_view),    intent(in)    :: view  !< Panel geometry and axis ranges.
   character(len=:), allocatable     :: extra !< Tick settings attributes, only when set.

   character(len=:), allocatable     :: y2    !< Second y axis attributes, only when active.
   character(len=:), allocatable     :: logs  !< Log flags: x, y, and y2 when active.

   extra = attribute('data-xtics', view%xtics)//attribute('data-ytics', view%ytics)// &
           attribute('data-xformat', view%xformat)//attribute('data-yformat', view%yformat)// &
           attribute('data-xtime', view%xtime)//attribute('data-ytime', view%ytime)
   ! the tick labels drawn again by the viewer: as enhanced text, if any has markup
   if (self%enhanced .and. view%markup) extra = extra//' data-enhanced="1"'
   ! a 3D view: drawn static, the viewer leaves it alone
   if (view%three_d) extra = extra//' data-3d="1"'
   if (any(view%mirror .neqv. [.true., .true., .false.])) &
      extra = extra//' data-mirror="'//flag(view%mirror(1))//' '//flag(view%mirror(2))//' '//flag(view%mirror(3))//'"'
   y2 = ''
   logs = flag(view%xlog)//' '//flag(view%ylog)
   if (view%y2_active) then
      y2 = ' data-y2="'//real_str(view%y2(1))//' '//real_str(view%y2(2))//'"'
      logs = logs//' '//flag(view%y2log)
      extra = extra//attribute('data-y2tics', view%y2tics)//attribute('data-y2format', view%y2format)// &
              attribute('data-y2time', view%y2time)
   endif
   ! the second x axis, only when drawn: its range, log flag, ticks mirrored at the bottom, tick settings
   if (view%x2_active) then
      extra = extra//' data-x2="'//real_str(view%x2(1))//' '//real_str(view%x2(2))//'"'
      if (view%x2log) extra = extra//' data-x2log="1"'
      if (view%x2mirror) extra = extra//' data-x2mirror="1"'
      extra = extra//attribute('data-x2tics', view%x2tics)//attribute('data-x2format', view%x2format)// &
              attribute('data-x2time', view%x2time)
   endif
   ! gnuplot's character cell: the viewer's ticks and tick labels at the places of the page's
   if (view%cell(1) > 0.0_R8P) extra = extra//' data-cell="'//px(view%cell(1))//' '//px(view%cell(2))//' '// &
                                       px(view%cell(3))//' '//px(view%cell(4))//'"'
   call self%put('<g class="fs-axes" data-area="'//px(view%area(1))//' '//px(view%area(2))//' '//px(view%area(3))// &
                 ' '//px(view%area(4))//'" data-x="'//real_str(view%x(1))//' '//real_str(view%x(2))// &
                 '" data-y="'//real_str(view%y(1))//' '//real_str(view%y(2))//'"'//y2//' data-log="'//logs// &
                 '" data-grid="'//flag(view%grid)//'" data-font-size="'//px(view%font_size)//'"'//extra// &
                 attribute('data-grid-lines', view%gridlines)//attribute('data-grid-style', view%gridstyle)//'>')
   contains
      pure function attribute(name, value) result(text)
      !< ` name="value"` (XML escaped), or nothing if `value` is unallocated or empty.
      character(len=*),              intent(in) :: name  !< Attribute name.
      character(len=:), allocatable, intent(in) :: value !< Attribute value.
      character(len=:), allocatable             :: text  !< Attribute text.

      text = ''
      if (.not. allocated(value)) return
      if (len(value) > 0) text = ' '//name//'="'//xml_escape(value)//'"'
      endfunction attribute
   endsubroutine begin_axes

   subroutine end_axes(self)
   !< Close the panel group.
   class(backend_svg), intent(inout) :: self !< Device.

   call self%put('</g>')
   endsubroutine end_axes

   subroutine begin_group(self, name, visible, series)
   !< Open the group of class `name`; hidden with `display="none"` when `visible` is false; a series group carries its
   !< number as `data-series`, as do its overlay markers and caps; `fs-crisp` draws its shapes with crisp edges.
   class(backend_svg), intent(inout)        :: self    !< Device.
   character(len=*),   intent(in)           :: name    !< Group name.
   logical,            intent(in), optional :: visible !< Group shown.
   integer(I4P),       intent(in), optional :: series  !< Series number.
   character(len=:), allocatable            :: line    !< Output line.

   line = '<g class="'//name//'"'
   ! filled cells side by side: no antialiased seams between them (gnuplot's svg)
   if (name == 'fs-crisp') line = line//' shape-rendering="crispEdges"'
   if (present(visible)) then
      if (.not. visible) line = line//' display="none"'
   endif
   self%series = 0_I4P
   if (present(series)) then
      self%series = series
      line = line//series_attribute(series)
   endif
   call self%put(line//'>')
   endsubroutine begin_group

   subroutine end_group(self)
   !< Close the group.
   class(backend_svg), intent(inout) :: self !< Device.

   self%series = 0_I4P
   call self%put('</g>')
   endsubroutine end_group

   subroutine rect(self, x, y, width, height, stroke, fill, line_width)
   !< Rectangle of top-left corner (`x`, `y`) [px].
   class(backend_svg), intent(inout) :: self       !< Device.
   real(R8P),          intent(in)    :: x          !< Left side [px].
   real(R8P),          intent(in)    :: y          !< Top side [px].
   real(R8P),          intent(in)    :: width      !< Width [px].
   real(R8P),          intent(in)    :: height     !< Height [px].
   character(len=*),   intent(in)    :: stroke     !< Stroke color.
   character(len=*),   intent(in)    :: fill       !< Fill color.
   real(R8P),          intent(in)    :: line_width !< Stroke width [px].

   call self%put('<rect x="'//px(x)//'" y="'//px(y)//'" width="'//px(width)//'" height="'//px(height)// &
                 '" fill="'//self%theme%map(fill)//'" stroke="'//self%theme%map(stroke)//'" stroke-width="'// &
                 px(line_width)//'"/>')
   endsubroutine rect

   subroutine polyline(self, x, y, color, line_width, dasharray)
   !< Open polyline through the points (`x`, `y`) [px].
   class(backend_svg), intent(inout) :: self       !< Device.
   real(R8P),          intent(in)    :: x(:)       !< Abscissae [px].
   real(R8P),          intent(in)    :: y(:)       !< Ordinates [px].
   character(len=*),   intent(in)    :: color      !< Stroke color.
   real(R8P),          intent(in)    :: line_width !< Stroke width [px].
   character(len=*),   intent(in)    :: dasharray  !< SVG dash array, empty for solid.

   call self%put_part('<polyline fill="none" stroke="'//self%theme%map(color)//'" stroke-width="'// &
                      px(line_width)//'"'//dash_attribute(dasharray)//' points="')
   call self%write_pairs(x, y, PX_DECIMALS, '', '')
   call self%put('"/>')
   endsubroutine polyline

   subroutine dots(self, x, y, color, diameter, pt, line_width)
   !< Filled round dots centred on the points (`x`, `y`) [px], or point type markers.
   class(backend_svg), intent(inout)        :: self       !< Device.
   real(R8P),          intent(in)           :: x(:)       !< Abscissae [px].
   real(R8P),          intent(in)           :: y(:)       !< Ordinates [px].
   character(len=*),   intent(in)           :: color      !< Fill color.
   real(R8P),          intent(in)           :: diameter   !< Dot diameter, or marker width [px].
   integer(I4P),       intent(in), optional :: pt         !< gnuplot point type; negative or absent: round dots.
   real(R8P),          intent(in), optional :: line_width !< Marker line width [px], default gnuplot's (`marker_line`).

   if (present(pt)) then
      if (pt >= 0_I4P) then
         call self%put(marker_element(x, y, self%theme%map(color), diameter, pt, line_width))
         return
      endif
   endif
   ! a zero-length subpath with round caps renders as a dot of diameter stroke-width
   call self%put_part('<path fill="none" stroke="'//self%theme%map(color)//'" stroke-width="'// &
                      px(diameter)// &
                      '" stroke-linecap="round" d="')
   call self%write_pairs(x, y, PX_DECIMALS, 'M', 'h0')
   call self%put('"/>')
   endsubroutine dots

   subroutine polygon(self, x, y, fill, opacity, stroke, line_width, ghost)
   !< Closed polygon of the vertices (`x`, `y`) [px], filled and stroked; a ghost faintly filled only.
   class(backend_svg), intent(inout) :: self       !< Device.
   real(R8P),          intent(in)    :: x(:)       !< Vertex abscissae [px].
   real(R8P),          intent(in)    :: y(:)       !< Vertex ordinates [px].
   character(len=*),   intent(in)    :: fill       !< Fill color.
   real(R8P),          intent(in)    :: opacity    !< Fill opacity.
   character(len=*),   intent(in)    :: stroke     !< Border color.
   real(R8P),          intent(in)    :: line_width !< Border width [px].
   logical,            intent(in), optional :: ghost !< Unlit cell of a segmented fill.

   character(len=:), allocatable     :: paint      !< Fill paint.

   ! the pattern definition, if any, is written first
   paint = self%pattern_fill(fill, .false., line_width)
   call self%put_part('<path'//polygon_paint(self, paint, opacity, stroke, line_width, ghost)//' d="M')
   call self%write_pairs(x, y, PX_DECIMALS, '', '')
   call self%put('Z"/>')
   endsubroutine polygon

   subroutine image(self, x0, y0, x1, y1, rgba)
   !< Raster image over the box of top-left (`x0`, `y0`) and bottom-right (`x1`, `y1`) corners [px], an embedded PNG.
   class(backend_svg), intent(inout) :: self        !< Device.
   real(R8P),          intent(in)    :: x0          !< Left [px].
   real(R8P),          intent(in)    :: y0          !< Top [px].
   real(R8P),          intent(in)    :: x1          !< Right [px].
   real(R8P),          intent(in)    :: y1          !< Bottom [px].
   integer(I4P),       intent(in)    :: rgba(:,:,:) !< Pixels.

   call self%put('<image x="'//px(x0)//'" y="'//px(y0)//'" width="'//px(x1 - x0)//'" height="'//px(y1 - y0)// &
                 '"'//IMAGE_ATTRIBUTES//' xlink:href="data:image/png;base64,'//png_base64(rgba, self%effort)//'"/>')
   endsubroutine image

   subroutine text(self, x, y, string, anchor, sup, rotate, color)
   !< Text (`text_raw`), ISO 8859-1 texts in UTF-8 first (`latin1`).
   class(backend_svg), intent(inout)        :: self   !< Device.
   real(R8P),          intent(in)           :: x      !< Anchor abscissa [px].
   real(R8P),          intent(in)           :: y      !< Anchor ordinate (baseline) [px].
   character(len=*),   intent(in)           :: string !< Text.
   character(len=*),   intent(in)           :: anchor !< Horizontal anchor: `start`, `middle` or `end`.
   character(len=*),   intent(in), optional :: sup    !< Superscript appended to `string`.
   real(R8P),          intent(in), optional :: rotate !< Rotation.
   character(len=*),   intent(in), optional :: color  !< Text color.

   if (self%latin1) then
      call self%text_raw(x, y, latin1_utf8(string), anchor, sup, rotate, color)
   else
      call self%text_raw(x, y, string, anchor, sup, rotate, color)
   endif
   endsubroutine text

   subroutine text_raw(self, x, y, string, anchor, sup, rotate, color)
   !< Text whose baseline passes through the anchor point (`x`, `y`) [px], in `color` if given.
   class(backend_svg), intent(inout)        :: self   !< Device.
   real(R8P),          intent(in)           :: x      !< Anchor abscissa [px].
   real(R8P),          intent(in)           :: y      !< Anchor ordinate (baseline) [px].
   character(len=*),   intent(in)           :: string !< Text.
   character(len=*),   intent(in)           :: anchor !< Horizontal anchor: `start`, `middle` or `end`.
   character(len=*),   intent(in), optional :: sup    !< Superscript appended to `string`.
   real(R8P),          intent(in), optional :: rotate !< Rotation about the anchor point [deg, clockwise].
   character(len=*),   intent(in), optional :: color  !< Text color, the frame's if absent.
   character(len=:), allocatable            :: line   !< Output line.
   character(len=:), allocatable            :: runs   !< Enhanced text runs.
   logical                                  :: math   !< The text holds TeX math: drawn from the glyphs.

   math = .not. self%literal .and. has_math(string)
   line = '<text x="'//px(x)//'" y="'//px(y)//'"'//font_attributes(self%font, self%font%size)
   if (self%glyphs .or. math) line = line//' fill-opacity="0"'
   if (self%boxed) line = line//textbox_attribute(self)
   if (anchor /= 'start') line = line//' text-anchor="'//anchor//'"'
   if (present(rotate)) line = line//' transform="rotate('//px(rotate)//' '//px(x)//' '//px(y)//')"'
   if (present(color)) line = line//' fill="'//self%theme%map(color)//'"'
   if (self%enhanced .and. .not. self%literal .and. has_markup(string) .and. .not. math) then
      ! gnuplot's enhanced text: styled runs, the blanks at their ends kept (a renderer may strip them per <tspan>); a
      ! text holding math keeps its source under its glyphs
      runs = markup_svg(string, self%font%size_px(self%text_size))
      if (index(runs, '<tspan') > 0) line = line//' xml:space="preserve"'
      line = line//'>'//runs
   else
      line = line//'>'//xml_escape(string)
   endif
   if (present(sup)) then
      if (len(sup) > 0) line = line//'<tspan dy="-0.45em" font-size="0.75em">'//xml_escape(sup)//'</tspan>'
   endif
   if (self%glyphs .or. math) then
      ! the text kept, transparent (selection, search, screen readers), its glyphs drawn over it (always for TeX math,
      ! which no font sets)
      call self%put(line//'</text>')
      block
         character(len=:), allocatable :: super !< Superscript.
         character(len=:), allocatable :: ink   !< Color.
         real(R8P)                     :: angle !< Rotation.

         super = ''
         if (present(sup)) super = sup
         ink = ''
         if (present(color)) ink = self%theme%map(color)
         angle = 0.0_R8P
         if (present(rotate)) angle = rotate
         call self%put(self%glyph_group(x, y, string, anchor, super, angle, ink))
      endblock
      return
   endif
   call self%put(line//'</text>')
   endsubroutine text_raw

   subroutine begin_plot_area(self, x, y, width, height)
   !< Open the clipped plot area; its user space is the unit square, y upward.
   class(backend_svg), intent(inout) :: self   !< Device.
   real(R8P),          intent(in)    :: x      !< Left side [px].
   real(R8P),          intent(in)    :: y      !< Top side [px].
   real(R8P),          intent(in)    :: width  !< Width [px].
   real(R8P),          intent(in)    :: height !< Height [px].

   self%area = [x, y, width, height]
   self%caps = ''
   self%marks = ''
   self%spill = .false.
   self%heads = ''
   self%labels = ''
   ! the glow is applied in page pixels, around the plot area and its overlays: inside, the unit square would scale it
   if (self%theme%glow) call self%put('<g class="fs-glow" filter="url(#fs-glow)">')
   call self%put('<svg class="fs-plot" x="'//px(x)//'" y="'//px(y)//'" width="'//px(width)//'" height="'//px(height)// &
                 '" viewBox="0 0 1 1" preserveAspectRatio="none" overflow="hidden">')
   endsubroutine begin_plot_area

   subroutine end_plot_area(self)
   !< Close the plot area, then write the overlays of error bar caps and point type markers (pixel space, clipped to the
   !< plot area): they keep their pixel size under zoom, the interactive viewer regenerates them from the data.
   class(backend_svg), intent(inout) :: self !< Device.

   call self%put('</svg>')
   call overlay('fs-caps', self%caps)
   call overlay('fs-marks', self%marks)
   call overlay('fs-heads', self%heads)
   call overlay('fs-labels', self%labels)
   if (self%theme%glow) call self%put('</g>')
   self%caps = ''
   self%marks = ''
   self%heads = ''
   self%labels = ''
   contains
      subroutine overlay(name, content)
      !< Overlay `name` holding `content`, nothing if empty.
      character(len=*), intent(in) :: name    !< Overlay class.
      character(len=*), intent(in) :: content !< Elements.

      if (len(content) == 0) return
      ! markers are drawn whole across the border (gnuplot `unset clip points`): only their overlay overflows
      call self%put('<svg class="'//name//'" x="'//px(self%area(1))//'" y="'//px(self%area(2))//'" width="'// &
                    px(self%area(3))//'" height="'//px(self%area(4))//'" viewBox="0 0 '//px(self%area(3))//' '// &
                    px(self%area(4))//'" overflow="'//trim(merge('visible', 'hidden ', &
                    name == 'fs-marks' .and. self%spill))//'">')
      call self%put(content//'</svg>')
      endsubroutine overlay
   endsubroutine end_plot_area

   subroutine data_polyline(self, x, y, color, line_width, dasharray)
   !< Open polyline through the points (`x`, `y`) [unit square].
   class(backend_svg), intent(inout) :: self       !< Device.
   real(R8P),          intent(in)    :: x(:)       !< Abscissae [unit].
   real(R8P),          intent(in)    :: y(:)       !< Ordinates [unit].
   character(len=*),   intent(in)    :: color      !< Stroke color.
   real(R8P),          intent(in)    :: line_width !< Stroke width [px].
   character(len=*),   intent(in)    :: dasharray  !< SVG dash array, empty for solid.

   call self%put_part('<polyline fill="none" stroke="'//self%theme%map(color)//'" stroke-width="'// &
                      px(line_width)//'" stroke-linejoin="round" '// &
                      'vector-effect="non-scaling-stroke"'//dash_attribute(dasharray)//' points="')
   call self%write_pairs(x, 1.0_R8P - y, UNIT_DECIMALS, '', '')
   call self%put('"/>')
   endsubroutine data_polyline

   subroutine data_dots(self, x, y, color, diameter, pt, line_width)
   !< Filled round dots centred on the points (`x`, `y`) [unit square], or point type markers.
   !<
   !< Markers keep their shape only in pixels: the plot area holds their centres as an invisible `fs-pts` path of
   !< `M` moves (unit square) carrying the marker as `data-*` attributes, and the markers are queued for the pixel
   !< overlay written by `end_plot_area`, which the interactive viewer regenerates from the centres after a zoom.
   class(backend_svg), intent(inout)        :: self       !< Device.
   real(R8P),          intent(in)           :: x(:)       !< Abscissae [unit].
   real(R8P),          intent(in)           :: y(:)       !< Ordinates [unit].
   character(len=*),   intent(in)           :: color      !< Fill color.
   real(R8P),          intent(in)           :: diameter   !< Dot diameter, or marker width [px].
   integer(I4P),       intent(in), optional :: pt         !< gnuplot point type; negative or absent: round dots.
   real(R8P),          intent(in), optional :: line_width !< Marker line width [px], default gnuplot's (`marker_line`).
   real(R8P)                                :: width      !< Marker line width [px].

   if (present(pt)) then
      if (pt >= 0_I4P) then
         width = marker_line(diameter, pt)
         if (present(line_width)) width = line_width
         call self%put_part('<path class="fs-pts" data-pt="'//int_str(int(pt, I8P))// &
                            '" data-size="'//px(diameter)//'" data-lw="'//px(width)// &
                            '" data-color="'//self%theme%map(color)//'" fill="none" stroke="none" d="')
         call self%write_pairs(x, 1.0_R8P - y, UNIT_DECIMALS, 'M', '')
         call self%put('"/>')
         ! the widest marker (the diamond) reaches 1.414 half widths from its centre, plus half its line
         if (any(min(x, 1.0_R8P - x) * self%area(3) < 0.71_R8P * diameter + 0.5_R8P * width .or. &
                 min(y, 1.0_R8P - y) * self%area(4) < 0.71_R8P * diameter + 0.5_R8P * width)) self%spill = .true.
         self%marks = self%marks//marker_element(x * self%area(3), (1.0_R8P - y) * self%area(4), &
                                                 self%theme%map(color), diameter, &
                                                 pt, width, self%series)//new_line('a')
         return
      endif
   endif
   call self%put_part('<path fill="none" stroke="'//self%theme%map(color)//'" stroke-width="'// &
                      px(diameter)// &
                      '" stroke-linecap="round" vector-effect="non-scaling-stroke" d="')
   call self%write_pairs(x, 1.0_R8P - y, UNIT_DECIMALS, 'M', 'h0')
   call self%put('"/>')
   endsubroutine data_dots

   subroutine data_bars(self, x1, y1, x2, y2, color, line_width, cap, vertical)
   !< Error bars [unit square] as one path of `Mx1,y1Lx2,y2` segments, classed `fs-ybars`/`fs-xbars` with the cap length
   !< in `data-cap`; caps are queued for the pixel overlay written by `end_plot_area`.
   class(backend_svg), intent(inout) :: self       !< Device.
   real(R8P),          intent(in)    :: x1(:)      !< Bar start abscissae.
   real(R8P),          intent(in)    :: y1(:)      !< Bar start ordinates.
   real(R8P),          intent(in)    :: x2(:)      !< Bar end abscissae.
   real(R8P),          intent(in)    :: y2(:)      !< Bar end ordinates.
   character(len=*),   intent(in)    :: color      !< Stroke color.
   real(R8P),          intent(in)    :: line_width !< Stroke width [px].
   real(R8P),          intent(in)    :: cap        !< Cap length [px].
   logical,            intent(in)    :: vertical   !< Vertical bars (horizontal caps), else horizontal.
   character(len=:), allocatable     :: kind       !< Bar class.
   real(R8P)                         :: h          !< Half cap length [px].
   real(R8P)                         :: p(2)       !< Bar end in the overlay [px].
   integer(I4P)                      :: i          !< Counter.
   integer(I4P)                      :: e          !< End counter.

   if (size(x1) == 0) return
   kind = merge('fs-ybars', 'fs-xbars', vertical)
   call self%put_part('<path class="'//kind//'" data-cap="'//px(cap)//'" fill="none" stroke="'// &
                      self%theme%map(color)//'" stroke-width="'//px(line_width)// &
                      '" vector-effect="non-scaling-stroke" d="')
   do i = 1_I4P, size(x1, kind=I4P)
      if (i > 1_I4P) then
         if (modulo(i - 1_I4P, PAIRS_PER_LINE / 2_I4P) == 0_I4P) call self%put('')
      endif
      call self%put_part('M'//fixed(x1(i), UNIT_DECIMALS)//','// &
                         fixed(1.0_R8P - y1(i), UNIT_DECIMALS)//'L'//fixed(x2(i), UNIT_DECIMALS)// &
                         ','//fixed(1.0_R8P - y2(i), UNIT_DECIMALS))
   enddo
   call self%put('"/>')
   h = 0.5_R8P * cap
   if (self%series > 0_I4P) self%caps = self%caps//'<g'//series_attribute(self%series)//'>'//new_line('a')
   do i = 1_I4P, size(x1, kind=I4P)
      do e = 1_I4P, 2_I4P
         if (e == 1_I4P) then
            p = [x1(i) * self%area(3), (1.0_R8P - y1(i)) * self%area(4)]
         else
            p = [x2(i) * self%area(3), (1.0_R8P - y2(i)) * self%area(4)]
         endif
         if (vertical) then
            self%caps = self%caps//'<line x1="'//px(p(1) - h)//'" y1="'//px(p(2))//'" x2="'//px(p(1) + h)// &
                        '" y2="'//px(p(2))//'" stroke="'//self%theme%map(color)//'" stroke-width="'//px(line_width)// &
                       '"/>'//new_line('a')
         else
            self%caps = self%caps//'<line x1="'//px(p(1))//'" y1="'//px(p(2) - h)//'" x2="'//px(p(1))// &
                        '" y2="'//px(p(2) + h)//'" stroke="'//self%theme%map(color)//'" stroke-width="'// &
                       px(line_width)//'"/>'//new_line('a')
         endif
      enddo
   enddo
   if (self%series > 0_I4P) self%caps = self%caps//'</g>'//new_line('a')
   endsubroutine data_bars

   function pattern_fill(self, fill, unit, line_width) result(paint)
   !< Paint of the `fill` of a polygon: the fill itself, or for a pattern fill (foresight_style `fill_color`) a
   !< reference to its definition, written before the polygon (once while pattern, color, width and space do not
   !< change): an 8 px tile of gnuplot's svg terminal, in page pixels or (`unit`) mapped to the unit square of the plot
   !< area, its lines as wide as the polygon's border (gnuplot's tile inherits the line width in effect; 1 px without).
   class(backend_svg), intent(inout) :: self       !< Device.
   character(len=*),   intent(in)    :: fill       !< Fill color, or pattern fill.
   logical,            intent(in)    :: unit       !< The polygon is in the unit square of the plot area.
   real(R8P),          intent(in)    :: line_width !< Border width [px], not positive without a border.
   character(len=:), allocatable     :: paint   !< Fill paint.
   character(len=:), allocatable     :: color   !< Pattern color.
   character(len=:), allocatable     :: key     !< Definition key.
   character(len=:), allocatable     :: lines   !< Pattern path.
   character(len=:), allocatable     :: width   !< Line width of the tile.
   integer(I4P)                      :: pattern !< Pattern number.

   call pattern_parts(fill, pattern, color)
   paint = fill
   if (pattern == 0_I4P) return
   width = '1'
   if (line_width > 0.0_R8P) width = px(line_width)
   key = int_str(int(pattern, I8P))//color//' '//width
   if (unit) key = key//px(self%area(3))//px(self%area(4))
   if (allocated(self%pattern_key)) then
      if (self%pattern_key == key) then
         paint = 'url(#fs-pattern-'//int_str(int(self%patterns, I8P))//')'
         return
      endif
   endif
   select case (pattern)
   case (1_I4P)
      lines = 'M0,0 L8,8 M0,8 L8,0'
   case (2_I4P)
      lines = 'M0,0 L8,8 M0,8 L8,0 M0,4 L4,8 L8,4 L4,0 L0,4'
   case (4_I4P)
      lines = 'M-4,0 L8,12 M0,-4 L12,8'
   case (5_I4P)
      lines = 'M-4,8 L8,-4 M0,12 L12,0'
   case (6_I4P)
      lines = 'M-2,8 L4,-4 M0,12 L8,-4 M4,12 L10,0'
   case default
      lines = 'M-2,0 L4,12 M0,-4 L8,12 M4,-4 L10,8'
   endselect
   self%patterns = self%patterns + 1_I4P
   self%pattern_key = key
   paint = 'url(#fs-pattern-'//int_str(int(self%patterns, I8P))//')'
   if (unit) then
      call self%put('<defs><pattern id="fs-pattern-'//int_str(int(self%patterns, I8P))//'" patternUnits="userSpaceOnUse" '// &
                    'width="8" height="8" patternTransform="scale('//fixed(1.0_R8P / self%area(3), UNIT_DECIMALS)//' '// &
                    fixed(1.0_R8P / self%area(4), UNIT_DECIMALS)//')"><path d="'//lines//'" fill="none" stroke="'// &
                    self%theme%map(color)//'" stroke-width="'//width//'"/></pattern></defs>')
   else
      call self%put('<defs><pattern id="fs-pattern-'//int_str(int(self%patterns, I8P))//'" patternUnits="userSpaceOnUse" '// &
                    'width="8" height="8"><path d="'//lines//'" fill="none" stroke="'//self%theme%map(color)// &
                    '" stroke-width="'//width//'"/></pattern></defs>')
   endif
   endfunction pattern_fill

   subroutine data_arrows(self, x1, y1, x2, y2, color, line_width, head, filled)
   !< Arrows [unit square]: the shafts as one path of `Mx1,y1Lx2,y2` segments classed `fs-vectors` (the heads as
   !< `data-head`, `data-filled`), the heads queued for the pixel overlay written by `end_plot_area`, which the
   !< interactive viewer regenerates after a zoom.
   class(backend_svg), intent(inout) :: self       !< Device.
   real(R8P),          intent(in)    :: x1(:)      !< Tail abscissae [unit].
   real(R8P),          intent(in)    :: y1(:)      !< Tail ordinates [unit].
   real(R8P),          intent(in)    :: x2(:)      !< Tip abscissae [unit].
   real(R8P),          intent(in)    :: y2(:)      !< Tip ordinates [unit].
   character(len=*),   intent(in)    :: color      !< Stroke color.
   real(R8P),          intent(in)    :: line_width !< Stroke width [px].
   integer(I4P),       intent(in)    :: head       !< Heads: 0 none, 1 end, 2 start, 3 both.
   logical,            intent(in)    :: filled     !< Filled heads.
   real(R8P)                         :: p(2, 2)    !< Tail and tip [px in the overlay].
   integer(I4P)                      :: i          !< Counter.

   if (size(x1) == 0) return
   call self%put_part('<path class="fs-vectors" data-head="'//int_str(int(head, I8P))//'"')
   ! a head size of its own (gnuplot `size L,A`), the viewer's too
   if (self%head_px(1) > 0.0_R8P) call self%put_part(' data-length="'//px(self%head_px(1))// &
                                                    '" data-angle="'//px(self%head_px(2))//'"')
   if (self%head_px(1) > 0.0_R8P .and. self%head_fixed) call self%put_part(' data-fixed="1"')
   call self%put_part(' data-filled="'//flag(filled)//'" fill="none" stroke="'// &
                      self%theme%map(color)//'" stroke-width="'//px(line_width)// &
                      '" vector-effect="non-scaling-stroke" d="')
   do i = 1_I4P, size(x1, kind=I4P)
      if (i > 1_I4P) then
         if (modulo(i - 1_I4P, PAIRS_PER_LINE / 2_I4P) == 0_I4P) call self%put('')
      endif
      call self%put_part('M'//fixed(x1(i), UNIT_DECIMALS)//','// &
                         fixed(1.0_R8P - y1(i), UNIT_DECIMALS)//'L'//fixed(x2(i), UNIT_DECIMALS)// &
                         ','//fixed(1.0_R8P - y2(i), UNIT_DECIMALS))
   enddo
   call self%put('"/>')
   if (head == 0_I4P) return
   if (self%series > 0_I4P) self%heads = self%heads//'<g'//series_attribute(self%series)//'>'//new_line('a')
   do i = 1_I4P, size(x1, kind=I4P)
      p(:, 1) = [x1(i) * self%area(3), (1.0_R8P - y1(i)) * self%area(4)]
      p(:, 2) = [x2(i) * self%area(3), (1.0_R8P - y2(i)) * self%area(4)]
      if (head == 1_I4P .or. head == 3_I4P) call add_head(p(:, 1), p(:, 2))
      if (head == 2_I4P .or. head == 3_I4P) call add_head(p(:, 2), p(:, 1))
   enddo
   if (self%series > 0_I4P) self%heads = self%heads//'</g>'//new_line('a')
   contains
      subroutine add_head(tail, tip)
      !< Queue the head at `tip` of the shaft from `tail`.
      real(R8P), intent(in) :: tail(2)     !< Tail [px].
      real(R8P), intent(in) :: tip(2)      !< Tip [px].
      real(R8P)             :: barbs(2, 2) !< Barb ends [px].
      character(len=:), allocatable :: points !< Vertices.

      if (self%head_px(1) > 0.0_R8P) then
         call sized_head(tail, tip, self%head_px(1), self%head_px(2), barbs, fixed=self%head_fixed)
      else
         call arrow_head(tail, tip, barbs)
      endif
      points = px(barbs(1, 1))//','//px(barbs(2, 1))//' '//px(tip(1))//','//px(tip(2))//' '//px(barbs(1, 2))//','// &
               px(barbs(2, 2))
      if (filled) then
         self%heads = self%heads//'<polygon points="'//points//'" fill="'//self%theme%map(color)//'" stroke="'// &
                      self%theme%map(color)//'" stroke-width="'//px(line_width)//'"/>'//new_line('a')
      else
         self%heads = self%heads//'<polyline points="'//points//'" fill="none" stroke="'//self%theme%map(color)// &
                      '" stroke-width="'//px(line_width)//'"/>'//new_line('a')
      endif
      endsubroutine add_head
   endsubroutine data_arrows

   subroutine pixmap(self, x, y, width, height, png)
   !< The PNG image `png` (base64) with its top left corner at (`x`, `y`), `width` x `height` [px], stretched: an
   !< `<image>` holding the file, as gnuplot's svg `set pixmap`.
   class(backend_svg), intent(inout) :: self   !< Device.
   real(R8P),          intent(in)    :: x      !< Left side [px].
   real(R8P),          intent(in)    :: y      !< Top side [px].
   real(R8P),          intent(in)    :: width  !< Width [px].
   real(R8P),          intent(in)    :: height !< Height [px].
   character(len=*),   intent(in)    :: png    !< The PNG file, base64.

   call self%put('<image x="'//px(x)//'" y="'//px(y)//'" width="'//px(width)//'" height="'//px(height)// &
                 '" xmlns:xlink="http://www.w3.org/1999/xlink" preserveAspectRatio="none" '// &
                 'xlink:href="data:image/png;base64,'//png//'"/>')
   endsubroutine pixmap

   subroutine front_area(self, opening, separate)
   !< Open (`opening`) or close the front layer of the plot area: an svg of the plot area's geometry (`fs-front`,
   !< zoomed with it by the viewer) written after the overlays, so that gnuplot's `front` objects cover the markers.
   class(backend_svg), intent(inout) :: self     !< Device.
   logical,            intent(in)    :: opening  !< Open, else close.
   logical,            intent(out)   :: separate !< A layer of its own.

   separate = .true.
   if (opening) then
      call self%put('<svg class="fs-front" x="'//px(self%area(1))//'" y="'//px(self%area(2))//'" width="'// &
                    px(self%area(3))//'" height="'//px(self%area(4))// &
                    '" viewBox="0 0 1 1" preserveAspectRatio="none" overflow="hidden">')
   else
      call self%put('</svg>')
   endif
   endsubroutine front_area

   subroutine hover(self, x, y, text, diameter)
   !< gnuplot's hypertext: `text` shown on mouse-over of the point (`x`, `y`) [unit square], a transparent disk of
   !< `diameter` [px] (at least 8) over the markers carrying it as its title (the browser's tooltip).
   class(backend_svg), intent(inout) :: self     !< Device.
   real(R8P),          intent(in)    :: x        !< Abscissa [unit].
   real(R8P),          intent(in)    :: y        !< Ordinate [unit].
   character(len=*),   intent(in)    :: text     !< Text.
   real(R8P),          intent(in)    :: diameter !< Sensitive disk [px].
   character(len=:), allocatable     :: plain    !< Text, ISO 8859-1 in UTF-8.

   plain = text
   if (self%latin1) plain = latin1_utf8(text)
   self%marks = self%marks//'<circle class="fs-hover" cx="'//px(x * self%area(3))//'" cy="'// &
                px((1.0_R8P - y) * self%area(4))//'" r="'//px(0.5_R8P * max(diameter, 8.0_R8P))// &
                '" fill="transparent"><title>'//xml_escape(plain)//'</title></circle>'//new_line('a')
   endsubroutine hover

   subroutine data_label(self, x, y, string, anchor, rotate, color, dx, dy)
   !< Text at a data point (`data_label_raw`), ISO 8859-1 texts in UTF-8 first (`latin1`).
   class(backend_svg), intent(inout) :: self   !< Device.
   real(R8P),          intent(in)    :: x      !< Anchor abscissa [unit].
   real(R8P),          intent(in)    :: y      !< Anchor ordinate [unit].
   character(len=*),   intent(in)    :: string !< Text.
   character(len=*),   intent(in)    :: anchor !< Horizontal anchor: `start`, `middle` or `end`.
   real(R8P),          intent(in)    :: rotate !< Rotation [deg, counterclockwise].
   character(len=*),   intent(in)    :: color  !< Text color.
   real(R8P),          intent(in)    :: dx     !< Horizontal offset [px].
   real(R8P),          intent(in)    :: dy     !< Vertical offset [px, downward].

   if (self%latin1) then
      call self%data_label_raw(x, y, latin1_utf8(string), anchor, rotate, color, dx, dy)
   else
      call self%data_label_raw(x, y, string, anchor, rotate, color, dx, dy)
   endif
   endsubroutine data_label

   subroutine data_label_raw(self, x, y, string, anchor, rotate, color, dx, dy)
   !< Text anchored at a data point [unit square], queued for the pixel overlay of the labels: each `fs-label` text
   !< carries its anchor (`data-u`, `data-v`, unit square, y downward) and offset (`data-dx`, `data-dy`) for the
   !< interactive viewer to move it after a zoom.
   class(backend_svg), intent(inout) :: self   !< Device.
   real(R8P),          intent(in)    :: x      !< Anchor abscissa [unit].
   real(R8P),          intent(in)    :: y      !< Anchor ordinate [unit].
   character(len=*),   intent(in)    :: string !< Text.
   character(len=*),   intent(in)    :: anchor !< Horizontal anchor: `start`, `middle` or `end`.
   real(R8P),          intent(in)    :: rotate !< Rotation [deg, counterclockwise].
   character(len=*),   intent(in)    :: color  !< Text color.
   real(R8P),          intent(in)    :: dx     !< Horizontal offset [px].
   real(R8P),          intent(in)    :: dy     !< Vertical offset [px, downward].
   character(len=:), allocatable     :: line   !< Element.
   character(len=:), allocatable     :: runs   !< Enhanced text runs.
   real(R8P)                         :: p(2)   !< Text position [px in the overlay].

   p = [x * self%area(3) + dx, (1.0_R8P - y) * self%area(4) + dy]
   line = '<text class="fs-label"'
   if (self%series > 0_I4P) line = line//series_attribute(self%series)
   if (self%boxed) line = line//textbox_attribute(self)
   line = line//' data-u="'//fixed(x, UNIT_DECIMALS)//'" data-v="'//fixed(1.0_R8P - y, UNIT_DECIMALS)//'" data-dx="'// &
          px(dx)//'" data-dy="'//px(dy)//'" x="'//px(p(1))//'" y="'//px(p(2))//'"'
   if (anchor /= 'start') line = line//' text-anchor="'//anchor//'"'
   if (rotate /= 0.0_R8P) line = line//' data-rotate="'//px(-rotate)//'" transform="rotate('//px(-rotate)//' '// &
                                 px(p(1))//' '//px(p(2))//')"'
   line = line//' fill="'//self%theme%map(color)//'"'//font_attributes(self%font, self%font%size)
   if (self%glyphs) line = line//' fill-opacity="0"'
   if (self%enhanced .and. .not. self%literal .and. has_markup(string)) then
      ! gnuplot's enhanced text, as `text` (cities.dem's `{/=3 Arras}`)
      runs = markup_svg(string, self%font%size_px(self%text_size))
      if (index(runs, '<tspan') > 0) line = line//' xml:space="preserve"'
      line = line//'>'//runs//'</text>'
   else
      line = line//'>'//xml_escape(string)//'</text>'
   endif
   self%labels = self%labels//line//new_line('a')
   if (self%glyphs) self%labels = self%labels//self%glyph_group(p(1), p(2), string, anchor, '', -rotate, &
                                                                self%theme%map(color))//new_line('a')
   endsubroutine data_label_raw

   function textbox_attribute(self) result(attribute)
   !< The filter attribute of a boxed text, gnuplot's svg textbox: the background flooding the text's bounding box (no
   !< border, no margin, as gnuplot's svg terminal draws it); the filter defined once, before its first use.
   class(backend_svg), intent(inout) :: self      !< Device.
   character(len=:), allocatable     :: attribute !< Attribute.

   if (.not. self%textbox) then
      call self%put('<defs><filter id="textbox" filterUnits="objectBoundingBox" x="0" y="0" height="1" width="1">'// &
                    '<feFlood flood-color="'//self%theme%map('white')//'" flood-opacity="1" result="bgnd"/>'// &
                    '<feComposite in="SourceGraphic" in2="bgnd" operator="atop"/></filter></defs>')
      self%textbox = .true.
   endif
   attribute = ' filter="url(#textbox)"'
   endfunction textbox_attribute

   subroutine data_polygon(self, x, y, fill, opacity, stroke, line_width, ghost)
   !< Closed polygon of the vertices (`x`, `y`) [unit square], clipped by the plot area; its border keeps its pixel width
   !< under zoom.
   class(backend_svg), intent(inout) :: self       !< Device.
   real(R8P),          intent(in)    :: x(:)       !< Vertex abscissae [unit].
   real(R8P),          intent(in)    :: y(:)       !< Vertex ordinates [unit].
   character(len=*),   intent(in)    :: fill       !< Fill color.
   real(R8P),          intent(in)    :: opacity    !< Fill opacity.
   character(len=*),   intent(in)    :: stroke     !< Border color.
   real(R8P),          intent(in)    :: line_width !< Border width [px].
   logical,            intent(in), optional :: ghost !< Unlit cell of a segmented fill.

   character(len=:), allocatable     :: paint      !< Fill paint.

   ! the pattern definition, if any, is written first
   paint = self%pattern_fill(fill, .true., line_width)
   call self%put_part('<path'//polygon_paint(self, paint, opacity, stroke, line_width, ghost)// &
                      ' vector-effect="non-scaling-stroke" d="M')
   call self%write_pairs(x, 1.0_R8P - y, UNIT_DECIMALS, '', '')
   call self%put('Z"/>')
   endsubroutine data_polygon

   subroutine data_image(self, x0, y0, x1, y1, rgba)
   !< Raster image over the box of bottom-left (`x0`, `y0`) and top-right (`x1`, `y1`) corners [unit square], an
   !< embedded PNG in the plot area: zoomed with the data, its pixels kept sharp (`pixelated`), or interpolated by the
   !< viewer (`smooth_images`).
   class(backend_svg), intent(inout) :: self        !< Device.
   real(R8P),          intent(in)    :: x0          !< Left [unit].
   real(R8P),          intent(in)    :: y0          !< Bottom [unit].
   real(R8P),          intent(in)    :: x1          !< Right [unit].
   real(R8P),          intent(in)    :: y1          !< Top [unit].
   integer(I4P),       intent(in)    :: rgba(:,:,:) !< Pixels.

   if (self%smooth_images) then
      call self%put('<image x="'//fixed(x0, UNIT_DECIMALS)//'" y="'//fixed(1.0_R8P - y1, UNIT_DECIMALS)//'" width="'// &
                    fixed(x1 - x0, UNIT_DECIMALS)//'" height="'//fixed(y1 - y0, UNIT_DECIMALS)//'"'// &
                    SMOOTH_ATTRIBUTES//' xlink:href="data:image/png;base64,'//png_base64(rgba, self%effort)//'"/>')
   else
      call self%put('<image x="'//fixed(x0, UNIT_DECIMALS)//'" y="'//fixed(1.0_R8P - y1, UNIT_DECIMALS)//'" width="'// &
                    fixed(x1 - x0, UNIT_DECIMALS)//'" height="'//fixed(y1 - y0, UNIT_DECIMALS)//'"'// &
                    IMAGE_ATTRIBUTES//' xlink:href="data:image/png;base64,'//png_base64(rgba, self%effort)//'"/>')
   endif
   endsubroutine data_image

   pure function text_width(self, string, sup, font_size) result(width)
   !< Width of `string` with its superscript `sup` [px], from the compiled-in fonts (foresight_font): the face of the
   !< texts written now (`self%font`, unset parts the page's family), kerned; the superscript at 0.75 size.
   class(backend_svg), intent(in) :: self      !< Device.
   character(len=*),   intent(in) :: string    !< Text.
   character(len=*),   intent(in) :: sup       !< Superscript.
   real(R8P),          intent(in) :: font_size !< Font size [px].
   real(R8P)                      :: width     !< Width [px].
   integer(I4P)                   :: face      !< Face.

   face = self%text_face()
   if (.not. self%literal .and. has_math(string)) then
      ! TeX math among the text (foresight_math)
      if (self%latin1) then
         width = math_text_width(latin1_utf8(string), self%enhanced .and. has_markup(string), face, font_size, sup)
      else
         width = math_text_width(string, self%enhanced .and. has_markup(string), face, font_size, sup)
      endif
      return
   endif
   if (self%enhanced .and. .not. self%literal .and. has_markup(string)) then
      if (self%latin1) then
         width = markup_width(latin1_utf8(string), font_size, face)
      else
         width = markup_width(string, font_size, face)
      endif
   elseif (self%latin1) then
      width = text_advance(latin1_utf8(string), face, font_size)
   else
      width = text_advance(string, face, font_size)
   endif
   if (len(sup) > 0) width = width + text_advance(sup, face, 0.75_R8P * font_size)
   endfunction text_width

   pure function text_face(self) result(face)
   !< The compiled-in face (foresight_fontdata, 1-8) of the texts written now: `self%font`, its family the page's when
   !< unset (`set terminal ... font`, else Arial: the sans face).
   class(backend_svg), intent(in) :: self !< Device.
   integer(I4P)                   :: face !< Face.
   type(font_object)              :: font !< Font of the texts written now.

   font = self%font
   if (len_trim(font%family) == 0) font%family = self%page_family
   face = face_of(font)
   endfunction text_face

   subroutine readout(self, x, y, height, masks, label, prefix, suffix, color, font_size)
   !< Seven-segment readout of top-left corner (`x`, `y`) [px], a `<g class="fs-readout">`: the bold label above a
   !< glass slanted by 8 degrees, the unlit segments drawn faintly (`GHOST_OPACITY`), the unit text beside it.
   class(backend_svg), intent(inout) :: self      !< Device.
   real(R8P),          intent(in)    :: x         !< Left side [px].
   real(R8P),          intent(in)    :: y         !< Top side [px].
   real(R8P),          intent(in)    :: height    !< Digit height [px].
   integer(I4P),       intent(in)    :: masks(:)  !< Segments of each cell.
   character(len=*),   intent(in)    :: label     !< Label, empty for none.
   character(len=*),   intent(in)    :: prefix    !< Text before the glass.
   character(len=*),   intent(in)    :: suffix    !< Text after the glass.
   character(len=*),   intent(in)    :: color     !< Color of the lit segments.
   real(R8P),          intent(in)    :: font_size !< Font size of the texts [px].
   character(len=:), allocatable     :: lit       !< Path data of the lit segments.
   character(len=:), allocatable     :: ghost     !< Path data of the unlit segments.
   character(len=:), allocatable     :: piece     !< Path data of a segment.
   real(R8P)                         :: geometry(5) !< Glass left, top, width; prefix width; label row [px].
   real(R8P)                         :: ox        !< Cell left [px].
   real(R8P)                         :: t         !< Segment thickness [px].
   integer(I4P)                      :: k         !< Cell counter.
   integer(I4P)                      :: b         !< Segment bit.

   geometry = glass_geometry(self, x, y, height, size(masks, kind=I4P), label, prefix, font_size)
   t = SEGMENT_WIDTH * height
   lit = ''
   ghost = ''
   do k = 1_I4P, size(masks, kind=I4P)
      ox = real(k - 1_I4P, R8P) * DIGIT_PITCH * height
      do b = 0_I4P, 7_I4P
         if (b < 7_I4P) then
            piece = segment_path(ox, b, height)
         else
            piece = 'M'//px(ox + POINT_OFFSET * height)//','//px(height - 0.5_R8P * t)//'h'//px(t)//'v'//px(t)//'h'// &
                    px(-t)//'Z'
         endif
         if (btest(masks(k), b)) then
            lit = lit//piece
         else
            ghost = ghost//piece
         endif
      enddo
   enddo
   call self%put('<g class="fs-readout">')
   if (len(label) > 0) call self%put('<text x="'//px(x)//'" y="'//px(y + font_size)//'" font-weight="bold">'// &
                                     xml_escape(label)//'</text>')
   call self%put('<g transform="translate('//px(geometry(1))//' '//px(geometry(2))//') skewX(-8)" fill="'// &
                 self%theme%map(color)//'">')
   if (len(ghost) > 0) call self%put('<path fill-opacity="'//fixed(self%theme%ghost, 2_I4P)//'" d="'//ghost//'"/>')
   if (len(lit) > 0) call self%put('<path'//glow_attribute(self)//' d="'//lit//'"/>')
   call self%put('</g>')
   if (len(prefix) > 0) call self%text(x, geometry(2) + height, prefix, 'start')
   if (len(suffix) > 0) call self%text(geometry(1) + geometry(3) + 0.5_R8P * font_size, geometry(2) + height, suffix, &
                                       'start')
   call self%put('</g>')
   endsubroutine readout

   pure function readout_extent(self, height, cells, label, prefix, suffix, font_size) result(extent)
   !< Width and height [px] of a readout: label row, glass with its slant and segment overhangs, unit text.
   class(backend_svg), intent(in) :: self      !< Device.
   real(R8P),          intent(in) :: height    !< Digit height [px].
   integer(I4P),       intent(in) :: cells     !< Glass cells.
   character(len=*),   intent(in) :: label     !< Label, empty for none.
   character(len=*),   intent(in) :: prefix    !< Text before the glass.
   character(len=*),   intent(in) :: suffix    !< Text after the glass.
   real(R8P),          intent(in) :: font_size !< Font size of the texts [px].
   real(R8P)                      :: extent(2) !< Width and height [px].
   real(R8P)                      :: geometry(5) !< Glass left, top, width; prefix width; label row [px].

   geometry = glass_geometry(self, 0.0_R8P, 0.0_R8P, height, cells, label, prefix, font_size)
   extent(1) = geometry(1) + geometry(3)
   if (len(suffix) > 0) extent(1) = extent(1) + 0.5_R8P * font_size + self%text_width(suffix, '', font_size)
   if (len(label) > 0) extent(1) = max(extent(1), self%text_width(label, '', font_size))
   extent(2) = geometry(5) + (1.0_R8P + SEGMENT_WIDTH) * height
   endfunction readout_extent

   function glyph_group(self, x, y, string, anchor, sup, rotate, color) result(group)
   !< The glyphs of `string` and its superscript `sup` (foresight_textlayout), the baseline through (`x`, `y`) [px]
   !< anchored by `anchor`, rotated by `rotate` [deg, clockwise]: a group of `<use>` of the glyph definitions, filled
   !< with `color` (the page's text color if empty).
   class(backend_svg), intent(inout) :: self   !< Device.
   real(R8P),          intent(in)    :: x      !< Anchor abscissa [px].
   real(R8P),          intent(in)    :: y      !< Baseline [px].
   character(len=*),   intent(in)    :: string !< Text, UTF-8.
   character(len=*),   intent(in)    :: anchor !< `start`, `middle` or `end`.
   character(len=*),   intent(in)    :: sup    !< Superscript, empty for none.
   real(R8P),          intent(in)    :: rotate !< Rotation [deg, clockwise].
   character(len=*),   intent(in)    :: color  !< Fill, empty for the page's.
   character(len=:), allocatable     :: group  !< Element.
   type(placed_glyph), allocatable   :: placed(:) !< Glyphs.
   type(font_object)                 :: font   !< Font of the texts written now.
   integer(I4P), allocatable         :: grown(:) !< Larger list.
   integer(I4P)                      :: count  !< Glyphs placed.
   integer(I4P)                      :: k      !< Counter.
   integer(I4P)                      :: j      !< Glyph drawn.
   real(R8P)                         :: width  !< Text width [px].
   real(R8P)                         :: start  !< Text start from the anchor [px].
   real(R8P)                         :: scale  !< Font units to px.

   font = self%font
   if (len_trim(font%family) == 0) font%family = self%page_family
   call layout_text(string, self%enhanced .and. .not. self%literal .and. has_markup(string), face_of(font), &
                    self%font%size_px(self%text_size), sup, placed, count, width, math=.not. self%literal)
   start = 0.0_R8P
   if (anchor == 'middle') start = -0.5_R8P * width
   if (anchor == 'end') start = -width
   group = '<g class="fs-glyphs" xmlns:xlink="http://www.w3.org/1999/xlink"'
   if (len(color) > 0) group = group//' fill="'//color//'"'
   group = group//' transform="translate('//px(x)//' '//px(y)//')'
   if (rotate /= 0.0_R8P) group = group//' rotate('//px(rotate)//')'
   group = group//'">'
   do k = 1_I4P, count
      if (placed(k)%face == 0_I4P .and. placed(k)%width > 0.0_R8P) then
         ! a rule of a formula
         group = group//'<rect x="'//px(start + placed(k)%x)//'" y="'//px(placed(k)%y)//'" width="'// &
                 px(placed(k)%width)//'" height="'//px(placed(k)%height)//'"/>'
         cycle
      endif
      if (placed(k)%glyph == 0_I4P) cycle
      ! the glyph's definition, recorded once
      do j = 1_I4P, self%nglyphs
         if (self%glyph_face(j) == placed(k)%face .and. self%glyph_number(j) == placed(k)%glyph) exit
      enddo
      if (j > self%nglyphs) then
         if (.not. allocated(self%glyph_face)) allocate(self%glyph_face(64), self%glyph_number(64))
         if (self%nglyphs == size(self%glyph_face, kind=I4P)) then
            allocate(grown(2_I4P * self%nglyphs))
            grown(1:self%nglyphs) = self%glyph_face(1:self%nglyphs)
            call move_alloc(grown, self%glyph_face)
            allocate(grown(2_I4P * self%nglyphs))
            grown(1:self%nglyphs) = self%glyph_number(1:self%nglyphs)
            call move_alloc(grown, self%glyph_number)
         endif
         self%nglyphs = self%nglyphs + 1_I4P
         self%glyph_face(self%nglyphs) = placed(k)%face
         self%glyph_number(self%nglyphs) = placed(k)%glyph
      endif
      scale = placed(k)%size / real(any_upm(placed(k)%face), R8P)
      group = group//'<use xlink:href="#fs-g'//int_str(int(placed(k)%face, I8P))//'-'// &
              int_str(int(placed(k)%glyph, I8P))//'" transform="translate('//px(start + placed(k)%x)//' '// &
              px(placed(k)%y)//') scale('//fixed(scale, 5_I4P)//' '//fixed(-scale, 5_I4P)//')"/>'
   enddo
   group = group//'</g>'
   endfunction glyph_group

   subroutine glyph_defs(self)
   !< The definitions of the glyphs drawn: their outlines in font units, y upward (`fontglyphs`).
   class(backend_svg), intent(inout) :: self      !< Device.
   integer(I4P), allocatable         :: ops(:)    !< Outline operations.
   integer(I4P), allocatable         :: points(:) !< Outline points, x then y.
   character(len=:), allocatable     :: d         !< Path data.
   integer(I4P)                      :: j         !< Glyph.
   integer(I4P)                      :: k         !< Operation.
   integer(I4P)                      :: at        !< Next point.

   if (self%nglyphs == 0_I4P) return
   call self%put('<defs>')
   do j = 1_I4P, self%nglyphs
      call any_outline(self%glyph_face(j), self%glyph_number(j), ops, points)
      d = ''
      at = 1_I4P
      do k = 1_I4P, size(ops, kind=I4P)
         select case (ops(k))
         case (0_I4P)
            d = d//'M'//pair(2_I4P)
         case (1_I4P)
            d = d//'L'//pair(2_I4P)
         case (2_I4P)
            d = d//'Q'//pair(4_I4P)
         case (3_I4P)
            d = d//'C'//pair(6_I4P)
         case default
            d = d//'Z'
         endselect
      enddo
      call self%put('<path id="fs-g'//int_str(int(self%glyph_face(j), I8P))//'-'// &
                    int_str(int(self%glyph_number(j), I8P))//'" d="'//d//'"/>')
   enddo
   call self%put('</defs>')
   contains
      function pair(n) result(text)
      !< The next `n` coordinates, space separated.
      integer(I4P), intent(in)      :: n    !< Coordinates.
      character(len=:), allocatable :: text !< Text.
      integer(I4P)                  :: i    !< Counter.

      text = ''
      do i = 0_I4P, n - 1_I4P
         if (i > 0_I4P) text = text//' '
         text = text//int_str(int(points(at + i), I8P))
      enddo
      at = at + n
      endfunction pair
   endsubroutine glyph_defs

   ! building blocks for extending devices
   subroutine close_file(self)
   !< Close the stream and rename `<file>.tmp` over `<file>`, unless writing it failed.
   class(backend_svg), intent(inout) :: self !< Device.

   if (self%unit == -1_I4P) return
   call publish_file(self%unit, self%tmp_file, self%file, self%iostat, self%iomsg)
   self%unit = -1_I4P
   endsubroutine close_file

   subroutine open_file(self, file)
   !< Open the output stream on `<file>.tmp`.
   class(backend_svg), intent(inout) :: self   !< Device.
   character(len=*),   intent(in)    :: file   !< Output file.
   integer(I4P)                      :: iostat !< I/O status.
   character(len=256)                :: iomsg  !< I/O message.

   self%file = file
   self%tmp_file = file//'.tmp'
   self%iostat = 0_I4P
   self%iomsg = ''
   self%unit = -1_I4P
   if (self%discard) return
   open(newunit=self%unit, file=self%tmp_file, access='stream', form='formatted', action='write', status='replace', &
        iostat=iostat, iomsg=iomsg)
   if (iostat == 0_I4P) return
   self%unit = -1_I4P
   call self%failed(iostat, 'cannot open "'//self%tmp_file//'": '//trim(iomsg))
   endsubroutine open_file

   subroutine open_svg(self, width, height, font_size, attributes)
   !< Write the root `<svg>` start tag, with optional extra `attributes` (a leading space included).
   class(backend_svg), intent(inout)        :: self       !< Device.
   real(R8P),          intent(in)           :: width      !< Page width [px].
   real(R8P),          intent(in)           :: height     !< Page height [px].
   real(R8P),          intent(in)           :: font_size  !< Default font size [px].
   character(len=*),   intent(in), optional :: attributes !< Extra attributes.
   character(len=:), allocatable            :: extra      !< Extra attributes or empty.

   self%textbox = .false.
   self%patterns = 0_I4P
   self%pattern_key = ''
   extra = ''
   if (present(attributes)) extra = attributes
   ! a theme colors the text (inherited) and tells the viewer the colors of the ticks and grid it redraws
   if (.not. self%theme%is_classic()) extra = extra//' fill="'//trim(self%theme%frame)//'" data-theme="'// &
                                              trim(self%theme%name)//'" data-frame="'//trim(self%theme%frame)// &
                                              '" data-grid-color="'//trim(self%theme%grid)//'"'
   call self%put('<svg xmlns="http://www.w3.org/2000/svg" width="'//px(width)//'" height="'//px(height)// &
                 '" viewBox="0 0 '//px(width)//' '//px(height)//'" font-family="'//page_family(self%page_family)// &
                 '" font-size="'//px(font_size)//'"'//extra//'>')
   ! the filter region in page pixels: a bounding box relative region fails on the nested plot area viewports
   if (self%theme%glow) call self%put('<defs><filter id="fs-glow" filterUnits="userSpaceOnUse" x="0" y="0" width="'// &
                                      px(width)//'" height="'//px(height)//'">'// &
                                      '<feGaussianBlur stdDeviation="2" result="b"/><feMerge><feMergeNode in="b"/>'// &
                                      '<feMergeNode in="SourceGraphic"/></feMerge></filter></defs>')
   contains
      pure function page_family(name) result(family)
      !< The page's font family: `name` (`set terminal ... font "Times,12"`, foresight's after it as fallbacks), else
      !< foresight's.
      character(len=*), intent(in)  :: name   !< Family set, blank if none.
      character(len=:), allocatable :: family !< CSS family list.

      if (len_trim(name) > 0) then
         if (index(trim(name), ' ') > 0) then
            family = "'"//trim(name)//"',"//FONT_FAMILY
         else
            family = trim(name)//','//FONT_FAMILY
         endif
      else
         family = FONT_FAMILY
      endif
      endfunction page_family
   endsubroutine open_svg

   pure function output_unit(self) result(unit)
   !< Unit of the open output stream.
   class(backend_svg), intent(in) :: self !< Device.
   integer(I4P)                   :: unit !< Output unit.

   unit = self%unit
   endfunction output_unit

   subroutine put(self, line)
   !< Write a complete line.
   class(backend_svg), intent(inout) :: self !< Device.
   character(len=*),   intent(in)    :: line !< Line.

   if (self%discard .or. self%iostat /= 0_I4P) return
   write(self%unit, '(A)', iostat=self%iostat, iomsg=self%iomsg) line
   endsubroutine put

   subroutine put_part(self, part)
   !< Write a part of a line.
   class(backend_svg), intent(inout) :: self !< Device.
   character(len=*),   intent(in)    :: part !< Part.

   if (self%discard .or. self%iostat /= 0_I4P) return
   write(self%unit, '(A)', advance='no', iostat=self%iostat, iomsg=self%iomsg) part
   endsubroutine put_part

   ! private procedures
   subroutine write_pairs(self, x, y, ndec, prefix, suffix)
   !< Write `prefix x,y suffix` for each point, space separated, `PAIRS_PER_LINE` per line, without final newline.
   class(backend_svg), intent(inout) :: self   !< Device.
   real(R8P),          intent(in)    :: x(:)   !< Abscissae.
   real(R8P),          intent(in)    :: y(:)   !< Ordinates.
   integer(I4P),       intent(in)    :: ndec   !< Decimals.
   character(len=*),   intent(in)    :: prefix !< Text before each pair.
   character(len=*),   intent(in)    :: suffix !< Text after each pair.
   integer(I4P)                      :: i      !< Counter.

   do i = 1_I4P, size(x, kind=I4P)
      if (i > 1_I4P) then
         if (modulo(i - 1_I4P, PAIRS_PER_LINE) == 0_I4P) then
            call self%put('')
         else
            call self%put_part(' ')
         endif
      endif
      call self%put_part(prefix//fixed(x(i), ndec)//','//fixed(y(i), ndec)//suffix)
   enddo
   endsubroutine write_pairs

   function marker_element(x, y, color, width_px, pt, line_width, series) result(element)
   !< One `<path>` of the markers of gnuplot point type `pt`, `width_px` px wide, centred on the points (`x`, `y`) [px]:
   !< the filled shapes (the odd types from 5, and the dot) are filled with `color`, the others stroked only.
   real(R8P),        intent(in)           :: x(:)       !< Abscissae [px].
   real(R8P),        intent(in)           :: y(:)       !< Ordinates [px].
   character(len=*), intent(in)           :: color      !< Color.
   real(R8P),        intent(in)           :: width_px   !< Marker width [px].
   integer(I4P),     intent(in)           :: pt         !< gnuplot point type, >= 0.
   real(R8P),        intent(in), optional :: line_width !< Line width [px], default gnuplot's (`marker_line`).
   integer(I4P),     intent(in), optional :: series     !< Series number, 0 or absent for none.
   character(len=:), allocatable          :: element    !< Path element.
   character(len=:), allocatable          :: d          !< Path data.
   character(len=:), allocatable          :: fill       !< Fill color or none.
   character(len=:), allocatable          :: width      !< Line width text.
   integer(I4P)                           :: shape      !< Shape: 0 the dot, 1..15.
   integer(I4P)                           :: used       !< Characters of `d` in use.
   integer(I4P)                           :: i          !< Counter.

   shape = 0_I4P
   if (pt > 0_I4P) shape = modulo(pt - 1_I4P, 15_I4P) + 1_I4P
   fill = 'none'
   if (shape == 0_I4P .or. modulo(shape, 2_I4P) == 1_I4P .and. shape >= 5_I4P) fill = color
   width = px(marker_line(width_px, pt))
   if (present(line_width)) width = px(line_width)
   ! grown by doubling: a marker per point, never quadratic
   allocate(character(len=256) :: d)
   used = 0_I4P
   do i = 1_I4P, size(x, kind=I4P)
      call append(marker_path(x(i), y(i), 0.5_R8P * width_px, shape))
   enddo
   element = '<path'
   if (present(series)) then
      if (series > 0_I4P) element = element//series_attribute(series)
   endif
   element = element//' fill="'//fill//'" stroke="'//color//'" stroke-width="'//width//'" d="'//d(1:used)//'"/>'
   contains
      subroutine append(piece)
      !< Append `piece` to `d`.
      character(len=*), intent(in)  :: piece !< Text.
      character(len=:), allocatable :: grown !< Larger buffer.

      if (used + len(piece) > len(d)) then
         allocate(character(len=2 * (used + len(piece))) :: grown)
         grown(1:used) = d(1:used)
         call move_alloc(grown, d)
      endif
      d(used + 1:used + len(piece)) = piece
      used = used + len(piece, kind=I4P)
      endsubroutine append
   endfunction marker_element

   elemental function marker_line(width_px, pt) result(width)
   !< gnuplot's svg marker line [px]: the symbols are drawn 0.222 of their half width wide whatever the line width
   !< (about `ps` px), the dot (type 0) 0.5 px.
   real(R8P),    intent(in) :: width_px !< Marker width [px].
   integer(I4P), intent(in) :: pt       !< gnuplot point type, >= 0.
   real(R8P)                :: width    !< Line width [px].

   width = 0.5_R8P
   if (pt > 0_I4P) width = 0.111_R8P * width_px
   endfunction marker_line

   pure function marker_path(x, y, r, shape) result(d)
   !< Path data of a marker of half width `r` centred on (`x`, `y`) [px]: gnuplot's svg shapes, 1 plus, 2 cross, 3 star,
   !< 4-5 square, 6-7 circle, 8-9 triangle, 10-11 inverted triangle, 12-13 diamond, 14-15 pentagon, 0 a 1 px dot.
   real(R8P),    intent(in)      :: x     !< Centre abscissa [px].
   real(R8P),    intent(in)      :: y     !< Centre ordinate [px].
   real(R8P),    intent(in)      :: r     !< Half width [px].
   integer(I4P), intent(in)      :: shape !< Shape, 0..15.
   character(len=:), allocatable :: d     !< Path data.

   select case (shape)
   case (0_I4P)
      d = circle(0.5_R8P)
   case (1_I4P)
      d = plus()
   case (2_I4P)
      d = cross()
   case (3_I4P)
      d = plus()//cross()
   case (4_I4P, 5_I4P)
      d = outline([-1.0_R8P, 1.0_R8P, 1.0_R8P, -1.0_R8P], [-1.0_R8P, -1.0_R8P, 1.0_R8P, 1.0_R8P])
   case (6_I4P, 7_I4P)
      d = circle(r)
   case (8_I4P, 9_I4P)
      d = outline([0.0_R8P, -1.33_R8P, 1.33_R8P], [-1.33_R8P, 0.67_R8P, 0.67_R8P])
   case (10_I4P, 11_I4P)
      d = outline([0.0_R8P, -1.33_R8P, 1.33_R8P], [1.33_R8P, -0.67_R8P, -0.67_R8P])
   case (12_I4P, 13_I4P)
      d = outline([0.0_R8P, 1.414_R8P, 0.0_R8P, -1.414_R8P], [-1.414_R8P, 0.0_R8P, 1.414_R8P, 0.0_R8P])
   case default
      d = outline([0.0_R8P, 1.265_R8P, 0.782_R8P, -0.782_R8P, -1.265_R8P], &
                  [1.33_R8P, 0.411_R8P, -1.067_R8P, -1.067_R8P, 0.411_R8P])
   endselect
   contains
      pure function plus() result(p)
      !< Plus.
      character(len=:), allocatable :: p !< Path data.

      p = 'M'//px(x - r)//','//px(y)//'H'//px(x + r)//'M'//px(x)//','//px(y - r)//'V'//px(y + r)
      endfunction plus

      pure function cross() result(p)
      !< Diagonal cross.
      character(len=:), allocatable :: p !< Path data.

      p = 'M'//px(x - r)//','//px(y - r)//'L'//px(x + r)//','//px(y + r)//'M'//px(x + r)//','//px(y - r)//'L'// &
          px(x - r)//','//px(y + r)
      endfunction cross

      pure function circle(radius) result(p)
      !< Circle of `radius`, two arcs.
      real(R8P), intent(in)         :: radius !< Radius [px].
      character(len=:), allocatable :: p      !< Path data.

      p = 'M'//px(x - radius)//','//px(y)//'A'//px(radius)//','//px(radius)//' 0 1 0 '//px(x + radius)//','//px(y)// &
          'A'//px(radius)//','//px(radius)//' 0 1 0 '//px(x - radius)//','//px(y)//'Z'
      endfunction circle

      pure function outline(px_, py_) result(p)
      !< Closed polygon of the vertices (`px_`, `py_`), in half widths from the centre.
      real(R8P), intent(in)         :: px_(:) !< Vertex abscissae [half width].
      real(R8P), intent(in)         :: py_(:) !< Vertex ordinates [half width].
      character(len=:), allocatable :: p      !< Path data.
      integer(I4P)                  :: k      !< Vertex counter.

      p = 'M'//px(x + r * px_(1))//','//px(y + r * py_(1))
      do k = 2_I4P, size(px_, kind=I4P)
         p = p//'L'//px(x + r * px_(k))//','//px(y + r * py_(k))
      enddo
      p = p//'Z'
      endfunction outline
   endfunction marker_path

   pure function glass_geometry(self, x, y, height, cells, label, prefix, font_size) result(geometry)
   !< Glass of a readout of top-left corner (`x`, `y`): origin of its first cell (left, top of the digits), width up to
   !< the last decimal point, the prefix width and the label row height [px]. The origin leaves room for the slant of
   !< the digit bottoms and for the half thickness of the segments.
   class(backend_svg), intent(in) :: self        !< Device.
   real(R8P),          intent(in) :: x           !< Left side [px].
   real(R8P),          intent(in) :: y           !< Top side [px].
   real(R8P),          intent(in) :: height      !< Digit height [px].
   integer(I4P),       intent(in) :: cells       !< Glass cells.
   character(len=*),   intent(in) :: label       !< Label, empty for none.
   character(len=*),   intent(in) :: prefix      !< Text before the glass.
   real(R8P),          intent(in) :: font_size   !< Font size of the texts [px].
   real(R8P)                      :: geometry(5) !< Glass left, top, width; prefix width; label row [px].

   geometry(4) = 0.0_R8P
   if (len(prefix) > 0) geometry(4) = self%text_width(prefix, '', font_size) + 0.5_R8P * font_size
   geometry(5) = 0.0_R8P
   if (len(label) > 0) geometry(5) = 1.25_R8P * font_size
   geometry(1) = x + geometry(4) + (SLANT + 0.5_R8P * SEGMENT_WIDTH) * height
   geometry(2) = y + geometry(5) + 0.5_R8P * SEGMENT_WIDTH * height
   geometry(3) = (real(cells - 1_I4P, R8P) * DIGIT_PITCH + POINT_OFFSET + SEGMENT_WIDTH) * height
   endfunction glass_geometry

   pure function segment_path(ox, segment, height) result(d)
   !< Path data of the hexagon of `segment` (0-6: a, b, c, d, e, f, g) of the cell of left side `ox`, digits `height`
   !< px high, in glass coordinates (origin at the top left of the first cell).
   real(R8P),    intent(in)      :: ox      !< Cell left [px].
   integer(I4P), intent(in)      :: segment !< Segment, 0-6.
   real(R8P),    intent(in)      :: height  !< Digit height [px].
   character(len=:), allocatable :: d       !< Path data.
   real(R8P)                     :: w       !< Digit width [px].
   real(R8P)                     :: g       !< Gap at segment ends [px].
   real(R8P)                     :: m       !< Middle height [px].

   w = DIGIT_WIDTH * height
   g = SEGMENT_GAP * SEGMENT_WIDTH * height
   m = 0.5_R8P * height
   select case (segment)
   case (0_I4P)
      d = across(0.0_R8P)
   case (1_I4P)
      d = along(w, g, m - g)
   case (2_I4P)
      d = along(w, m + g, height - g)
   case (3_I4P)
      d = across(height)
   case (4_I4P)
      d = along(0.0_R8P, m + g, height - g)
   case (5_I4P)
      d = along(0.0_R8P, g, m - g)
   case default
      d = across(m)
   endselect
   contains
      pure function across(v) result(p)
      !< Horizontal hexagon at height `v`, between the vertical segments.
      real(R8P), intent(in)         :: v !< Ordinate [px].
      character(len=:), allocatable :: p !< Path data.
      real(R8P)                     :: h !< Half thickness [px].

      h = 0.5_R8P * SEGMENT_WIDTH * height
      p = 'M'//px(ox + g)//','//px(v)//'L'//px(ox + g + h)//','//px(v - h)//'L'//px(ox + w - g - h)//','//px(v - h)// &
          'L'//px(ox + w - g)//','//px(v)//'L'//px(ox + w - g - h)//','//px(v + h)//'L'//px(ox + g + h)//','// &
          px(v + h)//'Z'
      endfunction across

      pure function along(u, v1, v2) result(p)
      !< Vertical hexagon at `u` from `v1` to `v2`.
      real(R8P), intent(in)         :: u  !< Abscissa in the cell [px].
      real(R8P), intent(in)         :: v1 !< Top [px].
      real(R8P), intent(in)         :: v2 !< Bottom [px].
      character(len=:), allocatable :: p  !< Path data.
      real(R8P)                     :: h  !< Half thickness [px].

      h = 0.5_R8P * SEGMENT_WIDTH * height
      p = 'M'//px(ox + u)//','//px(v1)//'L'//px(ox + u + h)//','//px(v1 + h)//'L'//px(ox + u + h)//','//px(v2 - h)// &
          'L'//px(ox + u)//','//px(v2)//'L'//px(ox + u - h)//','//px(v2 - h)//'L'//px(ox + u - h)//','//px(v1 + h)//'Z'
      endfunction along
   endfunction segment_path

   pure function polygon_paint(self, fill, opacity, stroke, line_width, ghost) result(attributes)
   !< Paint attributes of a polygon in the theme colors; a ghost (an unlit cell) at the theme ghost opacity, no border.
   class(backend_svg), intent(in)           :: self       !< Device.
   character(len=*),   intent(in)           :: fill       !< Fill color.
   real(R8P),          intent(in)           :: opacity    !< Fill opacity.
   character(len=*),   intent(in)           :: stroke     !< Border color.
   real(R8P),          intent(in)           :: line_width !< Border width [px].
   logical,            intent(in), optional :: ghost      !< Unlit cell.
   character(len=:), allocatable            :: attributes !< Attributes, a leading space included.
   logical                                  :: faint      !< Ghost.

   faint = .false.
   if (present(ghost)) faint = ghost
   if (faint) then
      attributes = ' fill="'//self%theme%map(fill)//'" fill-opacity="'//fixed(self%theme%ghost, 3_I4P)//'" stroke="none"'
   else
      attributes = paint(self%theme%map(fill), opacity, self%theme%map(stroke), line_width)
   endif
   endfunction polygon_paint

   pure function glow_attribute(self) result(attribute)
   !< ` filter="url(#fs-glow)"` with a glowing theme, else nothing.
   class(backend_svg), intent(in) :: self      !< Device.
   character(len=:), allocatable  :: attribute !< Attribute text.

   attribute = ''
   if (self%theme%glow) attribute = ' filter="url(#fs-glow)"'
   endfunction glow_attribute

   pure function paint(fill, opacity, stroke, line_width) result(attributes)
   !< Fill and stroke attributes of a polygon: `fill-opacity` only below 1, the stroke width only with a stroke.
   character(len=*), intent(in)  :: fill       !< Fill color.
   real(R8P),        intent(in)  :: opacity    !< Fill opacity.
   character(len=*), intent(in)  :: stroke     !< Border color.
   real(R8P),        intent(in)  :: line_width !< Border width [px].
   character(len=:), allocatable :: attributes !< Attributes, a leading space included.

   attributes = ' fill="'//fill//'"'
   if (fill /= 'none' .and. opacity < 1.0_R8P) attributes = attributes//' fill-opacity="'//fixed(opacity, 3_I4P)//'"'
   attributes = attributes//' stroke="'//stroke//'"'
   if (stroke /= 'none') attributes = attributes//' stroke-width="'//px(line_width)//'" stroke-linejoin="miter"'
   endfunction paint

   pure function dash_attribute(dasharray) result(attribute)
   !< ` stroke-dasharray="..."` attribute, empty for solid lines.
   character(len=*), intent(in)  :: dasharray !< SVG dash array.
   character(len=:), allocatable :: attribute !< Attribute text.

   attribute = ''
   if (len(dasharray) > 0) attribute = ' stroke-dasharray="'//dasharray//'"'
   endfunction dash_attribute

   pure function series_attribute(series) result(attribute)
   !< ` data-series="N"` attribute.
   integer(I4P), intent(in)      :: series    !< Series number.
   character(len=:), allocatable :: attribute !< Attribute text.

   attribute = ' data-series="'//int_str(int(series, I8P))//'"'
   endfunction series_attribute

   pure function flag(value) result(str)
   !< `1` or `0`.
   logical, intent(in)           :: value !< Flag.
   character(len=:), allocatable :: str   !< Text.

   str = merge('1', '0', value)
   endfunction flag

   pure function px(v) result(str)
   !< Pixel coordinate text.
   real(R8P), intent(in)         :: v   !< Value [px].
   character(len=:), allocatable :: str !< Text.

   str = fixed(v, PX_DECIMALS)
   endfunction px
endmodule foresight_backend_svg
