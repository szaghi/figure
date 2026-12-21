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
use figure_base, only : figure_fail, figure_time
use figure_status, only : FIG_ERR_ARGUMENT, FIG_OK
use figure_hub_error, only : hub_last_error_set
use figure_plot_colormaps, only : cm_colormap, cm_generation, cm_sample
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
real(real32),   parameter :: AMBIENT = 0.25_real32      !< Light where a surface is seen edge-on.
integer(int32), parameter :: MAX_PLANES = 6_int32       !< Clipping planes.
integer(int32), parameter :: MAX_THREADS = 16_int32     !< Threads of a view.
real(real32),   parameter :: LINE_BIAS = 2.0e-3_real32  !< NDC depth by which lines come forward.
real(real64),   parameter :: PI = 3.14159265358979323846_real64 !< Pi.
real(real64),   parameter :: DEG = PI / 180.0_real64    !< Degrees to radians.
real(real32),   parameter :: GUARD = 2.0_real32         !< Guard band, times the viewport.
integer(int32), parameter :: CLIP_PLANES = 5_int32      !< Clip-space planes: near and the guard band's four.
integer(int64), parameter :: SUB = 16_int64             !< Sub-pixel steps of the fixed-point edge functions.
integer(int64), parameter :: FOFF = 2_int64**40         !< floor(q / 16) is ishft(q + FOFF, -4) - FOFF4, exactly for
integer(int64), parameter :: FOFF4 = 2_int64**36        !< |q| < 2**40 (a shift: nvfortran 26.9 has no SHIFTA).
integer(int32), parameter :: SUB32 = 16_int32           !< ... as int32.
integer(int32), parameter :: IDLE_RELEASE = 30_int32    !< Draws without a render after which the caches are freed.
integer(int32), parameter :: BLOCK_ROWS = 16_int32      !< Rows per block of a render by threads.
integer(int64), parameter :: VTX_BYTES = 64_int64       !< sizeof(vtx_t) of the C++ (the caches' bytes).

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

type(v3_vtx), parameter :: VTX0 = v3_vtx(0.0_real32, 0.0_real32, 0.0_real32, 0.0_real32, 0.0_real32, 0.0_real32, &
                                         0.0_real32, 0.0_real32, 0.0_real32, 0.0_real32, 0.0_real32, 0_int32, 0_int32, &
                                         0_int32, 0.0_real32, 0.0_real32) !< A vertex zeroed.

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

contains
   ! ---- failures, colours --------------------------------------------------------------------------------------------

   recursive function v3_fail(status, message) result(s)
   !< A failure: its message set (`fail`).
   integer(c_int),   intent(in) :: status  !< Status.
   character(len=*), intent(in) :: message !< Message.
   integer(c_int)               :: s       !< Status.

   call hub_last_error_set(message)
   s = status
   endfunction v3_fail

   recursive function v3_cmap_check(name, rgb) result(status)
   !< A colormap of the Fortran path's registry by name: FIG_OK, its 256 colours (when `rgb` is present) sampled at k /
   !< 255 in `real32` (the packed colour's bytes); `FIG_ERR_ARGUMENT` for an unknown name, `fig_colormap`'s message set.
   character(len=*), intent(in)            :: name         !< Name.
   real(real32),     intent(out), optional :: rgb(3, 0:255) !< Colours [0, 255].
   integer(c_int)                          :: status       !< Status.
   integer(int32)                          :: id, k, c     !< Map, colour, channel.
   integer(int32)                          :: col          !< Packed colour.
   integer(int32)                          :: st           !< `figure_fail`'s status.

   id = cm_colormap(name)
   if (id < 0_int32) then
      call figure_fail(FIG_ERR_ARGUMENT, "ip_colormap: unknown colormap '"//name//"' (ip_colormap_names lists them)", st)
      status = FIG_ERR_ARGUMENT
      return
   endif
   status = FIG_OK
   if (.not. present(rgb)) return
   do k = 0_int32, 255_int32
      col = cm_sample(id, real(k, real32) / 255.0_real32)
      do c = 0_int32, 2_int32
         rgb(c + 1_int32, k) = real(iand(ishft(int(col, int64), -8_int64 * int(c, int64)), 255_int64), real32)
      enddo
   enddo
   endfunction v3_cmap_check

   recursive function v3_cmap_table(name, name_len, rgb) result(status) bind(C)
   !< The registry as the C++ views take it (`fig_view3d_colormap_hooks`' table: the side-by-side test registers it):
   !< `v3_cmap_check`, the colours as bytes RGB into `rgb` when it is not null.
   character(kind=c_char), intent(in) :: name(*)  !< Name (not NUL-terminated).
   integer(c_int),         value      :: name_len !< Its length [bytes].
   type(c_ptr),            value      :: rgb      !< 768 bytes, or null.
   integer(c_int)                     :: status   !< Status.
   character(len=max(name_len, 0_c_int)) :: n     !< The name.
   integer(c_signed_char), pointer    :: px(:)    !< The colours.
   real(real32)                       :: t(3, 0:255) !< ... as values.
   integer(int32)                     :: k, c, v  !< Counters, byte.

   do k = 1_int32, len(n, int32)
      n(k:k) = name(k)
   enddo
   if (.not. c_associated(rgb)) then
      status = v3_cmap_check(n)
      return
   endif
   status = v3_cmap_check(n, t)
   if (status /= FIG_OK) return
   call c_f_pointer(rgb, px, [768])
   do k = 0_int32, 255_int32
      do c = 1_int32, 3_int32
         v = int(t(c, k), int32)
         if (v > 127_int32) v = v - 256_int32
         px(3_int32 * k + c) = int(v, c_signed_char)
      enddo
   enddo
   endfunction v3_cmap_table

   recursive function v3_cmap_generation() result(g) bind(C)
   !< The registry's edits so far (`fig_view3d_colormap_hooks`' generation).
   integer(c_int) :: g !< Edits.

   g = int(cm_generation(), c_int)
   endfunction v3_cmap_generation

   recursive subroutine load_table(m)
   !< The 256 colours of the mesh's colormap from the registry; a grey ramp for an unknown map.
   type(v3_mesh), intent(inout) :: m !< Mesh.
   integer(int32)               :: k !< Colour.

   if (v3_cmap_check(m%colormap, m%table) /= FIG_OK) then
      do k = 0_int32, 255_int32
         m%table(:, k) = real(k, real32)
      enddo
   endif
   m%table_ok = .true.
   endsubroutine load_table

   recursive subroutine scalar_colour(m, s, out)
   !< A scalar's colour through the mesh's map and range; NaN or infinite: grey.
   type(v3_mesh), intent(in)  :: m      !< Mesh.
   real(real64),  intent(in)  :: s      !< Value.
   real(real32),  intent(out) :: out(3) !< Colour [0, 255].
   real(real64)               :: span, t !< Range, position.
   integer(int32)             :: k      !< Entry.

   if (.not. ieee_is_finite(s)) then
      out = 128.0_real32
      return
   endif
   span = 1.0_real64
   if (m%vmax > m%vmin) span = m%vmax - m%vmin
   t = (s - m%vmin) / span
   if (t < 0.0_real64) then
      t = 0.0_real64
   elseif (t > 1.0_real64) then
      t = 1.0_real64
   endif
   k = int(t * 255.0_real64 + 0.5_real64, int32)
   out = m%table(:, k)
   endsubroutine scalar_colour

   ! ---- derived data -------------------------------------------------------------------------------------------------

   recursive function v3_derive(m) result(status)
   !< The triangles, segments, bounding box, normals and scalar range of a mesh (`derive`): on a connectivity index out
   !< of range, FIG_ERR_ARGUMENT, the elements of the cells before it kept, the rest as it was.
   type(v3_mesh), intent(inout) :: m      !< Mesh.
   integer(c_int)               :: status !< Status.
   integer(int64)               :: nv, c, i, j, t, ni, nj, ns, kk(3) !< Sizes, counters, vertices.
   integer(int32)               :: per, q, k(4), a, b, cc, d !< Per cell, counters, vertices.
   real(real64)                 :: x, lo, hi, u(3), w(3), n(3) !< Values.
   real(real32)                 :: s   !< A normal's length.

   m%ntri = 0_int64
   m%nseg = 0_int64
   nv = m%nv
   status = FIG_OK
   if (m%kind == K_TRIANGLES .or. m%kind == K_QUADS) then
      per = merge(3_int32, 4_int32, m%kind == K_TRIANGLES)
      call room(m%tri, m%ncell * merge(3_int64, 6_int64, per == 3_int32))
      if (m%edges) call room(m%seg, m%ncell * 2_int64 * per)
      do c = 0_int64, m%ncell - 1_int64
         do q = 1_int32, per
            k(q) = m%conn(per * c + q) - 1_int32
            if (k(q) < 0_int32 .or. k(q) >= nv) then
               status = bad(c)
               return
            endif
         enddo
         call put3(k(1), k(2), k(3))
         if (per == 4_int32) call put3(k(1), k(3), k(4))
         if (m%edges) then
            do q = 1_int32, per
               call put2(k(q), k(mod(q, per) + 1_int32))
            enddo
         endif
      enddo
   elseif (m%kind == K_SURFACE) then
      ni = int(m%ni, int64)
      nj = int(m%nj, int64)
      call room(m%tri, 6_int64 * max(ni - 1_int64, 0_int64) * max(nj - 1_int64, 0_int64))
      if (m%edges) call room(m%seg, 2_int64 * (max(ni - 1_int64, 0_int64) * nj + ni * max(nj - 1_int64, 0_int64)))
      do j = 0_int64, nj - 2_int64
         do i = 0_int64, ni - 2_int64
            a = int(i + j * ni, int32)
            b = a + 1_int32
            cc = a + 1_int32 + int(ni, int32)
            d = a + int(ni, int32)
            call put3(a, b, cc)
            call put3(a, cc, d)
         enddo
      enddo
      if (m%edges) then
         do j = 0_int64, nj - 1_int64
            do i = 0_int64, ni - 2_int64
               call put2(int(i + j * ni, int32), int(i + 1_int64 + j * ni, int32))
            enddo
         enddo
         do i = 0_int64, ni - 1_int64
            do j = 0_int64, nj - 2_int64
               call put2(int(i + j * ni, int32), int(i + (j + 1_int64) * ni, int32))
            enddo
         enddo
      endif
   else ! lines
      if (m%has_conn) then
         ns = m%ncell
      else
         ns = max(m%nv - 1_int64, 0_int64)
      endif
      call room(m%seg, 2_int64 * ns)
      call room(m%seg_cell, ns)
      if (m%has_conn) then
         do c = 0_int64, m%ncell - 1_int64
            a = m%conn(2_int64 * c + 1_int64) - 1_int32
            b = m%conn(2_int64 * c + 2_int64) - 1_int32
            if (a < 0_int32 .or. a >= nv .or. b < 0_int32 .or. b >= nv) then
               status = bad(c)
               return
            endif
            call put2(a, b)
            m%seg_cell(m%nseg) = int(c, int32)
         enddo
      else
         do i = 0_int64, nv - 2_int64
            call put2(int(i, int32), int(i + 1_int64, int32))
            m%seg_cell(m%nseg) = int(i, int32)
         enddo
      endif
   endif
   ! bounding box
   m%lo = 1.0e300_real64
   m%hi = -1.0e300_real64
   do i = 0_int64, nv - 1_int64
      do q = 1_int32, 3_int32
         x = m%xyz(3_int64 * i + q)
         if (ieee_is_finite(x)) then
            if (x < m%lo(q)) m%lo(q) = x
            if (m%hi(q) < x) m%hi(q) = x
         endif
      enddo
   enddo
   do q = 1_int32, 3_int32
      if (m%lo(q) > m%hi(q)) then
         m%lo(q) = 0.0_real64
         m%hi(q) = 0.0_real64
      endif
   enddo
   ! vertex normals, area-weighted
   m%nnrm = merge(0_int64, 3_int64 * nv, m%kind == K_LINES)
   if (allocated(m%nrm)) then
      if (size(m%nrm, kind=int64) /= m%nnrm) deallocate(m%nrm)
   endif
   if (.not. allocated(m%nrm)) allocate(m%nrm(m%nnrm))
   if (m%nnrm > 0_int64) m%nrm = 0.0_real32
   do t = 0_int64, m%ntri - 1_int64
      kk = int(m%tri(3_int64 * t + 1_int64:3_int64 * t + 3_int64), int64)
      do q = 1_int32, 3_int32
         u(q) = m%xyz(3_int64 * kk(2) + q) - m%xyz(3_int64 * kk(1) + q)
         w(q) = m%xyz(3_int64 * kk(3) + q) - m%xyz(3_int64 * kk(1) + q)
      enddo
      n(1) = u(2) * w(3) - u(3) * w(2)
      n(2) = u(3) * w(1) - u(1) * w(3)
      n(3) = u(1) * w(2) - u(2) * w(1)
      do q = 1_int32, 3_int32
         do d = 1_int32, 3_int32
            m%nrm(3_int64 * kk(q) + d) = m%nrm(3_int64 * kk(q) + d) + real(n(d), real32)
         enddo
      enddo
   enddo
   do i = 0_int64, m%nnrm - 1_int64, 3_int64
      s = sqrt((m%nrm(i + 1_int64) * m%nrm(i + 1_int64) + m%nrm(i + 2_int64) * m%nrm(i + 2_int64)) + &
               m%nrm(i + 3_int64) * m%nrm(i + 3_int64))
      if (s > 0.0_real32) then
         m%nrm(i + 1_int64) = m%nrm(i + 1_int64) / s
         m%nrm(i + 2_int64) = m%nrm(i + 2_int64) / s
         m%nrm(i + 3_int64) = m%nrm(i + 3_int64) / s
      endif
   enddo
   ! the scalar's range
   m%dmin = 0.0_real64
   m%dmax = 1.0_real64
   if (m%has_scalar) then
      lo = 1.0e300_real64
      hi = -1.0e300_real64
      do i = 1_int64, m%nscalar
         x = m%scalar(i)
         if (ieee_is_finite(x)) then
            if (x < lo) lo = x
            if (hi < x) hi = x
         endif
      enddo
      if (lo <= hi) then
         m%dmin = lo
         m%dmax = hi
      endif
   endif
   if (m%auto_range) then
      m%vmin = m%dmin
      m%vmax = m%dmax
   endif
   contains
      function bad(cell) result(st)
      !< A connectivity index out of range in `cell` (0-based).
      integer(int64), intent(in) :: cell !< Cell.
      integer(c_int)             :: st   !< Status.
      character(len=24)          :: a1, a2 !< Numbers.

      write(a1, '(I0)') cell + 1_int64
      write(a2, '(I0)') nv
      st = v3_fail(FIG_ERR_ARGUMENT, 'view3d: connectivity of cell '//trim(a1)//' outside 1..'//trim(a2))
      endfunction bad

      subroutine put3(p1, p2, p3)
      !< A triangle appended.
      integer(int32), intent(in) :: p1, p2, p3 !< Vertices (0-based).

      m%tri(3_int64 * m%ntri + 1_int64) = p1
      m%tri(3_int64 * m%ntri + 2_int64) = p2
      m%tri(3_int64 * m%ntri + 3_int64) = p3
      m%ntri = m%ntri + 1_int64
      endsubroutine put3

      subroutine put2(p1, p2)
      !< A segment appended.
      integer(int32), intent(in) :: p1, p2 !< Vertices (0-based).

      m%seg(2_int64 * m%nseg + 1_int64) = p1
      m%seg(2_int64 * m%nseg + 2_int64) = p2
      m%nseg = m%nseg + 1_int64
      endsubroutine put2
   endfunction v3_derive

   recursive subroutine room(a, n)
   !< An array of n values (allocated again only when its size differs).
   integer(int32), allocatable, intent(inout) :: a(:) !< Array.
   integer(int64),              intent(in)    :: n    !< Values.

   if (allocated(a)) then
      if (size(a, kind=int64) == n) return
      deallocate(a)
   endif
   allocate(a(n))
   endsubroutine room

   recursive function v3_cells_of(m) result(n)
   !< A mesh's cells (`cells_of`): what a per-cell scalar needs.
   type(v3_mesh), intent(in) :: m !< Mesh.
   integer(int64)            :: n !< Cells.

   if (m%kind == K_SURFACE) then
      n = int(max(m%ni - 1_int32, 0_int32), int64) * int(max(m%nj - 1_int32, 0_int32), int64)
   elseif (m%kind == K_LINES) then
      if (m%has_conn) then
         n = m%ncell
      else
         n = max(m%nv - 1_int64, 0_int64)
      endif
   else
      n = m%ncell
   endif
   endfunction v3_cells_of

   ! ---- matrices -----------------------------------------------------------------------------------------------------

   recursive subroutine v3_basis(v, f, r, u)
   !< The camera's basis: forward f (eye to target), right r (horizontal), up u.
   type(v3_view), intent(in)  :: v          !< View.
   real(real64),  intent(out) :: f(3), r(3), u(3) !< Basis.
   real(real64)               :: ca, sa, ce, se    !< Cosines, sines.

   ca = c_cos(v%azimuth * DEG)
   sa = c_sin(v%azimuth * DEG)
   ce = c_cos(v%elevation * DEG)
   se = c_sin(v%elevation * DEG)
   f(1) = (-ce) * ca
   f(2) = (-ce) * sa
   f(3) = -se
   r(1) = -sa
   r(2) = ca
   r(3) = 0.0_real64
   u(1) = r(2) * f(3) - r(3) * f(2)
   u(2) = r(3) * f(1) - r(1) * f(3)
   u(3) = r(1) * f(2) - r(2) * f(1)
   endsubroutine v3_basis

   recursive subroutine eye_of(v, e)
   !< The eye.
   type(v3_view), intent(in)  :: v    !< View.
   real(real64),  intent(out) :: e(3) !< Eye.
   real(real64)               :: f(3), r(3), u(3) !< Basis.
   integer(int32)             :: d    !< Axis.

   call v3_basis(v, f, r, u)
   do d = 1_int32, 3_int32
      e(d) = v%target(d) - v%distance * f(d)
   enddo
   endsubroutine eye_of

   recursive subroutine mul(a, b, m)
   !< m = a * b, column-major 4x4.
   real(real64), intent(in)  :: a(0:15), b(0:15) !< Factors.
   real(real64), intent(out) :: m(0:15)          !< Product.
   integer(int32)            :: c, r, k          !< Counters.
   real(real64)              :: s                !< Sum.

   do c = 0_int32, 3_int32
      do r = 0_int32, 3_int32
         s = 0.0_real64
         do k = 0_int32, 3_int32
            s = s + a(k * 4_int32 + r) * b(c * 4_int32 + k)
         enddo
         m(c * 4_int32 + r) = s
      enddo
   enddo
   endsubroutine mul

   recursive function invert(m, o) result(ok)
   !< Gauss-Jordan with partial pivoting; false for a singular matrix.
   real(real64), intent(in)    :: m(0:15) !< Matrix.
   real(real64), intent(inout) :: o(0:15) !< Inverse.
   logical                     :: ok      !< Invertible.
   real(real64)                :: a(0:3, 0:7), d, f, tmp !< Work, pivot, factor, swap.
   integer(int32)              :: r, c, p, k !< Counters.

   ok = .false.
   do r = 0_int32, 3_int32
      do c = 0_int32, 3_int32
         a(r, c) = m(c * 4_int32 + r)
         a(r, c + 4_int32) = merge(1.0_real64, 0.0_real64, r == c)
      enddo
   enddo
   do c = 0_int32, 3_int32
      p = c
      do r = c + 1_int32, 3_int32
         if (abs(a(r, c)) > abs(a(p, c))) p = r
      enddo
      if (abs(a(p, c)) < 1.0e-300_real64) return
      if (p /= c) then
         do k = 0_int32, 7_int32
            tmp = a(p, k)
            a(p, k) = a(c, k)
            a(c, k) = tmp
         enddo
      endif
      d = a(c, c)
      do k = 0_int32, 7_int32
         a(c, k) = a(c, k) / d
      enddo
      do r = 0_int32, 3_int32
         if (r /= c) then
            f = a(r, c)
            do k = 0_int32, 7_int32
               a(r, k) = a(r, k) - f * a(c, k)
            enddo
         endif
      enddo
   enddo
   do r = 0_int32, 3_int32
      do c = 0_int32, 3_int32
         o(c * 4_int32 + r) = a(r, c + 4_int32)
      enddo
   enddo
   ok = .true.
   endfunction invert

   recursive function bounds(v, ctr, radius) result(any)
   !< The bounding sphere of the visible meshes; false (ctr and radius untouched) if none.
   type(v3_view), intent(in)    :: v      !< View.
   real(real64),  intent(inout) :: ctr(3) !< Centre.
   real(real64),  intent(inout) :: radius !< Radius.
   logical                      :: any    !< Some.
   real(real64)                 :: lo(3), hi(3), r2 !< Box, squared radius.
   integer(int32)               :: i, d   !< Counters.

   lo = 1.0e300_real64
   hi = -1.0e300_real64
   any = .false.
   do i = 1_int32, v%nmesh
      associate(m => v%meshes(i)%m)
         if (.not. m%visible .or. m%nv == 0_int64) cycle
         any = .true.
         do d = 1_int32, 3_int32
            if (m%lo(d) < lo(d)) lo(d) = m%lo(d)
            if (hi(d) < m%hi(d)) hi(d) = m%hi(d)
         enddo
      endassociate
   enddo
   if (.not. any) return
   r2 = 0.0_real64
   do d = 1_int32, 3_int32
      ctr(d) = 0.5_real64 * (lo(d) + hi(d))
      r2 = r2 + (0.25_real64 * (hi(d) - lo(d))) * (hi(d) - lo(d))
   enddo
   radius = sqrt(r2)
   if (radius <= 0.0_real64) radius = 1.0_real64
   endfunction bounds

   recursive function v3_aspect(v) result(a)
   !< The widget's aspect ratio (1 before the first draw).
   type(v3_view), intent(in) :: v !< View.
   real(real64)              :: a !< Width / height.

   a = 1.0_real64
   if (v%vw > 0_int32 .and. v%vh > 0_int32) a = real(v%vw, real64) / real(v%vh, real64)
   endfunction v3_aspect

   recursive subroutine v3_fit(v, aspect)
   !< Aim at the visible meshes' centre from the distance at which their bounding sphere fills the view.
   type(v3_view), intent(inout) :: v      !< View.
   real(real64),  intent(in)    :: aspect !< Width / height.
   real(real64)                 :: ctr(3), radius, half_x, half_y, a, mn !< Sphere, half angles, aspect, the smaller.

   if (.not. bounds(v, ctr, radius)) return
   v%target = ctr
   half_y = (0.5_real64 * v%fov) * DEG
   a = 1.0_real64
   if (aspect > 0.0_real64) a = aspect
   half_x = c_atan(c_tan(half_y) * a)
   mn = half_x
   if (half_y < half_x) mn = half_y
   v%distance = radius / c_sin(mn)
   v%camera_set = .true.
   endsubroutine v3_fit

   recursive subroutine v3_view_projection(v, w, h, vm, pm)
   !< The view V and the projection P for a w x h target (column-major, OpenGL's conventions); near and far from the
   !< bounding sphere.
   type(v3_view),  intent(in)  :: v        !< View.
   integer(int32), intent(in)  :: w, h     !< Target size.
   real(real64),   intent(out) :: vm(16), pm(16) !< View, projection.
   real(real64)                :: f(3), r(3), u(3), e(3), ctr(3), radius, dc, zf, zn, t, aspect !< Values.
   logical                     :: any      !< Some mesh.

   call v3_basis(v, f, r, u)
   call eye_of(v, e)
   vm = [r(1), u(1), -f(1), 0.0_real64, r(2), u(2), -f(2), 0.0_real64, r(3), u(3), -f(3), 0.0_real64, &
         0.0_real64, 0.0_real64, 0.0_real64, 1.0_real64]
   vm(13) = -((r(1) * e(1) + r(2) * e(2)) + r(3) * e(3))
   vm(14) = -((u(1) * e(1) + u(2) * e(2)) + u(3) * e(3))
   vm(15) = (f(1) * e(1) + f(2) * e(2)) + f(3) * e(3)
   ctr = 0.0_real64
   radius = 1.0_real64
   any = bounds(v, ctr, radius)
   dc = ((ctr(1) - e(1)) * f(1) + (ctr(2) - e(2)) * f(2)) + (ctr(3) - e(3)) * f(3)
   zf = dc + radius * 1.01_real64
   zn = dc - radius * 1.01_real64
   if (zf <= 0.0_real64) zf = 1.0_real64
   if (zn < zf * 1.0e-4_real64) zn = zf * 1.0e-4_real64
   t = 1.0_real64 / c_tan((0.5_real64 * v%fov) * DEG)
   aspect = real(w, real64) / real(h, real64)
   pm = [t / aspect, 0.0_real64, 0.0_real64, 0.0_real64, 0.0_real64, t, 0.0_real64, 0.0_real64, 0.0_real64, 0.0_real64, &
         (zf + zn) / (zn - zf), -1.0_real64, 0.0_real64, 0.0_real64, ((2.0_real64 * zf) * zn) / (zn - zf), 0.0_real64]
   endsubroutine v3_view_projection

   ! ---- rasterization ------------------------------------------------------------------------------------------------

   pure recursive function plane_d(p, v) result(d)
   !< A vertex's distance to a clipping plane, rounded to `real32`.
   type(v3_plane), intent(in) :: p !< Plane.
   type(v3_vtx),   intent(in) :: v !< Vertex.
   real(real32)               :: d !< Distance.

   d = real(((p%n(1) * real(v%wx, real64) + p%n(2) * real(v%wy, real64)) + p%n(3) * real(v%wz, real64)) - p%c, real32)
   endfunction plane_d

   pure recursive function lerp(a, b, t) result(o)
   !< The 11 interpolated values of two vertices (the rest zero).
   type(v3_vtx), intent(in) :: a, b !< Ends.
   real(real32), intent(in) :: t    !< Parameter.
   type(v3_vtx)             :: o    !< Result.

   o = VTX0 ! (the rest: the C++ leaves it undefined, and every use projects the vertex again)
   o%cx = a%cx + t * (b%cx - a%cx)
   o%cy = a%cy + t * (b%cy - a%cy)
   o%cz = a%cz + t * (b%cz - a%cz)
   o%cw = a%cw + t * (b%cw - a%cw)
   o%r = a%r + t * (b%r - a%r)
   o%g = a%g + t * (b%g - a%g)
   o%b = a%b + t * (b%b - a%b)
   o%l = a%l + t * (b%l - a%l)
   o%wx = a%wx + t * (b%wx - a%wx)
   o%wy = a%wy + t * (b%wy - a%wy)
   o%wz = a%wz + t * (b%wz - a%wz)
   endfunction lerp

   pure recursive function clip_d(v, p) result(d)
   !< A vertex's distance to a clip-space plane: 0 near, 1-4 the guard band.
   type(v3_vtx),   intent(in) :: v !< Vertex.
   integer(int32), intent(in) :: p !< Plane.
   real(real32)               :: d !< Distance.

   select case (p)
   case (0_int32)
      d = v%cz + v%cw
   case (1_int32)
      d = GUARD * v%cw + v%cx
   case (2_int32)
      d = GUARD * v%cw - v%cx
   case (3_int32)
      d = GUARD * v%cw + v%cy
   case default
      d = GUARD * v%cw - v%cy
   endselect
   endfunction clip_d

   pure recursive function cross_at(vin, din, vout, dout) result(o)
   !< Where edge (in, out) crosses a plane, interpolated from the inside vertex.
   type(v3_vtx), intent(in) :: vin, vout  !< Ends.
   real(real32), intent(in) :: din, dout  !< Their distances.
   type(v3_vtx)             :: o          !< Crossing.

   o = lerp(vin, vout, din / (din - dout))
   endfunction cross_at

   recursive subroutine project(v, hw, hh, always)
   !< The clip-space planes v is outside of, and its screen position when inside all (or `always`).
   type(v3_vtx),  intent(inout) :: v      !< Vertex.
   real(real32),  intent(in)    :: hw, hh !< Half size.
   logical,       intent(in)    :: always !< Project even outside.
   integer(int32)               :: p      !< Plane.

   v%code = 0_int32
   do p = 0_int32, CLIP_PLANES - 1_int32
      if (clip_d(v, p) < 0.0_real32) v%code = ior(v%code, ishft(1_int32, p))
   enddo
   if ((v%code /= 0_int32 .and. .not. always) .or. .not. (v%cw > 0.0_real32)) return
   v%iw = 1.0_real32 / v%cw
   v%x = int(c_lrintf(((v%cx * v%iw + 1.0_real32) * hw) * 16.0_real32), int32)
   v%y = int(c_lrintf(((1.0_real32 - v%cy * v%iw) * hh) * 16.0_real32), int32)
   v%sz = v%cz * v%iw
   endsubroutine project

   pure recursive function byte_of(x) result(b)
   !< `static_cast<uint8_t>` of a value in [-128, 255] (its truncation, the low byte).
   real(real32), intent(in) :: x !< Value.
   integer(int8)            :: b !< Byte.
   integer(int32)           :: i !< Truncated.

   i = int(x, int32)
   if (i > 127_int32) i = i - 256_int32
   b = int(i, int8)
   endfunction byte_of

   pure recursive function min255(x) result(y)
   !< `std::min(255.0f, x)`.
   real(real32), intent(in) :: x !< Value.
   real(real32)             :: y !< Result.

   y = 255.0_real32
   if (x < 255.0_real32) y = x
   endfunction min255

   recursive subroutine raster(fr, rgba, depth, ids, y0, y1, va, vb, vc, id, partial)
   !< One triangle inside the guard band, on rows [y0, y1): exact integer edge functions, the top-left rule.
   type(frame_t),  intent(in)    :: fr          !< Frame.
   integer(int8),  intent(inout), contiguous :: rgba(0:)    !< Pixels.
   real(real32),   intent(inout), contiguous :: depth(0:)   !< Depth.
   integer(int32), intent(inout), contiguous :: ids(0:)     !< Ids.
   integer(int32), intent(in)    :: y0, y1      !< Rows.
   type(v3_vtx),   intent(in)    :: va, vb, vc  !< Vertices.
   integer(int32), intent(in)    :: id          !< Triangle id.
   integer(int32), intent(in)    :: partial     !< Clipping planes crossed (bits).
   integer(int64)                :: xs(0:2), ys(0:2), area, minx, maxx, miny, maxy !< Fixed point.
   real(real32)                  :: sz(0:2), iw(0:2), col(3, 0:2), pd(0:2, MAX_PLANES), inv !< Per vertex.
   real(real32)                  :: la, lb, lc, z, s !< Barycentric, depth, sum.
   integer(int32)                :: o(0:2), a, b, c, ix0, ix1, iy0, iy1, np, p, k, x, y, i !< Counters.
   integer(int32)                :: ib           !< A channel's byte, as an integer.
   integer(int64)                :: ex0, ey0, ex1, ey1, ex2, ey2, bias0, bias1, bias2, px, py, r0, r1, r2 !< Edges.
   integer(int64)                :: e0, e1, e2, row, q !< Edge values, row, pixel.
   logical                       :: out          !< Outside a plane.

   xs(0) = int(va%x, int64) ! (element by element: nvfortran makes a heap temporary of an array constructor)
   xs(1) = int(vb%x, int64)
   xs(2) = int(vc%x, int64)
   ys(0) = int(va%y, int64)
   ys(1) = int(vb%y, int64)
   ys(2) = int(vc%y, int64)
   sz(0) = va%sz
   sz(1) = vb%sz
   sz(2) = vc%sz
   iw(0) = va%iw
   iw(1) = vb%iw
   iw(2) = vc%iw
   area = (xs(1) - xs(0)) * (ys(2) - ys(0)) - (ys(1) - ys(0)) * (xs(2) - xs(0))
   if (area == 0_int64) return
   o(0) = 0_int32
   o(1) = 1_int32
   o(2) = 2_int32
   if (area < 0_int64) then ! two-sided: one winding
      o(1) = 2_int32
      o(2) = 1_int32
      area = -area
   endif
   a = o(0)
   b = o(1)
   c = o(2)
   minx = min(xs(0), xs(1), xs(2))
   maxx = max(xs(0), xs(1), xs(2))
   miny = min(ys(0), ys(1), ys(2))
   maxy = max(ys(0), ys(1), ys(2))
   ix0 = max(0_int32, int(-(ishft(8_int64 - minx + FOFF, -4) - FOFF4), int32)) ! ceil_px, floor_px (floor(q / 16): a shift, FOFF)
   ix1 = min(fr%w - 1_int32, int((ishft(maxx - 8_int64 + FOFF, -4) - FOFF4), int32))
   iy0 = max(y0, int(-(ishft(8_int64 - miny + FOFF, -4) - FOFF4), int32))
   iy1 = min(y1 - 1_int32, int((ishft(maxy - 8_int64 + FOFF, -4) - FOFF4), int32))
   if (ix0 > ix1 .or. iy0 > iy1) return
   col(1, 0) = va%r * va%l
   col(2, 0) = va%g * va%l
   col(3, 0) = va%b * va%l
   col(1, 1) = vb%r * vb%l
   col(2, 1) = vb%g * vb%l
   col(3, 1) = vb%b * vb%l
   col(1, 2) = vc%r * vc%l
   col(2, 2) = vc%g * vc%l
   col(3, 2) = vc%b * vc%l
   np = 0_int32
   do p = 1_int32, fr%np
      if (btest(partial, p - 1_int32)) then
         np = np + 1_int32
         pd(0, np) = plane_d(fr%planes(p), va) * iw(0)
         pd(1, np) = plane_d(fr%planes(p), vb) * iw(1)
         pd(2, np) = plane_d(fr%planes(p), vc) * iw(2)
      endif
   enddo
   inv = 1.0_real32 / real(area, real32)
   ex0 = xs(c) - xs(b)
   ey0 = ys(c) - ys(b)
   ex1 = xs(a) - xs(c)
   ey1 = ys(a) - ys(c)
   ex2 = xs(b) - xs(a)
   ey2 = ys(b) - ys(a)
   bias0 = merge(0_int64, 1_int64, owned(ex0, ey0))
   bias1 = merge(0_int64, 1_int64, owned(ex1, ey1))
   bias2 = merge(0_int64, 1_int64, owned(ex2, ey2))
   px = int(ix0, int64) * SUB + SUB / 2_int64
   py = int(iy0, int64) * SUB + SUB / 2_int64
   r0 = ex0 * (py - ys(b)) - ey0 * (px - xs(b))
   r1 = ex1 * (py - ys(c)) - ey1 * (px - xs(c))
   r2 = ex2 * (py - ys(a)) - ey2 * (px - xs(a))
   do y = iy0, iy1
      e0 = r0 + ey0 * SUB
      e1 = r1 + ey1 * SUB
      e2 = r2 + ey2 * SUB
      row = int(y, int64) * int(fr%w, int64)
      do x = ix0, ix1
         e0 = e0 - ey0 * SUB
         e1 = e1 - ey1 * SUB
         e2 = e2 - ey2 * SUB
         if (e0 - bias0 < 0_int64 .or. e1 - bias1 < 0_int64 .or. e2 - bias2 < 0_int64) cycle
         la = real(e0, real32) * inv
         lb = real(e1, real32) * inv
         lc = (1.0_real32 - la) - lb
         z = (la * sz(a) + lb * sz(b)) + lc * sz(c)
         q = row + int(x, int64)
         if (z < -1.0_real32 .or. z > 1.0_real32 .or. z >= depth(q)) cycle
         if (np > 0_int32) then
            out = .false.
            do k = 1_int32, np
               s = (la * pd(a, k) + lb * pd(b, k)) + lc * pd(c, k)
               out = s < 0.0_real32
               if (out) exit
            enddo
            if (out) cycle
         endif
         depth(q) = z
         ids(q) = id
         do i = 1_int32, 3_int32 ! byte_of(min255(...)) written out: nvfortran inlines no call here
            s = ((la * col(i, a) + lb * col(i, b)) + lc * col(i, c)) + 0.5_real32
            if (.not. (s < 255.0_real32)) s = 255.0_real32
            ib = int(s, int32)
            if (ib > 127_int32) ib = ib - 256_int32
            rgba(4_int64 * q + i - 1_int64) = int(ib, int8)
         enddo
         rgba(4_int64 * q + 3_int64) = -1_int8
      enddo
      r0 = r0 + ex0 * SUB
      r1 = r1 + ex1 * SUB
      r2 = r2 + ex2 * SUB
   enddo
   contains
      pure recursive function owned(ex, ey) result(yes)
      !< A top or left edge (its pixels on the edge are the triangle's).
      integer(int64), intent(in) :: ex, ey !< Edge.
      logical                    :: yes    !< Owned.

      yes = ey > 0_int64 .or. (ey == 0_int64 .and. ex < 0_int64)
      endfunction owned
   endsubroutine raster

   recursive subroutine triangle(fr, rgba, depth, ids, y0, y1, va, vb, vc, id)
   !< A triangle: rejected, clipped against the near plane and the guard band when it crosses them, then rasterized.
   type(frame_t),  intent(in)    :: fr          !< Frame.
   integer(int8),  intent(inout), contiguous :: rgba(0:)    !< Pixels.
   real(real32),   intent(inout), contiguous :: depth(0:)   !< Depth.
   integer(int32), intent(inout), contiguous :: ids(0:)     !< Ids.
   integer(int32), intent(in)    :: y0, y1      !< Rows.
   type(v3_vtx),   intent(in)    :: va, vb, vc  !< Vertices (projected).
   integer(int32), intent(in)    :: id          !< Triangle id.
   integer(int32)                :: outside, partial, miny, maxy, p, n, cur, m, i !< Codes, counters.
   real(real32)                  :: da, db, dc, dp, dq, hw, hh !< Distances, half size.
   type(v3_vtx)                  :: buf(0:9, 0:1) !< Polygons.

   if (iand(iand(va%code, vb%code), vc%code) /= 0_int32) return
   outside = ior(ior(va%code, vb%code), vc%code)
   if (outside == 0_int32) then
      miny = min(va%y, vb%y, vc%y)
      maxy = max(va%y, vb%y, vc%y)
      if (maxy < y0 * SUB32 + SUB32 / 2_int32 .or. miny > (y1 - 1_int32) * SUB32 + SUB32 / 2_int32) return
   endif
   partial = 0_int32
   do p = 1_int32, fr%np
      da = plane_d(fr%planes(p), va)
      db = plane_d(fr%planes(p), vb)
      dc = plane_d(fr%planes(p), vc)
      if (da < 0.0_real32 .and. db < 0.0_real32 .and. dc < 0.0_real32) return
      if (da < 0.0_real32 .or. db < 0.0_real32 .or. dc < 0.0_real32) partial = ior(partial, ishft(1_int32, p - 1_int32))
   enddo
   if (outside == 0_int32) then
      call raster(fr, rgba, depth, ids, y0, y1, va, vb, vc, id, partial)
      return
   endif
   n = 3_int32
   cur = 0_int32
   buf(0, 0) = va
   buf(1, 0) = vb
   buf(2, 0) = vc
   do p = 0_int32, CLIP_PLANES - 1_int32
      if (.not. btest(outside, p)) cycle
      m = 0_int32
      do i = 0_int32, n - 1_int32
         dp = clip_d(buf(i, cur), p)
         dq = clip_d(buf(mod(i + 1_int32, n), cur), p)
         if (dp >= 0.0_real32) then
            buf(m, 1_int32 - cur) = buf(i, cur)
            m = m + 1_int32
         endif
         if ((dp >= 0.0_real32) .neqv. (dq >= 0.0_real32)) then
            if (m < 9_int32) then
               if (dp >= 0.0_real32) then
                  buf(m, 1_int32 - cur) = cross_at(buf(i, cur), dp, buf(mod(i + 1_int32, n), cur), dq)
               else
                  buf(m, 1_int32 - cur) = cross_at(buf(mod(i + 1_int32, n), cur), dq, buf(i, cur), dp)
               endif
               m = m + 1_int32
            endif
         endif
      enddo
      n = m
      cur = 1_int32 - cur
      if (n < 3_int32) return
   enddo
   hw = 0.5_real32 * real(fr%w, real32)
   hh = 0.5_real32 * real(fr%h, real32)
   do i = 0_int32, n - 1_int32
      if (.not. (buf(i, cur)%cw > 0.0_real32)) return ! degenerate: the eye on the triangle's plane
      call project(buf(i, cur), hw, hh, .true.)
   enddo
   do i = 1_int32, n - 2_int32
      call raster(fr, rgba, depth, ids, y0, y1, buf(0, cur), buf(i, cur), buf(i + 1_int32, cur), id, partial)
   enddo
   endsubroutine triangle

   recursive subroutine segment(fr, rgba, depth, y0, y1, a0, b0)
   !< A segment, clipped, drawn one pixel wide on rows [y0, y1), depth-tested with a bias, without writing depth.
   type(frame_t),  intent(in)    :: fr        !< Frame.
   integer(int8),  intent(inout), contiguous :: rgba(0:)  !< Pixels.
   real(real32),   intent(in),    contiguous :: depth(0:) !< Depth.
   integer(int32), intent(in)    :: y0, y1    !< Rows.
   type(v3_vtx),   intent(in)    :: a0, b0    !< Ends.
   type(v3_vtx)                  :: va, vb    !< Ends clipped.
   real(real32)                  :: da, db, hw, hh, ax, ay, az, bx, by, bz, t, z, mx, mn, dx, dy !< Values.
   integer(int32)                :: p, n, i, x, y !< Counters.
   integer(int64)                :: q         !< Pixel.

   va = a0
   vb = b0
   do p = 1_int32, fr%np
      da = plane_d(fr%planes(p), va)
      db = plane_d(fr%planes(p), vb)
      if (da < 0.0_real32 .and. db < 0.0_real32) return
      if (da < 0.0_real32) then
         va = cross_at(vb, db, va, da)
      elseif (db < 0.0_real32) then
         vb = cross_at(va, da, vb, db)
      endif
   enddo
   do p = 0_int32, CLIP_PLANES - 1_int32
      da = clip_d(va, p)
      db = clip_d(vb, p)
      if (da < 0.0_real32 .and. db < 0.0_real32) return
      if (da < 0.0_real32) then
         va = cross_at(vb, db, va, da)
      elseif (db < 0.0_real32) then
         vb = cross_at(va, da, vb, db)
      endif
   enddo
   if (.not. (va%cw > 0.0_real32) .or. .not. (vb%cw > 0.0_real32)) return
   hw = 0.5_real32 * real(fr%w, real32)
   hh = 0.5_real32 * real(fr%h, real32)
   ax = (va%cx / va%cw + 1.0_real32) * hw - 0.5_real32
   ay = (1.0_real32 - va%cy / va%cw) * hh - 0.5_real32
   az = va%cz / va%cw
   bx = (vb%cx / vb%cw + 1.0_real32) * hw - 0.5_real32
   by = (1.0_real32 - vb%cy / vb%cw) * hh - 0.5_real32
   bz = vb%cz / vb%cw
   mx = ay
   if (ay < by) mx = by
   mn = ay
   if (by < ay) mn = by
   if (mx < real(y0, real32) - 1.0_real32 .or. mn > real(y1, real32) + 1.0_real32) return
   dx = abs(bx - ax)
   dy = abs(by - ay)
   mx = dx
   if (dx < dy) mx = dy
   n = int(ceiling_r(mx), int32)
   do i = 0_int32, n
      t = 0.0_real32
      if (n /= 0_int32) t = real(i, real32) / real(n, real32)
      x = int(c_lroundf(ax + t * (bx - ax)), int32)
      y = int(c_lroundf(ay + t * (by - ay)), int32)
      if (x < 0_int32 .or. x >= fr%w .or. y < y0 .or. y >= y1) cycle
      z = (az + t * (bz - az)) - LINE_BIAS
      q = int(y, int64) * int(fr%w, int64) + int(x, int64)
      if (z > 1.0_real32 .or. z > depth(q)) cycle
      rgba(4_int64 * q) = byte_of((va%r + t * (vb%r - va%r)) + 0.5_real32)
      rgba(4_int64 * q + 1_int64) = byte_of((va%g + t * (vb%g - va%g)) + 0.5_real32)
      rgba(4_int64 * q + 2_int64) = byte_of((va%b + t * (vb%b - va%b)) + 0.5_real32)
      rgba(4_int64 * q + 3_int64) = -1_int8
   enddo
   contains
      pure recursive function ceiling_r(r) result(c)
      !< `std::ceil` of a `real32`, as a `real32`.
      real(real32), intent(in) :: r !< Value.
      real(real32)             :: c !< Ceiling.

      c = aint(r)
      if (c < r) c = c + 1.0_real32
      endfunction ceiling_r
   endsubroutine segment

   recursive subroutine transform(v, m, eye, w, h, i0, i1)
   !< A mesh's vertices [i0, i1) to clip space, coloured, lit and projected.
   type(v3_view),  intent(in)    :: v      !< View.
   type(v3_mesh),  intent(inout) :: m      !< Mesh.
   real(real32),   intent(in)    :: eye(3) !< The eye's direction.
   integer(int32), intent(in)    :: w, h   !< Target size.
   integer(int64), intent(in)    :: i0, i1 !< Vertices (0-based, i1 excluded).
   real(real32)                  :: hw, hh, c(3) !< Half size, colour.
   real(real64)                  :: x, y, z !< World.
   integer(int64)                :: i, j    !< Vertex, offset.

   hw = 0.5_real32 * real(w, real32)
   hh = 0.5_real32 * real(h, real32)
   do i = i0, i1 - 1_int64
      j = 3_int64 * i
      x = m%xyz(j + 1_int64)
      y = m%xyz(j + 2_int64)
      z = m%xyz(j + 3_int64)
      associate(o => m%sv(i + 1_int64))
         o%cx = real(((v%mvp(1) * x + v%mvp(5) * y) + v%mvp(9) * z) + v%mvp(13), real32)
         o%cy = real(((v%mvp(2) * x + v%mvp(6) * y) + v%mvp(10) * z) + v%mvp(14), real32)
         o%cz = real(((v%mvp(3) * x + v%mvp(7) * y) + v%mvp(11) * z) + v%mvp(15), real32)
         o%cw = real(((v%mvp(4) * x + v%mvp(8) * y) + v%mvp(12) * z) + v%mvp(16), real32)
         o%wx = real(x, real32)
         o%wy = real(y, real32)
         o%wz = real(z, real32)
         if (m%has_scalar .and. .not. m%on_cells) then
            call scalar_colour(m, m%scalar(i + 1_int64), c)
            o%r = c(1)
            o%g = c(2)
            o%b = c(3)
         else
            o%r = m%color(1)
            o%g = m%color(2)
            o%b = m%color(3)
         endif
         if (v%lighting .and. m%nnrm > 0_int64) then
            o%l = AMBIENT + 0.75_real32 * abs((m%nrm(j + 1_int64) * eye(1) + m%nrm(j + 2_int64) * eye(2)) + &
                                              m%nrm(j + 3_int64) * eye(3))
         else
            o%l = 1.0_real32
         endif
         call project(o, hw, hh, .false.)
      endassociate
   enddo
   endsubroutine transform

   recursive subroutine band_triangle(fr, rgba, depth, ids, y0, y1, m, t)
   !< One triangle of a mesh on rows [y0, y1): culled, coloured, lit and rasterized.
   type(frame_t),  intent(in)    :: fr        !< Frame.
   integer(int8),  intent(inout), contiguous :: rgba(0:)  !< Pixels.
   real(real32),   intent(inout), contiguous :: depth(0:) !< Depth.
   integer(int32), intent(inout), contiguous :: ids(0:)   !< Ids.
   integer(int32), intent(in)    :: y0, y1    !< Rows.
   type(v3_mesh),  intent(in)    :: m         !< Mesh.
   integer(int64), intent(in)    :: t         !< Triangle (0-based).
   type(v3_vtx)                  :: va, vb, vc !< Vertices.
   integer(int64)                :: minx, maxx, miny, maxy !< Box.
   integer(int32)                :: per       !< Triangles per cell.
   real(real32)                  :: c(3), u(3), w(3), n(3), s, l !< Colour, edges, normal, light.

   per = merge(1_int32, 2_int32, m%kind == K_TRIANGLES)
   associate(a0 => m%sv(m%tri(3_int64 * t + 1_int64) + 1_int32), b0 => m%sv(m%tri(3_int64 * t + 2_int64) + 1_int32), &
             c0 => m%sv(m%tri(3_int64 * t + 3_int64) + 1_int32))
      if (iand(iand(a0%code, b0%code), c0%code) /= 0_int32) return
      if (ior(ior(a0%code, b0%code), c0%code) == 0_int32) then
         minx = int(min(a0%x, b0%x, c0%x), int64)
         maxx = int(max(a0%x, b0%x, c0%x), int64)
         miny = int(min(a0%y, b0%y, c0%y), int64)
         maxy = int(max(a0%y, b0%y, c0%y), int64)
         ! the first and last pixels whose centre lies inside the box (`ceil_px`, `floor_px`; floor(q / 16) a shift, FOFF)
         if (max(0_int32, int(-(ishft(8_int64 - minx + FOFF, -4) - FOFF4), int32)) >                     &
             min(fr%w - 1_int32, int((ishft(maxx - 8_int64 + FOFF, -4) - FOFF4), int32)) .or.            &
             max(y0, int(-(ishft(8_int64 - miny + FOFF, -4) - FOFF4), int32)) >                          &
             min(y1 - 1_int32, int((ishft(maxy - 8_int64 + FOFF, -4) - FOFF4), int32))) return
      endif
      va = a0
      vb = b0
      vc = c0
   endassociate
   if (m%has_scalar .and. m%on_cells) then
      call scalar_colour(m, m%scalar(t / int(per, int64) + 1_int64), c)
      va%r = c(1)
      vb%r = c(1)
      vc%r = c(1)
      va%g = c(2)
      vb%g = c(2)
      vc%g = c(2)
      va%b = c(3)
      vb%b = c(3)
      vc%b = c(3)
   endif
   if (m%flat .and. fr%lighting) then
      u(1) = vb%wx - va%wx
      u(2) = vb%wy - va%wy
      u(3) = vb%wz - va%wz
      w(1) = vc%wx - va%wx
      w(2) = vc%wy - va%wy
      w(3) = vc%wz - va%wz
      n(1) = u(2) * w(3) - u(3) * w(2)
      n(2) = u(3) * w(1) - u(1) * w(3)
      n(3) = u(1) * w(2) - u(2) * w(1)
      s = sqrt((n(1) * n(1) + n(2) * n(2)) + n(3) * n(3))
      if (s > 0.0_real32) then
         l = AMBIENT + 0.75_real32 * (abs((n(1) * fr%eye(1) + n(2) * fr%eye(2)) + n(3) * fr%eye(3)) / s)
      else
         l = AMBIENT + 0.75_real32 * 0.0_real32
      endif
      va%l = l
      vb%l = l
      vc%l = l
   endif
   call triangle(fr, rgba, depth, ids, y0, y1, va, vb, vc, m%base + int(t, int32))
   endsubroutine band_triangle

   recursive subroutine band_segment(fr, rgba, depth, y0, y1, m, s)
   !< One segment of a mesh on rows [y0, y1): edges in the edge colour, lines in theirs.
   type(frame_t),  intent(in)    :: fr        !< Frame.
   integer(int8),  intent(inout), contiguous :: rgba(0:)  !< Pixels.
   real(real32),   intent(in),    contiguous :: depth(0:) !< Depth.
   integer(int32), intent(in)    :: y0, y1    !< Rows.
   type(v3_mesh),  intent(in)    :: m         !< Mesh.
   integer(int64), intent(in)    :: s         !< Segment (0-based).
   type(v3_vtx)                  :: va, vb    !< Ends.
   real(real32)                  :: c(3)      !< Colour.

   va = m%sv(m%seg(2_int64 * s + 1_int64) + 1_int32)
   vb = m%sv(m%seg(2_int64 * s + 2_int64) + 1_int32)
   if (m%kind /= K_LINES) then
      va%r = m%edge_color(1)
      vb%r = m%edge_color(1)
      va%g = m%edge_color(2)
      vb%g = m%edge_color(2)
      va%b = m%edge_color(3)
      vb%b = m%edge_color(3)
   elseif (m%has_scalar .and. m%on_cells) then
      call scalar_colour(m, m%scalar(m%seg_cell(s + 1_int64) + 1_int32), c)
      va%r = c(1)
      vb%r = c(1)
      va%g = c(2)
      vb%g = c(2)
      va%b = c(3)
      vb%b = c(3)
   endif
   call segment(fr, rgba, depth, y0, y1, va, vb)
   endsubroutine band_segment

   recursive subroutine band(v, fr, y0, y1, block, binned)
   !< Rows [y0, y1): cleared, the triangles, then the segments (with `binned`, those of block `block` only).
   type(v3_view),  intent(inout) :: v        !< View.
   type(frame_t),  intent(in)    :: fr       !< Frame.
   integer(int32), intent(in)    :: y0, y1   !< Rows.
   integer(int32), intent(in)    :: block    !< Block (0-based).
   logical,        intent(in)    :: binned   !< Drawn from the bins.
   integer(int64)                :: a, b, i, t !< Pixels, counters.
   integer(int32)                :: mi       !< Mesh.

   a = int(y0, int64) * int(fr%w, int64)
   b = int(y1, int64) * int(fr%w, int64)
   do i = a, b - 1_int64
      v%rgba(4_int64 * i + 1_int64:4_int64 * i + 4_int64) = fr%bg
   enddo
   v%depth(a + 1_int64:b) = fr%bg_inf
   v%ids(a + 1_int64:b) = -1_int32
   if (binned) then
      call walk_bins(v, v%tbins, fr, y0, y1, block, .false.)
      call walk_bins(v, v%sbins, fr, y0, y1, block, .true.)
      return
   endif
   do mi = 1_int32, v%nmesh
      associate(m => v%meshes(mi)%m)
         if (.not. m%visible .or. m%kind == K_LINES) cycle
         do t = 0_int64, m%ntri - 1_int64
            call band_triangle(fr, v%rgba, v%depth, v%ids, y0, y1, m, t)
         enddo
      endassociate
   enddo
   do mi = 1_int32, v%nmesh
      associate(m => v%meshes(mi)%m)
         if (.not. m%visible) cycle
         if (m%kind == K_LINES .or. .not. v%half) then ! a mesh's grid lines are not drawn while the camera moves
            do t = 0_int64, m%nseg - 1_int64
               call band_segment(fr, v%rgba, v%depth, y0, y1, m, t)
            enddo
         endif
      endassociate
   enddo
   endsubroutine band

   recursive subroutine walk_bins(v, bins, fr, y0, y1, block, segments)
   !< The elements binned to a block, in their order (`each_binned`): each binning thread's list in turn.
   type(v3_view),  intent(inout) :: v        !< View (its buffers drawn).
   type(v3_bins),  intent(in)    :: bins     !< Bins (the view's).
   type(frame_t),  intent(in)    :: fr       !< Frame.
   integer(int32), intent(in)    :: y0, y1   !< Rows.
   integer(int32), intent(in)    :: block    !< Block (0-based).
   logical,        intent(in)    :: segments !< The segments' bins (else the triangles').
   integer(int32)                :: k, mm    !< Binning thread, mesh.
   integer(int64)                :: j, g     !< Counters.

   if (.not. allocated(bins%k)) return
   do k = 1_int32, size(bins%k, kind=int32)
      associate(list => bins%k(k)%b(block + 1_int32))
         if (list%n == 0_int64) cycle
         mm = upper_bound(bins%first, bins%nm + 1_int32, int(list%e(1), int64)) - 1_int32
         do j = 1_int64, list%n
            g = int(list%e(j), int64)
            do while (g >= bins%first(mm + 1_int32))
               mm = mm + 1_int32
            enddo
            if (segments) then
               call band_segment(fr, v%rgba, v%depth, y0, y1, v%meshes(bins%mesh_of(mm))%m, g - bins%first(mm))
            else
               call band_triangle(fr, v%rgba, v%depth, v%ids, y0, y1, v%meshes(bins%mesh_of(mm))%m, g - bins%first(mm))
            endif
         enddo
      endassociate
   enddo
   endsubroutine walk_bins

   pure recursive function upper_bound(first, n, g) result(p)
   !< `std::upper_bound` over first(1:n): the 1-based position of the first entry above g (n + 1 if none).
   integer(int64), intent(in) :: first(:) !< Increasing values.
   integer(int32), intent(in) :: n        !< Entries.
   integer(int64), intent(in) :: g        !< Value.
   integer(int32)             :: p        !< Position.
   integer(int32)             :: lo, hi, mid !< Bisection.

   lo = 1_int32
   hi = n + 1_int32
   do while (lo < hi)
      mid = lo + (hi - lo) / 2_int32
      if (first(mid) <= g) then
         lo = mid + 1_int32
      else
         hi = mid
      endif
   enddo
   p = lo
   endfunction upper_bound

   recursive subroutine list_push(l, g)
   !< `push_back`: the capacity doubled (1 from empty) when full, as libstdc++.
   type(v3_list),  intent(inout) :: l !< List.
   integer(int32), intent(in)    :: g !< Element.
   integer(int32), allocatable   :: e(:) !< Grown.

   if (l%n == l%cap) then
      l%cap = max(1_int64, 2_int64 * l%cap)
      allocate(e(l%cap))
      if (l%n > 0_int64) e(1:l%n) = l%e(1:l%n)
      call move_alloc(e, l%e)
   endif
   l%n = l%n + 1_int64
   l%e(l%n) = g
   endsubroutine list_push

   recursive subroutine list_shrink(l)
   !< `shrink_to_fit`: the capacity made the size.
   type(v3_list), intent(inout) :: l    !< List.
   integer(int32), allocatable  :: e(:) !< Shrunk.

   l%cap = l%n
   allocate(e(l%n))
   if (l%n > 0_int64) e = l%e(1:l%n)
   call move_alloc(e, l%e)
   endsubroutine list_shrink

   recursive subroutine bins_shape(bins, nt, nb)
   !< `lists.resize(nt)`, each `resize(nb)`, each list cleared: the lists kept keep their capacity.
   type(v3_bins),  intent(inout)  :: bins   !< Bins.
   integer(int32), intent(in)     :: nt, nb !< Threads, blocks.
   type(v3_list_row), allocatable :: k(:)   !< Resized.
   type(v3_list),     allocatable :: b(:)   !< ...
   integer(int32)                 :: i, j, old !< Counters, old size.

   old = 0_int32
   if (allocated(bins%k)) old = size(bins%k, kind=int32)
   if (old /= nt) then
      allocate(k(nt))
      do i = 1_int32, min(old, nt)
         call move_alloc(bins%k(i)%b, k(i)%b)
      enddo
      call move_alloc(k, bins%k)
   endif
   do i = 1_int32, nt
      old = 0_int32
      if (allocated(bins%k(i)%b)) old = size(bins%k(i)%b, kind=int32)
      if (old /= nb) then
         allocate(b(nb))
         do j = 1_int32, min(old, nb)
            call move_alloc(bins%k(i)%b(j)%e, b(j)%e)
            b(j)%n = bins%k(i)%b(j)%n
            b(j)%cap = bins%k(i)%b(j)%cap
         enddo
         call move_alloc(b, bins%k(i)%b)
      endif
      do j = 1_int32, nb
         bins%k(i)%b(j)%n = 0_int64
      enddo
   enddo
   endsubroutine bins_shape

   recursive function bins_ready(job, segments, bins) result(ok)
   !< The elements of the visible meshes sorted to the blocks of rows they may cover (`bin_elements`): numbered here,
   !< then binned by the job's threads, thread k's contiguous range into its own lists; false when their numbers pass
   !< 4 bytes (drawn without bins).
   type(job_t),   intent(inout) :: job      !< Job (its view's bins are `bins`).
   logical,       intent(in)    :: segments !< Segments (else triangles).
   type(v3_bins), intent(inout), target :: bins !< Bins (target: the job's threads write them through `job%v`).
   logical                      :: ok       !< Binned.
   integer(int64)               :: n, total !< Counts.
   integer(int32)               :: i        !< Mesh.

   associate(v => job%v)
      if (.not. allocated(bins%mesh_of)) allocate(bins%mesh_of(max(v%nmesh, 1_int32)))
      if (size(bins%mesh_of) < v%nmesh) then
         deallocate(bins%mesh_of)
         allocate(bins%mesh_of(v%nmesh))
      endif
      if (.not. allocated(bins%first)) allocate(bins%first(v%nmesh + 1_int32))
      if (size(bins%first) < v%nmesh + 1_int32) then
         deallocate(bins%first)
         allocate(bins%first(v%nmesh + 1_int32))
      endif
      bins%nm = 0_int32
      bins%first(1) = 0_int64
      do i = 1_int32, v%nmesh
         associate(m => v%meshes(i)%m)
            if (.not. m%visible) cycle
            if (segments) then
               n = m%nseg
               if (m%kind /= K_LINES .and. v%half) n = 0_int64 ! no grid lines while it moves
            else
               n = m%ntri
               if (m%kind == K_LINES) n = 0_int64
            endif
            if (n == 0_int64) cycle
            bins%nm = bins%nm + 1_int32
            bins%mesh_of(bins%nm) = i
            bins%first(bins%nm + 1_int32) = bins%first(bins%nm) + n
         endassociate
      enddo
   endassociate
   total = bins%first(bins%nm + 1_int32)
   ok = .false.
   if (total > int(huge(1_int32), int64)) return ! numbers past 4 bytes (here: past int32): drawn without bins
   ok = .true.
   call bins_shape(bins, job%nt, job%nb)
   if (total == 0_int64) return
   job%phase = 2_int32
   job%segments = segments
   call parallel(job, job%nt)
   endfunction bins_ready

   recursive subroutine bin_part(meshes, k, nt, w, h, rows, segments, bins)
   !< Binning thread k's range of the numbered elements into its lists (`bin_elements`' threads' body). The view's
   !< meshes come apart from it: the bins are part of the view, which a dummy of its own would alias.
   type(v3_mesh_slot), intent(in)    :: meshes(:) !< The view's meshes.
   integer(int32),     intent(in)    :: k        !< Binning thread (0-based).
   integer(int32),     intent(in)    :: nt       !< Binning threads.
   integer(int32),     intent(in)    :: w, h     !< Target size.
   integer(int32),     intent(in)    :: rows     !< Rows per block.
   logical,            intent(in)    :: segments !< Segments (else triangles).
   type(v3_bins),      intent(inout) :: bins     !< Bins (only `bins%k(k + 1)` written).
   integer(int64)                    :: total, g0, g1, g, e !< Counts, counters.
   integer(int32)                    :: nb, mi, q, per_el, allc, anyc, minx, maxx, miny, maxy, lo_y, hi_y !< Values.
   integer(int32)                    :: b0, b1, bb, r0, r1, vt !< Blocks, rows, vertex.

   total = bins%first(bins%nm + 1_int32)
   nb = size(bins%k(k + 1_int32)%b, kind=int32)
   lo_y = SUB32 / 2_int32
   hi_y = (h - 1_int32) * SUB32 + SUB32 / 2_int32
   per_el = merge(2_int32, 3_int32, segments)
   g0 = total * int(k, int64) / int(nt, int64)
   g1 = total * int(k + 1_int32, int64) / int(nt, int64)
   if (g0 >= g1) return
   mi = upper_bound(bins%first, bins%nm + 1_int32, g0) - 1_int32
   do g = g0, g1 - 1_int64
      do while (g >= bins%first(mi + 1_int32))
         mi = mi + 1_int32
      enddo
      associate(m => meshes(bins%mesh_of(mi))%m)
         e = g - bins%first(mi)
         allc = -1_int32
         anyc = 0_int32
         minx = huge(1_int32)
         maxx = -huge(1_int32) - 1_int32
         miny = huge(1_int32)
         maxy = -huge(1_int32) - 1_int32
         do q = 1_int32, per_el
            if (segments) then
               vt = m%seg(2_int64 * e + q) + 1_int32
            else
               vt = m%tri(3_int64 * e + q) + 1_int32
            endif
            allc = iand(allc, m%sv(vt)%code)
            anyc = ior(anyc, m%sv(vt)%code)
            minx = min(minx, m%sv(vt)%x)
            maxx = max(maxx, m%sv(vt)%x)
            miny = min(miny, m%sv(vt)%y)
            maxy = max(maxy, m%sv(vt)%y)
         enddo
      endassociate
      if (allc /= 0_int32) cycle
      b0 = 0_int32
      b1 = nb - 1_int32
      if (anyc == 0_int32) then
         if (maxy < lo_y - SUB32 .or. miny > hi_y + SUB32) cycle
         if (.not. segments) then
            if (max(0_int32, int(-(ishft(8_int64 - int(minx, int64) + FOFF, -4) - FOFF4), int32)) >             &
                min(w - 1_int32, int((ishft(int(maxx, int64) - 8_int64 + FOFF, -4) - FOFF4), int32)) .or.       &
                max(0_int32, int(-(ishft(8_int64 - int(miny, int64) + FOFF, -4) - FOFF4), int32)) >             &
                min(h - 1_int32, int((ishft(int(maxy, int64) - 8_int64 + FOFF, -4) - FOFF4), int32))) cycle
         endif
         r0 = max(0_int32, (miny - SUB32 / 2_int32) / SUB32 - 1_int32)
         r1 = min(h - 1_int32, (maxy - SUB32 / 2_int32) / SUB32 + 1_int32)
         b0 = r0 / rows
         b1 = r1 / rows
      endif
      do bb = b0, b1
         call list_push(bins%k(k + 1_int32)%b(bb + 1_int32), int(g, int32))
      enddo
   enddo
   endsubroutine bin_part

   ! ---- threads ------------------------------------------------------------------------------------------------------

   recursive subroutine parallel(job, n)
   !< The job's parts 0..n-1 on n threads (`parallel`): SDL threads for parts 1..n-1 (made for this call), part 0 on
   !< the caller's; a part whose thread cannot be made runs on the caller's after the others are waited for.
   type(job_t), target, intent(inout) :: job      !< Job.
   integer(int32),      intent(in)    :: n        !< Parts.
   type(part_t), target               :: parts(0:MAX_THREADS - 1) !< The parts.
   type(c_ptr)                        :: th(MAX_THREADS - 1)      !< Their threads.
   integer(c_int32_t)                 :: props    !< Thread properties.
   logical(c_bool)                    :: ok       !< SDL's answer (not used).
   integer(int32)                     :: i        !< Part.

   do i = 0_int32, n - 1_int32
      parts(i)%job => job
      parts(i)%i = i
   enddo
   do i = 1_int32, n - 1_int32
      th(i) = c_null_ptr
      props = SDL_CreateProperties()
      if (props == 0_c_int32_t) cycle
      ok = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER), &
                                  transfer(c_funloc(part_main), c_null_ptr)) ! a function as SDL takes it
      ok = SDL_SetStringProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_NAME_STRING), os_cstr('figure_view3d'))
      ok = SDL_SetPointerProperty(props, os_cstr(SDL_PROP_THREAD_CREATE_USERDATA_POINTER), c_loc(parts(i)))
      th(i) = SDL_CreateThreadWithPropertiesRuntime(props, os_begin_thread(), os_end_thread())
      call SDL_DestroyProperties(props)
   enddo
   call run_part(job, 0_int32)
   do i = 1_int32, n - 1_int32
      if (c_associated(th(i))) then
         call SDL_WaitThread(th(i), c_null_ptr)
      else
         call run_part(job, i)
      endif
   enddo
   endsubroutine parallel

   recursive function part_main(data) result(rc) bind(C, name='figure_view3d_raster_part')
   !< A worker thread's entry: its part of the job.
   type(c_ptr), value     :: data !< The part (part_t).
   integer(c_int)         :: rc   !< Thread's status.
   type(part_t), pointer  :: p    !< Part.

   call c_f_pointer(data, p)
   call run_part(p%job, p%i)
   rc = 0_c_int
   endfunction part_main

   recursive subroutine run_part(job, i)
   !< Part i of the job's phase: 1 the vertex range i of every visible mesh, 2 binning thread i's range, 3 the blocks
   !< taken one after the other from the shared counter.
   type(job_t),    intent(inout) :: job    !< Job.
   integer(int32), intent(in)    :: i      !< Part.
   integer(int64)                :: i0, i1 !< Vertices.
   integer(int32)                :: k, b   !< Mesh, block.

   select case (job%phase)
   case (1_int32)
      do k = 1_int32, job%v%nmesh
         if (.not. job%v%meshes(k)%m%visible) cycle
         i0 = job%v%meshes(k)%m%nv * int(i, int64) / int(job%nt, int64)
         i1 = job%v%meshes(k)%m%nv * int(i + 1_int32, int64) / int(job%nt, int64)
         call transform(job%v, job%v%meshes(k)%m, job%fr%eye, job%fr%w, job%fr%h, i0, i1)
      enddo
   case (2_int32)
      if (job%segments) then
         call bin_part(job%v%meshes, i, job%nt, job%fr%w, job%fr%h, job%rows, .true., job%v%sbins)
      else
         call bin_part(job%v%meshes, i, job%nt, job%fr%w, job%fr%h, job%rows, .false., job%v%tbins)
      endif
   case (3_int32)
      do
         b = next_block(job%next)
         if (b >= job%nb) exit
         call band(job%v, job%fr, b * job%rows, min(job%fr%h, (b + 1_int32) * job%rows), b, job%binned)
      enddo
   endselect
   endsubroutine run_part

   recursive function next_block(a) result(b)
   !< The counter's value, incremented atomically (a fetch-and-add by compare-and-swap).
   type(sdl_atomic_int), intent(inout) :: a !< Counter.
   integer(int32)                      :: b !< Its value before.

   do
      b = int(SDL_GetAtomicInt(a), int32)
      if (SDL_CompareAndSwapAtomicInt(a, int(b, c_int), int(b + 1_int32, c_int))) exit
   enddo
   endfunction next_block

   recursive subroutine v3_render(v, w, h, half)
   !< A render of w x h pixels (`render`): the vertices, the bins and the blocks of rows on the view's threads.
   type(v3_view),  intent(inout), target :: v !< View.
   integer(int32), intent(in)    :: w, h   !< Size.
   logical,        intent(in)    :: half   !< At half resolution.
   type(frame_t)                 :: fr     !< Frame.
   type(job_t), target           :: job    !< The work shared out over the threads.
   integer(int64)                :: n      !< Pixels.
   real(real64)                  :: t0     !< Start [s] (figure_time: monotonic; nvfortran's system_clock is not).
   integer(int32)                :: i, nt, rows, nb, base, k !< Counters.
   real(real64)                  :: vm(16), pm(16), f(3), r(3), u(3) !< Matrices, basis.
   integer(int32), allocatable   :: bs(:,:) !< Bases grown.
   logical                       :: binned !< Drawn from bins.

   t0 = figure_time()
   n = int(w, int64) * int(h, int64)
   call size_to(v%rgba, 4_int64 * n)
   if (allocated(v%depth)) then
      if (size(v%depth, kind=int64) /= n) deallocate(v%depth)
   endif
   if (.not. allocated(v%depth)) allocate(v%depth(n))
   if (allocated(v%ids)) then
      if (size(v%ids, kind=int64) /= n) deallocate(v%ids)
   endif
   if (.not. allocated(v%ids)) allocate(v%ids(n))
   v%rw = w
   v%rh = h
   v%half = half
   if (.not. v%camera_set) call v3_fit(v, real(w, real64) / real(h, real64))
   call v3_view_projection(v, w, h, vm, pm)
   call mul(pm, vm, v%mvp)
   if (.not. invert(v%mvp, v%inv)) v%inv = 0.0_real64
   call v3_basis(v, f, r, u)
   fr%w = w
   fr%h = h
   fr%eye = real(f, real32)
   fr%lighting = v%lighting
   fr%half = half
   fr%np = v%nplanes
   fr%planes = v%planes
   fr%bg_inf = ieee_value(0.0_real32, ieee_positive_inf)
   do k = 1_int32, 3_int32
      fr%bg(k) = byte_of(v%background(k))
   enddo
   fr%bg(4) = -1_int8
   v%nbases = 0_int32
   if (.not. allocated(v%bases)) allocate(v%bases(2, max(v%nmesh, 4_int32)))
   if (size(v%bases, 2) < v%nmesh) then
      allocate(bs(2, v%nmesh))
      call move_alloc(bs, v%bases)
   endif
   base = 0_int32
   do i = 1_int32, v%nmesh
      associate(m => v%meshes(i)%m)
         if (.not. m%visible) cycle
         if (.not. m%table_ok) call load_table(m)
         if (allocated(m%sv)) then
            if (size(m%sv, kind=int64) /= m%nv) deallocate(m%sv)
         endif
         if (.not. allocated(m%sv)) then
            allocate(m%sv(m%nv))
            m%sv = VTX0
         endif
         m%base = base
         if (m%kind /= K_LINES) then
            v%nbases = v%nbases + 1_int32
            v%bases(1, v%nbases) = base
            v%bases(2, v%nbases) = i
            base = base + int(m%ntri, int32)
         endif
      endassociate
   enddo
   nt = max(1_int32, min(v%threads, h))
   job%v => v
   job%fr = fr
   job%nt = nt
   job%rows = BLOCK_ROWS
   job%nb = (h + BLOCK_ROWS - 1_int32) / BLOCK_ROWS
   job%phase = 1_int32
   call parallel(job, nt)
   ! one thread: one block, every mesh walked (nothing to share out); else blocks of BLOCK_ROWS taken by whichever
   ! thread is free, each walking the elements binned to it
   binned = .false.
   if (nt > 1_int32) then
      if (bins_ready(job, .false., v%tbins)) binned = bins_ready(job, .true., v%sbins)
   endif
   rows = merge(BLOCK_ROWS, h, binned)
   nb = (h + rows - 1_int32) / rows
   job%phase = 3_int32
   job%rows = rows
   job%nb = nb
   job%binned = binned
   k = int(SDL_SetAtomicInt(job%next, 0_c_int), int32)
   call parallel(job, merge(nt, 1_int32, binned))
   ! a list keeps the largest size it ever needed: those holding less than half shrink
   call shrink(v%tbins)
   call shrink(v%sbins)
   v%renders = v%renders + 1_int32
   v%ms = (figure_time() - t0) * 1000.0_real64
   contains
      subroutine shrink(bins)
      !< The lists whose capacity passes twice their size by 4096 shrunk.
      type(v3_bins), intent(inout) :: bins !< Bins.
      integer(int32)               :: p, q !< Counters.

      if (.not. allocated(bins%k)) return
      do p = 1_int32, size(bins%k, kind=int32)
         if (.not. allocated(bins%k(p)%b)) cycle
         do q = 1_int32, size(bins%k(p)%b, kind=int32)
            if (bins%k(p)%b(q)%cap > 2_int64 * bins%k(p)%b(q)%n + 4096_int64) call list_shrink(bins%k(p)%b(q))
         enddo
      enddo
      endsubroutine shrink
   endsubroutine v3_render

   recursive subroutine size_to(a, n)
   !< A byte array of n values (allocated again only when its size differs).
   integer(int8), allocatable, intent(inout) :: a(:) !< Array.
   integer(int64),             intent(in)    :: n    !< Values.

   if (allocated(a)) then
      if (size(a, kind=int64) == n) return
      deallocate(a)
   endif
   allocate(a(n))
   endsubroutine size_to

   recursive function v3_cache_bytes(v) result(bytes)
   !< The per-render caches' bytes (`cache_bytes`): 64 a vertex, 4 an element of the bins' capacities.
   type(v3_view), intent(in) :: v     !< View.
   integer(int64)            :: bytes !< Bytes.
   integer(int32)            :: i     !< Mesh.

   bytes = 0_int64
   do i = 1_int32, v%nmesh
      if (allocated(v%meshes(i)%m%sv)) bytes = bytes + size(v%meshes(i)%m%sv, kind=int64) * VTX_BYTES
   enddo
   bytes = bytes + bins_bytes(v%tbins) + bins_bytes(v%sbins)
   contains
      function bins_bytes(bins) result(bb)
      !< A set of bins' bytes.
      type(v3_bins), intent(in) :: bins !< Bins.
      integer(int64)            :: bb   !< Bytes.
      integer(int32)            :: p, q !< Counters.

      bb = 0_int64
      if (.not. allocated(bins%k)) return
      do p = 1_int32, size(bins%k, kind=int32)
         if (.not. allocated(bins%k(p)%b)) cycle
         do q = 1_int32, size(bins%k(p)%b, kind=int32)
            bb = bb + 4_int64 * bins%k(p)%b(q)%cap
         enddo
      enddo
      endfunction bins_bytes
   endfunction v3_cache_bytes

   recursive subroutine v3_release_caches(v)
   !< The per-render caches freed (`release_caches`).
   type(v3_view), intent(inout) :: v !< View.
   integer(int32)               :: i !< Mesh.

   if (v3_cache_bytes(v) == 0_int64) return
   do i = 1_int32, v%nmesh
      if (allocated(v%meshes(i)%m%sv)) deallocate(v%meshes(i)%m%sv)
   enddo
   call reset(v%tbins)
   call reset(v%sbins)
   contains
      subroutine reset(bins)
      !< `bins_t()`.
      type(v3_bins), intent(inout) :: bins !< Bins.

      if (allocated(bins%k)) deallocate(bins%k)
      if (allocated(bins%mesh_of)) deallocate(bins%mesh_of)
      if (allocated(bins%first)) deallocate(bins%first)
      bins%nm = 0_int32
      endsubroutine reset
   endsubroutine v3_release_caches

   recursive function v3_pick_at(v, x, y) result(p)
   !< The pick at pixel (x, y) of the widget (scaled to the last render).
   type(v3_view), intent(in) :: v    !< View.
   real(real64),  intent(in) :: x, y !< Pixel.
   type(v3_pick)             :: p    !< Pick.
   real(real64)              :: sx, sy, ndc(0:3), q(0:3) !< Scaled pixel, NDC, world.
   integer(int32)            :: ix, iy, id, mi, b0, k, r, c !< Pixel, id, mesh, base, counters.
   integer(int64)            :: kp   !< Pixel index.

   p%hit = 0_int32 ! (component by component: see figure_view3d_native's `pick_none`)
   p%mesh = 0_int32
   p%element = 0_int64
   p%point(1) = 0.0_real64
   p%point(2) = 0.0_real64
   p%point(3) = 0.0_real64
   if (v%rw <= 0_int32 .or. v%vw <= 0_int32 .or. v%vh <= 0_int32) return
   sx = x * real(v%rw, real64) / real(v%vw, real64)
   sy = y * real(v%rh, real64) / real(v%vh, real64)
   if (.not. (sx >= 0.0_real64 .and. sx < real(v%rw, real64))) return
   if (.not. (sy >= 0.0_real64 .and. sy < real(v%rh, real64))) return
   ix = int(floor(sx), int32)
   iy = int(floor(sy), int32)
   kp = int(iy, int64) * int(v%rw, int64) + int(ix, int64)
   id = v%ids(kp + 1_int64)
   if (id < 0_int32) return
   mi = -1_int32
   b0 = 0_int32
   do k = 1_int32, v%nbases
      if (v%bases(1, k) <= id) then
         mi = v%bases(2, k)
         b0 = v%bases(1, k)
      endif
   enddo
   if (mi < 1_int32 .or. mi > v%nmesh) return
   associate(m => v%meshes(mi)%m)
      p%hit = 1_int32
      p%mesh = m%id
      p%element = int((id - b0) / merge(1_int32, 2_int32, m%kind == K_TRIANGLES), int64) + 1_int64
   endassociate
   ndc(0) = ((real(ix, real64) + 0.5_real64) / real(v%rw, real64)) * 2.0_real64 - 1.0_real64
   ndc(1) = 1.0_real64 - ((real(iy, real64) + 0.5_real64) / real(v%rh, real64)) * 2.0_real64
   ndc(2) = real(v%depth(kp + 1_int64), real64)
   ndc(3) = 1.0_real64
   q = 0.0_real64
   do r = 0_int32, 3_int32
      do c = 0_int32, 3_int32
         q(r) = q(r) + v%inv(c * 4_int32 + r + 1_int32) * ndc(c)
      enddo
   enddo
   if (q(3) /= 0.0_real64) p%point = q(0:2) / q(3)
   endfunction v3_pick_at
endmodule figure_view3d_raster
