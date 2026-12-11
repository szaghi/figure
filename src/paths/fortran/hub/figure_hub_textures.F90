!< figure_hub_textures, the program's textures of the Fortran path's headless loop: made, updated, destroyed, read.
module figure_hub_textures
!< figure_hub_textures, the program's textures of the Fortran path's headless loop: made, updated, destroyed, read.
!<
!< szaghi/figure#15 G3, H4 (S3). Path-only, below the seam `figure_hub_loop` (which gives these names to src/lib's
!< figure_texture): native/figure_native.cpp's `st.textures` of headless mode, `next_headless_texture`,
!< `fig_texture_create`, `fig_texture_update`, `fig_texture_destroy` and `cpu_texture`, with their arguments, statuses
!< and messages. Its own module, not figure_hub_loop's: the CPU renderer reads the pixels (figure_render_imgui's
!< `texture_of`) and the loop calls the renderer. While the Fortran loop runs (`hub_loop_active`, headless mode) the
!< textures are kept here: ids from 1, never reused within a session, the pixels kept for the CPU renderer (transparent
!< until the first update); otherwise each procedure calls the hub's C entry, so that a module rerouted here behaves
!< as before while the C++ loop runs. The hub's own entries reach this registry through `fig_set_loop_hooks`
!< (`hook_texture_create`, `hook_texture_update`, `hook_texture_destroy`, registered by the Fortran loop's init).
!< The registry is an `allocatable, target` module array, a texture's pixels an allocatable component of its element:
!< the renderer gets their address with `c_loc` of the element's component (nvfortran's S-0468 forbids it through a
!< pointer component). Main thread only (a task is refused, as the C++ refuses it); every procedure is `recursive`.
use, intrinsic :: iso_c_binding, only : c_int, c_loc, c_long_long, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int64
use figure_c_native, only : FIG_ERR_ARGUMENT, FIG_ERR_STATE, FIG_OK, fig_cpu_texture, fig_texture_create, &
                            fig_texture_destroy, fig_texture_update
use figure_hub_state, only : hub_loop_active
use figure_os_sdl, only : os_fail
use figure_os_task, only : os_task_refuse

implicit none
private
public :: loop_texture_create, loop_texture_update, loop_texture_destroy, loop_cpu_texture
public :: textures_reset
public :: hook_texture_create, hook_texture_update, hook_texture_destroy

type :: texture_t
   !< A program's texture (`state_t::texture_t`).
   integer(c_long_long)       :: id = 0_c_long_long !< Its id (`ImTextureID`).
   integer(c_int)             :: width = 0_c_int    !< Width [pixels].
   integer(c_int)             :: height = 0_c_int   !< Height [pixels].
   logical                    :: smooth = .false.   !< Linear filtering when scaled.
   integer(int8), allocatable :: rgba(:)            !< Pixels, RGBA, rows from the top.
endtype texture_t

type(texture_t), allocatable, target, save :: tex(:)                     !< The textures (tex(1:ntex)).
integer,                              save :: ntex = 0                   !< Textures.
integer(c_long_long),                 save :: next_id = 1_c_long_long    !< `next_headless_texture`.

interface
   function c_memcpy(dst, src, n) result(res) bind(C, name='memcpy')
   !< C's `memcpy`: a texture's pixels copied once, as the C++'s std::copy does (an array assignment from a pointer to
   !< the registry's target may be made through a temporary: twice the copy and an allocation the size of the
   !< texture, every update).
   import :: c_ptr, c_size_t
   type(c_ptr),       value :: dst !< Destination.
   type(c_ptr),       value :: src !< Source.
   integer(c_size_t), value :: n   !< Bytes.
   type(c_ptr)              :: res !< `dst`.
   endfunction c_memcpy
endinterface

contains
   recursive function loop_texture_create(width, height, smooth, id) result(status)
   !< `fig_texture_create`: a `width` x `height` texture, its id returned (0 on a failure); transparent until updated.
   integer(c_int),       intent(in)  :: width  !< Width [pixels].
   integer(c_int),       intent(in)  :: height !< Height [pixels].
   integer(c_int),       intent(in)  :: smooth !< 1: linear filtering, 0 nearest.
   integer(c_long_long), intent(out) :: id     !< Its id.
   integer(c_int)                    :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_texture_create(width, height, smooth, id)
      return
   endif
   status = create(width, height, smooth, id)
   endfunction loop_texture_create

   recursive function loop_texture_update(id, width, height, rgba) result(status)
   !< `fig_texture_update`: all the pixels of texture `id` (RGBA, rows from the top, `width` x `height` as created).
   integer(c_long_long), intent(in) :: id     !< Texture.
   integer(c_int),       intent(in) :: width  !< Width [pixels].
   integer(c_int),       intent(in) :: height !< Height [pixels].
   type(c_ptr),          intent(in) :: rgba   !< Pixels.
   integer(c_int)                   :: status !< Status.

   if (.not. hub_loop_active()) then
      status = fig_texture_update(id, width, height, rgba)
      return
   endif
   status = update(id, width, height, rgba)
   endfunction loop_texture_update

   recursive subroutine loop_texture_destroy(id)
   !< `fig_texture_destroy`: texture `id` released (an unknown id: nothing).
   integer(c_long_long), intent(in) :: id !< Texture.

   if (.not. hub_loop_active()) then
      call fig_texture_destroy(id)
      return
   endif
   call destroy(id)
   endsubroutine loop_texture_destroy

   recursive function loop_cpu_texture(id, width, height, channels, pixels, smooth) result(found)
   !< `fig_cpu_texture`: a texture's pixels as the CPU renderer reads them (RGBA, rows from the top): 1 with them, 0
   !< when it has none.
   integer(c_long_long), intent(in)  :: id       !< Texture.
   integer(c_int),       intent(out) :: width    !< Width [pixels].
   integer(c_int),       intent(out) :: height   !< Height [pixels].
   integer(c_int),       intent(out) :: channels !< Bytes a pixel (4).
   type(c_ptr),          intent(out) :: pixels   !< Pixels.
   integer(c_int),       intent(out) :: smooth   !< 1 linear, 0 nearest.
   integer(c_int)                    :: found    !< 1 found.
   integer                           :: k        !< Texture.

   if (.not. hub_loop_active()) then
      found = fig_cpu_texture(id, width, height, channels, pixels, smooth)
      return
   endif
   found = 0_c_int
   width = 0_c_int
   height = 0_c_int
   channels = 0_c_int
   pixels = c_null_ptr
   smooth = 0_c_int
   k = find(id)
   if (k == 0) return
   if (.not. allocated(tex(k)%rgba)) return
   if (size(tex(k)%rgba) == 0) return
   width = tex(k)%width
   height = tex(k)%height
   channels = 4_c_int
   pixels = c_loc(tex(k)%rgba(1))
   smooth = merge(1_c_int, 0_c_int, tex(k)%smooth)
   found = 1_c_int
   endfunction loop_cpu_texture

   recursive subroutine textures_reset()
   !< The Fortran loop's shutdown (`st = state_t{}`): every texture forgotten, ids from 1 again.

   ntex = 0
   if (allocated(tex)) deallocate(tex)
   next_id = 1_c_long_long
   endsubroutine textures_reset

   ! ---- the hub's entries while the Fortran loop runs (fig_set_loop_hooks) ---------------------------------------------
   recursive function hook_texture_create(width, height, smooth, id) result(status) bind(C)
   !< The hub's `fig_texture_create` while the Fortran loop runs.
   integer(c_int), value :: width  !< Width [pixels].
   integer(c_int), value :: height !< Height [pixels].
   integer(c_int), value :: smooth !< 1: linear filtering.
   integer(c_long_long)  :: id     !< Its id.
   integer(c_int)        :: status !< Status.

   status = create(width, height, smooth, id)
   endfunction hook_texture_create

   recursive function hook_texture_update(id, width, height, rgba) result(status) bind(C)
   !< The hub's `fig_texture_update` while the Fortran loop runs.
   integer(c_long_long), value :: id     !< Texture.
   integer(c_int),       value :: width  !< Width [pixels].
   integer(c_int),       value :: height !< Height [pixels].
   type(c_ptr),          value :: rgba   !< Pixels.
   integer(c_int)              :: status !< Status.

   status = update(id, width, height, rgba)
   endfunction hook_texture_update

   recursive subroutine hook_texture_destroy(id) bind(C)
   !< The hub's `fig_texture_destroy` while the Fortran loop runs.
   integer(c_long_long), value :: id !< Texture.

   call destroy(id)
   endsubroutine hook_texture_destroy

   ! ---- private --------------------------------------------------------------------------------------------------------
   recursive function create(width, height, smooth, id) result(status)
   !< `fig_texture_create`'s headless branch.
   integer(c_int),       intent(in)  :: width  !< Width [pixels].
   integer(c_int),       intent(in)  :: height !< Height [pixels].
   integer(c_int),       intent(in)  :: smooth !< 1: linear filtering.
   integer(c_long_long), intent(out) :: id     !< Its id.
   integer(c_int)                    :: status !< Status.
   type(texture_t), allocatable      :: grown(:) !< A larger registry.
   integer                           :: k      !< Texture.

   if (os_task_refuse('texture_object%init', 19_c_int) /= 0_c_int) then ! a task does not draw
      status = FIG_ERR_STATE
      return
   endif
   id = 0_c_long_long
   if (.not. hub_loop_active()) then
      status = os_fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   if (width <= 0_c_int .or. height <= 0_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'texture size must be positive')
      return
   endif
   id = next_id
   next_id = next_id + 1_c_long_long
   if (.not. allocated(tex)) allocate(tex(8))
   if (ntex == size(tex)) then
      allocate(grown(2 * size(tex)))
      do k = 1, ntex
         grown(k)%id = tex(k)%id
         grown(k)%width = tex(k)%width
         grown(k)%height = tex(k)%height
         grown(k)%smooth = tex(k)%smooth
         call move_alloc(tex(k)%rgba, grown(k)%rgba) ! the pixels stay where they are
      enddo
      call move_alloc(grown, tex)
   endif
   ntex = ntex + 1
   tex(ntex)%id = id
   tex(ntex)%width = width
   tex(ntex)%height = height
   tex(ntex)%smooth = smooth /= 0_c_int
   if (allocated(tex(ntex)%rgba)) deallocate(tex(ntex)%rgba)
   allocate(tex(ntex)%rgba(4_int64 * int(width, int64) * int(height, int64)))
   tex(ntex)%rgba = 0_int8
   status = FIG_OK
   endfunction create

   recursive function update(id, width, height, rgba) result(status)
   !< `fig_texture_update`'s headless branch: the pixels copied.
   integer(c_long_long), intent(in) :: id     !< Texture.
   integer(c_int),       intent(in) :: width  !< Width [pixels].
   integer(c_int),       intent(in) :: height !< Height [pixels].
   type(c_ptr),          intent(in) :: rgba   !< Pixels.
   integer(c_int)                   :: status !< Status.
   type(c_ptr)                      :: copied !< memcpy's result (unused).
   integer                          :: k      !< Texture.

   if (os_task_refuse('texture_object%update', 21_c_int) /= 0_c_int) then ! a task does not draw
      status = FIG_ERR_STATE
      return
   endif
   if (.not. hub_loop_active()) then
      status = os_fail(FIG_ERR_STATE, 'figure is not initialized')
      return
   endif
   k = find(id)
   if (k == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'unknown texture (destroyed, or never created)')
      return
   endif
   if (width /= tex(k)%width .or. height /= tex(k)%height) then
      status = os_fail(FIG_ERR_ARGUMENT, 'pixel array size differs from the texture size')
      return
   endif
   if (size(tex(k)%rgba) > 0) copied = c_memcpy(c_loc(tex(k)%rgba), rgba, size(tex(k)%rgba, kind=c_size_t))
   status = FIG_OK
   endfunction update

   recursive subroutine destroy(id)
   !< `fig_texture_destroy`'s headless branch: the record erased, the others kept in order.
   integer(c_long_long), intent(in) :: id !< Texture.
   integer                          :: k  !< Texture.
   integer                          :: j  !< Following texture.

   k = find(id)
   if (k == 0) return
   deallocate(tex(k)%rgba)
   do j = k, ntex - 1
      tex(j)%id = tex(j + 1)%id
      tex(j)%width = tex(j + 1)%width
      tex(j)%height = tex(j + 1)%height
      tex(j)%smooth = tex(j + 1)%smooth
      call move_alloc(tex(j + 1)%rgba, tex(j)%rgba)
   enddo
   ntex = ntex - 1
   endsubroutine destroy

   recursive function find(id) result(k)
   !< The texture with id `id` (0: none).
   integer(c_long_long), intent(in) :: id !< Texture.
   integer                          :: k  !< Its index.

   do k = 1, ntex
      if (tex(k)%id == id) return
   enddo
   k = 0
   endfunction find
endmodule figure_hub_textures
