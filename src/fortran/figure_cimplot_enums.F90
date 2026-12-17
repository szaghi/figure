!< figure_cimplot_enums, ImPlot enumerators.
module figure_cimplot_enums
!< figure_cimplot_enums, ImPlot enumerators.
!<
!< The 228 enumerators of the 36 public ImPlot enums, their values ImPlot 1.2 WIP's (cimplot v1.1). Names are the C
!< names; combine flags with `ior`. FIGURE's own source since szaghi/figure#15 P27, frozen: the values were generated
!< once from the cimplot metadata, which the repository no longer holds; the public API re-exports them, so they do not
!< change.
use, intrinsic :: iso_c_binding, only : c_int

implicit none
private
public :: ImAxis_X1, ImAxis_X2, ImAxis_X3, ImAxis_Y1, ImAxis_Y2, ImAxis_Y3, ImAxis_COUNT, ImPlotAxisFlags_None
public :: ImPlotAxisFlags_NoLabel, ImPlotAxisFlags_NoGridLines, ImPlotAxisFlags_NoTickMarks, ImPlotAxisFlags_NoTickLabels
public :: ImPlotAxisFlags_NoInitialFit, ImPlotAxisFlags_NoMenus, ImPlotAxisFlags_NoSideSwitch, ImPlotAxisFlags_NoHighlight
public :: ImPlotAxisFlags_Opposite, ImPlotAxisFlags_Foreground, ImPlotAxisFlags_Invert, ImPlotAxisFlags_AutoFit
public :: ImPlotAxisFlags_RangeFit, ImPlotAxisFlags_PanStretch, ImPlotAxisFlags_LockMin, ImPlotAxisFlags_LockMax
public :: ImPlotAxisFlags_TickLabelsInside, ImPlotAxisFlags_Lock, ImPlotAxisFlags_NoDecorations, ImPlotAxisFlags_AuxDefault
public :: ImPlotBarGroupsFlags_None, ImPlotBarGroupsFlags_Horizontal, ImPlotBarGroupsFlags_Stacked, ImPlotBarsFlags_None
public :: ImPlotBarsFlags_Horizontal, ImPlotBin_Sqrt, ImPlotBin_Sturges, ImPlotBin_Rice, ImPlotBin_Scott, ImPlotBubblesFlags_None
public :: ImPlotCol_FrameBg, ImPlotCol_PlotBg, ImPlotCol_PlotBorder, ImPlotCol_LegendBg, ImPlotCol_LegendBorder
public :: ImPlotCol_LegendText, ImPlotCol_TitleText, ImPlotCol_InlayText, ImPlotCol_AxisText, ImPlotCol_AxisGrid, ImPlotCol_AxisTick
public :: ImPlotCol_AxisBg, ImPlotCol_AxisBgHovered, ImPlotCol_AxisBgActive, ImPlotCol_Selection, ImPlotCol_Crosshairs
public :: ImPlotCol_COUNT, ImPlotColormap_Deep, ImPlotColormap_Dark, ImPlotColormap_Pastel, ImPlotColormap_Paired
public :: ImPlotColormap_Viridis, ImPlotColormap_Plasma, ImPlotColormap_Hot, ImPlotColormap_Cool, ImPlotColormap_Pink
public :: ImPlotColormap_Jet, ImPlotColormap_Twilight, ImPlotColormap_RdBu, ImPlotColormap_BrBG, ImPlotColormap_PiYG
public :: ImPlotColormap_Spectral, ImPlotColormap_Greys, ImPlotColormapScaleFlags_None, ImPlotColormapScaleFlags_NoLabel
public :: ImPlotColormapScaleFlags_Opposite, ImPlotColormapScaleFlags_Invert, ImPlotCond_None, ImPlotCond_Always, ImPlotCond_Once
public :: ImPlotDigitalFlags_None, ImPlotDragToolFlags_None, ImPlotDragToolFlags_NoCursors, ImPlotDragToolFlags_NoFit
public :: ImPlotDragToolFlags_NoInputs, ImPlotDragToolFlags_Delayed, ImPlotDragToolFlags_NoMove, ImPlotDragToolFlags_NoResize
public :: ImPlotDummyFlags_None, ImPlotErrorBarsFlags_None, ImPlotErrorBarsFlags_Horizontal, ImPlotFlags_None, ImPlotFlags_NoTitle
public :: ImPlotFlags_NoLegend, ImPlotFlags_NoMouseText, ImPlotFlags_NoInputs, ImPlotFlags_NoMenus, ImPlotFlags_NoBoxSelect
public :: ImPlotFlags_NoFrame, ImPlotFlags_Equal, ImPlotFlags_Crosshairs, ImPlotFlags_CanvasOnly, ImPlotHeatmapFlags_None
public :: ImPlotHeatmapFlags_ColMajor, ImPlotHistogramFlags_None, ImPlotHistogramFlags_Horizontal, ImPlotHistogramFlags_Cumulative
public :: ImPlotHistogramFlags_Density, ImPlotHistogramFlags_NoOutliers, ImPlotHistogramFlags_ColMajor, ImPlotImageFlags_None
public :: ImPlotInfLinesFlags_None, ImPlotInfLinesFlags_Horizontal, ImPlotItemFlags_None, ImPlotItemFlags_NoLegend
public :: ImPlotItemFlags_NoFit, ImPlotLegendFlags_None, ImPlotLegendFlags_NoButtons, ImPlotLegendFlags_NoHighlightItem
public :: ImPlotLegendFlags_NoHighlightAxis, ImPlotLegendFlags_NoMenus, ImPlotLegendFlags_Outside, ImPlotLegendFlags_Horizontal
public :: ImPlotLegendFlags_Sort, ImPlotLegendFlags_Reverse, ImPlotLineFlags_None, ImPlotLineFlags_Segments, ImPlotLineFlags_Loop
public :: ImPlotLineFlags_SkipNaN, ImPlotLineFlags_NoClip, ImPlotLineFlags_Shaded, ImPlotLocation_Center, ImPlotLocation_North
public :: ImPlotLocation_South, ImPlotLocation_West, ImPlotLocation_East, ImPlotLocation_NorthWest, ImPlotLocation_NorthEast
public :: ImPlotLocation_SouthWest, ImPlotLocation_SouthEast, ImPlotMarker_None, ImPlotMarker_Auto, ImPlotMarker_Circle
public :: ImPlotMarker_Square, ImPlotMarker_Diamond, ImPlotMarker_Up, ImPlotMarker_Down, ImPlotMarker_Left, ImPlotMarker_Right
public :: ImPlotMarker_Cross, ImPlotMarker_Plus, ImPlotMarker_Asterisk, ImPlotMarker_Vertical, ImPlotMarker_Horizontal
public :: ImPlotMarker_COUNT, ImPlotMouseTextFlags_None, ImPlotMouseTextFlags_NoAuxAxes, ImPlotMouseTextFlags_NoFormat
public :: ImPlotMouseTextFlags_ShowAlways, ImPlotPieChartFlags_None, ImPlotPieChartFlags_Normalize, ImPlotPieChartFlags_IgnoreHidden
public :: ImPlotPieChartFlags_Exploding, ImPlotPieChartFlags_NoSliceBorder, ImPlotPolygonFlags_None, ImPlotPolygonFlags_Concave
public :: ImPlotProp_LineColor, ImPlotProp_LineColors, ImPlotProp_LineWeight, ImPlotProp_FillColor, ImPlotProp_FillColors
public :: ImPlotProp_FillAlpha, ImPlotProp_Marker, ImPlotProp_MarkerSize, ImPlotProp_MarkerSizes, ImPlotProp_MarkerLineColor
public :: ImPlotProp_MarkerLineColors, ImPlotProp_MarkerFillColor, ImPlotProp_MarkerFillColors, ImPlotProp_Size, ImPlotProp_Offset
public :: ImPlotProp_Stride, ImPlotProp_Flags, ImPlotScale_Linear, ImPlotScale_Time, ImPlotScale_Log10, ImPlotScale_SymLog
public :: ImPlotScatterFlags_None, ImPlotScatterFlags_NoClip, ImPlotShadedFlags_None, ImPlotStairsFlags_None
public :: ImPlotStairsFlags_PreStep, ImPlotStairsFlags_Shaded, ImPlotStemsFlags_None, ImPlotStemsFlags_Horizontal
public :: ImPlotStyleVar_PlotDefaultSize, ImPlotStyleVar_PlotMinSize, ImPlotStyleVar_PlotBorderSize, ImPlotStyleVar_MinorAlpha
public :: ImPlotStyleVar_MajorTickLen, ImPlotStyleVar_MinorTickLen, ImPlotStyleVar_MajorTickSize, ImPlotStyleVar_MinorTickSize
public :: ImPlotStyleVar_MajorGridSize, ImPlotStyleVar_MinorGridSize, ImPlotStyleVar_PlotPadding, ImPlotStyleVar_LabelPadding
public :: ImPlotStyleVar_LegendPadding, ImPlotStyleVar_LegendInnerPadding, ImPlotStyleVar_LegendSpacing
public :: ImPlotStyleVar_MousePosPadding, ImPlotStyleVar_AnnotationPadding, ImPlotStyleVar_FitPadding, ImPlotStyleVar_DigitalPadding
public :: ImPlotStyleVar_DigitalSpacing, ImPlotStyleVar_COUNT, ImPlotSubplotFlags_None, ImPlotSubplotFlags_NoTitle
public :: ImPlotSubplotFlags_NoLegend, ImPlotSubplotFlags_NoMenus, ImPlotSubplotFlags_NoResize, ImPlotSubplotFlags_NoAlign
public :: ImPlotSubplotFlags_ShareItems, ImPlotSubplotFlags_LinkRows, ImPlotSubplotFlags_LinkCols, ImPlotSubplotFlags_LinkAllX
public :: ImPlotSubplotFlags_LinkAllY, ImPlotSubplotFlags_ColMajor, ImPlotTextFlags_None, ImPlotTextFlags_Vertical

! ImAxis_ (implot:125)
integer(c_int), parameter :: ImAxis_X1    = 0_c_int
integer(c_int), parameter :: ImAxis_X2    = 1_c_int
integer(c_int), parameter :: ImAxis_X3    = 2_c_int
integer(c_int), parameter :: ImAxis_Y1    = 3_c_int
integer(c_int), parameter :: ImAxis_Y2    = 4_c_int
integer(c_int), parameter :: ImAxis_Y3    = 5_c_int
integer(c_int), parameter :: ImAxis_COUNT = 6_c_int
! ImPlotAxisFlags_ (implot:175)
integer(c_int), parameter :: ImPlotAxisFlags_None             = 0_c_int
integer(c_int), parameter :: ImPlotAxisFlags_NoLabel          = 1_c_int
integer(c_int), parameter :: ImPlotAxisFlags_NoGridLines      = 2_c_int
integer(c_int), parameter :: ImPlotAxisFlags_NoTickMarks      = 4_c_int
integer(c_int), parameter :: ImPlotAxisFlags_NoTickLabels     = 8_c_int
integer(c_int), parameter :: ImPlotAxisFlags_NoInitialFit     = 16_c_int
integer(c_int), parameter :: ImPlotAxisFlags_NoMenus          = 32_c_int
integer(c_int), parameter :: ImPlotAxisFlags_NoSideSwitch     = 64_c_int
integer(c_int), parameter :: ImPlotAxisFlags_NoHighlight      = 128_c_int
integer(c_int), parameter :: ImPlotAxisFlags_Opposite         = 256_c_int
integer(c_int), parameter :: ImPlotAxisFlags_Foreground       = 512_c_int
integer(c_int), parameter :: ImPlotAxisFlags_Invert           = 1024_c_int
integer(c_int), parameter :: ImPlotAxisFlags_AutoFit          = 2048_c_int
integer(c_int), parameter :: ImPlotAxisFlags_RangeFit         = 4096_c_int
integer(c_int), parameter :: ImPlotAxisFlags_PanStretch       = 8192_c_int
integer(c_int), parameter :: ImPlotAxisFlags_LockMin          = 16384_c_int
integer(c_int), parameter :: ImPlotAxisFlags_LockMax          = 32768_c_int
integer(c_int), parameter :: ImPlotAxisFlags_TickLabelsInside = 65536_c_int
integer(c_int), parameter :: ImPlotAxisFlags_Lock             = 49152_c_int
integer(c_int), parameter :: ImPlotAxisFlags_NoDecorations    = 15_c_int
integer(c_int), parameter :: ImPlotAxisFlags_AuxDefault       = 258_c_int
! ImPlotBarGroupsFlags_ (implot:308)
integer(c_int), parameter :: ImPlotBarGroupsFlags_None       = 0_c_int
integer(c_int), parameter :: ImPlotBarGroupsFlags_Horizontal = 1024_c_int
integer(c_int), parameter :: ImPlotBarGroupsFlags_Stacked    = 2048_c_int
! ImPlotBarsFlags_ (implot:302)
integer(c_int), parameter :: ImPlotBarsFlags_None       = 0_c_int
integer(c_int), parameter :: ImPlotBarsFlags_Horizontal = 1024_c_int
! ImPlotBin_ (implot:493)
integer(c_int), parameter :: ImPlotBin_Sqrt    = -1_c_int
integer(c_int), parameter :: ImPlotBin_Sturges = -2_c_int
integer(c_int), parameter :: ImPlotBin_Rice    = -3_c_int
integer(c_int), parameter :: ImPlotBin_Scott   = -4_c_int
! ImPlotBubblesFlags_ (implot:279)
integer(c_int), parameter :: ImPlotBubblesFlags_None = 0_c_int
! ImPlotCol_ (implot:387)
integer(c_int), parameter :: ImPlotCol_FrameBg       = 0_c_int
integer(c_int), parameter :: ImPlotCol_PlotBg        = 1_c_int
integer(c_int), parameter :: ImPlotCol_PlotBorder    = 2_c_int
integer(c_int), parameter :: ImPlotCol_LegendBg      = 3_c_int
integer(c_int), parameter :: ImPlotCol_LegendBorder  = 4_c_int
integer(c_int), parameter :: ImPlotCol_LegendText    = 5_c_int
integer(c_int), parameter :: ImPlotCol_TitleText     = 6_c_int
integer(c_int), parameter :: ImPlotCol_InlayText     = 7_c_int
integer(c_int), parameter :: ImPlotCol_AxisText      = 8_c_int
integer(c_int), parameter :: ImPlotCol_AxisGrid      = 9_c_int
integer(c_int), parameter :: ImPlotCol_AxisTick      = 10_c_int
integer(c_int), parameter :: ImPlotCol_AxisBg        = 11_c_int
integer(c_int), parameter :: ImPlotCol_AxisBgHovered = 12_c_int
integer(c_int), parameter :: ImPlotCol_AxisBgActive  = 13_c_int
integer(c_int), parameter :: ImPlotCol_Selection     = 14_c_int
integer(c_int), parameter :: ImPlotCol_Crosshairs    = 15_c_int
integer(c_int), parameter :: ImPlotCol_COUNT         = 16_c_int
! ImPlotColormap_ (implot:460)
integer(c_int), parameter :: ImPlotColormap_Deep     = 0_c_int
integer(c_int), parameter :: ImPlotColormap_Dark     = 1_c_int
integer(c_int), parameter :: ImPlotColormap_Pastel   = 2_c_int
integer(c_int), parameter :: ImPlotColormap_Paired   = 3_c_int
integer(c_int), parameter :: ImPlotColormap_Viridis  = 4_c_int
integer(c_int), parameter :: ImPlotColormap_Plasma   = 5_c_int
integer(c_int), parameter :: ImPlotColormap_Hot      = 6_c_int
integer(c_int), parameter :: ImPlotColormap_Cool     = 7_c_int
integer(c_int), parameter :: ImPlotColormap_Pink     = 8_c_int
integer(c_int), parameter :: ImPlotColormap_Jet      = 9_c_int
integer(c_int), parameter :: ImPlotColormap_Twilight = 10_c_int
integer(c_int), parameter :: ImPlotColormap_RdBu     = 11_c_int
integer(c_int), parameter :: ImPlotColormap_BrBG     = 12_c_int
integer(c_int), parameter :: ImPlotColormap_PiYG     = 13_c_int
integer(c_int), parameter :: ImPlotColormap_Spectral = 14_c_int
integer(c_int), parameter :: ImPlotColormap_Greys    = 15_c_int
! ImPlotColormapScaleFlags_ (implot:248)
integer(c_int), parameter :: ImPlotColormapScaleFlags_None     = 0_c_int
integer(c_int), parameter :: ImPlotColormapScaleFlags_NoLabel  = 1_c_int
integer(c_int), parameter :: ImPlotColormapScaleFlags_Opposite = 2_c_int
integer(c_int), parameter :: ImPlotColormapScaleFlags_Invert   = 4_c_int
! ImPlotCond_ (implot:379)
integer(c_int), parameter :: ImPlotCond_None   = 0_c_int
integer(c_int), parameter :: ImPlotCond_Always = 1_c_int
integer(c_int), parameter :: ImPlotCond_Once   = 2_c_int
! ImPlotDigitalFlags_ (implot:358)
integer(c_int), parameter :: ImPlotDigitalFlags_None = 0_c_int
! ImPlotDragToolFlags_ (implot:237)
integer(c_int), parameter :: ImPlotDragToolFlags_None      = 0_c_int
integer(c_int), parameter :: ImPlotDragToolFlags_NoCursors = 1_c_int
integer(c_int), parameter :: ImPlotDragToolFlags_NoFit     = 2_c_int
integer(c_int), parameter :: ImPlotDragToolFlags_NoInputs  = 4_c_int
integer(c_int), parameter :: ImPlotDragToolFlags_Delayed   = 8_c_int
integer(c_int), parameter :: ImPlotDragToolFlags_NoMove    = 16_c_int
integer(c_int), parameter :: ImPlotDragToolFlags_NoResize  = 32_c_int
! ImPlotDummyFlags_ (implot:374)
integer(c_int), parameter :: ImPlotDummyFlags_None = 0_c_int
! ImPlotErrorBarsFlags_ (implot:315)
integer(c_int), parameter :: ImPlotErrorBarsFlags_None       = 0_c_int
integer(c_int), parameter :: ImPlotErrorBarsFlags_Horizontal = 1024_c_int
! ImPlotFlags_ (implot:160)
integer(c_int), parameter :: ImPlotFlags_None        = 0_c_int
integer(c_int), parameter :: ImPlotFlags_NoTitle     = 1_c_int
integer(c_int), parameter :: ImPlotFlags_NoLegend    = 2_c_int
integer(c_int), parameter :: ImPlotFlags_NoMouseText = 4_c_int
integer(c_int), parameter :: ImPlotFlags_NoInputs    = 8_c_int
integer(c_int), parameter :: ImPlotFlags_NoMenus     = 16_c_int
integer(c_int), parameter :: ImPlotFlags_NoBoxSelect = 32_c_int
integer(c_int), parameter :: ImPlotFlags_NoFrame     = 64_c_int
integer(c_int), parameter :: ImPlotFlags_Equal       = 128_c_int
integer(c_int), parameter :: ImPlotFlags_Crosshairs  = 256_c_int
integer(c_int), parameter :: ImPlotFlags_CanvasOnly  = 55_c_int
! ImPlotHeatmapFlags_ (implot:342)
integer(c_int), parameter :: ImPlotHeatmapFlags_None     = 0_c_int
integer(c_int), parameter :: ImPlotHeatmapFlags_ColMajor = 1024_c_int
! ImPlotHistogramFlags_ (implot:348)
integer(c_int), parameter :: ImPlotHistogramFlags_None       = 0_c_int
integer(c_int), parameter :: ImPlotHistogramFlags_Horizontal = 1024_c_int
integer(c_int), parameter :: ImPlotHistogramFlags_Cumulative = 2048_c_int
integer(c_int), parameter :: ImPlotHistogramFlags_Density    = 4096_c_int
integer(c_int), parameter :: ImPlotHistogramFlags_NoOutliers = 8192_c_int
integer(c_int), parameter :: ImPlotHistogramFlags_ColMajor   = 16384_c_int
! ImPlotImageFlags_ (implot:363)
integer(c_int), parameter :: ImPlotImageFlags_None = 0_c_int
! ImPlotInfLinesFlags_ (implot:327)
integer(c_int), parameter :: ImPlotInfLinesFlags_None       = 0_c_int
integer(c_int), parameter :: ImPlotInfLinesFlags_Horizontal = 1024_c_int
! ImPlotItemFlags_ (implot:256)
integer(c_int), parameter :: ImPlotItemFlags_None     = 0_c_int
integer(c_int), parameter :: ImPlotItemFlags_NoLegend = 1_c_int
integer(c_int), parameter :: ImPlotItemFlags_NoFit    = 2_c_int
! ImPlotLegendFlags_ (implot:216)
integer(c_int), parameter :: ImPlotLegendFlags_None            = 0_c_int
integer(c_int), parameter :: ImPlotLegendFlags_NoButtons       = 1_c_int
integer(c_int), parameter :: ImPlotLegendFlags_NoHighlightItem = 2_c_int
integer(c_int), parameter :: ImPlotLegendFlags_NoHighlightAxis = 4_c_int
integer(c_int), parameter :: ImPlotLegendFlags_NoMenus         = 8_c_int
integer(c_int), parameter :: ImPlotLegendFlags_Outside         = 16_c_int
integer(c_int), parameter :: ImPlotLegendFlags_Horizontal      = 32_c_int
integer(c_int), parameter :: ImPlotLegendFlags_Sort            = 64_c_int
integer(c_int), parameter :: ImPlotLegendFlags_Reverse         = 128_c_int
! ImPlotLineFlags_ (implot:263)
integer(c_int), parameter :: ImPlotLineFlags_None     = 0_c_int
integer(c_int), parameter :: ImPlotLineFlags_Segments = 1024_c_int
integer(c_int), parameter :: ImPlotLineFlags_Loop     = 2048_c_int
integer(c_int), parameter :: ImPlotLineFlags_SkipNaN  = 4096_c_int
integer(c_int), parameter :: ImPlotLineFlags_NoClip   = 8192_c_int
integer(c_int), parameter :: ImPlotLineFlags_Shaded   = 16384_c_int
! ImPlotLocation_ (implot:480)
integer(c_int), parameter :: ImPlotLocation_Center    = 0_c_int
integer(c_int), parameter :: ImPlotLocation_North     = 1_c_int
integer(c_int), parameter :: ImPlotLocation_South     = 2_c_int
integer(c_int), parameter :: ImPlotLocation_West      = 4_c_int
integer(c_int), parameter :: ImPlotLocation_East      = 8_c_int
integer(c_int), parameter :: ImPlotLocation_NorthWest = 5_c_int
integer(c_int), parameter :: ImPlotLocation_NorthEast = 9_c_int
integer(c_int), parameter :: ImPlotLocation_SouthWest = 6_c_int
integer(c_int), parameter :: ImPlotLocation_SouthEast = 10_c_int
! ImPlotMarker_ (implot:441)
integer(c_int), parameter :: ImPlotMarker_None       = -2_c_int
integer(c_int), parameter :: ImPlotMarker_Auto       = -1_c_int
integer(c_int), parameter :: ImPlotMarker_Circle     = 0_c_int
integer(c_int), parameter :: ImPlotMarker_Square     = 1_c_int
integer(c_int), parameter :: ImPlotMarker_Diamond    = 2_c_int
integer(c_int), parameter :: ImPlotMarker_Up         = 3_c_int
integer(c_int), parameter :: ImPlotMarker_Down       = 4_c_int
integer(c_int), parameter :: ImPlotMarker_Left       = 5_c_int
integer(c_int), parameter :: ImPlotMarker_Right      = 6_c_int
integer(c_int), parameter :: ImPlotMarker_Cross      = 7_c_int
integer(c_int), parameter :: ImPlotMarker_Plus       = 8_c_int
integer(c_int), parameter :: ImPlotMarker_Asterisk   = 9_c_int
integer(c_int), parameter :: ImPlotMarker_Vertical   = 10_c_int
integer(c_int), parameter :: ImPlotMarker_Horizontal = 11_c_int
integer(c_int), parameter :: ImPlotMarker_COUNT      = 12_c_int
! ImPlotMouseTextFlags_ (implot:229)
integer(c_int), parameter :: ImPlotMouseTextFlags_None       = 0_c_int
integer(c_int), parameter :: ImPlotMouseTextFlags_NoAuxAxes  = 1_c_int
integer(c_int), parameter :: ImPlotMouseTextFlags_NoFormat   = 2_c_int
integer(c_int), parameter :: ImPlotMouseTextFlags_ShowAlways = 4_c_int
! ImPlotPieChartFlags_ (implot:333)
integer(c_int), parameter :: ImPlotPieChartFlags_None          = 0_c_int
integer(c_int), parameter :: ImPlotPieChartFlags_Normalize     = 1024_c_int
integer(c_int), parameter :: ImPlotPieChartFlags_IgnoreHidden  = 2048_c_int
integer(c_int), parameter :: ImPlotPieChartFlags_Exploding     = 4096_c_int
integer(c_int), parameter :: ImPlotPieChartFlags_NoSliceBorder = 8192_c_int
! ImPlotPolygonFlags_ (implot:284)
integer(c_int), parameter :: ImPlotPolygonFlags_None    = 0_c_int
integer(c_int), parameter :: ImPlotPolygonFlags_Concave = 1024_c_int
! ImPlotProp_ (implot:139)
integer(c_int), parameter :: ImPlotProp_LineColor        = 0_c_int
integer(c_int), parameter :: ImPlotProp_LineColors       = 1_c_int
integer(c_int), parameter :: ImPlotProp_LineWeight       = 2_c_int
integer(c_int), parameter :: ImPlotProp_FillColor        = 3_c_int
integer(c_int), parameter :: ImPlotProp_FillColors       = 4_c_int
integer(c_int), parameter :: ImPlotProp_FillAlpha        = 5_c_int
integer(c_int), parameter :: ImPlotProp_Marker           = 6_c_int
integer(c_int), parameter :: ImPlotProp_MarkerSize       = 7_c_int
integer(c_int), parameter :: ImPlotProp_MarkerSizes      = 8_c_int
integer(c_int), parameter :: ImPlotProp_MarkerLineColor  = 9_c_int
integer(c_int), parameter :: ImPlotProp_MarkerLineColors = 10_c_int
integer(c_int), parameter :: ImPlotProp_MarkerFillColor  = 11_c_int
integer(c_int), parameter :: ImPlotProp_MarkerFillColors = 12_c_int
integer(c_int), parameter :: ImPlotProp_Size             = 13_c_int
integer(c_int), parameter :: ImPlotProp_Offset           = 14_c_int
integer(c_int), parameter :: ImPlotProp_Stride           = 15_c_int
integer(c_int), parameter :: ImPlotProp_Flags            = 16_c_int
! ImPlotScale_ (implot:433)
integer(c_int), parameter :: ImPlotScale_Linear = 0_c_int
integer(c_int), parameter :: ImPlotScale_Time   = 1_c_int
integer(c_int), parameter :: ImPlotScale_Log10  = 2_c_int
integer(c_int), parameter :: ImPlotScale_SymLog = 3_c_int
! ImPlotScatterFlags_ (implot:273)
integer(c_int), parameter :: ImPlotScatterFlags_None   = 0_c_int
integer(c_int), parameter :: ImPlotScatterFlags_NoClip = 1024_c_int
! ImPlotShadedFlags_ (implot:297)
integer(c_int), parameter :: ImPlotShadedFlags_None = 0_c_int
! ImPlotStairsFlags_ (implot:290)
integer(c_int), parameter :: ImPlotStairsFlags_None    = 0_c_int
integer(c_int), parameter :: ImPlotStairsFlags_PreStep = 1024_c_int
integer(c_int), parameter :: ImPlotStairsFlags_Shaded  = 2048_c_int
! ImPlotStemsFlags_ (implot:321)
integer(c_int), parameter :: ImPlotStemsFlags_None       = 0_c_int
integer(c_int), parameter :: ImPlotStemsFlags_Horizontal = 1024_c_int
! ImPlotStyleVar_ (implot:408)
integer(c_int), parameter :: ImPlotStyleVar_PlotDefaultSize    = 0_c_int
integer(c_int), parameter :: ImPlotStyleVar_PlotMinSize        = 1_c_int
integer(c_int), parameter :: ImPlotStyleVar_PlotBorderSize     = 2_c_int
integer(c_int), parameter :: ImPlotStyleVar_MinorAlpha         = 3_c_int
integer(c_int), parameter :: ImPlotStyleVar_MajorTickLen       = 4_c_int
integer(c_int), parameter :: ImPlotStyleVar_MinorTickLen       = 5_c_int
integer(c_int), parameter :: ImPlotStyleVar_MajorTickSize      = 6_c_int
integer(c_int), parameter :: ImPlotStyleVar_MinorTickSize      = 7_c_int
integer(c_int), parameter :: ImPlotStyleVar_MajorGridSize      = 8_c_int
integer(c_int), parameter :: ImPlotStyleVar_MinorGridSize      = 9_c_int
integer(c_int), parameter :: ImPlotStyleVar_PlotPadding        = 10_c_int
integer(c_int), parameter :: ImPlotStyleVar_LabelPadding       = 11_c_int
integer(c_int), parameter :: ImPlotStyleVar_LegendPadding      = 12_c_int
integer(c_int), parameter :: ImPlotStyleVar_LegendInnerPadding = 13_c_int
integer(c_int), parameter :: ImPlotStyleVar_LegendSpacing      = 14_c_int
integer(c_int), parameter :: ImPlotStyleVar_MousePosPadding    = 15_c_int
integer(c_int), parameter :: ImPlotStyleVar_AnnotationPadding  = 16_c_int
integer(c_int), parameter :: ImPlotStyleVar_FitPadding         = 17_c_int
integer(c_int), parameter :: ImPlotStyleVar_DigitalPadding     = 18_c_int
integer(c_int), parameter :: ImPlotStyleVar_DigitalSpacing     = 19_c_int
integer(c_int), parameter :: ImPlotStyleVar_COUNT              = 20_c_int
! ImPlotSubplotFlags_ (implot:200)
integer(c_int), parameter :: ImPlotSubplotFlags_None       = 0_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_NoTitle    = 1_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_NoLegend   = 2_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_NoMenus    = 4_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_NoResize   = 8_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_NoAlign    = 16_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_ShareItems = 32_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_LinkRows   = 64_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_LinkCols   = 128_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_LinkAllX   = 256_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_LinkAllY   = 512_c_int
integer(c_int), parameter :: ImPlotSubplotFlags_ColMajor   = 1024_c_int
! ImPlotTextFlags_ (implot:368)
integer(c_int), parameter :: ImPlotTextFlags_None     = 0_c_int
integer(c_int), parameter :: ImPlotTextFlags_Vertical = 1024_c_int
endmodule figure_cimplot_enums
