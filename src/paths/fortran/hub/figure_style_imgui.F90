!< figure_style_imgui, the style engine's commit into Dear ImGui: `ImGuiStyle` read into and written from a `ui_style`.
module figure_style_imgui
!< figure_style_imgui, the style engine's commit into Dear ImGui: `ImGuiStyle` read into and written from a `ui_style`.
!<
!< szaghi/figure#15 G3 (the hub map's H3). The Fortran path's style engine (figure_style_engine) computes on a plain
!< Fortran value, implementation B's `ui_style` (figure_ui_style: `ImGuiStyle` field by field, bit for bit); this module
!< is the one place it meets Dear ImGui's own style while the core is A: `imgui_style_get` copies the live style
!< (cimgui's `igGetStyle`) into a `ui_style`, `imgui_style_get_field` only one field of it (a read by name, per frame
!< in the plots), `imgui_style_put` copies a `ui_style` into it. `imgui_style_c` mirrors `ImGuiStyle` (imgui.h,
!< FIGURE's vendored 1.93.2 WIP docking, `IMGUI_DISABLE_OBSOLETE_FUNCTIONS`) as an interoperable type, whose layout is
!< C's by the standard: `imgui_style_size` gives its size for the tests, which check it and the offsets against Dear ImGui's API. At the switch of the core (H9) the procedures become `s = ctx%style`, the one
!< field's copy from `ctx%style` and `ctx%style = s`. No procedure allocates.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_f_pointer, c_float, c_int, c_ptr, c_size_t, c_sizeof
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui, only : igGetStyle
use figure_ui_style, only : ui_style, UI_COL_COUNT

implicit none
private
public :: imgui_style_c, imgui_style_get, imgui_style_get_field, imgui_style_put, imgui_style_size

type, bind(C) :: imgui_style_c
   !< `ImGuiStyle`, member by member in imgui.h's order (`ImVec2` as two floats, `bool` as `c_bool`, `ImGuiDir` and
   !< the flags as `c_int`, `Colors` as `ImVec4[ImGuiCol_COUNT]`).
   real(c_float)   :: font_size_base                        !< FontSizeBase.
   real(c_float)   :: font_scale_main                       !< FontScaleMain.
   real(c_float)   :: font_scale_dpi                        !< FontScaleDpi.
   real(c_float)   :: alpha                                 !< Alpha.
   real(c_float)   :: disabled_alpha                        !< DisabledAlpha.
   real(c_float)   :: window_padding(2)                     !< WindowPadding.
   real(c_float)   :: window_rounding                       !< WindowRounding.
   real(c_float)   :: window_border_size                    !< WindowBorderSize.
   real(c_float)   :: window_border_hover_padding           !< WindowBorderHoverPadding.
   real(c_float)   :: window_min_size(2)                    !< WindowMinSize.
   real(c_float)   :: window_title_align(2)                 !< WindowTitleAlign.
   integer(c_int)  :: window_menu_button_position           !< WindowMenuButtonPosition.
   real(c_float)   :: child_rounding                        !< ChildRounding.
   real(c_float)   :: child_border_size                     !< ChildBorderSize.
   real(c_float)   :: popup_rounding                        !< PopupRounding.
   real(c_float)   :: popup_border_size                     !< PopupBorderSize.
   real(c_float)   :: frame_padding(2)                      !< FramePadding.
   real(c_float)   :: frame_rounding                        !< FrameRounding.
   real(c_float)   :: frame_border_size                     !< FrameBorderSize.
   real(c_float)   :: item_spacing(2)                       !< ItemSpacing.
   real(c_float)   :: item_inner_spacing(2)                 !< ItemInnerSpacing.
   real(c_float)   :: cell_padding(2)                       !< CellPadding.
   real(c_float)   :: touch_extra_padding(2)                !< TouchExtraPadding.
   real(c_float)   :: indent_spacing                        !< IndentSpacing.
   real(c_float)   :: columns_min_spacing                   !< ColumnsMinSpacing.
   real(c_float)   :: scrollbar_size                        !< ScrollbarSize.
   real(c_float)   :: scrollbar_rounding                    !< ScrollbarRounding.
   real(c_float)   :: scrollbar_padding                     !< ScrollbarPadding.
   real(c_float)   :: grab_min_size                         !< GrabMinSize.
   real(c_float)   :: grab_rounding                         !< GrabRounding.
   real(c_float)   :: log_slider_deadzone                   !< LogSliderDeadzone.
   real(c_float)   :: image_rounding                        !< ImageRounding.
   real(c_float)   :: image_border_size                     !< ImageBorderSize.
   real(c_float)   :: tab_rounding                          !< TabRounding.
   real(c_float)   :: tab_border_size                       !< TabBorderSize.
   real(c_float)   :: tab_min_width_base                    !< TabMinWidthBase.
   real(c_float)   :: tab_min_width_shrink                  !< TabMinWidthShrink.
   real(c_float)   :: tab_close_button_min_width_selected   !< TabCloseButtonMinWidthSelected.
   real(c_float)   :: tab_close_button_min_width_unselected !< TabCloseButtonMinWidthUnselected.
   real(c_float)   :: tab_bar_border_size                   !< TabBarBorderSize.
   real(c_float)   :: tab_bar_overline_size                 !< TabBarOverlineSize.
   real(c_float)   :: table_angled_headers_angle            !< TableAngledHeadersAngle.
   real(c_float)   :: table_angled_headers_text_align(2)    !< TableAngledHeadersTextAlign.
   integer(c_int)  :: tree_lines_flags                      !< TreeLinesFlags.
   real(c_float)   :: tree_lines_size                       !< TreeLinesSize.
   real(c_float)   :: tree_lines_rounding                   !< TreeLinesRounding.
   real(c_float)   :: menu_item_rounding                    !< MenuItemRounding.
   real(c_float)   :: selectable_rounding                   !< SelectableRounding.
   real(c_float)   :: drag_drop_target_rounding             !< DragDropTargetRounding.
   real(c_float)   :: drag_drop_target_border_size          !< DragDropTargetBorderSize.
   real(c_float)   :: drag_drop_target_padding              !< DragDropTargetPadding.
   real(c_float)   :: color_marker_size                     !< ColorMarkerSize.
   integer(c_int)  :: color_button_position                 !< ColorButtonPosition.
   real(c_float)   :: button_text_align(2)                  !< ButtonTextAlign.
   real(c_float)   :: selectable_text_align(2)              !< SelectableTextAlign.
   real(c_float)   :: input_text_cursor_size                !< InputTextCursorSize.
   real(c_float)   :: separator_size                        !< SeparatorSize.
   real(c_float)   :: separator_text_border_size            !< SeparatorTextBorderSize.
   real(c_float)   :: separator_text_align(2)               !< SeparatorTextAlign.
   real(c_float)   :: separator_text_padding(2)             !< SeparatorTextPadding.
   real(c_float)   :: display_window_padding(2)             !< DisplayWindowPadding.
   real(c_float)   :: display_safe_area_padding(2)          !< DisplaySafeAreaPadding.
   logical(c_bool) :: docking_node_has_close_button         !< DockingNodeHasCloseButton.
   real(c_float)   :: docking_separator_size                !< DockingSeparatorSize.
   real(c_float)   :: mouse_cursor_scale                    !< MouseCursorScale.
   real(c_float)   :: symbol_arrow_size_factor(2)           !< SymbolArrowSizeFactor.
   real(c_float)   :: symbol_arrow_thickness_factor         !< SymbolArrowThicknessFactor.
   logical(c_bool) :: anti_aliased_lines                    !< AntiAliasedLines.
   logical(c_bool) :: anti_aliased_line_ends                !< AntiAliasedLineEnds.
   logical(c_bool) :: anti_aliased_fill                     !< AntiAliasedFill.
   real(c_float)   :: curve_tessellation_max_error          !< CurveTessellationMaxError.
   real(c_float)   :: circle_tessellation_max_error         !< CircleTessellationMaxError.
   real(c_float)   :: colors(4, 0:UI_COL_COUNT - 1)         !< Colors.
   real(c_float)   :: hover_stationary_delay                !< HoverStationaryDelay.
   real(c_float)   :: hover_delay_short                     !< HoverDelayShort.
   real(c_float)   :: hover_delay_normal                    !< HoverDelayNormal.
   integer(c_int)  :: hover_flags_for_tooltip_mouse         !< HoverFlagsForTooltipMouse.
   integer(c_int)  :: hover_flags_for_tooltip_nav           !< HoverFlagsForTooltipNav.
   real(c_float)   :: main_scale                            !< _MainScale.
   real(c_float)   :: next_frame_font_size_base             !< _NextFrameFontSizeBase.
endtype imgui_style_c

contains
   function imgui_style_size() result(bytes)
   !< The mirror's size in bytes (`sizeof(ImGuiStyle)` when the layouts agree).
   integer(c_size_t)   :: bytes !< Size.
   type(imgui_style_c) :: probe !< A value.

   bytes = c_sizeof(probe)
   endfunction imgui_style_size

   subroutine imgui_style_get(s)
   !< The live style (Dear ImGui's current context's) into `s`; `s` untouched without a context.
   type(ui_style), intent(inout) :: s !< Style.
   type(imgui_style_c), pointer  :: p !< The live style.
   type(c_ptr)                   :: cp !< Its address.

   cp = igGetStyle()
   if (.not. c_associated(cp)) return
   call c_f_pointer(cp, p)
   s%font_size_base = p%font_size_base
   s%font_scale_main = p%font_scale_main
   s%font_scale_dpi = p%font_scale_dpi
   s%alpha = p%alpha
   s%disabled_alpha = p%disabled_alpha
   s%window_padding = p%window_padding
   s%window_rounding = p%window_rounding
   s%window_border_size = p%window_border_size
   s%window_border_hover_padding = p%window_border_hover_padding
   s%window_min_size = p%window_min_size
   s%window_title_align = p%window_title_align
   s%window_menu_button_position = int(p%window_menu_button_position, int32)
   s%child_rounding = p%child_rounding
   s%child_border_size = p%child_border_size
   s%popup_rounding = p%popup_rounding
   s%popup_border_size = p%popup_border_size
   s%frame_padding = p%frame_padding
   s%frame_rounding = p%frame_rounding
   s%frame_border_size = p%frame_border_size
   s%item_spacing = p%item_spacing
   s%item_inner_spacing = p%item_inner_spacing
   s%cell_padding = p%cell_padding
   s%touch_extra_padding = p%touch_extra_padding
   s%indent_spacing = p%indent_spacing
   s%columns_min_spacing = p%columns_min_spacing
   s%scrollbar_size = p%scrollbar_size
   s%scrollbar_rounding = p%scrollbar_rounding
   s%scrollbar_padding = p%scrollbar_padding
   s%grab_min_size = p%grab_min_size
   s%grab_rounding = p%grab_rounding
   s%log_slider_deadzone = p%log_slider_deadzone
   s%image_rounding = p%image_rounding
   s%image_border_size = p%image_border_size
   s%tab_rounding = p%tab_rounding
   s%tab_border_size = p%tab_border_size
   s%tab_min_width_base = p%tab_min_width_base
   s%tab_min_width_shrink = p%tab_min_width_shrink
   s%tab_close_button_min_width_selected = p%tab_close_button_min_width_selected
   s%tab_close_button_min_width_unselected = p%tab_close_button_min_width_unselected
   s%tab_bar_border_size = p%tab_bar_border_size
   s%tab_bar_overline_size = p%tab_bar_overline_size
   s%table_angled_headers_angle = p%table_angled_headers_angle
   s%table_angled_headers_text_align = p%table_angled_headers_text_align
   s%tree_lines_flags = int(p%tree_lines_flags, int32)
   s%tree_lines_size = p%tree_lines_size
   s%tree_lines_rounding = p%tree_lines_rounding
   s%menu_item_rounding = p%menu_item_rounding
   s%selectable_rounding = p%selectable_rounding
   s%drag_drop_target_rounding = p%drag_drop_target_rounding
   s%drag_drop_target_border_size = p%drag_drop_target_border_size
   s%drag_drop_target_padding = p%drag_drop_target_padding
   s%color_marker_size = p%color_marker_size
   s%color_button_position = int(p%color_button_position, int32)
   s%button_text_align = p%button_text_align
   s%selectable_text_align = p%selectable_text_align
   s%input_text_cursor_size = p%input_text_cursor_size
   s%separator_size = p%separator_size
   s%separator_text_border_size = p%separator_text_border_size
   s%separator_text_align = p%separator_text_align
   s%separator_text_padding = p%separator_text_padding
   s%display_window_padding = p%display_window_padding
   s%display_safe_area_padding = p%display_safe_area_padding
   s%docking_node_has_close_button = logical(p%docking_node_has_close_button)
   s%docking_separator_size = p%docking_separator_size
   s%mouse_cursor_scale = p%mouse_cursor_scale
   s%symbol_arrow_size_factor = p%symbol_arrow_size_factor
   s%symbol_arrow_thickness_factor = p%symbol_arrow_thickness_factor
   s%anti_aliased_lines = logical(p%anti_aliased_lines)
   s%anti_aliased_line_ends = logical(p%anti_aliased_line_ends)
   s%anti_aliased_fill = logical(p%anti_aliased_fill)
   s%curve_tessellation_max_error = p%curve_tessellation_max_error
   s%circle_tessellation_max_error = p%circle_tessellation_max_error
   s%colors = p%colors
   s%hover_stationary_delay = p%hover_stationary_delay
   s%hover_delay_short = p%hover_delay_short
   s%hover_delay_normal = p%hover_delay_normal
   s%hover_flags_for_tooltip_mouse = int(p%hover_flags_for_tooltip_mouse, int32)
   s%hover_flags_for_tooltip_nav = int(p%hover_flags_for_tooltip_nav, int32)
   s%main_scale = p%main_scale
   s%next_frame_font_size_base = p%next_frame_font_size_base
   endsubroutine imgui_style_get

   subroutine imgui_style_get_field(s, i, live)
   !< The field of index `i` (`style_var_index`'s, 1 to `UI_STYLE_VARS`) of the live style into `s`, as
   !< `imgui_style_get` copies it, the other fields untouched: a by-name read copies one field, not the whole style.
   !< `s` untouched without a context or for an index out of range; `live` tells whether there is a context.
   type(ui_style), intent(inout) :: s    !< Style.
   integer(int32), intent(in)    :: i    !< Field.
   logical,        intent(out)   :: live !< A context (the live style read).
   type(imgui_style_c), pointer  :: p    !< The live style.
   type(c_ptr)                   :: cp   !< Its address.

   cp = igGetStyle()
   live = c_associated(cp)
   if (.not. live) return
   call c_f_pointer(cp, p)
   select case (i)
   case (1)
      s%alpha = p%alpha
   case (2)
      s%disabled_alpha = p%disabled_alpha
   case (3)
      s%window_padding = p%window_padding
   case (4)
      s%window_rounding = p%window_rounding
   case (5)
      s%window_border_size = p%window_border_size
   case (6)
      s%window_border_hover_padding = p%window_border_hover_padding
   case (7)
      s%window_min_size = p%window_min_size
   case (8)
      s%window_title_align = p%window_title_align
   case (9)
      s%window_menu_button_position = int(p%window_menu_button_position, int32)
   case (10)
      s%child_rounding = p%child_rounding
   case (11)
      s%child_border_size = p%child_border_size
   case (12)
      s%popup_rounding = p%popup_rounding
   case (13)
      s%popup_border_size = p%popup_border_size
   case (14)
      s%frame_padding = p%frame_padding
   case (15)
      s%frame_rounding = p%frame_rounding
   case (16)
      s%frame_border_size = p%frame_border_size
   case (17)
      s%item_spacing = p%item_spacing
   case (18)
      s%item_inner_spacing = p%item_inner_spacing
   case (19)
      s%cell_padding = p%cell_padding
   case (20)
      s%touch_extra_padding = p%touch_extra_padding
   case (21)
      s%indent_spacing = p%indent_spacing
   case (22)
      s%columns_min_spacing = p%columns_min_spacing
   case (23)
      s%scrollbar_size = p%scrollbar_size
   case (24)
      s%scrollbar_rounding = p%scrollbar_rounding
   case (25)
      s%scrollbar_padding = p%scrollbar_padding
   case (26)
      s%grab_min_size = p%grab_min_size
   case (27)
      s%grab_rounding = p%grab_rounding
   case (28)
      s%log_slider_deadzone = p%log_slider_deadzone
   case (29)
      s%image_rounding = p%image_rounding
   case (30)
      s%image_border_size = p%image_border_size
   case (31)
      s%tab_rounding = p%tab_rounding
   case (32)
      s%tab_border_size = p%tab_border_size
   case (33)
      s%tab_min_width_base = p%tab_min_width_base
   case (34)
      s%tab_min_width_shrink = p%tab_min_width_shrink
   case (35)
      s%tab_close_button_min_width_selected = p%tab_close_button_min_width_selected
   case (36)
      s%tab_close_button_min_width_unselected = p%tab_close_button_min_width_unselected
   case (37)
      s%tab_bar_border_size = p%tab_bar_border_size
   case (38)
      s%tab_bar_overline_size = p%tab_bar_overline_size
   case (39)
      s%table_angled_headers_angle = p%table_angled_headers_angle
   case (40)
      s%table_angled_headers_text_align = p%table_angled_headers_text_align
   case (41)
      s%tree_lines_flags = int(p%tree_lines_flags, int32)
   case (42)
      s%tree_lines_size = p%tree_lines_size
   case (43)
      s%tree_lines_rounding = p%tree_lines_rounding
   case (44)
      s%menu_item_rounding = p%menu_item_rounding
   case (45)
      s%selectable_rounding = p%selectable_rounding
   case (46)
      s%drag_drop_target_rounding = p%drag_drop_target_rounding
   case (47)
      s%drag_drop_target_border_size = p%drag_drop_target_border_size
   case (48)
      s%drag_drop_target_padding = p%drag_drop_target_padding
   case (49)
      s%color_marker_size = p%color_marker_size
   case (50)
      s%color_button_position = int(p%color_button_position, int32)
   case (51)
      s%button_text_align = p%button_text_align
   case (52)
      s%selectable_text_align = p%selectable_text_align
   case (53)
      s%input_text_cursor_size = p%input_text_cursor_size
   case (54)
      s%separator_size = p%separator_size
   case (55)
      s%separator_text_border_size = p%separator_text_border_size
   case (56)
      s%separator_text_align = p%separator_text_align
   case (57)
      s%separator_text_padding = p%separator_text_padding
   case (58)
      s%display_window_padding = p%display_window_padding
   case (59)
      s%display_safe_area_padding = p%display_safe_area_padding
   case (60)
      s%docking_node_has_close_button = logical(p%docking_node_has_close_button)
   case (61)
      s%docking_separator_size = p%docking_separator_size
   case (62)
      s%mouse_cursor_scale = p%mouse_cursor_scale
   case (63)
      s%symbol_arrow_size_factor = p%symbol_arrow_size_factor
   case (64)
      s%symbol_arrow_thickness_factor = p%symbol_arrow_thickness_factor
   case (65)
      s%anti_aliased_lines = logical(p%anti_aliased_lines)
   case (66)
      s%anti_aliased_line_ends = logical(p%anti_aliased_line_ends)
   case (67)
      s%anti_aliased_fill = logical(p%anti_aliased_fill)
   case (68)
      s%curve_tessellation_max_error = p%curve_tessellation_max_error
   case (69)
      s%circle_tessellation_max_error = p%circle_tessellation_max_error
   case (70)
      s%hover_stationary_delay = p%hover_stationary_delay
   case (71)
      s%hover_delay_short = p%hover_delay_short
   case (72)
      s%hover_delay_normal = p%hover_delay_normal
   case (73)
      s%hover_flags_for_tooltip_mouse = int(p%hover_flags_for_tooltip_mouse, int32)
   case (74)
      s%hover_flags_for_tooltip_nav = int(p%hover_flags_for_tooltip_nav, int32)
   endselect
   endsubroutine imgui_style_get_field

   subroutine imgui_style_put(s)
   !< `s` made the live style (`ImGui::GetStyle() = s`); nothing without a context.
   type(ui_style), intent(in)   :: s  !< Style.
   type(imgui_style_c), pointer :: p  !< The live style.
   type(c_ptr)                  :: cp !< Its address.

   cp = igGetStyle()
   if (.not. c_associated(cp)) return
   call c_f_pointer(cp, p)
   p%font_size_base = s%font_size_base
   p%font_scale_main = s%font_scale_main
   p%font_scale_dpi = s%font_scale_dpi
   p%alpha = s%alpha
   p%disabled_alpha = s%disabled_alpha
   p%window_padding = s%window_padding
   p%window_rounding = s%window_rounding
   p%window_border_size = s%window_border_size
   p%window_border_hover_padding = s%window_border_hover_padding
   p%window_min_size = s%window_min_size
   p%window_title_align = s%window_title_align
   p%window_menu_button_position = int(s%window_menu_button_position, c_int)
   p%child_rounding = s%child_rounding
   p%child_border_size = s%child_border_size
   p%popup_rounding = s%popup_rounding
   p%popup_border_size = s%popup_border_size
   p%frame_padding = s%frame_padding
   p%frame_rounding = s%frame_rounding
   p%frame_border_size = s%frame_border_size
   p%item_spacing = s%item_spacing
   p%item_inner_spacing = s%item_inner_spacing
   p%cell_padding = s%cell_padding
   p%touch_extra_padding = s%touch_extra_padding
   p%indent_spacing = s%indent_spacing
   p%columns_min_spacing = s%columns_min_spacing
   p%scrollbar_size = s%scrollbar_size
   p%scrollbar_rounding = s%scrollbar_rounding
   p%scrollbar_padding = s%scrollbar_padding
   p%grab_min_size = s%grab_min_size
   p%grab_rounding = s%grab_rounding
   p%log_slider_deadzone = s%log_slider_deadzone
   p%image_rounding = s%image_rounding
   p%image_border_size = s%image_border_size
   p%tab_rounding = s%tab_rounding
   p%tab_border_size = s%tab_border_size
   p%tab_min_width_base = s%tab_min_width_base
   p%tab_min_width_shrink = s%tab_min_width_shrink
   p%tab_close_button_min_width_selected = s%tab_close_button_min_width_selected
   p%tab_close_button_min_width_unselected = s%tab_close_button_min_width_unselected
   p%tab_bar_border_size = s%tab_bar_border_size
   p%tab_bar_overline_size = s%tab_bar_overline_size
   p%table_angled_headers_angle = s%table_angled_headers_angle
   p%table_angled_headers_text_align = s%table_angled_headers_text_align
   p%tree_lines_flags = int(s%tree_lines_flags, c_int)
   p%tree_lines_size = s%tree_lines_size
   p%tree_lines_rounding = s%tree_lines_rounding
   p%menu_item_rounding = s%menu_item_rounding
   p%selectable_rounding = s%selectable_rounding
   p%drag_drop_target_rounding = s%drag_drop_target_rounding
   p%drag_drop_target_border_size = s%drag_drop_target_border_size
   p%drag_drop_target_padding = s%drag_drop_target_padding
   p%color_marker_size = s%color_marker_size
   p%color_button_position = int(s%color_button_position, c_int)
   p%button_text_align = s%button_text_align
   p%selectable_text_align = s%selectable_text_align
   p%input_text_cursor_size = s%input_text_cursor_size
   p%separator_size = s%separator_size
   p%separator_text_border_size = s%separator_text_border_size
   p%separator_text_align = s%separator_text_align
   p%separator_text_padding = s%separator_text_padding
   p%display_window_padding = s%display_window_padding
   p%display_safe_area_padding = s%display_safe_area_padding
   p%docking_node_has_close_button = logical(s%docking_node_has_close_button, c_bool)
   p%docking_separator_size = s%docking_separator_size
   p%mouse_cursor_scale = s%mouse_cursor_scale
   p%symbol_arrow_size_factor = s%symbol_arrow_size_factor
   p%symbol_arrow_thickness_factor = s%symbol_arrow_thickness_factor
   p%anti_aliased_lines = logical(s%anti_aliased_lines, c_bool)
   p%anti_aliased_line_ends = logical(s%anti_aliased_line_ends, c_bool)
   p%anti_aliased_fill = logical(s%anti_aliased_fill, c_bool)
   p%curve_tessellation_max_error = s%curve_tessellation_max_error
   p%circle_tessellation_max_error = s%circle_tessellation_max_error
   p%colors = s%colors
   p%hover_stationary_delay = s%hover_stationary_delay
   p%hover_delay_short = s%hover_delay_short
   p%hover_delay_normal = s%hover_delay_normal
   p%hover_flags_for_tooltip_mouse = int(s%hover_flags_for_tooltip_mouse, c_int)
   p%hover_flags_for_tooltip_nav = int(s%hover_flags_for_tooltip_nav, c_int)
   p%main_scale = s%main_scale
   p%next_frame_font_size_base = s%next_frame_font_size_base
   endsubroutine imgui_style_put
endmodule figure_style_imgui
