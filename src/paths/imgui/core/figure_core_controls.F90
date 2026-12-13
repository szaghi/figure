!< figure_core_controls, the core's buttons, check boxes, colour pickers, selectables, tooltips, links and images.
module figure_core_controls
!< figure_core_controls, the core's buttons, check boxes, colour pickers, selectables, tooltips, links and images.
!<
!< szaghi/figure#15 G3 H9 (K11), implementation A (over Dear ImGui, through cimgui, with no behaviour of its own): what
!< src/lib's figure_imgui and figure_process ask of the core about Dear ImGui's own widgets, each procedure the one Dear
!< ImGui call src/lib made before, with the same arguments: a button of a given size (`core_button_size`), a check box
!< (`core_checkbox`), a colour picker drawn in place (`core_color_picker4`), a line of a list (`core_selectable`),
!< tooltips (`core_tooltip_begin`, `core_item_tooltip_begin`, `core_tooltip_end`), links (`core_text_link`,
!< `core_text_link_url`), a progress bar (`core_progress_bar`), a separator with a text (`core_separator_text`) and an
!< image (`core_image`).
!<
!< The labels of the widgets drawn on every frame (buttons, check boxes) go to Dear ImGui through a fixed buffer
!< (figure_base's `cstr_fix`, no allocation) up to `CSTR_ROOM` characters, as src/lib did. Sizes are `real(real64)`
!< [pixels], given to Dear ImGui in single precision. Kept beside figure_core (one module per subject, as
!< figure_core_scope): implementation B of the core provides the same names (core/seam/figure_core_controls.F90)
!< when the Fortran path moves to it.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_float, c_int, c_loc, c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real32, real64
use figure_base, only : cstr, cstr_fix, CSTR_ROOM
use figure_cimgui, only : im_texture_ref, im_vec2, igBeginItemTooltip, igBeginTooltip, igButton, igCheckbox,          &
                          igColorPicker4, igEndTooltip, igImage, igProgressBar, igSelectable_Bool, igSeparatorText,   &
                          igTextLink, igTextLinkOpenURL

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
   character(kind=c_char, len=CSTR_ROOM) :: cl      !< `label` NUL-terminated (no allocation).

   if (len(label) < CSTR_ROOM) then
      call cstr_fix(label, cl)
      pressed = logical(igButton(cl, im_vec2(real(w, c_float), real(h, c_float))))
   else
      pressed = logical(igButton(cstr(label), im_vec2(real(w, c_float), real(h, c_float))))
   endif
   endfunction core_button_size

   recursive function core_checkbox(label, value) result(changed)
   !< `Checkbox(label, &value)`: a check box bound to `value`.
   character(len=*), intent(in)          :: label   !< Label.
   logical,          intent(inout)       :: value   !< Value.
   logical                               :: changed !< Toggled this frame.
   logical(c_bool), target               :: v       !< C copy of `value`.
   character(kind=c_char, len=CSTR_ROOM) :: cl      !< `label` NUL-terminated (no allocation).

   v = logical(value, c_bool)
   if (len(label) < CSTR_ROOM) then
      call cstr_fix(label, cl)
      changed = logical(igCheckbox(cl, c_loc(v)))
   else
      changed = logical(igCheckbox(cstr(label), c_loc(v)))
   endif
   value = logical(v)
   endfunction core_checkbox

   recursive function core_color_picker4(label, rgba, flags) result(changed)
   !< `ColorPicker4(label, rgba, flags, NULL)`.
   character(len=*),     intent(in)    :: label   !< Label.
   real(real32), target, intent(inout) :: rgba(4) !< Colour (as floats).
   integer(int32),       intent(in)    :: flags   !< `ImGuiColorEditFlags`.
   logical                             :: changed !< Changed.

   changed = logical(igColorPicker4(cstr(label), c_loc(rgba), int(flags, c_int), c_null_ptr))
   endfunction core_color_picker4

   recursive function core_selectable(label, selected) result(clicked)
   !< `Selectable(label, selected, 0, ImVec2(0, 0))`: a line of a list, highlighted when `selected`.
   character(len=*), intent(in) :: label    !< Label (also its id).
   logical,          intent(in) :: selected !< Highlighted.
   logical                      :: clicked  !< Clicked this frame.

   clicked = logical(igSelectable_Bool(cstr(label), logical(selected, c_bool), 0_c_int, &
                                       im_vec2(0.0_c_float, 0.0_c_float)))
   endfunction core_selectable

   recursive function core_tooltip_begin() result(shown)
   !< `BeginTooltip`; `core_tooltip_end` after it, when true.
   logical :: shown !< The tooltip is being declared.

   shown = logical(igBeginTooltip())
   endfunction core_tooltip_begin

   recursive function core_item_tooltip_begin() result(shown)
   !< `BeginItemTooltip`: true while the last item is hovered past the tooltip's delay; `core_tooltip_end` after it,
   !< when true.
   logical :: shown !< The tooltip is being declared.

   shown = logical(igBeginItemTooltip())
   endfunction core_item_tooltip_begin

   recursive subroutine core_tooltip_end()
   !< `EndTooltip`.

   call igEndTooltip()
   endsubroutine core_tooltip_end

   recursive function core_text_link(label) result(clicked)
   !< `TextLink(label)`.
   character(len=*), intent(in) :: label   !< Label (also its id).
   logical                      :: clicked !< Clicked this frame.

   clicked = logical(igTextLink(cstr(label)))
   endfunction core_text_link

   recursive subroutine core_text_link_url(label, url)
   !< `TextLinkOpenURL(label, url)`: a link opening `url` when clicked.
   character(len=*), intent(in)                       :: label !< Label (also its id).
   character(len=*), intent(in)                       :: url   !< The address.
   character(kind=c_char, len=1), allocatable, target :: u(:)  !< `url`, NUL-terminated.
   integer                                            :: i     !< Character.

   allocate(u(len(url) + 1))
   do i = 1, len(url)
      u(i) = url(i:i)
   enddo
   u(len(url) + 1) = c_null_char
   if (igTextLinkOpenURL(cstr(label), c_loc(u))) continue
   endsubroutine core_text_link_url

   recursive subroutine core_progress_bar(fraction, width, label)
   !< `ProgressBar(fraction, ImVec2(width, 0), label)`: `fraction` < 0 is Dear ImGui's indeterminate form, `width` <
   !< 0 up to that distance from the right edge (-FLT_MIN: the width left); no `label`: the percentage.
   real(real64),     intent(in)           :: fraction !< Done, in [0, 1].
   real(real64),     intent(in)           :: width    !< Width [pixels].
   character(len=*), intent(in), optional :: label    !< Text over the bar.
   character(kind=c_char, len=:), allocatable, target :: text !< C copy of `label`.
   type(c_ptr)                            :: overlay  !< Label or null.

   overlay = c_null_ptr
   if (present(label)) then
      text = cstr(label)
      overlay = c_loc(text)
   endif
   call igProgressBar(real(fraction, c_float), im_vec2(real(width, c_float), 0.0_c_float), overlay)
   endsubroutine core_progress_bar

   recursive subroutine core_separator_text(label)
   !< `SeparatorText(label)`.
   character(len=*), intent(in) :: label !< Text of the separator.

   call igSeparatorText(cstr(label))
   endsubroutine core_separator_text

   recursive subroutine core_image(tex, w, h)
   !< `Image(tex, ImVec2(w, h), ImVec2(0, 0), ImVec2(1, 1))`: a texture, its first row at the top.
   type(im_texture_ref), intent(in) :: tex  !< Texture (figure_texture's `texture_ref`).
   real(real64),         intent(in) :: w, h !< Size [pixels].

   call igImage(tex, im_vec2(real(w, c_float), real(h, c_float)), im_vec2(0.0_c_float, 0.0_c_float), &
                im_vec2(1.0_c_float, 1.0_c_float))
   endsubroutine core_image
endmodule figure_core_controls
