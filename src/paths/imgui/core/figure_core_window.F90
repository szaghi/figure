!< figure_core_window, the core's windows, scrolling, focus, layout steps and the last item's geometry for src/lib.
module figure_core_window
!< figure_core_window, the core's windows, scrolling, focus, layout steps and the last item's geometry for src/lib.
!<
!< szaghi/figure#15 G3 H9 (K11), implementation A (over Dear ImGui, through cimgui, with no behaviour of its own): what
!< src/lib's figure_imgui, figure_dock, figure_player and figure_process ask of the core about windows and the layout,
!< each procedure the one Dear ImGui call src/lib made before, with the same arguments:
!<
!< - windows: begin with a `bool*` (`core_window_begin`: the caller's flag, or a registered window's, or none), focus by
!<   name (`core_window_focus`), the next window's size, collapse and dock node (`core_next_window_size`,
!<   `core_next_window_collapsed`, `core_next_window_dock`), Dear ImGui's demo window (`core_show_demo_window`);
!< - scrolling: the current window's scroll and its largest values (`core_scroll_x`, `core_scroll_y`,
!<   `core_scroll_max_x`, `core_scroll_max_y`), set (`core_set_scroll_x`, `core_set_scroll_y`), to the last item
!<   (`core_set_scroll_here_x`, `_y`), to a point of the content (`core_set_scroll_from_pos_x`, `_y`, from
!<   `core_cursor_start_pos`);
!< - focus: the keyboard to an item (`core_set_keyboard_focus_here`), the default item of a window
!<   (`core_set_item_default_focus`);
!< - layout: the next item's width, the pushed width popped (`core_set_next_item_width`, `core_item_width_pop`), the
!<   item width (`core_calc_item_width`), a line's text lowered to framed widgets
!<   (`core_align_text_to_frame_padding`), a new line, indents (`core_new_line`, `core_indent`, `core_unindent`), the
!<   same line at an offset (`core_same_line_ex`), line and frame heights (`core_text_line_height`,
!<   `core_text_line_height_with_spacing`, `core_frame_height_with_spacing`);
!< - the last item: its top-left corner (`core_item_rect_min`), hovered with flags (`core_item_hovered_ex`), clicked
!<   (`core_item_clicked`), toggled open (`core_item_toggled_open`);
!< - style colours pushed for a text and popped (`core_push_style_color`, `core_pop_style_color`) and a colour's name
!<   (`core_style_color_name`).
!<
!< Sizes and positions are `real(real64)` [pixels], given to Dear ImGui in single precision (its own). Kept beside
!< figure_core (one module per subject, as figure_core_scope): implementation B of the core provides the same names
!< (src/paths/fortran/core/seam/figure_core_window.F90) when the Fortran path moves to it.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_int, c_loc, c_null_ptr, &
                                        c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_base, only : cstr
use figure_cimgui, only : im_vec2, im_vec4, igAlignTextToFramePadding, igBegin, igCalcItemWidth, igGetCursorStartPos, &
                          igGetFrameHeightWithSpacing, igGetItemRectMin, igGetScrollMaxX, igGetScrollMaxY, igGetScrollX, &
                          igGetScrollY, igGetStyleColorName, igGetTextLineHeight, igGetTextLineHeightWithSpacing,      &
                          igIndent, igIsItemClicked, igIsItemHovered, igIsItemToggledOpen, igNewLine, igPopItemWidth,  &
                          igPopStyleColor, igPushStyleColor_Vec4, igSameLine, igSetItemDefaultFocus,                   &
                          igSetKeyboardFocusHere, igSetNextItemWidth, igSetNextWindowCollapsed, igSetNextWindowDockID, &
                          igSetNextWindowSize, igSetScrollFromPosX_Float, igSetScrollFromPosY_Float, igSetScrollHereX,  &
                          igSetScrollHereY, igSetScrollX_Float, igSetScrollY_Float, igSetWindowFocus_Str,              &
                          igShowDemoWindow, igUnindent

implicit none
private
public :: core_window_begin, core_window_focus, core_next_window_size, core_next_window_collapsed, core_next_window_dock
public :: core_show_demo_window
public :: core_scroll_x, core_scroll_y, core_scroll_max_x, core_scroll_max_y, core_set_scroll_x, core_set_scroll_y
public :: core_set_scroll_here_x, core_set_scroll_here_y, core_set_scroll_from_pos_x, core_set_scroll_from_pos_y
public :: core_cursor_start_pos, core_set_keyboard_focus_here, core_set_item_default_focus
public :: core_set_next_item_width, core_item_width_pop, core_calc_item_width, core_align_text_to_frame_padding
public :: core_new_line, core_indent, core_unindent, core_same_line_ex
public :: core_text_line_height, core_text_line_height_with_spacing, core_frame_height_with_spacing
public :: core_item_rect_min, core_item_hovered_ex, core_item_clicked, core_item_toggled_open
public :: core_push_style_color, core_pop_style_color, core_style_color_name

contains
   ! ---- windows ------------------------------------------------------------------------------------------------------
   recursive function core_window_begin(name, open_flag, flags) result(visible)
   !< `Begin(name, p_open, flags)`: a window, with a close button when `open_flag` is a C `bool*` (the caller's copy
   !< of its flag, or a registered window's), none when it is null. End it with figure_core's `core_end_window`,
   !< whatever the result.
   character(len=*), intent(in) :: name      !< Title (and ID).
   type(c_ptr),      intent(in) :: open_flag !< C `bool*` of the close button, or null.
   integer(int32),   intent(in) :: flags     !< `ImGuiWindowFlags`.
   logical                      :: visible   !< Not collapsed nor clipped: its items are to be drawn.

   visible = logical(igBegin(cstr(name), open_flag, int(flags, c_int)))
   endfunction core_window_begin

   recursive subroutine core_window_focus(name)
   !< `SetWindowFocus(name)`: the window `name` brought forward and given the keyboard.
   character(len=*), intent(in) :: name !< Window name.

   call igSetWindowFocus_Str(cstr(name))
   endsubroutine core_window_focus

   recursive subroutine core_next_window_size(w, h, cond)
   !< `SetNextWindowSize(ImVec2(w, h), cond)`.
   real(real64),   intent(in) :: w, h !< Size [pixels].
   integer(int32), intent(in) :: cond !< `ImGuiCond`.

   call igSetNextWindowSize(im_vec2(real(w, c_float), real(h, c_float)), int(cond, c_int))
   endsubroutine core_next_window_size

   recursive subroutine core_next_window_collapsed(collapsed, cond)
   !< `SetNextWindowCollapsed(collapsed, cond)`.
   logical,        intent(in) :: collapsed !< Collapsed.
   integer(int32), intent(in) :: cond      !< `ImGuiCond`.

   call igSetNextWindowCollapsed(logical(collapsed, c_bool), int(cond, c_int))
   endsubroutine core_next_window_collapsed

   recursive subroutine core_next_window_dock(id, cond)
   !< `SetNextWindowDockID(id, cond)`: the next window docked into the node `id`.
   integer(int32), intent(in) :: id   !< Dock node (ImGuiID's bits).
   integer(int32), intent(in) :: cond !< `ImGuiCond`.

   call igSetNextWindowDockID(int(id, c_int), int(cond, c_int))
   endsubroutine core_next_window_dock

   recursive subroutine core_show_demo_window(open)
   !< `ShowDemoWindow(p_open)`: Dear ImGui's demo window; with `open`, a close button that sets it false.
   logical, intent(inout), optional :: open !< Open.
   logical(c_bool), target          :: o    !< C copy of `open`.

   if (present(open)) then
      o = logical(open, c_bool)
      call igShowDemoWindow(c_loc(o))
      open = logical(o)
   else
      call igShowDemoWindow(c_null_ptr)
   endif
   endsubroutine core_show_demo_window

   ! ---- scrolling ----------------------------------------------------------------------------------------------------
   recursive function core_scroll_x() result(x)
   !< `GetScrollX` [pixels].
   real(real64) :: x !< Horizontal scroll.

   x = real(igGetScrollX(), real64)
   endfunction core_scroll_x

   recursive function core_scroll_y() result(y)
   !< `GetScrollY` [pixels].
   real(real64) :: y !< Vertical scroll.

   y = real(igGetScrollY(), real64)
   endfunction core_scroll_y

   recursive function core_scroll_max_x() result(x)
   !< `GetScrollMaxX` [pixels].
   real(real64) :: x !< Largest horizontal scroll.

   x = real(igGetScrollMaxX(), real64)
   endfunction core_scroll_max_x

   recursive function core_scroll_max_y() result(y)
   !< `GetScrollMaxY` [pixels].
   real(real64) :: y !< Largest vertical scroll.

   y = real(igGetScrollMaxY(), real64)
   endfunction core_scroll_max_y

   recursive subroutine core_set_scroll_x(x)
   !< `SetScrollX(x)`.
   real(real64), intent(in) :: x !< Horizontal scroll [pixels].

   call igSetScrollX_Float(real(x, c_float))
   endsubroutine core_set_scroll_x

   recursive subroutine core_set_scroll_y(y)
   !< `SetScrollY(y)`.
   real(real64), intent(in) :: y !< Vertical scroll [pixels].

   call igSetScrollY_Float(real(y, c_float))
   endsubroutine core_set_scroll_y

   recursive subroutine core_set_scroll_here_x(ratio)
   !< `SetScrollHereX(ratio)`.
   real(real64), intent(in) :: ratio !< Where the last item goes, in [0, 1] of the visible width.

   call igSetScrollHereX(real(ratio, c_float))
   endsubroutine core_set_scroll_here_x

   recursive subroutine core_set_scroll_here_y(ratio)
   !< `SetScrollHereY(ratio)`.
   real(real64), intent(in) :: ratio !< Where the last item goes, in [0, 1] of the visible height.

   call igSetScrollHereY(real(ratio, c_float))
   endsubroutine core_set_scroll_here_y

   recursive subroutine core_set_scroll_from_pos_x(local_x, ratio)
   !< `SetScrollFromPosX(local_x, ratio)`.
   real(real64), intent(in) :: local_x !< Point, in window coordinates [pixels].
   real(real64), intent(in) :: ratio   !< Where it goes, in [0, 1] of the visible width.

   call igSetScrollFromPosX_Float(real(local_x, c_float), real(ratio, c_float))
   endsubroutine core_set_scroll_from_pos_x

   recursive subroutine core_set_scroll_from_pos_y(local_y, ratio)
   !< `SetScrollFromPosY(local_y, ratio)`.
   real(real64), intent(in) :: local_y !< Point, in window coordinates [pixels].
   real(real64), intent(in) :: ratio   !< Where it goes, in [0, 1] of the visible height.

   call igSetScrollFromPosY_Float(real(local_y, c_float), real(ratio, c_float))
   endsubroutine core_set_scroll_from_pos_y

   recursive subroutine core_cursor_start_pos(x, y)
   !< `GetCursorStartPos`: where the content starts, in window coordinates [pixels] (it moves with the scroll).
   real(real64), intent(out) :: x, y !< Position.
   type(im_vec2)             :: p    !< C value.

   p = igGetCursorStartPos()
   x = real(p%x, real64)
   y = real(p%y, real64)
   endsubroutine core_cursor_start_pos

   ! ---- focus --------------------------------------------------------------------------------------------------------
   recursive subroutine core_set_keyboard_focus_here(offset)
   !< `SetKeyboardFocusHere(offset)`.
   integer(int32), intent(in) :: offset !< 0 the next item, 1 the one after, -1 the last.

   call igSetKeyboardFocusHere(int(offset, c_int))
   endsubroutine core_set_keyboard_focus_here

   recursive subroutine core_set_item_default_focus()
   !< `SetItemDefaultFocus`.

   call igSetItemDefaultFocus()
   endsubroutine core_set_item_default_focus

   ! ---- layout -------------------------------------------------------------------------------------------------------
   recursive subroutine core_set_next_item_width(width)
   !< `SetNextItemWidth(width)`.
   real(real64), intent(in) :: width !< Width [pixels]; < 0: up to that distance from the right edge.

   call igSetNextItemWidth(real(width, c_float))
   endsubroutine core_set_next_item_width

   recursive subroutine core_item_width_pop()
   !< `PopItemWidth` (after figure_core's `core_push_item_width`).

   call igPopItemWidth()
   endsubroutine core_item_width_pop

   recursive function core_calc_item_width() result(w)
   !< `CalcItemWidth` [pixels]: the width of the next item.
   real(real64) :: w !< Width.

   w = real(igCalcItemWidth(), real64)
   endfunction core_calc_item_width

   recursive subroutine core_align_text_to_frame_padding()
   !< `AlignTextToFramePadding`.

   call igAlignTextToFramePadding()
   endsubroutine core_align_text_to_frame_padding

   recursive subroutine core_new_line()
   !< `NewLine`.

   call igNewLine()
   endsubroutine core_new_line

   recursive subroutine core_indent(width)
   !< `Indent(width)`.
   real(real64), intent(in) :: width !< Indent [pixels] (0: the style's indent spacing).

   call igIndent(real(width, c_float))
   endsubroutine core_indent

   recursive subroutine core_unindent(width)
   !< `Unindent(width)`.
   real(real64), intent(in) :: width !< Indent removed [pixels] (0: the style's indent spacing).

   call igUnindent(real(width, c_float))
   endsubroutine core_unindent

   recursive subroutine core_same_line_ex(offset, spacing)
   !< `SameLine(offset, spacing)`.
   real(real64), intent(in) :: offset  !< Distance from the window's left edge [pixels] (0: after the last item).
   real(real64), intent(in) :: spacing !< Spacing [pixels] (< 0: the style's).

   call igSameLine(real(offset, c_float), real(spacing, c_float))
   endsubroutine core_same_line_ex

   recursive function core_text_line_height() result(h)
   !< `GetTextLineHeight` [pixels].
   real(real64) :: h !< Height.

   h = real(igGetTextLineHeight(), real64)
   endfunction core_text_line_height

   recursive function core_text_line_height_with_spacing() result(h)
   !< `GetTextLineHeightWithSpacing` [pixels].
   real(real64) :: h !< Height.

   h = real(igGetTextLineHeightWithSpacing(), real64)
   endfunction core_text_line_height_with_spacing

   recursive function core_frame_height_with_spacing() result(h)
   !< `GetFrameHeightWithSpacing` [pixels].
   real(real64) :: h !< Height.

   h = real(igGetFrameHeightWithSpacing(), real64)
   endfunction core_frame_height_with_spacing

   ! ---- the last item ------------------------------------------------------------------------------------------------
   recursive subroutine core_item_rect_min(x, y)
   !< `GetItemRectMin`: the last item's top-left corner [screen pixels].
   real(real64), intent(out) :: x, y !< Corner.
   type(im_vec2)             :: p    !< C value.

   p = igGetItemRectMin()
   x = real(p%x, real64)
   y = real(p%y, real64)
   endsubroutine core_item_rect_min

   recursive function core_item_hovered_ex(flags) result(yes)
   !< `IsItemHovered(flags)`.
   integer(int32), intent(in) :: flags !< `ImGuiHoveredFlags`.
   logical                    :: yes   !< Hovered.

   yes = logical(igIsItemHovered(int(flags, c_int)))
   endfunction core_item_hovered_ex

   recursive function core_item_clicked(button) result(yes)
   !< `IsItemClicked(button)`.
   integer(int32), intent(in) :: button !< `ImGuiMouseButton`.
   logical                    :: yes    !< Clicked this frame.

   yes = logical(igIsItemClicked(int(button, c_int)))
   endfunction core_item_clicked

   recursive function core_item_toggled_open() result(yes)
   !< `IsItemToggledOpen`.
   logical :: yes !< Opened or closed this frame.

   yes = logical(igIsItemToggledOpen())
   endfunction core_item_toggled_open

   ! ---- style colours ------------------------------------------------------------------------------------------------
   recursive subroutine core_push_style_color(idx, rgba)
   !< `PushStyleColor(idx, ImVec4(rgba))`.
   integer(int32), intent(in) :: idx     !< `ImGuiCol_*`.
   real(real64),   intent(in) :: rgba(4) !< Colour, in [0, 1].

   call igPushStyleColor_Vec4(int(idx, c_int), im_vec4(real(rgba(1), c_float), real(rgba(2), c_float), &
                                                       real(rgba(3), c_float), real(rgba(4), c_float)))
   endsubroutine core_push_style_color

   recursive subroutine core_pop_style_color(count)
   !< `PopStyleColor(count)`.
   integer(int32), intent(in) :: count !< Colours.

   call igPopStyleColor(int(count, c_int))
   endsubroutine core_pop_style_color

   recursive function core_style_color_name(idx) result(name)
   !< `GetStyleColorName(idx)`: Dear ImGui's name of a style colour ('' for an unknown index).
   integer(int32), intent(in)      :: idx  !< `ImGuiCol_*`.
   character(len=:), allocatable   :: name !< Its name.
   type(c_ptr)                     :: p    !< C string.
   character(kind=c_char), pointer :: a(:) !< Its characters.
   integer(int32)                  :: n    !< Length.
   integer(int32)                  :: i    !< Counter.

   p = igGetStyleColorName(int(idx, c_int))
   if (.not. c_associated(p)) then
      name = ''
      return
   endif
   call c_f_pointer(p, a, [256])
   n = 0_int32
   do while (n < 256_int32)
      if (a(n + 1) == achar(0)) exit
      n = n + 1_int32
   enddo
   allocate(character(len=n) :: name)
   do i = 1_int32, n
      name(i:i) = a(i)
   enddo
   endfunction core_style_color_name
endmodule figure_core_window
