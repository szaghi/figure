!< figure_core_settings, the seam of a layout's settings text applied (Dear ImGui's ini settings).
module figure_core_settings
!< figure_core_settings, the seam of a layout's settings text applied (Dear ImGui's ini settings).
!<
!< szaghi/figure#15 G3 H9 (S3, R3-5): the application layer's pending layout (figure_app_link) applied before the next
!< frame without the hub's C++. Implementation B (fortran/core/seam/): A's interface (v0.9.0's src/paths/core_a/) over the
!< context of figure_core_state, B's settings (FIGURE's own INI, K8): `ui_settings_clear` then
!< `ui_settings_load_string` (figure_ui_hub's `ui_fig_apply_layout`); a text it refuses leaves the settings cleared,
!< as Dear ImGui's. Nothing without a context.
use figure_core_state, only : cs_ctx
use figure_ui_hub, only : ui_fig_apply_layout

implicit none
private
public :: core_settings_apply

contains
   recursive subroutine core_settings_apply(text)
   !< The settings in effect cleared, then `text` read (`ClearIniSettings`, `LoadIniSettingsFromMemory`): the dock nodes
   !< rebuilt, the windows' settings applied to the windows that exist. Between frames (before `NewFrame`).
   character(len=*), intent(in) :: text !< Settings text.

   if (.not. allocated(cs_ctx)) return
   call ui_fig_apply_layout(cs_ctx, text)
   endsubroutine core_settings_apply
endmodule figure_core_settings
