!< figure_core_query, the core's answers to the tests' queries: popup and window rectangles, extents drawn, glyphs.
module figure_core_query
!< figure_core_query, the core's answers to the tests' queries: popup and window rectangles, extents drawn, glyphs.
!<
!< szaghi/figure#15 G3 H9, implementation B (the same names and interface as implementation A,
!< v0.9.0's src/paths/imgui/core/figure_core_query.F90): what src/lib's figure_testing asks of the core, over the Fortran core and
!< the seam's context (figure_core_state's `cs_ctx`). The innermost open popup's rectangle (`core_popup_rect`:
!< figure_ui_hub's `ui_fig_popup_rect`), a window's rectangle by its name (`core_window_rect`: `ui_fig_window_rect`),
!< both as drawn in the last frame; the extent of the vertices of a style colour, by Dear ImGui's name of it, in the
!< current window's draw list so far (`core_drawn_extent`: `ui_fig_drawn_extent`); one glyph of a font at the current
!< font size (`core_test_glyph`: `ui_fig_test_glyph`, the font found by name by the Fortran path's font registry,
!< figure_font_registry's `get_font`). Rectangles are xmin, ymin, xmax, ymax [pixels] in `real(c_float)`; statuses
!< and the messages of a failure (the calling thread's last error, figure_hub_error) are the native layer's
!< (`FIG_OK`, `FIG_ERR_*`).
use, intrinsic :: iso_c_binding, only : c_associated, c_float, c_int, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure_core_state, only : core_font_index, cs_ctx
use figure_font_registry, only : get_font
use figure_hub_error, only : hub_last_error_set
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_ui_hub, only : ui_fig_drawn_extent, ui_fig_popup_rect, ui_fig_test_glyph, ui_fig_window_rect, UI_FIG_OK, &
                          UI_FIG_ERR_ARGUMENT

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

   found = .false.
   status = no_context()
   if (status /= FIG_OK) return
   call ui_fig_popup_rect(cs_ctx, rect, found)
   endfunction core_popup_rect

   recursive function core_window_rect(name, rect, found) result(status)
   !< The rectangle of the window `name` (as passed to Begin) as drawn in the last frame; `found` false (and `rect`
   !< untouched) when there is none. `FIG_ERR_STATE` without a context.
   character(len=*), intent(in)    :: name    !< Window name.
   real(c_float),    intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,          intent(out)   :: found   !< The window exists.
   integer(c_int)                  :: status  !< Status.

   found = .false.
   status = no_context()
   if (status /= FIG_OK) return
   call ui_fig_window_rect(cs_ctx, name, rect, found)
   endfunction core_window_rect

   recursive function core_drawn_extent(color, rect, found) result(status)
   !< The extent of the vertices of the style colour `color` (Dear ImGui's name, `'PlotHistogram'`) drawn so far in the
   !< current window's list; `found` false (and `rect` untouched) when none is. `FIG_ERR_ARGUMENT` for an unknown
   !< colour, `FIG_ERR_STATE` outside a window.
   character(len=*), intent(in)    :: color   !< Colour name.
   real(c_float),    intent(inout) :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
   logical,          intent(out)   :: found   !< Something was drawn in it.
   integer(c_int)                  :: status  !< Status.

   found = .false.
   if (.not. allocated(cs_ctx)) then
      status = FIG_ERR_STATE
      call hub_last_error_set('test_drawn_extent: call it inside a window, in a frame')
      return
   endif
   status = int(ui_fig_drawn_extent(cs_ctx, color, rect, found), c_int)
   if (status == FIG_ERR_STATE) then
      call hub_last_error_set('test_drawn_extent: call it inside a window, in a frame')
   elseif (status == FIG_ERR_ARGUMENT) then
      call hub_last_error_set('test_drawn_extent: unknown colour "' // color // '" (Dear ImGui''s names)')
   endif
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
   type(c_ptr)                   :: f          !< The font.
   character(len=:), allocatable :: err        !< The registry's message.
   integer(int32)                :: n          !< Source's length.

   source = ''
   source_len = 0_c_int
   pixels = 0_int64
   width = 0.0_real64
   height = 0.0_real64
   checksum = 0_int64
   status = FIG_ERR_STATE
   if (.not. allocated(cs_ctx)) then
      call hub_last_error_set('test_glyph: no frame is open')
      return
   endif
   if (.not. cs_ctx%within_frame_scope) then
      call hub_last_error_set('test_glyph: no frame is open')
      return
   endif
   f = get_font(font, err)
   if (.not. c_associated(f)) then
      status = FIG_ERR_ARGUMENT
      if (index(err, 'cannot read') == 1) status = FIG_ERR_FAILED
      call hub_last_error_set('test_glyph: ' // err)
      return
   endif
   n = 0_int32
   status = int(ui_fig_test_glyph(cs_ctx, core_font_index(f), text, source, n, pixels, width, height, checksum), c_int)
   source_len = int(n, c_int)
   if (status == UI_FIG_ERR_ARGUMENT) &
      call hub_last_error_set('test_glyph: not one character (of the Basic Multilingual Plane) in UTF-8')
   if (status /= UI_FIG_OK .and. status /= UI_FIG_ERR_ARGUMENT) status = FIG_ERR_STATE
   endfunction core_test_glyph

   recursive function no_context() result(status)
   !< `FIG_ERR_STATE` and the native layer's message without a context; `FIG_OK` with one.
   integer(c_int) :: status !< Status.

   status = FIG_OK
   if (allocated(cs_ctx)) return
   status = FIG_ERR_STATE
   call hub_last_error_set('figure is not initialized')
   endfunction no_context
endmodule figure_core_query
