!< figure_view3d, a 3-D view of meshes (view3d_object), drawn by FIGURE's software rasterizer in every mode.
module figure_view3d
!< figure_view3d, a 3-D view of meshes (view3d_object), drawn by FIGURE's software rasterizer in every mode.
!<
!< A view holds meshes (triangles, quads, structured surfaces, lines), each optionally coloured by a scalar per vertex
!< or per cell through a colormap (`ip_colormap`'s names), a camera (orbit, pan, zoom, fit, six standard views) and
!< clipping planes; `v%draw(id, width, height)` draws it as a widget inside any window. The image is rendered on the
!< CPU (`figure_view3d_native`) into a texture, so window, remote and headless modes show the same pixels; it is
!< rendered again only when something changed.
!<
!<```fortran
!< type(view3d_object)       :: v
!< real(real64), target      :: xyz(3, 40, 20), p(40, 20)
!< integer(int32)            :: wing
!< call v%init()
!< wing = v%surface(xyz, scalar=p, colormap='cool-warm')   ! the arrays are read in place, at every render
!< ... every frame, inside a window:
!< call v%draw('view', 0.0_real64, 0.0_real64)               ! the available region
!< if (v%clicked(mesh, element)) ...                        ! the element clicked
!<```
!<
!< **Data in place.** The view keeps the addresses of the program's arrays (coordinates, connectivity, scalars): they
!< must have the `target` (or `pointer`) attribute, be contiguous, and stay allocated while the mesh exists. After
!< changing their values, call `v%changed(mesh)`: the normals, the scalar's range and the connectivity's checks are
!< derived again and the view is rendered at the next draw.
use, intrinsic :: iso_c_binding, only : c_double, c_int, c_long_long, c_loc, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64
! the view's seam (szaghi/figure#15 G3), src/lib/view3d/

implicit none
private
public :: view3d_object
public :: view3d_handle

type :: view3d_object
   !< A 3-D view: `v%init`, meshes added, then `v%draw` every frame. Not to be copied (the copy would share the view).
   integer(c_int), private :: handle = 0_c_int !< Native handle (0: none).
   contains
      procedure, pass(self) :: init => v3d_init !< Create the view.
      procedure, pass(self) :: destroy => v3d_destroy !< Release it.
      procedure, pass(self) :: is_initialized => v3d_is_initialized !< Whether it exists.
      procedure, pass(self) :: triangles => v3d_triangles !< Add a triangle mesh.
      procedure, pass(self) :: quads => v3d_quads !< Add a quad mesh.
      procedure, pass(self) :: surface => v3d_surface !< Add a structured surface.
      procedure, pass(self) :: lines => v3d_lines !< Add lines.
      procedure, pass(self) :: set_mesh => v3d_set_mesh !< Change a mesh's scalar or style.
      procedure, pass(self) :: remove => v3d_remove !< Remove a mesh.
      procedure, pass(self) :: clear => v3d_clear !< Remove every mesh.
      procedure, pass(self) :: changed => v3d_changed !< The data of a mesh changed in place.
      procedure, pass(self) :: set_camera => v3d_set_camera !< Set the camera.
      procedure, pass(self) :: get_camera => v3d_get_camera !< Read the camera.
      procedure, pass(self) :: fit => v3d_fit !< Fit the meshes in the view.
      procedure, pass(self) :: view => v3d_view !< One of the six standard views.
      procedure, pass(self) :: orbit => v3d_orbit !< Turn the camera around its target.
      procedure, pass(self) :: pan => v3d_pan !< Move the camera and its target across the screen.
      procedure, pass(self) :: zoom => v3d_zoom !< Move the camera toward its target.
      procedure, pass(self) :: clip => v3d_clip !< Add a clipping plane.
      procedure, pass(self) :: unclip => v3d_unclip !< Remove the clipping planes.
      procedure, pass(self) :: draw => v3d_draw !< Draw the view as a widget.
      procedure, pass(self) :: pick => v3d_pick !< The element under a pixel.
      procedure, pass(self) :: hovered => v3d_hovered !< The element under the mouse.
      procedure, pass(self) :: clicked => v3d_clicked !< The element clicked.
      procedure, pass(self) :: image => v3d_image !< The pixels of the last render.
      procedure, pass(self) :: render_info => v3d_render_info !< Renders so far, the last one's time and size.
      procedure, pass(self) :: view_cube => v3d_view_cube !< A view cube over the view, turning the camera.
      procedure, pass(self) :: gizmo => v3d_gizmo !< A gizmo moving a matrix, over the view.
      procedure, pass(self) :: view_matrix => v3d_view_matrix !< The camera's view matrix.
      procedure, pass(self) :: projection_matrix => v3d_projection_matrix !< The camera's projection matrix.
endtype view3d_object

interface
   module recursive subroutine v3d_init(self, threads, fast_moves, lighting, background, stat)
   !< Create the view (an existing one is destroyed first). After `app%init*`. Statuses: `FIG_ERR_ARGUMENT` for
   !< `threads` outside [1, 16]; `FIG_ERR_STATE` from a task. The same in every mode.
   class(view3d_object), intent(inout)         :: self          !< View.
   integer(int32),       intent(in),  optional :: threads       !< Threads rendering blocks of rows, in [1, 16] (default 1).
   logical,              intent(in),  optional :: fast_moves    !< Half resolution while the user moves the camera
                                                                 !< (default true).
   logical,              intent(in),  optional :: lighting      !< Shade by a light at the eye (default true); off: the
                                                                 !< colours as given.
   real(real64),         intent(in),  optional, target :: background(3) !< Background `[r, g, b]` in [0, 1] (default:
                                                                 !< the style's window background).
   integer(int32),       intent(out), optional :: stat          !< Status.
   endsubroutine v3d_init

   module subroutine v3d_destroy(self)
   !< Release the view and its textures (safe in any state; the program's arrays are not touched).
   class(view3d_object), intent(inout) :: self !< View.
   endsubroutine v3d_destroy

   module pure function v3d_is_initialized(self) result(yes)
   !< Whether the view exists.
   class(view3d_object), intent(in) :: self !< View.
   logical                          :: yes  !< Initialized.
   endfunction v3d_is_initialized

   module recursive function v3d_triangles(self, xyz, tri, scalar, cell_scalar, colormap, color, edges, flat, stat) result(mesh)
   !< Add a mesh of triangles: vertex `k` at `xyz(:, k)`, triangle `t` joining the vertices `tri(:, t)` (from 1).
   !< Returns the mesh's id (from 1; 0 on a failure). The arrays are kept by address (see the module's notes on data in
   !< place). Statuses: `FIG_ERR_ARGUMENT` for a non-contiguous array, an index outside [1, size(xyz, 2)] or a scalar
   !< of the wrong size; `FIG_ERR_STATE` before `init` and from a task.
   class(view3d_object),   intent(in)                   :: self           !< View.
   real(real64),           intent(in),         target   :: xyz(:,:)       !< Vertices, `xyz(3, nv)`.
   integer(int32),         intent(in),         target   :: tri(:,:)       !< Triangles, `tri(3, nt)`.
   real(real64),           intent(in), optional, target :: scalar(:)      !< A value per vertex, by the colormap.
   real(real64),           intent(in), optional, target :: cell_scalar(:) !< A value per triangle (one colour each).
   character(len=*),       intent(in), optional         :: colormap       !< Colormap name (default `'cividis'`).
   real(real64),           intent(in), optional         :: color(3)       !< Colour without a scalar `[r, g, b]`.
   logical,                intent(in), optional         :: edges          !< Draw the triangles' edges (default false).
   logical,                intent(in), optional         :: flat           !< Flat shading (default false: smooth).
   integer(int32),         intent(out), optional        :: stat           !< Status.
   integer(int32)                                       :: mesh           !< Mesh id.
   endfunction v3d_triangles

   module recursive function v3d_quads(self, xyz, quad, scalar, cell_scalar, colormap, color, edges, flat, stat) result(mesh)
   !< Add a mesh of quadrilaterals `quad(4, nq)` (vertices from 1, in order around each), each drawn as two triangles;
   !< as `triangles` otherwise. A picked element is a quad.
   class(view3d_object),   intent(in)                   :: self           !< View.
   real(real64),           intent(in),         target   :: xyz(:,:)       !< Vertices, `xyz(3, nv)`.
   integer(int32),         intent(in),         target   :: quad(:,:)      !< Quads, `quad(4, nq)`.
   real(real64),           intent(in), optional, target :: scalar(:)      !< A value per vertex.
   real(real64),           intent(in), optional, target :: cell_scalar(:) !< A value per quad.
   character(len=*),       intent(in), optional         :: colormap       !< Colormap name (default `'cividis'`).
   real(real64),           intent(in), optional         :: color(3)       !< Colour without a scalar `[r, g, b]`.
   logical,                intent(in), optional         :: edges          !< Draw the quads' edges (default false).
   logical,                intent(in), optional         :: flat           !< Flat shading (default false).
   integer(int32),         intent(out), optional        :: stat           !< Status.
   integer(int32)                                       :: mesh           !< Mesh id.
   endfunction v3d_quads

   module recursive function v3d_surface(self, xyz, scalar, cell_scalar, colormap, color, edges, flat, stat) result(mesh)
   !< Add a structured surface: node `(i, j)` at `xyz(:, i, j)`, cells between neighbouring nodes (a grid's face, a
   !< body's patch). `scalar(ni, nj)` per node, or `cell_scalar(ni-1, nj-1)` per cell; `edges` draws the grid lines. A
   !< picked element is the cell `i + (j - 1) * (ni - 1)`. As `triangles` otherwise.
   class(view3d_object),   intent(in)                   :: self             !< View.
   real(real64),           intent(in),         target   :: xyz(:,:,:)       !< Nodes, `xyz(3, ni, nj)`.
   real(real64),           intent(in), optional, target :: scalar(:,:)      !< A value per node, `(ni, nj)`.
   real(real64),           intent(in), optional, target :: cell_scalar(:,:) !< A value per cell, `(ni-1, nj-1)`.
   character(len=*),       intent(in), optional         :: colormap         !< Colormap name (default `'cividis'`).
   real(real64),           intent(in), optional         :: color(3)         !< Colour without a scalar.
   logical,                intent(in), optional         :: edges            !< Draw the grid lines (default false).
   logical,                intent(in), optional         :: flat             !< Flat shading (default false).
   integer(int32),         intent(out), optional        :: stat             !< Status.
   integer(int32)                                       :: mesh             !< Mesh id.
   endfunction v3d_surface

   module recursive function v3d_lines(self, xyz, seg, scalar, cell_scalar, colormap, color, stat) result(mesh)
   !< Add lines, one pixel wide: the segments `seg(2, ns)` (vertices from 1), or without `seg` the polyline through the
   !< points in order. Coloured by `scalar` per point, `cell_scalar` per segment, or `color` (default light grey).
   !< Lines are not picked and do not hide what is behind them. As `triangles` otherwise.
   class(view3d_object),   intent(in)                   :: self           !< View.
   real(real64),           intent(in),         target   :: xyz(:,:)       !< Points, `xyz(3, np)`.
   integer(int32),         intent(in), optional, target :: seg(:,:)       !< Segments, `seg(2, ns)`.
   real(real64),           intent(in), optional, target :: scalar(:)      !< A value per point.
   real(real64),           intent(in), optional, target :: cell_scalar(:) !< A value per segment.
   character(len=*),       intent(in), optional         :: colormap       !< Colormap name (default `'cividis'`).
   real(real64),           intent(in), optional         :: color(3)       !< Colour without a scalar `[r, g, b]`.
   integer(int32),         intent(out), optional        :: stat           !< Status.
   integer(int32)                                       :: mesh           !< Mesh id.
   endfunction v3d_lines

   module recursive subroutine v3d_set_mesh(self, mesh, scalar, cell_scalar, no_scalar, colormap, vmin, vmax, auto_range, color, &
                                 edges, edge_color, flat, visible, stat)
   !< Change a mesh: its scalar (per vertex, per cell, or none), colormap, range (`vmin`, `vmax` together, or
   !< `auto_range`: the data's), colour, edges and their colour, shading, visibility. Arguments absent: unchanged. For
   !< a structured surface, pass its scalar as a contiguous array of `ni*nj` (or `(ni-1)*(nj-1)`) values. Statuses:
   !< `FIG_ERR_ARGUMENT` for an unknown mesh, a colormap name or a scalar size, `vmax <= vmin` or one of them alone.
   class(view3d_object), intent(in)                   :: self           !< View.
   integer(int32),       intent(in)                   :: mesh           !< Mesh id.
   real(real64),         intent(in), optional, target :: scalar(:)      !< A value per vertex (node).
   real(real64),         intent(in), optional, target :: cell_scalar(:) !< A value per cell.
   logical,              intent(in), optional         :: no_scalar      !< True: no scalar (the mesh's colour).
   character(len=*),     intent(in), optional         :: colormap       !< Colormap name.
   real(real64),         intent(in), optional         :: vmin           !< The scalar mapped to the map's start.
   real(real64),         intent(in), optional         :: vmax           !< ... to its end.
   logical,              intent(in), optional         :: auto_range     !< True: the data's range (the default).
   real(real64),         intent(in), optional, target :: color(3)       !< Colour `[r, g, b]` in [0, 1].
   logical,              intent(in), optional         :: edges          !< Draw the edges.
   real(real64),         intent(in), optional, target :: edge_color(3)  !< Edges' colour (default near black).
   logical,              intent(in), optional         :: flat           !< Flat shading.
   logical,              intent(in), optional         :: visible        !< Drawn (default true).
   integer(int32),       intent(out), optional        :: stat           !< Status.
   endsubroutine v3d_set_mesh

   module recursive subroutine v3d_remove(self, mesh, stat)
   !< Remove a mesh (the program's arrays are not touched). Status: `FIG_ERR_ARGUMENT` for an unknown mesh.
   class(view3d_object), intent(in)            :: self !< View.
   integer(int32),       intent(in)            :: mesh !< Mesh id.
   integer(int32),       intent(out), optional :: stat !< Status.
   endsubroutine v3d_remove

   module recursive subroutine v3d_clear(self, stat)
   !< Remove every mesh.
   class(view3d_object), intent(in)            :: self !< View.
   integer(int32),       intent(out), optional :: stat !< Status.
   endsubroutine v3d_clear

   module recursive subroutine v3d_changed(self, mesh, stat)
   !< The data of `mesh` (absent: of every mesh) changed in place: its normals, range and connectivity checks are
   !< derived again, and the view is rendered at the next draw. Status: `FIG_ERR_ARGUMENT` for an unknown mesh or a
   !< connectivity index now out of range.
   class(view3d_object), intent(in)            :: self !< View.
   integer(int32),       intent(in),  optional :: mesh !< Mesh id.
   integer(int32),       intent(out), optional :: stat !< Status.
   endsubroutine v3d_changed

   module recursive subroutine v3d_set_camera(self, target, distance, azimuth, elevation, fov, stat)
   !< Set the camera: it looks at `target` from `distance` away, from the direction given by `azimuth` (around z, from
   !< +x toward +y) and `elevation` (above the x-y plane, in [-90, 90]), with a vertical field of view `fov`; z is up.
   !< Absent arguments are unchanged (a camera never set is first fitted to the meshes). Statuses: `FIG_ERR_ARGUMENT`
   !< for `distance <= 0`, `fov` outside (0, 180) or `elevation` outside [-90, 90].
   class(view3d_object), intent(in)            :: self      !< View.
   real(real64),         intent(in),  optional :: target(3) !< The point looked at [world units].
   real(real64),         intent(in),  optional :: distance  !< From the target [world units].
   real(real64),         intent(in),  optional :: azimuth   !< [degrees].
   real(real64),         intent(in),  optional :: elevation !< [degrees].
   real(real64),         intent(in),  optional :: fov       !< Vertical field of view [degrees] (default 30).
   integer(int32),       intent(out), optional :: stat      !< Status.
   endsubroutine v3d_set_camera

   module recursive subroutine v3d_get_camera(self, target, distance, azimuth, elevation, fov, stat)
   !< Read the camera (as `set_camera` describes it; a camera never set is first fitted to the meshes).
   class(view3d_object), intent(in)            :: self      !< View.
   real(real64),         intent(out), optional :: target(3) !< The point looked at.
   real(real64),         intent(out), optional :: distance  !< From the target.
   real(real64),         intent(out), optional :: azimuth   !< [degrees], in [-180, 180].
   real(real64),         intent(out), optional :: elevation !< [degrees].
   real(real64),         intent(out), optional :: fov       !< [degrees].
   integer(int32),       intent(out), optional :: stat      !< Status.
   endsubroutine v3d_get_camera

   module recursive subroutine v3d_fit(self, stat)
   !< Aim at the centre of the visible meshes' bounding box, from the distance at which their bounding sphere fills the
   !< view (the direction is kept). Also on a double click in the view.
   class(view3d_object), intent(in)            :: self !< View.
   integer(int32),       intent(out), optional :: stat !< Status.
   endsubroutine v3d_fit

   module recursive subroutine v3d_view(self, name, stat)
   !< A standard view, fitted: `'+x'` puts the eye on the +x side looking toward -x (z up), likewise `'-x'`, `'+y'`,
   !< `'-y'`; `'+z'` looks down with x right and y up, `'-z'` looks up with x right. Status: `FIG_ERR_ARGUMENT` for
   !< another name.
   class(view3d_object), intent(in)            :: self !< View.
   character(len=*),     intent(in)            :: name !< `'+x'`, `'-x'`, `'+y'`, `'-y'`, `'+z'` or `'-z'`.
   integer(int32),       intent(out), optional :: stat !< Status.
   endsubroutine v3d_view

   module recursive subroutine v3d_orbit(self, azimuth, elevation, stat)
   !< Turn the camera around its target by `azimuth` and `elevation` [degrees] (the elevation is kept in [-90, 90]); as
   !< a drag with the left button in the view.
   class(view3d_object), intent(in)            :: self      !< View.
   real(real64),         intent(in)            :: azimuth   !< Change of azimuth [degrees].
   real(real64),         intent(in),  optional :: elevation !< Change of elevation [degrees] (default 0).
   integer(int32),       intent(out), optional :: stat      !< Status.
   endsubroutine v3d_orbit

   module recursive subroutine v3d_pan(self, right, up, stat)
   !< Move the camera and its target along the screen's right and up directions [world units]; as a drag with the
   !< right or middle button (or shift and the left one) in the view.
   class(view3d_object), intent(in)            :: self  !< View.
   real(real64),         intent(in)            :: right !< Along the screen's right [world units].
   real(real64),         intent(in)            :: up    !< Along the screen's up [world units].
   integer(int32),       intent(out), optional :: stat  !< Status.
   endsubroutine v3d_pan

   module recursive subroutine v3d_zoom(self, factor, stat)
   !< Divide the camera's distance by `factor` (> 1 closer); the wheel in the view zooms by 1.1 per step. Status:
   !< `FIG_ERR_ARGUMENT` for `factor <= 0`.
   class(view3d_object), intent(in)            :: self   !< View.
   real(real64),         intent(in)            :: factor !< Zoom factor.
   integer(int32),       intent(out), optional :: stat   !< Status.
   endsubroutine v3d_zoom

   module recursive subroutine v3d_clip(self, normal, point, stat)
   !< Add a clipping plane through `point`: what lies where `(x - point) . normal >= 0` is kept, the rest is cut away
   !< (surfaces cut exactly per pixel, lines per segment). At most 6 planes. Status: `FIG_ERR_ARGUMENT` for a seventh
   !< plane or a zero normal.
   class(view3d_object), intent(in)            :: self      !< View.
   real(real64),         intent(in)            :: normal(3) !< Towards the part kept.
   real(real64),         intent(in)            :: point(3)  !< A point of the plane [world units].
   integer(int32),       intent(out), optional :: stat      !< Status.
   endsubroutine v3d_clip

   module recursive subroutine v3d_unclip(self, stat)
   !< Remove every clipping plane.
   class(view3d_object), intent(in)            :: self !< View.
   integer(int32),       intent(out), optional :: stat !< Status.
   endsubroutine v3d_unclip

   module recursive subroutine v3d_draw(self, id, width, height, stat)
   !< Draw the view as a widget at the cursor, inside a window: `width` x `height` pixels (0: the available region;
   !< negative: up to that distance from its edge). It is rendered only when something changed since the last draw.
   !< The mouse in the view: left drag orbits, right or middle drag (or shift and left) pans, the wheel zooms, a double
   !< click fits. While the user moves the camera, the view is rendered at half resolution (unless `init`'s
   !< `fast_moves=.false.`), until the button is released or a frame has no wheel step. Modes: the same pixels in every
   !< mode; in remote mode each render is sent to the browser as a texture: JPEG while the camera moves, exact once it
   !< is still (`init_remote`'s `lossy`). Statuses: `FIG_ERR_STATE` before `init` and from a task.
   class(view3d_object), intent(in)            :: self   !< View.
   character(len=*),     intent(in)            :: id     !< Widget id (unique in the window).
   real(real64),         intent(in),  optional :: width  !< Width [pixels] (default 0: the available width).
   real(real64),         intent(in),  optional :: height !< Height [pixels] (default 0: the available height).
   integer(int32),       intent(out), optional :: stat   !< Status.
   endsubroutine v3d_draw

   module recursive function v3d_pick(self, x, y, mesh, element, point, stat) result(hit)
   !< The element under the pixel `(x, y)` of the view (from its top-left corner) in the last render: true if a
   !< surface is there, with its mesh id, its element (triangle, quad or cell, from 1) and the point hit [world units].
   class(view3d_object), intent(in)            :: self     !< View.
   real(real64),         intent(in)            :: x        !< Abscissa from the view's left [pixels].
   real(real64),         intent(in)            :: y        !< Ordinate from the view's top [pixels].
   integer(int32),       intent(out)           :: mesh     !< Mesh id (0: none).
   integer(int64),       intent(out)           :: element  !< Element (0: none).
   real(real64),         intent(out), optional :: point(3) !< The point hit.
   integer(int32),       intent(out), optional :: stat     !< Status.
   logical                                     :: hit      !< A surface is there.
   endfunction v3d_pick

   module recursive function v3d_hovered(self, mesh, element, point, stat) result(hit)
   !< The element under the mouse in the last `draw` (false when the mouse is not over a surface of the view).
   class(view3d_object), intent(in)            :: self     !< View.
   integer(int32),       intent(out)           :: mesh     !< Mesh id (0: none).
   integer(int64),       intent(out)           :: element  !< Element (0: none).
   real(real64),         intent(out), optional :: point(3) !< The point under the mouse.
   integer(int32),       intent(out), optional :: stat     !< Status.
   logical                                     :: hit      !< An element is hovered.
   endfunction v3d_hovered

   module recursive function v3d_clicked(self, mesh, element, point, stat) result(hit)
   !< The element clicked (left button pressed and released without dragging) in the last `draw`: true in that frame.
   class(view3d_object), intent(in)            :: self     !< View.
   integer(int32),       intent(out)           :: mesh     !< Mesh id (0: none).
   integer(int64),       intent(out)           :: element  !< Element (0: none).
   real(real64),         intent(out), optional :: point(3) !< The point clicked.
   integer(int32),       intent(out), optional :: stat     !< Status.
   logical                                     :: hit      !< An element was clicked.
   endfunction v3d_clicked

   module recursive subroutine v3d_image(self, rgba, stat)
   !< The pixels of the last render, `rgba(4, width, height)` (as `texture_object%update` takes them; half the view's
   !< size if it was rendered while moving), unallocated before the first render.
   class(view3d_object),       intent(in)            :: self        !< View.
   integer(int8), allocatable, intent(out), target   :: rgba(:,:,:) !< Pixels.
   integer(int32),             intent(out), optional :: stat        !< Status.
   endsubroutine v3d_image

   module recursive subroutine v3d_render_info(self, count, milliseconds, width, height, half, cache_bytes, stat)
   !< The renders so far, the last one's time [ms] and size [pixels], whether it was at half resolution, and the bytes
   !< the per-render caches hold (64 a vertex, and the bands' triangle lists; freed after 30 draws without a render).
   class(view3d_object), intent(in)            :: self         !< View.
   integer(int32),       intent(out), optional :: count        !< Renders since `init`.
   real(real64),         intent(out), optional :: milliseconds !< The last render's time [ms].
   integer(int32),       intent(out), optional :: width        !< Its width [pixels].
   integer(int32),       intent(out), optional :: height       !< Its height [pixels].
   logical,              intent(out), optional :: half         !< At half resolution (the camera was moving).
   integer(int64),       intent(out), optional :: cache_bytes  !< The per-render caches' bytes.
   integer(int32),       intent(out), optional :: stat         !< Status.
   endsubroutine v3d_render_info

   module recursive subroutine v3d_view_cube(self, size, corner, stat)
   !< A view cube (ImGuizmo's `ViewManipulate`) in a corner of the view, drawn over its image: call it after `draw`,
   !< in the same window and frame. A click on a face turns the camera to look at it (the eye on that side), a click on
   !< an edge or a corner between the faces it touches, over 40 frames; a drag on the cube orbits the camera. The
   !< camera's target and distance are kept. The faces take the gizmos' axis colours: red the two of x, green of y,
   !< blue of z. While the pointer is over the cube, the view does not take the mouse. Polled: the camera changes, as
   !< `get_camera` reads. Statuses: `FIG_ERR_STATE` if the view was not drawn in this frame and window, outside a
   !< frame and from a task; `FIG_ERR_ARGUMENT` for a size not above 0 or an unknown corner. The same in every mode.
   class(view3d_object), intent(in)            :: self   !< View.
   real(real64),         intent(in),  optional :: size   !< Side [pixels] (default 96; at most the view's).
   character(len=*),     intent(in),  optional :: corner !< `'top-right'` (default), `'top-left'`, `'bottom-right'`,
                                                         !< `'bottom-left'`.
   integer(int32),       intent(out), optional :: stat   !< Status.
   endsubroutine v3d_view_cube

   module recursive function v3d_gizmo(self, id, matrix, mode, space, snap, stat) result(changed)
   !< A gizmo (ImGuizmo's `Manipulate`) moving `matrix`, drawn over the view's image at the point the matrix places:
   !< call it after `draw`, in the same window and frame, once a frame for as long as the gizmo is shown. `mode`
   !< `'translate'` shows three arrows (along an axis) and three squares (in a plane), `'rotate'` three circles (about
   !< an axis) and one facing the eye, `'scale'` three handles; `space` `'world'` orients them along the world's axes,
   !< `'local'` along the matrix's own (scale is always local). `snap` rounds the motion of a drag to a step: world
   !< units, degrees or a scale step. True on the frames the user moved it, with `matrix` updated; untouched on the
   !< others. While the pointer is over a handle (from the frame after it reaches it) or a drag goes on, the view does
   !< not take the mouse. `matrix` is column-major as the view's (`view_matrix`): `matrix(1:3, 1:3)` the rotation and
   !< scale, `matrix(1:3, 4)` the translation, `matrix(4, :)` = (0, 0, 0, 1); a clipping plane at `matrix(1:3, 4)` with
   !< normal `matrix(1:3, 3)` follows it (`unclip`, then `clip`). ImGuizmo works in single precision: a moved matrix is
   !< rounded to real32 relative to the camera's target (about 1e-7 of the scene's size). Statuses: `FIG_ERR_STATE` if
   !< the view was not drawn in this frame and window, outside a frame and from a task; `FIG_ERR_ARGUMENT` for an
   !< unknown mode or space, a snap not above 0, a matrix not finite or whose last row is not (0, 0, 0, 1). The same in
   !< every mode.
   class(view3d_object), intent(in)            :: self         !< View.
   character(len=*),     intent(in)            :: id           !< Gizmo id (unique in the window).
   real(real64),         intent(inout)         :: matrix(4,4)  !< The placement moved [world units].
   character(len=*),     intent(in),  optional :: mode         !< `'translate'` (default), `'rotate'`, `'scale'`.
   character(len=*),     intent(in),  optional :: space        !< `'world'` (default), `'local'`.
   real(real64),         intent(in),  optional :: snap         !< Step of a drag [world units, degrees or factor].
   integer(int32),       intent(out), optional :: stat         !< Status.
   logical                                     :: changed      !< The user moved the gizmo on this frame.
   endfunction v3d_gizmo

   module recursive subroutine v3d_view_matrix(self, m, stat)
   !< The camera's view matrix: world to eye coordinates, column-major 4x4 with column vectors (OpenGL's convention,
   !< and ImGuizmo's): `m(1:3, 1:3)` the rotation, whose rows are the screen's right, up and the direction from the
   !< target to the eye, `m(1:3, 4)` the translation; the eye looks down its -z. As the camera is now (`set_camera`,
   !< `orbit`, a view cube); a camera never set is first fitted to the meshes.
   class(view3d_object), intent(in)            :: self   !< View.
   real(real64),         intent(out)           :: m(4,4) !< View matrix.
   integer(int32),       intent(out), optional :: stat   !< Status.
   endsubroutine v3d_view_matrix

   module recursive subroutine v3d_projection_matrix(self, m, stat)
   !< The camera's perspective projection: eye to clip coordinates, column-major 4x4 (OpenGL's convention: clip z in
   !< [-w, w], `m(4, 3)` = -1), for the view's size at its last `draw` (1 x 1 before the first) and its vertical field
   !< of view; the near and far planes enclose the visible meshes' bounding sphere, so they change with the meshes and
   !< the camera. The image is `projection_matrix * view_matrix` applied to world points.
   class(view3d_object), intent(in)            :: self   !< View.
   real(real64),         intent(out)           :: m(4,4) !< Projection matrix.
   integer(int32),       intent(out), optional :: stat   !< Status.
   endsubroutine v3d_projection_matrix

   module function view3d_handle(self) result(handle)
   !< The view's native handle (0: none): for the Fortran path's gizmos and their side-by-side tests (szaghi/figure#15
   !< P14), not part of FIGURE's API (`figure` does not export it).
   type(view3d_object), intent(in) :: self   !< View.
   integer(c_int)                  :: handle !< Handle.
   endfunction view3d_handle
endinterface
endmodule figure_view3d
