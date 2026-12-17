!< figure_core_controls, implementation B of the seam: buttons, check boxes, colour pickers, selectables, tooltips, links.
module figure_core_controls
!< figure_core_controls, implementation B of the seam: buttons, check boxes, colour pickers, selectables, tooltips, links.
!<
!< szaghi/figure#15 G3 H9 (K11): the same module name and public interface as implementation A
!< (v0.9.0's src/paths/imgui/core/figure_core_controls.F90), each procedure Dear ImGui's call of A as implementation B's
!< procedure of the same name over the seam's context (figure_core_state's `cs_ctx`): figure_ui_widgets' `ui_button`,
!< `ui_separator_text`; figure_ui_widgets_basic's `ui_checkbox`, `ui_selectable`, `ui_progress_bar`, `ui_image`;
!< figure_ui_widgets_color's `ui_color_picker4`; figure_ui_window's tooltips; figure_ui_widgets_figure's `ui_text_link`,
!< `ui_text_link_open_url`. Labels are passed as Fortran strings (no NUL-terminated copies, no allocation).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, real32, real64
use figure_core_state, only : cs_ctx
use figure_im_types, only : im_texture_ref
use figure_ui_widgets, only : ui_button, ui_separator_text
use figure_ui_widgets_basic, only : ui_checkbox, ui_image, ui_progress_bar, ui_selectable
use figure_ui_widgets_color, only : ui_color_picker4
use figure_ui_widgets_figure, only : ui_text_link, ui_text_link_open_url
use figure_ui_window, only : ui_begin_item_tooltip, ui_begin_tooltip, ui_end_tooltip

implicit none
private
public :: core_button_size, core_checkbox, core_color_picker4, core_selectable
public :: core_tooltip_begin, core_item_tooltip_begin, core_tooltip_end
public :: core_text_link, core_text_link_url, core_progress_bar, core_separator_text, core_image

contains
   recursive function core_button_size(label, w, h) result(pressed)
   !< `Button(label, ImVec2(w, h))`: a button, 0 in a dimension fitting its label.
   character(len=*), intent(in)          :: label   !< Label.
   real(real64),     intent(in)          :: w, h    !< Size [pixels] (0: the label's).
   logical                               :: pressed !< Clicked this frame.

   pressed = ui_button(cs_ctx, label, real(w, c_float), real(h, c_float))
   endfunction core_button_size

   recursive function core_checkbox(label, value) result(changed)
   !< `Checkbox(label, &value)`: a check box bound to `value`.
   character(len=*), intent(in)          :: label   !< Label.
   logical,          intent(inout)       :: value   !< Value.
   logical                               :: changed !< Toggled this frame.

   changed = ui_checkbox(cs_ctx, label, value)
   endfunction core_checkbox

   recursive function core_color_picker4(label, rgba, flags) result(changed)
   !< `ColorPicker4(label, rgba, flags, NULL)`.
   character(len=*),     intent(in)    :: label   !< Label.
   real(real32), target, intent(inout) :: rgba(4) !< Colour (as floats).
   integer(int32),       intent(in)    :: flags   !< `ImGuiColorEditFlags`.
   logical                             :: changed !< Changed.

   changed = ui_color_picker4(cs_ctx, label, rgba, flags)
   endfunction core_color_picker4

   recursive function core_selectable(label, selected) result(clicked)
   !< `Selectable(label, selected, 0, ImVec2(0, 0))`: a line of a list, highlighted when `selected`.
   character(len=*), intent(in) :: label    !< Label (also its id).
   logical,          intent(in) :: selected !< Highlighted.
   logical                      :: clicked  !< Clicked this frame.

   clicked = ui_selectable(cs_ctx, label, selected, 0_int32, 0.0_c_float, 0.0_c_float)
   endfunction core_selectable

   recursive function core_tooltip_begin() result(shown)
   !< `BeginTooltip`; `core_tooltip_end` after it, when true.
   logical :: shown !< The tooltip is being declared.

   shown = ui_begin_tooltip(cs_ctx)
   endfunction core_tooltip_begin

   recursive function core_item_tooltip_begin() result(shown)
   !< `BeginItemTooltip`: true while the last item is hovered past the tooltip's delay; `core_tooltip_end` after it,
   !< when true.
   logical :: shown !< The tooltip is being declared.

   shown = ui_begin_item_tooltip(cs_ctx)
   endfunction core_item_tooltip_begin

   recursive subroutine core_tooltip_end()
   !< `EndTooltip`.

   call ui_end_tooltip(cs_ctx)
   endsubroutine core_tooltip_end

   recursive function core_text_link(label) result(clicked)
   !< `TextLink(label)`.
   character(len=*), intent(in) :: label   !< Label (also its id).
   logical                      :: clicked !< Clicked this frame.

   clicked = ui_text_link(cs_ctx, label)
   endfunction core_text_link

   recursive subroutine core_text_link_url(label, url)
   !< `TextLinkOpenURL(label, url)`: a link opening `url` when clicked.
   character(len=*), intent(in)                       :: label !< Label (also its id).
   character(len=*), intent(in)                       :: url   !< The address.

   if (ui_text_link_open_url(cs_ctx, label, url)) continue
   endsubroutine core_text_link_url

   recursive subroutine core_progress_bar(fraction, width, label)
   !< `ProgressBar(fraction, ImVec2(width, 0), label)`: `fraction` < 0 is Dear ImGui's indeterminate form, `width` <
   !< 0 up to that distance from the right edge (-FLT_MIN: the width left); no `label`: the percentage.
   real(real64),     intent(in)           :: fraction !< Done, in [0, 1].
   real(real64),     intent(in)           :: width    !< Width [pixels].
   character(len=*), intent(in), optional :: label    !< Text over the bar.

   call ui_progress_bar(cs_ctx, real(fraction, c_float), real(width, c_float), 0.0_c_float, label)
   endsubroutine core_progress_bar

   recursive subroutine core_separator_text(label)
   !< `SeparatorText(label)`.
   character(len=*), intent(in) :: label !< Text of the separator.

   call ui_separator_text(cs_ctx, label)
   endsubroutine core_separator_text

   recursive subroutine core_image(tex, w, h)
   !< `Image(tex, ImVec2(w, h), ImVec2(0, 0), ImVec2(1, 1))`: a texture, its first row at the top.
   type(im_texture_ref), intent(in) :: tex  !< Texture (figure_texture's `texture_ref`).
   real(real64),         intent(in) :: w, h !< Size [pixels].

   call ui_image(cs_ctx, tex%TexData, tex%TexID, real(w, c_float), real(h, c_float), [0.0_c_float, 0.0_c_float], &
                 [1.0_c_float, 1.0_c_float])
   endsubroutine core_image
endmodule figure_core_controls
