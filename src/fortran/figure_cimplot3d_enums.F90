!< figure_cimplot3d_enums, ImPlot3D enumerators.
module figure_cimplot3d_enums
!< figure_cimplot3d_enums, ImPlot3D enumerators.
!<
!< The 164 enumerators of the 22 public ImPlot3D enums, their values ImPlot3D 0.6 WIP's (cimplot3d v0.5). Names are the
!< C names; combine flags with `ior`. FIGURE's own source since szaghi/figure#15 P27, frozen: the values were generated
!< once from the cimplot3d metadata, which the repository no longer holds; the public API re-exports them, so they do
!< not change.
use, intrinsic :: iso_c_binding, only : c_int

implicit none
private
public :: ImAxis3D_X, ImAxis3D_Y, ImAxis3D_Z, ImAxis3D_COUNT, ImPlane3D_YZ, ImPlane3D_XZ, ImPlane3D_XY, ImPlane3D_COUNT
public :: ImPlot3DAxisFlags_None, ImPlot3DAxisFlags_NoLabel, ImPlot3DAxisFlags_NoGridLines, ImPlot3DAxisFlags_NoTickMarks
public :: ImPlot3DAxisFlags_NoTickLabels, ImPlot3DAxisFlags_LockMin, ImPlot3DAxisFlags_LockMax, ImPlot3DAxisFlags_AutoFit
public :: ImPlot3DAxisFlags_Invert, ImPlot3DAxisFlags_PanStretch, ImPlot3DAxisFlags_Lock, ImPlot3DAxisFlags_NoDecorations
public :: ImPlot3DCol_TitleText, ImPlot3DCol_InlayText, ImPlot3DCol_FrameBg, ImPlot3DCol_PlotBg, ImPlot3DCol_PlotBorder
public :: ImPlot3DCol_LegendBg, ImPlot3DCol_LegendBorder, ImPlot3DCol_LegendText, ImPlot3DCol_AxisText, ImPlot3DCol_AxisGrid
public :: ImPlot3DCol_AxisTick, ImPlot3DCol_AxisBg, ImPlot3DCol_AxisBgHovered, ImPlot3DCol_AxisBgActive, ImPlot3DCol_COUNT
public :: ImPlot3DColormap_Deep, ImPlot3DColormap_Dark, ImPlot3DColormap_Pastel, ImPlot3DColormap_Paired, ImPlot3DColormap_Viridis
public :: ImPlot3DColormap_Plasma, ImPlot3DColormap_Hot, ImPlot3DColormap_Cool, ImPlot3DColormap_Pink, ImPlot3DColormap_Jet
public :: ImPlot3DColormap_Twilight, ImPlot3DColormap_RdBu, ImPlot3DColormap_BrBG, ImPlot3DColormap_PiYG, ImPlot3DColormap_Spectral
public :: ImPlot3DColormap_Greys, ImPlot3DCond_None, ImPlot3DCond_Always, ImPlot3DCond_Once, ImPlot3DDummyFlags_None
public :: ImPlot3DFlags_None, ImPlot3DFlags_NoTitle, ImPlot3DFlags_NoLegend, ImPlot3DFlags_NoMouseText, ImPlot3DFlags_NoClip
public :: ImPlot3DFlags_NoMenus, ImPlot3DFlags_Equal, ImPlot3DFlags_NoRotate, ImPlot3DFlags_NoPan, ImPlot3DFlags_NoZoom
public :: ImPlot3DFlags_NoInputs, ImPlot3DFlags_CanvasOnly, ImPlot3DImageFlags_None, ImPlot3DImageFlags_NoLegend
public :: ImPlot3DImageFlags_NoFit, ImPlot3DItemFlags_None, ImPlot3DItemFlags_NoLegend, ImPlot3DItemFlags_NoFit
public :: ImPlot3DLegendFlags_None, ImPlot3DLegendFlags_NoButtons, ImPlot3DLegendFlags_NoHighlightItem
public :: ImPlot3DLegendFlags_Horizontal, ImPlot3DLineFlags_None, ImPlot3DLineFlags_NoLegend, ImPlot3DLineFlags_NoFit
public :: ImPlot3DLineFlags_Segments, ImPlot3DLineFlags_Loop, ImPlot3DLineFlags_SkipNaN, ImPlot3DLocation_Center
public :: ImPlot3DLocation_North, ImPlot3DLocation_South, ImPlot3DLocation_West, ImPlot3DLocation_East, ImPlot3DLocation_NorthWest
public :: ImPlot3DLocation_NorthEast, ImPlot3DLocation_SouthWest, ImPlot3DLocation_SouthEast, ImPlot3DMarker_None
public :: ImPlot3DMarker_Auto, ImPlot3DMarker_Circle, ImPlot3DMarker_Square, ImPlot3DMarker_Diamond, ImPlot3DMarker_Up
public :: ImPlot3DMarker_Down, ImPlot3DMarker_Left, ImPlot3DMarker_Right, ImPlot3DMarker_Cross, ImPlot3DMarker_Plus
public :: ImPlot3DMarker_Asterisk, ImPlot3DMarker_COUNT, ImPlot3DMeshFlags_None, ImPlot3DMeshFlags_NoLegend, ImPlot3DMeshFlags_NoFit
public :: ImPlot3DMeshFlags_NoLines, ImPlot3DMeshFlags_NoFill, ImPlot3DMeshFlags_NoMarkers, ImPlot3DProp_LineColor
public :: ImPlot3DProp_LineColors, ImPlot3DProp_LineWeight, ImPlot3DProp_FillColor, ImPlot3DProp_FillColors, ImPlot3DProp_FillAlpha
public :: ImPlot3DProp_Marker, ImPlot3DProp_MarkerSize, ImPlot3DProp_MarkerSizes, ImPlot3DProp_MarkerLineColor
public :: ImPlot3DProp_MarkerLineColors, ImPlot3DProp_MarkerFillColor, ImPlot3DProp_MarkerFillColors, ImPlot3DProp_Offset
public :: ImPlot3DProp_Stride, ImPlot3DProp_Flags, ImPlot3DQuadFlags_None, ImPlot3DQuadFlags_NoLegend, ImPlot3DQuadFlags_NoFit
public :: ImPlot3DQuadFlags_NoLines, ImPlot3DQuadFlags_NoFill, ImPlot3DQuadFlags_NoMarkers, ImPlot3DScale_Linear
public :: ImPlot3DScale_Log10, ImPlot3DScale_SymLog, ImPlot3DScatterFlags_None, ImPlot3DScatterFlags_NoLegend
public :: ImPlot3DScatterFlags_NoFit, ImPlot3DStyleVar_LineWeight, ImPlot3DStyleVar_Marker, ImPlot3DStyleVar_MarkerSize
public :: ImPlot3DStyleVar_FillAlpha, ImPlot3DStyleVar_PlotDefaultSize, ImPlot3DStyleVar_PlotMinSize, ImPlot3DStyleVar_PlotPadding
public :: ImPlot3DStyleVar_LabelPadding, ImPlot3DStyleVar_ViewScaleFactor, ImPlot3DStyleVar_LegendPadding
public :: ImPlot3DStyleVar_LegendInnerPadding, ImPlot3DStyleVar_LegendSpacing, ImPlot3DStyleVar_COUNT, ImPlot3DSurfaceFlags_None
public :: ImPlot3DSurfaceFlags_NoLegend, ImPlot3DSurfaceFlags_NoFit, ImPlot3DSurfaceFlags_NoLines, ImPlot3DSurfaceFlags_NoFill
public :: ImPlot3DSurfaceFlags_NoMarkers, ImPlot3DTriangleFlags_None, ImPlot3DTriangleFlags_NoLegend, ImPlot3DTriangleFlags_NoFit
public :: ImPlot3DTriangleFlags_NoLines, ImPlot3DTriangleFlags_NoFill, ImPlot3DTriangleFlags_NoMarkers

! ImAxis3D_ (implot3d:318)
integer(c_int), parameter :: ImAxis3D_X     = 0_c_int
integer(c_int), parameter :: ImAxis3D_Y     = 1_c_int
integer(c_int), parameter :: ImAxis3D_Z     = 2_c_int
integer(c_int), parameter :: ImAxis3D_COUNT = 3_c_int
! ImPlane3D_ (implot3d:326)
integer(c_int), parameter :: ImPlane3D_YZ    = 0_c_int
integer(c_int), parameter :: ImPlane3D_XZ    = 1_c_int
integer(c_int), parameter :: ImPlane3D_XY    = 2_c_int
integer(c_int), parameter :: ImPlane3D_COUNT = 3_c_int
! ImPlot3DAxisFlags_ (implot3d:302)
integer(c_int), parameter :: ImPlot3DAxisFlags_None          = 0_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_NoLabel       = 1_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_NoGridLines   = 2_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_NoTickMarks   = 4_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_NoTickLabels  = 8_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_LockMin       = 16_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_LockMax       = 32_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_AutoFit       = 64_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_Invert        = 128_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_PanStretch    = 256_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_Lock          = 48_c_int
integer(c_int), parameter :: ImPlot3DAxisFlags_NoDecorations = 11_c_int
! ImPlot3DCol_ (implot3d:147)
integer(c_int), parameter :: ImPlot3DCol_TitleText     = 0_c_int
integer(c_int), parameter :: ImPlot3DCol_InlayText     = 1_c_int
integer(c_int), parameter :: ImPlot3DCol_FrameBg       = 2_c_int
integer(c_int), parameter :: ImPlot3DCol_PlotBg        = 3_c_int
integer(c_int), parameter :: ImPlot3DCol_PlotBorder    = 4_c_int
integer(c_int), parameter :: ImPlot3DCol_LegendBg      = 5_c_int
integer(c_int), parameter :: ImPlot3DCol_LegendBorder  = 6_c_int
integer(c_int), parameter :: ImPlot3DCol_LegendText    = 7_c_int
integer(c_int), parameter :: ImPlot3DCol_AxisText      = 8_c_int
integer(c_int), parameter :: ImPlot3DCol_AxisGrid      = 9_c_int
integer(c_int), parameter :: ImPlot3DCol_AxisTick      = 10_c_int
integer(c_int), parameter :: ImPlot3DCol_AxisBg        = 11_c_int
integer(c_int), parameter :: ImPlot3DCol_AxisBgHovered = 12_c_int
integer(c_int), parameter :: ImPlot3DCol_AxisBgActive  = 13_c_int
integer(c_int), parameter :: ImPlot3DCol_COUNT         = 14_c_int
! ImPlot3DColormap_ (implot3d:341)
integer(c_int), parameter :: ImPlot3DColormap_Deep     = 0_c_int
integer(c_int), parameter :: ImPlot3DColormap_Dark     = 1_c_int
integer(c_int), parameter :: ImPlot3DColormap_Pastel   = 2_c_int
integer(c_int), parameter :: ImPlot3DColormap_Paired   = 3_c_int
integer(c_int), parameter :: ImPlot3DColormap_Viridis  = 4_c_int
integer(c_int), parameter :: ImPlot3DColormap_Plasma   = 5_c_int
integer(c_int), parameter :: ImPlot3DColormap_Hot      = 6_c_int
integer(c_int), parameter :: ImPlot3DColormap_Cool     = 7_c_int
integer(c_int), parameter :: ImPlot3DColormap_Pink     = 8_c_int
integer(c_int), parameter :: ImPlot3DColormap_Jet      = 9_c_int
integer(c_int), parameter :: ImPlot3DColormap_Twilight = 10_c_int
integer(c_int), parameter :: ImPlot3DColormap_RdBu     = 11_c_int
integer(c_int), parameter :: ImPlot3DColormap_BrBG     = 12_c_int
integer(c_int), parameter :: ImPlot3DColormap_PiYG     = 13_c_int
integer(c_int), parameter :: ImPlot3DColormap_Spectral = 14_c_int
integer(c_int), parameter :: ImPlot3DColormap_Greys    = 15_c_int
! ImPlot3DCond_ (implot3d:141)
integer(c_int), parameter :: ImPlot3DCond_None   = 0_c_int
integer(c_int), parameter :: ImPlot3DCond_Always = 1_c_int
integer(c_int), parameter :: ImPlot3DCond_Once   = 2_c_int
! ImPlot3DDummyFlags_ (implot3d:276)
integer(c_int), parameter :: ImPlot3DDummyFlags_None = 0_c_int
! ImPlot3DFlags_ (implot3d:125)
integer(c_int), parameter :: ImPlot3DFlags_None        = 0_c_int
integer(c_int), parameter :: ImPlot3DFlags_NoTitle     = 1_c_int
integer(c_int), parameter :: ImPlot3DFlags_NoLegend    = 2_c_int
integer(c_int), parameter :: ImPlot3DFlags_NoMouseText = 4_c_int
integer(c_int), parameter :: ImPlot3DFlags_NoClip      = 8_c_int
integer(c_int), parameter :: ImPlot3DFlags_NoMenus     = 16_c_int
integer(c_int), parameter :: ImPlot3DFlags_Equal       = 32_c_int
integer(c_int), parameter :: ImPlot3DFlags_NoRotate    = 64_c_int
integer(c_int), parameter :: ImPlot3DFlags_NoPan       = 128_c_int
integer(c_int), parameter :: ImPlot3DFlags_NoZoom      = 256_c_int
integer(c_int), parameter :: ImPlot3DFlags_NoInputs    = 512_c_int
integer(c_int), parameter :: ImPlot3DFlags_CanvasOnly  = 7_c_int
! ImPlot3DImageFlags_ (implot3d:269)
integer(c_int), parameter :: ImPlot3DImageFlags_None     = 0_c_int
integer(c_int), parameter :: ImPlot3DImageFlags_NoLegend = 1_c_int
integer(c_int), parameter :: ImPlot3DImageFlags_NoFit    = 2_c_int
! ImPlot3DItemFlags_ (implot3d:205)
integer(c_int), parameter :: ImPlot3DItemFlags_None     = 0_c_int
integer(c_int), parameter :: ImPlot3DItemFlags_NoLegend = 1_c_int
integer(c_int), parameter :: ImPlot3DItemFlags_NoFit    = 2_c_int
! ImPlot3DLegendFlags_ (implot3d:281)
integer(c_int), parameter :: ImPlot3DLegendFlags_None            = 0_c_int
integer(c_int), parameter :: ImPlot3DLegendFlags_NoButtons       = 1_c_int
integer(c_int), parameter :: ImPlot3DLegendFlags_NoHighlightItem = 2_c_int
integer(c_int), parameter :: ImPlot3DLegendFlags_Horizontal      = 4_c_int
! ImPlot3DLineFlags_ (implot3d:219)
integer(c_int), parameter :: ImPlot3DLineFlags_None     = 0_c_int
integer(c_int), parameter :: ImPlot3DLineFlags_NoLegend = 1_c_int
integer(c_int), parameter :: ImPlot3DLineFlags_NoFit    = 2_c_int
integer(c_int), parameter :: ImPlot3DLineFlags_Segments = 1024_c_int
integer(c_int), parameter :: ImPlot3DLineFlags_Loop     = 2048_c_int
integer(c_int), parameter :: ImPlot3DLineFlags_SkipNaN  = 4096_c_int
! ImPlot3DLocation_ (implot3d:289)
integer(c_int), parameter :: ImPlot3DLocation_Center    = 0_c_int
integer(c_int), parameter :: ImPlot3DLocation_North     = 1_c_int
integer(c_int), parameter :: ImPlot3DLocation_South     = 2_c_int
integer(c_int), parameter :: ImPlot3DLocation_West      = 4_c_int
integer(c_int), parameter :: ImPlot3DLocation_East      = 8_c_int
integer(c_int), parameter :: ImPlot3DLocation_NorthWest = 5_c_int
integer(c_int), parameter :: ImPlot3DLocation_NorthEast = 9_c_int
integer(c_int), parameter :: ImPlot3DLocation_SouthWest = 6_c_int
integer(c_int), parameter :: ImPlot3DLocation_SouthEast = 10_c_int
! ImPlot3DMarker_ (implot3d:188)
integer(c_int), parameter :: ImPlot3DMarker_None     = -2_c_int
integer(c_int), parameter :: ImPlot3DMarker_Auto     = -1_c_int
integer(c_int), parameter :: ImPlot3DMarker_Circle   = 0_c_int
integer(c_int), parameter :: ImPlot3DMarker_Square   = 1_c_int
integer(c_int), parameter :: ImPlot3DMarker_Diamond  = 2_c_int
integer(c_int), parameter :: ImPlot3DMarker_Up       = 3_c_int
integer(c_int), parameter :: ImPlot3DMarker_Down     = 4_c_int
integer(c_int), parameter :: ImPlot3DMarker_Left     = 5_c_int
integer(c_int), parameter :: ImPlot3DMarker_Right    = 6_c_int
integer(c_int), parameter :: ImPlot3DMarker_Cross    = 7_c_int
integer(c_int), parameter :: ImPlot3DMarker_Plus     = 8_c_int
integer(c_int), parameter :: ImPlot3DMarker_Asterisk = 9_c_int
integer(c_int), parameter :: ImPlot3DMarker_COUNT    = 10_c_int
! ImPlot3DMeshFlags_ (implot3d:259)
integer(c_int), parameter :: ImPlot3DMeshFlags_None      = 0_c_int
integer(c_int), parameter :: ImPlot3DMeshFlags_NoLegend  = 1_c_int
integer(c_int), parameter :: ImPlot3DMeshFlags_NoFit     = 2_c_int
integer(c_int), parameter :: ImPlot3DMeshFlags_NoLines   = 1024_c_int
integer(c_int), parameter :: ImPlot3DMeshFlags_NoFill    = 2048_c_int
integer(c_int), parameter :: ImPlot3DMeshFlags_NoMarkers = 4096_c_int
! ImPlot3DProp_ (implot3d:105)
integer(c_int), parameter :: ImPlot3DProp_LineColor        = 0_c_int
integer(c_int), parameter :: ImPlot3DProp_LineColors       = 1_c_int
integer(c_int), parameter :: ImPlot3DProp_LineWeight       = 2_c_int
integer(c_int), parameter :: ImPlot3DProp_FillColor        = 3_c_int
integer(c_int), parameter :: ImPlot3DProp_FillColors       = 4_c_int
integer(c_int), parameter :: ImPlot3DProp_FillAlpha        = 5_c_int
integer(c_int), parameter :: ImPlot3DProp_Marker           = 6_c_int
integer(c_int), parameter :: ImPlot3DProp_MarkerSize       = 7_c_int
integer(c_int), parameter :: ImPlot3DProp_MarkerSizes      = 8_c_int
integer(c_int), parameter :: ImPlot3DProp_MarkerLineColor  = 9_c_int
integer(c_int), parameter :: ImPlot3DProp_MarkerLineColors = 10_c_int
integer(c_int), parameter :: ImPlot3DProp_MarkerFillColor  = 11_c_int
integer(c_int), parameter :: ImPlot3DProp_MarkerFillColors = 12_c_int
integer(c_int), parameter :: ImPlot3DProp_Offset           = 13_c_int
integer(c_int), parameter :: ImPlot3DProp_Stride           = 14_c_int
integer(c_int), parameter :: ImPlot3DProp_Flags            = 15_c_int
! ImPlot3DQuadFlags_ (implot3d:239)
integer(c_int), parameter :: ImPlot3DQuadFlags_None      = 0_c_int
integer(c_int), parameter :: ImPlot3DQuadFlags_NoLegend  = 1_c_int
integer(c_int), parameter :: ImPlot3DQuadFlags_NoFit     = 2_c_int
integer(c_int), parameter :: ImPlot3DQuadFlags_NoLines   = 1024_c_int
integer(c_int), parameter :: ImPlot3DQuadFlags_NoFill    = 2048_c_int
integer(c_int), parameter :: ImPlot3DQuadFlags_NoMarkers = 4096_c_int
! ImPlot3DScale_ (implot3d:334)
integer(c_int), parameter :: ImPlot3DScale_Linear = 0_c_int
integer(c_int), parameter :: ImPlot3DScale_Log10  = 1_c_int
integer(c_int), parameter :: ImPlot3DScale_SymLog = 2_c_int
! ImPlot3DScatterFlags_ (implot3d:212)
integer(c_int), parameter :: ImPlot3DScatterFlags_None     = 0_c_int
integer(c_int), parameter :: ImPlot3DScatterFlags_NoLegend = 1_c_int
integer(c_int), parameter :: ImPlot3DScatterFlags_NoFit    = 2_c_int
! ImPlot3DStyleVar_ (implot3d:169)
integer(c_int), parameter :: ImPlot3DStyleVar_LineWeight         = 0_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_Marker             = 1_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_MarkerSize         = 2_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_FillAlpha          = 3_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_PlotDefaultSize    = 4_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_PlotMinSize        = 5_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_PlotPadding        = 6_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_LabelPadding       = 7_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_ViewScaleFactor    = 8_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_LegendPadding      = 9_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_LegendInnerPadding = 10_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_LegendSpacing      = 11_c_int
integer(c_int), parameter :: ImPlot3DStyleVar_COUNT              = 12_c_int
! ImPlot3DSurfaceFlags_ (implot3d:249)
integer(c_int), parameter :: ImPlot3DSurfaceFlags_None      = 0_c_int
integer(c_int), parameter :: ImPlot3DSurfaceFlags_NoLegend  = 1_c_int
integer(c_int), parameter :: ImPlot3DSurfaceFlags_NoFit     = 2_c_int
integer(c_int), parameter :: ImPlot3DSurfaceFlags_NoLines   = 1024_c_int
integer(c_int), parameter :: ImPlot3DSurfaceFlags_NoFill    = 2048_c_int
integer(c_int), parameter :: ImPlot3DSurfaceFlags_NoMarkers = 4096_c_int
! ImPlot3DTriangleFlags_ (implot3d:229)
integer(c_int), parameter :: ImPlot3DTriangleFlags_None      = 0_c_int
integer(c_int), parameter :: ImPlot3DTriangleFlags_NoLegend  = 1_c_int
integer(c_int), parameter :: ImPlot3DTriangleFlags_NoFit     = 2_c_int
integer(c_int), parameter :: ImPlot3DTriangleFlags_NoLines   = 1024_c_int
integer(c_int), parameter :: ImPlot3DTriangleFlags_NoFill    = 2048_c_int
integer(c_int), parameter :: ImPlot3DTriangleFlags_NoMarkers = 4096_c_int
endmodule figure_cimplot3d_enums
