!< figure_core_settings, the seam of a layout's settings text applied (Dear ImGui's ini settings).
module figure_core_settings
!< figure_core_settings, the seam of a layout's settings text applied (Dear ImGui's ini settings).
!<
!< szaghi/figure#15 G3 H9 (S3, R3-5): the application layer's pending layout (figure_app_link) applied before the next
!< frame without the hub's C++ (native/figure_native.cpp's `fig_layout_text` and `apply_layout`). Implementation A
!< (src/paths/core_a/): Dear ImGui's `ClearIniSettings` then `LoadIniSettingsFromMemory`. Implementation B
!< (fortran/core/seam/): the same module, name and arguments (B: `ui_settings_clear`, `ui_settings_load_string`).
use, intrinsic :: iso_c_binding, only : c_null_char, c_size_t
use figure_cimgui, only : igLoadIniSettingsFromMemory

implicit none
private
public :: core_settings_apply

interface
   subroutine igClearIniSettings() bind(C, name='igClearIniSettings')
   !< ImGui::ClearIniSettings (imgui_internal.h).
   implicit none
   endsubroutine igClearIniSettings
endinterface

contains
   recursive subroutine core_settings_apply(text)
   !< The settings in effect cleared, then `text` read (`ClearIniSettings`, `LoadIniSettingsFromMemory`): the dock nodes
   !< rebuilt, the windows' settings applied to the windows that exist. Between frames (before `NewFrame`).
   character(len=*), intent(in) :: text !< Settings text.

   call igClearIniSettings()
   call igLoadIniSettingsFromMemory(text//c_null_char, int(len(text), c_size_t)) ! NUL: size 0 means strlen
   endsubroutine core_settings_apply
endmodule figure_core_settings
