!< figure_implot3d, small 3-D figures with Fortran arrays, on the Fortran path: drawn by the Fortran 3-D plot frame.
module figure_implot3d
!< figure_implot3d, small 3-D figures with Fortran arrays, on the Fortran path: drawn by the Fortran 3-D plot frame.
!<
!< The Fortran path's implementation of the 3-D plot seam (szaghi/figure#15, the 3-D seam's switch): the same module
!< name, public API (`ip3_*`, `plot3d_spec_object`, ImPlot3D's constants), statuses and messages as the Dear ImGui build's
!< (v0.9.0's src/paths/imgui/plot3d/figure_implot3d.F90, over ImPlot3D), each procedure checking its arguments as there, in the
!< same order, then drawing with the Fortran 3-D plot frame (src/lib/plot3d/: figure_plot3d_frame,
!< figure_plot3d_items, figure_plot3d_style), which reproduces ImPlot3D's pictures and behaviour (README there). What
!< the Dear ImGui build asks of the native layer is here the frame's: the scope record's 3-D plot (figure_plot_scope's
!< hooks), `fig_plot3d_state`, `fig_plot3d_axis_format`, `fig_plot3d_mouse_ray` (`pf3_*`); the colormaps
!< (`fig_plot3d_colormap`: the ids of `ip_colormap` are FIGURE's registry's, figure_plot_colormaps, the frame's own,
!< szaghi/figure#15 G2); FIGURE's ImPlot3D style
!< (`ip3_push_style_*`, figure_style's, on its one native stack), the frame's own store (figure_plot3d_style), which
!< the native layer's hooks keep current. `test_plot_copies` and `test_plot_stride` count what the Dear ImGui build copies
!< and the stride it gives ImPlot3D (the frame reads every array in place).
!<
!< `ip3_begin_plot` returns true when the plot is visible: then declare its axes (`ip3_setup_axes`) and items, and close
!< it with `ip3_end_plot` (only in that case). Items (`ip3_line`, `ip3_scatter`, `ip3_surface`, `ip3_mesh`) take
!< `real(real32)` or `real(real64)` arrays of any stride, read in place during the call (the dummies are ASYNCHRONOUS).
!< Every item takes an optional `spec`, built by `ip3_spec` from ImPlot3D's defaults. A surface is coloured by FIGURE's
!< colormaps (`ip_colormap`), followed when `ig_gradient_edit` changes them.
!<
!< Every procedure refuses a call from a task and a call with no frame open (`FIG_ERR_STATE`); an item or `ip3_text`
!< outside a 3-D plot, and `ip3_setup_axes` after the plot's first item, are usage errors (`FIG_ERR_STATE`, as
!< `app%set_checks` says). The begin/end pair registers in the scope record of the frame (errors.md, "Pairing and
!< frames").
use, intrinsic :: iso_c_binding, only : c_int, c_loc
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use, intrinsic :: ieee_arithmetic, only : ieee_is_finite, ieee_is_nan
use figure_texture, only : texture_object
use figure_cimplot3d_enums, only : ImPlot3DMarker_None, ImPlot3DMarker_Auto, ImPlot3DMarker_Circle,              &
                                   ImPlot3DMarker_Square, ImPlot3DMarker_Diamond, ImPlot3DMarker_Up,             &
                                   ImPlot3DMarker_Down, ImPlot3DMarker_Left, ImPlot3DMarker_Right,               &
                                   ImPlot3DMarker_Cross, ImPlot3DMarker_Plus, ImPlot3DMarker_Asterisk,           &
                                   ImPlot3DItemFlags_None, ImPlot3DItemFlags_NoLegend, ImPlot3DItemFlags_NoFit,  &
                                   ImPlot3DLineFlags_Segments, ImPlot3DLineFlags_Loop, ImPlot3DLineFlags_SkipNaN, &
                                   ImPlot3DSurfaceFlags_NoLines, ImPlot3DSurfaceFlags_NoFill,                    &
                                   ImPlot3DSurfaceFlags_NoMarkers, ImPlot3DMeshFlags_NoLines,                    &
                                   ImPlot3DMeshFlags_NoFill, ImPlot3DMeshFlags_NoMarkers
use figure_plot3d_items, only : plot3d_spec, pf3_spec, pf3_image, pf3_line, pf3_mesh, pf3_quads, pf3_scatter, &
                                pf3_surface, pf3_triangles

implicit none
private
public :: ip3_begin_plot, ip3_end_plot, ip3_setup_axes, ip3_line, ip3_scatter, ip3_surface, ip3_mesh, ip3_text
public :: ip3_spec, plot3d_spec_object
public :: ip3_triangles, ip3_quads, ip3_image, ip3_setup_axis, ip3_setup_box, ip3_setup_legend, ip3_mouse_ray
public :: ip3_setup_axis_ticks
public :: ip3_plot_to_pixels
! ImPlot3D's marker and item-flag constants (values generated from the cimplot3d metadata), for `ip3_spec`
public :: ImPlot3DMarker_None, ImPlot3DMarker_Auto, ImPlot3DMarker_Circle, ImPlot3DMarker_Square
public :: ImPlot3DMarker_Diamond, ImPlot3DMarker_Up, ImPlot3DMarker_Down, ImPlot3DMarker_Left, ImPlot3DMarker_Right
public :: ImPlot3DMarker_Cross, ImPlot3DMarker_Plus, ImPlot3DMarker_Asterisk
public :: ImPlot3DItemFlags_None, ImPlot3DItemFlags_NoLegend, ImPlot3DItemFlags_NoFit
public :: ImPlot3DLineFlags_Segments, ImPlot3DLineFlags_Loop, ImPlot3DLineFlags_SkipNaN
public :: ImPlot3DSurfaceFlags_NoLines, ImPlot3DSurfaceFlags_NoFill, ImPlot3DSurfaceFlags_NoMarkers
public :: ImPlot3DMeshFlags_NoLines, ImPlot3DMeshFlags_NoFill, ImPlot3DMeshFlags_NoMarkers

type :: plot3d_spec_object
   !< Style of a 3-D plot item: colours, line weight, markers, flags. Build it with `ip3_spec`.
   !<
   !< The style is private so that a spec always starts from ImPlot3D's defaults (a zeroed one draws nothing).
   type(plot3d_spec), private :: s !< The frame's item style (figure_plot3d_items).
endtype plot3d_spec_object

interface ip3_triangles
   !< Triangles: each three points (x(i), y(i), z(i)) in a row are one.
   module procedure ip3_triangles_r32, ip3_triangles_r64
endinterface ip3_triangles

interface ip3_quads
   !< Quadrilaterals: each four points in a row are one.
   module procedure ip3_quads_r32, ip3_quads_r64
endinterface ip3_quads

interface ip3_line
   !< A line through the points (x(i), y(i), z(i)).
   module procedure ip3_line_r32, ip3_line_r64
endinterface ip3_line

interface ip3_scatter
   !< Markers at the points (x(i), y(i), z(i)).
   module procedure ip3_scatter_r32, ip3_scatter_r64
endinterface ip3_scatter

interface ip3_surface
   !< A surface z(i, j) over a grid: x(i), y(j) (a rectilinear grid) or x(i, j), y(i, j) (any grid of quadrilaterals).
   module procedure ip3_surface_r32, ip3_surface_r64, ip3_surface_grid_r32, ip3_surface_grid_r64
endinterface ip3_surface

interface ip3_mesh
   !< A mesh of triangles: vertices (x(i), y(i), z(i)), triangles(:, k) the vertices of the k-th (from 1).
   module procedure ip3_mesh_r32, ip3_mesh_r64
endinterface ip3_mesh

interface
   module recursive function ip3_begin_plot(title, width, height, equal) result(visible)
   !< Begin a 3-D plot; if true, declare its content and call `ip3_end_plot`.
   character(len=*), intent(in)           :: title   !< Title (also the plot id; '##id' hides it).
   real(real64),     intent(in), optional :: width   !< Width [pixels] (default: full width).
   real(real64),     intent(in), optional :: height  !< Height [pixels] (default: ImPlot3D's).
   logical,          intent(in), optional :: equal   !< Same scale on the three axes (one unit as many pixels).
   logical                                :: visible !< Plot visible.
   endfunction ip3_begin_plot

   module recursive subroutine ip3_end_plot()
   !< End the 3-D plot (only after `ip3_begin_plot` returned true).
   endsubroutine ip3_end_plot

   module recursive subroutine ip3_setup_axes(xlabel, ylabel, zlabel, auto_fit, limits, elevation, azimuth, stat)
   !< Labels of the three axes (call right after `ip3_begin_plot`, before any item); with `auto_fit=.true.` the axes
   !< fit the data every frame, instead of once on first use. `limits` = [xmin, xmax, ymin, ymax, zmin, zmax]: the
   !< initial ranges (set once; the user zooms and pans from them). `elevation` and `azimuth` [degrees], both or
   !< neither: the initial rotation of the box (set once; a right double click goes back to it). Statuses:
   !< `FIG_ERR_ARGUMENT` for `limits` of size /= 6 or with a minimum not below its maximum, or one angle without the
   !< other (nothing is set up); `FIG_ERR_STATE` outside a 3-D plot, after its first item, or from a task.
   character(len=*), intent(in)            :: xlabel    !< X label.
   character(len=*), intent(in)            :: ylabel    !< Y label.
   character(len=*), intent(in)            :: zlabel    !< Z label.
   logical,          intent(in),  optional :: auto_fit  !< Fit the axes to the data every frame (default: first use).
   real(real64),     intent(in),  optional :: limits(:) !< Initial ranges [xmin, xmax, ymin, ymax, zmin, zmax].
   real(real64),     intent(in),  optional :: elevation !< Initial elevation [degrees].
   real(real64),     intent(in),  optional :: azimuth   !< Initial azimuth [degrees].
   integer(int32),   intent(out), optional :: stat      !< Status.
   endsubroutine ip3_setup_axes

   module function ip3_spec(line_color, line_weight, fill_color, fill_alpha, marker, marker_size, marker_line_color, &
                     marker_fill_color, flags, stat) result(spec)
   !< 3-D item style: ImPlot3D's defaults, with the given properties overridden. Colours are RGBA in [0, 1]; an absent
   !< colour stays automatic (the next colour of the colormap; a surface's fill: its colormap).
   real(real64),   intent(in), optional  :: line_color(:)        !< Line colour, RGBA.
   real(real64),   intent(in), optional  :: line_weight          !< Line weight [pixels] (lines, edges, markers).
   real(real64),   intent(in), optional  :: fill_color(:)        !< Fill colour, RGBA (surfaces, meshes: one colour).
   real(real64),   intent(in), optional  :: fill_alpha           !< Alpha multiplier of the fill colours.
   integer(int32), intent(in), optional  :: marker               !< Marker shape (`ImPlot3DMarker_*`).
   real(real64),   intent(in), optional  :: marker_size          !< Marker radius [pixels].
   real(real64),   intent(in), optional  :: marker_line_color(:) !< Marker outline colour, RGBA.
   real(real64),   intent(in), optional  :: marker_fill_color(:) !< Marker fill colour, RGBA.
   integer(int32), intent(in), optional  :: flags                !< Item flags (`ImPlot3DItemFlags_*`, the item's own).
   integer(int32), intent(out), optional :: stat                 !< Status: `FIG_ERR_ARGUMENT` for a colour of size /= 4.
   type(plot3d_spec_object)              :: spec                 !< Item style.
   endfunction ip3_spec

   module recursive subroutine ip3_line_r32(label, x, y, z, spec, colors, stat)
   !< A line through the points (x(i), y(i), z(i)), single precision; read in place with any stride. `colors`: the
   !< segment from point i in `colors(:, i)` (RGBA in [0, 1]). Statuses: `FIG_ERR_ARGUMENT` for series of different
   !< sizes, colours not (4, size(x)) or out of [0, 1]; `FIG_ERR_STATE` outside a 3-D plot, from a task.
   character(len=*),         intent(in)                       :: label !< Legend label.
   real(real32),             intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),             intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real32),             intent(in), target, asynchronous :: z(:)  !< Heights.
   type(plot3d_spec_object), intent(in), optional             :: spec  !< Style (default: ImPlot3D's).
   real(real64),             intent(in), optional             :: colors(:,:) !< Per-point RGBA, (4, size(x)).
   integer(int32),           intent(out), optional            :: stat  !< Status.
   endsubroutine ip3_line_r32

   module recursive subroutine ip3_line_r64(label, x, y, z, spec, colors, stat)
   !< A line through the points (x(i), y(i), z(i)), double precision; read in place with any stride. `colors`: the
   !< segment from point i in `colors(:, i)` (RGBA in [0, 1]). Statuses: `FIG_ERR_ARGUMENT` for series of different
   !< sizes, colours not (4, size(x)) or out of [0, 1]; `FIG_ERR_STATE` outside a 3-D plot, from a task.
   character(len=*),         intent(in)                       :: label !< Legend label.
   real(real64),             intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),             intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),             intent(in), target, asynchronous :: z(:)  !< Heights.
   type(plot3d_spec_object), intent(in), optional             :: spec  !< Style (default: ImPlot3D's).
   real(real64),             intent(in), optional             :: colors(:,:) !< Per-point RGBA, (4, size(x)).
   integer(int32),           intent(out), optional            :: stat  !< Status.
   endsubroutine ip3_line_r64

   module recursive subroutine ip3_scatter_r32(label, x, y, z, spec, colors, sizes, stat)
   !< Markers at the points (x(i), y(i), z(i)), single precision; read in place with any stride. `colors`: each marker
   !< filled and outlined in its own colour, `colors(:, i)` RGBA in [0, 1]; `sizes`: each its own radius [pixels].
   !< Statuses as `ip3_line`, and `FIG_ERR_ARGUMENT` for colours not (4, size(x)) or out of [0, 1], sizes not one per
   !< point or below 0.
   character(len=*),         intent(in)                       :: label !< Legend label.
   real(real32),             intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real32),             intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real32),             intent(in), target, asynchronous :: z(:)  !< Heights.
   type(plot3d_spec_object), intent(in), optional             :: spec  !< Style (default: ImPlot3D's).
   real(real64),             intent(in), optional             :: colors(:,:) !< Per-point RGBA, (4, size(x)).
   real(real64),             intent(in), optional             :: sizes(:)    !< Per-point marker radii [pixels].
   integer(int32),           intent(out), optional            :: stat  !< Status.
   endsubroutine ip3_scatter_r32

   module recursive subroutine ip3_scatter_r64(label, x, y, z, spec, colors, sizes, stat)
   !< Markers at the points (x(i), y(i), z(i)), double precision; read in place with any stride. `colors`: each marker
   !< filled and outlined in its own colour, `colors(:, i)` RGBA in [0, 1]; `sizes`: each its own radius [pixels].
   !< Statuses as `ip3_line`, and `FIG_ERR_ARGUMENT` for colours not (4, size(x)) or out of [0, 1], sizes not one per
   !< point or below 0.
   character(len=*),         intent(in)                       :: label !< Legend label.
   real(real64),             intent(in), target, asynchronous :: x(:)  !< Abscissae.
   real(real64),             intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),             intent(in), target, asynchronous :: z(:)  !< Heights.
   type(plot3d_spec_object), intent(in), optional             :: spec  !< Style (default: ImPlot3D's).
   real(real64),             intent(in), optional             :: colors(:,:) !< Per-point RGBA, (4, size(x)).
   real(real64),             intent(in), optional             :: sizes(:)    !< Per-point marker radii [pixels].
   integer(int32),           intent(out), optional            :: stat  !< Status.
   endsubroutine ip3_scatter_r64

   module recursive subroutine ip3_surface_r32(label, x, y, z, colormap, scale_min, scale_max, spec, stat)
   !< A surface of heights z(i, j) over the rectilinear grid x(i), y(j), single precision, coloured by `colormap` from
   !< `scale_min` to `scale_max` (default: z's finite range). z is read in place when its elements are equally spaced in
   !< memory (a whole array, `z(:, j1:j2)`, `a(k, :, :)`), else copied; x and y are expanded into the grid's two
   !< coordinate arrays (two copies: ImPlot3D reads one value per vertex). Statuses: `FIG_ERR_ARGUMENT` for x, y that do
   !< not match z's shape, one scale end without the other or a minimum not below the maximum, more vertices than a
   !< C int counts, a colormap not registered; `FIG_ERR_STATE` outside a 3-D plot, from a task.
   character(len=*),         intent(in)                       :: label     !< Legend label.
   real(real32),             intent(in), target, asynchronous :: x(:)      !< Abscissae of the grid, size(z, 1).
   real(real32),             intent(in), target, asynchronous :: y(:)      !< Ordinates of the grid, size(z, 2).
   real(real32),             intent(in), target, asynchronous :: z(:,:)    !< Heights.
   integer(int32),           intent(in), optional             :: colormap  !< Colormap (`ip_colormap`; default Viridis).
   real(real64),             intent(in), optional             :: scale_min !< Height at the colormap's first colour.
   real(real64),             intent(in), optional             :: scale_max !< Height at its last colour.
   type(plot3d_spec_object), intent(in), optional             :: spec      !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat      !< Status.
   endsubroutine ip3_surface_r32

   module recursive subroutine ip3_surface_r64(label, x, y, z, colormap, scale_min, scale_max, spec, stat)
   !< A surface of heights z(i, j) over the rectilinear grid x(i), y(j), double precision, coloured by `colormap` from
   !< `scale_min` to `scale_max` (default: z's finite range). z is read in place when its elements are equally spaced in
   !< memory (a whole array, `z(:, j1:j2)`, `a(k, :, :)`), else copied; x and y are expanded into the grid's two
   !< coordinate arrays (two copies: ImPlot3D reads one value per vertex). Statuses: `FIG_ERR_ARGUMENT` for x, y that do
   !< not match z's shape, one scale end without the other or a minimum not below the maximum, more vertices than a
   !< C int counts, a colormap not registered; `FIG_ERR_STATE` outside a 3-D plot, from a task.
   character(len=*),         intent(in)                       :: label     !< Legend label.
   real(real64),             intent(in), target, asynchronous :: x(:)      !< Abscissae of the grid, size(z, 1).
   real(real64),             intent(in), target, asynchronous :: y(:)      !< Ordinates of the grid, size(z, 2).
   real(real64),             intent(in), target, asynchronous :: z(:,:)    !< Heights.
   integer(int32),           intent(in), optional             :: colormap  !< Colormap (`ip_colormap`; default Viridis).
   real(real64),             intent(in), optional             :: scale_min !< Height at the colormap's first colour.
   real(real64),             intent(in), optional             :: scale_max !< Height at its last colour.
   type(plot3d_spec_object), intent(in), optional             :: spec      !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat      !< Status.
   endsubroutine ip3_surface_r64

   module recursive subroutine ip3_surface_grid_r32(label, x, y, z, colormap, scale_min, scale_max, spec, stat)
   !< A surface over any grid of quadrilaterals: the vertex (i, j) at (x(i, j), y(i, j), z(i, j)), single precision,
   !< coloured as `ip3_surface`. The three arrays are read in place when their elements are equally spaced in memory
   !< with one stride, else copied at the stride of z. Statuses as `ip3_surface` (x and y of z's shape).
   character(len=*),         intent(in)                       :: label     !< Legend label.
   real(real32),             intent(in), target, asynchronous :: x(:,:)    !< Abscissae of the vertices.
   real(real32),             intent(in), target, asynchronous :: y(:,:)    !< Ordinates of the vertices.
   real(real32),             intent(in), target, asynchronous :: z(:,:)    !< Heights of the vertices.
   integer(int32),           intent(in), optional             :: colormap  !< Colormap (`ip_colormap`; default Viridis).
   real(real64),             intent(in), optional             :: scale_min !< Height at the colormap's first colour.
   real(real64),             intent(in), optional             :: scale_max !< Height at its last colour.
   type(plot3d_spec_object), intent(in), optional             :: spec      !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat      !< Status.
   endsubroutine ip3_surface_grid_r32

   module recursive subroutine ip3_surface_grid_r64(label, x, y, z, colormap, scale_min, scale_max, spec, stat)
   !< A surface over any grid of quadrilaterals: the vertex (i, j) at (x(i, j), y(i, j), z(i, j)), double precision,
   !< coloured as `ip3_surface`. The three arrays are read in place when their elements are equally spaced in memory
   !< with one stride, else copied at the stride of z. Statuses as `ip3_surface` (x and y of z's shape).
   character(len=*),         intent(in)                       :: label     !< Legend label.
   real(real64),             intent(in), target, asynchronous :: x(:,:)    !< Abscissae of the vertices.
   real(real64),             intent(in), target, asynchronous :: y(:,:)    !< Ordinates of the vertices.
   real(real64),             intent(in), target, asynchronous :: z(:,:)    !< Heights of the vertices.
   integer(int32),           intent(in), optional             :: colormap  !< Colormap (`ip_colormap`; default Viridis).
   real(real64),             intent(in), optional             :: scale_min !< Height at the colormap's first colour.
   real(real64),             intent(in), optional             :: scale_max !< Height at its last colour.
   type(plot3d_spec_object), intent(in), optional             :: spec      !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat      !< Status.
   endsubroutine ip3_surface_grid_r64

   module recursive subroutine ip3_mesh_r32(label, x, y, z, triangles, spec, stat)
   !< A mesh of triangles, single precision: vertices (x(i), y(i), z(i)) read in place with any stride,
   !< `triangles(1:3, k)` the vertices of the k-th triangle (from 1; converted to ImPlot3D's 0-based indices: one copy).
   !< Statuses: `FIG_ERR_ARGUMENT` for series of different sizes, `triangles` without 3 rows or with a vertex outside
   !< [1, size(x)]; `FIG_ERR_STATE` outside a 3-D plot, from a task.
   character(len=*),         intent(in)                       :: label          !< Legend label.
   real(real32),             intent(in), target, asynchronous :: x(:)           !< Abscissae of the vertices.
   real(real32),             intent(in), target, asynchronous :: y(:)           !< Ordinates of the vertices.
   real(real32),             intent(in), target, asynchronous :: z(:)           !< Heights of the vertices.
   integer(int32),           intent(in)                       :: triangles(:,:) !< Vertices of each triangle.
   type(plot3d_spec_object), intent(in), optional             :: spec           !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat           !< Status.
   endsubroutine ip3_mesh_r32

   module recursive subroutine ip3_mesh_r64(label, x, y, z, triangles, spec, stat)
   !< A mesh of triangles, double precision: vertices (x(i), y(i), z(i)) read in place with any stride,
   !< `triangles(1:3, k)` the vertices of the k-th triangle (from 1; converted to ImPlot3D's 0-based indices: one copy).
   !< Statuses: `FIG_ERR_ARGUMENT` for series of different sizes, `triangles` without 3 rows or with a vertex outside
   !< [1, size(x)]; `FIG_ERR_STATE` outside a 3-D plot, from a task.
   character(len=*),         intent(in)                       :: label          !< Legend label.
   real(real64),             intent(in), target, asynchronous :: x(:)           !< Abscissae of the vertices.
   real(real64),             intent(in), target, asynchronous :: y(:)           !< Ordinates of the vertices.
   real(real64),             intent(in), target, asynchronous :: z(:)           !< Heights of the vertices.
   integer(int32),           intent(in)                       :: triangles(:,:) !< Vertices of each triangle.
   type(plot3d_spec_object), intent(in), optional             :: spec           !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat           !< Status.
   endsubroutine ip3_mesh_r64

   module recursive subroutine ip3_text(text, x, y, z, angle, offset, stat)
   !< A text centred on the point (x, y, z) of the current 3-D plot (`PlotText`), in the plot's inlay text colour,
   !< hidden when the point is outside the box; `angle` turns it [radians, counter-clockwise], `offset` moves it
   !< [pixels] (x right, y down). Not an item: no legend entry, no part in fitting the axes. Statuses:
   !< `FIG_ERR_ARGUMENT` for a NaN coordinate or an offset of size /= 2; `FIG_ERR_STATE` outside a 3-D plot, from a
   !< task.
   character(len=*), intent(in)            :: text      !< Text (UTF-8).
   real(real64),     intent(in)            :: x         !< Abscissa [plot units].
   real(real64),     intent(in)            :: y         !< Ordinate [plot units].
   real(real64),     intent(in)            :: z         !< Height [plot units].
   real(real64),     intent(in), optional  :: angle     !< Angle [radians] (default: 0, horizontal).
   real(real64),     intent(in), optional  :: offset(:) !< Offset [pixels], (x right, y down) (default: none).
   integer(int32),   intent(out), optional :: stat      !< Status.
   endsubroutine ip3_text

   module recursive subroutine ip3_image(label, texture, corners, tint, stat)
   !< An image on a quadrilateral of the box (`PlotImage`): `corners(:, k)` the x, y, z of its four corners, in the
   !< image's top-left, top-right, bottom-right, bottom-left order (a rectangle on a plane: a field on a cut, a
   !< picture on the floor); `tint` multiplies its colours (RGBA, default white). An item: a legend entry, part of the
   !< fit. Drawn as two triangles, sorted with the other items. Statuses: `FIG_ERR_ARGUMENT` for `corners` not 3 x 4, a
   !< tint without 4 components, a texture not initialized; `FIG_ERR_STATE` outside a 3-D plot, from a task.
   character(len=*),     intent(in)            :: label        !< Legend label.
   type(texture_object), intent(in)            :: texture      !< The image.
   real(real64),         intent(in)            :: corners(:, :) !< x, y, z of the four corners (3 x 4).
   real(real64),         intent(in),  optional :: tint(:)      !< RGBA multiplier (default 1, 1, 1, 1).
   integer(int32),       intent(out), optional :: stat         !< Status.
   endsubroutine ip3_image

   module recursive subroutine ip3_setup_axis(axis, label, scale, auto_fit, invert, lock, no_grid, format, stat)
   !< Set up one axis of the 3-D plot being declared (`SetupAxis`, `SetupAxisScale`): `axis` `'x'`, `'y'` or `'z'`;
   !< `scale` `'linear'` (default), `'log'` (base 10: values <= 0 are not shown) or `'symlog'`; `auto_fit` fits the data
   !< every frame; `invert` grows the axis the other way; `lock` fixes its range against the mouse; `no_grid`: no grid
   !< lines; `format` a C printf format of one real for the tick labels (`'%.1f m'`, `'%.0e'`). After `ip3_begin_plot` (and
   !< `ip3_setup_axes`, which it overrides for that axis), before any item. Statuses: `FIG_ERR_ARGUMENT` for an unknown
   !< axis or scale, a format refused; `FIG_ERR_STATE` outside a 3-D plot, after its first item, from a task.
   character(len=*), intent(in)            :: axis     !< 'x', 'y' or 'z'.
   character(len=*), intent(in),  optional :: label    !< Label (default: none).
   character(len=*), intent(in),  optional :: scale    !< 'linear' (default), 'log', 'symlog'.
   logical,          intent(in),  optional :: auto_fit !< Fit the data every frame.
   logical,          intent(in),  optional :: invert   !< Values grow the other way.
   logical,          intent(in),  optional :: lock     !< No pan or zoom by the user.
   logical,          intent(in),  optional :: no_grid  !< No grid lines.
   character(len=*), intent(in),  optional :: format   !< printf format of the tick labels (one real).
   integer(int32),   intent(out), optional :: stat     !< Status.
   endsubroutine ip3_setup_axis

   module recursive subroutine ip3_setup_axis_ticks(axis, values, labels, stat)
   !< Ticks of one axis of the 3-D plot being declared at the given values instead of the automatic ones
   !< (`SetupAxisTicks`), labelled `labels` (one per value; trailing blanks are not shown) or, without them, by the
   !< axis's format. Before any item. Statuses: `FIG_ERR_ARGUMENT` for an unknown axis, values not finite, labels not
   !< one per value, more values than a C `int` counts; `FIG_ERR_STATE` outside a 3-D plot, after its first item, from
   !< a task.
   character(len=*), intent(in)            :: axis      !< 'x', 'y' or 'z'.
   real(real64),     intent(in)            :: values(:) !< Tick positions.
   character(len=*), intent(in),  optional :: labels(:) !< One label per value.
   integer(int32),   intent(out), optional :: stat      !< Status.
   endsubroutine ip3_setup_axis_ticks

   module recursive subroutine ip3_setup_box(scale, elevation, azimuth, animate, stat)
   !< The box of the 3-D plot being declared: `scale` its x, y, z sides relative to each other (`SetupBoxScale`,
   !< default 1, 1, 1: a cube); `elevation` and `azimuth` [degrees], both or neither, turn it to that view on this
   !< frame (`SetupBoxRotation`: a "top view" button calls it once; called every frame, the user cannot turn it),
   !< `animate=.true.` turning it there smoothly. Before any item. Statuses: `FIG_ERR_ARGUMENT` for a scale without 3
   !< positive values, one angle without the other; `FIG_ERR_STATE` outside a 3-D plot, after its first item, from a
   !< task.
   real(real64),   intent(in),  optional :: scale(:)  !< Relative sides [x, y, z].
   real(real64),   intent(in),  optional :: elevation !< Elevation [degrees].
   real(real64),   intent(in),  optional :: azimuth   !< Azimuth [degrees].
   logical,        intent(in),  optional :: animate   !< Turn there smoothly (default: at once).
   integer(int32), intent(out), optional :: stat      !< Status.
   endsubroutine ip3_setup_box

   module recursive subroutine ip3_setup_legend(location, horizontal, no_buttons, stat)
   !< Where the 3-D plot's legend goes (`SetupLegend`): `location` a compass point, `'n'`, `'ne'`, `'e'`, `'se'`,
   !< `'s'`, `'sw'`, `'w'`, `'nw'` (default, ImPlot3D's) or `'c'`; `horizontal=.true.`: entries in a row;
   !< `no_buttons=.true.`: a click on an entry does not hide its item. Before any item. Statuses: `FIG_ERR_ARGUMENT`
   !< for an unknown location; `FIG_ERR_STATE` outside a 3-D plot, after its first item, from a task.
   character(len=*), intent(in),  optional :: location   !< Compass point (default 'nw').
   logical,          intent(in),  optional :: horizontal !< Entries in a row (default: a column).
   logical,          intent(in),  optional :: no_buttons !< Entries do not hide their items.
   integer(int32),   intent(out), optional :: stat       !< Status.
   endsubroutine ip3_setup_legend

   module recursive function ip3_mouse_ray(origin, direction, stat) result(over)
   !< The ray under the pointer, in the 3-D plot's coordinates (`PixelsToPlotRay`): every point of the box drawn under
   !< the pointer is `origin + t direction` for some `t` (`direction` of length 1). True when the pointer is over the
   !< plot. A program picks with it: where the ray meets a plane (the floor: `t = -origin(3) / direction(3)`), the
   !< nearest of its points. Linear axes: on a log axis the ray is in the transformed space. Statuses:
   !< `FIG_ERR_STATE` outside a 3-D plot, from a task.
   real(real64),   intent(out)           :: origin(3)    !< A point of the ray.
   real(real64),   intent(out)           :: direction(3) !< Its direction (unit).
   integer(int32), intent(out), optional :: stat         !< Status.
   logical                               :: over         !< The pointer is over the plot.
   endfunction ip3_mouse_ray

   module recursive subroutine ip3_plot_to_pixels(x, y, z, px, py, stat)
   !< The pixel (px, py) where the point (x, y, z) of the 3-D plot being declared is drawn (`PlotToPixels`), as the
   !< box is turned now: a label beside a point, a test's click. Statuses: `FIG_ERR_STATE` outside a 3-D plot, from a
   !< task.
   real(real64),   intent(in)            :: x    !< Abscissa.
   real(real64),   intent(in)            :: y    !< Ordinate.
   real(real64),   intent(in)            :: z    !< Height.
   real(real64),   intent(out)           :: px   !< Pixel abscissa.
   real(real64),   intent(out)           :: py   !< Pixel ordinate.
   integer(int32), intent(out), optional :: stat !< Status.
   endsubroutine ip3_plot_to_pixels

   module recursive subroutine ip3_triangles_r64(label, x, y, z, spec, stat)
   !< Triangles: points 1-3, 4-6, ... each one (`PlotTriangle`), double precision; read in place with any stride.
   !< Filled with the spec's `fill_color` (default: the item's colour), edged with its `line_color`. Statuses:
   !< `FIG_ERR_ARGUMENT` for series of different sizes or a size not a multiple of 3; `FIG_ERR_STATE` outside a 3-D
   !< plot, from a task.
   character(len=*),         intent(in)                       :: label !< Legend label.
   real(real64),                 intent(in), target, asynchronous :: x(:)  !< Abscissae of the vertices.
   real(real64),                 intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),                 intent(in), target, asynchronous :: z(:)  !< Heights.
   type(plot3d_spec_object), intent(in), optional             :: spec  !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat  !< Status.
   endsubroutine ip3_triangles_r64

   module recursive subroutine ip3_quads_r64(label, x, y, z, spec, stat)
   !< Quadrilaterals: points 1-4, 5-8, ... each one (`PlotQuad`), double precision; read in place with any stride.
   !< Filled with the spec's `fill_color` (default: the item's colour), edged with its `line_color`. Statuses:
   !< `FIG_ERR_ARGUMENT` for series of different sizes or a size not a multiple of 4; `FIG_ERR_STATE` outside a 3-D
   !< plot, from a task.
   character(len=*),         intent(in)                       :: label !< Legend label.
   real(real64),                 intent(in), target, asynchronous :: x(:)  !< Abscissae of the vertices.
   real(real64),                 intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real64),                 intent(in), target, asynchronous :: z(:)  !< Heights.
   type(plot3d_spec_object), intent(in), optional             :: spec  !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat  !< Status.
   endsubroutine ip3_quads_r64

   module recursive subroutine ip3_triangles_r32(label, x, y, z, spec, stat)
   !< Triangles: points 1-3, 4-6, ... each one (`PlotTriangle`), single precision; read in place with any stride.
   !< Filled with the spec's `fill_color` (default: the item's colour), edged with its `line_color`. Statuses:
   !< `FIG_ERR_ARGUMENT` for series of different sizes or a size not a multiple of 3; `FIG_ERR_STATE` outside a 3-D
   !< plot, from a task.
   character(len=*),         intent(in)                       :: label !< Legend label.
   real(real32),                 intent(in), target, asynchronous :: x(:)  !< Abscissae of the vertices.
   real(real32),                 intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real32),                 intent(in), target, asynchronous :: z(:)  !< Heights.
   type(plot3d_spec_object), intent(in), optional             :: spec  !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat  !< Status.
   endsubroutine ip3_triangles_r32

   module recursive subroutine ip3_quads_r32(label, x, y, z, spec, stat)
   !< Quadrilaterals: points 1-4, 5-8, ... each one (`PlotQuad`), single precision; read in place with any stride.
   !< Filled with the spec's `fill_color` (default: the item's colour), edged with its `line_color`. Statuses:
   !< `FIG_ERR_ARGUMENT` for series of different sizes or a size not a multiple of 4; `FIG_ERR_STATE` outside a 3-D
   !< plot, from a task.
   character(len=*),         intent(in)                       :: label !< Legend label.
   real(real32),                 intent(in), target, asynchronous :: x(:)  !< Abscissae of the vertices.
   real(real32),                 intent(in), target, asynchronous :: y(:)  !< Ordinates.
   real(real32),                 intent(in), target, asynchronous :: z(:)  !< Heights.
   type(plot3d_spec_object), intent(in), optional             :: spec  !< Style (default: ImPlot3D's).
   integer(int32),           intent(out), optional            :: stat  !< Status.
   endsubroutine ip3_quads_r32
endinterface
endmodule figure_implot3d
