!< figure_cimgui_core_enums, Dear ImGui (figure_core's) enumerators.
module figure_cimgui_core_enums
!< figure_cimgui_core_enums, Dear ImGui (figure_core's) enumerators.
!<
!< The 27 enumerators of the 2 selected Dear ImGui (figure_core's) enums, their values Dear ImGui 1.93.1 WIP's (docking
!< branch, commit cf53467). Names are the C names; combine flags with `ior`. FIGURE's own source since szaghi/figure#15
!< P27, frozen: the values were generated once from the cimgui metadata, which the repository no longer holds; the
!< public API re-exports them, so they do not change.
use, intrinsic :: iso_c_binding, only : c_int

implicit none
private
public :: ImGuiButtonFlags_PressedOnClick, ImGuiButtonFlags_PressedOnClickRelease, ImGuiButtonFlags_PressedOnClickReleaseAnywhere
public :: ImGuiButtonFlags_PressedOnRelease, ImGuiButtonFlags_PressedOnDoubleClick, ImGuiButtonFlags_PressedOnDragDropHold
public :: ImGuiButtonFlags_FlattenChildren, ImGuiButtonFlags_AlignTextBaseLine, ImGuiButtonFlags_NoKeyModsAllowed
public :: ImGuiButtonFlags_NoHoldingActiveId, ImGuiButtonFlags_NoNavFocus, ImGuiButtonFlags_NoHoveredOnFocus
public :: ImGuiButtonFlags_NoSetKeyOwner, ImGuiButtonFlags_NoTestKeyOwner, ImGuiButtonFlags_NoFocus, ImGuiButtonFlags_PressedOnMask_
public :: ImGuiButtonFlags_PressedOnDefault_, ImGuiItemFlags_ReadOnly, ImGuiItemFlags_NoWindowHoverableCheck
public :: ImGuiItemFlags_AllowOverlap, ImGuiItemFlags_NoNavDisableMouseHover, ImGuiItemFlags_NoMarkEdited, ImGuiItemFlags_NoFocus
public :: ImGuiItemFlags_Inputable, ImGuiItemFlags_HasSelectionUserData, ImGuiItemFlags_IsMultiSelect, ImGuiItemFlags_Default_

! ImGuiButtonFlagsPrivate_ (imgui_internal:1138)
integer(c_int), parameter :: ImGuiButtonFlags_PressedOnClick                = 16_c_int
integer(c_int), parameter :: ImGuiButtonFlags_PressedOnClickRelease         = 32_c_int
integer(c_int), parameter :: ImGuiButtonFlags_PressedOnClickReleaseAnywhere = 64_c_int
integer(c_int), parameter :: ImGuiButtonFlags_PressedOnRelease              = 128_c_int
integer(c_int), parameter :: ImGuiButtonFlags_PressedOnDoubleClick          = 256_c_int
integer(c_int), parameter :: ImGuiButtonFlags_PressedOnDragDropHold         = 512_c_int
integer(c_int), parameter :: ImGuiButtonFlags_FlattenChildren               = 2048_c_int
integer(c_int), parameter :: ImGuiButtonFlags_AlignTextBaseLine             = 32768_c_int
integer(c_int), parameter :: ImGuiButtonFlags_NoKeyModsAllowed              = 65536_c_int
integer(c_int), parameter :: ImGuiButtonFlags_NoHoldingActiveId             = 131072_c_int
integer(c_int), parameter :: ImGuiButtonFlags_NoNavFocus                    = 262144_c_int
integer(c_int), parameter :: ImGuiButtonFlags_NoHoveredOnFocus              = 524288_c_int
integer(c_int), parameter :: ImGuiButtonFlags_NoSetKeyOwner                 = 1048576_c_int
integer(c_int), parameter :: ImGuiButtonFlags_NoTestKeyOwner                = 2097152_c_int
integer(c_int), parameter :: ImGuiButtonFlags_NoFocus                       = 4194304_c_int
integer(c_int), parameter :: ImGuiButtonFlags_PressedOnMask_                = 1008_c_int
integer(c_int), parameter :: ImGuiButtonFlags_PressedOnDefault_             = 32_c_int
! ImGuiItemFlagsPrivate_ (imgui_internal:1070)
integer(c_int), parameter :: ImGuiItemFlags_ReadOnly               = 2048_c_int
integer(c_int), parameter :: ImGuiItemFlags_NoWindowHoverableCheck = 8192_c_int
integer(c_int), parameter :: ImGuiItemFlags_AllowOverlap           = 16384_c_int
integer(c_int), parameter :: ImGuiItemFlags_NoNavDisableMouseHover = 32768_c_int
integer(c_int), parameter :: ImGuiItemFlags_NoMarkEdited           = 65536_c_int
integer(c_int), parameter :: ImGuiItemFlags_NoFocus                = 131072_c_int
integer(c_int), parameter :: ImGuiItemFlags_Inputable              = 1048576_c_int
integer(c_int), parameter :: ImGuiItemFlags_HasSelectionUserData   = 2097152_c_int
integer(c_int), parameter :: ImGuiItemFlags_IsMultiSelect          = 4194304_c_int
integer(c_int), parameter :: ImGuiItemFlags_Default_               = 144_c_int
endmodule figure_cimgui_core_enums
