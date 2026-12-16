!< figure_core_style, the core's live style: read into and written from a `ui_style` (the style engine's commit).
module figure_core_style
!< figure_core_style, the core's live style: read into and written from a `ui_style` (the style engine's commit).
!<
!< szaghi/figure#15 G3 H9, implementation B of the seam (src/paths/fortran/core/seam/): A's public interface
!< (src/paths/core_a/figure_core_style.F90) over the context's style (figure_core_state's `cs_ctx%style`, a `ui_style`,
!< the type the style engine computes on): `core_style_get` copies it (`s = ctx%style`), `core_style_get_field` one
!< field of it by the style engine's index (the fields A's figure_style_imgui reads by index, in the same order),
!< `core_style_put` makes `s` the live style (`ctx%style = s`). Without a context nothing is read nor written. No
!< procedure allocates.
use, intrinsic :: iso_fortran_env, only : int32
use figure_core_state, only : cs_ctx
use figure_ui_style, only : ui_style

implicit none
private
public :: core_style_get, core_style_get_field, core_style_put

contains
   subroutine core_style_get(s)
   !< The live style (the current context's) into `s`; `s` untouched without a context. A: `ImGui::GetStyle()`. B:
   !< `s = ctx%style`.
   type(ui_style), intent(inout) :: s !< Style.

   if (.not. allocated(cs_ctx)) return
   s = cs_ctx%style
   endsubroutine core_style_get

   subroutine core_style_get_field(s, i, live)
   !< The field of index `i` (figure_style_engine's `style_var_index`, 1 to `UI_STYLE_VARS`) of the live style into `s`,
   !< as `core_style_get` copies it, the other fields untouched; `s` untouched without a context or for an index out of
   !< range; `live` tells whether there is a context. B: the one field's copy from `ctx%style`.
   type(ui_style), intent(inout) :: s    !< Style.
   integer(int32), intent(in)    :: i    !< Field.
   logical,        intent(out)   :: live !< A context (the live style read).

   live = allocated(cs_ctx)
   if (.not. live) return
   select case (i)
   case (1)
      s%alpha = cs_ctx%style%alpha
   case (2)
      s%disabled_alpha = cs_ctx%style%disabled_alpha
   case (3)
      s%window_padding = cs_ctx%style%window_padding
   case (4)
      s%window_rounding = cs_ctx%style%window_rounding
   case (5)
      s%window_border_size = cs_ctx%style%window_border_size
   case (6)
      s%window_border_hover_padding = cs_ctx%style%window_border_hover_padding
   case (7)
      s%window_min_size = cs_ctx%style%window_min_size
   case (8)
      s%window_title_align = cs_ctx%style%window_title_align
   case (9)
      s%window_menu_button_position = cs_ctx%style%window_menu_button_position
   case (10)
      s%child_rounding = cs_ctx%style%child_rounding
   case (11)
      s%child_border_size = cs_ctx%style%child_border_size
   case (12)
      s%popup_rounding = cs_ctx%style%popup_rounding
   case (13)
      s%popup_border_size = cs_ctx%style%popup_border_size
   case (14)
      s%frame_padding = cs_ctx%style%frame_padding
   case (15)
      s%frame_rounding = cs_ctx%style%frame_rounding
   case (16)
      s%frame_border_size = cs_ctx%style%frame_border_size
   case (17)
      s%item_spacing = cs_ctx%style%item_spacing
   case (18)
      s%item_inner_spacing = cs_ctx%style%item_inner_spacing
   case (19)
      s%cell_padding = cs_ctx%style%cell_padding
   case (20)
      s%touch_extra_padding = cs_ctx%style%touch_extra_padding
   case (21)
      s%indent_spacing = cs_ctx%style%indent_spacing
   case (22)
      s%columns_min_spacing = cs_ctx%style%columns_min_spacing
   case (23)
      s%scrollbar_size = cs_ctx%style%scrollbar_size
   case (24)
      s%scrollbar_rounding = cs_ctx%style%scrollbar_rounding
   case (25)
      s%scrollbar_padding = cs_ctx%style%scrollbar_padding
   case (26)
      s%grab_min_size = cs_ctx%style%grab_min_size
   case (27)
      s%grab_rounding = cs_ctx%style%grab_rounding
   case (28)
      s%log_slider_deadzone = cs_ctx%style%log_slider_deadzone
   case (29)
      s%image_rounding = cs_ctx%style%image_rounding
   case (30)
      s%image_border_size = cs_ctx%style%image_border_size
   case (31)
      s%tab_rounding = cs_ctx%style%tab_rounding
   case (32)
      s%tab_border_size = cs_ctx%style%tab_border_size
   case (33)
      s%tab_min_width_base = cs_ctx%style%tab_min_width_base
   case (34)
      s%tab_min_width_shrink = cs_ctx%style%tab_min_width_shrink
   case (35)
      s%tab_close_button_min_width_selected = cs_ctx%style%tab_close_button_min_width_selected
   case (36)
      s%tab_close_button_min_width_unselected = cs_ctx%style%tab_close_button_min_width_unselected
   case (37)
      s%tab_bar_border_size = cs_ctx%style%tab_bar_border_size
   case (38)
      s%tab_bar_overline_size = cs_ctx%style%tab_bar_overline_size
   case (39)
      s%table_angled_headers_angle = cs_ctx%style%table_angled_headers_angle
   case (40)
      s%table_angled_headers_text_align = cs_ctx%style%table_angled_headers_text_align
   case (41)
      s%tree_lines_flags = cs_ctx%style%tree_lines_flags
   case (42)
      s%tree_lines_size = cs_ctx%style%tree_lines_size
   case (43)
      s%tree_lines_rounding = cs_ctx%style%tree_lines_rounding
   case (44)
      s%menu_item_rounding = cs_ctx%style%menu_item_rounding
   case (45)
      s%selectable_rounding = cs_ctx%style%selectable_rounding
   case (46)
      s%drag_drop_target_rounding = cs_ctx%style%drag_drop_target_rounding
   case (47)
      s%drag_drop_target_border_size = cs_ctx%style%drag_drop_target_border_size
   case (48)
      s%drag_drop_target_padding = cs_ctx%style%drag_drop_target_padding
   case (49)
      s%color_marker_size = cs_ctx%style%color_marker_size
   case (50)
      s%color_button_position = cs_ctx%style%color_button_position
   case (51)
      s%button_text_align = cs_ctx%style%button_text_align
   case (52)
      s%selectable_text_align = cs_ctx%style%selectable_text_align
   case (53)
      s%input_text_cursor_size = cs_ctx%style%input_text_cursor_size
   case (54)
      s%separator_size = cs_ctx%style%separator_size
   case (55)
      s%separator_text_border_size = cs_ctx%style%separator_text_border_size
   case (56)
      s%separator_text_align = cs_ctx%style%separator_text_align
   case (57)
      s%separator_text_padding = cs_ctx%style%separator_text_padding
   case (58)
      s%display_window_padding = cs_ctx%style%display_window_padding
   case (59)
      s%display_safe_area_padding = cs_ctx%style%display_safe_area_padding
   case (60)
      s%docking_node_has_close_button = cs_ctx%style%docking_node_has_close_button
   case (61)
      s%docking_separator_size = cs_ctx%style%docking_separator_size
   case (62)
      s%mouse_cursor_scale = cs_ctx%style%mouse_cursor_scale
   case (63)
      s%symbol_arrow_size_factor = cs_ctx%style%symbol_arrow_size_factor
   case (64)
      s%symbol_arrow_thickness_factor = cs_ctx%style%symbol_arrow_thickness_factor
   case (65)
      s%anti_aliased_lines = cs_ctx%style%anti_aliased_lines
   case (66)
      s%anti_aliased_line_ends = cs_ctx%style%anti_aliased_line_ends
   case (67)
      s%anti_aliased_fill = cs_ctx%style%anti_aliased_fill
   case (68)
      s%curve_tessellation_max_error = cs_ctx%style%curve_tessellation_max_error
   case (69)
      s%circle_tessellation_max_error = cs_ctx%style%circle_tessellation_max_error
   case (70)
      s%hover_stationary_delay = cs_ctx%style%hover_stationary_delay
   case (71)
      s%hover_delay_short = cs_ctx%style%hover_delay_short
   case (72)
      s%hover_delay_normal = cs_ctx%style%hover_delay_normal
   case (73)
      s%hover_flags_for_tooltip_mouse = cs_ctx%style%hover_flags_for_tooltip_mouse
   case (74)
      s%hover_flags_for_tooltip_nav = cs_ctx%style%hover_flags_for_tooltip_nav
   endselect
   endsubroutine core_style_get_field

   subroutine core_style_put(s)
   !< `s` made the live style; nothing without a context. A: `ImGui::GetStyle() = s`. B: `ctx%style = s`.
   type(ui_style), intent(in) :: s !< Style.

   if (.not. allocated(cs_ctx)) return
   cs_ctx%style = s
   endsubroutine core_style_put
endmodule figure_core_style
