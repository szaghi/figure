!< figure_foresight_device, foresight's figures drawn on FIGURE's draw list: a device of foresight's (szaghi/figure#17).
module figure_foresight_device
!< figure_foresight_device, foresight's figures drawn on FIGURE's draw list: a device of foresight's (szaghi/figure#17).
!<
!< `foresight_device` extends foresight's `backend_object`: `fig%draw(device)` (foresight's `figure_object`) lays the
!< page out as `save` does and gives it to the device, which draws it on the current window's draw list, the page's
!< top-left at `origin` [screen pixels], `zoom` screen pixels a page pixel. So a foresight figure is drawn in every mode
!< FIGURE renders (window, headless, remote), from a frame of the program's, as the canvas primitives are.
!<
!< - Colours are foresight's (SVG colour strings, `#rrggbbaa` with an opacity), mapped by the figure's theme.
!< - Lines and polylines with their thickness and SVG dash arrays (the dashes cut on the device); polygons filled
!<   whatever their shape, self-intersecting ones by the even-odd rule (SVG's default), their border stroked.
!< - Texts laid out by foresight (foresight_textlayout: gnuplot's enhanced markup, TeX math, superscripts), each glyph
!<   drawn from FIGURE's font atlas at its size, in the face its outlines come from (Liberation Sans, Latin Modern Roman
!<   and Math, bundled: szaghi/figure#17 D4), rotated about the anchor; `text_width` is the layout's, so the device
!<   measures as foresight's own devices do.
!< - Markers are gnuplot's point types as the SVG device draws them; the readout's glass as the SVG and PDF devices.
!< - The `data_*` primitives are in the plot area's unit square, clipped to it; images are textures, kept until the
!<   reused by the next page (`release` frees them).
!< - With `recording` set, what the page draws is also kept, in the device's `tape`: the calls of FIGURE's core with
!<   their screen coordinates. `replay(origin)` draws them again on a later frame, the page's top-left at `origin`,
!<   without foresight's layout (szaghi/figure#17 1.3: the widget of figure_foresight draws a figure that has not
!<   changed so). The glyphs are looked up again in the atlas, the images are the page's textures (kept until the next
!<   page or `release`).
!<
!< - `layer` is the core's list the page and its replay draw on: the window's (figure_core's `CORE_LAYER_WINDOW`), or
!<   the offscreen one (`CORE_LAYER_OFFSCREEN`) for a picture of the page (figure_foresight's view, #17 2.6); `opaque`
!<   says whether the page's background is an opaque rectangle covering it (`backdrop` its colour).
!<
!< Main thread, inside a frame and a window. The procedures are in the submodule figure_foresight_device_impl.
use, intrinsic :: iso_c_binding, only : c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use foresight_backend, only : axes_view, backend_object
use figure_texture, only : texture_object
use penf, only : I4P, R8P

implicit none
private
public :: foresight_device, device_tape

type :: device_tape
   !< The calls of FIGURE's core a page made (`foresight_device`'s `recording`), to draw it again: per call its kind,
   !< where its numbers start in `r` and how many, its packed colour and two integers of its own (a flag, a font or
   !< texture index, a code point); the numbers are screen pixels as drawn, the page's top-left then at `origin`.
   integer(int32), allocatable :: op(:,:)               !< (6, calls): kind, first number, numbers, colour, aux, aux2.
   real(real64),   allocatable :: r(:)                  !< The calls' numbers.
   type(c_ptr),    allocatable :: font(:)               !< The glyphs' fonts.
   integer(int64), allocatable :: tex(:)                !< The images' textures.
   integer(int32)              :: nop = 0_int32         !< Calls kept.
   integer(int32)              :: nr = 0_int32          !< Numbers kept.
   integer(int32)              :: nfont = 0_int32       !< Fonts kept.
   integer(int32)              :: ntex = 0_int32        !< Textures kept.
   real(real64)                :: origin(2) = 0.0_real64 !< The page's top-left when drawn [screen pixels].
endtype device_tape

type, extends(backend_object) :: foresight_device
   !< foresight's device on FIGURE's draw list.
   real(R8P)                         :: origin(2) = 0.0_R8P  !< The page's top-left on the screen [pixels].
   real(R8P)                         :: zoom = 1.0_R8P       !< Screen pixels a page pixel.
   real(R8P)                         :: page(2) = 0.0_R8P    !< The page's width and height [page pixels].
   real(R8P)                         :: area(4) = 0.0_R8P    !< The plot area: left, top, width, height [page pixels].
   integer(I4P)                      :: hidden = 0_I4P       !< Hidden groups open (nothing drawn while above 0).
   integer(I4P)                      :: depth = 0_I4P        !< Groups open.
   integer(I4P)                      :: hidden_at = 0_I4P    !< The depth of the outermost hidden group (0: none).
   integer(I4P)                      :: clips = 0_I4P        !< Clip rectangles pushed.
   type(texture_object), allocatable :: textures(:)          !< The page's images.
   integer(I4P)                      :: ntextures = 0_I4P    !< Images in use.
   integer(I4P)                      :: calls(22) = 0_I4P    !< Calls of each primitive on the page (`CALL_*` order:
                                                             !< foresight_device_test's).
   logical                           :: recording = .false.  !< What the page draws is kept in `tape` too.
   logical                           :: thin = .true.        !< A long open polyline denser than the display's columns
                                                             !< thinned to what they show (`.false.`: every point, the
                                                             !< reference figure_test_foresight_device compares with).
   type(device_tape)                 :: tape                 !< The last page recorded.
   integer(int32)                    :: layer = 1_int32      !< The core's list drawn on (figure_core's `CORE_LAYER_*`:
                                                             !< the window's; the offscreen one for a picture, #17 2.6).
   logical                           :: opaque = .false.     !< The page's background is an opaque rectangle covering
                                                             !< the page (what is under the page does not show).
   integer(int32)                    :: backdrop = 0_int32   !< ... its packed colour.
   type(axes_view), allocatable      :: panels(:)            !< The page's panels, as `begin_axes` gave them: each one's
                                                             !< plot area [page px] and axis ranges (zoom, pan).
   integer(I4P)                      :: npanels = 0_I4P      !< Panels on the page.
   contains
      procedure, pass(self) :: begin_page => fd_begin_page           !< Open the page.
      procedure, pass(self) :: end_page => fd_end_page               !< Close the page.
      procedure, pass(self) :: begin_axes => fd_begin_axes           !< Open a panel.
      procedure, pass(self) :: end_axes => fd_end_axes               !< Close the panel.
      procedure, pass(self) :: begin_group => fd_begin_group         !< Open a group.
      procedure, pass(self) :: end_group => fd_end_group             !< Close the group.
      procedure, pass(self) :: rect => fd_rect                       !< Rectangle [px].
      procedure, pass(self) :: polyline => fd_polyline               !< Polyline [px].
      procedure, pass(self) :: dots => fd_dots                       !< Dots or markers [px].
      procedure, pass(self) :: polygon => fd_polygon                 !< Filled polygon [px].
      procedure, pass(self) :: image => fd_image                     !< Raster image [px].
      procedure, pass(self) :: text => fd_text                       !< Text [px].
      procedure, pass(self) :: begin_plot_area => fd_begin_plot_area !< Open the clipped plot area.
      procedure, pass(self) :: end_plot_area => fd_end_plot_area     !< Close it.
      procedure, pass(self) :: data_polyline => fd_data_polyline     !< Polyline [unit square].
      procedure, pass(self) :: data_dots => fd_data_dots             !< Dots or markers [unit square].
      procedure, pass(self) :: data_bars => fd_data_bars             !< Error bars [unit square].
      procedure, pass(self) :: data_polygon => fd_data_polygon       !< Filled polygon [unit square].
      procedure, pass(self) :: data_image => fd_data_image           !< Raster image [unit square].
      procedure, pass(self) :: text_width => fd_text_width           !< Text width [px].
      procedure, pass(self) :: readout => fd_readout                 !< Seven-segment readout [px].
      procedure, pass(self) :: readout_extent => fd_readout_extent   !< Its size [px].
      procedure, pass(self) :: data_arrows => fd_data_arrows         !< Arrows [unit square].
      procedure, pass(self) :: data_label => fd_data_label           !< Text at a point [unit square].
      procedure, pass(self) :: release => fd_release                 !< Free the page's images.
      procedure, pass(self) :: replay => fd_replay                   !< Draw the recorded page again.
endtype foresight_device

interface
   module subroutine fd_begin_page(self, file, width, height, font_size)
   !< Open the page: nothing written (`file` is empty, `draw`'s).
   class(foresight_device), intent(inout) :: self      !< Device.
   character(len=*),        intent(in)    :: file      !< Output file (ignored).
   real(R8P),               intent(in)    :: width     !< Page width [px].
   real(R8P),               intent(in)    :: height    !< Page height [px].
   real(R8P),               intent(in)    :: font_size !< Default font size [px].
   endsubroutine fd_begin_page

   module subroutine fd_end_page(self)
   !< Close the page: the clip rectangles left open popped, the textures the page did not use freed.
   class(foresight_device), intent(inout) :: self !< Device.
   endsubroutine fd_end_page

   module subroutine fd_begin_axes(self, view)
   !< Open a panel: its geometry and ranges kept in `panels` (the plot area drawn is `begin_plot_area`'s).
   class(foresight_device), intent(inout) :: self !< Device.
   type(axes_view),         intent(in)    :: view !< Panel geometry and axis ranges.
   endsubroutine fd_begin_axes

   module subroutine fd_end_axes(self)
   !< Close the panel.
   class(foresight_device), intent(inout) :: self !< Device.
   endsubroutine fd_end_axes

   module subroutine fd_begin_group(self, name, visible, series)
   !< Open a group; a hidden one (`visible` false) and what it holds are not drawn.
   class(foresight_device), intent(inout)        :: self    !< Device.
   character(len=*),        intent(in)           :: name    !< Group name.
   logical,                 intent(in), optional :: visible !< Group shown.
   integer(I4P),            intent(in), optional :: series  !< Series number.
   endsubroutine fd_begin_group

   module subroutine fd_end_group(self)
   !< Close the group.
   class(foresight_device), intent(inout) :: self !< Device.
   endsubroutine fd_end_group

   module subroutine fd_rect(self, x, y, width, height, stroke, fill, line_width)
   !< Rectangle of top-left corner (`x`, `y`) [px]: filled with `fill`, its border stroked with `stroke`.
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x          !< Left side [px].
   real(R8P),               intent(in)    :: y          !< Top side [px].
   real(R8P),               intent(in)    :: width      !< Width [px].
   real(R8P),               intent(in)    :: height     !< Height [px].
   character(len=*),        intent(in)    :: stroke     !< Stroke color.
   character(len=*),        intent(in)    :: fill       !< Fill color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   endsubroutine fd_rect

   module subroutine fd_polyline(self, x, y, color, line_width, dasharray)
   !< Open polyline through the points (`x`, `y`) [px], dashed by `dasharray` (SVG's, empty: solid).
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x(:)       !< Abscissae [px].
   real(R8P),               intent(in)    :: y(:)       !< Ordinates [px].
   character(len=*),        intent(in)    :: color      !< Stroke color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   character(len=*),        intent(in)    :: dasharray  !< SVG dash array, empty for solid.
   endsubroutine fd_polyline

   module subroutine fd_dots(self, x, y, color, diameter, pt, line_width)
   !< Round dots centred on the points (`x`, `y`) [px], or the markers of gnuplot's point type `pt`.
   class(foresight_device), intent(inout)        :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Abscissae [px].
   real(R8P),               intent(in)           :: y(:)       !< Ordinates [px].
   character(len=*),        intent(in)           :: color      !< Color.
   real(R8P),               intent(in)           :: diameter   !< Dot diameter, or marker width [px].
   integer(I4P),            intent(in), optional :: pt         !< gnuplot point type; negative or absent: round dots.
   real(R8P),               intent(in), optional :: line_width !< Marker line width [px].
   endsubroutine fd_dots

   module subroutine fd_polygon(self, x, y, fill, opacity, stroke, line_width, ghost)
   !< Closed polygon of the vertices (`x`, `y`) [px]: filled (even-odd) at `opacity`, its border stroked; a `ghost` faint.
   class(foresight_device), intent(inout)        :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Vertex abscissae [px].
   real(R8P),               intent(in)           :: y(:)       !< Vertex ordinates [px].
   character(len=*),        intent(in)           :: fill       !< Fill color.
   real(R8P),               intent(in)           :: opacity    !< Fill opacity.
   character(len=*),        intent(in)           :: stroke     !< Border color.
   real(R8P),               intent(in)           :: line_width !< Border width [px].
   logical,                 intent(in), optional :: ghost      !< Unlit cell of a segmented fill.
   endsubroutine fd_polygon

   module subroutine fd_image(self, x0, y0, x1, y1, rgba)
   !< Raster image over the box of top-left (`x0`, `y0`) and bottom-right (`x1`, `y1`) corners [px].
   class(foresight_device), intent(inout) :: self        !< Device.
   real(R8P),               intent(in)    :: x0          !< Left [px].
   real(R8P),               intent(in)    :: y0          !< Top [px].
   real(R8P),               intent(in)    :: x1          !< Right [px].
   real(R8P),               intent(in)    :: y1          !< Bottom [px].
   integer(I4P),            intent(in)    :: rgba(:,:,:) !< Pixels: channel, column, row (top to bottom), 0..255.
   endsubroutine fd_image

   module subroutine fd_text(self, x, y, string, anchor, sup, rotate, color)
   !< Text whose baseline passes through the anchor point (`x`, `y`) [px], rotated about it.
   class(foresight_device), intent(inout)        :: self   !< Device.
   real(R8P),               intent(in)           :: x      !< Anchor abscissa [px].
   real(R8P),               intent(in)           :: y      !< Anchor ordinate (baseline) [px].
   character(len=*),        intent(in)           :: string !< Text.
   character(len=*),        intent(in)           :: anchor !< Horizontal anchor: `start`, `middle` or `end`.
   character(len=*),        intent(in), optional :: sup    !< Superscript appended to `string`.
   real(R8P),               intent(in), optional :: rotate !< Rotation about the anchor point [deg, clockwise].
   character(len=*),        intent(in), optional :: color  !< Text color, the frame's if absent.
   endsubroutine fd_text

   module subroutine fd_begin_plot_area(self, x, y, width, height)
   !< Open the plot area of top-left corner (`x`, `y`) and size `width` x `height` [px]: what follows clipped to it.
   class(foresight_device), intent(inout) :: self   !< Device.
   real(R8P),               intent(in)    :: x      !< Left side [px].
   real(R8P),               intent(in)    :: y      !< Top side [px].
   real(R8P),               intent(in)    :: width  !< Width [px].
   real(R8P),               intent(in)    :: height !< Height [px].
   endsubroutine fd_begin_plot_area

   module subroutine fd_end_plot_area(self)
   !< Close the plot area.
   class(foresight_device), intent(inout) :: self !< Device.
   endsubroutine fd_end_plot_area

   module subroutine fd_data_polyline(self, x, y, color, line_width, dasharray)
   !< Polyline through the points (`x`, `y`) [unit square].
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x(:)       !< Abscissae [unit].
   real(R8P),               intent(in)    :: y(:)       !< Ordinates [unit].
   character(len=*),        intent(in)    :: color      !< Stroke color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   character(len=*),        intent(in)    :: dasharray  !< SVG dash array, empty for solid.
   endsubroutine fd_data_polyline

   module subroutine fd_data_dots(self, x, y, color, diameter, pt, line_width)
   !< Dots or markers centred on the points (`x`, `y`) [unit square].
   class(foresight_device), intent(inout)        :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Abscissae [unit].
   real(R8P),               intent(in)           :: y(:)       !< Ordinates [unit].
   character(len=*),        intent(in)           :: color      !< Color.
   real(R8P),               intent(in)           :: diameter   !< Dot diameter, or marker width [px].
   integer(I4P),            intent(in), optional :: pt         !< gnuplot point type; negative or absent: round dots.
   real(R8P),               intent(in), optional :: line_width !< Marker line width [px].
   endsubroutine fd_data_dots

   module subroutine fd_data_bars(self, x1, y1, x2, y2, color, line_width, cap, vertical)
   !< Error bars from (`x1`, `y1`) to (`x2`, `y2`) [unit square], with end caps `cap` px long across them.
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x1(:)      !< Bar start abscissae [unit].
   real(R8P),               intent(in)    :: y1(:)      !< Bar start ordinates [unit].
   real(R8P),               intent(in)    :: x2(:)      !< Bar end abscissae [unit].
   real(R8P),               intent(in)    :: y2(:)      !< Bar end ordinates [unit].
   character(len=*),        intent(in)    :: color      !< Stroke color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   real(R8P),               intent(in)    :: cap        !< Cap length [px].
   logical,                 intent(in)    :: vertical   !< Vertical bars (horizontal caps), else horizontal.
   endsubroutine fd_data_bars

   module subroutine fd_data_polygon(self, x, y, fill, opacity, stroke, line_width, ghost)
   !< Closed polygon of the vertices (`x`, `y`) [unit square], clipped by the plot area.
   class(foresight_device), intent(inout)        :: self       !< Device.
   real(R8P),               intent(in)           :: x(:)       !< Vertex abscissae [unit].
   real(R8P),               intent(in)           :: y(:)       !< Vertex ordinates [unit].
   character(len=*),        intent(in)           :: fill       !< Fill color.
   real(R8P),               intent(in)           :: opacity    !< Fill opacity.
   character(len=*),        intent(in)           :: stroke     !< Border color.
   real(R8P),               intent(in)           :: line_width !< Border width [px].
   logical,                 intent(in), optional :: ghost      !< Unlit cell of a segmented fill.
   endsubroutine fd_data_polygon

   module subroutine fd_data_image(self, x0, y0, x1, y1, rgba)
   !< Raster image over the box of bottom-left (`x0`, `y0`) and top-right (`x1`, `y1`) corners [unit square].
   class(foresight_device), intent(inout) :: self        !< Device.
   real(R8P),               intent(in)    :: x0          !< Left [unit].
   real(R8P),               intent(in)    :: y0          !< Bottom [unit].
   real(R8P),               intent(in)    :: x1          !< Right [unit].
   real(R8P),               intent(in)    :: y1          !< Top [unit].
   integer(I4P),            intent(in)    :: rgba(:,:,:) !< Pixels.
   endsubroutine fd_data_image

   module pure function fd_text_width(self, string, sup, font_size) result(width)
   !< Width of `string` with its superscript `sup` [px]: foresight's layout of it.
   class(foresight_device), intent(in) :: self      !< Device.
   character(len=*),        intent(in) :: string    !< Text.
   character(len=*),        intent(in) :: sup       !< Superscript.
   real(R8P),               intent(in) :: font_size !< Font size [px].
   real(R8P)                           :: width     !< Width [px].
   endfunction fd_text_width

   module subroutine fd_readout(self, x, y, height, masks, label, prefix, suffix, color, font_size)
   !< Seven-segment readout of top-left corner (`x`, `y`) [px], as the SVG and PDF devices draw it.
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
   endsubroutine fd_readout

   module pure function fd_readout_extent(self, height, cells, label, prefix, suffix, font_size) result(extent)
   !< Width and height [px] of a readout of `cells` cells of digits `height` px high.
   class(foresight_device), intent(in) :: self      !< Device.
   real(R8P),               intent(in) :: height    !< Digit height [px].
   integer(I4P),            intent(in) :: cells     !< Glass cells.
   character(len=*),        intent(in) :: label     !< Label, empty for none.
   character(len=*),        intent(in) :: prefix    !< Text before the glass.
   character(len=*),        intent(in) :: suffix    !< Text after the glass.
   real(R8P),               intent(in) :: font_size !< Font size of the texts [px].
   real(R8P)                           :: extent(2) !< Width and height [px].
   endfunction fd_readout_extent

   module subroutine fd_data_arrows(self, x1, y1, x2, y2, color, line_width, head, filled)
   !< Arrows from (`x1`, `y1`) to (`x2`, `y2`) [unit square], their heads of foresight's size.
   class(foresight_device), intent(inout) :: self       !< Device.
   real(R8P),               intent(in)    :: x1(:)      !< Tail abscissae [unit].
   real(R8P),               intent(in)    :: y1(:)      !< Tail ordinates [unit].
   real(R8P),               intent(in)    :: x2(:)      !< Tip abscissae [unit].
   real(R8P),               intent(in)    :: y2(:)      !< Tip ordinates [unit].
   character(len=*),        intent(in)    :: color      !< Stroke color.
   real(R8P),               intent(in)    :: line_width !< Stroke width [px].
   integer(I4P),            intent(in)    :: head       !< Heads: 0 none, 1 end, 2 start, 3 both.
   logical,                 intent(in)    :: filled     !< Filled heads.
   endsubroutine fd_data_arrows

   module subroutine fd_data_label(self, x, y, string, anchor, rotate, color, dx, dy)
   !< Text anchored at the point (`x`, `y`) [unit square] moved by (`dx`, `dy`) [px, y down].
   class(foresight_device), intent(inout) :: self   !< Device.
   real(R8P),               intent(in)    :: x      !< Anchor abscissa [unit].
   real(R8P),               intent(in)    :: y      !< Anchor ordinate [unit].
   character(len=*),        intent(in)    :: string !< Text.
   character(len=*),        intent(in)    :: anchor !< Horizontal anchor.
   real(R8P),               intent(in)    :: rotate !< Rotation [deg, counterclockwise].
   character(len=*),        intent(in)    :: color  !< Text color.
   real(R8P),               intent(in)    :: dx     !< Horizontal offset [px].
   real(R8P),               intent(in)    :: dy     !< Vertical offset [px, downward].
   endsubroutine fd_data_label

   module subroutine fd_release(self)
   !< Free the page's images (their textures) and forget the recorded page.
   class(foresight_device), intent(inout) :: self !< Device.
   endsubroutine fd_release

   module subroutine fd_replay(self, origin)
   !< Draw the page recorded last (`tape`) on the current window's list, its top-left at `origin` [screen pixels]: the
   !< same calls of FIGURE's core, moved by `origin` less the recorded one. Nothing recorded: nothing drawn.
   class(foresight_device), intent(inout) :: self      !< Device.
   real(R8P),               intent(in)    :: origin(2) !< The page's top-left [screen pixels].
   endsubroutine fd_replay
endinterface
endmodule figure_foresight_device
