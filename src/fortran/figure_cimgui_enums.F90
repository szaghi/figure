!< figure_cimgui_enums, Dear ImGui enumerators.
module figure_cimgui_enums
!< figure_cimgui_enums, Dear ImGui enumerators.
!<
!< The 769 enumerators of the 43 public Dear ImGui enums, their values Dear ImGui 1.93.1 WIP's (docking branch, commit
!< cf53467). Names are the C names; combine flags with `ior`. FIGURE's own source since szaghi/figure#15 P27, frozen:
!< the values were generated once from the cimgui metadata, which the repository no longer holds; the public API
!< re-exports them, so they do not change.
use, intrinsic :: iso_c_binding, only : c_int

implicit none
private
public :: ImDrawFlags_None, ImDrawFlags_RoundTopLeft, ImDrawFlags_RoundTopRight, ImDrawFlags_RoundBottomLeft
public :: ImDrawFlags_RoundBottomRight, ImDrawFlags_RoundNone, ImDrawFlags_RoundAll, ImDrawFlags_RoundTop, ImDrawFlags_RoundBottom
public :: ImDrawFlags_RoundLeft, ImDrawFlags_RoundRight, ImDrawFlags_Closed, ImDrawFlags_JoinMiter, ImDrawFlags_CapSquare
public :: ImDrawFlags_AAFill, ImDrawFlags_AALines, ImDrawFlags_AALineEnds, ImDrawFlags_StrokeInside, ImDrawFlags_StrokeCenter
public :: ImDrawFlags_StrokeCenterBiased, ImDrawFlags_StrokeOutside, ImDrawFlags_StrokeLegacy, ImDrawFlags_TextNoPixelSnap
public :: ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_UseVtxOffset, ImDrawFlags_AllowTexForRoundCorners_, ImDrawFlags_RoundMask_
public :: ImDrawFlags_AllowInPushScope_, ImDrawFlags_AllowInFrameScope_, ImDrawFlags_StrokeMask_, ImDrawFlags_InvalidMask_
public :: ImFontAtlasFlags_None, ImFontAtlasFlags_NoPowerOfTwoHeight, ImFontAtlasFlags_NoMouseCursors, ImFontAtlasFlags_NoBakedLines
public :: ImFontAtlasFlags_NoBakedRoundCorners, ImFontFlags_None, ImFontFlags_NoLoadError, ImFontFlags_NoLoadGlyphs
public :: ImFontFlags_LockBakedSizes, ImFontFlags_ImplicitRefSize, ImGuiBackendFlags_None, ImGuiBackendFlags_HasGamepad
public :: ImGuiBackendFlags_HasMouseCursors, ImGuiBackendFlags_HasSetMousePos, ImGuiBackendFlags_RendererHasVtxOffset
public :: ImGuiBackendFlags_RendererHasTextures, ImGuiBackendFlags_RendererHasViewports, ImGuiBackendFlags_PlatformHasViewports
public :: ImGuiBackendFlags_HasMouseHoveredViewport, ImGuiBackendFlags_HasParentViewport, ImGuiButtonFlags_None
public :: ImGuiButtonFlags_MouseButtonLeft, ImGuiButtonFlags_MouseButtonRight, ImGuiButtonFlags_MouseButtonMiddle
public :: ImGuiButtonFlags_MouseButtonMask_, ImGuiButtonFlags_EnableNav, ImGuiButtonFlags_AllowOverlap, ImGuiChildFlags_None
public :: ImGuiChildFlags_Borders, ImGuiChildFlags_AlwaysUseWindowPadding, ImGuiChildFlags_ResizeX, ImGuiChildFlags_ResizeY
public :: ImGuiChildFlags_AutoResizeX, ImGuiChildFlags_AutoResizeY, ImGuiChildFlags_AlwaysAutoResize, ImGuiChildFlags_FrameStyle
public :: ImGuiChildFlags_NavFlattened, ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCol_WindowBg, ImGuiCol_ChildBg, ImGuiCol_PopupBg
public :: ImGuiCol_Border, ImGuiCol_BorderShadow, ImGuiCol_FrameBg, ImGuiCol_FrameBgHovered, ImGuiCol_FrameBgActive
public :: ImGuiCol_TitleBg, ImGuiCol_TitleBgActive, ImGuiCol_TitleBgCollapsed, ImGuiCol_MenuBarBg, ImGuiCol_ScrollbarBg
public :: ImGuiCol_ScrollbarGrab, ImGuiCol_ScrollbarGrabHovered, ImGuiCol_ScrollbarGrabActive, ImGuiCol_CheckMark
public :: ImGuiCol_CheckboxSelectedBg, ImGuiCol_SliderGrab, ImGuiCol_SliderGrabActive, ImGuiCol_Button, ImGuiCol_ButtonHovered
public :: ImGuiCol_ButtonActive, ImGuiCol_Header, ImGuiCol_HeaderHovered, ImGuiCol_HeaderActive, ImGuiCol_Separator
public :: ImGuiCol_SeparatorHovered, ImGuiCol_SeparatorActive, ImGuiCol_ResizeGrip, ImGuiCol_ResizeGripHovered
public :: ImGuiCol_ResizeGripActive, ImGuiCol_InputTextCursor, ImGuiCol_TabHovered, ImGuiCol_Tab, ImGuiCol_TabSelected
public :: ImGuiCol_TabSelectedOverline, ImGuiCol_TabDimmed, ImGuiCol_TabDimmedSelected, ImGuiCol_TabDimmedSelectedOverline
public :: ImGuiCol_DockingPreview, ImGuiCol_DockingEmptyBg, ImGuiCol_PlotLines, ImGuiCol_PlotLinesHovered, ImGuiCol_PlotHistogram
public :: ImGuiCol_PlotHistogramHovered, ImGuiCol_TableHeaderBg, ImGuiCol_TableBorderStrong, ImGuiCol_TableBorderLight
public :: ImGuiCol_TableRowBg, ImGuiCol_TableRowBgAlt, ImGuiCol_TextLink, ImGuiCol_TextSelectedBg, ImGuiCol_TreeLines
public :: ImGuiCol_DragDropTarget, ImGuiCol_DragDropTargetBg, ImGuiCol_UnsavedMarker, ImGuiCol_NavCursor
public :: ImGuiCol_NavWindowingHighlight, ImGuiCol_NavWindowingDimBg, ImGuiCol_ModalWindowDimBg, ImGuiCol_COUNT
public :: ImGuiColorEditFlags_None, ImGuiColorEditFlags_NoAlpha, ImGuiColorEditFlags_NoPicker, ImGuiColorEditFlags_NoOptions
public :: ImGuiColorEditFlags_NoSmallPreview, ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoTooltip
public :: ImGuiColorEditFlags_NoLabel, ImGuiColorEditFlags_NoSidePreview, ImGuiColorEditFlags_NoDragDrop
public :: ImGuiColorEditFlags_NoBorder, ImGuiColorEditFlags_NoColorMarkers, ImGuiColorEditFlags_AlphaOpaque
public :: ImGuiColorEditFlags_AlphaNoBg, ImGuiColorEditFlags_AlphaPreviewHalf, ImGuiColorEditFlags_AlphaBar, ImGuiColorEditFlags_HDR
public :: ImGuiColorEditFlags_DisplayRGB, ImGuiColorEditFlags_DisplayHSV, ImGuiColorEditFlags_DisplayHex, ImGuiColorEditFlags_Uint8
public :: ImGuiColorEditFlags_Float, ImGuiColorEditFlags_PickerHueBar, ImGuiColorEditFlags_PickerHueWheel
public :: ImGuiColorEditFlags_PickerNoRotate, ImGuiColorEditFlags_InputRGB, ImGuiColorEditFlags_InputHSV
public :: ImGuiColorEditFlags_DefaultOptions_, ImGuiColorEditFlags_AlphaMask_, ImGuiColorEditFlags_DisplayMask_
public :: ImGuiColorEditFlags_DataTypeMask_, ImGuiColorEditFlags_PickerMask_, ImGuiColorEditFlags_InputMask_, ImGuiComboFlags_None
public :: ImGuiComboFlags_PopupAlignLeft, ImGuiComboFlags_HeightSmall, ImGuiComboFlags_HeightRegular, ImGuiComboFlags_HeightLarge
public :: ImGuiComboFlags_HeightLargest, ImGuiComboFlags_NoArrowButton, ImGuiComboFlags_NoPreview, ImGuiComboFlags_WidthFitPreview
public :: ImGuiComboFlags_HeightMask_, ImGuiCond_None, ImGuiCond_Always, ImGuiCond_Once, ImGuiCond_FirstUseEver, ImGuiCond_Appearing
public :: ImGuiConfigFlags_None, ImGuiConfigFlags_NavEnableKeyboard, ImGuiConfigFlags_NavEnableGamepad, ImGuiConfigFlags_NoMouse
public :: ImGuiConfigFlags_NoMouseCursorChange, ImGuiConfigFlags_NoKeyboard, ImGuiConfigFlags_DockingEnable
public :: ImGuiConfigFlags_ViewportsEnable, ImGuiConfigFlags_IsSRGB, ImGuiConfigFlags_IsTouchScreen, ImGuiDataType_S8
public :: ImGuiDataType_U8, ImGuiDataType_S16, ImGuiDataType_U16, ImGuiDataType_S32, ImGuiDataType_U32, ImGuiDataType_S64
public :: ImGuiDataType_U64, ImGuiDataType_Float, ImGuiDataType_Double, ImGuiDataType_Bool, ImGuiDataType_String
public :: ImGuiDataType_COUNT, ImGuiDir_None, ImGuiDir_Left, ImGuiDir_Right, ImGuiDir_Up, ImGuiDir_Down, ImGuiDir_COUNT
public :: ImGuiDockNodeFlags_None, ImGuiDockNodeFlags_KeepAliveOnly, ImGuiDockNodeFlags_NoDockingOverCentralNode
public :: ImGuiDockNodeFlags_PassthruCentralNode, ImGuiDockNodeFlags_NoDockingSplit, ImGuiDockNodeFlags_NoResize
public :: ImGuiDockNodeFlags_AutoHideTabBar, ImGuiDockNodeFlags_NoUndocking, ImGuiDragDropFlags_None
public :: ImGuiDragDropFlags_SourceNoPreviewTooltip, ImGuiDragDropFlags_SourceNoDisableHover
public :: ImGuiDragDropFlags_SourceNoHoldToOpenOthers, ImGuiDragDropFlags_SourceAllowNullID, ImGuiDragDropFlags_SourceExtern
public :: ImGuiDragDropFlags_PayloadAutoExpire, ImGuiDragDropFlags_PayloadNoCrossContext, ImGuiDragDropFlags_PayloadNoCrossProcess
public :: ImGuiDragDropFlags_AcceptBeforeDelivery, ImGuiDragDropFlags_AcceptNoDrawDefaultRect
public :: ImGuiDragDropFlags_AcceptNoPreviewTooltip, ImGuiDragDropFlags_AcceptDrawAsHovered, ImGuiDragDropFlags_AcceptPeekOnly
public :: ImGuiFocusedFlags_None, ImGuiFocusedFlags_ChildWindows, ImGuiFocusedFlags_RootWindow, ImGuiFocusedFlags_AnyWindow
public :: ImGuiFocusedFlags_NoPopupHierarchy, ImGuiFocusedFlags_DockHierarchy, ImGuiFocusedFlags_RootAndChildWindows
public :: ImGuiHoveredFlags_None, ImGuiHoveredFlags_ChildWindows, ImGuiHoveredFlags_RootWindow, ImGuiHoveredFlags_AnyWindow
public :: ImGuiHoveredFlags_NoPopupHierarchy, ImGuiHoveredFlags_DockHierarchy, ImGuiHoveredFlags_AllowWhenBlockedByPopup
public :: ImGuiHoveredFlags_AllowWhenBlockedByActiveItem, ImGuiHoveredFlags_AllowWhenOverlappedByItem
public :: ImGuiHoveredFlags_AllowWhenOverlappedByWindow, ImGuiHoveredFlags_AllowWhenDisabled, ImGuiHoveredFlags_NoNavOverride
public :: ImGuiHoveredFlags_AllowWhenOverlapped, ImGuiHoveredFlags_RectOnly, ImGuiHoveredFlags_RootAndChildWindows
public :: ImGuiHoveredFlags_ForTooltip, ImGuiHoveredFlags_Stationary, ImGuiHoveredFlags_DelayNone, ImGuiHoveredFlags_DelayShort
public :: ImGuiHoveredFlags_DelayNormal, ImGuiHoveredFlags_NoSharedDelay, ImGuiInputFlags_None, ImGuiInputFlags_Repeat
public :: ImGuiInputFlags_RouteActive, ImGuiInputFlags_RouteFocused, ImGuiInputFlags_RouteGlobal, ImGuiInputFlags_RouteAlways
public :: ImGuiInputFlags_RouteOverFocused, ImGuiInputFlags_RouteOverActive, ImGuiInputFlags_RouteUnlessBgFocused
public :: ImGuiInputFlags_RouteFromRootWindow, ImGuiInputFlags_Tooltip, ImGuiInputTextFlags_None, ImGuiInputTextFlags_CharsDecimal
public :: ImGuiInputTextFlags_CharsHexadecimal, ImGuiInputTextFlags_CharsScientific, ImGuiInputTextFlags_CharsUppercase
public :: ImGuiInputTextFlags_CharsNoBlank, ImGuiInputTextFlags_AllowTabInput, ImGuiInputTextFlags_EnterReturnsTrue
public :: ImGuiInputTextFlags_EscapeClearsAll, ImGuiInputTextFlags_CtrlEnterForNewLine, ImGuiInputTextFlags_ReadOnly
public :: ImGuiInputTextFlags_Password, ImGuiInputTextFlags_AlwaysOverwrite, ImGuiInputTextFlags_AutoSelectAll
public :: ImGuiInputTextFlags_ParseEmptyRefVal, ImGuiInputTextFlags_DisplayEmptyRefVal, ImGuiInputTextFlags_NoHorizontalScroll
public :: ImGuiInputTextFlags_NoUndoRedo, ImGuiInputTextFlags_ElideLeft, ImGuiInputTextFlags_CallbackCompletion
public :: ImGuiInputTextFlags_CallbackHistory, ImGuiInputTextFlags_CallbackAlways, ImGuiInputTextFlags_CallbackCharFilter
public :: ImGuiInputTextFlags_CallbackResize, ImGuiInputTextFlags_CallbackEdit, ImGuiInputTextFlags_WordWrap, ImGuiItemFlags_None
public :: ImGuiItemFlags_NoTabStop, ImGuiItemFlags_NoNav, ImGuiItemFlags_NoNavDefaultFocus, ImGuiItemFlags_ButtonRepeat
public :: ImGuiItemFlags_AutoClosePopups, ImGuiItemFlags_AllowDuplicateId, ImGuiItemFlags_Disabled
public :: ImGuiItemFlags_LiveEditOnInputText, ImGuiItemFlags_LiveEditOnInputScalar, ImGuiItemFlags_LiveEditOnInput
public :: ImGuiItemFlags_MixedValue, ImGuiKey_None, ImGuiKey_NamedKey_BEGIN, ImGuiKey_Tab, ImGuiKey_LeftArrow, ImGuiKey_RightArrow
public :: ImGuiKey_UpArrow, ImGuiKey_DownArrow, ImGuiKey_PageUp, ImGuiKey_PageDown, ImGuiKey_Home, ImGuiKey_End, ImGuiKey_Insert
public :: ImGuiKey_Delete, ImGuiKey_Backspace, ImGuiKey_Space, ImGuiKey_Enter, ImGuiKey_Escape, ImGuiKey_LeftCtrl
public :: ImGuiKey_LeftShift, ImGuiKey_LeftAlt, ImGuiKey_LeftSuper, ImGuiKey_RightCtrl, ImGuiKey_RightShift, ImGuiKey_RightAlt
public :: ImGuiKey_RightSuper, ImGuiKey_Menu, ImGuiKey_0, ImGuiKey_1, ImGuiKey_2, ImGuiKey_3, ImGuiKey_4, ImGuiKey_5, ImGuiKey_6
public :: ImGuiKey_7, ImGuiKey_8, ImGuiKey_9, ImGuiKey_A, ImGuiKey_B, ImGuiKey_C, ImGuiKey_D, ImGuiKey_E, ImGuiKey_F, ImGuiKey_G
public :: ImGuiKey_H, ImGuiKey_I, ImGuiKey_J, ImGuiKey_K, ImGuiKey_L, ImGuiKey_M, ImGuiKey_N, ImGuiKey_O, ImGuiKey_P, ImGuiKey_Q
public :: ImGuiKey_R, ImGuiKey_S, ImGuiKey_T, ImGuiKey_U, ImGuiKey_V, ImGuiKey_W, ImGuiKey_X, ImGuiKey_Y, ImGuiKey_Z, ImGuiKey_F1
public :: ImGuiKey_F2, ImGuiKey_F3, ImGuiKey_F4, ImGuiKey_F5, ImGuiKey_F6, ImGuiKey_F7, ImGuiKey_F8, ImGuiKey_F9, ImGuiKey_F10
public :: ImGuiKey_F11, ImGuiKey_F12, ImGuiKey_F13, ImGuiKey_F14, ImGuiKey_F15, ImGuiKey_F16, ImGuiKey_F17, ImGuiKey_F18
public :: ImGuiKey_F19, ImGuiKey_F20, ImGuiKey_F21, ImGuiKey_F22, ImGuiKey_F23, ImGuiKey_F24, ImGuiKey_Apostrophe, ImGuiKey_Comma
public :: ImGuiKey_Minus, ImGuiKey_Period, ImGuiKey_Slash, ImGuiKey_Semicolon, ImGuiKey_Equal, ImGuiKey_LeftBracket
public :: ImGuiKey_Backslash, ImGuiKey_RightBracket, ImGuiKey_GraveAccent, ImGuiKey_CapsLock, ImGuiKey_ScrollLock, ImGuiKey_NumLock
public :: ImGuiKey_PrintScreen, ImGuiKey_Pause, ImGuiKey_Keypad0, ImGuiKey_Keypad1, ImGuiKey_Keypad2, ImGuiKey_Keypad3
public :: ImGuiKey_Keypad4, ImGuiKey_Keypad5, ImGuiKey_Keypad6, ImGuiKey_Keypad7, ImGuiKey_Keypad8, ImGuiKey_Keypad9
public :: ImGuiKey_KeypadDecimal, ImGuiKey_KeypadDivide, ImGuiKey_KeypadMultiply, ImGuiKey_KeypadSubtract, ImGuiKey_KeypadAdd
public :: ImGuiKey_KeypadEnter, ImGuiKey_KeypadEqual, ImGuiKey_AppBack, ImGuiKey_AppForward, ImGuiKey_Oem102, ImGuiKey_GamepadStart
public :: ImGuiKey_GamepadBack, ImGuiKey_GamepadFaceLeft, ImGuiKey_GamepadFaceRight, ImGuiKey_GamepadFaceUp
public :: ImGuiKey_GamepadFaceDown, ImGuiKey_GamepadDpadLeft, ImGuiKey_GamepadDpadRight, ImGuiKey_GamepadDpadUp
public :: ImGuiKey_GamepadDpadDown, ImGuiKey_GamepadL1, ImGuiKey_GamepadR1, ImGuiKey_GamepadL2, ImGuiKey_GamepadR2
public :: ImGuiKey_GamepadL3, ImGuiKey_GamepadR3, ImGuiKey_GamepadLStickLeft, ImGuiKey_GamepadLStickRight, ImGuiKey_GamepadLStickUp
public :: ImGuiKey_GamepadLStickDown, ImGuiKey_GamepadRStickLeft, ImGuiKey_GamepadRStickRight, ImGuiKey_GamepadRStickUp
public :: ImGuiKey_GamepadRStickDown, ImGuiKey_MouseLeft, ImGuiKey_MouseRight, ImGuiKey_MouseMiddle, ImGuiKey_MouseX1
public :: ImGuiKey_MouseX2, ImGuiKey_MouseWheelX, ImGuiKey_MouseWheelY, ImGuiKey_ReservedForModCtrl, ImGuiKey_ReservedForModShift
public :: ImGuiKey_ReservedForModAlt, ImGuiKey_ReservedForModSuper, ImGuiKey_NamedKey_END, ImGuiKey_NamedKey_COUNT, ImGuiMod_None
public :: ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Alt, ImGuiMod_Super, ImGuiMod_Mask_, ImGuiListClipperFlags_None
public :: ImGuiListClipperFlags_NoSetTableRowCounters, ImGuiMouseButton_Left, ImGuiMouseButton_Right, ImGuiMouseButton_Middle
public :: ImGuiMouseButton_COUNT, ImGuiMouseCursor_None, ImGuiMouseCursor_Arrow, ImGuiMouseCursor_TextInput
public :: ImGuiMouseCursor_ResizeAll, ImGuiMouseCursor_ResizeNS, ImGuiMouseCursor_ResizeEW, ImGuiMouseCursor_ResizeNESW
public :: ImGuiMouseCursor_ResizeNWSE, ImGuiMouseCursor_Hand, ImGuiMouseCursor_Wait, ImGuiMouseCursor_Progress
public :: ImGuiMouseCursor_NotAllowed, ImGuiMouseCursor_COUNT, ImGuiMouseSource_Mouse, ImGuiMouseSource_TouchScreen
public :: ImGuiMouseSource_Pen, ImGuiMouseSource_COUNT, ImGuiMultiSelectFlags_None, ImGuiMultiSelectFlags_SingleSelect
public :: ImGuiMultiSelectFlags_NoSelectAll, ImGuiMultiSelectFlags_NoRangeSelect, ImGuiMultiSelectFlags_NoAutoSelect
public :: ImGuiMultiSelectFlags_NoAutoClear, ImGuiMultiSelectFlags_NoAutoClearOnReselect, ImGuiMultiSelectFlags_BoxSelect1d
public :: ImGuiMultiSelectFlags_BoxSelect2d, ImGuiMultiSelectFlags_BoxSelectNoScroll, ImGuiMultiSelectFlags_ClearOnEscape
public :: ImGuiMultiSelectFlags_ClearOnClickVoid, ImGuiMultiSelectFlags_ScopeWindow, ImGuiMultiSelectFlags_ScopeRect
public :: ImGuiMultiSelectFlags_SelectOnAuto, ImGuiMultiSelectFlags_SelectOnClickAlways, ImGuiMultiSelectFlags_SelectOnClickRelease
public :: ImGuiMultiSelectFlags_NavWrapX, ImGuiMultiSelectFlags_NoSelectOnRightClick, ImGuiMultiSelectFlags_SelectOnMask_
public :: ImGuiMultiSelectFlags_CheckboxMode_, ImGuiPopupFlags_None, ImGuiPopupFlags_MouseButtonLeft
public :: ImGuiPopupFlags_MouseButtonRight, ImGuiPopupFlags_MouseButtonMiddle, ImGuiPopupFlags_NoReopen
public :: ImGuiPopupFlags_NoOpenOverExistingPopup, ImGuiPopupFlags_NoOpenOverItems, ImGuiPopupFlags_AnyPopupId
public :: ImGuiPopupFlags_AnyPopupLevel, ImGuiPopupFlags_AnyPopup, ImGuiPopupFlags_MouseButtonShift_
public :: ImGuiPopupFlags_MouseButtonMask_, ImGuiPopupFlags_InvalidMask_, ImGuiSelectableFlags_None
public :: ImGuiSelectableFlags_NoAutoClosePopups, ImGuiSelectableFlags_SpanAllColumns, ImGuiSelectableFlags_AllowDoubleClick
public :: ImGuiSelectableFlags_Disabled, ImGuiSelectableFlags_AllowOverlap, ImGuiSelectableFlags_Highlight
public :: ImGuiSelectableFlags_SelectOnNav, ImGuiSelectionRequestType_None, ImGuiSelectionRequestType_SetAll
public :: ImGuiSelectionRequestType_SetRange, ImGuiSliderFlags_None, ImGuiSliderFlags_Logarithmic, ImGuiSliderFlags_NoRoundToFormat
public :: ImGuiSliderFlags_NoInput, ImGuiSliderFlags_WrapAround, ImGuiSliderFlags_ClampOnInput, ImGuiSliderFlags_ClampZeroRange
public :: ImGuiSliderFlags_NoSpeedTweaks, ImGuiSliderFlags_ColorMarkers, ImGuiSliderFlags_AlwaysClamp, ImGuiSliderFlags_InvalidMask_
public :: ImGuiSortDirection_None, ImGuiSortDirection_Ascending, ImGuiSortDirection_Descending, ImGuiStyleVar_Alpha
public :: ImGuiStyleVar_DisabledAlpha, ImGuiStyleVar_WindowPadding, ImGuiStyleVar_WindowRounding, ImGuiStyleVar_WindowBorderSize
public :: ImGuiStyleVar_WindowMinSize, ImGuiStyleVar_WindowTitleAlign, ImGuiStyleVar_ChildRounding, ImGuiStyleVar_ChildBorderSize
public :: ImGuiStyleVar_PopupRounding, ImGuiStyleVar_PopupBorderSize, ImGuiStyleVar_FramePadding, ImGuiStyleVar_FrameRounding
public :: ImGuiStyleVar_FrameBorderSize, ImGuiStyleVar_ItemSpacing, ImGuiStyleVar_ItemInnerSpacing, ImGuiStyleVar_IndentSpacing
public :: ImGuiStyleVar_CellPadding, ImGuiStyleVar_ScrollbarSize, ImGuiStyleVar_ScrollbarRounding, ImGuiStyleVar_ScrollbarPadding
public :: ImGuiStyleVar_GrabMinSize, ImGuiStyleVar_GrabRounding, ImGuiStyleVar_ImageRounding, ImGuiStyleVar_ImageBorderSize
public :: ImGuiStyleVar_TabRounding, ImGuiStyleVar_TabBorderSize, ImGuiStyleVar_TabMinWidthBase, ImGuiStyleVar_TabMinWidthShrink
public :: ImGuiStyleVar_TabBarBorderSize, ImGuiStyleVar_TabBarOverlineSize, ImGuiStyleVar_TableAngledHeadersAngle
public :: ImGuiStyleVar_TableAngledHeadersTextAlign, ImGuiStyleVar_TreeLinesSize, ImGuiStyleVar_TreeLinesRounding
public :: ImGuiStyleVar_MenuItemRounding, ImGuiStyleVar_SelectableRounding, ImGuiStyleVar_DragDropTargetRounding
public :: ImGuiStyleVar_ButtonTextAlign, ImGuiStyleVar_SelectableTextAlign, ImGuiStyleVar_SeparatorSize
public :: ImGuiStyleVar_SeparatorTextBorderSize, ImGuiStyleVar_SeparatorTextAlign, ImGuiStyleVar_SeparatorTextPadding
public :: ImGuiStyleVar_DockingSeparatorSize, ImGuiStyleVar_COUNT, ImGuiTabBarFlags_None, ImGuiTabBarFlags_Reorderable
public :: ImGuiTabBarFlags_AutoSelectNewTabs, ImGuiTabBarFlags_TabListPopupButton, ImGuiTabBarFlags_NoCloseWithMiddleMouseButton
public :: ImGuiTabBarFlags_NoTabListScrollingButtons, ImGuiTabBarFlags_NoTooltip, ImGuiTabBarFlags_DrawSelectedOverline
public :: ImGuiTabBarFlags_FittingPolicyMixed, ImGuiTabBarFlags_FittingPolicyShrink, ImGuiTabBarFlags_FittingPolicyScroll
public :: ImGuiTabBarFlags_FittingPolicyMask_, ImGuiTabBarFlags_FittingPolicyDefault_, ImGuiTabItemFlags_None
public :: ImGuiTabItemFlags_UnsavedDocument, ImGuiTabItemFlags_SetSelected, ImGuiTabItemFlags_NoCloseWithMiddleMouseButton
public :: ImGuiTabItemFlags_NoPushId, ImGuiTabItemFlags_NoTooltip, ImGuiTabItemFlags_NoReorder, ImGuiTabItemFlags_Leading
public :: ImGuiTabItemFlags_Trailing, ImGuiTabItemFlags_NoAssumedClosure, ImGuiTableBgTarget_None, ImGuiTableBgTarget_RowBg0
public :: ImGuiTableBgTarget_RowBg1, ImGuiTableBgTarget_CellBg, ImGuiTableColumnFlags_None, ImGuiTableColumnFlags_Disabled
public :: ImGuiTableColumnFlags_DefaultHide, ImGuiTableColumnFlags_DefaultSort, ImGuiTableColumnFlags_WidthStretch
public :: ImGuiTableColumnFlags_WidthFixed, ImGuiTableColumnFlags_NoResize, ImGuiTableColumnFlags_NoReorder
public :: ImGuiTableColumnFlags_NoHide, ImGuiTableColumnFlags_NoClip, ImGuiTableColumnFlags_NoSort
public :: ImGuiTableColumnFlags_NoSortAscending, ImGuiTableColumnFlags_NoSortDescending, ImGuiTableColumnFlags_NoHeaderLabel
public :: ImGuiTableColumnFlags_NoHeaderWidth, ImGuiTableColumnFlags_PreferSortAscending, ImGuiTableColumnFlags_PreferSortDescending
public :: ImGuiTableColumnFlags_IndentEnable, ImGuiTableColumnFlags_IndentDisable, ImGuiTableColumnFlags_AngledHeader
public :: ImGuiTableColumnFlags_IsEnabled, ImGuiTableColumnFlags_IsVisible, ImGuiTableColumnFlags_IsSorted
public :: ImGuiTableColumnFlags_IsHovered, ImGuiTableColumnFlags_WidthMask_, ImGuiTableColumnFlags_IndentMask_
public :: ImGuiTableColumnFlags_StatusMask_, ImGuiTableColumnFlags_NoDirectResize_, ImGuiTableFlags_None, ImGuiTableFlags_Resizable
public :: ImGuiTableFlags_Reorderable, ImGuiTableFlags_Hideable, ImGuiTableFlags_Sortable, ImGuiTableFlags_NoSavedSettings
public :: ImGuiTableFlags_ContextMenuInBody, ImGuiTableFlags_RowBg, ImGuiTableFlags_BordersInnerH, ImGuiTableFlags_BordersOuterH
public :: ImGuiTableFlags_BordersInnerV, ImGuiTableFlags_BordersOuterV, ImGuiTableFlags_BordersH, ImGuiTableFlags_BordersV
public :: ImGuiTableFlags_BordersInner, ImGuiTableFlags_BordersOuter, ImGuiTableFlags_Borders, ImGuiTableFlags_NoBordersInBody
public :: ImGuiTableFlags_NoBordersInBodyUntilResize, ImGuiTableFlags_SizingFixedFit, ImGuiTableFlags_SizingFixedSame
public :: ImGuiTableFlags_SizingStretchProp, ImGuiTableFlags_SizingStretchSame, ImGuiTableFlags_NoHostExtendX
public :: ImGuiTableFlags_NoHostExtendY, ImGuiTableFlags_NoKeepColumnsVisible, ImGuiTableFlags_PreciseWidths, ImGuiTableFlags_NoClip
public :: ImGuiTableFlags_PadOuterX, ImGuiTableFlags_NoPadOuterX, ImGuiTableFlags_NoPadInnerX, ImGuiTableFlags_ScrollX
public :: ImGuiTableFlags_ScrollY, ImGuiTableFlags_SortMulti, ImGuiTableFlags_SortTristate, ImGuiTableFlags_HighlightHoveredColumn
public :: ImGuiTableFlags_SizingMask_, ImGuiTableRowFlags_None, ImGuiTableRowFlags_Headers, ImGuiTreeNodeFlags_None
public :: ImGuiTreeNodeFlags_Selected, ImGuiTreeNodeFlags_Framed, ImGuiTreeNodeFlags_AllowOverlap
public :: ImGuiTreeNodeFlags_NoTreePushOnOpen, ImGuiTreeNodeFlags_NoAutoOpenOnLog, ImGuiTreeNodeFlags_DefaultOpen
public :: ImGuiTreeNodeFlags_OpenOnDoubleClick, ImGuiTreeNodeFlags_OpenOnArrow, ImGuiTreeNodeFlags_Leaf, ImGuiTreeNodeFlags_Bullet
public :: ImGuiTreeNodeFlags_FramePadding, ImGuiTreeNodeFlags_SpanAvailWidth, ImGuiTreeNodeFlags_SpanFullWidth
public :: ImGuiTreeNodeFlags_SpanLabelWidth, ImGuiTreeNodeFlags_SpanAllColumns, ImGuiTreeNodeFlags_LabelSpanAllColumns
public :: ImGuiTreeNodeFlags_NavLeftJumpsToParent, ImGuiTreeNodeFlags_CollapsingHeader, ImGuiTreeNodeFlags_DrawLinesNone
public :: ImGuiTreeNodeFlags_DrawLinesFull, ImGuiTreeNodeFlags_DrawLinesToNodes, ImGuiViewportFlags_None
public :: ImGuiViewportFlags_IsPlatformWindow, ImGuiViewportFlags_IsPlatformMonitor, ImGuiViewportFlags_OwnedByApp
public :: ImGuiViewportFlags_NoDecoration, ImGuiViewportFlags_NoTaskBarIcon, ImGuiViewportFlags_NoFocusOnAppearing
public :: ImGuiViewportFlags_NoFocusOnClick, ImGuiViewportFlags_NoInputs, ImGuiViewportFlags_NoRendererClear
public :: ImGuiViewportFlags_NoAutoMerge, ImGuiViewportFlags_TopMost, ImGuiViewportFlags_CanHostOtherWindows
public :: ImGuiViewportFlags_IsMinimized, ImGuiViewportFlags_IsFocused, ImGuiWindowFlags_None, ImGuiWindowFlags_NoTitleBar
public :: ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoScrollWithMouse
public :: ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoBackground
public :: ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoMouseInputs, ImGuiWindowFlags_MenuBar
public :: ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoBringToFrontOnFocus
public :: ImGuiWindowFlags_AlwaysVerticalScrollbar, ImGuiWindowFlags_AlwaysHorizontalScrollbar, ImGuiWindowFlags_NoNavInputs
public :: ImGuiWindowFlags_NoNavFocus, ImGuiWindowFlags_UnsavedDocument, ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoNav
public :: ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_NoInputs, ImGuiWindowFlags_DockNodeHost, ImGuiWindowFlags_ChildWindow
public :: ImGuiWindowFlags_Tooltip, ImGuiWindowFlags_Popup, ImGuiWindowFlags_Modal, ImGuiWindowFlags_ChildMenu
public :: ImTextureFormat_RGBA32, ImTextureFormat_Alpha8, ImTextureStatus_OK, ImTextureStatus_Destroyed, ImTextureStatus_WantCreate
public :: ImTextureStatus_WantUpdates, ImTextureStatus_WantDestroy

! ImDrawFlags_ (imgui:3456)
integer(c_int), parameter :: ImDrawFlags_None                     = 0_c_int
integer(c_int), parameter :: ImDrawFlags_RoundTopLeft             = 16_c_int
integer(c_int), parameter :: ImDrawFlags_RoundTopRight            = 32_c_int
integer(c_int), parameter :: ImDrawFlags_RoundBottomLeft          = 64_c_int
integer(c_int), parameter :: ImDrawFlags_RoundBottomRight         = 128_c_int
integer(c_int), parameter :: ImDrawFlags_RoundNone                = 256_c_int
integer(c_int), parameter :: ImDrawFlags_RoundAll                 = 240_c_int
integer(c_int), parameter :: ImDrawFlags_RoundTop                 = 48_c_int
integer(c_int), parameter :: ImDrawFlags_RoundBottom              = 192_c_int
integer(c_int), parameter :: ImDrawFlags_RoundLeft                = 80_c_int
integer(c_int), parameter :: ImDrawFlags_RoundRight               = 160_c_int
integer(c_int), parameter :: ImDrawFlags_Closed                   = 512_c_int
integer(c_int), parameter :: ImDrawFlags_JoinMiter                = 1024_c_int
integer(c_int), parameter :: ImDrawFlags_CapSquare                = 2048_c_int
integer(c_int), parameter :: ImDrawFlags_AAFill                   = 4096_c_int
integer(c_int), parameter :: ImDrawFlags_AALines                  = 8192_c_int
integer(c_int), parameter :: ImDrawFlags_AALineEnds               = 16384_c_int
integer(c_int), parameter :: ImDrawFlags_StrokeInside             = 131072_c_int
integer(c_int), parameter :: ImDrawFlags_StrokeCenter             = 262144_c_int
integer(c_int), parameter :: ImDrawFlags_StrokeCenterBiased       = 393216_c_int
integer(c_int), parameter :: ImDrawFlags_StrokeOutside            = 524288_c_int
integer(c_int), parameter :: ImDrawFlags_StrokeLegacy             = 917504_c_int
integer(c_int), parameter :: ImDrawFlags_TextNoPixelSnap          = 1048576_c_int
integer(c_int), parameter :: ImDrawFlags_UseTexForRoundCorners    = 2097152_c_int
integer(c_int), parameter :: ImDrawFlags_UseVtxOffset             = 4194304_c_int
integer(c_int), parameter :: ImDrawFlags_AllowTexForRoundCorners_ = 8388608_c_int
integer(c_int), parameter :: ImDrawFlags_RoundMask_               = 496_c_int
integer(c_int), parameter :: ImDrawFlags_AllowInPushScope_        = 8286704_c_int
integer(c_int), parameter :: ImDrawFlags_AllowInFrameScope_       = 16675312_c_int
integer(c_int), parameter :: ImDrawFlags_StrokeMask_              = 917504_c_int
integer(c_int), parameter :: ImDrawFlags_InvalidMask_             = -2147483633_c_int
! ImFontAtlasFlags_ (imgui:3933)
integer(c_int), parameter :: ImFontAtlasFlags_None                = 0_c_int
integer(c_int), parameter :: ImFontAtlasFlags_NoPowerOfTwoHeight  = 1_c_int
integer(c_int), parameter :: ImFontAtlasFlags_NoMouseCursors      = 2_c_int
integer(c_int), parameter :: ImFontAtlasFlags_NoBakedLines        = 4_c_int
integer(c_int), parameter :: ImFontAtlasFlags_NoBakedRoundCorners = 8_c_int
! ImFontFlags_ (imgui:4148)
integer(c_int), parameter :: ImFontFlags_None            = 0_c_int
integer(c_int), parameter :: ImFontFlags_NoLoadError     = 2_c_int
integer(c_int), parameter :: ImFontFlags_NoLoadGlyphs    = 4_c_int
integer(c_int), parameter :: ImFontFlags_LockBakedSizes  = 8_c_int
integer(c_int), parameter :: ImFontFlags_ImplicitRefSize = 16_c_int
! ImGuiBackendFlags_ (imgui:1844)
integer(c_int), parameter :: ImGuiBackendFlags_None                    = 0_c_int
integer(c_int), parameter :: ImGuiBackendFlags_HasGamepad              = 1_c_int
integer(c_int), parameter :: ImGuiBackendFlags_HasMouseCursors         = 2_c_int
integer(c_int), parameter :: ImGuiBackendFlags_HasSetMousePos          = 4_c_int
integer(c_int), parameter :: ImGuiBackendFlags_RendererHasVtxOffset    = 8_c_int
integer(c_int), parameter :: ImGuiBackendFlags_RendererHasTextures     = 16_c_int
integer(c_int), parameter :: ImGuiBackendFlags_RendererHasViewports    = 1024_c_int
integer(c_int), parameter :: ImGuiBackendFlags_PlatformHasViewports    = 2048_c_int
integer(c_int), parameter :: ImGuiBackendFlags_HasMouseHoveredViewport = 4096_c_int
integer(c_int), parameter :: ImGuiBackendFlags_HasParentViewport       = 8192_c_int
! ImGuiButtonFlags_ (imgui:1996)
integer(c_int), parameter :: ImGuiButtonFlags_None              = 0_c_int
integer(c_int), parameter :: ImGuiButtonFlags_MouseButtonLeft   = 1_c_int
integer(c_int), parameter :: ImGuiButtonFlags_MouseButtonRight  = 2_c_int
integer(c_int), parameter :: ImGuiButtonFlags_MouseButtonMiddle = 4_c_int
integer(c_int), parameter :: ImGuiButtonFlags_MouseButtonMask_  = 7_c_int
integer(c_int), parameter :: ImGuiButtonFlags_EnableNav         = 8_c_int
integer(c_int), parameter :: ImGuiButtonFlags_AllowOverlap      = 4096_c_int
! ImGuiChildFlags_ (imgui:1278)
integer(c_int), parameter :: ImGuiChildFlags_None                   = 0_c_int
integer(c_int), parameter :: ImGuiChildFlags_Borders                = 1_c_int
integer(c_int), parameter :: ImGuiChildFlags_AlwaysUseWindowPadding = 2_c_int
integer(c_int), parameter :: ImGuiChildFlags_ResizeX                = 4_c_int
integer(c_int), parameter :: ImGuiChildFlags_ResizeY                = 8_c_int
integer(c_int), parameter :: ImGuiChildFlags_AutoResizeX            = 16_c_int
integer(c_int), parameter :: ImGuiChildFlags_AutoResizeY            = 32_c_int
integer(c_int), parameter :: ImGuiChildFlags_AlwaysAutoResize       = 64_c_int
integer(c_int), parameter :: ImGuiChildFlags_FrameStyle             = 128_c_int
integer(c_int), parameter :: ImGuiChildFlags_NavFlattened           = 256_c_int
! ImGuiCol_ (imgui:1861)
integer(c_int), parameter :: ImGuiCol_Text                      = 0_c_int
integer(c_int), parameter :: ImGuiCol_TextDisabled              = 1_c_int
integer(c_int), parameter :: ImGuiCol_WindowBg                  = 2_c_int
integer(c_int), parameter :: ImGuiCol_ChildBg                   = 3_c_int
integer(c_int), parameter :: ImGuiCol_PopupBg                   = 4_c_int
integer(c_int), parameter :: ImGuiCol_Border                    = 5_c_int
integer(c_int), parameter :: ImGuiCol_BorderShadow              = 6_c_int
integer(c_int), parameter :: ImGuiCol_FrameBg                   = 7_c_int
integer(c_int), parameter :: ImGuiCol_FrameBgHovered            = 8_c_int
integer(c_int), parameter :: ImGuiCol_FrameBgActive             = 9_c_int
integer(c_int), parameter :: ImGuiCol_TitleBg                   = 10_c_int
integer(c_int), parameter :: ImGuiCol_TitleBgActive             = 11_c_int
integer(c_int), parameter :: ImGuiCol_TitleBgCollapsed          = 12_c_int
integer(c_int), parameter :: ImGuiCol_MenuBarBg                 = 13_c_int
integer(c_int), parameter :: ImGuiCol_ScrollbarBg               = 14_c_int
integer(c_int), parameter :: ImGuiCol_ScrollbarGrab             = 15_c_int
integer(c_int), parameter :: ImGuiCol_ScrollbarGrabHovered      = 16_c_int
integer(c_int), parameter :: ImGuiCol_ScrollbarGrabActive       = 17_c_int
integer(c_int), parameter :: ImGuiCol_CheckMark                 = 18_c_int
integer(c_int), parameter :: ImGuiCol_CheckboxSelectedBg        = 19_c_int
integer(c_int), parameter :: ImGuiCol_SliderGrab                = 20_c_int
integer(c_int), parameter :: ImGuiCol_SliderGrabActive          = 21_c_int
integer(c_int), parameter :: ImGuiCol_Button                    = 22_c_int
integer(c_int), parameter :: ImGuiCol_ButtonHovered             = 23_c_int
integer(c_int), parameter :: ImGuiCol_ButtonActive              = 24_c_int
integer(c_int), parameter :: ImGuiCol_Header                    = 25_c_int
integer(c_int), parameter :: ImGuiCol_HeaderHovered             = 26_c_int
integer(c_int), parameter :: ImGuiCol_HeaderActive              = 27_c_int
integer(c_int), parameter :: ImGuiCol_Separator                 = 28_c_int
integer(c_int), parameter :: ImGuiCol_SeparatorHovered          = 29_c_int
integer(c_int), parameter :: ImGuiCol_SeparatorActive           = 30_c_int
integer(c_int), parameter :: ImGuiCol_ResizeGrip                = 31_c_int
integer(c_int), parameter :: ImGuiCol_ResizeGripHovered         = 32_c_int
integer(c_int), parameter :: ImGuiCol_ResizeGripActive          = 33_c_int
integer(c_int), parameter :: ImGuiCol_InputTextCursor           = 34_c_int
integer(c_int), parameter :: ImGuiCol_TabHovered                = 35_c_int
integer(c_int), parameter :: ImGuiCol_Tab                       = 36_c_int
integer(c_int), parameter :: ImGuiCol_TabSelected               = 37_c_int
integer(c_int), parameter :: ImGuiCol_TabSelectedOverline       = 38_c_int
integer(c_int), parameter :: ImGuiCol_TabDimmed                 = 39_c_int
integer(c_int), parameter :: ImGuiCol_TabDimmedSelected         = 40_c_int
integer(c_int), parameter :: ImGuiCol_TabDimmedSelectedOverline = 41_c_int
integer(c_int), parameter :: ImGuiCol_DockingPreview            = 42_c_int
integer(c_int), parameter :: ImGuiCol_DockingEmptyBg            = 43_c_int
integer(c_int), parameter :: ImGuiCol_PlotLines                 = 44_c_int
integer(c_int), parameter :: ImGuiCol_PlotLinesHovered          = 45_c_int
integer(c_int), parameter :: ImGuiCol_PlotHistogram             = 46_c_int
integer(c_int), parameter :: ImGuiCol_PlotHistogramHovered      = 47_c_int
integer(c_int), parameter :: ImGuiCol_TableHeaderBg             = 48_c_int
integer(c_int), parameter :: ImGuiCol_TableBorderStrong         = 49_c_int
integer(c_int), parameter :: ImGuiCol_TableBorderLight          = 50_c_int
integer(c_int), parameter :: ImGuiCol_TableRowBg                = 51_c_int
integer(c_int), parameter :: ImGuiCol_TableRowBgAlt             = 52_c_int
integer(c_int), parameter :: ImGuiCol_TextLink                  = 53_c_int
integer(c_int), parameter :: ImGuiCol_TextSelectedBg            = 54_c_int
integer(c_int), parameter :: ImGuiCol_TreeLines                 = 55_c_int
integer(c_int), parameter :: ImGuiCol_DragDropTarget            = 56_c_int
integer(c_int), parameter :: ImGuiCol_DragDropTargetBg          = 57_c_int
integer(c_int), parameter :: ImGuiCol_UnsavedMarker             = 58_c_int
integer(c_int), parameter :: ImGuiCol_NavCursor                 = 59_c_int
integer(c_int), parameter :: ImGuiCol_NavWindowingHighlight     = 60_c_int
integer(c_int), parameter :: ImGuiCol_NavWindowingDimBg         = 61_c_int
integer(c_int), parameter :: ImGuiCol_ModalWindowDimBg          = 62_c_int
integer(c_int), parameter :: ImGuiCol_COUNT                     = 63_c_int
! ImGuiColorEditFlags_ (imgui:2008)
integer(c_int), parameter :: ImGuiColorEditFlags_None             = 0_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoAlpha          = 2_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoPicker         = 4_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoOptions        = 8_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoSmallPreview   = 16_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoInputs         = 32_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoTooltip        = 64_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoLabel          = 128_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoSidePreview    = 256_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoDragDrop       = 512_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoBorder         = 1024_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_NoColorMarkers   = 2048_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_AlphaOpaque      = 4096_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_AlphaNoBg        = 8192_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_AlphaPreviewHalf = 16384_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_AlphaBar         = 262144_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_HDR              = 524288_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_DisplayRGB       = 1048576_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_DisplayHSV       = 2097152_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_DisplayHex       = 4194304_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_Uint8            = 8388608_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_Float            = 16777216_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_PickerHueBar     = 33554432_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_PickerHueWheel   = 67108864_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_PickerNoRotate   = 134217728_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_InputRGB         = 268435456_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_InputHSV         = 536870912_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_DefaultOptions_  = 311427072_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_AlphaMask_       = 28674_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_DisplayMask_     = 7340032_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_DataTypeMask_    = 25165824_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_PickerMask_      = 100663296_c_int
integer(c_int), parameter :: ImGuiColorEditFlags_InputMask_       = 805306368_c_int
! ImGuiComboFlags_ (imgui:1465)
integer(c_int), parameter :: ImGuiComboFlags_None            = 0_c_int
integer(c_int), parameter :: ImGuiComboFlags_PopupAlignLeft  = 1_c_int
integer(c_int), parameter :: ImGuiComboFlags_HeightSmall     = 2_c_int
integer(c_int), parameter :: ImGuiComboFlags_HeightRegular   = 4_c_int
integer(c_int), parameter :: ImGuiComboFlags_HeightLarge     = 8_c_int
integer(c_int), parameter :: ImGuiComboFlags_HeightLargest   = 16_c_int
integer(c_int), parameter :: ImGuiComboFlags_NoArrowButton   = 32_c_int
integer(c_int), parameter :: ImGuiComboFlags_NoPreview       = 64_c_int
integer(c_int), parameter :: ImGuiComboFlags_WidthFitPreview = 128_c_int
integer(c_int), parameter :: ImGuiComboFlags_HeightMask_     = 30_c_int
! ImGuiCond_ (imgui:2129)
integer(c_int), parameter :: ImGuiCond_None         = 0_c_int
integer(c_int), parameter :: ImGuiCond_Always       = 1_c_int
integer(c_int), parameter :: ImGuiCond_Once         = 2_c_int
integer(c_int), parameter :: ImGuiCond_FirstUseEver = 4_c_int
integer(c_int), parameter :: ImGuiCond_Appearing    = 8_c_int
! ImGuiConfigFlags_ (imgui:1816)
integer(c_int), parameter :: ImGuiConfigFlags_None                = 0_c_int
integer(c_int), parameter :: ImGuiConfigFlags_NavEnableKeyboard   = 1_c_int
integer(c_int), parameter :: ImGuiConfigFlags_NavEnableGamepad    = 2_c_int
integer(c_int), parameter :: ImGuiConfigFlags_NoMouse             = 16_c_int
integer(c_int), parameter :: ImGuiConfigFlags_NoMouseCursorChange = 32_c_int
integer(c_int), parameter :: ImGuiConfigFlags_NoKeyboard          = 64_c_int
integer(c_int), parameter :: ImGuiConfigFlags_DockingEnable       = 128_c_int
integer(c_int), parameter :: ImGuiConfigFlags_ViewportsEnable     = 1024_c_int
integer(c_int), parameter :: ImGuiConfigFlags_IsSRGB              = 1048576_c_int
integer(c_int), parameter :: ImGuiConfigFlags_IsTouchScreen       = 2097152_c_int
! ImGuiDataType_ (imgui:1621)
integer(c_int), parameter :: ImGuiDataType_S8     = 0_c_int
integer(c_int), parameter :: ImGuiDataType_U8     = 1_c_int
integer(c_int), parameter :: ImGuiDataType_S16    = 2_c_int
integer(c_int), parameter :: ImGuiDataType_U16    = 3_c_int
integer(c_int), parameter :: ImGuiDataType_S32    = 4_c_int
integer(c_int), parameter :: ImGuiDataType_U32    = 5_c_int
integer(c_int), parameter :: ImGuiDataType_S64    = 6_c_int
integer(c_int), parameter :: ImGuiDataType_U64    = 7_c_int
integer(c_int), parameter :: ImGuiDataType_Float  = 8_c_int
integer(c_int), parameter :: ImGuiDataType_Double = 9_c_int
integer(c_int), parameter :: ImGuiDataType_Bool   = 10_c_int
integer(c_int), parameter :: ImGuiDataType_String = 11_c_int
integer(c_int), parameter :: ImGuiDataType_COUNT  = 12_c_int
! ImGuiDir (imgui:1639)
integer(c_int), parameter :: ImGuiDir_None  = -1_c_int
integer(c_int), parameter :: ImGuiDir_Left  = 0_c_int
integer(c_int), parameter :: ImGuiDir_Right = 1_c_int
integer(c_int), parameter :: ImGuiDir_Up    = 2_c_int
integer(c_int), parameter :: ImGuiDir_Down  = 3_c_int
integer(c_int), parameter :: ImGuiDir_COUNT = 4_c_int
! ImGuiDockNodeFlags_ (imgui:1573)
integer(c_int), parameter :: ImGuiDockNodeFlags_None                     = 0_c_int
integer(c_int), parameter :: ImGuiDockNodeFlags_KeepAliveOnly            = 1_c_int
integer(c_int), parameter :: ImGuiDockNodeFlags_NoDockingOverCentralNode = 4_c_int
integer(c_int), parameter :: ImGuiDockNodeFlags_PassthruCentralNode      = 8_c_int
integer(c_int), parameter :: ImGuiDockNodeFlags_NoDockingSplit           = 16_c_int
integer(c_int), parameter :: ImGuiDockNodeFlags_NoResize                 = 32_c_int
integer(c_int), parameter :: ImGuiDockNodeFlags_AutoHideTabBar           = 64_c_int
integer(c_int), parameter :: ImGuiDockNodeFlags_NoUndocking              = 128_c_int
! ImGuiDragDropFlags_ (imgui:1592)
integer(c_int), parameter :: ImGuiDragDropFlags_None                     = 0_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_SourceNoPreviewTooltip   = 1_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_SourceNoDisableHover     = 2_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_SourceNoHoldToOpenOthers = 4_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_SourceAllowNullID        = 8_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_SourceExtern             = 16_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_PayloadAutoExpire        = 32_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_PayloadNoCrossContext    = 64_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_PayloadNoCrossProcess    = 128_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_AcceptBeforeDelivery     = 1024_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_AcceptNoDrawDefaultRect  = 2048_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_AcceptNoPreviewTooltip   = 4096_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_AcceptDrawAsHovered      = 8192_c_int
integer(c_int), parameter :: ImGuiDragDropFlags_AcceptPeekOnly           = 3072_c_int
! ImGuiFocusedFlags_ (imgui:1519)
integer(c_int), parameter :: ImGuiFocusedFlags_None                = 0_c_int
integer(c_int), parameter :: ImGuiFocusedFlags_ChildWindows        = 1_c_int
integer(c_int), parameter :: ImGuiFocusedFlags_RootWindow          = 2_c_int
integer(c_int), parameter :: ImGuiFocusedFlags_AnyWindow           = 4_c_int
integer(c_int), parameter :: ImGuiFocusedFlags_NoPopupHierarchy    = 8_c_int
integer(c_int), parameter :: ImGuiFocusedFlags_DockHierarchy       = 16_c_int
integer(c_int), parameter :: ImGuiFocusedFlags_RootAndChildWindows = 3_c_int
! ImGuiHoveredFlags_ (imgui:1533)
integer(c_int), parameter :: ImGuiHoveredFlags_None                         = 0_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_ChildWindows                 = 1_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_RootWindow                   = 2_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_AnyWindow                    = 4_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_NoPopupHierarchy             = 8_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_DockHierarchy                = 16_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_AllowWhenBlockedByPopup      = 32_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_AllowWhenBlockedByActiveItem = 128_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_AllowWhenOverlappedByItem    = 256_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_AllowWhenOverlappedByWindow  = 512_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_AllowWhenDisabled            = 1024_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_NoNavOverride                = 2048_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_AllowWhenOverlapped          = 768_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_RectOnly                     = 928_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_RootAndChildWindows          = 3_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_ForTooltip                   = 4096_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_Stationary                   = 8192_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_DelayNone                    = 16384_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_DelayShort                   = 32768_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_DelayNormal                  = 65536_c_int
integer(c_int), parameter :: ImGuiHoveredFlags_NoSharedDelay                = 131072_c_int
! ImGuiInputFlags_ (imgui:1792)
integer(c_int), parameter :: ImGuiInputFlags_None                 = 0_c_int
integer(c_int), parameter :: ImGuiInputFlags_Repeat               = 1_c_int
integer(c_int), parameter :: ImGuiInputFlags_RouteActive          = 1024_c_int
integer(c_int), parameter :: ImGuiInputFlags_RouteFocused         = 2048_c_int
integer(c_int), parameter :: ImGuiInputFlags_RouteGlobal          = 4096_c_int
integer(c_int), parameter :: ImGuiInputFlags_RouteAlways          = 8192_c_int
integer(c_int), parameter :: ImGuiInputFlags_RouteOverFocused     = 16384_c_int
integer(c_int), parameter :: ImGuiInputFlags_RouteOverActive      = 32768_c_int
integer(c_int), parameter :: ImGuiInputFlags_RouteUnlessBgFocused = 65536_c_int
integer(c_int), parameter :: ImGuiInputFlags_RouteFromRootWindow  = 131072_c_int
integer(c_int), parameter :: ImGuiInputFlags_Tooltip              = 262144_c_int
! ImGuiInputTextFlags_ (imgui:1337)
integer(c_int), parameter :: ImGuiInputTextFlags_None                = 0_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CharsDecimal        = 1_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CharsHexadecimal    = 2_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CharsScientific     = 4_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CharsUppercase      = 8_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CharsNoBlank        = 16_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_AllowTabInput       = 32_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_EnterReturnsTrue    = 64_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_EscapeClearsAll     = 128_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CtrlEnterForNewLine = 256_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_ReadOnly            = 512_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_Password            = 1024_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_AlwaysOverwrite     = 2048_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_AutoSelectAll       = 4096_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_ParseEmptyRefVal    = 8192_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_DisplayEmptyRefVal  = 16384_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_NoHorizontalScroll  = 32768_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_NoUndoRedo          = 65536_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_ElideLeft           = 131072_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CallbackCompletion  = 262144_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CallbackHistory     = 524288_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CallbackAlways      = 1048576_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CallbackCharFilter  = 2097152_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CallbackResize      = 4194304_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_CallbackEdit        = 8388608_c_int
integer(c_int), parameter :: ImGuiInputTextFlags_WordWrap            = 16777216_c_int
! ImGuiItemFlags_ (imgui:1299)
integer(c_int), parameter :: ImGuiItemFlags_None                  = 0_c_int
integer(c_int), parameter :: ImGuiItemFlags_NoTabStop             = 1_c_int
integer(c_int), parameter :: ImGuiItemFlags_NoNav                 = 2_c_int
integer(c_int), parameter :: ImGuiItemFlags_NoNavDefaultFocus     = 4_c_int
integer(c_int), parameter :: ImGuiItemFlags_ButtonRepeat          = 8_c_int
integer(c_int), parameter :: ImGuiItemFlags_AutoClosePopups       = 16_c_int
integer(c_int), parameter :: ImGuiItemFlags_AllowDuplicateId      = 32_c_int
integer(c_int), parameter :: ImGuiItemFlags_Disabled              = 64_c_int
integer(c_int), parameter :: ImGuiItemFlags_LiveEditOnInputText   = 128_c_int
integer(c_int), parameter :: ImGuiItemFlags_LiveEditOnInputScalar = 256_c_int
integer(c_int), parameter :: ImGuiItemFlags_LiveEditOnInput       = 384_c_int
integer(c_int), parameter :: ImGuiItemFlags_MixedValue            = 512_c_int
! ImGuiKey (imgui:1663)
integer(c_int), parameter :: ImGuiKey_None                = 0_c_int
integer(c_int), parameter :: ImGuiKey_NamedKey_BEGIN      = 512_c_int
integer(c_int), parameter :: ImGuiKey_Tab                 = 512_c_int
integer(c_int), parameter :: ImGuiKey_LeftArrow           = 513_c_int
integer(c_int), parameter :: ImGuiKey_RightArrow          = 514_c_int
integer(c_int), parameter :: ImGuiKey_UpArrow             = 515_c_int
integer(c_int), parameter :: ImGuiKey_DownArrow           = 516_c_int
integer(c_int), parameter :: ImGuiKey_PageUp              = 517_c_int
integer(c_int), parameter :: ImGuiKey_PageDown            = 518_c_int
integer(c_int), parameter :: ImGuiKey_Home                = 519_c_int
integer(c_int), parameter :: ImGuiKey_End                 = 520_c_int
integer(c_int), parameter :: ImGuiKey_Insert              = 521_c_int
integer(c_int), parameter :: ImGuiKey_Delete              = 522_c_int
integer(c_int), parameter :: ImGuiKey_Backspace           = 523_c_int
integer(c_int), parameter :: ImGuiKey_Space               = 524_c_int
integer(c_int), parameter :: ImGuiKey_Enter               = 525_c_int
integer(c_int), parameter :: ImGuiKey_Escape              = 526_c_int
integer(c_int), parameter :: ImGuiKey_LeftCtrl            = 527_c_int
integer(c_int), parameter :: ImGuiKey_LeftShift           = 528_c_int
integer(c_int), parameter :: ImGuiKey_LeftAlt             = 529_c_int
integer(c_int), parameter :: ImGuiKey_LeftSuper           = 530_c_int
integer(c_int), parameter :: ImGuiKey_RightCtrl           = 531_c_int
integer(c_int), parameter :: ImGuiKey_RightShift          = 532_c_int
integer(c_int), parameter :: ImGuiKey_RightAlt            = 533_c_int
integer(c_int), parameter :: ImGuiKey_RightSuper          = 534_c_int
integer(c_int), parameter :: ImGuiKey_Menu                = 535_c_int
integer(c_int), parameter :: ImGuiKey_0                   = 536_c_int
integer(c_int), parameter :: ImGuiKey_1                   = 537_c_int
integer(c_int), parameter :: ImGuiKey_2                   = 538_c_int
integer(c_int), parameter :: ImGuiKey_3                   = 539_c_int
integer(c_int), parameter :: ImGuiKey_4                   = 540_c_int
integer(c_int), parameter :: ImGuiKey_5                   = 541_c_int
integer(c_int), parameter :: ImGuiKey_6                   = 542_c_int
integer(c_int), parameter :: ImGuiKey_7                   = 543_c_int
integer(c_int), parameter :: ImGuiKey_8                   = 544_c_int
integer(c_int), parameter :: ImGuiKey_9                   = 545_c_int
integer(c_int), parameter :: ImGuiKey_A                   = 546_c_int
integer(c_int), parameter :: ImGuiKey_B                   = 547_c_int
integer(c_int), parameter :: ImGuiKey_C                   = 548_c_int
integer(c_int), parameter :: ImGuiKey_D                   = 549_c_int
integer(c_int), parameter :: ImGuiKey_E                   = 550_c_int
integer(c_int), parameter :: ImGuiKey_F                   = 551_c_int
integer(c_int), parameter :: ImGuiKey_G                   = 552_c_int
integer(c_int), parameter :: ImGuiKey_H                   = 553_c_int
integer(c_int), parameter :: ImGuiKey_I                   = 554_c_int
integer(c_int), parameter :: ImGuiKey_J                   = 555_c_int
integer(c_int), parameter :: ImGuiKey_K                   = 556_c_int
integer(c_int), parameter :: ImGuiKey_L                   = 557_c_int
integer(c_int), parameter :: ImGuiKey_M                   = 558_c_int
integer(c_int), parameter :: ImGuiKey_N                   = 559_c_int
integer(c_int), parameter :: ImGuiKey_O                   = 560_c_int
integer(c_int), parameter :: ImGuiKey_P                   = 561_c_int
integer(c_int), parameter :: ImGuiKey_Q                   = 562_c_int
integer(c_int), parameter :: ImGuiKey_R                   = 563_c_int
integer(c_int), parameter :: ImGuiKey_S                   = 564_c_int
integer(c_int), parameter :: ImGuiKey_T                   = 565_c_int
integer(c_int), parameter :: ImGuiKey_U                   = 566_c_int
integer(c_int), parameter :: ImGuiKey_V                   = 567_c_int
integer(c_int), parameter :: ImGuiKey_W                   = 568_c_int
integer(c_int), parameter :: ImGuiKey_X                   = 569_c_int
integer(c_int), parameter :: ImGuiKey_Y                   = 570_c_int
integer(c_int), parameter :: ImGuiKey_Z                   = 571_c_int
integer(c_int), parameter :: ImGuiKey_F1                  = 572_c_int
integer(c_int), parameter :: ImGuiKey_F2                  = 573_c_int
integer(c_int), parameter :: ImGuiKey_F3                  = 574_c_int
integer(c_int), parameter :: ImGuiKey_F4                  = 575_c_int
integer(c_int), parameter :: ImGuiKey_F5                  = 576_c_int
integer(c_int), parameter :: ImGuiKey_F6                  = 577_c_int
integer(c_int), parameter :: ImGuiKey_F7                  = 578_c_int
integer(c_int), parameter :: ImGuiKey_F8                  = 579_c_int
integer(c_int), parameter :: ImGuiKey_F9                  = 580_c_int
integer(c_int), parameter :: ImGuiKey_F10                 = 581_c_int
integer(c_int), parameter :: ImGuiKey_F11                 = 582_c_int
integer(c_int), parameter :: ImGuiKey_F12                 = 583_c_int
integer(c_int), parameter :: ImGuiKey_F13                 = 584_c_int
integer(c_int), parameter :: ImGuiKey_F14                 = 585_c_int
integer(c_int), parameter :: ImGuiKey_F15                 = 586_c_int
integer(c_int), parameter :: ImGuiKey_F16                 = 587_c_int
integer(c_int), parameter :: ImGuiKey_F17                 = 588_c_int
integer(c_int), parameter :: ImGuiKey_F18                 = 589_c_int
integer(c_int), parameter :: ImGuiKey_F19                 = 590_c_int
integer(c_int), parameter :: ImGuiKey_F20                 = 591_c_int
integer(c_int), parameter :: ImGuiKey_F21                 = 592_c_int
integer(c_int), parameter :: ImGuiKey_F22                 = 593_c_int
integer(c_int), parameter :: ImGuiKey_F23                 = 594_c_int
integer(c_int), parameter :: ImGuiKey_F24                 = 595_c_int
integer(c_int), parameter :: ImGuiKey_Apostrophe          = 596_c_int
integer(c_int), parameter :: ImGuiKey_Comma               = 597_c_int
integer(c_int), parameter :: ImGuiKey_Minus               = 598_c_int
integer(c_int), parameter :: ImGuiKey_Period              = 599_c_int
integer(c_int), parameter :: ImGuiKey_Slash               = 600_c_int
integer(c_int), parameter :: ImGuiKey_Semicolon           = 601_c_int
integer(c_int), parameter :: ImGuiKey_Equal               = 602_c_int
integer(c_int), parameter :: ImGuiKey_LeftBracket         = 603_c_int
integer(c_int), parameter :: ImGuiKey_Backslash           = 604_c_int
integer(c_int), parameter :: ImGuiKey_RightBracket        = 605_c_int
integer(c_int), parameter :: ImGuiKey_GraveAccent         = 606_c_int
integer(c_int), parameter :: ImGuiKey_CapsLock            = 607_c_int
integer(c_int), parameter :: ImGuiKey_ScrollLock          = 608_c_int
integer(c_int), parameter :: ImGuiKey_NumLock             = 609_c_int
integer(c_int), parameter :: ImGuiKey_PrintScreen         = 610_c_int
integer(c_int), parameter :: ImGuiKey_Pause               = 611_c_int
integer(c_int), parameter :: ImGuiKey_Keypad0             = 612_c_int
integer(c_int), parameter :: ImGuiKey_Keypad1             = 613_c_int
integer(c_int), parameter :: ImGuiKey_Keypad2             = 614_c_int
integer(c_int), parameter :: ImGuiKey_Keypad3             = 615_c_int
integer(c_int), parameter :: ImGuiKey_Keypad4             = 616_c_int
integer(c_int), parameter :: ImGuiKey_Keypad5             = 617_c_int
integer(c_int), parameter :: ImGuiKey_Keypad6             = 618_c_int
integer(c_int), parameter :: ImGuiKey_Keypad7             = 619_c_int
integer(c_int), parameter :: ImGuiKey_Keypad8             = 620_c_int
integer(c_int), parameter :: ImGuiKey_Keypad9             = 621_c_int
integer(c_int), parameter :: ImGuiKey_KeypadDecimal       = 622_c_int
integer(c_int), parameter :: ImGuiKey_KeypadDivide        = 623_c_int
integer(c_int), parameter :: ImGuiKey_KeypadMultiply      = 624_c_int
integer(c_int), parameter :: ImGuiKey_KeypadSubtract      = 625_c_int
integer(c_int), parameter :: ImGuiKey_KeypadAdd           = 626_c_int
integer(c_int), parameter :: ImGuiKey_KeypadEnter         = 627_c_int
integer(c_int), parameter :: ImGuiKey_KeypadEqual         = 628_c_int
integer(c_int), parameter :: ImGuiKey_AppBack             = 629_c_int
integer(c_int), parameter :: ImGuiKey_AppForward          = 630_c_int
integer(c_int), parameter :: ImGuiKey_Oem102              = 631_c_int
integer(c_int), parameter :: ImGuiKey_GamepadStart        = 632_c_int
integer(c_int), parameter :: ImGuiKey_GamepadBack         = 633_c_int
integer(c_int), parameter :: ImGuiKey_GamepadFaceLeft     = 634_c_int
integer(c_int), parameter :: ImGuiKey_GamepadFaceRight    = 635_c_int
integer(c_int), parameter :: ImGuiKey_GamepadFaceUp       = 636_c_int
integer(c_int), parameter :: ImGuiKey_GamepadFaceDown     = 637_c_int
integer(c_int), parameter :: ImGuiKey_GamepadDpadLeft     = 638_c_int
integer(c_int), parameter :: ImGuiKey_GamepadDpadRight    = 639_c_int
integer(c_int), parameter :: ImGuiKey_GamepadDpadUp       = 640_c_int
integer(c_int), parameter :: ImGuiKey_GamepadDpadDown     = 641_c_int
integer(c_int), parameter :: ImGuiKey_GamepadL1           = 642_c_int
integer(c_int), parameter :: ImGuiKey_GamepadR1           = 643_c_int
integer(c_int), parameter :: ImGuiKey_GamepadL2           = 644_c_int
integer(c_int), parameter :: ImGuiKey_GamepadR2           = 645_c_int
integer(c_int), parameter :: ImGuiKey_GamepadL3           = 646_c_int
integer(c_int), parameter :: ImGuiKey_GamepadR3           = 647_c_int
integer(c_int), parameter :: ImGuiKey_GamepadLStickLeft   = 648_c_int
integer(c_int), parameter :: ImGuiKey_GamepadLStickRight  = 649_c_int
integer(c_int), parameter :: ImGuiKey_GamepadLStickUp     = 650_c_int
integer(c_int), parameter :: ImGuiKey_GamepadLStickDown   = 651_c_int
integer(c_int), parameter :: ImGuiKey_GamepadRStickLeft   = 652_c_int
integer(c_int), parameter :: ImGuiKey_GamepadRStickRight  = 653_c_int
integer(c_int), parameter :: ImGuiKey_GamepadRStickUp     = 654_c_int
integer(c_int), parameter :: ImGuiKey_GamepadRStickDown   = 655_c_int
integer(c_int), parameter :: ImGuiKey_MouseLeft           = 656_c_int
integer(c_int), parameter :: ImGuiKey_MouseRight          = 657_c_int
integer(c_int), parameter :: ImGuiKey_MouseMiddle         = 658_c_int
integer(c_int), parameter :: ImGuiKey_MouseX1             = 659_c_int
integer(c_int), parameter :: ImGuiKey_MouseX2             = 660_c_int
integer(c_int), parameter :: ImGuiKey_MouseWheelX         = 661_c_int
integer(c_int), parameter :: ImGuiKey_MouseWheelY         = 662_c_int
integer(c_int), parameter :: ImGuiKey_ReservedForModCtrl  = 663_c_int
integer(c_int), parameter :: ImGuiKey_ReservedForModShift = 664_c_int
integer(c_int), parameter :: ImGuiKey_ReservedForModAlt   = 665_c_int
integer(c_int), parameter :: ImGuiKey_ReservedForModSuper = 666_c_int
integer(c_int), parameter :: ImGuiKey_NamedKey_END        = 667_c_int
integer(c_int), parameter :: ImGuiKey_NamedKey_COUNT      = 155_c_int
integer(c_int), parameter :: ImGuiMod_None                = 0_c_int
integer(c_int), parameter :: ImGuiMod_Ctrl                = 4096_c_int
integer(c_int), parameter :: ImGuiMod_Shift               = 8192_c_int
integer(c_int), parameter :: ImGuiMod_Alt                 = 16384_c_int
integer(c_int), parameter :: ImGuiMod_Super               = 32768_c_int
integer(c_int), parameter :: ImGuiMod_Mask_               = 61440_c_int
! ImGuiListClipperFlags_ (imgui:3049)
integer(c_int), parameter :: ImGuiListClipperFlags_None                  = 0_c_int
integer(c_int), parameter :: ImGuiListClipperFlags_NoSetTableRowCounters = 1_c_int
! ImGuiMouseButton_ (imgui:2087)
integer(c_int), parameter :: ImGuiMouseButton_Left   = 0_c_int
integer(c_int), parameter :: ImGuiMouseButton_Right  = 1_c_int
integer(c_int), parameter :: ImGuiMouseButton_Middle = 2_c_int
integer(c_int), parameter :: ImGuiMouseButton_COUNT  = 5_c_int
! ImGuiMouseCursor_ (imgui:2097)
integer(c_int), parameter :: ImGuiMouseCursor_None       = -1_c_int
integer(c_int), parameter :: ImGuiMouseCursor_Arrow      = 0_c_int
integer(c_int), parameter :: ImGuiMouseCursor_TextInput  = 1_c_int
integer(c_int), parameter :: ImGuiMouseCursor_ResizeAll  = 2_c_int
integer(c_int), parameter :: ImGuiMouseCursor_ResizeNS   = 3_c_int
integer(c_int), parameter :: ImGuiMouseCursor_ResizeEW   = 4_c_int
integer(c_int), parameter :: ImGuiMouseCursor_ResizeNESW = 5_c_int
integer(c_int), parameter :: ImGuiMouseCursor_ResizeNWSE = 6_c_int
integer(c_int), parameter :: ImGuiMouseCursor_Hand       = 7_c_int
integer(c_int), parameter :: ImGuiMouseCursor_Wait       = 8_c_int
integer(c_int), parameter :: ImGuiMouseCursor_Progress   = 9_c_int
integer(c_int), parameter :: ImGuiMouseCursor_NotAllowed = 10_c_int
integer(c_int), parameter :: ImGuiMouseCursor_COUNT      = 11_c_int
! ImGuiMouseSource (imgui:2118)
integer(c_int), parameter :: ImGuiMouseSource_Mouse       = 0_c_int
integer(c_int), parameter :: ImGuiMouseSource_TouchScreen = 1_c_int
integer(c_int), parameter :: ImGuiMouseSource_Pen         = 2_c_int
integer(c_int), parameter :: ImGuiMouseSource_COUNT       = 3_c_int
! ImGuiMultiSelectFlags_ (imgui:3244)
integer(c_int), parameter :: ImGuiMultiSelectFlags_None                  = 0_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_SingleSelect          = 1_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_NoSelectAll           = 2_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_NoRangeSelect         = 4_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_NoAutoSelect          = 8_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_NoAutoClear           = 16_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_NoAutoClearOnReselect = 32_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_BoxSelect1d           = 64_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_BoxSelect2d           = 128_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_BoxSelectNoScroll     = 256_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_ClearOnEscape         = 512_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_ClearOnClickVoid      = 1024_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_ScopeWindow           = 2048_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_ScopeRect             = 4096_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_SelectOnAuto          = 8192_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_SelectOnClickAlways   = 16384_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_SelectOnClickRelease  = 32768_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_NavWrapX              = 65536_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_NoSelectOnRightClick  = 131072_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_SelectOnMask_         = 57344_c_int
integer(c_int), parameter :: ImGuiMultiSelectFlags_CheckboxMode_         = 1048576_c_int
! ImGuiPopupFlags_ (imgui:1428)
integer(c_int), parameter :: ImGuiPopupFlags_None                    = 0_c_int
integer(c_int), parameter :: ImGuiPopupFlags_MouseButtonLeft         = 4_c_int
integer(c_int), parameter :: ImGuiPopupFlags_MouseButtonRight        = 8_c_int
integer(c_int), parameter :: ImGuiPopupFlags_MouseButtonMiddle       = 12_c_int
integer(c_int), parameter :: ImGuiPopupFlags_NoReopen                = 32_c_int
integer(c_int), parameter :: ImGuiPopupFlags_NoOpenOverExistingPopup = 128_c_int
integer(c_int), parameter :: ImGuiPopupFlags_NoOpenOverItems         = 256_c_int
integer(c_int), parameter :: ImGuiPopupFlags_AnyPopupId              = 1024_c_int
integer(c_int), parameter :: ImGuiPopupFlags_AnyPopupLevel           = 2048_c_int
integer(c_int), parameter :: ImGuiPopupFlags_AnyPopup                = 3072_c_int
integer(c_int), parameter :: ImGuiPopupFlags_MouseButtonShift_       = 2_c_int
integer(c_int), parameter :: ImGuiPopupFlags_MouseButtonMask_        = 12_c_int
integer(c_int), parameter :: ImGuiPopupFlags_InvalidMask_            = 3_c_int
! ImGuiSelectableFlags_ (imgui:1447)
integer(c_int), parameter :: ImGuiSelectableFlags_None              = 0_c_int
integer(c_int), parameter :: ImGuiSelectableFlags_NoAutoClosePopups = 1_c_int
integer(c_int), parameter :: ImGuiSelectableFlags_SpanAllColumns    = 2_c_int
integer(c_int), parameter :: ImGuiSelectableFlags_AllowDoubleClick  = 4_c_int
integer(c_int), parameter :: ImGuiSelectableFlags_Disabled          = 8_c_int
integer(c_int), parameter :: ImGuiSelectableFlags_AllowOverlap      = 16_c_int
integer(c_int), parameter :: ImGuiSelectableFlags_Highlight         = 32_c_int
integer(c_int), parameter :: ImGuiSelectableFlags_SelectOnNav       = 64_c_int
! ImGuiSelectionRequestType (imgui:3292)
integer(c_int), parameter :: ImGuiSelectionRequestType_None     = 0_c_int
integer(c_int), parameter :: ImGuiSelectionRequestType_SetAll   = 1_c_int
integer(c_int), parameter :: ImGuiSelectionRequestType_SetRange = 2_c_int
! ImGuiSliderFlags_ (imgui:2068)
integer(c_int), parameter :: ImGuiSliderFlags_None            = 0_c_int
integer(c_int), parameter :: ImGuiSliderFlags_Logarithmic     = 32_c_int
integer(c_int), parameter :: ImGuiSliderFlags_NoRoundToFormat = 64_c_int
integer(c_int), parameter :: ImGuiSliderFlags_NoInput         = 128_c_int
integer(c_int), parameter :: ImGuiSliderFlags_WrapAround      = 256_c_int
integer(c_int), parameter :: ImGuiSliderFlags_ClampOnInput    = 512_c_int
integer(c_int), parameter :: ImGuiSliderFlags_ClampZeroRange  = 1024_c_int
integer(c_int), parameter :: ImGuiSliderFlags_NoSpeedTweaks   = 2048_c_int
integer(c_int), parameter :: ImGuiSliderFlags_ColorMarkers    = 4096_c_int
integer(c_int), parameter :: ImGuiSliderFlags_AlwaysClamp     = 1536_c_int
integer(c_int), parameter :: ImGuiSliderFlags_InvalidMask_    = 1879048207_c_int
! ImGuiSortDirection (imgui:1650)
integer(c_int), parameter :: ImGuiSortDirection_None       = 0_c_int
integer(c_int), parameter :: ImGuiSortDirection_Ascending  = 1_c_int
integer(c_int), parameter :: ImGuiSortDirection_Descending = 2_c_int
! ImGuiStyleVar_ (imgui:1944)
integer(c_int), parameter :: ImGuiStyleVar_Alpha                       = 0_c_int
integer(c_int), parameter :: ImGuiStyleVar_DisabledAlpha               = 1_c_int
integer(c_int), parameter :: ImGuiStyleVar_WindowPadding               = 2_c_int
integer(c_int), parameter :: ImGuiStyleVar_WindowRounding              = 3_c_int
integer(c_int), parameter :: ImGuiStyleVar_WindowBorderSize            = 4_c_int
integer(c_int), parameter :: ImGuiStyleVar_WindowMinSize               = 5_c_int
integer(c_int), parameter :: ImGuiStyleVar_WindowTitleAlign            = 6_c_int
integer(c_int), parameter :: ImGuiStyleVar_ChildRounding               = 7_c_int
integer(c_int), parameter :: ImGuiStyleVar_ChildBorderSize             = 8_c_int
integer(c_int), parameter :: ImGuiStyleVar_PopupRounding               = 9_c_int
integer(c_int), parameter :: ImGuiStyleVar_PopupBorderSize             = 10_c_int
integer(c_int), parameter :: ImGuiStyleVar_FramePadding                = 11_c_int
integer(c_int), parameter :: ImGuiStyleVar_FrameRounding               = 12_c_int
integer(c_int), parameter :: ImGuiStyleVar_FrameBorderSize             = 13_c_int
integer(c_int), parameter :: ImGuiStyleVar_ItemSpacing                 = 14_c_int
integer(c_int), parameter :: ImGuiStyleVar_ItemInnerSpacing            = 15_c_int
integer(c_int), parameter :: ImGuiStyleVar_IndentSpacing               = 16_c_int
integer(c_int), parameter :: ImGuiStyleVar_CellPadding                 = 17_c_int
integer(c_int), parameter :: ImGuiStyleVar_ScrollbarSize               = 18_c_int
integer(c_int), parameter :: ImGuiStyleVar_ScrollbarRounding           = 19_c_int
integer(c_int), parameter :: ImGuiStyleVar_ScrollbarPadding            = 20_c_int
integer(c_int), parameter :: ImGuiStyleVar_GrabMinSize                 = 21_c_int
integer(c_int), parameter :: ImGuiStyleVar_GrabRounding                = 22_c_int
integer(c_int), parameter :: ImGuiStyleVar_ImageRounding               = 23_c_int
integer(c_int), parameter :: ImGuiStyleVar_ImageBorderSize             = 24_c_int
integer(c_int), parameter :: ImGuiStyleVar_TabRounding                 = 25_c_int
integer(c_int), parameter :: ImGuiStyleVar_TabBorderSize               = 26_c_int
integer(c_int), parameter :: ImGuiStyleVar_TabMinWidthBase             = 27_c_int
integer(c_int), parameter :: ImGuiStyleVar_TabMinWidthShrink           = 28_c_int
integer(c_int), parameter :: ImGuiStyleVar_TabBarBorderSize            = 29_c_int
integer(c_int), parameter :: ImGuiStyleVar_TabBarOverlineSize          = 30_c_int
integer(c_int), parameter :: ImGuiStyleVar_TableAngledHeadersAngle     = 31_c_int
integer(c_int), parameter :: ImGuiStyleVar_TableAngledHeadersTextAlign = 32_c_int
integer(c_int), parameter :: ImGuiStyleVar_TreeLinesSize               = 33_c_int
integer(c_int), parameter :: ImGuiStyleVar_TreeLinesRounding           = 34_c_int
integer(c_int), parameter :: ImGuiStyleVar_MenuItemRounding            = 35_c_int
integer(c_int), parameter :: ImGuiStyleVar_SelectableRounding          = 36_c_int
integer(c_int), parameter :: ImGuiStyleVar_DragDropTargetRounding      = 37_c_int
integer(c_int), parameter :: ImGuiStyleVar_ButtonTextAlign             = 38_c_int
integer(c_int), parameter :: ImGuiStyleVar_SelectableTextAlign         = 39_c_int
integer(c_int), parameter :: ImGuiStyleVar_SeparatorSize               = 40_c_int
integer(c_int), parameter :: ImGuiStyleVar_SeparatorTextBorderSize     = 41_c_int
integer(c_int), parameter :: ImGuiStyleVar_SeparatorTextAlign          = 42_c_int
integer(c_int), parameter :: ImGuiStyleVar_SeparatorTextPadding        = 43_c_int
integer(c_int), parameter :: ImGuiStyleVar_DockingSeparatorSize        = 44_c_int
integer(c_int), parameter :: ImGuiStyleVar_COUNT                       = 45_c_int
! ImGuiTabBarFlags_ (imgui:1480)
integer(c_int), parameter :: ImGuiTabBarFlags_None                         = 0_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_Reorderable                  = 1_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_AutoSelectNewTabs            = 2_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_TabListPopupButton           = 4_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_NoCloseWithMiddleMouseButton = 8_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_NoTabListScrollingButtons    = 16_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_NoTooltip                    = 32_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_DrawSelectedOverline         = 64_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_FittingPolicyMixed           = 128_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_FittingPolicyShrink          = 256_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_FittingPolicyScroll          = 512_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_FittingPolicyMask_           = 896_c_int
integer(c_int), parameter :: ImGuiTabBarFlags_FittingPolicyDefault_        = 128_c_int
! ImGuiTabItemFlags_ (imgui:1504)
integer(c_int), parameter :: ImGuiTabItemFlags_None                         = 0_c_int
integer(c_int), parameter :: ImGuiTabItemFlags_UnsavedDocument              = 1_c_int
integer(c_int), parameter :: ImGuiTabItemFlags_SetSelected                  = 2_c_int
integer(c_int), parameter :: ImGuiTabItemFlags_NoCloseWithMiddleMouseButton = 4_c_int
integer(c_int), parameter :: ImGuiTabItemFlags_NoPushId                     = 8_c_int
integer(c_int), parameter :: ImGuiTabItemFlags_NoTooltip                    = 16_c_int
integer(c_int), parameter :: ImGuiTabItemFlags_NoReorder                    = 32_c_int
integer(c_int), parameter :: ImGuiTabItemFlags_Leading                      = 64_c_int
integer(c_int), parameter :: ImGuiTabItemFlags_Trailing                     = 128_c_int
integer(c_int), parameter :: ImGuiTabItemFlags_NoAssumedClosure             = 256_c_int
! ImGuiTableBgTarget_ (imgui:2270)
integer(c_int), parameter :: ImGuiTableBgTarget_None   = 0_c_int
integer(c_int), parameter :: ImGuiTableBgTarget_RowBg0 = 1_c_int
integer(c_int), parameter :: ImGuiTableBgTarget_RowBg1 = 2_c_int
integer(c_int), parameter :: ImGuiTableBgTarget_CellBg = 3_c_int
! ImGuiTableColumnFlags_ (imgui:2217)
integer(c_int), parameter :: ImGuiTableColumnFlags_None                 = 0_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_Disabled             = 1_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_DefaultHide          = 2_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_DefaultSort          = 4_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_WidthStretch         = 8_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_WidthFixed           = 16_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoResize             = 32_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoReorder            = 64_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoHide               = 128_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoClip               = 256_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoSort               = 512_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoSortAscending      = 1024_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoSortDescending     = 2048_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoHeaderLabel        = 4096_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoHeaderWidth        = 8192_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_PreferSortAscending  = 16384_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_PreferSortDescending = 32768_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_IndentEnable         = 65536_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_IndentDisable        = 131072_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_AngledHeader         = 262144_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_IsEnabled            = 16777216_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_IsVisible            = 33554432_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_IsSorted             = 67108864_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_IsHovered            = 134217728_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_WidthMask_           = 24_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_IndentMask_          = 196608_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_StatusMask_          = 251658240_c_int
integer(c_int), parameter :: ImGuiTableColumnFlags_NoDirectResize_      = 1073741824_c_int
! ImGuiTableFlags_ (imgui:2164)
integer(c_int), parameter :: ImGuiTableFlags_None                       = 0_c_int
integer(c_int), parameter :: ImGuiTableFlags_Resizable                  = 1_c_int
integer(c_int), parameter :: ImGuiTableFlags_Reorderable                = 2_c_int
integer(c_int), parameter :: ImGuiTableFlags_Hideable                   = 4_c_int
integer(c_int), parameter :: ImGuiTableFlags_Sortable                   = 8_c_int
integer(c_int), parameter :: ImGuiTableFlags_NoSavedSettings            = 16_c_int
integer(c_int), parameter :: ImGuiTableFlags_ContextMenuInBody          = 32_c_int
integer(c_int), parameter :: ImGuiTableFlags_RowBg                      = 64_c_int
integer(c_int), parameter :: ImGuiTableFlags_BordersInnerH              = 128_c_int
integer(c_int), parameter :: ImGuiTableFlags_BordersOuterH              = 256_c_int
integer(c_int), parameter :: ImGuiTableFlags_BordersInnerV              = 512_c_int
integer(c_int), parameter :: ImGuiTableFlags_BordersOuterV              = 1024_c_int
integer(c_int), parameter :: ImGuiTableFlags_BordersH                   = 384_c_int
integer(c_int), parameter :: ImGuiTableFlags_BordersV                   = 1536_c_int
integer(c_int), parameter :: ImGuiTableFlags_BordersInner               = 640_c_int
integer(c_int), parameter :: ImGuiTableFlags_BordersOuter               = 1280_c_int
integer(c_int), parameter :: ImGuiTableFlags_Borders                    = 1920_c_int
integer(c_int), parameter :: ImGuiTableFlags_NoBordersInBody            = 2048_c_int
integer(c_int), parameter :: ImGuiTableFlags_NoBordersInBodyUntilResize = 4096_c_int
integer(c_int), parameter :: ImGuiTableFlags_SizingFixedFit             = 8192_c_int
integer(c_int), parameter :: ImGuiTableFlags_SizingFixedSame            = 16384_c_int
integer(c_int), parameter :: ImGuiTableFlags_SizingStretchProp          = 24576_c_int
integer(c_int), parameter :: ImGuiTableFlags_SizingStretchSame          = 32768_c_int
integer(c_int), parameter :: ImGuiTableFlags_NoHostExtendX              = 65536_c_int
integer(c_int), parameter :: ImGuiTableFlags_NoHostExtendY              = 131072_c_int
integer(c_int), parameter :: ImGuiTableFlags_NoKeepColumnsVisible       = 262144_c_int
integer(c_int), parameter :: ImGuiTableFlags_PreciseWidths              = 524288_c_int
integer(c_int), parameter :: ImGuiTableFlags_NoClip                     = 1048576_c_int
integer(c_int), parameter :: ImGuiTableFlags_PadOuterX                  = 2097152_c_int
integer(c_int), parameter :: ImGuiTableFlags_NoPadOuterX                = 4194304_c_int
integer(c_int), parameter :: ImGuiTableFlags_NoPadInnerX                = 8388608_c_int
integer(c_int), parameter :: ImGuiTableFlags_ScrollX                    = 16777216_c_int
integer(c_int), parameter :: ImGuiTableFlags_ScrollY                    = 33554432_c_int
integer(c_int), parameter :: ImGuiTableFlags_SortMulti                  = 67108864_c_int
integer(c_int), parameter :: ImGuiTableFlags_SortTristate               = 134217728_c_int
integer(c_int), parameter :: ImGuiTableFlags_HighlightHoveredColumn     = 268435456_c_int
integer(c_int), parameter :: ImGuiTableFlags_SizingMask_                = 57344_c_int
! ImGuiTableRowFlags_ (imgui:2255)
integer(c_int), parameter :: ImGuiTableRowFlags_None    = 0_c_int
integer(c_int), parameter :: ImGuiTableRowFlags_Headers = 1_c_int
! ImGuiTreeNodeFlags_ (imgui:1389)
integer(c_int), parameter :: ImGuiTreeNodeFlags_None                 = 0_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_Selected             = 1_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_Framed               = 2_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_AllowOverlap         = 4_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_NoTreePushOnOpen     = 8_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_NoAutoOpenOnLog      = 16_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_DefaultOpen          = 32_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_OpenOnDoubleClick    = 64_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_OpenOnArrow          = 128_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_Leaf                 = 256_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_Bullet               = 512_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_FramePadding         = 1024_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_SpanAvailWidth       = 2048_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_SpanFullWidth        = 4096_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_SpanLabelWidth       = 8192_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_SpanAllColumns       = 16384_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_LabelSpanAllColumns  = 32768_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_NavLeftJumpsToParent = 131072_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_CollapsingHeader     = 26_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_DrawLinesNone        = 262144_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_DrawLinesFull        = 524288_c_int
integer(c_int), parameter :: ImGuiTreeNodeFlags_DrawLinesToNodes     = 1048576_c_int
! ImGuiViewportFlags_ (imgui:4236)
integer(c_int), parameter :: ImGuiViewportFlags_None                = 0_c_int
integer(c_int), parameter :: ImGuiViewportFlags_IsPlatformWindow    = 1_c_int
integer(c_int), parameter :: ImGuiViewportFlags_IsPlatformMonitor   = 2_c_int
integer(c_int), parameter :: ImGuiViewportFlags_OwnedByApp          = 4_c_int
integer(c_int), parameter :: ImGuiViewportFlags_NoDecoration        = 8_c_int
integer(c_int), parameter :: ImGuiViewportFlags_NoTaskBarIcon       = 16_c_int
integer(c_int), parameter :: ImGuiViewportFlags_NoFocusOnAppearing  = 32_c_int
integer(c_int), parameter :: ImGuiViewportFlags_NoFocusOnClick      = 64_c_int
integer(c_int), parameter :: ImGuiViewportFlags_NoInputs            = 128_c_int
integer(c_int), parameter :: ImGuiViewportFlags_NoRendererClear     = 256_c_int
integer(c_int), parameter :: ImGuiViewportFlags_NoAutoMerge         = 512_c_int
integer(c_int), parameter :: ImGuiViewportFlags_TopMost             = 1024_c_int
integer(c_int), parameter :: ImGuiViewportFlags_CanHostOtherWindows = 2048_c_int
integer(c_int), parameter :: ImGuiViewportFlags_IsMinimized         = 4096_c_int
integer(c_int), parameter :: ImGuiViewportFlags_IsFocused           = 8192_c_int
! ImGuiWindowFlags_ (imgui:1227)
integer(c_int), parameter :: ImGuiWindowFlags_None                      = 0_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoTitleBar                = 1_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoResize                  = 2_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoMove                    = 4_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoScrollbar               = 8_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoScrollWithMouse         = 16_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoCollapse                = 32_c_int
integer(c_int), parameter :: ImGuiWindowFlags_AlwaysAutoResize          = 64_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoBackground              = 128_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoSavedSettings           = 256_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoMouseInputs             = 512_c_int
integer(c_int), parameter :: ImGuiWindowFlags_MenuBar                   = 1024_c_int
integer(c_int), parameter :: ImGuiWindowFlags_HorizontalScrollbar       = 2048_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoFocusOnAppearing        = 4096_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoBringToFrontOnFocus     = 8192_c_int
integer(c_int), parameter :: ImGuiWindowFlags_AlwaysVerticalScrollbar   = 16384_c_int
integer(c_int), parameter :: ImGuiWindowFlags_AlwaysHorizontalScrollbar = 32768_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoNavInputs               = 65536_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoNavFocus                = 131072_c_int
integer(c_int), parameter :: ImGuiWindowFlags_UnsavedDocument           = 262144_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoDocking                 = 524288_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoNav                     = 196608_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoDecoration              = 43_c_int
integer(c_int), parameter :: ImGuiWindowFlags_NoInputs                  = 197120_c_int
integer(c_int), parameter :: ImGuiWindowFlags_DockNodeHost              = 8388608_c_int
integer(c_int), parameter :: ImGuiWindowFlags_ChildWindow               = 16777216_c_int
integer(c_int), parameter :: ImGuiWindowFlags_Tooltip                   = 33554432_c_int
integer(c_int), parameter :: ImGuiWindowFlags_Popup                     = 67108864_c_int
integer(c_int), parameter :: ImGuiWindowFlags_Modal                     = 134217728_c_int
integer(c_int), parameter :: ImGuiWindowFlags_ChildMenu                 = 268435456_c_int
! ImTextureFormat (imgui:3764)
integer(c_int), parameter :: ImTextureFormat_RGBA32 = 0_c_int
integer(c_int), parameter :: ImTextureFormat_Alpha8 = 1_c_int
! ImTextureStatus (imgui:3771)
integer(c_int), parameter :: ImTextureStatus_OK          = 0_c_int
integer(c_int), parameter :: ImTextureStatus_Destroyed   = 1_c_int
integer(c_int), parameter :: ImTextureStatus_WantCreate  = 2_c_int
integer(c_int), parameter :: ImTextureStatus_WantUpdates = 3_c_int
integer(c_int), parameter :: ImTextureStatus_WantDestroy = 4_c_int
endmodule figure_cimgui_enums
