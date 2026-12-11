!< figure_core_query, the core's answers to the tests' queries: popup and window rectangles, extents drawn, glyphs.
module figure_core_query
!< figure_core_query, the core's answers to the tests' queries: popup and window rectangles, extents drawn, glyphs.
!<
!< szaghi/figure#15 G3 H2, implementation A (over Dear ImGui, through the native layer's entries of
!< native/figure_native.cpp, with no behaviour of its own): what src/lib's figure_testing asks of the core. The innermost
!< open popup's rectangle (`core_popup_rect`: the window at the top of `OpenPopupStack`), a window's rectangle by its name
!< (`core_window_rect`: `FindWindowByName`), both as drawn in the last frame; the extent of the vertices of a style
!< colour, by Dear ImGui's name of it, in the current window's draw list so far (`core_drawn_extent`); one glyph of a
!< font at the current font size (`core_test_glyph`: the source font that gives it, its advance and height, the pixels
!< of its bitmap that are not empty and their FNV-1a hash, rasterized first if it was not). Rectangles are xmin, ymin,
!< xmax, ymax [pixels] in `real(c_float)`; statuses are the native layer's (`FIG_OK`, `FIG_ERR_*`). Kept beside
!< figure_core (one module per subject, as figure_core_scope): implementation B of the core provides the same names
!< when the Fortran path moves to it (figure_ui_hub's `ui_fig_popup_rect`, `ui_fig_window_rect`, `ui_fig_drawn_extent`,
!< `ui_fig_test_glyph`).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_long_long
use, intrinsic :: iso_fortran_env, only : int64, real64
use figure_c_native, only : fig_drawn_extent, fig_popup_rect, fig_test_glyph, fig_window_rect

implicit none
private
public :: core_popup_rect, core_window_rect, core_drawn_extent, core_test_glyph

contains
   recursive function core_popup_rect(rect, found) result(status)
   !< The rectangle of the innermost open popup as drawn in the last frame; `found` false (and `rect` untouched) when
   !< none is open. `FIG_ERR_STATE` without a context.
   real(c_float), intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,       intent(out)   :: found   !< A popup is open.
   integer(c_int)               :: status  !< Status.
   integer(c_int)               :: f       !< 1: found.

   f = 0_c_int
   status = fig_popup_rect(rect, f)
   found = f == 1_c_int
   endfunction core_popup_rect

   recursive function core_window_rect(name, rect, found) result(status)
   !< The rectangle of the window `name` (as passed to Begin) as drawn in the last frame; `found` false (and `rect`
   !< untouched) when there is none. `FIG_ERR_STATE` without a context.
   character(len=*), intent(in)    :: name    !< Window name.
   real(c_float),    intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,          intent(out)   :: found   !< The window exists.
   integer(c_int)                  :: status  !< Status.
   integer(c_int)                  :: f       !< 1: found.

   f = 0_c_int
   status = fig_window_rect(name, len(name, c_int), rect, f)
   found = f == 1_c_int
   endfunction core_window_rect

   recursive function core_drawn_extent(color, rect, found) result(status)
   !< The extent of the vertices of the style colour `color` (Dear ImGui's name, `'PlotHistogram'`) drawn so far in the
   !< current window's list; `found` false (and `rect` untouched) when none is. `FIG_ERR_ARGUMENT` for an unknown
   !< colour, `FIG_ERR_STATE` outside a window.
   character(len=*), intent(in)    :: color   !< Colour name.
   real(c_float),    intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,          intent(out)   :: found   !< Something was drawn in it.
   integer(c_int)                  :: status  !< Status.
   integer(c_int)                  :: f       !< 1: found.

   f = 0_c_int
   status = fig_drawn_extent(color, len(color, c_int), rect, f)
   found = f == 1_c_int
   endfunction core_drawn_extent

   recursive function core_test_glyph(text, font, source, source_len, pixels, width, height, checksum) result(status)
   !< The glyph of `text` (one UTF-8 character of the Basic Multilingual Plane) in the font `font` (a name of
   !< `set_font` or a file) at the current font size: the name of the source font that gives it (its first
   !< `len(source)` bytes; `source_len` 0 when none has it), its advance and height, the pixels of its bitmap that are
   !< not empty and their coverage's FNV-1a hash (64 bits). `FIG_ERR_STATE` outside a frame, `FIG_ERR_ARGUMENT` for not
   !< one character or not a font, `FIG_ERR_FAILED` for a file that cannot be read.
   character(len=*), intent(in)  :: text       !< One character, UTF-8.
   character(len=*), intent(in)  :: font       !< Font name or file.
   character(len=*), intent(out) :: source     !< The source font's name.
   integer(c_int),   intent(out) :: source_len !< Its length [bytes] (0: no source has the glyph).
   integer(int64),   intent(out) :: pixels     !< Pixels of the bitmap that are not empty.
   real(real64),     intent(out) :: width      !< Advance [pixels].
   real(real64),     intent(out) :: height     !< Height of the bitmap [pixels].
   integer(int64),   intent(out) :: checksum   !< FNV-1a of the bitmap's coverage values.
   integer(c_int)                :: status     !< Status.
   integer(c_long_long)          :: px, sum    !< Native pixels, checksum.
   real(c_double)                :: w, h       !< Native advance, height.

   source = ''
   source_len = 0_c_int
   px = 0_c_long_long
   sum = 0_c_long_long
   w = 0.0_c_double
   h = 0.0_c_double
   status = fig_test_glyph(text, len(text, c_int), font, len(font, c_int), source, len(source, c_int), source_len, px, &
                           w, h, sum)
   pixels = int(px, int64)
   width = real(w, real64)
   height = real(h, real64)
   checksum = int(sum, int64)
   endfunction core_test_glyph
endmodule figure_core_query
