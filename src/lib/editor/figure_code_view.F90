!< figure_code_view, the code editor drawn: ImGuiColorTextEdit's render, its overlays' updates, and the glue's draw.
module figure_code_view
!< figure_code_view, the code editor drawn: ImGuiColorTextEdit's render, its overlays' updates, and the glue's draw.
!<
!< szaghi/figure#15 P16. `fig_editor_draw` is the glue's (`native/figure_editor.cpp`): the style's palette (the fork's
!< dark or light one by the window background's lightness, with the style's text, background, selection and line-number
!< colours), IBM Plex Mono pushed, the fork's `render` in a bordered child window, the child's rectangle kept for
!< `fig_editor_line_rect`. `render` is the fork's, in its order: the state updated (`updateState`: colours, bracket
!< pairs, cursors, the layout, the markers' list compressed after deletions, the content size), the scroll requests
!< applied, the keys and the mouse, then the current line, the active bracket pair, selections, marked lines, bracket
!< pairs' lines, text and carets (clipped to the text area), the line numbers' marks, the line numbers, the marks'
!< icons (the glue's decorator), the popups. Every coordinate is single precision in the fork's operation order; the C
!< library's `log10f`, `log10` and `fmodf` are called where the fork calls them. Drawing and Dear ImGui's state go
!< through figure_core_text (`ct_*`).
!<
!< The type setter is the fork's without word wrap and folding: a row is a line, a glyph's columns its width (a tab to
!< the next stop); the bracketeer is the fork's, its pairs' colours in the glyphs, an unmatched bracket the error colour
!< (a closer of the wrong kind drops the last pair recorded, as the fork's `pop_back` does).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_long_long
use, intrinsic :: iso_fortran_env, only : int8, int32, int64
use figure_cimgui_enums, only : ImGuiMod_Ctrl, ImGuiMod_Super, ImGuiKey_Space
use figure_code_document, only : code_pos
use figure_code_editor, only : code_editor

implicit none
private
public :: fig_editor_draw, fig_editor_line_rect
public :: style_palette, col32, u32, FONT_NAME
public :: vis_pos, doc_pos_of, normalize_vis, update_state, handle_scrolling, enclosing_brackets, palette_color

!< The marks' icons (circle-x, triangle-alert, info: FIGURE's icon font), by severity.
character(len=*), parameter :: FONT_NAME = 'plex-mono' !< The editor's and the diff's font.
!< The autocompletion's manual trigger (`triggerShortcut`): the physical Ctrl+Space on every platform, as the fork's,
!< that is `ImGuiMod_Super` on macOS, where the key events swap Cmd and Ctrl (io.ConfigMacOSXBehaviors).
#if defined(__APPLE__)
integer(c_int), parameter :: TRIGGER_SHORTCUT = ior(ImGuiMod_Super, ImGuiKey_Space)
#else
integer(c_int), parameter :: TRIGGER_SHORTCUT = ior(ImGuiMod_Ctrl, ImGuiKey_Space)
#endif

interface
   pure function c_log10f(x) result(r) bind(C, name='log10f')
   !< C's `log10f`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Argument.
   real(c_float)        :: r !< Result.
   endfunction c_log10f

   pure function c_log10(x) result(r) bind(C, name='log10')
   !< C's `log10`.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: r !< Result.
   endfunction c_log10

   pure function c_fmodf(x, y) result(r) bind(C, name='fmodf')
   !< C's `fmodf`.
   import :: c_float
   implicit none
   real(c_float), value :: x, y !< Arguments.
   real(c_float)        :: r    !< Result.
   endfunction c_fmodf
endinterface

interface
   module pure function col32(r, g, b, a) result(c)
   !< `IM_COL32(r, g, b, a)` as a signed 32-bit integer.
   integer(int32), intent(in) :: r, g, b, a !< Channels.
   integer(c_int)             :: c          !< Packed.
   endfunction col32

   module pure function u32(v) result(c)
   !< An unsigned 32-bit value as a signed 32-bit integer (the same bits).
   integer(int64), intent(in) :: v !< Value in [0, 2^32).
   integer(c_int)             :: c !< Same bits.
   endfunction u32

   module subroutine style_palette(p)
   !< The glue's `style_palette`: the fork's dark or light palette (by the window background's lightness) with the
   !< style's text, background, selection and line-number colours.
   integer(c_int), intent(out) :: p(0:32) !< Palette.
   endsubroutine style_palette

   module pure function palette_color(e, k) result(c)
   !< `palette.get(k)`.
   type(code_editor), intent(in) :: e !< Editor.
   integer(int8),     intent(in) :: k !< Colour.
   integer(c_int)                :: c !< Packed.
   endfunction palette_color

   module pure subroutine vis_pos(e, p, row, col)
   !< `docPos2VisPos`.
   type(code_editor), intent(in)  :: e        !< Editor.
   type(code_pos),    intent(in)  :: p        !< Position.
   integer(int32),    intent(out) :: row, col !< Visual position.
   endsubroutine vis_pos

   module pure function doc_pos_of(e, row, col) result(p)
   !< `visPos2DocPos`.
   type(code_editor), intent(in) :: e        !< Editor.
   integer(int32),    intent(in) :: row, col !< Visual position.
   type(code_pos)                :: p        !< Position.
   endfunction doc_pos_of

   module pure subroutine normalize_vis(e, row, col)
   !< `TypeSetter::normalizePos`.
   type(code_editor), intent(in)    :: e        !< Editor.
   integer(int32),    intent(inout) :: row, col !< Visual position.
   endsubroutine normalize_vis

   module pure function enclosing_brackets(e, p) result(k)
   !< `getEnclosingBrackets(location)`: the last pair around `p` (from 1; 0 none).
   type(code_editor), intent(in) :: e !< Editor.
   type(code_pos),    intent(in) :: p !< Location.
   integer(int32)                :: k !< Pair.
   endfunction enclosing_brackets

   module subroutine update_state(e, changed)
   !< `updateState`: the overlays brought up to date; whether the document changed (since the last call).
   type(code_editor), intent(inout) :: e        !< Editor.
   logical,           intent(out)   :: changed  !< The document changed.
   endsubroutine update_state

   module subroutine handle_scrolling(e)
   !< `handlePossibleScrolling` (no smooth scrolling).
   type(code_editor), intent(inout) :: e        !< Editor.
   endsubroutine handle_scrolling

   module function fig_editor_draw(handle, id, id_len, width, height, changed) result(status)
   !< Draw the editor as a widget (the glue's `fig_editor_draw`): the style's palette, IBM Plex Mono, the fork's render
   !< in a bordered child window.
   integer(c_int),         intent(in)  :: handle  !< Handle.
   character(kind=c_char), intent(in)  :: id(*)   !< Widget id.
   integer(c_int),         intent(in)  :: id_len  !< Its length.
   real(c_double),         intent(in)  :: width   !< Width.
   real(c_double),         intent(in)  :: height  !< Height.
   integer(c_int),         intent(out) :: changed !< The user changed the text.
   integer(c_int)                      :: status  !< Status.
   endfunction fig_editor_draw

   module function fig_editor_line_rect(handle, line, rect, visible) result(status)
   !< The screen rectangle of a line's text on the last draw (the glue's `line_rect`); `visible` when it was in view.
   integer(c_int), intent(in)  :: handle  !< Handle.
   integer(c_int), intent(in)  :: line    !< Line, from 1.
   real(c_float),  intent(out) :: rect(4) !< Left, top, right, bottom [pixels].
   integer(c_int), intent(out) :: visible !< In view.
   integer(c_int)              :: status  !< Status.
   endfunction fig_editor_line_rect
endinterface
endmodule figure_code_view
