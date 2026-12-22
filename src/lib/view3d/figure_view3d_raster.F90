!< figure_view3d_raster, the 3-D view's software rasterizer, camera and picking in Fortran (native/figure_view3d.cpp's).
module figure_view3d_raster
!< figure_view3d_raster, the 3-D view's software rasterizer, camera and picking in Fortran (native/figure_view3d.cpp's).
!<
!< szaghi/figure#15 G3 (step 05). Everything of native/figure_view3d.cpp that does not touch Dear ImGui, statement by
!< statement, so that the same scene gives the same pixels to the bit: the data (a view, its meshes read in place, the
!< derived triangles, segments, normals, bounding box and scalar range), the camera's matrices (libm's functions, as the
!< C++ calls them), the colours (the Fortran path's colormap registry, figure_plot_colormaps), and a render:
!<
!<   1. transform: each visible mesh's vertices to clip space (`real64` arithmetic rounded to `real32`, as the C++), a
!<      colour and a two-sided headlight term, projected to fixed point (1/16 pixel, `lrintf`);
!<   2. triangles: rejected or clipped (the near plane and a guard band, in clip space), rasterized by exact integer
!<      edge functions with the top-left rule, a `real32` z-buffer and an id buffer, the clipping planes per pixel;
!<   3. segments: clipped, one pixel wide, depth-tested with a bias.
!<
!< The work is shared out over the view's `threads` (at most the render's rows) as the C++'s `parallel`: SDL threads
!< made for each phase (figure_os_sdl), the caller doing part 0: the vertex ranges; with more than one thread, the bins
!< (thread k's contiguous range of elements into its own lists, `std::vector`'s growth and shrink rules, so that
!< `v3_cache_bytes`, `render_info`'s `cache_bytes`, is the C++'s) and the blocks of 16 rows, taken from one atomic
!< counter, each drawn from its bins. The picture does not depend on the threads. The per-render caches are freed after
!< 30 draws without a render (`v3_release_caches`, by the caller).
!<
!< Not reproduced: a total of more than 2**31 - 1 elements of one kind (the C++ bins up to 2**32 - 1; here such a scene
!< is drawn without bins, the same pixels, other cache bytes).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_funloc, &
                                        c_int, c_int32_t, c_loc, c_long, c_null_ptr, c_ptr, c_signed_char
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real32, real64
use, intrinsic :: ieee_arithmetic, only : ieee_is_finite, ieee_positive_inf, ieee_value
use figure_os_sdl, only : sdl_atomic_int, os_begin_thread, os_cstr, os_end_thread, SDL_CompareAndSwapAtomicInt, &
                          SDL_CreateProperties, SDL_CreateThreadWithPropertiesRuntime, SDL_DestroyProperties,    &
                          SDL_GetAtomicInt, SDL_SetAtomicInt, SDL_SetPointerProperty, SDL_SetStringProperty,       &
                          SDL_WaitThread, SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER,                           &
                          SDL_PROP_THREAD_CREATE_NAME_STRING, SDL_PROP_THREAD_CREATE_USERDATA_POINTER

implicit none
private
public :: v3_vtx, v3_list, v3_list_row, v3_bins, v3_mesh, v3_mesh_slot, v3_plane, v3_pick, v3_view
public :: v3_fail, v3_derive, v3_cells_of, v3_fit, v3_aspect, v3_view_projection, v3_render, v3_pick_at
public :: v3_cache_bytes, v3_release_caches, v3_basis, v3_cmap_check, v3_cmap_table, v3_cmap_generation
public :: c_tan, c_pow, c_remainder
public :: K_TRIANGLES, K_QUADS, K_SURFACE, K_LINES, MAX_PLANES, MAX_THREADS, IDLE_RELEASE, DEG

integer(int32), parameter :: K_TRIANGLES = 0_int32 !< Mesh kinds: triangles.
integer(int32), parameter :: K_QUADS     = 1_int32 !< Quads.
integer(int32), parameter :: K_SURFACE   = 2_int32 !< Structured surface.
integer(int32), parameter :: K_LINES     = 3_int32 !< Lines.
integer(int32), parameter :: MAX_PLANES = 6_int32       !< Clipping planes.
integer(int32), parameter :: MAX_THREADS = 16_int32     !< Threads of a view.
real(real64),   parameter :: PI = 3.14159265358979323846_real64 !< Pi.
real(real64),   parameter :: DEG = PI / 180.0_real64    !< Degrees to radians.
integer(int32), parameter :: IDLE_RELEASE = 30_int32    !< Draws without a render after which the caches are freed.

type :: v3_vtx
   !< A transformed vertex (`vtx_t`). No default initialization: a local vertex (a clipped polygon's ten) would be set
   !< at every call; the per-render cache is zeroed once when allocated (`VTX0`, as `std::vector::resize` does).
   real(real32)   :: cx, cy, cz, cw !< Clip space.
   real(real32)   :: r, g, b        !< Base colour [0, 255].
   real(real32)   :: l              !< Light.
   real(real32)   :: wx, wy, wz     !< World (clipping planes).
   integer(int32) :: code           !< Outside which clip-space planes (bits).
   integer(int32) :: x, y           !< Screen position [1/16 pixel].
   real(real32)   :: sz, iw         !< NDC depth, 1/w.
endtype v3_vtx


type :: v3_list
   !< A list of element numbers (`std::vector<uint32_t>`: its size and capacity as libstdc++ grows them).
   integer(int32), allocatable :: e(:)          !< Elements (the capacity's room).
   integer(int64)              :: n = 0_int64   !< Size.
   integer(int64)              :: cap = 0_int64 !< Capacity.
endtype v3_list

type :: v3_list_row
   !< A binning thread's lists, one per block.
   type(v3_list), allocatable :: b(:) !< Lists (0-based blocks at 1..).
endtype v3_list_row

type :: v3_bins
   !< The elements of the visible meshes sorted to blocks of rows (`bins_t`).
   integer(int32), allocatable    :: mesh_of(:) !< A numbered mesh's position in the view's list.
   integer(int64), allocatable    :: first(:)   !< Its first element's number (one more entry: the total).
   integer(int32)                 :: nm = 0_int32 !< Meshes numbered.
   type(v3_list_row), allocatable :: k(:)       !< Lists per binning thread.
endtype v3_bins

type :: v3_mesh
   !< A mesh (`mesh_t`): the program's arrays by address, the derived data, the per-render vertices.
   integer(int32)                       :: id = 0_int32               !< Id.
   integer(int32)                       :: kind = K_TRIANGLES          !< Kind.
   real(real64),   pointer, contiguous  :: xyz(:) => null()           !< Coordinates, 3 per vertex.
   integer(int64)                       :: nv = 0_int64               !< Vertices.
   integer(int32), pointer, contiguous  :: conn(:) => null()          !< Connectivity (from 1).
   logical                              :: has_conn = .false.         !< Connectivity given.
   integer(int64)                       :: ncell = 0_int64            !< Cells.
   integer(int32)                       :: ni = 0_int32, nj = 0_int32 !< A surface's nodes.
   real(real64),   pointer, contiguous  :: scalar(:) => null()        !< Scalar.
   logical                              :: has_scalar = .false.       !< Scalar given.
   integer(int64)                       :: nscalar = 0_int64          !< Its values.
   logical                              :: on_cells = .false.         !< Per cell.
   character(len=:), allocatable        :: colormap                   !< Colormap name.
   real(real32)                         :: table(3, 0:255) = 0.0_real32 !< Its 256 colours.
   logical                              :: table_ok = .false.         !< The table loaded.
   logical                              :: auto_range = .true.        !< The data's range.
   real(real64)                         :: vmin = 0.0_real64, vmax = 1.0_real64 !< Range in effect.
   real(real32)                         :: color(3) = 200.0_real32    !< Colour without a scalar.
   logical                              :: edges = .false.            !< Edges drawn.
   real(real32)                         :: edge_color(3) = 20.0_real32 !< Their colour.
   logical                              :: flat = .false.             !< Flat shading.
   logical                              :: visible = .true.           !< Drawn.
   integer(int32), allocatable          :: tri(:)                     !< Triangles, 0-based, 3 each.
   integer(int64)                       :: ntri = 0_int64             !< Triangles.
   integer(int32), allocatable          :: seg(:)                     !< Segments, 0-based, 2 each.
   integer(int64)                       :: nseg = 0_int64             !< Segments.
   integer(int32), allocatable          :: seg_cell(:)                !< A line segment's cell (0-based).
   real(real32),   allocatable          :: nrm(:)                     !< Vertex normals.
   integer(int64)                       :: nnrm = 0_int64             !< Their values (0: none).
   real(real64)                         :: lo(3) = 0.0_real64, hi(3) = 0.0_real64 !< Bounding box.
   real(real64)                         :: dmin = 0.0_real64, dmax = 1.0_real64   !< The scalar's range.
   type(v3_vtx),   allocatable          :: sv(:)                      !< Per-render vertices.
   integer(int32)                       :: base = 0_int32             !< First id of its triangles.
endtype v3_mesh

type :: v3_mesh_slot
   !< A mesh of a view's list (records never move).
   type(v3_mesh), pointer :: m => null() !< Mesh.
endtype v3_mesh_slot

type :: v3_plane
   !< A clipping plane: n . x >= c kept.
   real(real64) :: n(3) = 0.0_real64 !< Normal.
   real(real64) :: c = 0.0_real64    !< Offset.
endtype v3_plane

type :: v3_pick
   !< A pick.
   integer(int32) :: hit = 0_int32, mesh = 0_int32 !< Hit, mesh id.
   integer(int64) :: element = 0_int64             !< Element (from 1).
   real(real64)   :: point(3) = 0.0_real64         !< Point.
endtype v3_pick

type :: v3_view
   !< A view (`view_t`).
   integer(int32)                  :: threads = 1_int32           !< Threads.
   logical                         :: fast_moves = .true.         !< Half resolution while moving.
   logical                         :: lighting = .true.           !< Lighting.
   logical                         :: own_background = .false.    !< Background given.
   real(real32)                    :: background(3) = 0.0_real32  !< Background [0, 255].
   type(v3_mesh_slot), allocatable :: meshes(:)                   !< Meshes (the first nmesh).
   integer(int32)                  :: nmesh = 0_int32             !< Meshes.
   integer(int32)                  :: next_mesh = 1_int32         !< Next mesh id.
   real(real64)                    :: target(3) = 0.0_real64      !< Camera's target.
   real(real64)                    :: distance = 1.0_real64       !< ... distance.
   real(real64)                    :: azimuth = -60.0_real64      !< ... azimuth [degrees].
   real(real64)                    :: elevation = 25.0_real64     !< ... elevation [degrees].
   real(real64)                    :: fov = 30.0_real64           !< ... field of view [degrees].
   logical                         :: camera_set = .false.        !< Set (else fitted at the first render).
   type(v3_plane)                  :: planes(MAX_PLANES)          !< Clipping planes.
   integer(int32)                  :: nplanes = 0_int32           !< ... in use.
   logical                         :: dirty = .true.              !< To render.
   integer(int32)                  :: idle_draws = 0_int32        !< Draws since the last render.
   type(v3_bins)                   :: tbins, sbins                !< Triangles', segments' bins.
   integer(int32)                  :: rw = 0_int32, rh = 0_int32  !< The last render's size.
   logical                         :: half = .false.              !< ... at half resolution.
   integer(int32)                  :: vw = 0_int32, vh = 0_int32  !< The widget's size.
   integer(int8),  allocatable     :: rgba(:)                     !< Pixels.
   real(real32),   allocatable     :: depth(:)                    !< Depth.
   integer(int32), allocatable     :: ids(:)                      !< Triangle ids.
   real(real64)                    :: mvp(16) = 0.0_real64        !< Projection times view.
   real(real64)                    :: inv(16) = 0.0_real64        !< Its inverse.
   integer(int32), allocatable     :: bases(:,:)                  !< (first id, mesh position) of the meshes drawn.
   integer(int32)                  :: nbases = 0_int32            !< ... in use.
   integer(int32)                  :: renders = 0_int32           !< Renders.
   real(real64)                    :: ms = 0.0_real64             !< The last one's time [ms].
   integer(int64)                  :: tex_full = 0_int64, tex_half = 0_int64 !< Textures.
   integer(int32)                  :: tex_full_w = 0_int32, tex_full_h = 0_int32 !< ... sizes.
   integer(int32)                  :: tex_half_w = 0_int32, tex_half_h = 0_int32 !< ...
   type(v3_pick)                   :: hovered, clicked            !< Picks of the last draw.
   logical                         :: moving = .false.            !< Moving.
   integer(int32)                  :: colormaps = 0_int32         !< The registry's generation at the last loads.
   real(real32)                    :: image_pos(2) = 0.0_real32   !< The image's corner at the last draw.
   integer(int32)                  :: image_frame = -1_int32      !< ... its frame.
   integer(int32)                  :: image_window = 0_int32      !< ... its window.
   real(real32)                    :: cube_min(2) = 0.0_real32    !< The view cube's rectangle.
   real(real32)                    :: cube_max(2) = 0.0_real32    !< ...
   integer(int32)                  :: cube_frame = -10_int32      !< Its last frame.
   integer(int32)                  :: overlay_frame = -10_int32   !< The last frame of an overlay hovered or used.
   logical                         :: cube_moved = .false.        !< The cube turned the camera.
endtype v3_view

type :: frame_t
   !< What every block needs (`frame_t`).
   integer(int32) :: w = 0_int32, h = 0_int32 !< Size.
   real(real32)   :: eye(3) = 0.0_real32      !< The eye's direction.
   logical        :: lighting = .false.       !< Lighting.
   logical        :: half = .false.           !< Moving (no grid lines).
   integer(int32) :: np = 0_int32             !< Clipping planes.
   type(v3_plane) :: planes(MAX_PLANES)       !< ...
   real(real32)   :: bg_inf = 0.0_real32      !< +infinity.
   integer(int8)  :: bg(4) = 0_int8           !< Background bytes.
endtype frame_t

type :: job_t
   !< A render's work shared out over threads (`parallel`): one phase at a time.
   type(v3_view), pointer :: v => null()        !< View.
   type(frame_t)          :: fr                 !< Frame.
   integer(int32)         :: phase = 0_int32    !< 1 transform, 2 binning, 3 the blocks.
   integer(int32)         :: nt = 1_int32       !< The render's threads (the vertex ranges, the binning threads).
   logical                :: segments = .false. !< Binning the segments (else the triangles).
   integer(int32)         :: rows = 0_int32     !< Rows per block.
   integer(int32)         :: nb = 0_int32       !< Blocks.
   logical                :: binned = .false.   !< The blocks drawn from the bins.
   type(sdl_atomic_int)   :: next               !< The next block to draw (the only value the threads share).
endtype job_t

type :: part_t
   !< A thread's part of a job.
   type(job_t), pointer :: job => null() !< Job.
   integer(int32)       :: i = 0_int32   !< Part (0: the caller's).
endtype part_t

interface
   function c_cos(x) result(r) bind(C, name='cos')
   !< libm's cos.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: r !< Result.
   endfunction c_cos

   function c_sin(x) result(r) bind(C, name='sin')
   !< libm's sin.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: r !< Result.
   endfunction c_sin

   function c_tan(x) result(r) bind(C, name='tan')
   !< libm's tan.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: r !< Result.
   endfunction c_tan

   function c_atan(x) result(r) bind(C, name='atan')
   !< libm's atan.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: r !< Result.
   endfunction c_atan

   function c_pow(x, y) result(r) bind(C, name='pow')
   !< libm's pow.
   import :: c_double
   implicit none
   real(c_double), value :: x, y !< Arguments.
   real(c_double)        :: r    !< Result.
   endfunction c_pow

   function c_remainder(x, y) result(r) bind(C, name='remainder')
   !< libm's remainder.
   import :: c_double
   implicit none
   real(c_double), value :: x, y !< Arguments.
   real(c_double)        :: r    !< Result.
   endfunction c_remainder

   function c_lrintf(x) result(r) bind(C, name='lrintf')
   !< libm's lrintf (the current rounding: to nearest, ties to even).
   import :: c_float, c_long
   implicit none
   real(c_float), value :: x !< Argument.
   integer(c_long)      :: r !< Result.
   endfunction c_lrintf

   function c_lroundf(x) result(r) bind(C, name='lroundf')
   !< libm's lroundf (ties away from zero).
   import :: c_float, c_long
   implicit none
   real(c_float), value :: x !< Argument.
   integer(c_long)      :: r !< Result.
   endfunction c_lroundf
endinterface

interface
   module recursive function v3_fail(status, message) result(s)
   !< A failure: its message set (`fail`).
   integer(c_int),   intent(in) :: status  !< Status.
   character(len=*), intent(in) :: message !< Message.
   integer(c_int)               :: s       !< Status.
   endfunction v3_fail

   module recursive function v3_cmap_check(name, rgb) result(status)
   !< A colormap of the Fortran path's registry by name: FIG_OK, its 256 colours (when `rgb` is present) sampled at k /
   !< 255 in `real32` (the packed colour's bytes); `FIG_ERR_ARGUMENT` for an unknown name, `fig_colormap`'s message set.
   character(len=*), intent(in)            :: name         !< Name.
   real(real32),     intent(out), optional :: rgb(3, 0:255) !< Colours [0, 255].
   integer(c_int)                          :: status       !< Status.
   endfunction v3_cmap_check

   module recursive function v3_cmap_table(name, name_len, rgb) result(status) bind(C)
   !< The registry as the C++ views take it (`fig_view3d_colormap_hooks`' table: the side-by-side test registers it):
   !< `v3_cmap_check`, the colours as bytes RGB into `rgb` when it is not null.
   character(kind=c_char), intent(in) :: name(*)  !< Name (not NUL-terminated).
   integer(c_int),         value      :: name_len !< Its length [bytes].
   type(c_ptr),            value      :: rgb      !< 768 bytes, or null.
   integer(c_int)                     :: status   !< Status.
   endfunction v3_cmap_table

   module recursive function v3_cmap_generation() result(g) bind(C)
   !< The registry's edits so far (`fig_view3d_colormap_hooks`' generation).
   integer(c_int) :: g !< Edits.
   endfunction v3_cmap_generation

   module recursive function v3_derive(m) result(status)
   !< The triangles, segments, bounding box, normals and scalar range of a mesh (`derive`): on a connectivity index out
   !< of range, FIG_ERR_ARGUMENT, the elements of the cells before it kept, the rest as it was.
   type(v3_mesh), intent(inout) :: m      !< Mesh.
   integer(c_int)               :: status !< Status.
   endfunction v3_derive

   module recursive function v3_cells_of(m) result(n)
   !< A mesh's cells (`cells_of`): what a per-cell scalar needs.
   type(v3_mesh), intent(in) :: m !< Mesh.
   integer(int64)            :: n !< Cells.
   endfunction v3_cells_of

   module recursive subroutine v3_basis(v, f, r, u)
   !< The camera's basis: forward f (eye to target), right r (horizontal), up u.
   type(v3_view), intent(in)  :: v          !< View.
   real(real64),  intent(out) :: f(3), r(3), u(3) !< Basis.
   endsubroutine v3_basis

   module recursive function v3_aspect(v) result(a)
   !< The widget's aspect ratio (1 before the first draw).
   type(v3_view), intent(in) :: v !< View.
   real(real64)              :: a !< Width / height.
   endfunction v3_aspect

   module recursive subroutine v3_fit(v, aspect)
   !< Aim at the visible meshes' centre from the distance at which their bounding sphere fills the view.
   type(v3_view), intent(inout) :: v      !< View.
   real(real64),  intent(in)    :: aspect !< Width / height.
   endsubroutine v3_fit

   module recursive subroutine v3_view_projection(v, w, h, vm, pm)
   !< The view V and the projection P for a w x h target (column-major, OpenGL's conventions); near and far from the
   !< bounding sphere.
   type(v3_view),  intent(in)  :: v        !< View.
   integer(int32), intent(in)  :: w, h     !< Target size.
   real(real64),   intent(out) :: vm(16), pm(16) !< View, projection.
   endsubroutine v3_view_projection

   module recursive function part_main(data) result(rc) bind(C, name='figure_view3d_raster_part')
   !< A worker thread's entry: its part of the job.
   type(c_ptr), value     :: data !< The part (part_t).
   integer(c_int)         :: rc   !< Thread's status.
   endfunction part_main

   module recursive subroutine v3_render(v, w, h, half)
   !< A render of w x h pixels (`render`): the vertices, the bins and the blocks of rows on the view's threads.
   type(v3_view),  intent(inout), target :: v !< View.
   integer(int32), intent(in)    :: w, h   !< Size.
   logical,        intent(in)    :: half   !< At half resolution.
   endsubroutine v3_render

   module recursive function v3_cache_bytes(v) result(bytes)
   !< The per-render caches' bytes (`cache_bytes`): 64 a vertex, 4 an element of the bins' capacities.
   type(v3_view), intent(in) :: v     !< View.
   integer(int64)            :: bytes !< Bytes.
   endfunction v3_cache_bytes

   module recursive subroutine v3_release_caches(v)
   !< The per-render caches freed (`release_caches`).
   type(v3_view), intent(inout) :: v !< View.
   endsubroutine v3_release_caches

   module recursive function v3_pick_at(v, x, y) result(p)
   !< The pick at pixel (x, y) of the widget (scaled to the last render).
   type(v3_view), intent(in) :: v    !< View.
   real(real64),  intent(in) :: x, y !< Pixel.
   type(v3_pick)             :: p    !< Pick.
   endfunction v3_pick_at
endinterface
endmodule figure_view3d_raster
