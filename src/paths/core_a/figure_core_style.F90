!< figure_core_style, the core's live style: read into and written from a `ui_style` (the style engine's commit).
module figure_core_style
!< figure_core_style, the core's live style: read into and written from a `ui_style` (the style engine's commit).
!<
!< szaghi/figure#15 G3 H9, implementation A (src/paths/core_a/, compiled by the Fortran path's modes only: over Dear
!< ImGui's `ImGuiStyle` through figure_style_imgui, with no behaviour of its own). The Fortran path's style engine and
!< font registry (src/paths/fortran/hub/) compute on a plain `ui_style` (figure_ui_style) and meet the core's style here
!< only: `core_style_get` copies the live style into it, `core_style_get_field` one field of it (a read by name),
!< `core_style_put` makes it the live style. Implementation B (fortran/core/seam/) provides the same names over its
!< context's `ctx%style`. No procedure allocates.
use, intrinsic :: iso_fortran_env, only : int32
use figure_style_imgui, only : imgui_style_get, imgui_style_get_field, imgui_style_put
use figure_ui_style, only : ui_style

implicit none
private
public :: core_style_get, core_style_get_field, core_style_put

contains
   subroutine core_style_get(s)
   !< The live style (the current context's) into `s`; `s` untouched without a context. A: `ImGui::GetStyle()`. B:
   !< `s = ctx%style`.
   type(ui_style), intent(inout) :: s !< Style.

   call imgui_style_get(s)
   endsubroutine core_style_get

   subroutine core_style_get_field(s, i, live)
   !< The field of index `i` (figure_style_engine's `style_var_index`, 1 to `UI_STYLE_VARS`) of the live style into `s`,
   !< as `core_style_get` copies it, the other fields untouched; `s` untouched without a context or for an index out of
   !< range; `live` tells whether there is a context. B: the one field's copy from `ctx%style`.
   type(ui_style), intent(inout) :: s    !< Style.
   integer(int32), intent(in)    :: i    !< Field.
   logical,        intent(out)   :: live !< A context (the live style read).

   call imgui_style_get_field(s, i, live)
   endsubroutine core_style_get_field

   subroutine core_style_put(s)
   !< `s` made the live style; nothing without a context. A: `ImGui::GetStyle() = s`. B: `ctx%style = s`.
   type(ui_style), intent(in) :: s !< Style.

   call imgui_style_put(s)
   endsubroutine core_style_put
endmodule figure_core_style
