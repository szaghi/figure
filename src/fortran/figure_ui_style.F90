!< figure_ui_style, the style as Dear ImGui's `ImGuiStyle`: its fields, its three colour sets, its scaling, FIGURE's theme.
module figure_ui_style
!< figure_ui_style, the style as Dear ImGui's `ImGuiStyle`: its fields, its three colour sets, its scaling, FIGURE's theme.
!<
!< szaghi/figure#15 P17, Implementation B of the core. A `ui_style` holds one component per field of Dear ImGui's
!< `ImGuiStyle` (imgui.h, FIGURE's vendored 1.93.2 WIP docking, `IMGUI_DISABLE_OBSOLETE_FUNCTIONS`), named as the field
!< in snake case (`WindowPadding` is `window_padding`, `_MainScale` is `main_scale`): a `float` is a `real(c_float)`,
!< an `ImVec2` a `real(c_float)` pair (x, y), a `bool` a logical, an enumeration or a set of flags an `integer(int32)`,
!< and `Colors` is `colors(4, 0:UI_COL_COUNT - 1)`, r, g, b, a per `ImGuiCol_` value (figure_cimgui_enums). The
!< components' default values are the constructor's (`ImGuiStyle::ImGuiStyle`, which ends with `StyleColorsDark`):
!< `type(ui_style) :: st` is Dear ImGui's default style, bit for bit.
!<
!< - `style_colors_dark`, `style_colors_light`, `style_colors_classic`: `ImGui::StyleColorsDark`, `StyleColorsLight`,
!<   `StyleColorsClassic` (imgui_draw.cpp), the colours mixed by `ImLerp` computed as Dear ImGui computes them, in
!<   single precision;
!< - `style_scale_all_sizes(st, scale)`: `ImGuiStyle::ScaleAllSizes`, each size multiplied and truncated (`ImTrunc`,
!<   `(float)(int)`), `main_scale` multiplied;
!< - `style_derive_colors(st, roles)`: every colour from the twelve roles of a FIGURE palette (`UI_ROLE_*`), as
!<   figure_native.cpp's `derive_colors` (mixes in single precision, the contrast test of the hovered and active fills
!<   in double precision, WCAG 2 luminance as figure_theme.cpp's);
!< - `style_default_theme(st, scale)`: the style FIGURE's application has after its start, the theme `"seal"` (the look
!<   `seal`, square corners, and the palette `seal`, its roles derived then its hand-tuned colours), the sizes scaled
!<   by the content scale `scale` (1 in headless and remote modes), the font size 15 and the font scales of
!<   `create_contexts` (in window mode `FontScaleDpi` is the content scale);
!< - by name, the fields FIGURE's public `ig_set_style_var` / `ig_get_style_var` reach (native/figure_style_generated.cpp:
!<   every plain field, not the font fields nor the private ones): `style_var_index(name)` (0 if unknown),
!<   `style_var_name(i)`, `style_var_kind(i)` (`UI_STYLE_FLOAT`, `UI_STYLE_VEC2`, `UI_STYLE_BOOL`, `UI_STYLE_INT`),
!<   `style_get_var(st, i, v)` and `style_set_var(st, i, v)` with `v(2)` (a logical as 0 or 1, an integer as its value,
!<   exact up to 2**24, in `v(1)`); the colours by Dear ImGui's names (`GetStyleColorName`): `style_color_index(name)`
!<   (-1 if unknown) and `style_color_name(i)`.
!<
!< The arithmetic is Dear ImGui's in `real(c_float)` (and figure_native.cpp's in `real(real64)` where it computes in
!< double): with the library's no-contraction flags every value equals the C++ one bit for bit. No procedure allocates.
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_cimgui_enums, only : ImGuiCol_Border, ImGuiCol_BorderShadow, ImGuiCol_Button, ImGuiCol_ButtonActive, &
                                ImGuiCol_ButtonHovered, ImGuiCol_COUNT, ImGuiCol_CheckMark, &
                                ImGuiCol_CheckboxSelectedBg, ImGuiCol_ChildBg, ImGuiCol_DockingEmptyBg, &
                                ImGuiCol_DockingPreview, ImGuiCol_DragDropTarget, ImGuiCol_DragDropTargetBg, &
                                ImGuiCol_FrameBg, ImGuiCol_FrameBgActive, ImGuiCol_FrameBgHovered, ImGuiCol_Header, &
                                ImGuiCol_HeaderActive, ImGuiCol_HeaderHovered, ImGuiCol_InputTextCursor, &
                                ImGuiCol_MenuBarBg, ImGuiCol_ModalWindowDimBg, ImGuiCol_NavCursor, &
                                ImGuiCol_NavWindowingDimBg, ImGuiCol_NavWindowingHighlight, ImGuiCol_PlotHistogram, &
                                ImGuiCol_PlotHistogramHovered, ImGuiCol_PlotLines, ImGuiCol_PlotLinesHovered, &
                                ImGuiCol_PopupBg, ImGuiCol_ResizeGrip, ImGuiCol_ResizeGripActive, &
                                ImGuiCol_ResizeGripHovered, ImGuiCol_ScrollbarBg, ImGuiCol_ScrollbarGrab, &
                                ImGuiCol_ScrollbarGrabActive, ImGuiCol_ScrollbarGrabHovered, ImGuiCol_Separator, &
                                ImGuiCol_SeparatorActive, ImGuiCol_SeparatorHovered, ImGuiCol_SliderGrab, &
                                ImGuiCol_SliderGrabActive, ImGuiCol_Tab, ImGuiCol_TabDimmed, &
                                ImGuiCol_TabDimmedSelected, ImGuiCol_TabDimmedSelectedOverline, ImGuiCol_TabHovered, &
                                ImGuiCol_TabSelected, ImGuiCol_TabSelectedOverline, ImGuiCol_TableBorderLight, &
                                ImGuiCol_TableBorderStrong, ImGuiCol_TableHeaderBg, ImGuiCol_TableRowBg, &
                                ImGuiCol_TableRowBgAlt, ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCol_TextLink, &
                                ImGuiCol_TextSelectedBg, ImGuiCol_TitleBg, ImGuiCol_TitleBgActive, &
                                ImGuiCol_TitleBgCollapsed, ImGuiCol_TreeLines, ImGuiCol_UnsavedMarker, &
                                ImGuiCol_WindowBg, ImGuiDir_Left, ImGuiDir_Right, &
                                ImGuiHoveredFlags_AllowWhenDisabled, ImGuiHoveredFlags_DelayNormal, &
                                ImGuiHoveredFlags_DelayShort, ImGuiHoveredFlags_NoSharedDelay, &
                                ImGuiHoveredFlags_Stationary, ImGuiTreeNodeFlags_DrawLinesNone

implicit none
private
public :: ui_style
public :: style_colors_dark, style_colors_light, style_colors_classic, style_scale_all_sizes, style_derive_colors
public :: style_default_theme
public :: style_var_index, style_var_name, style_var_kind, style_get_var, style_set_var
public :: style_color_index, style_color_name
public :: UI_COL_COUNT, UI_STYLE_VARS, UI_STYLE_NAME_LEN, UI_STYLE_FLOAT, UI_STYLE_VEC2, UI_STYLE_BOOL, UI_STYLE_INT
public :: UI_ROLE_COUNT, UI_ROLE_BACKGROUND, UI_ROLE_SURFACE, UI_ROLE_RAISED_SURFACE, UI_ROLE_BORDER, UI_ROLE_TEXT
public :: UI_ROLE_DIMMED_TEXT, UI_ROLE_ACCENT, UI_ROLE_TEXT_ON_ACCENT, UI_ROLE_SELECTION, UI_ROLE_SUCCESS
public :: UI_ROLE_WARNING, UI_ROLE_ERROR

integer(int32), parameter :: UI_COL_COUNT = int(ImGuiCol_COUNT, int32) !< Colours (`ImGuiCol_COUNT`).
integer(int32), parameter :: UI_STYLE_VARS = 74_int32   !< Fields reachable by name (figure_style_generated.cpp).
integer(int32), parameter :: UI_STYLE_NAME_LEN = 32_int32 !< Length of a field's or a colour's name as returned.
integer(int32), parameter :: UI_STYLE_FLOAT = 1_int32     !< A field holding one number (FIG_STYLE_FLOAT).
integer(int32), parameter :: UI_STYLE_VEC2 = 2_int32      !< A field holding a pair (FIG_STYLE_VEC2).
integer(int32), parameter :: UI_STYLE_BOOL = 3_int32      !< A field holding a logical (FIG_STYLE_BOOL).
integer(int32), parameter :: UI_STYLE_INT = 4_int32       !< A field holding an enumeration or flags (FIG_STYLE_INT).
integer(int32), parameter :: UI_ROLE_BACKGROUND = 1_int32     !< Palette role `background` (figure_theme.h order).
integer(int32), parameter :: UI_ROLE_SURFACE = 2_int32        !< Palette role `surface`.
integer(int32), parameter :: UI_ROLE_RAISED_SURFACE = 3_int32 !< Palette role `raised_surface`.
integer(int32), parameter :: UI_ROLE_BORDER = 4_int32         !< Palette role `border`.
integer(int32), parameter :: UI_ROLE_TEXT = 5_int32           !< Palette role `text`.
integer(int32), parameter :: UI_ROLE_DIMMED_TEXT = 6_int32    !< Palette role `dimmed_text`.
integer(int32), parameter :: UI_ROLE_ACCENT = 7_int32         !< Palette role `accent`.
integer(int32), parameter :: UI_ROLE_TEXT_ON_ACCENT = 8_int32 !< Palette role `text_on_accent`.
integer(int32), parameter :: UI_ROLE_SELECTION = 9_int32      !< Palette role `selection`.
integer(int32), parameter :: UI_ROLE_SUCCESS = 10_int32       !< Palette role `success`.
integer(int32), parameter :: UI_ROLE_WARNING = 11_int32       !< Palette role `warning`.
integer(int32), parameter :: UI_ROLE_ERROR = 12_int32         !< Palette role `error`.
integer(int32), parameter :: UI_ROLE_COUNT = 12_int32         !< Palette roles.
integer(int32), parameter :: HOVER_MOUSE = int(ior(ior(ImGuiHoveredFlags_Stationary, ImGuiHoveredFlags_DelayShort), &
                                                 ImGuiHoveredFlags_AllowWhenDisabled), int32) !< Tooltip flags, mouse.
integer(int32), parameter :: HOVER_NAV = int(ior(ior(ImGuiHoveredFlags_NoSharedDelay, ImGuiHoveredFlags_DelayNormal), &
                                               ImGuiHoveredFlags_AllowWhenDisabled), int32) !< Tooltip flags, keyboard.
real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float)      !< FLT_MAX.
real(c_float),  parameter :: DEFAULT_FONT_SIZE = 15.0_c_float !< FIGURE's font size (figure_native.cpp) [logical pixels].
! Dear ImGui's default colours (StyleColorsDark: the ImLerp-mixed ones as the shortest decimals of their float values),
! the components' default value; style_colors_dark computes the same at run time
real(c_float), parameter :: COLORS_DARK(4, 0:UI_COL_COUNT - 1) = reshape([ &
   1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float, & ! Text
   0.58_c_float, 0.58_c_float, 0.58_c_float, 1.0_c_float, & ! TextDisabled
   0.15_c_float, 0.15_c_float, 0.15_c_float, 1.0_c_float, & ! WindowBg
   0.17_c_float, 0.17_c_float, 0.17_c_float, 0.0_c_float, & ! ChildBg
   0.14_c_float, 0.14_c_float, 0.14_c_float, 0.94_c_float, & ! PopupBg
   0.43_c_float, 0.43_c_float, 0.5_c_float, 0.5_c_float, & ! Border
   0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, & ! BorderShadow
   0.1_c_float, 0.1_c_float, 0.1_c_float, 1.0_c_float, & ! FrameBg
   0.19_c_float, 0.25_c_float, 0.31_c_float, 1.0_c_float, & ! FrameBgHovered
   0.21_c_float, 0.33_c_float, 0.47_c_float, 1.0_c_float, & ! FrameBgActive
   0.04_c_float, 0.04_c_float, 0.04_c_float, 1.0_c_float, & ! TitleBg
   0.16_c_float, 0.29_c_float, 0.48_c_float, 1.0_c_float, & ! TitleBgActive
   0.0_c_float, 0.0_c_float, 0.0_c_float, 0.51_c_float, & ! TitleBgCollapsed
   0.14_c_float, 0.14_c_float, 0.14_c_float, 1.0_c_float, & ! MenuBarBg
   0.02_c_float, 0.02_c_float, 0.02_c_float, 0.53_c_float, & ! ScrollbarBg
   0.31_c_float, 0.31_c_float, 0.31_c_float, 1.0_c_float, & ! ScrollbarGrab
   0.41_c_float, 0.41_c_float, 0.41_c_float, 1.0_c_float, & ! ScrollbarGrabHovered
   0.51_c_float, 0.51_c_float, 0.51_c_float, 1.0_c_float, & ! ScrollbarGrabActive
   0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float, & ! CheckMark
   0.1585_c_float, 0.1975_c_float, 0.2365_c_float, 1.0_c_float, & ! CheckboxSelectedBg
   0.24_c_float, 0.52_c_float, 0.88_c_float, 1.0_c_float, & ! SliderGrab
   0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float, & ! SliderGrabActive
   0.26_c_float, 0.59_c_float, 0.98_c_float, 0.4_c_float, & ! Button
   0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float, & ! ButtonHovered
   0.06_c_float, 0.53_c_float, 0.98_c_float, 1.0_c_float, & ! ButtonActive
   0.26_c_float, 0.59_c_float, 0.98_c_float, 0.31_c_float, & ! Header
   0.26_c_float, 0.59_c_float, 0.98_c_float, 0.8_c_float, & ! HeaderHovered
   0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float, & ! HeaderActive
   0.43_c_float, 0.43_c_float, 0.5_c_float, 0.5_c_float, & ! Separator
   0.1_c_float, 0.4_c_float, 0.75_c_float, 0.78_c_float, & ! SeparatorHovered
   0.1_c_float, 0.4_c_float, 0.75_c_float, 1.0_c_float, & ! SeparatorActive
   0.26_c_float, 0.59_c_float, 0.98_c_float, 0.2_c_float, & ! ResizeGrip
   0.26_c_float, 0.59_c_float, 0.98_c_float, 0.67_c_float, & ! ResizeGripHovered
   0.26_c_float, 0.59_c_float, 0.98_c_float, 0.95_c_float, & ! ResizeGripActive
   1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float, & ! InputTextCursor
   0.26_c_float, 0.59_c_float, 0.98_c_float, 0.8_c_float, & ! TabHovered
   0.17999999_c_float, 0.34999996_c_float, 0.58000004_c_float, 0.862_c_float, & ! Tab
   0.19999999_c_float, 0.40999997_c_float, 0.68_c_float, 1.0_c_float, & ! TabSelected
   0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float, & ! TabSelectedOverline
   0.068_c_float, 0.10199998_c_float, 0.14800003_c_float, 0.9724_c_float, & ! TabDimmed
   0.13599998_c_float, 0.26199996_c_float, 0.424_c_float, 1.0_c_float, & ! TabDimmedSelected
   0.5_c_float, 0.5_c_float, 0.5_c_float, 0.0_c_float, & ! TabDimmedSelectedOverline
   0.26_c_float, 0.59_c_float, 0.98_c_float, 0.7_c_float, & ! DockingPreview
   0.1_c_float, 0.1_c_float, 0.1_c_float, 1.0_c_float, & ! DockingEmptyBg
   0.61_c_float, 0.61_c_float, 0.61_c_float, 1.0_c_float, & ! PlotLines
   1.0_c_float, 0.43_c_float, 0.35_c_float, 1.0_c_float, & ! PlotLinesHovered
   0.9_c_float, 0.7_c_float, 0.0_c_float, 1.0_c_float, & ! PlotHistogram
   1.0_c_float, 0.6_c_float, 0.0_c_float, 1.0_c_float, & ! PlotHistogramHovered
   0.28_c_float, 0.28_c_float, 0.29_c_float, 1.0_c_float, & ! TableHeaderBg
   0.4_c_float, 0.4_c_float, 0.45_c_float, 1.0_c_float, & ! TableBorderStrong
   0.32_c_float, 0.32_c_float, 0.34_c_float, 1.0_c_float, & ! TableBorderLight
   0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, & ! TableRowBg
   1.0_c_float, 1.0_c_float, 1.0_c_float, 0.06_c_float, & ! TableRowBgAlt
   0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float, & ! TextLink
   0.26_c_float, 0.59_c_float, 0.98_c_float, 0.35_c_float, & ! TextSelectedBg
   0.43_c_float, 0.43_c_float, 0.5_c_float, 0.5_c_float, & ! TreeLines
   1.0_c_float, 1.0_c_float, 0.0_c_float, 0.9_c_float, & ! DragDropTarget
   0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, & ! DragDropTargetBg
   1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float, & ! UnsavedMarker
   0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float, & ! NavCursor
   1.0_c_float, 1.0_c_float, 1.0_c_float, 0.7_c_float, & ! NavWindowingHighlight
   0.8_c_float, 0.8_c_float, 0.8_c_float, 0.2_c_float, & ! NavWindowingDimBg
   0.8_c_float, 0.8_c_float, 0.8_c_float, 0.35_c_float  & ! ModalWindowDimBg
   ], [4_int32, UI_COL_COUNT]) !< Dear ImGui's default colours.
character(len=UI_STYLE_NAME_LEN), parameter :: VAR_NAMES(UI_STYLE_VARS) = [character(len=UI_STYLE_NAME_LEN) :: &
   'Alpha', &
   'DisabledAlpha', &
   'WindowPadding', &
   'WindowRounding', &
   'WindowBorderSize', &
   'WindowBorderHoverPadding', &
   'WindowMinSize', &
   'WindowTitleAlign', &
   'WindowMenuButtonPosition', &
   'ChildRounding', &
   'ChildBorderSize', &
   'PopupRounding', &
   'PopupBorderSize', &
   'FramePadding', &
   'FrameRounding', &
   'FrameBorderSize', &
   'ItemSpacing', &
   'ItemInnerSpacing', &
   'CellPadding', &
   'TouchExtraPadding', &
   'IndentSpacing', &
   'ColumnsMinSpacing', &
   'ScrollbarSize', &
   'ScrollbarRounding', &
   'ScrollbarPadding', &
   'GrabMinSize', &
   'GrabRounding', &
   'LogSliderDeadzone', &
   'ImageRounding', &
   'ImageBorderSize', &
   'TabRounding', &
   'TabBorderSize', &
   'TabMinWidthBase', &
   'TabMinWidthShrink', &
   'TabCloseButtonMinWidthSelected', &
   'TabCloseButtonMinWidthUnselected', &
   'TabBarBorderSize', &
   'TabBarOverlineSize', &
   'TableAngledHeadersAngle', &
   'TableAngledHeadersTextAlign', &
   'TreeLinesFlags', &
   'TreeLinesSize', &
   'TreeLinesRounding', &
   'MenuItemRounding', &
   'SelectableRounding', &
   'DragDropTargetRounding', &
   'DragDropTargetBorderSize', &
   'DragDropTargetPadding', &
   'ColorMarkerSize', &
   'ColorButtonPosition', &
   'ButtonTextAlign', &
   'SelectableTextAlign', &
   'InputTextCursorSize', &
   'SeparatorSize', &
   'SeparatorTextBorderSize', &
   'SeparatorTextAlign', &
   'SeparatorTextPadding', &
   'DisplayWindowPadding', &
   'DisplaySafeAreaPadding', &
   'DockingNodeHasCloseButton', &
   'DockingSeparatorSize', &
   'MouseCursorScale', &
   'SymbolArrowSizeFactor', &
   'SymbolArrowThicknessFactor', &
   'AntiAliasedLines', &
   'AntiAliasedLineEnds', &
   'AntiAliasedFill', &
   'CurveTessellationMaxError', &
   'CircleTessellationMaxError', &
   'HoverStationaryDelay', &
   'HoverDelayShort', &
   'HoverDelayNormal', &
   'HoverFlagsForTooltipMouse', &
   'HoverFlagsForTooltipNav'  &
   ] !< Field names, in figure_style_generated.cpp's order (the index of `style_var_index`).
integer(int32), parameter :: VAR_KINDS(UI_STYLE_VARS) = [ &
   UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_VEC2, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, &
   UI_STYLE_VEC2, UI_STYLE_VEC2, UI_STYLE_INT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, &
   UI_STYLE_FLOAT, UI_STYLE_VEC2, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_VEC2, UI_STYLE_VEC2, &
   UI_STYLE_VEC2, UI_STYLE_VEC2, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, &
   UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, &
   UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, &
   UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_VEC2, UI_STYLE_INT, UI_STYLE_FLOAT, &
   UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, &
   UI_STYLE_FLOAT, UI_STYLE_INT, UI_STYLE_VEC2, UI_STYLE_VEC2, UI_STYLE_FLOAT, UI_STYLE_FLOAT, &
   UI_STYLE_FLOAT, UI_STYLE_VEC2, UI_STYLE_VEC2, UI_STYLE_VEC2, UI_STYLE_VEC2, UI_STYLE_BOOL, &
   UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_VEC2, UI_STYLE_FLOAT, UI_STYLE_BOOL, UI_STYLE_BOOL, &
   UI_STYLE_BOOL, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, UI_STYLE_FLOAT, &
   UI_STYLE_INT, UI_STYLE_INT  &
   ] !< Field kinds (`UI_STYLE_*`), the same order.
integer(int32), parameter :: VAR_LENS(UI_STYLE_VARS) = len_trim(VAR_NAMES) !< Their names' lengths.
character(len=UI_STYLE_NAME_LEN), parameter :: COL_NAMES(0:UI_COL_COUNT - 1) = [character(len=UI_STYLE_NAME_LEN) :: &
   'Text', &
   'TextDisabled', &
   'WindowBg', &
   'ChildBg', &
   'PopupBg', &
   'Border', &
   'BorderShadow', &
   'FrameBg', &
   'FrameBgHovered', &
   'FrameBgActive', &
   'TitleBg', &
   'TitleBgActive', &
   'TitleBgCollapsed', &
   'MenuBarBg', &
   'ScrollbarBg', &
   'ScrollbarGrab', &
   'ScrollbarGrabHovered', &
   'ScrollbarGrabActive', &
   'CheckMark', &
   'CheckboxSelectedBg', &
   'SliderGrab', &
   'SliderGrabActive', &
   'Button', &
   'ButtonHovered', &
   'ButtonActive', &
   'Header', &
   'HeaderHovered', &
   'HeaderActive', &
   'Separator', &
   'SeparatorHovered', &
   'SeparatorActive', &
   'ResizeGrip', &
   'ResizeGripHovered', &
   'ResizeGripActive', &
   'InputTextCursor', &
   'TabHovered', &
   'Tab', &
   'TabSelected', &
   'TabSelectedOverline', &
   'TabDimmed', &
   'TabDimmedSelected', &
   'TabDimmedSelectedOverline', &
   'DockingPreview', &
   'DockingEmptyBg', &
   'PlotLines', &
   'PlotLinesHovered', &
   'PlotHistogram', &
   'PlotHistogramHovered', &
   'TableHeaderBg', &
   'TableBorderStrong', &
   'TableBorderLight', &
   'TableRowBg', &
   'TableRowBgAlt', &
   'TextLink', &
   'TextSelectedBg', &
   'TreeLines', &
   'DragDropTarget', &
   'DragDropTargetBg', &
   'UnsavedMarker', &
   'NavCursor', &
   'NavWindowingHighlight', &
   'NavWindowingDimBg', &
   'ModalWindowDimBg'  &
   ] !< Colour names (`GetStyleColorName`), by `ImGuiCol_` value.
integer(int32), parameter :: COL_LENS(0:UI_COL_COUNT - 1) = len_trim(COL_NAMES) !< Their lengths.

type :: ui_style
   !< Dear ImGui's `ImGuiStyle`, field by field (imgui.h order); defaults: `ImGuiStyle::ImGuiStyle()`.
   real(c_float)  :: font_size_base = 0.0_c_float                      !< FontSizeBase: base font size before the global factors.
   real(c_float)  :: font_scale_main = 1.0_c_float                     !< FontScaleMain: main global font scale.
   real(c_float)  :: font_scale_dpi = 1.0_c_float                      !< FontScaleDpi: font scale from the display's content scale.
   real(c_float)  :: alpha = 1.0_c_float                               !< Alpha: global alpha.
   real(c_float)  :: disabled_alpha = 0.6_c_float                      !< DisabledAlpha: alpha multiplier of `BeginDisabled`.
   real(c_float)  :: window_padding(2) = [8.0_c_float, 8.0_c_float]    !< WindowPadding: padding within a window.
   real(c_float)  :: window_rounding = 0.0_c_float                     !< WindowRounding: window corner radius.
   real(c_float)  :: window_border_size = 1.0_c_float                  !< WindowBorderSize: window border thickness.
   real(c_float)  :: window_border_hover_padding = 4.0_c_float         !< WindowBorderHoverPadding.
   real(c_float)  :: window_min_size(2) = [32.0_c_float, 32.0_c_float] !< WindowMinSize: minimum window size.
   real(c_float)  :: window_title_align(2) = [0.0_c_float, 0.5_c_float] !< WindowTitleAlign: title text alignment.
   integer(int32) :: window_menu_button_position = int(ImGuiDir_Left, int32) !< WindowMenuButtonPosition.
   real(c_float)  :: child_rounding = 0.0_c_float                      !< ChildRounding: child window corner radius.
   real(c_float)  :: child_border_size = 1.0_c_float                   !< ChildBorderSize: child window border thickness.
   real(c_float)  :: popup_rounding = 0.0_c_float                      !< PopupRounding: popup corner radius.
   real(c_float)  :: popup_border_size = 1.0_c_float                   !< PopupBorderSize: popup and tooltip border thickness.
   real(c_float)  :: frame_padding(2) = [4.0_c_float, 3.0_c_float]     !< FramePadding: padding within a framed widget.
   real(c_float)  :: frame_rounding = 0.0_c_float                      !< FrameRounding: frame corner radius.
   real(c_float)  :: frame_border_size = 0.0_c_float                   !< FrameBorderSize: frame border thickness.
   real(c_float)  :: item_spacing(2) = [8.0_c_float, 4.0_c_float]      !< ItemSpacing: spacing between widgets and lines.
   real(c_float)  :: item_inner_spacing(2) = [4.0_c_float, 4.0_c_float] !< ItemInnerSpacing: spacing within a composed widget.
   real(c_float)  :: cell_padding(2) = [4.0_c_float, 2.0_c_float]      !< CellPadding: padding within a table cell.
   real(c_float)  :: touch_extra_padding(2) = [0.0_c_float, 0.0_c_float] !< TouchExtraPadding.
   real(c_float)  :: indent_spacing = 21.0_c_float                     !< IndentSpacing: indentation of a tree node's contents.
   real(c_float)  :: columns_min_spacing = 6.0_c_float                 !< ColumnsMinSpacing: minimum spacing between two columns.
   real(c_float)  :: scrollbar_size = 14.0_c_float                     !< ScrollbarSize: scrollbar width.
   real(c_float)  :: scrollbar_rounding = 9.0_c_float                  !< ScrollbarRounding: scrollbar grab corner radius.
   real(c_float)  :: scrollbar_padding = 2.0_c_float                   !< ScrollbarPadding.
   real(c_float)  :: grab_min_size = 12.0_c_float                      !< GrabMinSize: minimum size of a slider or scrollbar grab.
   real(c_float)  :: grab_rounding = 0.0_c_float                       !< GrabRounding: grab corner radius.
   real(c_float)  :: log_slider_deadzone = 4.0_c_float                 !< LogSliderDeadzone.
   real(c_float)  :: image_rounding = 0.0_c_float                      !< ImageRounding: `Image` corner radius.
   real(c_float)  :: image_border_size = 0.0_c_float                   !< ImageBorderSize: `Image` border thickness.
   real(c_float)  :: tab_rounding = 5.0_c_float                        !< TabRounding: tab upper corner radius.
   real(c_float)  :: tab_border_size = 0.0_c_float                     !< TabBorderSize: tab border thickness.
   real(c_float)  :: tab_min_width_base = 1.0_c_float                  !< TabMinWidthBase: minimum tab width.
   real(c_float)  :: tab_min_width_shrink = 80.0_c_float               !< TabMinWidthShrink: minimum tab width after shrinking.
   real(c_float)  :: tab_close_button_min_width_selected = -1.0_c_float !< TabCloseButtonMinWidthSelected.
   real(c_float)  :: tab_close_button_min_width_unselected = 0.0_c_float !< TabCloseButtonMinWidthUnselected.
   real(c_float)  :: tab_bar_border_size = 1.0_c_float                 !< TabBarBorderSize: tab bar separator thickness.
   real(c_float)  :: tab_bar_overline_size = 1.0_c_float               !< TabBarOverlineSize: tab bar overline thickness.
   real(c_float)  :: table_angled_headers_angle = 0.61086524_c_float   !< TableAngledHeadersAngle.
   real(c_float)  :: table_angled_headers_text_align(2) = [0.5_c_float, 0.0_c_float] !< TableAngledHeadersTextAlign.
   integer(int32) :: tree_lines_flags = int(ImGuiTreeNodeFlags_DrawLinesNone, int32) !< TreeLinesFlags: tree lines.
   real(c_float)  :: tree_lines_size = 1.0_c_float                     !< TreeLinesSize: tree line thickness.
   real(c_float)  :: tree_lines_rounding = 0.0_c_float                 !< TreeLinesRounding: tree line corner radius.
   real(c_float)  :: menu_item_rounding = 0.0_c_float                  !< MenuItemRounding: menu item corner radius.
   real(c_float)  :: selectable_rounding = 0.0_c_float                 !< SelectableRounding: selectable corner radius.
   real(c_float)  :: drag_drop_target_rounding = 0.0_c_float           !< DragDropTargetRounding: drop target frame radius.
   real(c_float)  :: drag_drop_target_border_size = 2.0_c_float        !< DragDropTargetBorderSize: drop target border thickness.
   real(c_float)  :: drag_drop_target_padding = 3.0_c_float            !< DragDropTargetPadding.
   real(c_float)  :: color_marker_size = 3.0_c_float                   !< ColorMarkerSize.
   integer(int32) :: color_button_position = int(ImGuiDir_Right, int32) !< ColorButtonPosition.
   real(c_float)  :: button_text_align(2) = [0.5_c_float, 0.5_c_float] !< ButtonTextAlign: button text alignment.
   real(c_float)  :: selectable_text_align(2) = [0.0_c_float, 0.0_c_float] !< SelectableTextAlign: selectable text alignment.
   real(c_float)  :: input_text_cursor_size = 1.0_c_float              !< InputTextCursorSize: text cursor thickness.
   real(c_float)  :: separator_size = 1.0_c_float                      !< SeparatorSize: `Separator` thickness.
   real(c_float)  :: separator_text_border_size = 3.0_c_float          !< SeparatorTextBorderSize: `SeparatorText` line thickness.
   real(c_float)  :: separator_text_align(2) = [0.0_c_float, 0.5_c_float] !< SeparatorTextAlign: `SeparatorText` text alignment.
   real(c_float)  :: separator_text_padding(2) = [20.0_c_float, 3.0_c_float] !< SeparatorTextPadding: `SeparatorText` text padding.
   real(c_float)  :: display_window_padding(2) = [19.0_c_float, 19.0_c_float] !< DisplayWindowPadding.
   real(c_float)  :: display_safe_area_padding(2) = [3.0_c_float, 3.0_c_float] !< DisplaySafeAreaPadding.
   logical        :: docking_node_has_close_button = .true.            !< DockingNodeHasCloseButton.
   real(c_float)  :: docking_separator_size = 2.0_c_float              !< DockingSeparatorSize.
   real(c_float)  :: mouse_cursor_scale = 1.0_c_float                  !< MouseCursorScale: scale of the software mouse cursor.
   real(c_float)  :: symbol_arrow_size_factor(2) = [0.72_c_float, 0.4_c_float] !< SymbolArrowSizeFactor.
   real(c_float)  :: symbol_arrow_thickness_factor = 0.3_c_float       !< SymbolArrowThicknessFactor: arrow thickness factor.
   logical        :: anti_aliased_lines = .true.                       !< AntiAliasedLines: anti-aliased lines and borders.
   logical        :: anti_aliased_line_ends = .false.                  !< AntiAliasedLineEnds: anti-aliased line ends.
   logical        :: anti_aliased_fill = .true.                        !< AntiAliasedFill: anti-aliased edges of filled shapes.
   real(c_float)  :: curve_tessellation_max_error = 1.12_c_float       !< CurveTessellationMaxError.
   real(c_float)  :: circle_tessellation_max_error = 0.3_c_float       !< CircleTessellationMaxError.
   real(c_float)  :: colors(4, 0:UI_COL_COUNT - 1) = COLORS_DARK       !< Colors: (r, g, b, a) per `ImGuiCol_` value.
   real(c_float)  :: hover_stationary_delay = 0.15_c_float             !< HoverStationaryDelay.
   real(c_float)  :: hover_delay_short = 0.15_c_float                  !< HoverDelayShort: short hover delay [s].
   real(c_float)  :: hover_delay_normal = 0.4_c_float                  !< HoverDelayNormal: normal hover delay [s].
   integer(int32) :: hover_flags_for_tooltip_mouse = HOVER_MOUSE       !< HoverFlagsForTooltipMouse: tooltip hover flags, mouse.
   integer(int32) :: hover_flags_for_tooltip_nav = HOVER_NAV           !< HoverFlagsForTooltipNav: tooltip hover flags.
   real(c_float)  :: main_scale = 1.0_c_float                          !< _MainScale: reference scale.
   real(c_float)  :: next_frame_font_size_base = 0.0_c_float           !< _NextFrameFontSizeBase.
endtype ui_style

contains
   ! ---- Dear ImGui's colour sets ---------------------------------------------------------------------------------------

   subroutine style_colors_dark(st)
   !< `ImGui::StyleColorsDark(&st)`: Dear ImGui's dark colours (the default).
   type(ui_style), intent(inout) :: st !< Style.

   associate(c => st%colors)
      c(:, ImGuiCol_Text) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_TextDisabled) = [0.58_c_float, 0.58_c_float, 0.58_c_float, 1.0_c_float]
      c(:, ImGuiCol_WindowBg) = [0.15_c_float, 0.15_c_float, 0.15_c_float, 1.0_c_float]
      c(:, ImGuiCol_ChildBg) = [0.17_c_float, 0.17_c_float, 0.17_c_float, 0.0_c_float]
      c(:, ImGuiCol_PopupBg) = [0.14_c_float, 0.14_c_float, 0.14_c_float, 0.94_c_float]
      c(:, ImGuiCol_Border) = [0.43_c_float, 0.43_c_float, 0.5_c_float, 0.5_c_float]
      c(:, ImGuiCol_BorderShadow) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_FrameBg) = [0.1_c_float, 0.1_c_float, 0.1_c_float, 1.0_c_float]
      c(:, ImGuiCol_FrameBgHovered) = [0.19_c_float, 0.25_c_float, 0.31_c_float, 1.0_c_float]
      c(:, ImGuiCol_FrameBgActive) = [0.21_c_float, 0.33_c_float, 0.47_c_float, 1.0_c_float]
      c(:, ImGuiCol_TitleBg) = [0.04_c_float, 0.04_c_float, 0.04_c_float, 1.0_c_float]
      c(:, ImGuiCol_TitleBgActive) = [0.16_c_float, 0.29_c_float, 0.48_c_float, 1.0_c_float]
      c(:, ImGuiCol_TitleBgCollapsed) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.51_c_float]
      c(:, ImGuiCol_MenuBarBg) = [0.14_c_float, 0.14_c_float, 0.14_c_float, 1.0_c_float]
      c(:, ImGuiCol_ScrollbarBg) = [0.02_c_float, 0.02_c_float, 0.02_c_float, 0.53_c_float]
      c(:, ImGuiCol_ScrollbarGrab) = [0.31_c_float, 0.31_c_float, 0.31_c_float, 1.0_c_float]
      c(:, ImGuiCol_ScrollbarGrabHovered) = [0.41_c_float, 0.41_c_float, 0.41_c_float, 1.0_c_float]
      c(:, ImGuiCol_ScrollbarGrabActive) = [0.51_c_float, 0.51_c_float, 0.51_c_float, 1.0_c_float]
      c(:, ImGuiCol_CheckMark) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float]
      call lerp4(c, ImGuiCol_CheckboxSelectedBg, ImGuiCol_FrameBg, ImGuiCol_FrameBgHovered, 0.65_c_float)
      c(:, ImGuiCol_SliderGrab) = [0.24_c_float, 0.52_c_float, 0.88_c_float, 1.0_c_float]
      c(:, ImGuiCol_SliderGrabActive) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_Button) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.4_c_float]
      c(:, ImGuiCol_ButtonHovered) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_ButtonActive) = [0.06_c_float, 0.53_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_Header) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.31_c_float]
      c(:, ImGuiCol_HeaderHovered) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.8_c_float]
      c(:, ImGuiCol_HeaderActive) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_Separator) = c(:, ImGuiCol_Border)
      c(:, ImGuiCol_SeparatorHovered) = [0.1_c_float, 0.4_c_float, 0.75_c_float, 0.78_c_float]
      c(:, ImGuiCol_SeparatorActive) = [0.1_c_float, 0.4_c_float, 0.75_c_float, 1.0_c_float]
      c(:, ImGuiCol_ResizeGrip) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.2_c_float]
      c(:, ImGuiCol_ResizeGripHovered) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.67_c_float]
      c(:, ImGuiCol_ResizeGripActive) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.95_c_float]
      c(:, ImGuiCol_InputTextCursor) = c(:, ImGuiCol_Text)
      c(:, ImGuiCol_TabHovered) = c(:, ImGuiCol_HeaderHovered)
      call lerp4(c, ImGuiCol_Tab, ImGuiCol_Header, ImGuiCol_TitleBgActive, 0.8_c_float)
      call lerp4(c, ImGuiCol_TabSelected, ImGuiCol_HeaderActive, ImGuiCol_TitleBgActive, 0.6_c_float)
      c(:, ImGuiCol_TabSelectedOverline) = c(:, ImGuiCol_HeaderActive)
      call lerp4(c, ImGuiCol_TabDimmed, ImGuiCol_Tab, ImGuiCol_TitleBg, 0.8_c_float)
      call lerp4(c, ImGuiCol_TabDimmedSelected, ImGuiCol_TabSelected, ImGuiCol_TitleBg, 0.4_c_float)
      c(:, ImGuiCol_TabDimmedSelectedOverline) = [0.5_c_float, 0.5_c_float, 0.5_c_float, 0.0_c_float]
      c(:, ImGuiCol_DockingPreview) = c(:, ImGuiCol_HeaderActive) * [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.7_c_float]
      c(:, ImGuiCol_DockingEmptyBg) = [0.1_c_float, 0.1_c_float, 0.1_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotLines) = [0.61_c_float, 0.61_c_float, 0.61_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotLinesHovered) = [1.0_c_float, 0.43_c_float, 0.35_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotHistogram) = [0.9_c_float, 0.7_c_float, 0.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotHistogramHovered) = [1.0_c_float, 0.6_c_float, 0.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableHeaderBg) = [0.28_c_float, 0.28_c_float, 0.29_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableBorderStrong) = [0.4_c_float, 0.4_c_float, 0.45_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableBorderLight) = [0.32_c_float, 0.32_c_float, 0.34_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableRowBg) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_TableRowBgAlt) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.06_c_float]
      c(:, ImGuiCol_TextLink) = c(:, ImGuiCol_HeaderActive)
      c(:, ImGuiCol_TextSelectedBg) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.35_c_float]
      c(:, ImGuiCol_TreeLines) = c(:, ImGuiCol_Border)
      c(:, ImGuiCol_DragDropTarget) = [1.0_c_float, 1.0_c_float, 0.0_c_float, 0.9_c_float]
      c(:, ImGuiCol_DragDropTargetBg) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_UnsavedMarker) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_NavCursor) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_NavWindowingHighlight) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.7_c_float]
      c(:, ImGuiCol_NavWindowingDimBg) = [0.8_c_float, 0.8_c_float, 0.8_c_float, 0.2_c_float]
      c(:, ImGuiCol_ModalWindowDimBg) = [0.8_c_float, 0.8_c_float, 0.8_c_float, 0.35_c_float]
   endassociate
   endsubroutine style_colors_dark

   subroutine style_colors_light(st)
   !< `ImGui::StyleColorsLight(&st)`: Dear ImGui's light colours.
   type(ui_style), intent(inout) :: st !< Style.

   associate(c => st%colors)
      c(:, ImGuiCol_Text) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_TextDisabled) = [0.6_c_float, 0.6_c_float, 0.6_c_float, 1.0_c_float]
      c(:, ImGuiCol_WindowBg) = [0.94_c_float, 0.94_c_float, 0.94_c_float, 1.0_c_float]
      c(:, ImGuiCol_ChildBg) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_PopupBg) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.98_c_float]
      c(:, ImGuiCol_Border) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.3_c_float]
      c(:, ImGuiCol_BorderShadow) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_FrameBg) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_FrameBgHovered) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.4_c_float]
      c(:, ImGuiCol_FrameBgActive) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.67_c_float]
      c(:, ImGuiCol_TitleBg) = [0.82_c_float, 0.82_c_float, 0.82_c_float, 1.0_c_float]
      c(:, ImGuiCol_TitleBgActive) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_TitleBgCollapsed) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.43_c_float]
      c(:, ImGuiCol_MenuBarBg) = [0.86_c_float, 0.86_c_float, 0.86_c_float, 1.0_c_float]
      c(:, ImGuiCol_ScrollbarBg) = [0.98_c_float, 0.98_c_float, 0.98_c_float, 0.53_c_float]
      c(:, ImGuiCol_ScrollbarGrab) = [0.69_c_float, 0.69_c_float, 0.69_c_float, 0.8_c_float]
      c(:, ImGuiCol_ScrollbarGrabHovered) = [0.49_c_float, 0.49_c_float, 0.49_c_float, 0.8_c_float]
      c(:, ImGuiCol_ScrollbarGrabActive) = [0.49_c_float, 0.49_c_float, 0.49_c_float, 1.0_c_float]
      c(:, ImGuiCol_CheckMark) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_CheckboxSelectedBg) = [0.95_c_float, 0.97_c_float, 1.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_SliderGrab) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.78_c_float]
      c(:, ImGuiCol_SliderGrabActive) = [0.46_c_float, 0.54_c_float, 0.8_c_float, 0.6_c_float]
      c(:, ImGuiCol_Button) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.4_c_float]
      c(:, ImGuiCol_ButtonHovered) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_ButtonActive) = [0.06_c_float, 0.53_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_Header) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.31_c_float]
      c(:, ImGuiCol_HeaderHovered) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.8_c_float]
      c(:, ImGuiCol_HeaderActive) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_Separator) = [0.39_c_float, 0.39_c_float, 0.39_c_float, 0.62_c_float]
      c(:, ImGuiCol_SeparatorHovered) = [0.14_c_float, 0.44_c_float, 0.8_c_float, 0.78_c_float]
      c(:, ImGuiCol_SeparatorActive) = [0.14_c_float, 0.44_c_float, 0.8_c_float, 1.0_c_float]
      c(:, ImGuiCol_ResizeGrip) = [0.35_c_float, 0.35_c_float, 0.35_c_float, 0.17_c_float]
      c(:, ImGuiCol_ResizeGripHovered) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.67_c_float]
      c(:, ImGuiCol_ResizeGripActive) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.95_c_float]
      c(:, ImGuiCol_InputTextCursor) = c(:, ImGuiCol_Text)
      c(:, ImGuiCol_TabHovered) = c(:, ImGuiCol_HeaderHovered)
      call lerp4(c, ImGuiCol_Tab, ImGuiCol_Header, ImGuiCol_TitleBgActive, 0.9_c_float)
      call lerp4(c, ImGuiCol_TabSelected, ImGuiCol_HeaderActive, ImGuiCol_TitleBgActive, 0.6_c_float)
      c(:, ImGuiCol_TabSelectedOverline) = c(:, ImGuiCol_HeaderActive)
      call lerp4(c, ImGuiCol_TabDimmed, ImGuiCol_Tab, ImGuiCol_TitleBg, 0.8_c_float)
      call lerp4(c, ImGuiCol_TabDimmedSelected, ImGuiCol_TabSelected, ImGuiCol_TitleBg, 0.4_c_float)
      c(:, ImGuiCol_TabDimmedSelectedOverline) = [0.26_c_float, 0.59_c_float, 1.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_DockingPreview) = c(:, ImGuiCol_Header) * [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.7_c_float]
      c(:, ImGuiCol_DockingEmptyBg) = [0.68_c_float, 0.69_c_float, 0.73_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotLines) = [0.39_c_float, 0.39_c_float, 0.39_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotLinesHovered) = [1.0_c_float, 0.43_c_float, 0.35_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotHistogram) = [0.9_c_float, 0.7_c_float, 0.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotHistogramHovered) = [1.0_c_float, 0.45_c_float, 0.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableHeaderBg) = [0.78_c_float, 0.87_c_float, 0.98_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableBorderStrong) = [0.57_c_float, 0.57_c_float, 0.64_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableBorderLight) = [0.68_c_float, 0.68_c_float, 0.74_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableRowBg) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_TableRowBgAlt) = [0.3_c_float, 0.3_c_float, 0.3_c_float, 0.09_c_float]
      c(:, ImGuiCol_TextLink) = c(:, ImGuiCol_HeaderActive)
      c(:, ImGuiCol_TextSelectedBg) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.35_c_float]
      c(:, ImGuiCol_TreeLines) = c(:, ImGuiCol_Border)
      c(:, ImGuiCol_DragDropTarget) = [0.26_c_float, 0.59_c_float, 0.98_c_float, 0.95_c_float]
      c(:, ImGuiCol_DragDropTargetBg) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_UnsavedMarker) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_NavCursor) = c(:, ImGuiCol_HeaderHovered)
      c(:, ImGuiCol_NavWindowingHighlight) = [0.7_c_float, 0.7_c_float, 0.7_c_float, 0.7_c_float]
      c(:, ImGuiCol_NavWindowingDimBg) = [0.2_c_float, 0.2_c_float, 0.2_c_float, 0.2_c_float]
      c(:, ImGuiCol_ModalWindowDimBg) = [0.2_c_float, 0.2_c_float, 0.2_c_float, 0.35_c_float]
   endassociate
   endsubroutine style_colors_light

   subroutine style_colors_classic(st)
   !< `ImGui::StyleColorsClassic(&st)`: Dear ImGui's classic colours.
   type(ui_style), intent(inout) :: st !< Style.

   associate(c => st%colors)
      c(:, ImGuiCol_Text) = [0.9_c_float, 0.9_c_float, 0.9_c_float, 1.0_c_float]
      c(:, ImGuiCol_TextDisabled) = [0.6_c_float, 0.6_c_float, 0.6_c_float, 1.0_c_float]
      c(:, ImGuiCol_WindowBg) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.85_c_float]
      c(:, ImGuiCol_ChildBg) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_PopupBg) = [0.11_c_float, 0.11_c_float, 0.14_c_float, 0.92_c_float]
      c(:, ImGuiCol_Border) = [0.5_c_float, 0.5_c_float, 0.5_c_float, 0.5_c_float]
      c(:, ImGuiCol_BorderShadow) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_FrameBg) = [0.43_c_float, 0.43_c_float, 0.43_c_float, 0.39_c_float]
      c(:, ImGuiCol_FrameBgHovered) = [0.47_c_float, 0.47_c_float, 0.69_c_float, 0.4_c_float]
      c(:, ImGuiCol_FrameBgActive) = [0.42_c_float, 0.41_c_float, 0.64_c_float, 0.69_c_float]
      c(:, ImGuiCol_TitleBg) = [0.27_c_float, 0.27_c_float, 0.54_c_float, 0.83_c_float]
      c(:, ImGuiCol_TitleBgActive) = [0.32_c_float, 0.32_c_float, 0.63_c_float, 0.87_c_float]
      c(:, ImGuiCol_TitleBgCollapsed) = [0.4_c_float, 0.4_c_float, 0.8_c_float, 0.2_c_float]
      c(:, ImGuiCol_MenuBarBg) = [0.4_c_float, 0.4_c_float, 0.55_c_float, 0.8_c_float]
      c(:, ImGuiCol_ScrollbarBg) = [0.2_c_float, 0.25_c_float, 0.3_c_float, 0.6_c_float]
      c(:, ImGuiCol_ScrollbarGrab) = [0.4_c_float, 0.4_c_float, 0.8_c_float, 0.3_c_float]
      c(:, ImGuiCol_ScrollbarGrabHovered) = [0.4_c_float, 0.4_c_float, 0.8_c_float, 0.4_c_float]
      c(:, ImGuiCol_ScrollbarGrabActive) = [0.41_c_float, 0.39_c_float, 0.8_c_float, 0.6_c_float]
      c(:, ImGuiCol_CheckMark) = [0.9_c_float, 0.9_c_float, 0.9_c_float, 0.5_c_float]
      call lerp4(c, ImGuiCol_CheckboxSelectedBg, ImGuiCol_FrameBg, ImGuiCol_FrameBgActive, 0.65_c_float)
      c(:, ImGuiCol_SliderGrab) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.3_c_float]
      c(:, ImGuiCol_SliderGrabActive) = [0.41_c_float, 0.39_c_float, 0.8_c_float, 0.6_c_float]
      c(:, ImGuiCol_Button) = [0.35_c_float, 0.4_c_float, 0.61_c_float, 0.62_c_float]
      c(:, ImGuiCol_ButtonHovered) = [0.4_c_float, 0.48_c_float, 0.71_c_float, 0.79_c_float]
      c(:, ImGuiCol_ButtonActive) = [0.46_c_float, 0.54_c_float, 0.8_c_float, 1.0_c_float]
      c(:, ImGuiCol_Header) = [0.4_c_float, 0.4_c_float, 0.9_c_float, 0.45_c_float]
      c(:, ImGuiCol_HeaderHovered) = [0.45_c_float, 0.45_c_float, 0.9_c_float, 0.8_c_float]
      c(:, ImGuiCol_HeaderActive) = [0.53_c_float, 0.53_c_float, 0.87_c_float, 0.8_c_float]
      c(:, ImGuiCol_Separator) = [0.5_c_float, 0.5_c_float, 0.5_c_float, 0.6_c_float]
      c(:, ImGuiCol_SeparatorHovered) = [0.6_c_float, 0.6_c_float, 0.7_c_float, 1.0_c_float]
      c(:, ImGuiCol_SeparatorActive) = [0.7_c_float, 0.7_c_float, 0.9_c_float, 1.0_c_float]
      c(:, ImGuiCol_ResizeGrip) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.1_c_float]
      c(:, ImGuiCol_ResizeGripHovered) = [0.78_c_float, 0.82_c_float, 1.0_c_float, 0.6_c_float]
      c(:, ImGuiCol_ResizeGripActive) = [0.78_c_float, 0.82_c_float, 1.0_c_float, 0.9_c_float]
      c(:, ImGuiCol_InputTextCursor) = c(:, ImGuiCol_Text)
      c(:, ImGuiCol_TabHovered) = c(:, ImGuiCol_HeaderHovered)
      call lerp4(c, ImGuiCol_Tab, ImGuiCol_Header, ImGuiCol_TitleBgActive, 0.8_c_float)
      call lerp4(c, ImGuiCol_TabSelected, ImGuiCol_HeaderActive, ImGuiCol_TitleBgActive, 0.6_c_float)
      c(:, ImGuiCol_TabSelectedOverline) = c(:, ImGuiCol_HeaderActive)
      call lerp4(c, ImGuiCol_TabDimmed, ImGuiCol_Tab, ImGuiCol_TitleBg, 0.8_c_float)
      call lerp4(c, ImGuiCol_TabDimmedSelected, ImGuiCol_TabSelected, ImGuiCol_TitleBg, 0.4_c_float)
      c(:, ImGuiCol_TabDimmedSelectedOverline) = [0.53_c_float, 0.53_c_float, 0.87_c_float, 0.0_c_float]
      c(:, ImGuiCol_DockingPreview) = c(:, ImGuiCol_Header) * [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.7_c_float]
      c(:, ImGuiCol_DockingEmptyBg) = [0.2_c_float, 0.2_c_float, 0.2_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotLines) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotLinesHovered) = [0.9_c_float, 0.7_c_float, 0.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotHistogram) = [0.9_c_float, 0.7_c_float, 0.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_PlotHistogramHovered) = [1.0_c_float, 0.6_c_float, 0.0_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableHeaderBg) = [0.27_c_float, 0.27_c_float, 0.38_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableBorderStrong) = [0.31_c_float, 0.31_c_float, 0.45_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableBorderLight) = [0.26_c_float, 0.26_c_float, 0.28_c_float, 1.0_c_float]
      c(:, ImGuiCol_TableRowBg) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_TableRowBgAlt) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.07_c_float]
      c(:, ImGuiCol_TextLink) = c(:, ImGuiCol_HeaderActive)
      c(:, ImGuiCol_TextSelectedBg) = [0.0_c_float, 0.0_c_float, 1.0_c_float, 0.35_c_float]
      c(:, ImGuiCol_TreeLines) = c(:, ImGuiCol_Border)
      c(:, ImGuiCol_DragDropTarget) = [1.0_c_float, 1.0_c_float, 0.0_c_float, 0.9_c_float]
      c(:, ImGuiCol_DragDropTargetBg) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float]
      c(:, ImGuiCol_UnsavedMarker) = [0.9_c_float, 0.9_c_float, 0.9_c_float, 1.0_c_float]
      c(:, ImGuiCol_NavCursor) = c(:, ImGuiCol_HeaderHovered)
      c(:, ImGuiCol_NavWindowingHighlight) = [1.0_c_float, 1.0_c_float, 1.0_c_float, 0.7_c_float]
      c(:, ImGuiCol_NavWindowingDimBg) = [0.8_c_float, 0.8_c_float, 0.8_c_float, 0.2_c_float]
      c(:, ImGuiCol_ModalWindowDimBg) = [0.2_c_float, 0.2_c_float, 0.2_c_float, 0.35_c_float]
   endassociate
   endsubroutine style_colors_classic

   subroutine lerp4(c, dst, a, b, t)
   !< `colors[dst] = ImLerp(colors[a], colors[b], t)`: each component `a + (b - a) * t` in single precision.
   real(c_float),  intent(inout) :: c(4, 0:UI_COL_COUNT - 1) !< Colours.
   integer(c_int), intent(in)    :: dst                      !< Colour written (`ImGuiCol_` value).
   integer(c_int), intent(in)    :: a                        !< First colour.
   integer(c_int), intent(in)    :: b                        !< Second colour.
   real(c_float),  intent(in)    :: t                        !< Mix fraction.
   integer(int32)                :: k                        !< Component.

   do k = 1_int32, 4_int32
      c(k, dst) = c(k, a) + (c(k, b) - c(k, a)) * t
   enddo
   endsubroutine lerp4

   ! ---- sizes ----------------------------------------------------------------------------------------------------------

   subroutine style_scale_all_sizes(st, scale)
   !< `ImGuiStyle::ScaleAllSizes(scale)`: every spacing, padding and thickness multiplied by `scale` and truncated toward
   !< zero (`ImTrunc`, lossy: scale a fresh style), the close buttons' minimum widths only when positive and finite;
   !< `main_scale` multiplied. Fonts, alignments, angles and colours are not scaled.
   type(ui_style), intent(inout) :: st    !< Style.
   real(c_float),  intent(in)    :: scale !< Scale factor.

   st%main_scale = st%main_scale * scale
   st%window_padding(1) = trunc_f(st%window_padding(1) * scale)
   st%window_padding(2) = trunc_f(st%window_padding(2) * scale)
   st%window_rounding = trunc_f(st%window_rounding * scale)
   st%window_border_size = trunc_f(st%window_border_size * scale)
   st%window_min_size(1) = trunc_f(st%window_min_size(1) * scale)
   st%window_min_size(2) = trunc_f(st%window_min_size(2) * scale)
   st%window_border_hover_padding = trunc_f(st%window_border_hover_padding * scale)
   st%child_rounding = trunc_f(st%child_rounding * scale)
   st%child_border_size = trunc_f(st%child_border_size * scale)
   st%popup_rounding = trunc_f(st%popup_rounding * scale)
   st%popup_border_size = trunc_f(st%popup_border_size * scale)
   st%frame_padding(1) = trunc_f(st%frame_padding(1) * scale)
   st%frame_padding(2) = trunc_f(st%frame_padding(2) * scale)
   st%frame_border_size = trunc_f(st%frame_border_size * scale)
   st%frame_rounding = trunc_f(st%frame_rounding * scale)
   st%item_spacing(1) = trunc_f(st%item_spacing(1) * scale)
   st%item_spacing(2) = trunc_f(st%item_spacing(2) * scale)
   st%item_inner_spacing(1) = trunc_f(st%item_inner_spacing(1) * scale)
   st%item_inner_spacing(2) = trunc_f(st%item_inner_spacing(2) * scale)
   st%cell_padding(1) = trunc_f(st%cell_padding(1) * scale)
   st%cell_padding(2) = trunc_f(st%cell_padding(2) * scale)
   st%touch_extra_padding(1) = trunc_f(st%touch_extra_padding(1) * scale)
   st%touch_extra_padding(2) = trunc_f(st%touch_extra_padding(2) * scale)
   st%indent_spacing = trunc_f(st%indent_spacing * scale)
   st%columns_min_spacing = trunc_f(st%columns_min_spacing * scale)
   st%scrollbar_size = trunc_f(st%scrollbar_size * scale)
   st%scrollbar_rounding = trunc_f(st%scrollbar_rounding * scale)
   st%scrollbar_padding = trunc_f(st%scrollbar_padding * scale)
   st%grab_min_size = trunc_f(st%grab_min_size * scale)
   st%grab_rounding = trunc_f(st%grab_rounding * scale)
   st%log_slider_deadzone = trunc_f(st%log_slider_deadzone * scale)
   st%image_rounding = trunc_f(st%image_rounding * scale)
   st%image_border_size = trunc_f(st%image_border_size * scale)
   st%tab_rounding = trunc_f(st%tab_rounding * scale)
   st%tab_border_size = trunc_f(st%tab_border_size * scale)
   st%tab_min_width_base = trunc_f(st%tab_min_width_base * scale)
   st%tab_min_width_shrink = trunc_f(st%tab_min_width_shrink * scale)
   st%tab_bar_border_size = trunc_f(st%tab_bar_border_size * scale)
   st%tab_bar_overline_size = trunc_f(st%tab_bar_overline_size * scale)
   st%tree_lines_size = trunc_f(st%tree_lines_size * scale)
   st%tree_lines_rounding = trunc_f(st%tree_lines_rounding * scale)
   st%menu_item_rounding = trunc_f(st%menu_item_rounding * scale)
   st%selectable_rounding = trunc_f(st%selectable_rounding * scale)
   st%drag_drop_target_rounding = trunc_f(st%drag_drop_target_rounding * scale)
   st%drag_drop_target_border_size = trunc_f(st%drag_drop_target_border_size * scale)
   st%drag_drop_target_padding = trunc_f(st%drag_drop_target_padding * scale)
   st%color_marker_size = trunc_f(st%color_marker_size * scale)
   st%input_text_cursor_size = trunc_f(st%input_text_cursor_size * scale)
   st%separator_size = trunc_f(st%separator_size * scale)
   st%separator_text_border_size = trunc_f(st%separator_text_border_size * scale)
   st%separator_text_padding(1) = trunc_f(st%separator_text_padding(1) * scale)
   st%separator_text_padding(2) = trunc_f(st%separator_text_padding(2) * scale)
   st%docking_separator_size = trunc_f(st%docking_separator_size * scale)
   st%display_window_padding(1) = trunc_f(st%display_window_padding(1) * scale)
   st%display_window_padding(2) = trunc_f(st%display_window_padding(2) * scale)
   st%display_safe_area_padding(1) = trunc_f(st%display_safe_area_padding(1) * scale)
   st%display_safe_area_padding(2) = trunc_f(st%display_safe_area_padding(2) * scale)
   st%mouse_cursor_scale = trunc_f(st%mouse_cursor_scale * scale)
   if (st%tab_close_button_min_width_selected > 0.0_c_float .and. st%tab_close_button_min_width_selected /= FLT_MAX) then
      st%tab_close_button_min_width_selected = trunc_f(st%tab_close_button_min_width_selected * scale)
   endif
   if (st%tab_close_button_min_width_unselected > 0.0_c_float .and. st%tab_close_button_min_width_unselected /= FLT_MAX) then
      st%tab_close_button_min_width_unselected = trunc_f(st%tab_close_button_min_width_unselected * scale)
   endif
   endsubroutine style_scale_all_sizes

   elemental function trunc_f(x) result(r)
   !< `ImTrunc(x)`: `(float)(int)x`, toward zero (a negative fraction gives +0, as C's conversion does).
   real(c_float), intent(in) :: x !< Value.
   real(c_float)             :: r !< Truncated value.

   r = real(int(x, int32), c_float)
   endfunction trunc_f

   ! ---- FIGURE's palettes and its default theme ------------------------------------------------------------------------

   subroutine style_derive_colors(st, roles)
   !< Every colour from the twelve roles of a palette (`roles(:, UI_ROLE_*)`, r, g, b, a), as figure_native.cpp's
   !< `derive_colors`: hovered and active fills mixed toward the text colour, or away from it (toward black or white)
   !< where the mix would leave the text below 4.5:1 and below its contrast on the unmixed fill.
   type(ui_style), intent(inout) :: st                         !< Style.
   real(c_float),  intent(in)    :: roles(4, UI_ROLE_COUNT)    !< Palette roles.
   real(c_float), parameter      :: BLACK(4) = [0.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float] !< Black.

   associate(c => st%colors, bg => roles(:, UI_ROLE_BACKGROUND), sf => roles(:, UI_ROLE_SURFACE),                &
             rs => roles(:, UI_ROLE_RAISED_SURFACE), bd => roles(:, UI_ROLE_BORDER), tx => roles(:, UI_ROLE_TEXT), &
             dm => roles(:, UI_ROLE_DIMMED_TEXT), ac => roles(:, UI_ROLE_ACCENT), sel => roles(:, UI_ROLE_SELECTION))
   c(:, ImGuiCol_Text) = tx
   c(:, ImGuiCol_TextDisabled) = dm
   c(:, ImGuiCol_WindowBg) = bg
   c(:, ImGuiCol_ChildBg) = [bg(1:3), 0.0_c_float]
   c(:, ImGuiCol_PopupBg) = sf
   c(:, ImGuiCol_Border) = bd
   c(:, ImGuiCol_BorderShadow) = [BLACK(1:3), 0.0_c_float]
   c(:, ImGuiCol_FrameBg) = sf
   c(:, ImGuiCol_FrameBgHovered) = shade(sf, tx, 0.08_c_float)
   c(:, ImGuiCol_FrameBgActive) = shade(sf, tx, 0.16_c_float)
   c(:, ImGuiCol_TitleBg) = bg
   c(:, ImGuiCol_TitleBgActive) = sf
   c(:, ImGuiCol_TitleBgCollapsed) = bg
   c(:, ImGuiCol_MenuBarBg) = sf
   c(:, ImGuiCol_ScrollbarBg) = bg
   c(:, ImGuiCol_ScrollbarGrab) = bd
   c(:, ImGuiCol_ScrollbarGrabHovered) = mix_color(bd, tx, 0.20_c_float)
   c(:, ImGuiCol_ScrollbarGrabActive) = mix_color(bd, tx, 0.35_c_float)
   c(:, ImGuiCol_CheckMark) = ac
   c(:, ImGuiCol_CheckboxSelectedBg) = sf
   c(:, ImGuiCol_SliderGrab) = ac
   c(:, ImGuiCol_SliderGrabActive) = mix_color(ac, tx, 0.25_c_float)
   c(:, ImGuiCol_Button) = rs
   c(:, ImGuiCol_ButtonHovered) = shade(rs, tx, 0.10_c_float)
   c(:, ImGuiCol_ButtonActive) = shade(rs, tx, 0.20_c_float)
   c(:, ImGuiCol_Header) = sel
   c(:, ImGuiCol_HeaderHovered) = shade(sel, tx, 0.08_c_float)
   c(:, ImGuiCol_HeaderActive) = shade(sel, tx, 0.16_c_float)
   c(:, ImGuiCol_Separator) = bd
   c(:, ImGuiCol_SeparatorHovered) = [ac(1:3), 0.78_c_float]
   c(:, ImGuiCol_SeparatorActive) = ac
   c(:, ImGuiCol_ResizeGrip) = [ac(1:3), 0.20_c_float]
   c(:, ImGuiCol_ResizeGripHovered) = [ac(1:3), 0.67_c_float]
   c(:, ImGuiCol_ResizeGripActive) = [ac(1:3), 0.95_c_float]
   c(:, ImGuiCol_InputTextCursor) = tx
   c(:, ImGuiCol_TabHovered) = shade(sf, tx, 0.10_c_float)
   c(:, ImGuiCol_Tab) = sf
   c(:, ImGuiCol_TabSelected) = rs
   c(:, ImGuiCol_TabSelectedOverline) = ac
   c(:, ImGuiCol_TabDimmed) = bg
   c(:, ImGuiCol_TabDimmedSelected) = sf
   c(:, ImGuiCol_TabDimmedSelectedOverline) = bd
   c(:, ImGuiCol_DockingPreview) = [ac(1:3), 0.55_c_float]
   c(:, ImGuiCol_DockingEmptyBg) = mix_color(bg, BLACK, merge(0.25_c_float, 0.08_c_float, luminance(bg) < 0.5_real64))
   c(:, ImGuiCol_PlotLines) = dm
   c(:, ImGuiCol_PlotLinesHovered) = ac
   c(:, ImGuiCol_PlotHistogram) = ac
   c(:, ImGuiCol_PlotHistogramHovered) = mix_color(ac, tx, 0.30_c_float)
   c(:, ImGuiCol_TableHeaderBg) = sf
   c(:, ImGuiCol_TableBorderStrong) = bd
   c(:, ImGuiCol_TableBorderLight) = mix_color(bd, bg, 0.50_c_float)
   c(:, ImGuiCol_TableRowBg) = [bg(1:3), 0.0_c_float]
   c(:, ImGuiCol_TableRowBgAlt) = [tx(1:3), 0.04_c_float]
   c(:, ImGuiCol_TextLink) = ac
   c(:, ImGuiCol_TextSelectedBg) = sel
   c(:, ImGuiCol_TreeLines) = bd
   c(:, ImGuiCol_DragDropTarget) = ac
   c(:, ImGuiCol_DragDropTargetBg) = [ac(1:3), 0.10_c_float]
   c(:, ImGuiCol_UnsavedMarker) = tx
   c(:, ImGuiCol_NavCursor) = ac
   c(:, ImGuiCol_NavWindowingHighlight) = [tx(1:3), 0.70_c_float]
   c(:, ImGuiCol_NavWindowingDimBg) = [BLACK(1:3), 0.30_c_float]
   c(:, ImGuiCol_ModalWindowDimBg) = [BLACK(1:3), 0.45_c_float]
   endassociate
   endsubroutine style_derive_colors

   pure function mix_color(a, b, t) result(c)
   !< figure_native.cpp's `mix_color`: `a + (b - a) * t` per component in single precision, opaque.
   real(c_float), intent(in) :: a(4) !< First colour.
   real(c_float), intent(in) :: b(4) !< Second colour.
   real(c_float), intent(in) :: t    !< Mix fraction.
   real(c_float)             :: c(4) !< Mixed colour.
   integer(int32)            :: k    !< Component.

   do k = 1_int32, 3_int32
      c(k) = a(k) + (b(k) - a(k)) * t
   enddo
   c(4) = 1.0_c_float
   endfunction mix_color

   pure function shade(c, tx, t) result(s)
   !< `derive_colors`'s `shade`: `c` mixed toward the text colour `tx` by `t` when the text keeps 4.5:1 on it, or at
   !< least its contrast on `c`; otherwise mixed by `t` toward black (text lighter than `c`) or white.
   real(c_float), intent(in) :: c(4)   !< Fill colour.
   real(c_float), intent(in) :: tx(4)  !< Text colour.
   real(c_float), intent(in) :: t      !< Mix fraction.
   real(c_float)             :: s(4)   !< Shaded fill.
   real(c_float)             :: away(4) !< The colour mixed away from: black or white.
   real(real64)              :: ct     !< Contrast of the text on the mix toward it.

   s = mix_color(c, tx, t)
   ct = contrast(tx, s)
   if (ct >= 4.5_real64 .or. ct >= contrast(tx, c)) return
   if (luminance(tx) > luminance(c)) then
      away = [0.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float]
   else
      away = [1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float]
   endif
   s = mix_color(c, away, t)
   endfunction shade

   pure function luminance(c) result(l)
   !< figure_theme.cpp's `luminance`: WCAG 2 relative luminance of an opaque colour, in double precision.
   real(c_float), intent(in) :: c(4) !< Colour.
   real(real64)              :: l    !< Relative luminance.

   l = 0.2126_real64 * lin(real(c(1), real64)) + 0.7152_real64 * lin(real(c(2), real64)) + &
       0.0722_real64 * lin(real(c(3), real64))
   endfunction luminance

   pure function lin(v) result(r)
   !< A component linearised (sRGB): `v / 12.92` up to 0.04045, `((v + 0.055) / 1.055)**2.4` above.
   real(real64), intent(in) :: v !< Component.
   real(real64)             :: r !< Linear value.

   if (v <= 0.04045_real64) then
      r = v / 12.92_real64
   else
      r = ((v + 0.055_real64) / 1.055_real64)**2.4_real64
   endif
   endfunction lin

   pure function contrast(a, b) result(r)
   !< figure_theme.cpp's `contrast`: the WCAG 2 contrast ratio of two opaque colours (1 to 21).
   real(c_float), intent(in) :: a(4) !< First colour.
   real(c_float), intent(in) :: b(4) !< Second colour.
   real(real64)              :: r    !< Contrast ratio.
   real(real64)              :: la   !< Luminance of `a`.
   real(real64)              :: lb   !< Luminance of `b`.

   la = luminance(a)
   lb = luminance(b)
   r = (max(la, lb) + 0.05_real64) / (min(la, lb) + 0.05_real64)
   endfunction contrast

   subroutine style_default_theme(st, scale)
   !< The style of FIGURE's application after its start (figure_native.cpp: `create_contexts` then
   !< `apply_initial_style`, the theme `"seal"`, without `FIGURE_STYLE`): Dear ImGui's default style, the colours derived
   !< from the palette `seal`'s roles then its own `[imgui.colors]`, the look `seal` (Dear ImGui's geometry, every
   !< rounding 0), the sizes scaled by `scale`, the font size 15, `font_scale_main` 1 and `font_scale_dpi` `scale` (as
   !< window mode sets it; 1 in headless and remote modes, where `scale` is 1).
   type(ui_style), intent(out) :: st                      !< Style.
   real(c_float),  intent(in)  :: scale                   !< Content scale (`app%content_scale()`).
   real(c_float)               :: roles(4, UI_ROLE_COUNT) !< The palette's roles.

   ! the palette (themes/palettes/seal.toml): the roles, the colours derived, its own colours over them
   call set_hex(roles(:, UI_ROLE_BACKGROUND), '1c1915')
   call set_hex(roles(:, UI_ROLE_SURFACE), '2a2520')
   call set_hex(roles(:, UI_ROLE_RAISED_SURFACE), '3a322b')
   call set_hex(roles(:, UI_ROLE_BORDER), '3a332c')
   call set_hex(roles(:, UI_ROLE_TEXT), 'f6f2ea')
   call set_hex(roles(:, UI_ROLE_DIMMED_TEXT), '8a8278')
   call set_hex(roles(:, UI_ROLE_ACCENT), 'c8321e')
   call set_hex(roles(:, UI_ROLE_TEXT_ON_ACCENT), 'f6f2ea')
   call set_hex(roles(:, UI_ROLE_SELECTION), '3a322b')
   call set_hex(roles(:, UI_ROLE_SUCCESS), '8fa06a')
   call set_hex(roles(:, UI_ROLE_WARNING), 'c9a25a')
   call set_hex(roles(:, UI_ROLE_ERROR), 'e8664c')
   call style_derive_colors(st, roles)
   ! [imgui.colors]
   call set_hex(st%colors(:, ImGuiCol_Text), 'f6f2ea')
   call set_hex(st%colors(:, ImGuiCol_TextDisabled), '8a8278')
   call set_hex(st%colors(:, ImGuiCol_WindowBg), '1c1915')
   call set_hex(st%colors(:, ImGuiCol_ChildBg), '1c1915', 0.0_real64)
   call set_hex(st%colors(:, ImGuiCol_PopupBg), '1c1915', 0.97_real64)
   call set_hex(st%colors(:, ImGuiCol_Border), '3a332c')
   call set_hex(st%colors(:, ImGuiCol_BorderShadow), '000000', 0.0_real64)
   call set_hex(st%colors(:, ImGuiCol_FrameBg), '2a2520')
   call set_hex(st%colors(:, ImGuiCol_FrameBgHovered), '3a322b')
   call set_hex(st%colors(:, ImGuiCol_FrameBgActive), '4a4038')
   call set_hex(st%colors(:, ImGuiCol_TitleBg), '14120f')
   call set_hex(st%colors(:, ImGuiCol_TitleBgActive), '2a2520')
   call set_hex(st%colors(:, ImGuiCol_TitleBgCollapsed), '14120f')
   call set_hex(st%colors(:, ImGuiCol_MenuBarBg), '14120f')
   call set_hex(st%colors(:, ImGuiCol_ScrollbarBg), '1c1915')
   call set_hex(st%colors(:, ImGuiCol_ScrollbarGrab), '3a332c')
   call set_hex(st%colors(:, ImGuiCol_ScrollbarGrabHovered), '4a4038')
   call set_hex(st%colors(:, ImGuiCol_ScrollbarGrabActive), '5a4e44')
   call set_hex(st%colors(:, ImGuiCol_CheckMark), 'f08a72')
   call set_hex(st%colors(:, ImGuiCol_SliderGrab), 'd9442c')
   call set_hex(st%colors(:, ImGuiCol_SliderGrabActive), 'f08a72')
   call set_hex(st%colors(:, ImGuiCol_Button), '3a322b')
   call set_hex(st%colors(:, ImGuiCol_ButtonHovered), '952414')
   call set_hex(st%colors(:, ImGuiCol_ButtonActive), 'c8321e')
   call set_hex(st%colors(:, ImGuiCol_Header), '3a322b')
   call set_hex(st%colors(:, ImGuiCol_HeaderHovered), '3a322b')
   call set_hex(st%colors(:, ImGuiCol_HeaderActive), '4a4038')
   call set_hex(st%colors(:, ImGuiCol_Separator), '3a332c')
   call set_hex(st%colors(:, ImGuiCol_SeparatorHovered), 'd9442c', 0.78_real64)
   call set_hex(st%colors(:, ImGuiCol_SeparatorActive), 'd9442c')
   call set_hex(st%colors(:, ImGuiCol_ResizeGrip), 'd9442c', 0.20_real64)
   call set_hex(st%colors(:, ImGuiCol_ResizeGripHovered), 'd9442c', 0.67_real64)
   call set_hex(st%colors(:, ImGuiCol_ResizeGripActive), 'd9442c', 0.95_real64)
   call set_hex(st%colors(:, ImGuiCol_InputTextCursor), 'f6f2ea')
   call set_hex(st%colors(:, ImGuiCol_Tab), '2a2520')
   call set_hex(st%colors(:, ImGuiCol_TabHovered), '3a322b')
   call set_hex(st%colors(:, ImGuiCol_TabSelected), '4a4038')
   call set_hex(st%colors(:, ImGuiCol_TabSelectedOverline), 'd9442c')
   call set_hex(st%colors(:, ImGuiCol_TabDimmed), '14120f')
   call set_hex(st%colors(:, ImGuiCol_TabDimmedSelected), '2a2520')
   call set_hex(st%colors(:, ImGuiCol_TabDimmedSelectedOverline), '3a332c')
   call set_hex(st%colors(:, ImGuiCol_PlotLines), 'e9e2d4')
   call set_hex(st%colors(:, ImGuiCol_PlotLinesHovered), 'f08a72')
   call set_hex(st%colors(:, ImGuiCol_PlotHistogram), 'c9a25a')
   call set_hex(st%colors(:, ImGuiCol_PlotHistogramHovered), 'f08a72')
   call set_hex(st%colors(:, ImGuiCol_TableHeaderBg), '2a2520')
   call set_hex(st%colors(:, ImGuiCol_TableBorderStrong), '3a332c')
   call set_hex(st%colors(:, ImGuiCol_TableBorderLight), '2a2520')
   call set_hex(st%colors(:, ImGuiCol_TextLink), 'f08a72')
   call set_hex(st%colors(:, ImGuiCol_TextSelectedBg), 'd9442c', 0.35_real64)
   call set_hex(st%colors(:, ImGuiCol_TreeLines), '3a332c')
   call set_hex(st%colors(:, ImGuiCol_DragDropTarget), 'f08a72')
   call set_hex(st%colors(:, ImGuiCol_DragDropTargetBg), 'd9442c', 0.10_real64)
   call set_hex(st%colors(:, ImGuiCol_UnsavedMarker), 'f6f2ea')
   call set_hex(st%colors(:, ImGuiCol_NavCursor), 'f08a72')
   call set_hex(st%colors(:, ImGuiCol_DockingPreview), 'd9442c', 0.55_real64)
   call set_hex(st%colors(:, ImGuiCol_DockingEmptyBg), '14120f')
   ! the look (themes/looks/seal.toml): Dear ImGui's geometry (st is a fresh style: intent(out)), every corner square
   st%window_rounding = 0.0_c_float
   st%child_rounding = 0.0_c_float
   st%frame_rounding = 0.0_c_float
   st%popup_rounding = 0.0_c_float
   st%scrollbar_rounding = 0.0_c_float
   st%grab_rounding = 0.0_c_float
   st%tab_rounding = 0.0_c_float
   call style_scale_all_sizes(st, scale)
   ! commit_style: the font sizes of create_contexts kept
   st%font_size_base = DEFAULT_FONT_SIZE
   st%font_scale_main = 1.0_c_float
   st%font_scale_dpi = scale
   endsubroutine style_default_theme

   subroutine set_hex(c, hex, alpha)
   !< A colour from `"rrggbb"` as figure_theme.cpp's `hex_color` reads it (each byte `/ 255.0f`), its alpha 1 or
   !< `alpha` (a theme file's number, read in double precision, then made a float).
   real(c_float),    intent(out)          :: c(4)  !< Colour.
   character(len=6), intent(in)           :: hex   !< Six hexadecimal digits, lower case.
   real(real64),     intent(in), optional :: alpha !< Alpha.
   integer(int32)                         :: k     !< Component.

   do k = 1_int32, 3_int32
      c(k) = real(16_int32 * (index('0123456789abcdef', hex(2 * k - 1:2 * k - 1)) - 1_int32) + &
                  index('0123456789abcdef', hex(2 * k:2 * k)) - 1_int32, c_float) / 255.0_c_float
   enddo
   c(4) = 1.0_c_float
   if (present(alpha)) c(4) = real(alpha, c_float)
   endsubroutine set_hex

   ! ---- fields and colours by name -------------------------------------------------------------------------------------

   pure function style_var_index(name) result(i)
   !< The index (1 to `UI_STYLE_VARS`) of the field `name` (`ImGuiStyle`'s, as `ig_set_style_var` takes it:
   !< `WindowPadding`, `Alpha`, ...); 0 if unknown.
   character(len=*), intent(in) :: name !< Field name.
   integer(int32)               :: i    !< Index, 0 if unknown.
   integer(int32)               :: n    !< Its length without trailing blanks.

   n = len_trim(name)
   if (n > UI_STYLE_NAME_LEN) then
      i = 0_int32
      return
   endif
   do i = 1_int32, UI_STYLE_VARS ! `VAR_NAMES(i) == name` (blank-padded), comparing only names of its length
      if (VAR_LENS(i) /= n) cycle
      if (VAR_NAMES(i)(1:n) == name(1:n)) return
   enddo
   i = 0_int32
   endfunction style_var_index

   pure function style_var_name(i) result(name)
   !< The name of the field of index `i`, blank-padded; blank if `i` is out of range.
   integer(int32), intent(in)       :: i    !< Index.
   character(len=UI_STYLE_NAME_LEN) :: name !< Field name.

   name = ''
   if (i >= 1_int32 .and. i <= UI_STYLE_VARS) name = VAR_NAMES(i)
   endfunction style_var_name

   pure function style_var_kind(i) result(kind)
   !< The kind of the field of index `i`: `UI_STYLE_FLOAT`, `UI_STYLE_VEC2`, `UI_STYLE_BOOL` or `UI_STYLE_INT`; 0 if
   !< `i` is out of range.
   integer(int32), intent(in) :: i    !< Index.
   integer(int32)             :: kind !< Kind.

   kind = 0_int32
   if (i >= 1_int32 .and. i <= UI_STYLE_VARS) kind = VAR_KINDS(i)
   endfunction style_var_kind

   pure subroutine style_get_var(st, i, v)
   !< The field of index `i`: a number in `v(1)`, a pair in `v`, a logical as 0 or 1 in `v(1)`, an integer's value in
   !< `v(1)`; the rest 0 (all 0 for an index out of range).
   type(ui_style), intent(in)  :: st   !< Style.
   integer(int32), intent(in)  :: i    !< Index.
   real(c_float),  intent(out) :: v(2) !< Value(s).

   v = 0.0_c_float
   select case (i)
   case (1)
      v(1) = st%alpha
   case (2)
      v(1) = st%disabled_alpha
   case (3)
      v = st%window_padding
   case (4)
      v(1) = st%window_rounding
   case (5)
      v(1) = st%window_border_size
   case (6)
      v(1) = st%window_border_hover_padding
   case (7)
      v = st%window_min_size
   case (8)
      v = st%window_title_align
   case (9)
      v(1) = real(st%window_menu_button_position, c_float)
   case (10)
      v(1) = st%child_rounding
   case (11)
      v(1) = st%child_border_size
   case (12)
      v(1) = st%popup_rounding
   case (13)
      v(1) = st%popup_border_size
   case (14)
      v = st%frame_padding
   case (15)
      v(1) = st%frame_rounding
   case (16)
      v(1) = st%frame_border_size
   case (17)
      v = st%item_spacing
   case (18)
      v = st%item_inner_spacing
   case (19)
      v = st%cell_padding
   case (20)
      v = st%touch_extra_padding
   case (21)
      v(1) = st%indent_spacing
   case (22)
      v(1) = st%columns_min_spacing
   case (23)
      v(1) = st%scrollbar_size
   case (24)
      v(1) = st%scrollbar_rounding
   case (25)
      v(1) = st%scrollbar_padding
   case (26)
      v(1) = st%grab_min_size
   case (27)
      v(1) = st%grab_rounding
   case (28)
      v(1) = st%log_slider_deadzone
   case (29)
      v(1) = st%image_rounding
   case (30)
      v(1) = st%image_border_size
   case (31)
      v(1) = st%tab_rounding
   case (32)
      v(1) = st%tab_border_size
   case (33)
      v(1) = st%tab_min_width_base
   case (34)
      v(1) = st%tab_min_width_shrink
   case (35)
      v(1) = st%tab_close_button_min_width_selected
   case (36)
      v(1) = st%tab_close_button_min_width_unselected
   case (37)
      v(1) = st%tab_bar_border_size
   case (38)
      v(1) = st%tab_bar_overline_size
   case (39)
      v(1) = st%table_angled_headers_angle
   case (40)
      v = st%table_angled_headers_text_align
   case (41)
      v(1) = real(st%tree_lines_flags, c_float)
   case (42)
      v(1) = st%tree_lines_size
   case (43)
      v(1) = st%tree_lines_rounding
   case (44)
      v(1) = st%menu_item_rounding
   case (45)
      v(1) = st%selectable_rounding
   case (46)
      v(1) = st%drag_drop_target_rounding
   case (47)
      v(1) = st%drag_drop_target_border_size
   case (48)
      v(1) = st%drag_drop_target_padding
   case (49)
      v(1) = st%color_marker_size
   case (50)
      v(1) = real(st%color_button_position, c_float)
   case (51)
      v = st%button_text_align
   case (52)
      v = st%selectable_text_align
   case (53)
      v(1) = st%input_text_cursor_size
   case (54)
      v(1) = st%separator_size
   case (55)
      v(1) = st%separator_text_border_size
   case (56)
      v = st%separator_text_align
   case (57)
      v = st%separator_text_padding
   case (58)
      v = st%display_window_padding
   case (59)
      v = st%display_safe_area_padding
   case (60)
      v(1) = merge(1.0_c_float, 0.0_c_float, st%docking_node_has_close_button)
   case (61)
      v(1) = st%docking_separator_size
   case (62)
      v(1) = st%mouse_cursor_scale
   case (63)
      v = st%symbol_arrow_size_factor
   case (64)
      v(1) = st%symbol_arrow_thickness_factor
   case (65)
      v(1) = merge(1.0_c_float, 0.0_c_float, st%anti_aliased_lines)
   case (66)
      v(1) = merge(1.0_c_float, 0.0_c_float, st%anti_aliased_line_ends)
   case (67)
      v(1) = merge(1.0_c_float, 0.0_c_float, st%anti_aliased_fill)
   case (68)
      v(1) = st%curve_tessellation_max_error
   case (69)
      v(1) = st%circle_tessellation_max_error
   case (70)
      v(1) = st%hover_stationary_delay
   case (71)
      v(1) = st%hover_delay_short
   case (72)
      v(1) = st%hover_delay_normal
   case (73)
      v(1) = real(st%hover_flags_for_tooltip_mouse, c_float)
   case (74)
      v(1) = real(st%hover_flags_for_tooltip_nav, c_float)
   endselect
   endsubroutine style_get_var

   pure subroutine style_set_var(st, i, v)
   !< Write the field of index `i` from `v` as `style_get_var` gives it: as figure_native.cpp's `write_var`, a logical
   !< is `v(1) /= 0`, an integer `int(v(1))`; nothing for an index out of range.
   type(ui_style), intent(inout) :: st   !< Style.
   integer(int32), intent(in)    :: i    !< Index.
   real(c_float),  intent(in)    :: v(2) !< Value(s).

   select case (i)
   case (1)
      st%alpha = v(1)
   case (2)
      st%disabled_alpha = v(1)
   case (3)
      st%window_padding = v
   case (4)
      st%window_rounding = v(1)
   case (5)
      st%window_border_size = v(1)
   case (6)
      st%window_border_hover_padding = v(1)
   case (7)
      st%window_min_size = v
   case (8)
      st%window_title_align = v
   case (9)
      st%window_menu_button_position = int(v(1), int32)
   case (10)
      st%child_rounding = v(1)
   case (11)
      st%child_border_size = v(1)
   case (12)
      st%popup_rounding = v(1)
   case (13)
      st%popup_border_size = v(1)
   case (14)
      st%frame_padding = v
   case (15)
      st%frame_rounding = v(1)
   case (16)
      st%frame_border_size = v(1)
   case (17)
      st%item_spacing = v
   case (18)
      st%item_inner_spacing = v
   case (19)
      st%cell_padding = v
   case (20)
      st%touch_extra_padding = v
   case (21)
      st%indent_spacing = v(1)
   case (22)
      st%columns_min_spacing = v(1)
   case (23)
      st%scrollbar_size = v(1)
   case (24)
      st%scrollbar_rounding = v(1)
   case (25)
      st%scrollbar_padding = v(1)
   case (26)
      st%grab_min_size = v(1)
   case (27)
      st%grab_rounding = v(1)
   case (28)
      st%log_slider_deadzone = v(1)
   case (29)
      st%image_rounding = v(1)
   case (30)
      st%image_border_size = v(1)
   case (31)
      st%tab_rounding = v(1)
   case (32)
      st%tab_border_size = v(1)
   case (33)
      st%tab_min_width_base = v(1)
   case (34)
      st%tab_min_width_shrink = v(1)
   case (35)
      st%tab_close_button_min_width_selected = v(1)
   case (36)
      st%tab_close_button_min_width_unselected = v(1)
   case (37)
      st%tab_bar_border_size = v(1)
   case (38)
      st%tab_bar_overline_size = v(1)
   case (39)
      st%table_angled_headers_angle = v(1)
   case (40)
      st%table_angled_headers_text_align = v
   case (41)
      st%tree_lines_flags = int(v(1), int32)
   case (42)
      st%tree_lines_size = v(1)
   case (43)
      st%tree_lines_rounding = v(1)
   case (44)
      st%menu_item_rounding = v(1)
   case (45)
      st%selectable_rounding = v(1)
   case (46)
      st%drag_drop_target_rounding = v(1)
   case (47)
      st%drag_drop_target_border_size = v(1)
   case (48)
      st%drag_drop_target_padding = v(1)
   case (49)
      st%color_marker_size = v(1)
   case (50)
      st%color_button_position = int(v(1), int32)
   case (51)
      st%button_text_align = v
   case (52)
      st%selectable_text_align = v
   case (53)
      st%input_text_cursor_size = v(1)
   case (54)
      st%separator_size = v(1)
   case (55)
      st%separator_text_border_size = v(1)
   case (56)
      st%separator_text_align = v
   case (57)
      st%separator_text_padding = v
   case (58)
      st%display_window_padding = v
   case (59)
      st%display_safe_area_padding = v
   case (60)
      st%docking_node_has_close_button = v(1) /= 0.0_c_float
   case (61)
      st%docking_separator_size = v(1)
   case (62)
      st%mouse_cursor_scale = v(1)
   case (63)
      st%symbol_arrow_size_factor = v
   case (64)
      st%symbol_arrow_thickness_factor = v(1)
   case (65)
      st%anti_aliased_lines = v(1) /= 0.0_c_float
   case (66)
      st%anti_aliased_line_ends = v(1) /= 0.0_c_float
   case (67)
      st%anti_aliased_fill = v(1) /= 0.0_c_float
   case (68)
      st%curve_tessellation_max_error = v(1)
   case (69)
      st%circle_tessellation_max_error = v(1)
   case (70)
      st%hover_stationary_delay = v(1)
   case (71)
      st%hover_delay_short = v(1)
   case (72)
      st%hover_delay_normal = v(1)
   case (73)
      st%hover_flags_for_tooltip_mouse = int(v(1), int32)
   case (74)
      st%hover_flags_for_tooltip_nav = int(v(1), int32)
   endselect
   endsubroutine style_set_var

   pure function style_color_index(name) result(i)
   !< The `ImGuiCol_` value of the colour `name` (Dear ImGui's `GetStyleColorName`: `Text`, `WindowBg`, ...); -1 if
   !< unknown.
   character(len=*), intent(in) :: name !< Colour name.
   integer(int32)               :: i    !< `ImGuiCol_` value, -1 if unknown.
   integer(int32)               :: n    !< Its length without trailing blanks.

   n = len_trim(name)
   if (n > UI_STYLE_NAME_LEN) then
      i = -1_int32
      return
   endif
   do i = 0_int32, UI_COL_COUNT - 1_int32 ! `COL_NAMES(i) == name` (blank-padded), comparing only names of its length
      if (COL_LENS(i) /= n) cycle
      if (COL_NAMES(i)(1:n) == name(1:n)) return
   enddo
   i = -1_int32
   endfunction style_color_index

   pure function style_color_name(i) result(name)
   !< The name of the colour `i` (`GetStyleColorName(i)`), blank-padded; blank if `i` is out of range.
   integer(int32), intent(in)       :: i    !< `ImGuiCol_` value.
   character(len=UI_STYLE_NAME_LEN) :: name !< Colour name.

   name = ''
   if (i >= 0_int32 .and. i < UI_COL_COUNT) name = COL_NAMES(i)
   endfunction style_color_name
endmodule figure_ui_style
