!< figure_foresight_device_impl, the procedures of figure_foresight_device.
submodule (figure_foresight_device) figure_foresight_device_impl
!< figure_foresight_device_impl, the procedures of figure_foresight_device.
!<
!< Every primitive maps foresight's page pixels to the screen (`origin + zoom * x`) and draws through figure_core's draw
!< calls on the current window's list (opened by `begin_page`, closed by `end_page`). The geometry follows foresight's
!< PDF device, the raster-like one: the same dashes, markers (the SVG device's shapes), readout glass and arrowheads.
use, intrinsic :: iso_c_binding, only : c_associated, c_float, c_int16_t, c_null_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real32, real64
use foresight_backend, only : arrow_head, sized_head
use foresight_backend_svg, only : marker_line, segment_path, DIGIT_PITCH, POINT_OFFSET, SEGMENT_WIDTH, SLANT
use foresight_enhanced, only : has_markup, markup_width
use foresight_font, only : face_of, font_object, text_advance
use foresight_format, only : latin1_utf8
use foresight_palette, only : named_color
use foresight_style, only : pattern_parts
use foresight_texpicture, only : tex_visible
use foresight_textlayout, only : has_math, layout_text, math_text_width, placed_glyph
use figure_im_types, only : im_texture_ref
use figure_texture, only : texture_ref
use figure_drawlist, only : draw_vert, DL_BATCH_VERTICES
use figure_core, only : core_draw_prims, core_white_pixel, &
                        core_line_texture, core_run_reserve, core_run_vtx_current, core_color, core_draw_begin, &
                        core_draw_circle, core_draw_concave_poly_filled, &
                        core_draw_convex_poly_filled, core_draw_end, core_draw_image, core_draw_polyline, &
                        core_draw_quad_uv, core_draw_triangle_filled, core_font_glyph, core_framebuffer_scale, &
                        core_pop_clip_rect, core_push_clip_rect, core_texture_sampling
use figure_decimate, only : decimate, decimate_axis, DECIMATE_LINEAR, DECIMATE_THRESHOLD
use figure_core_layout, only : cl_pop_font, cl_push_font
use figure_font_registry, only : get_font

implicit none

! the primitives' slots in `calls`
integer(I4P), parameter :: CALL_BEGIN_PAGE = 1_I4P, CALL_END_PAGE = 2_I4P, CALL_BEGIN_AXES = 3_I4P, &
                           CALL_END_AXES = 4_I4P, CALL_BEGIN_GROUP = 5_I4P, CALL_END_GROUP = 6_I4P, CALL_RECT = 7_I4P, &
                           CALL_POLYLINE = 8_I4P, CALL_DOTS = 9_I4P, CALL_POLYGON = 10_I4P, CALL_IMAGE = 11_I4P, &
                           CALL_TEXT = 12_I4P, CALL_BEGIN_PLOT_AREA = 13_I4P, CALL_END_PLOT_AREA = 14_I4P, &
                           CALL_DATA_POLYLINE = 15_I4P, CALL_DATA_DOTS = 16_I4P, CALL_DATA_BARS = 17_I4P, &
                           CALL_DATA_POLYGON = 18_I4P, CALL_DATA_IMAGE = 19_I4P, CALL_READOUT = 20_I4P, &
                           CALL_DATA_ARROWS = 21_I4P, CALL_DATA_LABEL = 22_I4P
real(R8P),    parameter :: PI = acos(-1.0_R8P) !< Pi.
! the kinds of the tape's calls (device_tape's `op(1, :)`)
integer(int32), parameter :: OP_POLYLINE = 1_int32, OP_CONVEX = 2_int32, OP_CONCAVE = 3_int32, OP_TRIANGLE = 4_int32, &
                             OP_CIRCLE = 5_int32, OP_IMAGE = 6_int32, OP_CLIP = 7_int32, OP_UNCLIP = 8_int32,         &
                             OP_GLYPH = 9_int32, OP_SOLID = 10_int32
! FIGURE's font of a size is that many pixels from its ascent to its descent (stb_truetype's ScaleForPixelHeight, Dear
! ImGui's rule); foresight's size is the em. The bundled faces' hhea (ascent - descent) / unitsPerEm (third_party/fonts:
! Liberation Sans 2.1.5 regular, bold, italic, bold italic; Latin Modern Roman 10 2.005 the same; Latin Modern Math
! 1.959): a glyph of foresight's size s is FIGURE's font at s times it
real(R8P),      parameter :: EM_HEIGHT(9) = [1.1171875_R8P, 1.1171875_R8P, 1.1171875_R8P, 1.1171875_R8P, &
                                             1.417_R8P, 1.428_R8P, 1.415_R8P, 1.454_R8P, 1.0_R8P]
real(R8P),      parameter :: SOLID_AREA = 256.0_R8P !< A convex polygon of a smaller area [pixels^2] is filled without
                                                    !< anti-aliasing (`solid`): pm3d's and an image's cells side by side.
integer(int32), parameter :: STRIP_MIN = 1024_int32 !< Points from which an open polyline is drawn as a strip of
                                                    !< segments (`line_strip`).
integer(int32), parameter :: IDX16_SIGN = 32768_int32 !< A run's vertex v (0 to 65535) is stored as its 16-bit pattern.
integer(int32), parameter :: STRIP_YES = 1_int32 !< A thinned polyline on the tape (aux2): drawn as a strip of segments.
real(real64),   parameter :: THIN_GATE = real(DECIMATE_THRESHOLD, real64) !< Points a pixel column an open polyline
                                                    !< averages for it to be thinned (`thinned`): the columns denser than
                                                    !< DECIMATE_THRESHOLD reduced, figure_decimate's rule.

contains
   ! the page, panels and groups

   module subroutine fd_begin_page(self, file, width, height, font_size)
   class(foresight_device), intent(inout) :: self      !< Device.
   character(len=*),        intent(in)    :: file      !< Output file (ignored).
   real(R8P),               intent(in)    :: width     !< Page width [px].
   real(R8P),               intent(in)    :: height    !< Page height [px].
   real(R8P),               intent(in)    :: font_size !< Default font size [px].

   self%ntextures = 0_I4P ! the images reuse the previous page's textures, in order
   self%npanels = 0_I4P
   self%calls = 0_I4P
   self%calls(CALL_BEGIN_PAGE) = 1_I4P
   self%page = [width, height]
   self%area = [0.0_R8P, 0.0_R8P, width, height]
   self%hidden = 0_I4P
   self%depth = 0_I4P
   self%hidden_at = 0_I4P
   self%clips = 0_I4P
   self%opaque = .false.
   self%backdrop = 0_int32
   if (len(file) > 0 .or. font_size < 0.0_R8P) continue ! (the file is draw's empty name; the size is the texts')
   if (self%recording) then
      self%tape%nop = 0_int32
      self%tape%nr = 0_int32
      self%tape%nfont = 0_int32
      self%tape%ntex = 0_int32
      self%tape%origin = self%origin
   endif
   call core_draw_begin(self%layer)
   endsubroutine fd_begin_page

   module subroutine fd_end_page(self)
   class(foresight_device), intent(inout) :: self !< Device.

   call tally(self, CALL_END_PAGE)
   call drop_textures(self, self%ntextures + 1_I4P)
   do while (self%clips > 0_I4P)
      call put_unclip(self)
      self%clips = self%clips - 1_I4P
   enddo
   call core_draw_end()
   endsubroutine fd_end_page

   module subroutine fd_begin_axes(self, view)
   class(foresight_device), intent(inout) :: self !< Device.
   type(axes_view),         intent(in)    :: view !< Panel geometry and axis ranges.

   type(axes_view), allocatable           :: grown(:) !< Panels, more room.

   call tally(self, CALL_BEGIN_AXES)
   if (.not. allocated(self%panels)) allocate(self%panels(4))
   if (self%npanels == size(self%panels, kind=I4P)) then
      allocate(grown(2 * size(self%panels)))
      grown(1:self%npanels) = self%panels(1:self%npanels)
      call move_alloc(grown, self%panels)
   endif
   self%npanels = self%npanels + 1_I4P
   self%panels(self%npanels) = view
   endsubroutine fd_begin_axes

   module subroutine fd_end_axes(self)
   class(foresight_device), intent(inout) :: self !< Device.

   call tally(self, CALL_END_AXES)
   endsubroutine fd_end_axes

   module subroutine fd_begin_group(self, name, visible, series)
   class(foresight_device), intent(inout)        :: self    !< Device.
   character(len=*),        intent(in)           :: name    !< Group name.
   logical,                 intent(in), optional :: visible !< Group shown.
   integer(I4P),            intent(in), optional :: series  !< Series number.

   call tally(self, CALL_BEGIN_GROUP)
   self%depth = self%depth + 1_I4P
   if (present(visible)) then
      if (.not. visible .and. self%hidden_at == 0_I4P) self%hidden_at = self%depth
   endif
   if (len(name) < 0 .and. present(series)) continue ! (no interactive use of the groups here)
   endsubroutine fd_begin_group

   module subroutine fd_end_group(self)
   class(foresight_device), intent(inout) :: self !< Device.

   call tally(self, CALL_END_GROUP)
   if (self%hidden_at == self%depth) self%hidden_at = 0_I4P
   self%depth = max(0_I4P, self%depth - 1_I4P)
   endsubroutine fd_end_group

   ! the page's primitives [px]

   module subroutine fd_rect(self, x, y, width, height, stroke, fill, line_width)
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x          !< Left side [px].
   real(R8P),               intent(in)    :: y          !< Top side [px].
   real(R8P),               intent(in)    :: width      !< Width [px].
   real(R8P),               intent(in)    :: height     !< Height [px].
   character(len=*),        intent(in)    :: stroke     !< Stroke color.
   character(len=*),        intent(in)    :: fill       !< Fill color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   integer(int32)                         :: col        !< The fill, packed.
   logical                                :: ok         !< ... it is a colour.

   call tally(self, CALL_RECT)
   if (.not. shown(self)) return
   ! the page's background: an opaque fill over the whole page (#17 2.6: what is under the page then does not show)
   if (x <= 0.0_R8P .and. y <= 0.0_R8P .and. x + width >= self%page(1) .and. y + height >= self%page(2)) then
      call packed_color(self%theme%map(fill), 1.0_R8P, col, ok)
      if (ok .and. ibits(col, 24, 8) == 255_int32) then
         self%opaque = .true.
         self%backdrop = col
      endif
   endif
   call paint(self, [x, x + width, x + width, x], [y, y, y + height, y + height], fill, 1.0_R8P, stroke, line_width, &
              .false.)
   endsubroutine fd_rect

   module subroutine fd_polyline(self, x, y, color, line_width, dasharray)
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x(:)       !< Abscissae [px].
   real(R8P),               intent(in)    :: y(:)       !< Ordinates [px].
   character(len=*),        intent(in)    :: color      !< Stroke color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   character(len=*),        intent(in)    :: dasharray  !< SVG dash array, empty for solid.

   call tally(self, CALL_POLYLINE)
   if (.not. shown(self) .or. size(x) < 2) return
   call stroke_line(self, x, y, color, line_width, dasharray, .false.)
   endsubroutine fd_polyline

   module subroutine fd_dots(self, x, y, color, diameter, pt, line_width)
   class(foresight_device), intent(inout)        :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Abscissae [px].
   real(R8P),               intent(in)           :: y(:)       !< Ordinates [px].
   character(len=*),        intent(in)           :: color      !< Color.
   real(R8P),               intent(in)           :: diameter   !< Dot diameter, or marker width [px].
   integer(I4P),            intent(in), optional :: pt         !< gnuplot point type; negative or absent: round dots.
   real(R8P),               intent(in), optional :: line_width !< Marker line width [px].

   call tally(self, CALL_DOTS)
   if (.not. shown(self)) return
   call marks(self, x, y, color, diameter, pt, line_width)
   endsubroutine fd_dots

   module subroutine fd_polygon(self, x, y, fill, opacity, stroke, line_width, ghost)
   class(foresight_device), intent(inout)        :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Vertex abscissae [px].
   real(R8P),               intent(in)           :: y(:)       !< Vertex ordinates [px].
   character(len=*),        intent(in)           :: fill       !< Fill color.
   real(R8P),               intent(in)           :: opacity    !< Fill opacity.
   character(len=*),        intent(in)           :: stroke     !< Border color.
   real(R8P),               intent(in)           :: line_width !< Border width [px].
   logical,                 intent(in), optional :: ghost      !< Unlit cell of a segmented fill.

   call tally(self, CALL_POLYGON)
   if (.not. shown(self) .or. size(x) < 3) return
   call polygon_at(self, x, y, fill, opacity, stroke, line_width, ghost)
   endsubroutine fd_polygon

   module subroutine fd_image(self, x0, y0, x1, y1, rgba)
   class(foresight_device), intent(inout) :: self        !< Device.
   real(R8P),               intent(in)    :: x0          !< Left [px].
   real(R8P),               intent(in)    :: y0          !< Top [px].
   real(R8P),               intent(in)    :: x1          !< Right [px].
   real(R8P),               intent(in)    :: y1          !< Bottom [px].
   integer(I4P),            intent(in)    :: rgba(:,:,:) !< Pixels: channel, column, row (top to bottom), 0..255.

   call tally(self, CALL_IMAGE)
   if (.not. shown(self)) return
   call put_image(self, x0, y0, x1, y1, rgba)
   endsubroutine fd_image

   module subroutine fd_text(self, x, y, string, anchor, sup, rotate, color)
   class(foresight_device), intent(inout)        :: self   !< Device.
   real(R8P),               intent(in)           :: x      !< Anchor abscissa [px].
   real(R8P),               intent(in)           :: y      !< Anchor ordinate (baseline) [px].
   character(len=*),        intent(in)           :: string !< Text.
   character(len=*),        intent(in)           :: anchor !< Horizontal anchor: `start`, `middle` or `end`.
   character(len=*),        intent(in), optional :: sup    !< Superscript appended to `string`.
   real(R8P),               intent(in), optional :: rotate !< Rotation about the anchor point [deg, clockwise].
   character(len=*),        intent(in), optional :: color  !< Text color, the frame's if absent.
   character(len=:), allocatable                 :: utf8   !< Text in UTF-8.
   character(len=:), allocatable                 :: super  !< Superscript.
   character(len=:), allocatable                 :: ink    !< Color.
   real(R8P)                                     :: angle  !< Rotation [deg, clockwise].

   call tally(self, CALL_TEXT)
   if (.not. shown(self)) return
   utf8 = string
   if (self%latin1) utf8 = latin1_utf8(string)
   super = ''
   if (present(sup)) super = sup
   angle = 0.0_R8P
   if (present(rotate)) angle = rotate
   ink = self%theme%map('black')
   if (present(color)) ink = self%theme%map(color)
   call draw_text(self, x, y, utf8, anchor, super, angle, ink)
   endsubroutine fd_text

   ! the plot area and its primitives [unit square]

   module subroutine fd_begin_plot_area(self, x, y, width, height)
   class(foresight_device), intent(inout) :: self   !< Device.
   real(R8P),               intent(in)    :: x      !< Left side [px].
   real(R8P),               intent(in)    :: y      !< Top side [px].
   real(R8P),               intent(in)    :: width  !< Width [px].
   real(R8P),               intent(in)    :: height !< Height [px].

   call tally(self, CALL_BEGIN_PLOT_AREA)
   self%area = [x, y, width, height]
   call put_clip(self, [sx(self, x), sy(self, y), sx(self, x + width), sy(self, y + height)])
   self%clips = self%clips + 1_I4P
   endsubroutine fd_begin_plot_area

   module subroutine fd_end_plot_area(self)
   class(foresight_device), intent(inout) :: self !< Device.

   call tally(self, CALL_END_PLOT_AREA)
   if (self%clips > 0_I4P) then
      call put_unclip(self)
      self%clips = self%clips - 1_I4P
   endif
   endsubroutine fd_end_plot_area

   module subroutine fd_data_polyline(self, x, y, color, line_width, dasharray)
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x(:)       !< Abscissae [unit].
   real(R8P),               intent(in)    :: y(:)       !< Ordinates [unit].
   character(len=*),        intent(in)    :: color      !< Stroke color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   character(len=*),        intent(in)    :: dasharray  !< SVG dash array, empty for solid.

   call tally(self, CALL_DATA_POLYLINE)
   if (.not. shown(self) .or. size(x) < 2) return
   call stroke_line(self, ux(self, x), uy(self, y), color, line_width, dasharray, .false.)
   endsubroutine fd_data_polyline

   module subroutine fd_data_dots(self, x, y, color, diameter, pt, line_width)
   class(foresight_device), intent(inout)        :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Abscissae [unit].
   real(R8P),               intent(in)           :: y(:)       !< Ordinates [unit].
   character(len=*),        intent(in)           :: color      !< Color.
   real(R8P),               intent(in)           :: diameter   !< Dot diameter, or marker width [px].
   integer(I4P),            intent(in), optional :: pt         !< gnuplot point type; negative or absent: round dots.
   real(R8P),               intent(in), optional :: line_width !< Marker line width [px].

   logical                                       :: whole      !< Markers drawn over the plot area's border.

   call tally(self, CALL_DATA_DOTS)
   if (.not. shown(self)) return
   ! gnuplot's point types whole, over the plot area's border too (foresight's SVG overlay of markers); round dots
   ! clipped to it
   whole = .false.
   if (present(pt)) whole = pt >= 0_I4P .and. self%clips > 0_I4P
   if (whole) call put_unclip(self)
   call marks(self, ux(self, x), uy(self, y), color, diameter, pt, line_width)
   if (whole) call put_clip(self, [sx(self, self%area(1)), sy(self, self%area(2)), sx(self, self%area(1) + self%area(3)), &
                                   sy(self, self%area(2) + self%area(4))])
   endsubroutine fd_data_dots

   module subroutine fd_data_bars(self, x1, y1, x2, y2, color, line_width, cap, vertical)
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x1(:)      !< Bar start abscissae [unit].
   real(R8P),               intent(in)    :: y1(:)      !< Bar start ordinates [unit].
   real(R8P),               intent(in)    :: x2(:)      !< Bar end abscissae [unit].
   real(R8P),               intent(in)    :: y2(:)      !< Bar end ordinates [unit].
   character(len=*),        intent(in)    :: color      !< Stroke color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   real(R8P),               intent(in)    :: cap        !< Cap length [px].
   logical,                 intent(in)    :: vertical   !< Vertical bars (horizontal caps), else horizontal.
   real(R8P)                              :: p(2, 2)    !< The bar's ends [px].
   real(R8P)                              :: h          !< Half cap length [px].
   integer(I4P)                           :: i          !< Bar.
   integer(I4P)                           :: e          !< End.

   call tally(self, CALL_DATA_BARS)
   if (.not. shown(self)) return
   h = 0.5_R8P * cap
   do i = 1_I4P, size(x1, kind=I4P)
      p(:, 1) = [ux1(self, x1(i)), uy1(self, y1(i))]
      p(:, 2) = [ux1(self, x2(i)), uy1(self, y2(i))]
      call stroke_line(self, p(1, :), p(2, :), color, line_width, '', .false.)
      do e = 1_I4P, 2_I4P
         if (vertical) then
            call stroke_line(self, [p(1, e) - h, p(1, e) + h], [p(2, e), p(2, e)], color, line_width, '', .false.)
         else
            call stroke_line(self, [p(1, e), p(1, e)], [p(2, e) - h, p(2, e) + h], color, line_width, '', .false.)
         endif
      enddo
   enddo
   endsubroutine fd_data_bars

   module subroutine fd_data_polygon(self, x, y, fill, opacity, stroke, line_width, ghost)
   class(foresight_device), intent(inout)        :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Vertex abscissae [unit].
   real(R8P),               intent(in)           :: y(:)       !< Vertex ordinates [unit].
   character(len=*),        intent(in)           :: fill       !< Fill color.
   real(R8P),               intent(in)           :: opacity    !< Fill opacity.
   character(len=*),        intent(in)           :: stroke     !< Border color.
   real(R8P),               intent(in)           :: line_width !< Border width [px].
   logical,                 intent(in), optional :: ghost      !< Unlit cell of a segmented fill.

   call tally(self, CALL_DATA_POLYGON)
   if (.not. shown(self) .or. size(x) < 3) return
   call polygon_at(self, ux(self, x), uy(self, y), fill, opacity, stroke, line_width, ghost)
   endsubroutine fd_data_polygon

   module subroutine fd_data_image(self, x0, y0, x1, y1, rgba)
   class(foresight_device), intent(inout) :: self        !< Device.
   real(R8P),               intent(in)    :: x0          !< Left [unit].
   real(R8P),               intent(in)    :: y0          !< Bottom [unit].
   real(R8P),               intent(in)    :: x1          !< Right [unit].
   real(R8P),               intent(in)    :: y1          !< Top [unit].
   integer(I4P),            intent(in)    :: rgba(:,:,:) !< Pixels.

   call tally(self, CALL_DATA_IMAGE)
   if (.not. shown(self)) return
   call put_image(self, ux1(self, x0), uy1(self, y1), ux1(self, x1), uy1(self, y0), rgba)
   endsubroutine fd_data_image

   module pure function fd_text_width(self, string, sup, font_size) result(width)
   class(foresight_device), intent(in) :: self      !< Device.
   character(len=*),        intent(in) :: string    !< Text.
   character(len=*),        intent(in) :: sup       !< Superscript.
   real(R8P),               intent(in) :: font_size !< Font size [px].
   real(R8P)                           :: width     !< Width [px].
   integer(I4P)                        :: face      !< Face.

   face = text_face(self)
   if (self%tex) then
      width = text_advance(tex_visible(string), face, font_size)
      if (len(sup) > 0) width = width + text_advance(tex_visible(sup), face, 0.75_R8P * font_size)
      return
   endif
   if (.not. self%literal .and. has_math(string)) then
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
   endfunction fd_text_width

   module subroutine fd_readout(self, x, y, height, masks, label, prefix, suffix, color, font_size)
   class(foresight_device), intent(inout) :: self      !< Device.
   real(R8P),               intent(in)    :: x         !< Left side [px].
   real(R8P),               intent(in)    :: y         !< Top side [px].
   real(R8P),               intent(in)    :: height    !< Digit height [px].
   integer(I4P),            intent(in)    :: masks(:)  !< Segments of each cell.
   character(len=*),        intent(in)    :: label     !< Label, empty for none.
   character(len=*),        intent(in)    :: prefix    !< Text before the glass.
   character(len=*),        intent(in)    :: suffix    !< Text after the glass.
   character(len=*),        intent(in)    :: color     !< Color of the lit segments.
   real(R8P),               intent(in)    :: font_size !< Font size of the texts [px].
   real(R8P)                              :: geometry(5) !< Glass left, top, width; prefix width; label row [px].
   real(R8P),    allocatable              :: px(:)     !< A segment's vertices [px].
   real(R8P),    allocatable              :: py(:)     !< ...
   real(R8P)                              :: ox        !< Cell left [px].
   real(R8P)                              :: t         !< Segment thickness [px].
   integer(I4P)                           :: k         !< Cell.
   integer(I4P)                           :: b         !< Segment bit.
   type(font_object)                      :: kept      !< Font of the texts written now.

   call tally(self, CALL_READOUT)
   if (.not. shown(self)) return
   geometry = glass_geometry(self, x, y, height, size(masks, kind=I4P), label, prefix, font_size)
   t = SEGMENT_WIDTH * height
   do k = 1_I4P, size(masks, kind=I4P)
      ox = real(k - 1_I4P, R8P) * DIGIT_PITCH * height
      do b = 0_I4P, 7_I4P
         if (b < 7_I4P) then
            call path_points(segment_path(ox, b, height), px, py)
         else
            px = [ox + POINT_OFFSET * height, ox + POINT_OFFSET * height + t, ox + POINT_OFFSET * height + t, &
                  ox + POINT_OFFSET * height]
            py = [height - 0.5_R8P * t, height - 0.5_R8P * t, height + 0.5_R8P * t, height + 0.5_R8P * t]
         endif
         ! the glass: translated, skewed by -8 degrees (the bottom shifted left)
         px = geometry(1) + px - SLANT * py
         py = geometry(2) + py
         if (btest(masks(k), b)) then
            call fill_polygon(self, px, py, self%theme%map(color), 1.0_R8P, smooth=.true.)
         else
            call fill_polygon(self, px, py, self%theme%map(color), self%theme%ghost, smooth=.true.)
         endif
      enddo
   enddo
   if (len(label) > 0) then
      kept = self%font
      self%font%bold = .true.
      call draw_text(self, x, y + font_size, label, 'start', '', 0.0_R8P, self%theme%map('black'))
      self%font = kept
   endif
   if (len(prefix) > 0) call draw_text(self, x, geometry(2) + height, prefix, 'start', '', 0.0_R8P, &
                                       self%theme%map('black'))
   if (len(suffix) > 0) call draw_text(self, geometry(1) + geometry(3) + 0.5_R8P * font_size, geometry(2) + height, &
                                       suffix, 'start', '', 0.0_R8P, self%theme%map('black'))
   endsubroutine fd_readout

   module pure function fd_readout_extent(self, height, cells, label, prefix, suffix, font_size) result(extent)
   class(foresight_device), intent(in) :: self      !< Device.
   real(R8P),               intent(in) :: height    !< Digit height [px].
   integer(I4P),            intent(in) :: cells     !< Glass cells.
   character(len=*),        intent(in) :: label     !< Label, empty for none.
   character(len=*),        intent(in) :: prefix    !< Text before the glass.
   character(len=*),        intent(in) :: suffix    !< Text after the glass.
   real(R8P),               intent(in) :: font_size !< Font size of the texts [px].
   real(R8P)                           :: extent(2) !< Width and height [px].
   real(R8P)                           :: geometry(5) !< Glass left, top, width; prefix width; label row [px].

   geometry = glass_geometry(self, 0.0_R8P, 0.0_R8P, height, cells, label, prefix, font_size)
   extent(1) = geometry(1) + geometry(3)
   if (len(suffix) > 0) extent(1) = extent(1) + 0.5_R8P * font_size + self%text_width(suffix, '', font_size)
   if (len(label) > 0) extent(1) = max(extent(1), self%text_width(label, '', font_size))
   extent(2) = geometry(5) + (1.0_R8P + SEGMENT_WIDTH) * height
   endfunction fd_readout_extent

   module subroutine fd_data_arrows(self, x1, y1, x2, y2, color, line_width, head, filled)
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x1(:)      !< Tail abscissae [unit].
   real(R8P),               intent(in)    :: y1(:)      !< Tail ordinates [unit].
   real(R8P),               intent(in)    :: x2(:)      !< Tip abscissae [unit].
   real(R8P),               intent(in)    :: y2(:)      !< Tip ordinates [unit].
   character(len=*),        intent(in)    :: color      !< Stroke color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   integer(I4P),            intent(in)    :: head       !< Heads: 0 none, 1 end, 2 start, 3 both.
   logical,                 intent(in)    :: filled     !< Filled heads.
   real(R8P)                              :: p(2, 2)    !< Tail and tip [px].
   integer(I4P)                           :: i          !< Arrow.

   call tally(self, CALL_DATA_ARROWS)
   if (.not. shown(self)) return
   do i = 1_I4P, size(x1, kind=I4P)
      p(:, 1) = [ux1(self, x1(i)), uy1(self, y1(i))]
      p(:, 2) = [ux1(self, x2(i)), uy1(self, y2(i))]
      call stroke_line(self, p(1, :), p(2, :), color, line_width, '', .false.)
      if (head == 1_I4P .or. head == 3_I4P) call add_head(p(:, 1), p(:, 2))
      if (head == 2_I4P .or. head == 3_I4P) call add_head(p(:, 2), p(:, 1))
   enddo
   contains
      subroutine add_head(tail, tip)
      !< An arrowhead at `tip`, the shaft from `tail` [px]: two barbs, or a filled triangle.
      real(R8P), intent(in) :: tail(2)     !< Tail [px].
      real(R8P), intent(in) :: tip(2)      !< Tip [px].
      real(R8P)             :: barbs(2, 2) !< Barb ends [px].

      if (self%head_px(1) > 0.0_R8P) then
         call sized_head(tail, tip, self%head_px(1), self%head_px(2), barbs, fixed=self%head_fixed)
      else
         call arrow_head(tail, tip, barbs)
      endif
      if (filled) then
         call paint(self, [barbs(1, 1), tip(1), barbs(1, 2)], [barbs(2, 1), tip(2), barbs(2, 2)], color, 1.0_R8P, &
                    color, line_width, .false.)
      else
         call stroke_line(self, [barbs(1, 1), tip(1), barbs(1, 2)], [barbs(2, 1), tip(2), barbs(2, 2)], color, &
                          line_width, '', .false.)
      endif
      endsubroutine add_head
   endsubroutine fd_data_arrows

   module subroutine fd_data_label(self, x, y, string, anchor, rotate, color, dx, dy)
   class(foresight_device), intent(inout) :: self   !< Device.
   real(R8P),               intent(in)    :: x      !< Anchor abscissa [unit].
   real(R8P),               intent(in)    :: y      !< Anchor ordinate [unit].
   character(len=*),        intent(in)    :: string !< Text.
   character(len=*),        intent(in)    :: anchor !< Horizontal anchor.
   real(R8P),               intent(in)    :: rotate !< Rotation [deg, counterclockwise].
   character(len=*),        intent(in)    :: color  !< Text color.
   real(R8P),               intent(in)    :: dx     !< Horizontal offset [px].
   real(R8P),               intent(in)    :: dy     !< Vertical offset [px, downward].
   character(len=:), allocatable          :: utf8   !< Text in UTF-8.

   call tally(self, CALL_DATA_LABEL)
   if (.not. shown(self)) return
   utf8 = string
   if (self%latin1) utf8 = latin1_utf8(string)
   call draw_text(self, ux1(self, x) + dx, uy1(self, y) + dy, utf8, anchor, '', -rotate, self%theme%map(color))
   endsubroutine fd_data_label

   module subroutine fd_release(self)
   class(foresight_device), intent(inout) :: self !< Device.

   call drop_textures(self, 1_I4P)
   self%ntextures = 0_I4P
   self%tape%nop = 0_int32
   self%tape%nr = 0_int32
   self%tape%nfont = 0_int32
   self%tape%ntex = 0_int32
   endsubroutine fd_release

   module subroutine fd_replay(self, origin)
   class(foresight_device), intent(inout) :: self      !< Device.
   real(R8P),               intent(in)    :: origin(2) !< The page's top-left [screen pixels].
   real(real64)                           :: d(2)      !< Displacement from the recorded page [pixels].
   real(real64)                           :: scale, advance, x0, y0, x1, y1, u0, v0, u1, v1, ascent !< A glyph.
   logical                                :: found     !< The glyph is in the atlas.
   integer(int32)                         :: k         !< Call.
   integer(int32)                         :: a, n      !< Its first number and how many.
   integer(int32)                         :: m         !< Points.
   integer(int32)                         :: col       !< Its colour.

   if (self%tape%nop == 0_int32) return
   d = real(origin, real64) - self%tape%origin
   call core_draw_begin(self%layer)
   associate(t => self%tape)
      do k = 1_int32, t%nop
         a = t%op(2, k)
         n = t%op(3, k)
         col = t%op(4, k)
         select case (t%op(1, k))
         case (OP_POLYLINE)
            m = (n - 1_int32) / 2_int32
            if (t%op(6, k) == 0_int32) then
               call draw_line(t%r(a:a + m - 1_int32), t%r(a + m:a + 2_int32 * m - 1_int32), d, col, t%r(a + n - 1_int32), &
                              t%op(5, k) /= 0_int32)
            else ! thinned (STRIP_YES): a strip of segments, as every point was drawn
               call draw_line(t%r(a:a + m - 1_int32), t%r(a + m:a + 2_int32 * m - 1_int32), d, col, t%r(a + n - 1_int32), &
                              .false., .true.)
            endif
         case (OP_CONVEX)
            m = n / 2_int32
            call core_draw_convex_poly_filled(t%r(a:a + m - 1_int32) + d(1), t%r(a + m:a + n - 1_int32) + d(2), col)
         case (OP_CONCAVE)
            m = n / 2_int32
            call core_draw_concave_poly_filled(t%r(a:a + m - 1_int32) + d(1), t%r(a + m:a + n - 1_int32) + d(2), col)
         case (OP_SOLID)
            m = n / 2_int32
            call solid(t%r(a:a + m - 1_int32), t%r(a + m:a + n - 1_int32), d, col)
         case (OP_TRIANGLE)
            call core_draw_triangle_filled(t%r(a) + d(1), t%r(a + 3_int32) + d(2), t%r(a + 1_int32) + d(1),            &
                                           t%r(a + 4_int32) + d(2), t%r(a + 2_int32) + d(1), t%r(a + 5_int32) + d(2), col)
         case (OP_CIRCLE)
            if (t%op(5, k) /= 0_int32) then
               call core_draw_circle(t%r(a) + d(1), t%r(a + 1_int32) + d(2), t%r(a + 2_int32), col, filled=.true.)
            else
               call core_draw_circle(t%r(a) + d(1), t%r(a + 1_int32) + d(2), t%r(a + 2_int32), col,                    &
                                     thickness=t%r(a + 3_int32))
            endif
         case (OP_IMAGE)
            call core_texture_sampling(.true.)
            call core_draw_image(t%tex(t%op(5, k)), t%r(a) + d(1), t%r(a + 1_int32) + d(2), t%r(a + 2_int32) + d(1), &
                                 t%r(a + 3_int32) + d(2))
            call core_texture_sampling(.false.)
         case (OP_CLIP)
            call core_push_clip_rect(t%r(a) + d(1), t%r(a + 1_int32) + d(2), t%r(a + 2_int32) + d(1),                 &
                                     t%r(a + 3_int32) + d(2))
         case (OP_UNCLIP)
            call core_pop_clip_rect()
         case (OP_GLYPH)
            ! the glyph looked up again (the atlas may have moved it), drawn on the recorded quad
            call cl_push_font(t%font(t%op(5, k)), real(t%r(a), c_float))
            call core_font_glyph(t%op(6, k), found, scale, advance, x0, y0, x1, y1, u0, v0, u1, v1, ascent, wide=.true.)
            call cl_pop_font()
            if (found) call core_draw_quad_uv(t%r(a + 1_int32:a + 4_int32) + d(1), t%r(a + 5_int32:a + 8_int32) + d(2), &
                                              [u0, u1, u1, u0], [v0, v0, v1, v1], col)
         endselect
      enddo
   endassociate
   call core_draw_end()
   endsubroutine fd_replay

   subroutine drop_textures(self, from)
   !< Destroy the textures from `from` on.
   class(foresight_device), intent(inout) :: self !< Device.
   integer(I4P),            intent(in)    :: from !< First one.
   integer(I4P)                           :: k    !< Texture.

   if (.not. allocated(self%textures)) return
   do k = from, size(self%textures, kind=I4P)
      if (self%textures(k)%is_initialized()) call self%textures(k)%destroy()
   enddo
   endsubroutine drop_textures

   ! helpers

   subroutine tally(self, slot)
   !< One more call of the primitive `slot`.
   class(foresight_device), intent(inout) :: self !< Device.
   integer(I4P),            intent(in)    :: slot !< `CALL_*`.

   self%calls(slot) = self%calls(slot) + 1_I4P
   endsubroutine tally

   ! the calls of FIGURE's core, drawn and, while recording, kept in the tape

   subroutine put_polyline(self, x, y, col, thickness, closed)
   !< A polyline [screen pixels].
   class(foresight_device), intent(inout) :: self      !< Device.
   real(real64),            intent(in)    :: x(:)      !< Abscissae [pixels].
   real(real64),            intent(in)    :: y(:)      !< Ordinates [pixels].
   integer(int32),          intent(in)    :: col       !< Packed colour.
   real(real64),            intent(in)    :: thickness !< Thickness [pixels].
   logical,                 intent(in)    :: closed    !< Closed.
   integer(int64), allocatable            :: kept(:)   !< The points a thinned polyline keeps.
   integer(int64)                         :: nkept     !< How many.

   ! thinned only when drawn as a strip of segments, as the plots' lines are: with AddPolyline's joins a point's miter
   ! depends on its neighbours, which thinning changes (a thick noisy series' edges moved by up to 234 of 255)
   if (self%thin .and. .not. closed .and. size(x) >= STRIP_MIN) then
      if (strip_fits(x, y, thickness)) then
         if (thinned(x, y, thickness, kept, nkept)) then ! a strip, as every point would be
            call draw_line(x(kept(1:nkept)), y(kept(1:nkept)), [0.0_real64, 0.0_real64], col, thickness, .false., &
                           .true.)
            if (self%recording) call keep(self, OP_POLYLINE, [x(kept(1:nkept)), y(kept(1:nkept)), thickness], col, &
                                          0_int32, STRIP_YES)
            return
         endif
      endif
   endif
   call draw_line(x, y, [0.0_real64, 0.0_real64], col, thickness, closed)
   if (self%recording) call keep(self, OP_POLYLINE, [x, y, thickness], col, merge(1_int32, 0_int32, closed))
   endsubroutine put_polyline

   function thinned(x, y, thickness, kept, nkept) result(done)
   !< An open polyline drawn as a strip, of monotone abscissae averaging more than THIN_GATE points a display column,
   !< thinned as FIGURE's plots thin a long series (figure_decimate: a column of at most DECIMATE_THRESHOLD points kept
   !< whole, a denser one reduced in each sixteenth to its first, last, lowest and highest points): what the page keeps
   !< and draws again each frame costs the columns, not the points (szaghi/figure#17 2.4). The abscissae are screen
   !< pixels.
   real(real64),                intent(in)    :: x(:), y(:) !< Points [pixels].
   real(real64),                intent(in)    :: thickness  !< Thickness [pixels].
   integer(int64), allocatable, intent(inout) :: kept(:)    !< The points kept, ascending.
   integer(int64),              intent(out)   :: nkept      !< How many.
   logical                                    :: done       !< Thinned.
   type(decimate_axis)                        :: axis       !< The screen's abscissa as an axis: pixel = x.
   real(real64)                               :: sxs, sys   !< Framebuffer scale.
   integer(int64)                             :: n, k, j    !< Points, counter, a swapped index.

   call core_framebuffer_scale(sxs, sys)
   axis%pix_min = 0.0_real64
   axis%plt_min = 0.0_real64
   axis%plt_max = 1.0_real64
   axis%m = 1.0_real64
   axis%left = minval(x)
   axis%right = maxval(x)
   axis%fb_scale = sxs
   axis%reach = 0.5_real64 * max(1.0_real64, thickness) + 1.5_real64
   axis%scale = DECIMATE_LINEAR
   n = size(x, kind=int64)
   if (x(n) < x(1)) then ! drawn right to left (foresight's lines can be): thinned from its other end, kept in its order
      done = decimate(axis, x(n:1:-1), y(n:1:-1), kept, nkept, gate=THIN_GATE)
      if (done) then ! reversed by swaps (an assignment from its own reversed section: check_nvf_patterns temp-overlap)
         do k = 1_int64, nkept / 2_int64
            j = kept(k)
            kept(k) = kept(nkept + 1_int64 - k)
            kept(nkept + 1_int64 - k) = j
         enddo
         kept(1:nkept) = n + 1_int64 - kept(1:nkept)
      endif
   else
      done = decimate(axis, x, y, kept, nkept, gate=THIN_GATE)
   endif
   if (done) done = nkept < n
   endfunction thinned

   subroutine draw_line(x, y, d, col, thickness, closed, strip)
   !< A polyline moved by `d` [screen pixels]: Dear ImGui's (`AddPolyline`, its joins), or for a long open one (data,
   !< STRIP_MIN points or more) whose joins are unseen (`strip_fits`) a strip of segments as the plots' lines are drawn
   !< (`line_strip`): AddPolyline's joins cost most of a page drawn again. `strip`: the choice made before (a thinned
   !< polyline drawn as all its points would be).
   real(real64),   intent(in)           :: x(:), y(:) !< Points [pixels].
   real(real64),   intent(in)           :: d(2)       !< Displacement [pixels].
   integer(int32), intent(in)           :: col        !< Packed colour.
   real(real64),   intent(in)           :: thickness  !< Thickness [pixels].
   logical,        intent(in)           :: closed     !< Closed.
   logical,        intent(in), optional :: strip      !< A strip of segments, else the joins.
   real(real64), allocatable            :: px(:), py(:) !< The points moved.
   logical                              :: as_strip   !< A strip of segments.

   if (present(strip)) then
      as_strip = strip .and. .not. closed
   else
      as_strip = size(x) >= STRIP_MIN .and. .not. closed
      if (as_strip) as_strip = strip_fits(x, y, thickness)
   endif
   if (as_strip) then
      call line_strip(x, y, d, col, thickness)
   elseif (all(d == 0.0_real64)) then
      call core_draw_polyline(x, y, col, thickness=thickness, closed=closed)
   else
      px = x + d(1)
      py = y + d(2)
      call core_draw_polyline(px, py, col, thickness=thickness, closed=closed)
   endif
   endsubroutine draw_line

   pure function strip_fits(x, y, thickness) result(fits)
   !< Whether a long polyline looks the same as a strip of segments: its joins unseen, its line at most 1.5 pixels wide
   !< or its points on average no farther apart than its width (a zoomed-in series of a thick line keeps its joins).
   real(real64), intent(in) :: x(:), y(:) !< Points [pixels].
   real(real64), intent(in) :: thickness  !< Thickness [pixels].
   logical                  :: fits       !< A strip.
   real(real64)             :: length     !< The polyline's length [pixels].
   integer                  :: k          !< Segment.

   fits = thickness <= 1.5_real64
   if (fits) return
   length = 0.0_real64
   do k = 1, size(x) - 1
      length = length + hypot(x(k + 1) - x(k), y(k + 1) - y(k))
   enddo
   fits = length <= thickness * real(size(x) - 1, real64)
   endfunction strip_fits

   subroutine line_strip(x, y, d, col, thickness)
   !< The segments of a polyline moved by `d`, each a quad of the anti-aliased line's texture, written in place in the
   !< window's list as runs (figure_core's `core_run_reserve`), as the plots' lines are (figure_plot_items' `put_lines`,
   !< ImPlot's `PrimLine`: half the width, at least half a pixel, plus half the texture's fringe each side).
   real(real64),   intent(in)              :: x(:), y(:) !< Points [pixels].
   real(real64),   intent(in)              :: d(2)       !< Displacement [pixels].
   integer(int32), intent(in)              :: col        !< Packed colour.
   real(real64),   intent(in)              :: thickness  !< Thickness [pixels].
   type(draw_vert),    pointer, contiguous :: vb(:)      !< The list's vertices.
   integer(c_int16_t), pointer, contiguous :: ib(:)      !< Its 16-bit indices.
   real(real64)                            :: uv0(2), uv1(2), fringe !< The line's texture.
   real(real32)                            :: hw, xa, ya, xb, yb, dx, dy, d2, inv !< Half width, a segment.
   real(real32)                            :: u0, v0, u1, v1 !< Texture coordinates.
   integer(int32)                          :: left, cnt  !< Segments left, of this run.
   integer(int32)                          :: iv, ii, k  !< Cursor: vertex, index, vertex number in the command.
   integer(int32)                          :: m, j       !< Segment, its first point.

   vb => null()
   ib => null()
   hw = max(1.0_real32, real(thickness, real32)) * 0.5_real32
   call core_line_texture(real(hw * 2.0_real32, real64), uv0, uv1, fringe)
   hw = hw + real(fringe, real32) * 0.5_real32
   u0 = real(uv0(1), real32)
   v0 = real(uv0(2), real32)
   u1 = real(uv1(1), real32)
   v1 = real(uv1(2), real32)
   left = size(x, kind=int32) - 1_int32
   j = 1_int32
   do while (left > 0_int32)
      cnt = min(left, (DL_BATCH_VERTICES - core_run_vtx_current()) / 4_int32)
      if (cnt < min(64_int32, left)) cnt = min(left, DL_BATCH_VERTICES / 4_int32) ! a new draw command
      call core_run_reserve(4_int32 * cnt, 6_int32 * cnt, iv, ii, k, vb, ib)
      do m = 1_int32, cnt
         xa = real(x(j) + d(1), real32)
         ya = real(y(j) + d(2), real32)
         xb = real(x(j + 1_int32) + d(1), real32)
         yb = real(y(j + 1_int32) + d(2), real32)
         dx = xb - xa
         dy = yb - ya
         d2 = dx * dx + dy * dy
         if (d2 > 0.0_real32) then
            inv = 1.0_real32 / sqrt(d2)
            dx = dx * inv
            dy = dy * inv
         endif
         dx = dx * hw
         dy = dy * hw
         vb(iv)%x = xa + dy
         vb(iv)%y = ya - dx
         vb(iv)%u = u0
         vb(iv)%v = v0
         vb(iv)%col = col
         vb(iv + 1_int32)%x = xb + dy
         vb(iv + 1_int32)%y = yb - dx
         vb(iv + 1_int32)%u = u0
         vb(iv + 1_int32)%v = v0
         vb(iv + 1_int32)%col = col
         vb(iv + 2_int32)%x = xb - dy
         vb(iv + 2_int32)%y = yb + dx
         vb(iv + 2_int32)%u = u1
         vb(iv + 2_int32)%v = v1
         vb(iv + 2_int32)%col = col
         vb(iv + 3_int32)%x = xa - dy
         vb(iv + 3_int32)%y = ya + dx
         vb(iv + 3_int32)%u = u1
         vb(iv + 3_int32)%v = v1
         vb(iv + 3_int32)%col = col
         ib(ii) = int(k - ishft(iand(k, IDX16_SIGN), 1_int32), c_int16_t)
         ib(ii + 1_int32) = int((k + 1_int32) - ishft(iand(k + 1_int32, IDX16_SIGN), 1_int32), c_int16_t)
         ib(ii + 2_int32) = int((k + 2_int32) - ishft(iand(k + 2_int32, IDX16_SIGN), 1_int32), c_int16_t)
         ib(ii + 3_int32) = int(k - ishft(iand(k, IDX16_SIGN), 1_int32), c_int16_t)
         ib(ii + 4_int32) = int((k + 2_int32) - ishft(iand(k + 2_int32, IDX16_SIGN), 1_int32), c_int16_t)
         ib(ii + 5_int32) = int((k + 3_int32) - ishft(iand(k + 3_int32, IDX16_SIGN), 1_int32), c_int16_t)
         iv = iv + 4_int32
         ii = ii + 6_int32
         k = k + 4_int32
         j = j + 1_int32
      enddo
      left = left - cnt
   enddo
   endsubroutine line_strip

   subroutine put_poly(self, kind, x, y, col)
   !< A filled convex or concave polygon, or a triangle (`OP_CONVEX`, `OP_CONCAVE`, `OP_TRIANGLE`), or a convex polygon
   !< without anti-aliasing (`OP_SOLID`) [screen pixels].
   class(foresight_device), intent(inout) :: self !< Device.
   integer(int32),          intent(in)    :: kind !< Its kind.
   real(real64),            intent(in)    :: x(:) !< Abscissae [pixels].
   real(real64),            intent(in)    :: y(:) !< Ordinates [pixels].
   integer(int32),          intent(in)    :: col  !< Packed colour.

   select case (kind)
   case (OP_CONVEX)
      call core_draw_convex_poly_filled(x, y, col)
   case (OP_CONCAVE)
      call core_draw_concave_poly_filled(x, y, col)
   case (OP_SOLID)
      call solid(x, y, [0.0_real64, 0.0_real64], col)
   case default
      call core_draw_triangle_filled(x(1), y(1), x(2), y(2), x(3), y(3), col)
   endselect
   if (self%recording) call keep(self, kind, [x, y], col, 0_int32)
   endsubroutine put_poly

   subroutine solid(x, y, d, col)
   !< A convex polygon moved by `d` [screen pixels], filled without anti-aliasing: its fan of triangles as they are
   !< (figure_core's `core_draw_prims`). Cells that share their sides (pm3d's, the even-odd fill's trapezoids) then
   !< leave no seam: the anti-aliased fill fades each one's border over the background, a lighter line between two.
   real(real64),   intent(in) :: x(:), y(:) !< Vertices [pixels].
   real(real64),   intent(in) :: d(2)       !< Displacement [pixels].
   integer(int32), intent(in) :: col        !< Packed colour.
   real(real32)               :: px(size(x)), py(size(x)), u(size(x)), v(size(x)) !< Vertices, texture.
   integer(int32)             :: c(size(x))  !< Their colours.
   integer(int32)             :: idx(3 * max(0, size(x) - 2)) !< Triangles.
   real(real64)               :: uw, vw      !< The atlas's white pixel.
   integer(int32)             :: k           !< Vertex, triangle.

   if (size(x) < 3) return
   call core_white_pixel(uw, vw)
   do k = 1_int32, size(x, kind=int32)
      px(k) = real(x(k) + d(1), real32)
      py(k) = real(y(k) + d(2), real32)
   enddo
   u = real(uw, real32)
   v = real(vw, real32)
   c = col
   do k = 1_int32, size(x, kind=int32) - 2_int32
      idx(3_int32 * k - 2_int32) = 0_int32
      idx(3_int32 * k - 1_int32) = k
      idx(3_int32 * k) = k + 1_int32
   enddo
   call core_draw_prims(px, py, u, v, c, idx)
   endsubroutine solid

   subroutine put_circle(self, x, y, radius, col, filled, thickness)
   !< A circle [screen pixels], filled or stroked `thickness` wide.
   class(foresight_device), intent(inout) :: self      !< Device.
   real(real64),            intent(in)    :: x, y      !< Centre [pixels].
   real(real64),            intent(in)    :: radius    !< Radius [pixels].
   integer(int32),          intent(in)    :: col       !< Packed colour.
   logical,                 intent(in)    :: filled    !< Filled.
   real(real64),            intent(in)    :: thickness !< Stroke's thickness [pixels].

   if (filled) then
      call core_draw_circle(x, y, radius, col, filled=.true.)
   else
      call core_draw_circle(x, y, radius, col, thickness=thickness)
   endif
   if (self%recording) call keep(self, OP_CIRCLE, [x, y, radius, thickness], col, merge(1_int32, 0_int32, filled))
   endsubroutine put_circle

   subroutine put_texture(self, texture, x0, y0, x1, y1)
   !< A texture over a box [screen pixels], sampled with its own filter.
   class(foresight_device), intent(inout) :: self           !< Device.
   integer(int64),          intent(in)    :: texture        !< Its `ImTextureID`.
   real(real64),            intent(in)    :: x0, y0, x1, y1 !< Box [pixels].
   integer(int64), allocatable            :: grown(:)       !< Textures kept, more room.

   call core_texture_sampling(.true.)
   call core_draw_image(texture, x0, y0, x1, y1)
   call core_texture_sampling(.false.)
   if (.not. self%recording) return
   associate(t => self%tape)
      if (.not. allocated(t%tex)) allocate(t%tex(8))
      if (t%ntex == size(t%tex, kind=int32)) then
         allocate(grown(2 * size(t%tex)))
         grown(1:t%ntex) = t%tex(1:t%ntex)
         call move_alloc(grown, t%tex)
      endif
      t%ntex = t%ntex + 1_int32
      t%tex(t%ntex) = texture
      call keep(self, OP_IMAGE, [x0, y0, x1, y1], 0_int32, t%ntex)
   endassociate
   endsubroutine put_texture

   subroutine put_clip(self, box)
   !< Clip what follows to a box [screen pixels], within the current clip.
   class(foresight_device), intent(inout) :: self   !< Device.
   real(real64),            intent(in)    :: box(4) !< Left, top, right, bottom [pixels].

   call core_push_clip_rect(box(1), box(2), box(3), box(4))
   if (self%recording) call keep(self, OP_CLIP, box, 0_int32, 0_int32)
   endsubroutine put_clip

   subroutine put_unclip(self)
   !< The clip before the last `put_clip`.
   class(foresight_device), intent(inout) :: self !< Device.

   call core_pop_clip_rect()
   if (self%recording) call keep(self, OP_UNCLIP, [real(real64) ::], 0_int32, 0_int32)
   endsubroutine put_unclip

   subroutine put_glyph(self, font, px_size, code, x, y, u, v, col)
   !< A glyph of `font` at `px_size` [screen pixels] on the quad (`x`, `y`) [screen pixels], from the atlas at (`u`, `v`).
   class(foresight_device), intent(inout) :: self       !< Device.
   type(c_ptr),             intent(in)    :: font       !< FIGURE's font.
   real(real64),            intent(in)    :: px_size    !< Its size [screen pixels].
   integer(int32),          intent(in)    :: code       !< Code point.
   real(real64),            intent(in)    :: x(4), y(4) !< Corners [pixels].
   real(real64),            intent(in)    :: u(4), v(4) !< Their texture coordinates.
   integer(int32),          intent(in)    :: col        !< Packed colour.
   type(c_ptr), allocatable               :: grown(:)   !< Fonts kept, more room.
   integer(int32)                         :: f          !< The font's index.

   call core_draw_quad_uv(x, y, u, v, col)
   if (.not. self%recording) return
   associate(t => self%tape)
      if (.not. allocated(t%font)) allocate(t%font(4))
      f = 0_int32
      if (t%nfont > 0_int32) then
         if (c_associated(t%font(t%nfont), font)) f = t%nfont
      endif
      if (f == 0_int32) then
         if (t%nfont == size(t%font, kind=int32)) then
            allocate(grown(2 * size(t%font)))
            grown(1:t%nfont) = t%font(1:t%nfont)
            call move_alloc(grown, t%font)
         endif
         t%nfont = t%nfont + 1_int32
         t%font(t%nfont) = font
         f = t%nfont
      endif
      call keep(self, OP_GLYPH, [px_size, x, y], col, f, code)
   endassociate
   endsubroutine put_glyph

   subroutine keep(self, kind, numbers, col, aux, aux2)
   !< One call of FIGURE's core on the tape.
   class(foresight_device), intent(inout)        :: self       !< Device.
   integer(int32),          intent(in)           :: kind       !< `OP_*`.
   real(real64),            intent(in)           :: numbers(:) !< Its numbers.
   integer(int32),          intent(in)           :: col        !< Packed colour.
   integer(int32),          intent(in)           :: aux        !< Its own integer.
   integer(int32),          intent(in), optional :: aux2       !< Another.
   integer(int32), allocatable                   :: op(:,:)    !< Calls, more room.
   real(real64),   allocatable                   :: r(:)       !< Numbers, more room.
   integer(int32)                                :: n          !< Numbers.

   n = size(numbers, kind=int32)
   associate(t => self%tape)
      if (.not. allocated(t%op)) allocate(t%op(6, 256))
      if (.not. allocated(t%r)) allocate(t%r(4096))
      if (t%nop == size(t%op, 2, kind=int32)) then
         allocate(op(6, 2 * size(t%op, 2)))
         op(:, 1:t%nop) = t%op(:, 1:t%nop)
         call move_alloc(op, t%op)
      endif
      if (t%nr + n > size(t%r, kind=int32)) then
         allocate(r(max(2 * size(t%r), t%nr + n)))
         r(1:t%nr) = t%r(1:t%nr)
         call move_alloc(r, t%r)
      endif
      t%nop = t%nop + 1_int32
      t%op(:, t%nop) = [kind, t%nr + 1_int32, n, col, aux, 0_int32]
      if (present(aux2)) t%op(6, t%nop) = aux2
      t%r(t%nr + 1_int32:t%nr + n) = numbers
      t%nr = t%nr + n
   endassociate
   endsubroutine keep

   pure function shown(self) result(visible)
   !< Whether what is drawn now is visible (no hidden group open).
   class(foresight_device), intent(in) :: self    !< Device.
   logical                             :: visible !< Visible.

   visible = self%hidden_at == 0_I4P
   endfunction shown

   elemental function sx(self, x) result(s)
   !< A page abscissa on the screen [pixels].
   class(foresight_device), intent(in) :: self !< Device.
   real(R8P),               intent(in) :: x    !< Abscissa [page px].
   real(R8P)                           :: s    !< Abscissa [screen pixels].

   s = self%origin(1) + self%zoom * x
   endfunction sx

   elemental function sy(self, y) result(s)
   !< A page ordinate on the screen [pixels].
   class(foresight_device), intent(in) :: self !< Device.
   real(R8P),               intent(in) :: y    !< Ordinate [page px].
   real(R8P)                           :: s    !< Ordinate [screen pixels].

   s = self%origin(2) + self%zoom * y
   endfunction sy

   pure function ux(self, u) result(x)
   !< Abscissae of the plot area's unit square on the page.
   class(foresight_device), intent(in) :: self       !< Device.
   real(R8P),               intent(in) :: u(:)       !< Abscissae [unit].
   real(R8P)                           :: x(size(u)) !< Abscissae [page px].

   x = self%area(1) + u * self%area(3)
   endfunction ux

   pure function uy(self, v) result(y)
   !< Ordinates of the plot area's unit square on the page (upward there, downward on the page).
   class(foresight_device), intent(in) :: self       !< Device.
   real(R8P),               intent(in) :: v(:)       !< Ordinates [unit].
   real(R8P)                           :: y(size(v)) !< Ordinates [page px].

   y = self%area(2) + (1.0_R8P - v) * self%area(4)
   endfunction uy

   pure function ux1(self, u) result(x)
   !< An abscissa of the plot area's unit square on the page.
   class(foresight_device), intent(in) :: self !< Device.
   real(R8P),               intent(in) :: u    !< Abscissa [unit].
   real(R8P)                           :: x    !< Abscissa [page px].

   x = self%area(1) + u * self%area(3)
   endfunction ux1

   pure function uy1(self, v) result(y)
   !< An ordinate of the plot area's unit square on the page.
   class(foresight_device), intent(in) :: self !< Device.
   real(R8P),               intent(in) :: v    !< Ordinate [unit].
   real(R8P)                           :: y    !< Ordinate [page px].

   y = self%area(2) + (1.0_R8P - v) * self%area(4)
   endfunction uy1

   subroutine packed_color(color, opacity, col, ok)
   !< foresight's colour `color` (an SVG name, `#rrggbb` or `#rrggbbaa`) at `opacity`, packed for the draw list; `ok`
   !< false for `none`, an unknown colour or a fully transparent one.
   character(len=*), intent(in)  :: color   !< Colour (theme mapped).
   real(R8P),        intent(in)  :: opacity !< Opacity, 0..1.
   integer(int32),   intent(out) :: col     !< Packed colour.
   logical,          intent(out) :: ok      !< Drawn.
   integer(I4P)                  :: c(3)    !< Channels, 0..255.
   integer(I4P)                  :: alpha   !< Alpha, 0..255.
   character(len=:), allocatable :: name    !< Trimmed colour.

   col = 0_int32
   name = trim(adjustl(color))
   alpha = 255_I4P
   ok = .false.
   if (len(name) == 0 .or. name == 'none') return
   if (len(name) == 9 .and. name(1:1) == '#') then
      call named_color(name(1:7), c, ok)
      read(name(8:9), '(Z2)') alpha
   else
      call named_color(name, c, ok)
   endif
   if (.not. ok) return
   ok = alpha > 0_I4P .and. opacity > 0.0_R8P
   col = core_color(real(c(1), real64) / 255.0_real64, real(c(2), real64) / 255.0_real64, &
                    real(c(3), real64) / 255.0_real64, &
                    real(alpha, real64) / 255.0_real64 * min(1.0_real64, max(0.0_real64, real(opacity, real64))))
   endsubroutine packed_color

   subroutine stroke_line(self, x, y, color, line_width, dasharray, closed)
   !< The polyline (`x`, `y`) [page px] stroked `line_width` wide, dashed by `dasharray` (SVG's, in page px).
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in) :: x(:)       !< Abscissae [page px].
   real(R8P),               intent(in) :: y(:)       !< Ordinates [page px].
   character(len=*),        intent(in) :: color      !< Colour (not theme mapped).
   real(R8P),               intent(in) :: line_width !< Width [page px].
   character(len=*),        intent(in) :: dasharray  !< Dashes, empty for solid.
   logical,                 intent(in) :: closed     !< Closed.
   real(R8P),    allocatable           :: dash(:)    !< Dash lengths [page px].
   real(R8P),    allocatable           :: px(:)      !< A dash's points [page px].
   real(R8P),    allocatable           :: py(:)      !< ...
   real(R8P),    allocatable           :: qx(:)      !< Points on the screen [pixels].
   real(R8P),    allocatable           :: qy(:)      !< ...
   integer(int32)                      :: col        !< Packed colour.
   logical                             :: ok         !< Drawn.
   real(R8P)                           :: left       !< Length left in the current dash [page px].
   real(R8P)                           :: seg        !< A segment's length [page px].
   real(R8P)                           :: done       !< Length of the segment walked [page px].
   real(R8P)                           :: step       !< Length walked now [page px].
   real(R8P)                           :: w          !< Width on the screen [pixels].
   integer(I4P)                        :: k          !< Dash index.
   integer(I4P)                        :: i          !< Segment.
   integer(I4P)                        :: n          !< Points of the current dash.
   logical                             :: on         !< Inside a dash (not a gap).

   ! a line thinner than a pixel drawn a pixel wide, its ink thinned in proportion (its coverage, as a rasterizer
   ! anti-aliasing it gives: cb_view3d_isosurface's 0.5 px mesh)
   call packed_color(self%theme%map(color), min(1.0_R8P, line_width * self%zoom), col, ok)
   if (.not. ok .or. line_width <= 0.0_R8P) return
   w = max(1.0_R8P, line_width * self%zoom)
   dash = dash_lengths(dasharray)
   if (size(dash) == 0) then
      qx = sx(self, x)
      qy = sy(self, y)
      call put_polyline(self, qx, qy, col, w, closed)
      return
   endif
   allocate(px(size(x) + 2), py(size(x) + 2))
   k = 1_I4P
   left = dash(1)
   on = .true.
   n = 1_I4P
   px(1) = x(1)
   py(1) = y(1)
   do i = 1_I4P, size(x, kind=I4P) - 1_I4P
      seg = hypot(x(i + 1) - x(i), y(i + 1) - y(i))
      done = 0.0_R8P
      do while (seg - done > left)
         done = done + left
         step = done / max(seg, tiny(seg))
         if (on) then
            n = n + 1_I4P
            px(n) = x(i) + step * (x(i + 1) - x(i))
            py(n) = y(i) + step * (y(i + 1) - y(i))
            call piece()
         endif
         on = .not. on
         k = modulo(k, size(dash, kind=I4P)) + 1_I4P
         left = dash(k)
         n = 1_I4P
         px(1) = x(i) + step * (x(i + 1) - x(i))
         py(1) = y(i) + step * (y(i + 1) - y(i))
      enddo
      left = left - (seg - done)
      if (on) then
         n = n + 1_I4P
         if (n > size(px)) then
            px = [px, px]
            py = [py, py]
         endif
         px(n) = x(i + 1)
         py(n) = y(i + 1)
      endif
   enddo
   if (on .and. n >= 2_I4P) call piece()
   contains
      subroutine piece()
      !< The dash `px(1:n)`, `py(1:n)` drawn.
      qx = sx(self, px(1:n))
      qy = sy(self, py(1:n))
      call put_polyline(self, qx, qy, col, w, .false.)
      endsubroutine piece
   endsubroutine stroke_line

   pure function dash_lengths(dasharray) result(dash)
   !< The lengths of an SVG dash array (`5,3` or `5 3`) [px]: empty for none, solid or all zero; an odd list repeated
   !< (SVG's rule).
   character(len=*), intent(in) :: dasharray !< Dash array.
   real(R8P), allocatable       :: dash(:)   !< Lengths.
   character(len=:), allocatable :: rest     !< Text left.
   integer(I4P)                 :: cut       !< Separator position.
   integer(I4P)                 :: stat      !< Read status.
   real(R8P)                    :: v         !< A length.

   allocate(dash(0))
   rest = trim(adjustl(dasharray))
   if (rest == 'none') rest = ''
   do while (len(rest) > 0)
      cut = scan(rest, ', ')
      if (cut == 0_I4P) cut = len(rest, kind=I4P) + 1_I4P
      read(rest(1:cut - 1_I4P), *, iostat=stat) v
      if (stat == 0_I4P .and. v >= 0.0_R8P) dash = [dash, v]
      if (cut > len(rest)) exit
      rest = trim(adjustl(rest(cut + 1_I4P:)))
   enddo
   if (size(dash) > 0) then
      if (all(dash <= 0.0_R8P)) then
         deallocate(dash)
         allocate(dash(0))
      elseif (modulo(size(dash), 2) == 1) then
         dash = [dash, dash]
      endif
   endif
   endfunction dash_lengths

   subroutine paint(self, x, y, fill, opacity, stroke, line_width, faint)
   !< A closed shape (`x`, `y`) [page px]: filled with `fill` at `opacity`, its border stroked with `stroke`.
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in) :: x(:)       !< Vertex abscissae [page px].
   real(R8P),               intent(in) :: y(:)       !< Vertex ordinates [page px].
   character(len=*),        intent(in) :: fill       !< Fill colour (not theme mapped).
   real(R8P),               intent(in) :: opacity    !< Fill opacity.
   character(len=*),        intent(in) :: stroke     !< Border colour (not theme mapped).
   real(R8P),               intent(in) :: line_width !< Border width [page px].
   logical,                 intent(in) :: faint      !< A ghost: the fill only.

   call fill_polygon(self, x, y, self%theme%map(fill), opacity)
   if (.not. faint .and. line_width > 0.0_R8P) call stroke_line(self, x, y, stroke, line_width, '', .true.)
   endsubroutine paint

   subroutine polygon_at(self, x, y, fill, opacity, stroke, line_width, ghost)
   !< A polygon [page px] as the PDF device paints it: a ghost faint and unbordered; a pattern fill (gnuplot's `fs
   !< pattern`) by its colour at a quarter opacity.
   class(foresight_device), intent(inout)           :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Vertex abscissae [page px].
   real(R8P),               intent(in)           :: y(:)       !< Vertex ordinates [page px].
   character(len=*),        intent(in)           :: fill       !< Fill color.
   real(R8P),               intent(in)           :: opacity    !< Fill opacity.
   character(len=*),        intent(in)           :: stroke     !< Border color.
   real(R8P),               intent(in)           :: line_width !< Border width [px].
   logical,                 intent(in), optional :: ghost      !< Unlit cell of a segmented fill.
   character(len=:), allocatable                 :: color      !< A pattern's colour.
   integer(I4P)                                  :: kind       !< Pattern number.
   logical                                       :: faint      !< Ghost.

   faint = .false.
   if (present(ghost)) faint = ghost
   if (faint) then
      call fill_polygon(self, x, y, self%theme%map(fill), self%theme%ghost)
      return
   endif
   call pattern_parts(fill, kind, color)
   if (kind > 0_I4P) then
      call paint(self, x, y, color, 0.25_R8P * opacity, stroke, line_width, .false.)
   else
      call paint(self, x, y, fill, opacity, stroke, line_width, .false.)
   endif
   endsubroutine polygon_at

   subroutine fill_polygon(self, x, y, color, opacity, smooth)
   !< The polygon (`x`, `y`) [page px] filled with `color` (theme mapped) at `opacity`: a convex one in one piece (a small
   !< one, under SOLID_AREA, without anti-aliasing: pm3d's cells), a simple one by the draw list's concave fill, a
   !< self-intersecting one by the even-odd rule (trapezoids between the ordinates of its vertices and of its crossings).
   class(foresight_device), intent(inout) :: self    !< Device.
   real(R8P),               intent(in) :: x(:)    !< Vertex abscissae [page px].
   real(R8P),               intent(in) :: y(:)    !< Vertex ordinates [page px].
   character(len=*),        intent(in) :: color   !< Colour.
   real(R8P),               intent(in) :: opacity !< Opacity.
   logical,       optional, intent(in) :: smooth  !< Anti-aliased whatever its size (a TeX rule, a readout's segment:
                                                  !< thinner than a pixel, they would come and go with their place).
   real(R8P), allocatable              :: px(:)   !< Vertices on the screen [pixels].
   logical                             :: aa      !< Anti-aliased however small.
   real(R8P), allocatable              :: py(:)   !< ...
   integer(int32)                      :: col     !< Packed colour.
   logical                             :: ok      !< Drawn.
   integer(I4P)                        :: n       !< Vertices.

   call packed_color(color, opacity, col, ok)
   if (.not. ok) return
   aa = .false.
   if (present(smooth)) aa = smooth
   px = sx(self, x)
   py = sy(self, y)
   n = size(px, kind=I4P)
   if (n > 1_I4P) then ! a closing vertex repeated
      if (px(n) == px(1) .and. py(n) == py(1)) n = n - 1_I4P
   endif
   if (n < 3_I4P) return
   if (convex(px(1:n), py(1:n))) then
      if (abs(signed_area(px(1:n), py(1:n))) < 2.0_R8P * SOLID_AREA .and. .not. aa) then
         call put_poly(self, OP_SOLID, px(1:n), py(1:n), col)
      else
         call put_poly(self, OP_CONVEX, px(1:n), py(1:n), col) ! either winding
      endif
   elseif (.not. crossing(px(1:n), py(1:n))) then
      call put_poly(self, OP_CONCAVE, px(1:n), py(1:n), col) ! either winding (#23)
   else
      call even_odd(self, px(1:n), py(1:n), col)
   endif
   endsubroutine fill_polygon

   pure function signed_area(x, y) result(a)
   !< Twice the signed area of the polygon (positive: clockwise on the screen, y down).
   real(R8P), intent(in) :: x(:), y(:) !< Vertices.
   real(R8P)             :: a          !< Twice the area.

   a = sum(x * cshift(y, 1) - cshift(x, 1) * y)
   endfunction signed_area

   pure function convex(x, y) result(is)
   !< Whether the polygon is convex (every turn the same way, one loop around).
   real(R8P), intent(in) :: x(:), y(:) !< Vertices.
   logical               :: is         !< Convex.
   real(R8P)             :: cross      !< A turn.
   real(R8P)             :: turned     !< Angle turned [rad].
   integer(I4P)          :: i, j, k    !< Vertices.
   integer(I4P)          :: sign_seen  !< The turns' sign, 0 none yet.

   is = .false.
   sign_seen = 0_I4P
   turned = 0.0_R8P
   do i = 1_I4P, size(x, kind=I4P)
      j = modulo(i, size(x, kind=I4P)) + 1_I4P
      k = modulo(j, size(x, kind=I4P)) + 1_I4P
      cross = (x(j) - x(i)) * (y(k) - y(j)) - (y(j) - y(i)) * (x(k) - x(j))
      if (cross > 0.0_R8P) then
         if (sign_seen < 0_I4P) return
         sign_seen = 1_I4P
      elseif (cross < 0.0_R8P) then
         if (sign_seen > 0_I4P) return
         sign_seen = -1_I4P
      endif
      turned = turned + abs(atan2(cross, (x(j) - x(i)) * (x(k) - x(j)) + (y(j) - y(i)) * (y(k) - y(j))))
   enddo
   is = turned < 2.0_R8P * PI + 1.0e-6_R8P
   endfunction convex

   pure function crossing(x, y) result(crosses)
   !< Whether two sides of the polygon cross (not adjacent ones at their common vertex).
   real(R8P), intent(in) :: x(:), y(:) !< Vertices.
   logical               :: crosses    !< Self-intersecting.
   integer(I4P)          :: n          !< Vertices.
   integer(I4P)          :: i, j       !< Sides.

   crosses = .false.
   n = size(x, kind=I4P)
   do i = 1_I4P, n
      do j = i + 2_I4P, n
         if (i == 1_I4P .and. j == n) cycle
         if (segments_cross(x(i), y(i), x(modulo(i, n) + 1), y(modulo(i, n) + 1), &
                            x(j), y(j), x(modulo(j, n) + 1), y(modulo(j, n) + 1))) then
            crosses = .true.
            return
         endif
      enddo
   enddo
   endfunction crossing

   pure function segments_cross(ax, ay, bx, by, cx, cy, dx, dy) result(crosses)
   !< Whether the segments a-b and c-d cross (touching counts).
   real(R8P), intent(in) :: ax, ay, bx, by, cx, cy, dx, dy !< Ends.
   logical               :: crosses                        !< They cross.
   real(R8P)             :: d1, d2, d3, d4                 !< Orientations.

   d1 = (dx - cx) * (ay - cy) - (dy - cy) * (ax - cx)
   d2 = (dx - cx) * (by - cy) - (dy - cy) * (bx - cx)
   d3 = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
   d4 = (bx - ax) * (dy - ay) - (by - ay) * (dx - ax)
   crosses = d1 * d2 <= 0.0_R8P .and. d3 * d4 <= 0.0_R8P .and. &
             max(ax, bx) >= min(cx, dx) .and. max(cx, dx) >= min(ax, bx) .and. &
             max(ay, by) >= min(cy, dy) .and. max(cy, dy) >= min(ay, by)
   endfunction segments_cross

   subroutine even_odd(self, x, y, col)
   !< A self-intersecting polygon [screen pixels] filled by the even-odd rule: between consecutive ordinates of its
   class(foresight_device), intent(inout) :: self !< Device (its tape).
   !< vertices and of its sides' crossings no side starts, ends or crosses another, so the sides spanning such a band
   !< sorted by abscissa pair up, inside and outside alternately: a trapezoid each pair, without anti-aliasing (`solid`:
   !< the bands leave no seam, cb_fill_zero).
   real(R8P),      intent(in) :: x(:), y(:) !< Vertices [screen pixels].
   integer(int32), intent(in) :: col        !< Packed colour.
   real(R8P), allocatable     :: ys(:)      !< Band limits.
   real(R8P), allocatable     :: xa(:)      !< Sides at a band's top.
   real(R8P), allocatable     :: xb(:)      !< ... at its bottom.
   real(R8P), allocatable     :: xm(:)      !< ... at its middle.
   real(R8P)                  :: t          !< A crossing's parameter.
   real(R8P)                  :: den        !< Its denominator.
   real(R8P)                  :: y0, y1, ym !< A band.
   integer(I4P), allocatable  :: order(:)   !< Sides by abscissa.
   integer(I4P)               :: n          !< Vertices.
   integer(I4P)               :: i, j, k    !< Sides, band.
   integer(I4P)               :: m          !< Sides spanning the band.

   n = size(x, kind=I4P)
   ys = y
   do i = 1_I4P, n
      do j = i + 1_I4P, n
         ! the crossing of sides i and j, if inside both
         associate(ax => x(i), ay => y(i), bx => x(modulo(i, n) + 1), by => y(modulo(i, n) + 1), &
                   cx => x(j), cy => y(j), dx => x(modulo(j, n) + 1), dy => y(modulo(j, n) + 1))
            den = (bx - ax) * (dy - cy) - (by - ay) * (dx - cx)
            if (abs(den) > 0.0_R8P) then
               t = ((cx - ax) * (dy - cy) - (cy - ay) * (dx - cx)) / den
               if (t > 0.0_R8P .and. t < 1.0_R8P) then
                  if (((cx - ax) * (by - ay) - (cy - ay) * (bx - ax)) / den > 0.0_R8P .and. &
                      ((cx - ax) * (by - ay) - (cy - ay) * (bx - ax)) / den < 1.0_R8P) ys = [ys, ay + t * (by - ay)]
               endif
            endif
         endassociate
      enddo
   enddo
   call sort(ys)
   allocate(xa(n), xb(n), xm(n), order(n))
   do k = 1_I4P, size(ys, kind=I4P) - 1_I4P
      y0 = ys(k)
      y1 = ys(k + 1)
      if (y1 - y0 <= 1.0e-9_R8P) cycle
      ym = 0.5_R8P * (y0 + y1)
      m = 0_I4P
      do i = 1_I4P, n
         j = modulo(i, n) + 1_I4P
         if ((y(i) <= ym .and. y(j) > ym) .or. (y(j) <= ym .and. y(i) > ym)) then
            m = m + 1_I4P
            xa(m) = x(i) + (y0 - y(i)) / (y(j) - y(i)) * (x(j) - x(i))
            xb(m) = x(i) + (y1 - y(i)) / (y(j) - y(i)) * (x(j) - x(i))
            xm(m) = x(i) + (ym - y(i)) / (y(j) - y(i)) * (x(j) - x(i))
         endif
      enddo
      order(1:m) = [(i, i = 1_I4P, m)]
      call sort_by(xm(1:m), order(1:m))
      do i = 1_I4P, m - 1_I4P, 2_I4P
         associate(l => order(i), r => order(i + 1))
            call put_poly(self, OP_SOLID, [xa(l), xa(r), xb(r), xb(l)], [y0, y0, y1, y1], col)
         endassociate
      enddo
   enddo
   endsubroutine even_odd

   pure subroutine sort(v)
   !< `v` in ascending order (insertion sort: the lists are short).
   real(R8P), intent(inout) :: v(:) !< Values.
   real(R8P)                :: t    !< One.
   integer(I4P)             :: i, j !< Counters.

   do i = 2_I4P, size(v, kind=I4P)
      t = v(i)
      j = i - 1_I4P
      do while (j >= 1_I4P)
         if (v(j) <= t) exit
         v(j + 1) = v(j)
         j = j - 1_I4P
      enddo
      v(j + 1) = t
   enddo
   endsubroutine sort

   pure subroutine sort_by(key, order)
   !< `order` permuted as `key` sorted ascending (insertion sort).
   real(R8P),    intent(in)    :: key(:)   !< Keys.
   integer(I4P), intent(inout) :: order(:) !< Their indices.
   integer(I4P)                :: t        !< One.
   integer(I4P)                :: i, j     !< Counters.

   do i = 2_I4P, size(order, kind=I4P)
      t = order(i)
      j = i - 1_I4P
      do while (j >= 1_I4P)
         if (key(order(j)) <= key(t)) exit
         order(j + 1) = order(j)
         j = j - 1_I4P
      enddo
      order(j + 1) = t
   enddo
   endsubroutine sort_by

   subroutine marks(self, x, y, color, diameter, pt, line_width)
   !< Round dots of `diameter` centred on (`x`, `y`) [page px], or gnuplot's markers of point type `pt` `diameter`
   !< wide, as the SVG device draws them: 1 plus, 2 cross, 3 star, 4-5 square, 6-7 circle, 8-9 triangle, 10-11
   !< inverted triangle, 12-13 diamond, 14-15 pentagon (the odd ones from 5 filled), 0 a 1 px dot.
   class(foresight_device), intent(inout)           :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Abscissae [page px].
   real(R8P),               intent(in)           :: y(:)       !< Ordinates [page px].
   character(len=*),        intent(in)           :: color      !< Colour.
   real(R8P),               intent(in)           :: diameter   !< Diameter or width [page px].
   integer(I4P),            intent(in), optional :: pt         !< Point type.
   real(R8P),               intent(in), optional :: line_width !< Marker line width [page px].
   integer(int32)                                :: col        !< Packed colour.
   logical                                       :: ok         !< Drawn.
   real(R8P)                                     :: r          !< Half width [page px].
   real(R8P)                                     :: w          !< Line width [page px].
   integer(I4P)                                  :: shape      !< Shape: 0 the dot, 1..15.
   integer(I4P)                                  :: i          !< Point.

   call packed_color(self%theme%map(color), 1.0_R8P, col, ok)
   if (.not. ok) return
   r = 0.5_R8P * diameter
   if (.not. present(pt)) then
      do i = 1_I4P, size(x, kind=I4P)
         call put_circle(self, sx(self, x(i)), sy(self, y(i)), max(0.5_R8P, r * self%zoom), col, .true., 1.0_R8P)
      enddo
      return
   endif
   if (pt < 0_I4P) then
      do i = 1_I4P, size(x, kind=I4P)
         call put_circle(self, sx(self, x(i)), sy(self, y(i)), max(0.5_R8P, r * self%zoom), col, .true., 1.0_R8P)
      enddo
      return
   endif
   shape = 0_I4P
   if (pt > 0_I4P) shape = modulo(pt - 1_I4P, 15_I4P) + 1_I4P
   w = marker_line(diameter, pt)
   if (present(line_width)) w = line_width
   do i = 1_I4P, size(x, kind=I4P)
      select case (shape)
      case (0_I4P)
         call put_circle(self, sx(self, x(i)), sy(self, y(i)), max(0.5_R8P, 0.5_R8P * self%zoom), col, .true., 1.0_R8P)
      case (1_I4P)
         call plus(x(i), y(i))
      case (2_I4P)
         call cross(x(i), y(i))
      case (3_I4P)
         call plus(x(i), y(i))
         call cross(x(i), y(i))
      case (4_I4P, 5_I4P)
         call outline(x(i), y(i), [-1.0_R8P, 1.0_R8P, 1.0_R8P, -1.0_R8P], [-1.0_R8P, -1.0_R8P, 1.0_R8P, 1.0_R8P])
      case (6_I4P, 7_I4P)
         if (modulo(shape, 2_I4P) == 1_I4P) then
            call put_circle(self, sx(self, x(i)), sy(self, y(i)), r * self%zoom, col, .true., 1.0_R8P)
         endif
         call put_circle(self, sx(self, x(i)), sy(self, y(i)), r * self%zoom, col, .false., max(1.0_R8P, w * self%zoom))
      case (8_I4P, 9_I4P)
         call outline(x(i), y(i), [0.0_R8P, -1.33_R8P, 1.33_R8P], [-1.33_R8P, 0.67_R8P, 0.67_R8P])
      case (10_I4P, 11_I4P)
         call outline(x(i), y(i), [0.0_R8P, -1.33_R8P, 1.33_R8P], [1.33_R8P, -0.67_R8P, -0.67_R8P])
      case (12_I4P, 13_I4P)
         call outline(x(i), y(i), [0.0_R8P, 1.414_R8P, 0.0_R8P, -1.414_R8P], [-1.414_R8P, 0.0_R8P, 1.414_R8P, 0.0_R8P])
      case default
         call outline(x(i), y(i), [0.0_R8P, 1.265_R8P, 0.782_R8P, -0.782_R8P, -1.265_R8P], &
                      [1.33_R8P, 0.411_R8P, -1.067_R8P, -1.067_R8P, 0.411_R8P])
      endselect
   enddo
   contains
      subroutine plus(cx, cy)
      !< A plus.
      real(R8P), intent(in) :: cx, cy !< Centre [page px].

      call stroke_line(self, [cx - r, cx + r], [cy, cy], color, w, '', .false.)
      call stroke_line(self, [cx, cx], [cy - r, cy + r], color, w, '', .false.)
      endsubroutine plus

      subroutine cross(cx, cy)
      !< A diagonal cross.
      real(R8P), intent(in) :: cx, cy !< Centre [page px].

      call stroke_line(self, [cx - r, cx + r], [cy - r, cy + r], color, w, '', .false.)
      call stroke_line(self, [cx + r, cx - r], [cy - r, cy + r], color, w, '', .false.)
      endsubroutine cross

      subroutine outline(cx, cy, u, v)
      !< A closed shape of the corners (`u`, `v`) [half widths] about the centre, filled for the odd shapes from 5.
      real(R8P), intent(in) :: cx, cy     !< Centre [page px].
      real(R8P), intent(in) :: u(:), v(:) !< Corners [half widths].
      real(R8P)             :: px(size(u)), py(size(v)) !< Corners [page px].

      px = cx + r * u
      py = cy + r * v
      if (modulo(shape, 2_I4P) == 1_I4P .and. shape >= 5_I4P) call fill_polygon(self, px, py, self%theme%map(color), &
                                                                                1.0_R8P)
      call stroke_line(self, px, py, color, w, '', .true.)
      endsubroutine outline
   endsubroutine marks

   subroutine put_image(self, left, top, right, bottom, rgba)
   !< The pixels `rgba` (0..255, rows top to bottom) as a texture over the box [page px]: the page's k-th image in the
   !< previous page's k-th texture (pixels updated) when of its size, a new one else.
   class(foresight_device), intent(inout) :: self        !< Device.
   real(R8P),               intent(in)    :: left        !< Left [page px].
   real(R8P),               intent(in)    :: top         !< Top [page px].
   real(R8P),               intent(in)    :: right       !< Right [page px].
   real(R8P),               intent(in)    :: bottom      !< Bottom [page px].
   integer(I4P),            intent(in)    :: rgba(:,:,:) !< Pixels.
   type(texture_object), allocatable      :: grown(:)    !< Textures, more.
   integer(int8), allocatable             :: bytes(:,:,:) !< Pixels as bytes.
   integer(I4P)                           :: w, h        !< Size [pixels].
   integer(I4P)                           :: k           !< Texture.

   w = size(rgba, 2, kind=I4P)
   h = size(rgba, 3, kind=I4P)
   if (w == 0_I4P .or. h == 0_I4P .or. size(rgba, 1) < 4) return
   if (.not. allocated(self%textures)) allocate(self%textures(4))
   if (self%ntextures == size(self%textures, kind=I4P)) then
      allocate(grown(2 * size(self%textures)))
      do k = 1_I4P, self%ntextures
         grown(k) = self%textures(k)
      enddo
      call move_alloc(grown, self%textures)
   endif
   self%ntextures = self%ntextures + 1_I4P
   allocate(bytes(4, w, h))
   bytes = int(rgba(1:4, :, :) - merge(256_I4P, 0_I4P, rgba(1:4, :, :) > 127_I4P), int8)
   associate(t => self%textures(self%ntextures))
      ! the previous page's texture of this rank reused when of this size (a new texture shows from the next frame:
      ! a page drawn again, as a widget does each frame, shows its images then)
      if (t%is_initialized()) then
         if (t%width() /= int(w, int32) .or. t%height() /= int(h, int32)) call t%destroy()
      endif
      if (.not. t%is_initialized()) call t%init(int(w, int32), int(h, int32), smooth=self%smooth_images)
      call t%update(bytes)
      ! the texture's own filter around it (as the canvas's images): put_texture's
      call put_texture(self, int(ref_of(t), int64), sx(self, left), sy(self, top), sx(self, right), sy(self, bottom))
   endassociate
   contains
      function ref_of(tex) result(id)
      !< The texture's `ImTextureID`.
      type(texture_object), intent(in) :: tex !< Texture.
      integer(int64)                   :: id  !< Its id.
      type(im_texture_ref)             :: ref !< Its reference.

      ref = texture_ref(tex)
      id = int(ref%TexID, int64)
      endfunction ref_of
   endsubroutine put_image

   pure function text_face(self) result(face)
   !< The compiled-in face (1-8) of the texts written now: `self%font`, its family the page's when unset.
   class(foresight_device), intent(in) :: self !< Device.
   integer(I4P)                        :: face !< Face.
   type(font_object)                   :: font !< Font of the texts written now.

   font = self%font
   if (len_trim(font%family) == 0) font%family = self%page_family
   face = face_of(font)
   endfunction text_face

   subroutine draw_text(self, x, y, string, anchor, sup, rotate, color)
   !< The UTF-8 `string` with its superscript `sup`, its baseline through (`x`, `y`) [page px] anchored by `anchor`,
   !< rotated by `rotate` [deg, clockwise] about that point, in `color` (theme mapped): foresight's layout of it
   !< (foresight_textlayout: markup, TeX math), each glyph from FIGURE's font at its size, TeX's rules filled; a boxed
   !< text over the page colour.
   class(foresight_device), intent(inout) :: self   !< Device.
   real(R8P),               intent(in)    :: x      !< Anchor abscissa [page px].
   real(R8P),               intent(in)    :: y      !< Baseline [page px].
   character(len=*),        intent(in)    :: string !< Text, UTF-8.
   character(len=*),        intent(in)    :: anchor !< `start`, `middle` or `end`.
   character(len=*),        intent(in)    :: sup    !< Superscript, empty for none.
   real(R8P),               intent(in)    :: rotate !< Rotation [deg, clockwise].
   character(len=*),        intent(in)    :: color  !< Colour.
   type(placed_glyph), allocatable        :: placed(:) !< Glyphs and rules.
   type(c_ptr)                            :: font   !< FIGURE's font of a glyph's face.
   integer(int32)                         :: col    !< Packed colour.
   logical                                :: ok     !< Drawn.
   real(R8P)                              :: base   !< Base font size [page px].
   real(R8P)                              :: width  !< Text width [page px].
   real(R8P)                              :: start  !< Text start from the anchor [page px].
   real(R8P)                              :: c, s   !< Rotation's cosine and sine.
   integer(I4P)                           :: count  !< Glyphs placed.
   integer(I4P)                           :: j      !< Glyph.
   integer(I4P)                           :: face   !< Base face.

   if (len(string) == 0 .and. len(sup) == 0) return
   call packed_color(color, 1.0_R8P, col, ok)
   if (.not. ok) return
   face = text_face(self)
   base = self%font%size_px(self%text_size)
   call layout_text(string, self%enhanced .and. .not. self%literal .and. has_markup(string), face, base, sup, placed, &
                    count, width, math=.not. self%literal)
   start = 0.0_R8P
   if (anchor == 'middle') start = -0.5_R8P * width
   if (anchor == 'end') start = -width
   c = cos(rotate * PI / 180.0_R8P)
   s = sin(rotate * PI / 180.0_R8P)
   if (self%boxed) call box_under()
   do j = 1_I4P, count
      if (placed(j)%face == 0_I4P) then
         if (placed(j)%width > 0.0_R8P) call rule(start + placed(j)%x, placed(j)%y, placed(j)%width, placed(j)%height)
         cycle
      endif
      if (placed(j)%unicode <= 32_I4P) cycle
      font = face_font(placed(j)%face)
      if (placed(j)%face >= 1_I4P .and. placed(j)%face <= 9_I4P) then
         call glyph(placed(j)%unicode, start + placed(j)%x, placed(j)%y, placed(j)%size * EM_HEIGHT(placed(j)%face))
      else
         call glyph(placed(j)%unicode, start + placed(j)%x, placed(j)%y, placed(j)%size)
      endif
   enddo
   contains
      subroutine at(along, across, px, py)
      !< The page point `along` the baseline and `across` it (down) from the anchor, rotated [page px].
      real(R8P), intent(in)  :: along  !< Along the baseline [page px].
      real(R8P), intent(in)  :: across !< Across it, downward [page px].
      real(R8P), intent(out) :: px     !< Abscissa [page px].
      real(R8P), intent(out) :: py     !< Ordinate [page px].

      px = x + c * along - s * across
      py = y + s * along + c * across
      endsubroutine at

      subroutine glyph(code, along, across, size)
      !< The glyph of `code` with its origin `along` the baseline and `across` it [page px], from FIGURE's font of `size`
      !< page px (from its ascent to its descent: foresight's size times EM_HEIGHT).
      integer(I4P), intent(in) :: code   !< Code point.
      real(R8P),    intent(in) :: along  !< Origin along the baseline [page px].
      real(R8P),    intent(in) :: across !< Origin across it [page px].
      real(R8P),    intent(in) :: size   !< Font size [page px].
      real(real64)             :: scale, advance, x0, y0, x1, y1, u0, v0, u1, v1, ascent !< The glyph in the atlas.
      real(R8P)                :: qx(4), qy(4) !< Its corners on the page.
      logical                  :: found  !< A glyph.
      integer(I4P)             :: k      !< Corner.

      call cl_push_font(font, real(size * self%zoom, c_float))
      call core_font_glyph(int(code, int32), found, scale, advance, x0, y0, x1, y1, u0, v0, u1, v1, ascent, wide=.true.)
      call cl_pop_font()
      if (.not. found) return
      ! the atlas's corners from the line's top (its ascent above the baseline), in screen pixels: on the page / zoom
      call at(along + x0 * scale / self%zoom, across + (y0 - ascent) * scale / self%zoom, qx(1), qy(1))
      call at(along + x1 * scale / self%zoom, across + (y0 - ascent) * scale / self%zoom, qx(2), qy(2))
      call at(along + x1 * scale / self%zoom, across + (y1 - ascent) * scale / self%zoom, qx(3), qy(3))
      call at(along + x0 * scale / self%zoom, across + (y1 - ascent) * scale / self%zoom, qx(4), qy(4))
      do k = 1_I4P, 4_I4P
         qx(k) = sx(self, qx(k))
         qy(k) = sy(self, qy(k))
      enddo
      if (advance < 0.0_real64) return
      call put_glyph(self, font, real(size * self%zoom, real64), int(code, int32), qx, qy, [u0, u1, u1, u0], &
                     [v0, v0, v1, v1], col)
      endsubroutine glyph

      subroutine rule(along, across, w, h)
      !< A TeX rule (a fraction bar, a radical's) of top-left `along`, `across` and size `w` x `h` [page px].
      real(R8P), intent(in) :: along  !< Left along the baseline [page px].
      real(R8P), intent(in) :: across !< Top across it [page px].
      real(R8P), intent(in) :: w      !< Width [page px].
      real(R8P), intent(in) :: h      !< Height [page px].
      real(R8P)             :: qx(4), qy(4) !< Corners [page px].

      call at(along, -across - h, qx(1), qy(1))
      call at(along + w, -across - h, qx(2), qy(2))
      call at(along + w, -across, qx(3), qy(3))
      call at(along, -across, qx(4), qy(4))
      call fill_polygon(self, qx, qy, color, 1.0_R8P, smooth=.true.)
      endsubroutine rule

      subroutine box_under()
      !< The page colour under the text (gnuplot's textbox), a descent below and an ascent above the baseline.
      real(R8P) :: qx(4), qy(4) !< Corners [page px].

      call at(start, -0.9_R8P * base, qx(1), qy(1))
      call at(start + width, -0.9_R8P * base, qx(2), qy(2))
      call at(start + width, 0.3_R8P * base, qx(3), qy(3))
      call at(start, 0.3_R8P * base, qx(4), qy(4))
      call fill_polygon(self, qx, qy, self%theme%map('white'), 1.0_R8P)
      endsubroutine box_under
   endsubroutine draw_text

   function face_font(face) result(font)
   !< FIGURE's font of foresight's face `face` (foresight_fontdata's 1-8, MATH_FACE 9): the bundled faces foresight's
   !< outlines come from (szaghi/figure#17 D4), loaded at their first use; IBM Plex Sans for another face or a failure.
   integer(I4P), intent(in)      :: face  !< foresight's face.
   type(c_ptr)                   :: font  !< FIGURE's font.
   character(len=*), parameter   :: NAMES(9) = [character(len=30) :: 'liberation-sans', 'liberation-sans-bold', &
                                                'liberation-sans-italic', 'liberation-sans-bold-italic', &
                                                'latin-modern-roman', 'latin-modern-roman-bold', &
                                                'latin-modern-roman-italic', 'latin-modern-roman-bold-italic', &
                                                'latin-modern-math'] !< The faces' names (figure_font_bytes' FONT_KEYS).
   character(len=:), allocatable :: err   !< A font's failure.

   font = c_null_ptr
   if (face >= 1_I4P .and. face <= 9_I4P) font = get_font(trim(NAMES(face)), err)
   if (.not. c_associated(font)) font = get_font('plex-sans', err)
   endfunction face_font

   pure function glass_geometry(self, x, y, height, cells, label, prefix, font_size) result(geometry)
   !< The readout's glass: its left, top and width, the prefix's width, the label's row [px] (the PDF device's).
   class(foresight_device), intent(in) :: self        !< Device.
   real(R8P),               intent(in) :: x           !< Left side [px].
   real(R8P),               intent(in) :: y           !< Top side [px].
   real(R8P),               intent(in) :: height      !< Digit height [px].
   integer(I4P),            intent(in) :: cells       !< Glass cells.
   character(len=*),        intent(in) :: label       !< Label, empty for none.
   character(len=*),        intent(in) :: prefix      !< Text before the glass.
   real(R8P),               intent(in) :: font_size   !< Font size of the texts [px].
   real(R8P)                           :: geometry(5) !< Glass left, top, width; prefix width; label row [px].

   geometry(4) = 0.0_R8P
   if (len(prefix) > 0) geometry(4) = self%text_width(prefix, '', font_size) + 0.5_R8P * font_size
   geometry(5) = 0.0_R8P
   if (len(label) > 0) geometry(5) = 1.25_R8P * font_size
   geometry(1) = x + geometry(4) + (SLANT + 0.5_R8P * SEGMENT_WIDTH) * height
   geometry(2) = y + geometry(5) + 0.5_R8P * SEGMENT_WIDTH * height
   geometry(3) = (real(cells - 1_I4P, R8P) * DIGIT_PITCH + POINT_OFFSET + SEGMENT_WIDTH) * height
   endfunction glass_geometry

   pure subroutine path_points(d, x, y)
   !< The vertices of SVG path data made of `M`, `L`, `H`, `V` and `Z` with absolute coordinates (a readout segment's).
   character(len=*),       intent(in)  :: d    !< Path data.
   real(R8P), allocatable, intent(out) :: x(:) !< Abscissae.
   real(R8P), allocatable, intent(out) :: y(:) !< Ordinates.
   integer(I4P)                        :: i    !< Position.
   integer(I4P)                        :: e    !< End of a number.
   integer(I4P)                        :: stat !< Read status.
   character                           :: cmd  !< Command.
   real(R8P)                           :: v(2) !< A pair.

   allocate(x(0), y(0))
   i = 1_I4P
   cmd = 'M'
   do while (i <= len(d, kind=I4P))
      if (index('MLHVZ', d(i:i)) > 0) then
         cmd = d(i:i)
         i = i + 1_I4P
         cycle
      endif
      if (d(i:i) == ' ' .or. d(i:i) == ',') then
         i = i + 1_I4P
         cycle
      endif
      select case (cmd)
      case ('M', 'L')
         e = scan(d(i:), 'MLHVZ ')
         if (e == 0_I4P) e = len(d(i:), kind=I4P) + 1_I4P
         read(d(i:i + e - 2_I4P), *, iostat=stat) v
         if (stat /= 0_I4P) return
         x = [x, v(1)]
         y = [y, v(2)]
         i = i + e - 1_I4P
      case ('H')
         e = scan(d(i:), 'MLHVZ ,')
         if (e == 0_I4P) e = len(d(i:), kind=I4P) + 1_I4P
         read(d(i:i + e - 2_I4P), *, iostat=stat) v(1)
         if (stat /= 0_I4P .or. size(y) == 0) return
         x = [x, v(1)]
         y = [y, y(size(y))]
         i = i + e - 1_I4P
      case ('V')
         e = scan(d(i:), 'MLHVZ ,')
         if (e == 0_I4P) e = len(d(i:), kind=I4P) + 1_I4P
         read(d(i:i + e - 2_I4P), *, iostat=stat) v(2)
         if (stat /= 0_I4P .or. size(x) == 0) return
         x = [x, x(size(x))]
         y = [y, v(2)]
         i = i + e - 1_I4P
      case default
         i = i + 1_I4P
      endselect
   enddo
   endsubroutine path_points
endsubmodule figure_foresight_device_impl
