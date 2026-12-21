!< figure_plot_items, the plot frame's items: lines, markers, stairs, stems, shaded areas, bars, as ImPlot draws.
module figure_plot_items
!< figure_plot_items, the plot frame's items: lines, markers, stairs, stems, shaded areas, bars, as ImPlot draws.
!<
!< szaghi/figure#15 P11, group (a). The items of FIGURE's plot API drawn into the Fortran plot frame
!< (figure_plot_frame): `pf_line`, `pf_scatter`, `pf_stairs`, `pf_stems`, `pf_shaded`, with an item's style
!< (`pf_spec`, the fields of `ip_spec`), reproduced from implot_items.cpp (ImPlot 1.2 WIP, FIGURE's copy):
!<
!< - `BeginItem`'s staging of the style: the line colour the item's (given, or the colormap's when automatic), the
!<   fill colour the line's unless given, times `FillAlpha`; the markers' outline and fill colours the line's unless
!<   given (the fill times `FillAlpha`); a hovered legend entry doubles the line weight and makes the markers 1.25
!<   times larger; what is drawn (a line: its colour not transparent and its weight > 0; ...). `ImPlotMarker_Auto`
!<   takes the plot's next marker (`NextMarker`) when the item is created; a scatter without a marker gets one;
!< - the getters (`GetterXY` of `IndexerIdx`, `IndexerLin`, `IndexerConst`; `GetterLoop`; `GetterOverrideY`): an
!<   item's arrays read in place at any stride (assumed-shape dummies: no copy), `real32` or `real64` values taken as
!<   double; integer abscissae as FIGURE's API converts them (to the ordinates' kind, then double); uniform abscissae
!<   `x0 + i dx` (i from 0); a constant (a reference line);
!< - the fitters (`Fitter1`, `Fitter2`) through the frame (`pf_item_fit`: `ExtendFitWith`), unless
!<   `ImPlotItemFlags_NoFit`;
!< - the renderers and their primitives, vertex for vertex: `RendererLineStrip` (and `...Skip` for `SkipNaN`, the
!<   loop's getter for `Loop`), `RendererLineSegments1` (`Segments`), `RendererShaded` (the `Shaded` flag, against
!<   y = 0; `PlotShaded`: between two series, or a series and a reference), `RendererStairsPre`/`Post` and their
!<   shaded forms, `RendererLineSegments2` (stems), `RendererMarkersFill`/`Line` and the marker shapes of
!<   `MARKER_FILL_*`/`MARKER_LINE_*`; each primitive culled as `RenderPrimitivesEx` culls it (the plot rectangle);
!<   lines with the anti-aliased line texture (`GetLineRenderProps`), fills with the white pixel. The primitives
!<   (szaghi/figure#16 S2) are written as `RenderPrimitivesEx` writes them: runs reserved in the target draw list's own
!<   buffers (`core_run_reserve`, sized by `core_run_vtx_current` as by `_VtxCurrentIdx`; szaghi/figure#16 D2: no
!<   second copy), each primitive's vertices and 16-bit indices written in place (`PrimLine`, `PrimRectFill`,
!<   `PrimRectLine`, the shaded quad of five vertices, the fans of `RendererMarkersFill`, `RendererCircleFill` and
!<   `PrimPieSliceFill`), the culled ones' room given back (`core_run_unreserve`), a `prim_run` holding the run's
!<   state; a pie slice reserves its fan and its border once
!<   each, as `RenderPieSlice`; error bars and digital signals are `AddLine` and `AddRectFilled`, as ImPlot's;
!< - the per-point getter and transform (szaghi/figure#16 S3): the line strips', segments' and markers' renderers map
!<   their points to pixels a block at a time (`pixel_block`): per block and coordinate, the getter's source and the
!<   axis's scale are chosen once, then one loop does `coordinate`'s and `map_pixel`'s arithmetic, in their order and
!<   precision, with the axis's constants hoisted (a log10 or symlog axis calls `map_pixel` per point);
!< - the clip: the plot rectangle (`PushPlotClipRect`), expanded by the marker size for the markers of stairs and
!<   stems, and of lines and scatters with `NoClip`;
!< - the decimation of long line-like series (figure_decimate, as figure_implot's `series_decimate`: M4 per pixel
!<   column above DECIMATE_THRESHOLD points a column; not with markers, `Segments`, `Loop`): the kept points read
!<   through their indices, in place (`pf_set_decimation` turns it off, as `ip_set_decimation`).
!<
!< Group (b): `pf_bars` (`PlotBarsVEx`/`HEx`: `FitterBarV`/`H`, `RendererBarsFill`/`Line`, a bar at least a pixel
!< wide, no outline when it has the fill's colour; `PrimRectLine`'s eight triangles as four quads), `pf_bar_groups`
!< (`PlotBarGroups`: side by side, or stacked with the negative values below, a hidden item's values skipped; the
!< colormap pushed for the call), `pf_error_bars` (`PlotErrorBarsVEx`/`HEx`: Dear ImGui's `AddLine` and
!< `AddLineH`/`V` whiskers, the style's text colour unless a line colour is given, not culled), `pf_inf_lines`
!< (`PlotInfLines`: segments across the current range, `FitterX`/`FitterY`).
!<
!< Group (c): `pf_pie_chart` (`PlotPieChart`: the slices' fans and borders, two halves for half a turn or more, the
!< labels through a printf format, `Normalize`, `IgnoreHidden`, `Exploding`, `NoSliceBorder`, a colormap pushed;
!< libm's `cos`/`sin` bound from C, IM_PI a float as ImPlot's), `pf_bubbles` (`PlotBubbles`: circles of 10 to 64
!< segments, `cosf`/`sinf`), `pf_digital` (`PlotDigital`, FIGURE's patched copy: the bands stacked, no fit),
!< `pf_text` (`PlotText`: centred, vertical, offset, fitted; not an item).
!<
!< Group (d): `pf_heatmap` (`PlotHeatmap` as `ip_heatmap` calls it: rows along y from ymin, the scale from the data
!< when not given, a constant scale one rectangle, `RendererRectC` cells, labels through a printf format),
!< `pf_histogram` and `pf_histogram2d` (`ip_histogram`/`ip_histogram2d`: the finite values, FIGURE's range and bin
!< rules, then `PlotHistogram` (cumulative, density, outliers; the bars' path) and `PlotHistogram2D` (a heatmap of the
!< counts)); `pf_image` (`PlotImage` as `ip_image` calls it: uv (0, 1)-(1, 0), white, the texture's own filter between
!< figure_core's `core_texture_sampling` callbacks) and `pf_field_image` (`ip_field_image`: figure_plot_field colours
!< the field into a cached texture, bit for bit with native/figure_field.cpp; then the image).
!<
!< Not items: P12's drag tools (figure_plot_tools), tags and annotations (figure_plot_frame's `pf_tag`,
!< `pf_annotation`: `ip_annotation`, FIGURE's `fig_plot_annotation` over ImPlot's `Annotation`).
!<
!< No allocation per item per frame (ADR 0001): views of the arrays, fixed quads; the decimation's index buffer and
!< the integer abscissae's conversion (decimated items only) are grown once and kept.
!<
!< The items' array dummies are ASYNCHRONOUS, as figure_implot's (the Fortran path's calls them with its own): nvfortran
!< otherwise copies an asynchronous actual at the call, and the address a view (and a series' cache) keeps is that of a
!< temporary.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int16_t, c_intptr_t, c_loc
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_plot_spec, only : AUTO_ALPHA, PF_MARKER_NONE, plot_item_spec, plot_cache_builds, plot_cache_hits, &
                              plot_decimated, plot_kept
use figure_drawlist, only : draw_vert, DL_BATCH_VERTICES
use figure_decimate, only : decimate, decimate_axis, decimate_cache, DECIMATE_LINEAR, DECIMATE_LOG10, DECIMATE_SYMLOG, &
                            DECIMATE_THRESHOLD
use figure_texture, only : texture_object, texture_ref

implicit none
private
public :: plot_item_spec, pf_spec
! public, as their copies in other modules are not: the submodule calls them, and gfortran 11 to 15.2 give a private
! procedure of a module a local symbol, which a submodule compiled apart cannot link to (szaghi/figure#19 G5)
public :: finite_value_r32, finite_value_r64
public :: pf_line, pf_scatter, pf_stairs, pf_stems, pf_shaded, pf_set_decimation
public :: pf_cache_next_item, pf_cache_counts, pf_line_device
public :: plot_decimated, plot_kept, plot_cache_builds, plot_cache_hits, pf_last_decimated
public :: pf_bars, pf_bar_groups, pf_error_bars, pf_inf_lines
public :: PF_BARS_HORIZONTAL, PF_ERROR_BARS_HORIZONTAL, PF_INF_LINES_HORIZONTAL
public :: pf_pie_chart, pf_bubbles, pf_digital, pf_text
public :: PF_PIE_NORMALIZE, PF_PIE_IGNORE_HIDDEN, PF_PIE_EXPLODING, PF_PIE_NO_SLICE_BORDER, PF_TEXT_VERT
public :: pf_heatmap, pf_histogram, pf_histogram2d, pf_image, pf_field_image, pf_field_count, pf_field_uploads
public :: PF_HEATMAP_COL_MAJOR, PF_HIST_HORIZONTAL, PF_HIST_CUMULATIVE, PF_HIST_DENSITY, PF_HIST_NO_OUTLIERS
public :: PF_HIST_COL_MAJOR
public :: PF_BIN_SQRT, PF_BIN_STURGES, PF_BIN_RICE, PF_BIN_SCOTT
! ImPlotMarker (implot.h): the same values as FIGURE's ImPlotMarker_*
public :: PF_MARKER_NONE, PF_MARKER_AUTO, PF_MARKER_CIRCLE, PF_MARKER_SQUARE, PF_MARKER_DIAMOND, PF_MARKER_UP
public :: PF_MARKER_DOWN, PF_MARKER_LEFT, PF_MARKER_RIGHT, PF_MARKER_CROSS, PF_MARKER_PLUS, PF_MARKER_ASTERISK
public :: PF_MARKER_VERTICAL, PF_MARKER_HORIZONTAL
! ImPlotItemFlags and the items' own (implot.h): the same values as FIGURE's ImPlot*Flags_*
public :: PF_ITEM_NO_LEGEND, PF_ITEM_NO_FIT, PF_LINE_SEGMENTS, PF_LINE_LOOP, PF_LINE_SKIP_NAN, PF_LINE_NO_CLIP
public :: PF_LINE_SHADED, PF_SCATTER_NO_CLIP, PF_STAIRS_PRE_STEP, PF_STAIRS_SHADED, PF_STEMS_HORIZONTAL

integer(int32), parameter :: PF_MARKER_AUTO = -1_int32      !< ImPlotMarker_Auto.
integer(int32), parameter :: PF_MARKER_CIRCLE = 0_int32     !< ImPlotMarker_Circle.
integer(int32), parameter :: PF_MARKER_SQUARE = 1_int32     !< ImPlotMarker_Square.
integer(int32), parameter :: PF_MARKER_DIAMOND = 2_int32    !< ImPlotMarker_Diamond.
integer(int32), parameter :: PF_MARKER_UP = 3_int32         !< ImPlotMarker_Up.
integer(int32), parameter :: PF_MARKER_DOWN = 4_int32       !< ImPlotMarker_Down.
integer(int32), parameter :: PF_MARKER_LEFT = 5_int32       !< ImPlotMarker_Left.
integer(int32), parameter :: PF_MARKER_RIGHT = 6_int32      !< ImPlotMarker_Right.
integer(int32), parameter :: PF_MARKER_CROSS = 7_int32      !< ImPlotMarker_Cross.
integer(int32), parameter :: PF_MARKER_PLUS = 8_int32       !< ImPlotMarker_Plus.
integer(int32), parameter :: PF_MARKER_ASTERISK = 9_int32   !< ImPlotMarker_Asterisk.
integer(int32), parameter :: PF_MARKER_VERTICAL = 10_int32  !< ImPlotMarker_Vertical.
integer(int32), parameter :: PF_MARKER_HORIZONTAL = 11_int32 !< ImPlotMarker_Horizontal.
integer(int32), parameter :: PF_ITEM_NO_LEGEND = 1_int32    !< ImPlotItemFlags_NoLegend.
integer(int32), parameter :: PF_ITEM_NO_FIT = 2_int32       !< ImPlotItemFlags_NoFit.
integer(int32), parameter :: PF_LINE_SEGMENTS = 1024_int32  !< ImPlotLineFlags_Segments.
integer(int32), parameter :: PF_LINE_LOOP = 2048_int32      !< ImPlotLineFlags_Loop.
integer(int32), parameter :: PF_LINE_SKIP_NAN = 4096_int32  !< ImPlotLineFlags_SkipNaN.
integer(int32), parameter :: PF_LINE_NO_CLIP = 8192_int32   !< ImPlotLineFlags_NoClip.
integer(int32), parameter :: PF_LINE_SHADED = 16384_int32   !< ImPlotLineFlags_Shaded.
integer(int32), parameter :: PF_SCATTER_NO_CLIP = 1024_int32 !< ImPlotScatterFlags_NoClip.
integer(int32), parameter :: PF_STAIRS_PRE_STEP = 1024_int32 !< ImPlotStairsFlags_PreStep.
integer(int32), parameter :: PF_STAIRS_SHADED = 2048_int32  !< ImPlotStairsFlags_Shaded.
integer(int32), parameter :: PF_STEMS_HORIZONTAL = 1024_int32 !< ImPlotStemsFlags_Horizontal.
integer(int32), parameter :: PF_BARS_HORIZONTAL = 1024_int32       !< ImPlotBarsFlags_Horizontal.
integer(int32), parameter :: PF_ERROR_BARS_HORIZONTAL = 1024_int32 !< ImPlotErrorBarsFlags_Horizontal.
integer(int32), parameter :: PF_INF_LINES_HORIZONTAL = 1024_int32  !< ImPlotInfLinesFlags_Horizontal.
integer(int32), parameter :: PF_PIE_NORMALIZE = 1024_int32       !< ImPlotPieChartFlags_Normalize.
integer(int32), parameter :: PF_PIE_IGNORE_HIDDEN = 2048_int32   !< ImPlotPieChartFlags_IgnoreHidden.
integer(int32), parameter :: PF_PIE_EXPLODING = 4096_int32       !< ImPlotPieChartFlags_Exploding.
integer(int32), parameter :: PF_PIE_NO_SLICE_BORDER = 8192_int32 !< ImPlotPieChartFlags_NoSliceBorder.
integer(int32), parameter :: PF_TEXT_VERT = 1024_int32           !< ImPlotTextFlags_Vertical (`pf_text(vertical=)`).
integer(int32), parameter :: PF_HEATMAP_COL_MAJOR = 1024_int32 !< ImPlotHeatmapFlags_ColMajor.
integer(int32), parameter :: PF_HIST_HORIZONTAL = 1024_int32  !< ImPlotHistogramFlags_Horizontal.
integer(int32), parameter :: PF_HIST_CUMULATIVE = 2048_int32  !< ImPlotHistogramFlags_Cumulative.
integer(int32), parameter :: PF_HIST_DENSITY = 4096_int32     !< ImPlotHistogramFlags_Density.
integer(int32), parameter :: PF_HIST_NO_OUTLIERS = 8192_int32 !< ImPlotHistogramFlags_NoOutliers.
integer(int32), parameter :: PF_HIST_COL_MAJOR = 16384_int32  !< ImPlotHistogramFlags_ColMajor (heatmaps' ColMajor).
integer(int32), parameter :: PF_BIN_SQRT = -1_int32           !< ImPlotBin_Sqrt.
integer(int32), parameter :: PF_BIN_STURGES = -2_int32        !< ImPlotBin_Sturges.
integer(int32), parameter :: PF_BIN_RICE = -3_int32           !< ImPlotBin_Rice.
integer(int32), parameter :: PF_BIN_SCOTT = -4_int32          !< ImPlotBin_Scott.
real(real32),   parameter :: SQRT_1_2 = 0.70710678118_real32 !< SQRT_1_2 (implot_items.cpp).
real(real32),   parameter :: SQRT_3_2 = 0.86602540378_real32 !< SQRT_3_2.
! the items' kinds (what decides the decimation and its fill)
! a getter's coordinate source
integer(int32), parameter :: SRC_NONE = 0_int32  !< None.
real(real64),   parameter :: LIN0(2, 2) = 0.0_real64 !< item_series' lin default (a named array: HDFor#3 B8, #21).
integer(int32), parameter :: PIX_BLOCK = 512_int32 !< Points a renderer maps to pixels at once (`pixel_block`).
! the markers' shapes (MARKER_FILL_*, MARKER_LINE_*): x, y pairs


type :: item_style
   !< `ImPlotNextItemData` after `BeginItem`: the style staged for drawing.
   integer(int32) :: col_line = 0_int32       !< Line colour (packed, `GetColorU32`).
   integer(int32) :: col_fill = 0_int32       !< Fill colour.
   integer(int32) :: col_mline = 0_int32      !< Markers' outline colour.
   integer(int32) :: col_mfill = 0_int32      !< Markers' fill colour.
   real(real32)   :: weight = 1.0_real32      !< Line weight [pixels].
   real(real32)   :: marker_size = 4.0_real32 !< Marker size [pixels].
   real(real32)   :: size = 4.0_real32        !< Size: error bars' whiskers [pixels].
   integer(int32) :: marker = PF_MARKER_NONE  !< Marker.
   integer(int32) :: flags = 0_int32          !< Flags.
   logical        :: line = .false.           !< RenderLine.
   logical        :: fill = .false.           !< RenderFill.
   logical        :: mline = .false.          !< RenderMarkerLine.
   logical        :: mfill = .false.          !< RenderMarkerFill.
   logical        :: markers = .false.        !< RenderMarkers.
endtype item_style

type :: item_series
   !< An item's getter (`GetterXY`): x and y each from an array read in place (any stride), uniform abscissae or a
   !< constant; `n` points (`Count`), read through the decimation's kept indices when `kept`.
   integer(int32)                   :: n = 0_int32      !< Points.
   integer(int32)                   :: src(2) = [SRC_NONE, SRC_NONE] !< Sources of x and y.
   logical                          :: via32 = .false.  !< Integer abscissae taken as real32 (single precision data).
   real(real32),            pointer :: a32(:) => null() !< x's real32 array.
   real(real32),            pointer :: b32(:) => null() !< y's real32 array.
   real(real64),            pointer :: a64(:) => null() !< x's real64 array.
   real(real64),            pointer :: b64(:) => null() !< y's real64 array.
   integer(int32),          pointer :: ai32(:) => null() !< x's int32 array.
   integer(int64),          pointer :: ai64(:) => null() !< x's int64 array.
   real(real64)                     :: lin(2, 2) = LIN0       !< (x0, dx) of a uniform coordinate, per coordinate.
   real(real64)                     :: con(2) = [0.0_real64, 0.0_real64] !< A constant coordinate, per coordinate.
   logical                          :: kept = .false.   !< Read through `keep`.
endtype item_series

logical                     :: decimation_on = .true. !< Long series decimated (`pf_set_decimation`).
logical                     :: skip_decimation = .false. !< The item's points already kept (`pf_line_device`).
real(real64),   allocatable, target :: dev64x(:), dev64y(:) !< A device line's points on the host (kept, grown).
real(real32),   allocatable, target :: dev32x(:), dev32y(:) !< ... single precision.
! the caches of decimated series (figure_implot's, szaghi/figure#15 P5): a fixed table, entries reset field by field
type :: series_cache
   !< A series' cache: its data's identity and what `decimate` keeps.
   logical              :: used = .false.          !< Holds a series.
   integer(c_intptr_t)  :: p(3) = 0_c_intptr_t     !< Addresses of x, y, y2.
   integer(int64)       :: n = 0_int64             !< Points.
   integer(int64)       :: stride = 0_int64        !< y's stride [bytes].
   integer(int32)       :: kind = 0_int32          !< Bytes of a value.
   integer(int32)       :: item = 0_int32          !< KIND_*.
   logical              :: uniform = .false.       !< Abscissae x0 + (i - 1) dx.
   real(real64)         :: x0 = 0.0_real64         !< ... x0.
   real(real64)         :: dx = 0.0_real64         !< ... dx.
   real(real64)         :: last_time = 0.0_real64  !< Time of its last use [s].
   type(decimate_cache) :: dc                      !< What `decimate` keeps.
endtype series_cache
integer(int32), parameter   :: CACHE_SLOTS = 32_int32   !< Caches at most.
type(series_cache)          :: caches(CACHE_SLOTS)      !< The caches.
logical                     :: next_cached = .false.    !< The next line-like item uses its cache.
logical                     :: next_changed = .false.   !< ... its data changed.
logical                     :: pf_last_decimated = .false. !< The last line-like item was decimated (set by its
                                                           !< decimation; figure_implot clears it before an item: the
                                                           !< stride `test_plot_stride` reports).
integer(int64), allocatable :: keep(:)                !< The decimation's kept indices.
real(real32),   allocatable :: conv32(:)              !< Integer abscissae converted (decimated items).
real(real64),   allocatable :: conv64(:)              !< ...
real(real64)                :: uv_white(2) = 0.0_real64 !< The white pixel's texture coordinates (this item's).
type :: prim_run
   !< A renderer's run of primitives as `RenderPrimitivesEx` reserves it: the room per primitive, the culled ones whose
   !< room is still reserved, and the write cursor in the target's buffers (`core_run_reserve`: written in place,
   !< szaghi/figure#16 D2).
   type(draw_vert),    pointer, contiguous :: vb(:) => null() !< The target's vertices (`core_run_reserve`).
   integer(c_int16_t), pointer, contiguous :: ib(:) => null() !< ... its 16-bit indices (stored as IDX16_SIGN says).
   integer(int32)           :: vtx = 0_int32 !< Vertices a primitive (`VtxConsumed`).
   integer(int32)           :: idx = 0_int32 !< Indices a primitive (`IdxConsumed`).
   integer(int32)           :: culled = 0_int32 !< Primitives culled, their room reserved (`prims_culled`).
   integer(int32)           :: iv = 0_int32  !< Next vertex's place in `vb`.
   integer(int32)           :: ii = 0_int32  !< Next index's place in `ib`.
   integer(int32)           :: b = 0_int32   !< Next vertex's index in the draw command (`_VtxCurrentIdx`), 0 to 65535.
endtype prim_run
type :: point_reader
   !< A getter's points read a block at a time (`read_point`): the last block's values, as `point` gives them.
   integer(int32) :: i0 = 0_int32       !< The block's first point (0: none read).
   integer(int32) :: n = 0_int32        !< Its points.
   real(real64)   :: x(PIX_BLOCK)       !< Their x.
   real(real64)   :: y(PIX_BLOCK)       !< Their y.
endtype point_reader
type :: pixel_reader
   !< A getter's pixels mapped a block at a time (`read_pixel`): the last block's, as `pixel` gives them.
   integer(int32) :: i0 = 0_int32       !< The block's first point (0: none read).
   integer(int32) :: n = 0_int32        !< Its points.
   real(real32)   :: x(PIX_BLOCK)       !< Their pixels' x.
   real(real32)   :: y(PIX_BLOCK)       !< Their pixels' y.
endtype pixel_reader
real(real32), allocatable :: cell_x(:, :), cell_y(:, :) !< A heatmap's cells' edges in pixels, per column and row
                                                          !< (left, right; top, bottom: kept, grown).
real(real64), allocatable, target :: stack_tmp(:)     !< Stacked bar groups' neg, pos, curr_min, curr_max (TempDouble1).
real(real64), allocatable, target :: hist_a(:), hist_b(:) !< Histograms' centres and counts (TempDouble1/2), 2-D counts.
real(real64), allocatable         :: finite_x(:), finite_y(:) !< The finite values of a histogram (kept, grown).

interface pf_line
   !< Line through the points (x(i), y(i)), through y(i) at uniformly spaced x (a vector or a matrix's row): `ip_line`.
   module procedure line_r32, line_r64, line_values_r32, line_values_r64, line_row_r32, line_row_r64
   module procedure line_i32_r32, line_i64_r32, line_i32_r64, line_i64_r64
endinterface pf_line

interface pf_scatter
   !< Markers at the points (x(i), y(i)): `ip_scatter`.
   module procedure scatter_r32, scatter_r64, scatter_i32_r32, scatter_i64_r32, scatter_i32_r64, scatter_i64_r64
endinterface pf_scatter

interface pf_stairs
   !< A staircase through the points (x(i), y(i)): `ip_stairs`.
   module procedure stairs_r32, stairs_r64, stairs_i32_r32, stairs_i64_r32, stairs_i32_r64, stairs_i64_r64
endinterface pf_stairs

interface pf_stems
   !< Stems from y = ref to the points (x(i), y(i)), each with a marker: `ip_stems`.
   module procedure stems_r32, stems_r64, stems_i32_r32, stems_i64_r32, stems_i32_r64, stems_i64_r64
endinterface pf_stems

interface pf_shaded
   !< The area between two curves y1(x), y2(x), or a curve y(x) and the line y = yref: `ip_shaded`.
   module procedure shaded_r32, shaded_r64, shaded_ref_r32, shaded_ref_r64
   module procedure shaded_i32_r32, shaded_i64_r32, shaded_i32_r64, shaded_i64_r64
   module procedure shaded_ref_i32_r32, shaded_ref_i64_r32, shaded_ref_i32_r64, shaded_ref_i64_r64
endinterface pf_shaded

interface pf_bars
   !< Bars of height y(i) centred at x(i), `bar_size` wide: `ip_bars` (`PF_BARS_HORIZONTAL` in the spec: along y).
   module procedure bars_r32, bars_r64, bars_i32_r32, bars_i64_r32, bars_i32_r64, bars_i64_r64
endinterface pf_bars

interface pf_bar_groups
   !< Items in groups of bars, `values(g, i)` item i in group g: `ip_bar_groups`.
   module procedure bar_groups_r32, bar_groups_r64
endinterface pf_bar_groups

interface pf_error_bars
   !< Error bars at (x(i), y(i)): `ip_error_bars`.
   module procedure error_bars_r32, error_bars_r64, error_bars_i32_r32, error_bars_i64_r32, error_bars_i32_r64, &
                    error_bars_i64_r64
endinterface pf_error_bars

interface pf_inf_lines
   !< Lines across the whole plot at x = values(i) (y with `horizontal`): `ip_inf_lines`.
   module procedure inf_lines_r32, inf_lines_r64, inf_lines_i32, inf_lines_i64
endinterface pf_inf_lines

interface
   pure function c_cos(x) result(r) bind(C, name='cos')
   !< C's `cos`.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Angle.
   real(c_double)        :: r !< Cosine.
   endfunction c_cos

   pure function c_sin(x) result(r) bind(C, name='sin')
   !< C's `sin`.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Angle.
   real(c_double)        :: r !< Sine.
   endfunction c_sin

   pure function c_cosf(x) result(r) bind(C, name='cosf')
   !< C's `cosf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Angle.
   real(c_float)        :: r !< Cosine.
   endfunction c_cosf

   pure function c_sinf(x) result(r) bind(C, name='sinf')
   !< C's `sinf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Angle.
   real(c_float)        :: r !< Sine.
   endfunction c_sinf
endinterface

interface pf_pie_chart
   !< A pie chart, one slice per value, its label in the legend: `ip_pie_chart`.
   module procedure pie_chart_r32, pie_chart_r64
endinterface pf_pie_chart

interface pf_bubbles
   !< Circles at (x(i), y(i)) of radius radii(i) in plot units: `ip_bubbles`.
   module procedure bubbles_r32, bubbles_r64
endinterface pf_bubbles

interface pf_heatmap
   !< The field f(i, j) as coloured cells over [xmin, xmax] x [ymin, ymax]: `ip_heatmap`.
   module procedure heatmap_r32, heatmap_r64
endinterface pf_heatmap

interface pf_histogram
   !< A histogram of values: `ip_histogram`.
   module procedure histogram_r32, histogram_r64
endinterface pf_histogram

interface pf_histogram2d
   !< A 2-D histogram of points: `ip_histogram2d`.
   module procedure histogram2d_r32, histogram2d_r64
endinterface pf_histogram2d

interface pf_field_image
   !< A field through a colormap, kept as a texture: `ip_field_image`.
   module procedure field_image_r32, field_image_r64
endinterface pf_field_image

interface pf_line_device
   !< A line of two contiguous arrays on a device, decimated there: `ip_line_device`.
   module procedure pf_line_device_r32, pf_line_device_r64
endinterface pf_line_device

interface pf_digital
   !< A digital signal in a band at the bottom of the plot: `ip_digital`.
   module procedure digital_r32, digital_r64
endinterface pf_digital

interface finite_value
   !< Whether a value is finite (figure_finite.inc).
   module procedure finite_value_r32, finite_value_r64
endinterface finite_value

interface
   module function pf_spec(line_color, line_weight, fill_color, fill_alpha, marker, marker_size, marker_line_color, &
                    marker_fill_color, size, flags) result(spec)
   !< An item's style (`ip_spec`): ImPlot's defaults, the given properties overridden; colours RGBA in [0, 1] (four
   !< components), an absent colour automatic.
   real(real64),   intent(in), optional :: line_color(4)        !< Line colour.
   real(real64),   intent(in), optional :: line_weight          !< Line weight [pixels] (lines, markers' outlines).
   real(real64),   intent(in), optional :: fill_color(4)        !< Fill colour (shaded areas).
   real(real64),   intent(in), optional :: fill_alpha           !< Alpha multiplier of the fills.
   integer(int32), intent(in), optional :: marker               !< Marker (`PF_MARKER_*`, `ImPlotMarker_*`).
   real(real64),   intent(in), optional :: marker_size          !< Marker radius [pixels].
   real(real64),   intent(in), optional :: marker_line_color(4) !< Markers' outline colour.
   real(real64),   intent(in), optional :: marker_fill_color(4) !< Markers' fill colour.
   real(real64),   intent(in), optional :: size                 !< Error bars' whiskers, digital bars [pixels].
   integer(int32), intent(in), optional :: flags                !< Item flags (`PF_ITEM_*`, the item's own).
   type(plot_item_spec)                 :: spec                 !< Style.
   endfunction pf_spec

   module subroutine pf_set_decimation(enabled)
   !< Decimate long line-like series (default) or draw every point (`ip_set_decimation`).
   logical, intent(in) :: enabled !< Decimate.
   endsubroutine pf_set_decimation

   module subroutine line_r64(label, x, y, spec)
   !< Line through the points (x(i), y(i)), double precision, read in place.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real64),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine line_r64

   module subroutine line_r32(label, x, y, spec)
   !< Line through the points (x(i), y(i)), single precision, read in place.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real32),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine line_r32

   module subroutine line_i32_r64(label, x, y, spec)
   !< Line through the points (x(i), y(i)), double precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine line_i32_r64

   module subroutine line_i64_r64(label, x, y, spec)
   !< Line through the points (x(i), y(i)), double precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine line_i64_r64

   module subroutine line_i32_r32(label, x, y, spec)
   !< Line through the points (x(i), y(i)), single precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine line_i32_r32

   module subroutine line_i64_r32(label, x, y, spec)
   !< Line through the points (x(i), y(i)), single precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine line_i64_r32

   module subroutine line_values_r64(label, y, xscale, xstart, spec)
   !< Line through y(i) at x = xstart + (i - 1) xscale, double precision, read in place.
   character(len=*),     intent(in)           :: label  !< Legend label.
   real(real64),         intent(in), target, asynchronous :: y(:)   !< Ordinates.
   real(real64),         intent(in), optional :: xscale !< Spacing of the abscissae (default 1).
   real(real64),         intent(in), optional :: xstart !< First abscissa (default 0).
   type(plot_item_spec), intent(in), optional :: spec   !< Style.
   endsubroutine line_values_r64

   module subroutine line_values_r32(label, y, xscale, xstart, spec)
   !< Line through y(i) at x = xstart + (i - 1) xscale, single precision, read in place.
   character(len=*),     intent(in)           :: label  !< Legend label.
   real(real32),         intent(in), target, asynchronous :: y(:)   !< Ordinates.
   real(real64),         intent(in), optional :: xscale !< Spacing of the abscissae (default 1).
   real(real64),         intent(in), optional :: xstart !< First abscissa (default 0).
   type(plot_item_spec), intent(in), optional :: spec   !< Style.
   endsubroutine line_values_r32

   module subroutine line_row_r64(label, y, row, xscale, xstart, spec)
   !< Line through the row `row` of `y`, y(row, j) at x = xstart + (j - 1) xscale, read in place, double precision.
   character(len=*),     intent(in)                   :: label  !< Legend label.
   real(real64),         intent(in), target           :: y(:,:) !< Matrix.
   integer(int32),       intent(in)                   :: row    !< Row, in 1..size(y, 1).
   real(real64),         intent(in), optional         :: xscale !< Spacing of the abscissae (default 1).
   real(real64),         intent(in), optional         :: xstart !< First abscissa (default 0).
   type(plot_item_spec), intent(in), optional         :: spec   !< Style.
   endsubroutine line_row_r64

   module subroutine line_row_r32(label, y, row, xscale, xstart, spec)
   !< Line through the row `row` of `y`, y(row, j) at x = xstart + (j - 1) xscale, read in place, single precision.
   character(len=*),     intent(in)                   :: label  !< Legend label.
   real(real32),         intent(in), target           :: y(:,:) !< Matrix.
   integer(int32),       intent(in)                   :: row    !< Row, in 1..size(y, 1).
   real(real64),         intent(in), optional         :: xscale !< Spacing of the abscissae (default 1).
   real(real64),         intent(in), optional         :: xstart !< First abscissa (default 0).
   type(plot_item_spec), intent(in), optional         :: spec   !< Style.
   endsubroutine line_row_r32

   module subroutine scatter_r64(label, x, y, spec)
   !< Markers at the points (x(i), y(i)), double precision, read in place.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real64),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine scatter_r64

   module subroutine scatter_r32(label, x, y, spec)
   !< Markers at the points (x(i), y(i)), single precision, read in place.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real32),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine scatter_r32

   module subroutine scatter_i32_r64(label, x, y, spec)
   !< Markers at the points (x(i), y(i)), double precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine scatter_i32_r64

   module subroutine scatter_i64_r64(label, x, y, spec)
   !< Markers at the points (x(i), y(i)), double precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine scatter_i64_r64

   module subroutine scatter_i32_r32(label, x, y, spec)
   !< Markers at the points (x(i), y(i)), single precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine scatter_i32_r32

   module subroutine scatter_i64_r32(label, x, y, spec)
   !< Markers at the points (x(i), y(i)), single precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine scatter_i64_r32

   module subroutine stairs_r64(label, x, y, spec)
   !< A staircase through the points (x(i), y(i)), double precision, read in place.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real64),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stairs_r64

   module subroutine stairs_r32(label, x, y, spec)
   !< A staircase through the points (x(i), y(i)), single precision, read in place.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real32),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stairs_r32

   module subroutine stairs_i32_r64(label, x, y, spec)
   !< A staircase through the points (x(i), y(i)), double precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stairs_i32_r64

   module subroutine stairs_i64_r64(label, x, y, spec)
   !< A staircase through the points (x(i), y(i)), double precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stairs_i64_r64

   module subroutine stairs_i32_r32(label, x, y, spec)
   !< A staircase through the points (x(i), y(i)), single precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stairs_i32_r32

   module subroutine stairs_i64_r32(label, x, y, spec)
   !< A staircase through the points (x(i), y(i)), single precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stairs_i64_r32

   module subroutine stems_r64(label, x, y, ref, spec)
   !< Stems from y = ref (x = ref with `PF_STEMS_HORIZONTAL`) to the points (x(i), y(i)), double precision.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real64),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),         intent(in), optional :: ref   !< Base of the stems (default 0).
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stems_r64

   module subroutine stems_r32(label, x, y, ref, spec)
   !< Stems from y = ref to the points (x(i), y(i)), single precision.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real32),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),         intent(in), optional :: ref   !< Base of the stems (default 0).
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stems_r32

   module subroutine stems_i32_r64(label, x, y, ref, spec)
   !< Stems from y = ref to the points (x(i), y(i)), double precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),         intent(in), optional :: ref   !< Base of the stems (default 0).
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stems_i32_r64

   module subroutine stems_i64_r64(label, x, y, ref, spec)
   !< Stems from y = ref to the points (x(i), y(i)), double precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),         intent(in), optional :: ref   !< Base of the stems (default 0).
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stems_i64_r64

   module subroutine stems_i32_r32(label, x, y, ref, spec)
   !< Stems from y = ref to the points (x(i), y(i)), single precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),         intent(in), optional :: ref   !< Base of the stems (default 0).
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stems_i32_r32

   module subroutine stems_i64_r32(label, x, y, ref, spec)
   !< Stems from y = ref to the points (x(i), y(i)), single precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),         intent(in), optional :: ref   !< Base of the stems (default 0).
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine stems_i64_r32

   module subroutine shaded_r64(label, x, y1, y2, spec)
   !< The area between y1(x) and y2(x), double precision, read in place.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real64),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y1(:) !< First curve.
   real(real64),         intent(in), target, asynchronous :: y2(:) !< Second curve.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_r64

   module subroutine shaded_r32(label, x, y1, y2, spec)
   !< The area between y1(x) and y2(x), single precision, read in place.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real32),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y1(:) !< First curve.
   real(real32),         intent(in), target, asynchronous :: y2(:) !< Second curve.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_r32

   module subroutine shaded_i32_r64(label, x, y1, y2, spec)
   !< The area between y1(x) and y2(x), double precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y1(:) !< First curve.
   real(real64),         intent(in), target, asynchronous :: y2(:) !< Second curve.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_i32_r64

   module subroutine shaded_i64_r64(label, x, y1, y2, spec)
   !< The area between y1(x) and y2(x), double precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y1(:) !< First curve.
   real(real64),         intent(in), target, asynchronous :: y2(:) !< Second curve.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_i64_r64

   module subroutine shaded_i32_r32(label, x, y1, y2, spec)
   !< The area between y1(x) and y2(x), single precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y1(:) !< First curve.
   real(real32),         intent(in), target, asynchronous :: y2(:) !< Second curve.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_i32_r32

   module subroutine shaded_i64_r32(label, x, y1, y2, spec)
   !< The area between y1(x) and y2(x), single precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y1(:) !< First curve.
   real(real32),         intent(in), target, asynchronous :: y2(:) !< Second curve.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_i64_r32

   module subroutine shaded_ref_r64(label, x, y, yref, spec)
   !< The area between y(x) and the line y = yref (-inf, +inf: the plot's bottom, top), double precision.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real64),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Curve.
   real(real64),         intent(in)           :: yref  !< Reference line.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_ref_r64

   module subroutine shaded_ref_r32(label, x, y, yref, spec)
   !< The area between y(x) and the line y = yref, single precision.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real32),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Curve.
   real(real64),         intent(in)           :: yref  !< Reference line.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_ref_r32

   module subroutine shaded_ref_i32_r64(label, x, y, yref, spec)
   !< The area between y(x) and the line y = yref, double precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Curve.
   real(real64),         intent(in)           :: yref  !< Reference line.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_ref_i32_r64

   module subroutine shaded_ref_i64_r64(label, x, y, yref, spec)
   !< The area between y(x) and the line y = yref, double precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Curve.
   real(real64),         intent(in)           :: yref  !< Reference line.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_ref_i64_r64

   module subroutine shaded_ref_i32_r32(label, x, y, yref, spec)
   !< The area between y(x) and the line y = yref, single precision, abscissae `int32`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int32),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Curve.
   real(real64),         intent(in)           :: yref  !< Reference line.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_ref_i32_r32

   module subroutine shaded_ref_i64_r32(label, x, y, yref, spec)
   !< The area between y(x) and the line y = yref, single precision, abscissae `int64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   integer(int64),       intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Curve.
   real(real64),         intent(in)           :: yref  !< Reference line.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   endsubroutine shaded_ref_i64_r32

   module subroutine bars_r32(label, x, y, bar_size, spec)
   !< Bars of height y(i) centred at x(i), `bar_size` wide, single precision, read in place.
   character(len=*),     intent(in)           :: label    !< Legend label.
   real(real32)        , intent(in), target, asynchronous :: x(:)     !< Bar positions.
   real(real32)        , intent(in), target, asynchronous :: y(:)     !< Bar heights.
   real(real64),         intent(in)           :: bar_size !< Bar width [x units].
   type(plot_item_spec), intent(in), optional :: spec     !< Style.
   endsubroutine bars_r32

   module subroutine bars_r64(label, x, y, bar_size, spec)
   !< Bars of height y(i) centred at x(i), `bar_size` wide, double precision, read in place.
   character(len=*),     intent(in)           :: label    !< Legend label.
   real(real64)        , intent(in), target, asynchronous :: x(:)     !< Bar positions.
   real(real64)        , intent(in), target, asynchronous :: y(:)     !< Bar heights.
   real(real64),         intent(in)           :: bar_size !< Bar width [x units].
   type(plot_item_spec), intent(in), optional :: spec     !< Style.
   endsubroutine bars_r64

   module subroutine bars_i32_r32(label, x, y, bar_size, spec)
   !< Bars of height y(i) centred at x(i), `bar_size` wide, single precision, abscissae `int32`, read in place.
   character(len=*),     intent(in)           :: label    !< Legend label.
   integer(int32)      , intent(in), target, asynchronous :: x(:)     !< Bar positions.
   real(real32)        , intent(in), target, asynchronous :: y(:)     !< Bar heights.
   real(real64),         intent(in)           :: bar_size !< Bar width [x units].
   type(plot_item_spec), intent(in), optional :: spec     !< Style.
   endsubroutine bars_i32_r32

   module subroutine bars_i64_r32(label, x, y, bar_size, spec)
   !< Bars of height y(i) centred at x(i), `bar_size` wide, single precision, abscissae `int64`, read in place.
   character(len=*),     intent(in)           :: label    !< Legend label.
   integer(int64)      , intent(in), target, asynchronous :: x(:)     !< Bar positions.
   real(real32)        , intent(in), target, asynchronous :: y(:)     !< Bar heights.
   real(real64),         intent(in)           :: bar_size !< Bar width [x units].
   type(plot_item_spec), intent(in), optional :: spec     !< Style.
   endsubroutine bars_i64_r32

   module subroutine bars_i32_r64(label, x, y, bar_size, spec)
   !< Bars of height y(i) centred at x(i), `bar_size` wide, double precision, abscissae `int32`, read in place.
   character(len=*),     intent(in)           :: label    !< Legend label.
   integer(int32)      , intent(in), target, asynchronous :: x(:)     !< Bar positions.
   real(real64)        , intent(in), target, asynchronous :: y(:)     !< Bar heights.
   real(real64),         intent(in)           :: bar_size !< Bar width [x units].
   type(plot_item_spec), intent(in), optional :: spec     !< Style.
   endsubroutine bars_i32_r64

   module subroutine bars_i64_r64(label, x, y, bar_size, spec)
   !< Bars of height y(i) centred at x(i), `bar_size` wide, double precision, abscissae `int64`, read in place.
   character(len=*),     intent(in)           :: label    !< Legend label.
   integer(int64)      , intent(in), target, asynchronous :: x(:)     !< Bar positions.
   real(real64)        , intent(in), target, asynchronous :: y(:)     !< Bar heights.
   real(real64),         intent(in)           :: bar_size !< Bar width [x units].
   type(plot_item_spec), intent(in), optional :: spec     !< Style.
   endsubroutine bars_i64_r64

   module subroutine error_bars_r32(label, x, y, err, err_high, spec, horizontal)
   !< Error bars at (x(i), y(i)) from y(i) - err(i) to y(i) + err(i) (+ err_high(i)), along x with `horizontal`,
   !< single precision, read in place.
   character(len=*),     intent(in)                   :: label       !< Legend label.
   real(real32)        , intent(in), target, asynchronous :: x(:)        !< Abscissae.
   real(real32)        , intent(in), target, asynchronous :: y(:)        !< Ordinates.
   real(real32)        , intent(in), target, asynchronous :: err(:)      !< Error below (and above).
   real(real32)        , intent(in), target, optional, asynchronous :: err_high(:) !< Error above.
   type(plot_item_spec), intent(in), optional         :: spec        !< Style.
   logical,              intent(in), optional         :: horizontal  !< Bars along x.
   endsubroutine error_bars_r32

   module subroutine error_bars_r64(label, x, y, err, err_high, spec, horizontal)
   !< Error bars at (x(i), y(i)) from y(i) - err(i) to y(i) + err(i) (+ err_high(i)), along x with `horizontal`,
   !< double precision, read in place.
   character(len=*),     intent(in)                   :: label       !< Legend label.
   real(real64)        , intent(in), target, asynchronous :: x(:)        !< Abscissae.
   real(real64)        , intent(in), target, asynchronous :: y(:)        !< Ordinates.
   real(real64)        , intent(in), target, asynchronous :: err(:)      !< Error below (and above).
   real(real64)        , intent(in), target, optional, asynchronous :: err_high(:) !< Error above.
   type(plot_item_spec), intent(in), optional         :: spec        !< Style.
   logical,              intent(in), optional         :: horizontal  !< Bars along x.
   endsubroutine error_bars_r64

   module subroutine error_bars_i32_r32(label, x, y, err, err_high, spec, horizontal)
   !< Error bars at (x(i), y(i)) from y(i) - err(i) to y(i) + err(i) (+ err_high(i)), along x with `horizontal`,
   !< single precision, abscissae `int32`, read in place.
   character(len=*),     intent(in)                   :: label       !< Legend label.
   integer(int32)      , intent(in), target, asynchronous :: x(:)        !< Abscissae.
   real(real32)        , intent(in), target, asynchronous :: y(:)        !< Ordinates.
   real(real32)        , intent(in), target, asynchronous :: err(:)      !< Error below (and above).
   real(real32)        , intent(in), target, optional, asynchronous :: err_high(:) !< Error above.
   type(plot_item_spec), intent(in), optional         :: spec        !< Style.
   logical,              intent(in), optional         :: horizontal  !< Bars along x.
   endsubroutine error_bars_i32_r32

   module subroutine error_bars_i64_r32(label, x, y, err, err_high, spec, horizontal)
   !< Error bars at (x(i), y(i)) from y(i) - err(i) to y(i) + err(i) (+ err_high(i)), along x with `horizontal`,
   !< single precision, abscissae `int64`, read in place.
   character(len=*),     intent(in)                   :: label       !< Legend label.
   integer(int64)      , intent(in), target, asynchronous :: x(:)        !< Abscissae.
   real(real32)        , intent(in), target, asynchronous :: y(:)        !< Ordinates.
   real(real32)        , intent(in), target, asynchronous :: err(:)      !< Error below (and above).
   real(real32)        , intent(in), target, optional, asynchronous :: err_high(:) !< Error above.
   type(plot_item_spec), intent(in), optional         :: spec        !< Style.
   logical,              intent(in), optional         :: horizontal  !< Bars along x.
   endsubroutine error_bars_i64_r32

   module subroutine error_bars_i32_r64(label, x, y, err, err_high, spec, horizontal)
   !< Error bars at (x(i), y(i)) from y(i) - err(i) to y(i) + err(i) (+ err_high(i)), along x with `horizontal`,
   !< double precision, abscissae `int32`, read in place.
   character(len=*),     intent(in)                   :: label       !< Legend label.
   integer(int32)      , intent(in), target, asynchronous :: x(:)        !< Abscissae.
   real(real64)        , intent(in), target, asynchronous :: y(:)        !< Ordinates.
   real(real64)        , intent(in), target, asynchronous :: err(:)      !< Error below (and above).
   real(real64)        , intent(in), target, optional, asynchronous :: err_high(:) !< Error above.
   type(plot_item_spec), intent(in), optional         :: spec        !< Style.
   logical,              intent(in), optional         :: horizontal  !< Bars along x.
   endsubroutine error_bars_i32_r64

   module subroutine error_bars_i64_r64(label, x, y, err, err_high, spec, horizontal)
   !< Error bars at (x(i), y(i)) from y(i) - err(i) to y(i) + err(i) (+ err_high(i)), along x with `horizontal`,
   !< double precision, abscissae `int64`, read in place.
   character(len=*),     intent(in)                   :: label       !< Legend label.
   integer(int64)      , intent(in), target, asynchronous :: x(:)        !< Abscissae.
   real(real64)        , intent(in), target, asynchronous :: y(:)        !< Ordinates.
   real(real64)        , intent(in), target, asynchronous :: err(:)      !< Error below (and above).
   real(real64)        , intent(in), target, optional, asynchronous :: err_high(:) !< Error above.
   type(plot_item_spec), intent(in), optional         :: spec        !< Style.
   logical,              intent(in), optional         :: horizontal  !< Bars along x.
   endsubroutine error_bars_i64_r64

   module subroutine inf_lines_r32(label, values, horizontal, spec)
   !< Lines across the whole plot at x = values(i) (y with `horizontal`), `r32` positions, read in place.
   character(len=*),     intent(in)           :: label      !< Legend label.
   real(real32)        , intent(in), target, asynchronous :: values(:)  !< Positions.
   logical,              intent(in), optional :: horizontal !< Horizontal lines.
   type(plot_item_spec), intent(in), optional :: spec       !< Style.
   endsubroutine inf_lines_r32

   module subroutine inf_lines_r64(label, values, horizontal, spec)
   !< Lines across the whole plot at x = values(i) (y with `horizontal`), `r64` positions, read in place.
   character(len=*),     intent(in)           :: label      !< Legend label.
   real(real64)        , intent(in), target, asynchronous :: values(:)  !< Positions.
   logical,              intent(in), optional :: horizontal !< Horizontal lines.
   type(plot_item_spec), intent(in), optional :: spec       !< Style.
   endsubroutine inf_lines_r64

   module subroutine inf_lines_i32(label, values, horizontal, spec)
   !< Lines across the whole plot at x = values(i) (y with `horizontal`), `i32` positions, read in place.
   character(len=*),     intent(in)           :: label      !< Legend label.
   integer(int32)      , intent(in), target, asynchronous :: values(:)  !< Positions.
   logical,              intent(in), optional :: horizontal !< Horizontal lines.
   type(plot_item_spec), intent(in), optional :: spec       !< Style.
   endsubroutine inf_lines_i32

   module subroutine inf_lines_i64(label, values, horizontal, spec)
   !< Lines across the whole plot at x = values(i) (y with `horizontal`), `i64` positions, read in place.
   character(len=*),     intent(in)           :: label      !< Legend label.
   integer(int64)      , intent(in), target, asynchronous :: values(:)  !< Positions.
   logical,              intent(in), optional :: horizontal !< Horizontal lines.
   type(plot_item_spec), intent(in), optional :: spec       !< Style.
   endsubroutine inf_lines_i64

   module subroutine bar_groups_r32(labels, values, group_size, shift, horizontal, stacked, colormap, spec)
   !< Items in groups of bars (`PlotBarGroups`), `values(g, i)` item i in group g, group g at g - 1 (+ `shift`), the
   !< items side by side in `group_size` (default 0.67) or stacked; along y with `horizontal`; the items' colours from
   !< `colormap` (pushed for the call), `r32`.
   character(len=*),     intent(in)                   :: labels(:)    !< One per item (trailing blanks dropped).
   real(real32)        , intent(in), target, contiguous :: values(:, :) !< values(group, item).
   real(real64),         intent(in), optional         :: group_size   !< A group's width (default 0.67).
   real(real64),         intent(in), optional         :: shift        !< Shift of every group (default 0).
   logical,              intent(in), optional         :: horizontal   !< Along y.
   logical,              intent(in), optional         :: stacked      !< Stacked.
   integer(int32),       intent(in), optional         :: colormap     !< The items' colours.
   type(plot_item_spec), intent(in), optional         :: spec         !< Style.
   endsubroutine bar_groups_r32

   module subroutine bar_groups_r64(labels, values, group_size, shift, horizontal, stacked, colormap, spec)
   !< Items in groups of bars (`PlotBarGroups`), `values(g, i)` item i in group g, group g at g - 1 (+ `shift`), the
   !< items side by side in `group_size` (default 0.67) or stacked; along y with `horizontal`; the items' colours from
   !< `colormap` (pushed for the call), `r64`.
   character(len=*),     intent(in)                   :: labels(:)    !< One per item (trailing blanks dropped).
   real(real64)        , intent(in), target, contiguous :: values(:, :) !< values(group, item).
   real(real64),         intent(in), optional         :: group_size   !< A group's width (default 0.67).
   real(real64),         intent(in), optional         :: shift        !< Shift of every group (default 0).
   logical,              intent(in), optional         :: horizontal   !< Along y.
   logical,              intent(in), optional         :: stacked      !< Stacked.
   integer(int32),       intent(in), optional         :: colormap     !< The items' colours.
   type(plot_item_spec), intent(in), optional         :: spec         !< Style.
   endsubroutine bar_groups_r64

   module subroutine pie_chart_r64(labels, values, x, y, radius, label_format, angle0, normalize, colormap, spec)
   !< A pie chart (`PlotPieChart`), double precision: `ip_pie_chart`.
   character(len=*),     intent(in)           :: labels(:)    !< One label per slice (trailing blanks dropped).
   real(real64),         intent(in), target, asynchronous :: values(:)    !< Slice values.
   real(real64),         intent(in)           :: x, y         !< Centre [plot units].
   real(real64),         intent(in)           :: radius       !< Radius [plot units].
   character(len=*),     intent(in), optional :: label_format !< printf format of a value (default '%.1f'; '': none).
   real(real64),         intent(in), optional :: angle0       !< The first slice's start [degrees] (default 90).
   logical,              intent(in), optional :: normalize    !< Always a full circle.
   integer(int32),       intent(in), optional :: colormap     !< The slices' colours.
   type(plot_item_spec), intent(in), optional :: spec         !< Style (its flags).
   endsubroutine pie_chart_r64

   module subroutine pie_chart_r32(labels, values, x, y, radius, label_format, angle0, normalize, colormap, spec)
   !< A pie chart (`PlotPieChart`), single precision values: `ip_pie_chart`.
   character(len=*),     intent(in)           :: labels(:)    !< One label per slice (trailing blanks dropped).
   real(real32),         intent(in), target, asynchronous :: values(:)    !< Slice values.
   real(real64),         intent(in)           :: x, y         !< Centre [plot units].
   real(real64),         intent(in)           :: radius       !< Radius [plot units].
   character(len=*),     intent(in), optional :: label_format !< printf format of a value (default '%.1f'; '': none).
   real(real64),         intent(in), optional :: angle0       !< The first slice's start [degrees] (default 90).
   logical,              intent(in), optional :: normalize    !< Always a full circle.
   integer(int32),       intent(in), optional :: colormap     !< The slices' colours.
   type(plot_item_spec), intent(in), optional :: spec         !< Style (its flags).
   endsubroutine pie_chart_r32

   module subroutine bubbles_r64(label, x, y, radii, spec)
   !< Circles at (x(i), y(i)) of radius radii(i) [plot units] (`PlotBubbles`), double precision, read in place.
   character(len=*),     intent(in)           :: label    !< Legend label.
   real(real64),         intent(in), target, asynchronous :: x(:)     !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)     !< Ordinates.
   real(real64),         intent(in), target, asynchronous :: radii(:) !< Radii.
   type(plot_item_spec), intent(in), optional :: spec     !< Style.
   endsubroutine bubbles_r64

   module subroutine bubbles_r32(label, x, y, radii, spec)
   !< Circles at (x(i), y(i)) of radius radii(i) [plot units] (`PlotBubbles`), single precision, read in place.
   character(len=*),     intent(in)           :: label    !< Legend label.
   real(real32),         intent(in), target, asynchronous :: x(:)     !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)     !< Ordinates.
   real(real32),         intent(in), target, asynchronous :: radii(:) !< Radii.
   type(plot_item_spec), intent(in), optional :: spec     !< Style.
   endsubroutine bubbles_r32

   module subroutine digital_r64(label, x, y, spec)
   !< A digital signal (`PlotDigital`), double precision, read in place: `ip_digital`.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real64),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),         intent(in), target, asynchronous :: y(:)  !< Values.
   type(plot_item_spec), intent(in), optional :: spec  !< Style (`size`: the band's height [pixels]).
   endsubroutine digital_r64

   module subroutine digital_r32(label, x, y, spec)
   !< A digital signal (`PlotDigital`), single precision, read in place: `ip_digital`.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real32),         intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),         intent(in), target, asynchronous :: y(:)  !< Values.
   type(plot_item_spec), intent(in), optional :: spec  !< Style (`size`: the band's height [pixels]).
   endsubroutine digital_r32

   module subroutine pf_text(text, x, y, offset, vertical)
   !< A text centred on the plot point (x, y) (`PlotText`; `ip_text`): the inlay text colour, clipped to the plot,
   !< `offset` [pixels] (x right, y down), `vertical` written bottom to top; not an item: no legend entry, it fits.
   character(len=*), intent(in)           :: text      !< Text (UTF-8).
   real(real64),     intent(in)           :: x, y      !< Point [plot units].
   real(real64),     intent(in), optional :: offset(2) !< Offset [pixels].
   logical,          intent(in), optional :: vertical  !< Bottom to top.
   endsubroutine pf_text

   module subroutine heatmap_r64(label, f, xmin, xmax, ymin, ymax, scale_min, scale_max, label_format, colormap, spec)
   !< The field f(i, j) as coloured cells (`PlotHeatmap`, as `ip_heatmap` calls it: rows size(f, 2) along y, columns
   !< size(f, 1) along x, row 1 at ymin), double precision, read in place.
   character(len=*),     intent(in)                     :: label        !< Legend label.
   real(real64),         intent(in), target, contiguous :: f(:,:)       !< Field.
   real(real64),         intent(in)                     :: xmin, xmax   !< Columns' edges.
   real(real64),         intent(in)                     :: ymin, ymax   !< Rows' edges.
   real(real64),         intent(in), optional           :: scale_min    !< Value at the map's bottom.
   real(real64),         intent(in), optional           :: scale_max    !< ... at its top (both or none: data).
   character(len=*),     intent(in), optional           :: label_format !< printf format of each cell's value.
   integer(int32),       intent(in), optional           :: colormap     !< Colormap (default Viridis).
   type(plot_item_spec), intent(in), optional           :: spec         !< Style (its flags).
   endsubroutine heatmap_r64

   module subroutine heatmap_r32(label, f, xmin, xmax, ymin, ymax, scale_min, scale_max, label_format, colormap, spec)
   !< The field f(i, j) as coloured cells (`PlotHeatmap`), single precision, read in place.
   character(len=*),     intent(in)                     :: label        !< Legend label.
   real(real32),         intent(in), target, contiguous :: f(:,:)       !< Field.
   real(real64),         intent(in)                     :: xmin, xmax   !< Columns' edges.
   real(real64),         intent(in)                     :: ymin, ymax   !< Rows' edges.
   real(real64),         intent(in), optional           :: scale_min    !< Value at the map's bottom.
   real(real64),         intent(in), optional           :: scale_max    !< ... at its top (both or none: data).
   character(len=*),     intent(in), optional           :: label_format !< printf format of each cell's value.
   integer(int32),       intent(in), optional           :: colormap     !< Colormap (default Viridis).
   type(plot_item_spec), intent(in), optional           :: spec         !< Style (its flags).
   endsubroutine heatmap_r32

   module subroutine histogram_r64(label, values, bins, vmin, vmax, bar_scale, max_count, spec)
   !< A histogram (`ip_histogram`), double precision.
   character(len=*),     intent(in)            :: label     !< Legend label.
   real(real64),         intent(in)            :: values(:) !< Values.
   integer(int32),       intent(in),  optional :: bins      !< A count > 0 or a `PF_BIN_*` rule (default Sturges).
   real(real64),         intent(in),  optional :: vmin      !< First bin's left end (with vmax).
   real(real64),         intent(in),  optional :: vmax      !< Last bin's right end.
   real(real64),         intent(in),  optional :: bar_scale !< Bar width over bin width (default 1).
   real(real64),         intent(out), optional :: max_count !< The tallest bar.
   type(plot_item_spec), intent(in),  optional :: spec      !< Style (histogram flags).
   endsubroutine histogram_r64

   module subroutine histogram_r32(label, values, bins, vmin, vmax, bar_scale, max_count, spec)
   !< A histogram (`ip_histogram`), single precision (the values taken as double, as ImPlot's indexer).
   character(len=*),     intent(in)            :: label     !< Legend label.
   real(real32),         intent(in)            :: values(:) !< Values.
   integer(int32),       intent(in),  optional :: bins      !< A count > 0 or a `PF_BIN_*` rule (default Sturges).
   real(real64),         intent(in),  optional :: vmin      !< First bin's left end (with vmax).
   real(real64),         intent(in),  optional :: vmax      !< Last bin's right end.
   real(real64),         intent(in),  optional :: bar_scale !< Bar width over bin width (default 1).
   real(real64),         intent(out), optional :: max_count !< The tallest bar.
   type(plot_item_spec), intent(in),  optional :: spec      !< Style (histogram flags).
   endsubroutine histogram_r32

   module subroutine histogram2d_r64(label, x, y, xbins, ybins, xmin, xmax, ymin, ymax, colormap, max_count, spec)
   !< A 2-D histogram (`ip_histogram2d`), double precision.
   character(len=*),     intent(in)            :: label      !< Legend label.
   real(real64),         intent(in)            :: x(:), y(:) !< Points.
   integer(int32),       intent(in),  optional :: xbins, ybins !< Bins (counts or rules; default Sturges).
   real(real64),         intent(in),  optional :: xmin, xmax, ymin, ymax !< Range (default: the finite points').
   integer(int32),       intent(in),  optional :: colormap   !< Colormap (default Viridis).
   real(real64),         intent(out), optional :: max_count  !< The fullest cell.
   type(plot_item_spec), intent(in),  optional :: spec       !< Style (Density, NoOutliers, ColMajor).
   endsubroutine histogram2d_r64

   module subroutine histogram2d_r32(label, x, y, xbins, ybins, xmin, xmax, ymin, ymax, colormap, max_count, spec)
   !< A 2-D histogram (`ip_histogram2d`), single precision.
   character(len=*),     intent(in)            :: label      !< Legend label.
   real(real32),         intent(in)            :: x(:), y(:) !< Points.
   integer(int32),       intent(in),  optional :: xbins, ybins !< Bins (counts or rules; default Sturges).
   real(real64),         intent(in),  optional :: xmin, xmax, ymin, ymax !< Range (default: the finite points').
   integer(int32),       intent(in),  optional :: colormap   !< Colormap (default Viridis).
   real(real64),         intent(out), optional :: max_count  !< The fullest cell.
   type(plot_item_spec), intent(in),  optional :: spec       !< Style (Density, NoOutliers, ColMajor).
   endsubroutine histogram2d_r32

   module subroutine pf_image(label, tex, xmin, xmax, ymin, ymax, spec)
   !< A texture over [xmin, xmax] x [ymin, ymax], pixel row 1 at ymin (`ip_image`: `PlotImage` with uv (0, 1)-(1, 0),
   !< the texture's own filter): `FitterRect`, the item's colour the tint (white), `AddImage` in the plot's clip.
   character(len=*),     intent(in)           :: label      !< Legend label.
   type(texture_object), intent(in)           :: tex        !< Texture.
   real(real64),         intent(in)           :: xmin, xmax !< Edges.
   real(real64),         intent(in)           :: ymin, ymax !< ...
   type(plot_item_spec), intent(in), optional :: spec       !< Style.
   endsubroutine pf_image

   module subroutine field_image_r64(label, f, x0, x1, y0, y1, colormap, vmin, vmax, scale, nan_color, changed, range)
   !< The field f(i, j) through a colormap, kept as a texture (`ip_field_image`), double precision.
   character(len=*), intent(in)                     :: label        !< Legend label (the cache's id).
   real(real64),     intent(in), target, contiguous :: f(:,:)       !< Field.
   real(real64),     intent(in)                     :: x0, x1, y0, y1 !< Edges.
   integer(int32),   intent(in), optional           :: colormap     !< Colormap (default Viridis).
   real(real64),     intent(in), optional           :: vmin, vmax   !< Range (default: the data's).
   character(len=*), intent(in), optional           :: scale        !< 'linear' (default), 'log', 'symlog'.
   real(real64),     intent(in), optional           :: nan_color(4) !< NaN colour (default transparent).
   logical,          intent(in), optional           :: changed      !< The values changed.
   real(real64),     intent(out), optional          :: range(2)     !< The range applied.
   endsubroutine field_image_r64

   module subroutine field_image_r32(label, f, x0, x1, y0, y1, colormap, vmin, vmax, scale, nan_color, changed, range)
   !< The field f(i, j) through a colormap, kept as a texture (`ip_field_image`), single precision.
   character(len=*), intent(in)                     :: label        !< Legend label (the cache's id).
   real(real32),     intent(in), target, contiguous :: f(:,:)       !< Field.
   real(real64),     intent(in)                     :: x0, x1, y0, y1 !< Edges.
   integer(int32),   intent(in), optional           :: colormap     !< Colormap (default Viridis).
   real(real64),     intent(in), optional           :: vmin, vmax   !< Range (default: the data's).
   character(len=*), intent(in), optional           :: scale        !< 'linear' (default), 'log', 'symlog'.
   real(real64),     intent(in), optional           :: nan_color(4) !< NaN colour (default transparent).
   logical,          intent(in), optional           :: changed      !< The values changed.
   real(real64),     intent(out), optional          :: range(2)     !< The range applied.
   endsubroutine field_image_r32

   module function pf_field_count() result(n)
   !< The field colourings cached (tests).
   integer(int32) :: n !< Entries.
   endfunction pf_field_count

   module function pf_field_uploads() result(n)
   !< The field colourings uploaded since the start (tests).
   integer(int64) :: n !< Uploads.
   endfunction pf_field_uploads

   module subroutine pf_cache_next_item(changed)
   !< The next `pf_line`, `pf_stairs` or `pf_shaded` keeps what its decimation computes of its data between frames
   !< (`ip_cache_next_item`); `changed`: the program changed the values since that item's last frame.
   logical, intent(in) :: changed !< The values changed.
   endsubroutine pf_cache_next_item

   module subroutine pf_cache_counts(builds, hits)
   !< The caches built (data new or changed) and reused since the start (tests: figure_implot's plot_cache_builds,
   !< plot_cache_hits).
   integer(int64), intent(out) :: builds, hits !< Counts.
   endsubroutine pf_cache_counts

   module subroutine pf_line_device_r64(label, x, y, spec, ierr)
   !< A line through (x(i), y(i)) of two contiguous real64 arrays on a device (`ip_line_device`): decimated there
   !< (figure_decimate_device, FUNDAL), only the kept points copied to the host; a series not decimated copied whole.
   !< The array dummies are not ASYNCHRONOUS, unlike the other items': nvfortran 26.9 copies an ASYNCHRONOUS dummy
   !< passed on to a dummy that is not (here figure_decimate_device's and FUNDAL's dev_memcpy_from_device), on the host,
   !< and the device's memory cannot be read there (szaghi/figure#16 S5: tests-nvf-acc-fortran crashed).
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real64),         intent(in), target :: x(:)  !< Abscissae, on the device (not ASYNCHRONOUS: pf_line_device_r64).
   real(real64),         intent(in), target :: y(:)  !< Ordinates, on the device.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   integer(int32),       intent(out), optional :: ierr !< FUNDAL's status of a copy from the device (absent: a failure
                                                       !< stops; present: nothing drawn on a failure).
   endsubroutine pf_line_device_r64

   module subroutine pf_line_device_r32(label, x, y, spec, ierr)
   !< A line of two contiguous real32 device arrays (`ip_line_device`), as `pf_line_device_r64`.
   character(len=*),     intent(in)           :: label !< Legend label.
   real(real32),         intent(in), target :: x(:)  !< Abscissae, on the device (not ASYNCHRONOUS: pf_line_device_r64).
   real(real32),         intent(in), target :: y(:)  !< Ordinates, on the device.
   type(plot_item_spec), intent(in), optional :: spec  !< Style.
   integer(int32),       intent(out), optional :: ierr !< FUNDAL's status of a copy from the device (absent: a failure
                                                       !< stops; present: nothing drawn on a failure).
   endsubroutine pf_line_device_r32
endinterface

contains
#include "figure_finite.inc"
endmodule figure_plot_items
