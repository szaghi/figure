!< figure_texture_impl, the procedures of figure_texture: a submodule, so that a `use figure_texture` reads
submodule (figure_texture) figure_texture_impl
!< figure_texture_impl, the procedures of figure_texture: a submodule, so that a `use figure_texture` reads
!< the interfaces only (szaghi/figure#18; nvfortran reads every module a module uses, its private uses too).
use figure_base, only : figure_check, figure_fail, figure_refused
use figure_hub_loop, only : loop_texture_create, loop_texture_destroy, loop_texture_update
use figure_hub_leaves, only : hub_error_get
use figure_image_files, only : img_free, img_read

implicit none

contains
   module recursive subroutine tex_init(self, width, height, smooth, stat)
   !< Create a `width` x `height` texture (contents undefined until `update`); an existing one is destroyed first.
   class(texture_object), intent(inout)         :: self   !< Texture.
   integer(int32),        intent(in)            :: width  !< Width [pixels].
   integer(int32),        intent(in)            :: height !< Height [pixels].
   logical,               intent(in),  optional :: smooth !< Linear filtering when scaled (default: nearest, sharp pixels).
   integer(int32),        intent(out), optional :: stat   !< Status.
   integer(c_int)                               :: s      !< Filtering flag.
   integer(c_int)                               :: status !< Native status.

   if (figure_refused('texture_object%init', stat)) return ! a task does not draw
   call self%destroy()
   s = 0_c_int
   if (present(smooth)) s = merge(1_c_int, 0_c_int, smooth)
   status = loop_texture_create(int(width, c_int), int(height, c_int), s, self%id)
   if (status == FIG_OK) then
      self%nx = width
      self%ny = height
   endif
   call figure_check(status, stat)
   endsubroutine tex_init

   module recursive subroutine tex_update(self, rgba, stat)
   !< Upload all the pixels, `rgba(4, width, height)`, in place (no copy); the array may change after the call.
   class(texture_object), intent(in)                     :: self       !< Texture.
   integer(int8),         intent(in), contiguous, target :: rgba(:,:,:) !< Pixels: rgba(:, i, j) = R, G, B, A of (i, j).
   integer(int32),        intent(out), optional          :: stat       !< Status.

   if (figure_refused('texture_object%update', stat)) return ! a task does not draw
   if (self%id == 0_c_long_long) then
      call figure_fail(FIG_ERR_STATE, 'texture%update: the texture is not initialized', stat)
      return
   endif
   if (size(rgba, 1, kind=int64) /= 4_int64 .or. size(rgba, 2, kind=int64) /= int(self%nx, int64) .or. &
       size(rgba, 3, kind=int64) /= int(self%ny, int64)) then
      call figure_fail(FIG_ERR_ARGUMENT, 'texture%update: pixels must be rgba(4, width, height)', stat)
      return
   endif
   call figure_check(loop_texture_update(self%id, int(self%nx, c_int), int(self%ny, c_int), c_loc(rgba)), stat)
   endsubroutine tex_update

   module recursive subroutine tex_load(self, path, smooth, stat)
   !< Create the texture from a PNG or JPEG file, its size the image's, and upload the pixels (`fig_read_image`, then
   !< `init` and `update`); an existing texture is replaced. On a failure to read the file the texture is left as it
   !< was. Main thread only, as `init`.
   class(texture_object), intent(inout)         :: self        !< Texture.
   character(len=*),      intent(in)            :: path        !< File name (UTF-8).
   logical,               intent(in),  optional :: smooth      !< Linear filtering when scaled (default: nearest).
   integer(int32),        intent(out), optional :: stat        !< Status: as `fig_read_image`, then as `init`.
   integer(int8), allocatable, target           :: rgba(:,:,:) !< The image's pixels.
   integer(int32)                               :: s           !< Status of a step.

   if (figure_refused('texture_object%load', stat)) return ! a task does not draw
   call read_image('texture_object%load', path, rgba, s)
   if (s /= FIG_OK) then
      call figure_check(int(s, c_int), stat)
      return
   endif
   call self%init(int(size(rgba, 2), int32), int(size(rgba, 3), int32), smooth, s)
   if (s == FIG_OK) call self%update(rgba, s)
   call figure_check(int(s, c_int), stat)
   endsubroutine tex_load

   module recursive subroutine tex_destroy(self)
   !< Release the texture (safe in any state). From a task: refused, the texture kept (the GPU texture belongs to the
   !< main thread), the task's status `FIG_ERR_STATE` naming `texture_object%destroy`.
   class(texture_object), intent(inout) :: self !< Texture.

   if (figure_refused('texture_object%destroy')) return ! a task does not release GPU resources
   if (self%id /= 0_c_long_long) call loop_texture_destroy(self%id)
   self%id = 0_c_long_long
   self%nx = 0_int32
   self%ny = 0_int32
   endsubroutine tex_destroy

   module pure function tex_width(self) result(w)
   !< Width [pixels] (0 when not initialized).
   class(texture_object), intent(in) :: self !< Texture.
   integer(int32)                    :: w    !< Width.

   w = self%nx
   endfunction tex_width

   module pure function tex_height(self) result(h)
   !< Height [pixels] (0 when not initialized).
   class(texture_object), intent(in) :: self !< Texture.
   integer(int32)                    :: h    !< Height.

   h = self%ny
   endfunction tex_height

   module pure function tex_is_initialized(self) result(yes)
   !< Whether the texture exists.
   class(texture_object), intent(in) :: self !< Texture.
   logical                           :: yes  !< Initialized.

   yes = self%id /= 0_c_long_long
   endfunction tex_is_initialized

   module recursive subroutine fig_read_image(path, rgba, stat)
   !< Read a PNG or JPEG file into RGBA pixels: `rgba` is allocated to `rgba(4, width, height)`, `rgba(:, i, j)` the
   !< red, green, blue and alpha bytes of the pixel in column `i` (left to right) and row `j` (**top to bottom**, the
   !< file's order), the layout `tex%update` takes. A grey image gives R = G = B; an image without alpha gives A = 255
   !< (-1_int8). Draws nothing: a task may call it. On a failure `rgba` is left unallocated.
   character(len=*),           intent(in)            :: path        !< File name (UTF-8).
   integer(int8), allocatable, intent(out)           :: rgba(:,:,:) !< Pixels: rgba(:, i, j) = R, G, B, A of (i, j).
   integer(int32),             intent(out), optional :: stat        !< Status: `FIG_ERR_FAILED` if the file cannot be
                                                                    !< read, `FIG_ERR_ARGUMENT` if it is not a PNG or a
                                                                    !< JPEG, or cannot be decoded.
   integer(int32)                                    :: s           !< Status.

   call read_image('fig_read_image', path, rgba, s)
   call figure_check(int(s, c_int), stat)
   endsubroutine fig_read_image

   recursive subroutine read_image(name, path, rgba, stat)
   !< `fig_read_image` for the procedure `name`, which starts the message of a failure.
   character(len=*),           intent(in)  :: name        !< The public procedure.
   character(len=*),           intent(in)  :: path        !< File name (UTF-8).
   integer(int8), allocatable, intent(out) :: rgba(:,:,:) !< Pixels.
   integer(int32),             intent(out) :: stat        !< Status.
   type(c_ptr)                             :: p           !< The decoder's pixels.
   integer(int8), pointer                  :: q(:,:,:)    !< The same, as an array.
   integer(c_int)                          :: w           !< Width [pixels].
   integer(c_int)                          :: h           !< Height [pixels].
   integer(c_int)                          :: status      !< Native status.
   integer(int32)                          :: ierr        !< Allocation status.
   character(len=:), allocatable           :: why         !< img_read's message.

   status = img_read(path, p, w, h)
   if (status /= FIG_OK) then
      call hub_error_get(why) ! not figure_last_error(): a task and the main thread run this call at once, and gfortran
                              ! keeps a deferred-length function result's length in a static of the caller
      call figure_fail(status, name//': '//why, stat)
      return
   endif
   call c_f_pointer(p, q, [4_int64, int(w, int64), int(h, int64)])
   allocate(rgba(4, w, h), stat=ierr)
   if (ierr /= 0) then
      call img_free(p)
      call figure_fail(FIG_ERR_FAILED, name//": '"//path//"': out of memory", stat)
      return
   endif
   rgba(:,:,:) = q
   call img_free(p)
   stat = int(FIG_OK, int32)
   endsubroutine read_image

   module pure function texture_ref(tex) result(ref)
   !< The `ImTextureRef` of a texture, for the figure_* modules that draw it (not exported by `figure`).
   type(texture_object), intent(in) :: tex !< Texture.
   type(im_texture_ref)             :: ref !< Reference: user texture, by id.

   ref%TexData = c_null_ptr
   ref%TexID = tex%id
   endfunction texture_ref
endsubmodule figure_texture_impl
