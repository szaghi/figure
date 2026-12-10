!< figure_view3d_native_ref, the 3-D view's native entry points for the side-by-side tests (the current path's oracle).
module figure_view3d_native_ref
!< figure_view3d_native_ref, the 3-D view's native entry points for the side-by-side tests (the current path's oracle).
!<
!< szaghi/figure#15 G3 (step 03). The current path's module `figure_view3d_native` (src/paths/imgui/view3d/) under
!< another name: native/figure_view3d.cpp's `fig_view3d_*`, bound as they are, so that a test built on the Fortran path
!< runs the same scenes through the C++ and through the Fortran path's `figure_view3d_native`. Also
!< `fig_view3d_colormap_hooks`, the registry the C++ views take their colormaps from (the test gives it the Fortran
!< path's, figure_view3d_raster's `v3_cmap_table` and `v3_cmap_generation`).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_funptr, c_int, c_long_long, c_ptr

implicit none
private
public :: fig_view3d_create, fig_view3d_destroy, fig_view3d_mesh, fig_view3d_scalar, fig_view3d_style
public :: fig_view3d_remove, fig_view3d_changed, fig_view3d_camera, fig_view3d_fit, fig_view3d_standard
public :: fig_view3d_move, fig_view3d_clip, fig_view3d_unclip, fig_view3d_draw, fig_view3d_pick, fig_view3d_image
public :: fig_view3d_info, fig_view3d_cache, fig_view3d_matrices, fig_view3d_widget, fig_view3d_overlay
public :: fig_view3d_colormap_hooks

interface
   function fig_view3d_create(threads, fast_moves, lighting, background, handle) result(status) &
      bind(C, name='fig_view3d_create')
   !< A view: threads in [1, 16], fast moves and lighting (0 or 1), background RGB in [0, 1] or null (the style's).
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value       :: threads    !< Threads.
   integer(c_int), value       :: fast_moves !< Half resolution while moving.
   integer(c_int), value       :: lighting   !< Lighting.
   type(c_ptr),    value       :: background !< `double[3]`, or null.
   integer(c_int), intent(out) :: handle     !< View (0 on a failure).
   integer(c_int)              :: status     !< Status.
   endfunction fig_view3d_create

   subroutine fig_view3d_destroy(handle) bind(C, name='fig_view3d_destroy')
   !< Release a view and its textures (a handle not known: nothing).
   import :: c_int
   implicit none
   integer(c_int), value :: handle !< View.
   endsubroutine fig_view3d_destroy

   function fig_view3d_mesh(handle, kind, xyz, nv, conn, ncell, ni, nj, mesh) result(status) &
      bind(C, name='fig_view3d_mesh')
   !< A mesh (kind 0 triangles, 1 quads, 2 structured surface, 3 lines), its arrays kept by address.
   import :: c_int, c_long_long, c_ptr
   implicit none
   integer(c_int),       value       :: handle !< View.
   integer(c_int),       value       :: kind   !< Kind.
   type(c_ptr),          value       :: xyz    !< `double[3 * nv]`.
   integer(c_long_long), value       :: nv     !< Vertices.
   type(c_ptr),          value       :: conn   !< `int[per * ncell]` (from 1), or null.
   integer(c_long_long), value       :: ncell  !< Cells.
   integer(c_int),       value       :: ni, nj !< A surface's nodes.
   integer(c_int),       intent(out) :: mesh   !< Mesh id (0 on a failure).
   integer(c_int)                    :: status !< Status.
   endfunction fig_view3d_mesh

   function fig_view3d_scalar(handle, mesh, scalar, n, on_cells) result(status) bind(C, name='fig_view3d_scalar')
   !< A mesh's scalar (null: none), per vertex or per cell, kept by address.
   import :: c_int, c_long_long, c_ptr
   implicit none
   integer(c_int),       value :: handle   !< View.
   integer(c_int),       value :: mesh     !< Mesh id.
   type(c_ptr),          value :: scalar   !< `double[n]`, or null.
   integer(c_long_long), value :: n        !< Values.
   integer(c_int),       value :: on_cells !< 1 per cell.
   integer(c_int)              :: status   !< Status.
   endfunction fig_view3d_scalar

   function fig_view3d_style(handle, mesh, colormap, colormap_len, set_range, vmin, vmax, color, edges, edge_color, &
                             flat, visible) result(status) bind(C, name='fig_view3d_style')
   !< A mesh's style: colormap (length 0: kept), range (0 kept, 1 given, 2 the data's), colours (null: kept), flags
   !< (-1 kept).
   import :: c_char, c_double, c_int, c_ptr
   implicit none
   integer(c_int),         value      :: handle       !< View.
   integer(c_int),         value      :: mesh         !< Mesh id.
   character(kind=c_char), intent(in) :: colormap(*)  !< Colormap name.
   integer(c_int),         value      :: colormap_len !< Its length.
   integer(c_int),         value      :: set_range    !< Range mode.
   real(c_double),         value      :: vmin, vmax   !< Range.
   type(c_ptr),            value      :: color        !< `double[3]`, or null.
   integer(c_int),         value      :: edges        !< Edges.
   type(c_ptr),            value      :: edge_color   !< `double[3]`, or null.
   integer(c_int),         value      :: flat         !< Flat shading.
   integer(c_int),         value      :: visible      !< Visible.
   integer(c_int)                     :: status       !< Status.
   endfunction fig_view3d_style

   function fig_view3d_remove(handle, mesh) result(status) bind(C, name='fig_view3d_remove')
   !< Remove a mesh (0: every mesh).
   import :: c_int
   implicit none
   integer(c_int), value :: handle !< View.
   integer(c_int), value :: mesh   !< Mesh id.
   integer(c_int)        :: status !< Status.
   endfunction fig_view3d_remove

   function fig_view3d_changed(handle, mesh) result(status) bind(C, name='fig_view3d_changed')
   !< A mesh's data changed in place (0: every mesh).
   import :: c_int
   implicit none
   integer(c_int), value :: handle !< View.
   integer(c_int), value :: mesh   !< Mesh id.
   integer(c_int)        :: status !< Status.
   endfunction fig_view3d_changed

   function fig_view3d_camera(handle, set, mask, target, distance, azimuth, elevation, fov) result(status) &
      bind(C, name='fig_view3d_camera')
   !< The camera, set (set 1, the parts of mask: 1 target, 2 distance, 4 azimuth, 8 elevation, 16 fov) or read.
   import :: c_double, c_int
   implicit none
   integer(c_int), value         :: handle    !< View.
   integer(c_int), value         :: set       !< 1 set, 0 read.
   integer(c_int), value         :: mask      !< Parts set.
   real(c_double), intent(inout) :: target(3) !< Target.
   real(c_double), intent(inout) :: distance  !< Distance.
   real(c_double), intent(inout) :: azimuth   !< Azimuth [degrees].
   real(c_double), intent(inout) :: elevation !< Elevation [degrees].
   real(c_double), intent(inout) :: fov       !< Field of view [degrees].
   integer(c_int)                :: status    !< Status.
   endfunction fig_view3d_camera

   function fig_view3d_fit(handle) result(status) bind(C, name='fig_view3d_fit')
   !< Fit the visible meshes in the view.
   import :: c_int
   implicit none
   integer(c_int), value :: handle !< View.
   integer(c_int)        :: status !< Status.
   endfunction fig_view3d_fit

   function fig_view3d_standard(handle, which) result(status) bind(C, name='fig_view3d_standard')
   !< A standard view, fitted: 0 +x, 1 -x, 2 +y, 3 -y, 4 +z, 5 -z.
   import :: c_int
   implicit none
   integer(c_int), value :: handle !< View.
   integer(c_int), value :: which  !< Which.
   integer(c_int)        :: status !< Status.
   endfunction fig_view3d_standard

   function fig_view3d_move(handle, d_azimuth, d_elevation, pan_right, pan_up, zoom) result(status) &
      bind(C, name='fig_view3d_move')
   !< Move the camera: orbit, pan, zoom.
   import :: c_double, c_int
   implicit none
   integer(c_int), value :: handle      !< View.
   real(c_double), value :: d_azimuth   !< Azimuth change [degrees].
   real(c_double), value :: d_elevation !< Elevation change [degrees].
   real(c_double), value :: pan_right   !< Pan along the screen's right [world units].
   real(c_double), value :: pan_up      !< Pan along the screen's up [world units].
   real(c_double), value :: zoom        !< Zoom factor.
   integer(c_int)        :: status      !< Status.
   endfunction fig_view3d_move

   function fig_view3d_clip(handle, normal, point) result(status) bind(C, name='fig_view3d_clip')
   !< Add a clipping plane.
   import :: c_double, c_int
   implicit none
   integer(c_int), value      :: handle    !< View.
   real(c_double), intent(in) :: normal(3) !< Normal (toward the part kept).
   real(c_double), intent(in) :: point(3)  !< A point of the plane.
   integer(c_int)             :: status    !< Status.
   endfunction fig_view3d_clip

   function fig_view3d_unclip(handle) result(status) bind(C, name='fig_view3d_unclip')
   !< Remove the clipping planes.
   import :: c_int
   implicit none
   integer(c_int), value :: handle !< View.
   integer(c_int)        :: status !< Status.
   endfunction fig_view3d_unclip

   function fig_view3d_draw(handle, id, id_len, width, height) result(status) bind(C, name='fig_view3d_draw')
   !< Draw the view as a widget at the cursor (rendered when something changed).
   import :: c_char, c_double, c_int
   implicit none
   integer(c_int),         value      :: handle !< View.
   character(kind=c_char), intent(in) :: id(*)  !< Widget ID.
   integer(c_int),         value      :: id_len !< Its length.
   real(c_double),         value      :: width  !< Width [pixels] (<= 0: from the available region).
   real(c_double),         value      :: height !< Height [pixels] (<= 0: from the available region).
   integer(c_int)                     :: status !< Status.
   endfunction fig_view3d_draw

   function fig_view3d_pick(handle, what, x, y, hit, mesh, element, point) result(status) bind(C, name='fig_view3d_pick')
   !< The element at a pixel of the last render (what 0), hovered (1) or clicked (2) at the last draw.
   import :: c_double, c_int, c_long_long
   implicit none
   integer(c_int),       value       :: handle   !< View.
   integer(c_int),       value       :: what     !< Which.
   real(c_double),       value       :: x, y     !< Pixel [pixels, from the widget's corner].
   integer(c_int),       intent(out) :: hit      !< 1 hit.
   integer(c_int),       intent(out) :: mesh     !< Mesh id.
   integer(c_long_long), intent(out) :: element  !< Element (from 1).
   real(c_double),       intent(out) :: point(3) !< Point hit.
   integer(c_int)                    :: status   !< Status.
   endfunction fig_view3d_pick

   function fig_view3d_image(handle, rgba, cap, width, height) result(status) bind(C, name='fig_view3d_image')
   !< The last render's size and (rgba not null) its pixels.
   import :: c_int, c_long_long, c_ptr
   implicit none
   integer(c_int),       value       :: handle !< View.
   type(c_ptr),          value       :: rgba   !< `unsigned char[cap]`, or null.
   integer(c_long_long), value       :: cap    !< Its room [bytes].
   integer(c_int),       intent(out) :: width  !< Width [pixels].
   integer(c_int),       intent(out) :: height !< Height [pixels].
   integer(c_int)                    :: status !< Status.
   endfunction fig_view3d_image

   function fig_view3d_info(handle, renders, ms, width, height, half) result(status) bind(C, name='fig_view3d_info')
   !< Renders so far, the last one's time, size and resolution.
   import :: c_double, c_int
   implicit none
   integer(c_int), value       :: handle  !< View.
   integer(c_int), intent(out) :: renders !< Renders.
   real(c_double), intent(out) :: ms      !< The last one's time [ms].
   integer(c_int), intent(out) :: width   !< Its width [pixels].
   integer(c_int), intent(out) :: height  !< Its height [pixels].
   integer(c_int), intent(out) :: half    !< 1 at half resolution.
   integer(c_int)              :: status  !< Status.
   endfunction fig_view3d_info

   function fig_view3d_cache(handle, bytes) result(status) bind(C, name='fig_view3d_cache')
   !< The per-render caches' bytes.
   import :: c_int, c_long_long
   implicit none
   integer(c_int),       value       :: handle !< View.
   integer(c_long_long), intent(out) :: bytes  !< Bytes.
   integer(c_int)                    :: status !< Status.
   endfunction fig_view3d_cache

   function fig_view3d_matrices(handle, view, projection) result(status) bind(C, name='fig_view3d_matrices')
   !< The camera's view and projection matrices (column-major 4 x 4) for the widget's size.
   import :: c_double, c_int
   implicit none
   integer(c_int), value       :: handle         !< View.
   real(c_double), intent(out) :: view(16)       !< View matrix.
   real(c_double), intent(out) :: projection(16) !< Projection matrix.
   integer(c_int)              :: status         !< Status.
   endfunction fig_view3d_matrices

   function fig_view3d_widget(handle, drawn, rect) result(status) bind(C, name='fig_view3d_widget')
   !< The view's widget as drawn last: drawn 1 in this frame and the current window; rect its pixel x, y, width,
   !< height.
   import :: c_double, c_int
   implicit none
   integer(c_int), value       :: handle  !< View.
   integer(c_int), intent(out) :: drawn   !< Drawn in this frame and window.
   real(c_double), intent(out) :: rect(4) !< Its rectangle.
   integer(c_int)              :: status  !< Status.
   endfunction fig_view3d_widget

   function fig_view3d_overlay(handle, what, cube) result(status) bind(C, name='fig_view3d_overlay')
   !< What the gizmos tell the view (bits of what): 1 the cube's rectangle (relative to the image), 2 an overlay over
   !< the view on this frame, 4 the cube turned the camera.
   import :: c_double, c_int
   implicit none
   integer(c_int), value      :: handle  !< View.
   integer(c_int), value      :: what    !< Bits.
   real(c_double), intent(in) :: cube(4) !< The cube's min x, y, max x, y.
   integer(c_int)             :: status  !< Status.
   endfunction fig_view3d_overlay

   subroutine fig_view3d_colormap_hooks(table, generation) bind(C, name='fig_view3d_colormap_hooks')
   !< The C++ views' colormaps: `table(name, name_len, rgb)` checks a map (and gives its 256 colours, bytes RGB, when
   !< `rgb` is not null), `generation()` counts its edits.
   import :: c_funptr
   implicit none
   type(c_funptr), value :: table      !< `int (*)(const char *name, int name_len, unsigned char *rgb)`.
   type(c_funptr), value :: generation !< `unsigned (*)(void)`.
   endsubroutine fig_view3d_colormap_hooks
endinterface
endmodule figure_view3d_native_ref
