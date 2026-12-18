!< figure_texture, RGBA images on the GPU, drawn by `ig_image` and `ip_image`, and PNG or JPEG files read into pixels.
module figure_texture
!< figure_texture, RGBA images on the GPU, drawn by `ig_image` and `ip_image`, and PNG or JPEG files read into pixels.
!<
!< A texture is the one retained resource of FIGURE: the image lives on the GPU between frames, so the program uploads
!< pixels only when they change, not every frame.
!<
!<```fortran
!< type(texture_object) :: tex
!< integer(int8)        :: rgba(4, 640, 480)    ! rgba(:, i, j): pixel (i, j), channels R, G, B, A
!< call tex%init(640, 480)
!< call tex%update(rgba)                       ! one upload, straight from the array: no copy
!< ... call ig_image(tex) or ip_image('field', tex, xmin, xmax, ymin, ymax) every frame
!< call tex%destroy()
!<```
!<
!< Pixels are `integer(int8)` bytes: values 128-255 are stored as their two's-complement bit pattern (-128..-1), so
!< `int(v - merge(256, 0, v > 127), int8)` converts a 0-255 integer `v`. `rgba(:, i, j)` is the pixel in column `i` and
!< row `j`: in Fortran's column-major order that is exactly OpenGL's layout (channels, then a row, then the next row),
!< so the array is uploaded in place.
!<
!< `fig_read_image(path, rgba)` reads a PNG or a JPEG file into such an array (allocated to `rgba(4, width, height)`,
!< row 1 the file's top row); it draws nothing, so a task may call it. `tex%load(path)` reads a file into a texture.
use, intrinsic :: iso_c_binding, only : c_f_pointer, c_int, c_loc, c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_im_types, only : im_texture_ref

implicit none
private
public :: texture_object, texture_ref, fig_read_image

type :: texture_object
   !< An RGBA texture, 8 bits per channel.
   !<
   !< No finaliser: an intrinsic assignment or a function result would finalise a copy and destroy the texture the
   !< original still uses. Call `destroy` (or let `app%destroy` release the textures left).
   integer(c_long_long), private :: id = 0_c_long_long     !< ImTextureID; 0: no texture.
   integer(int32),       private :: nx = 0_int32           !< Width [pixels].
   integer(int32),       private :: ny = 0_int32           !< Height [pixels].
   contains
      procedure, pass(self) :: init => tex_init !< Create the texture.
      procedure, pass(self) :: update => tex_update !< Upload all its pixels.
      procedure, pass(self) :: load => tex_load !< Create it from a PNG or JPEG file.
      procedure, pass(self) :: destroy => tex_destroy !< Release it.
      procedure, pass(self) :: width => tex_width !< Width [pixels].
      procedure, pass(self) :: height => tex_height !< Height [pixels].
      procedure, pass(self) :: is_initialized => tex_is_initialized !< Whether it exists.
endtype texture_object

interface
   module recursive subroutine tex_init(self, width, height, smooth, stat)
   !< Create a `width` x `height` texture (contents undefined until `update`); an existing one is destroyed first.
   class(texture_object), intent(inout)         :: self   !< Texture.
   integer(int32),        intent(in)            :: width  !< Width [pixels].
   integer(int32),        intent(in)            :: height !< Height [pixels].
   logical,               intent(in),  optional :: smooth !< Linear filtering when scaled (default: nearest, sharp pixels).
   integer(int32),        intent(out), optional :: stat   !< Status.
   endsubroutine tex_init

   module recursive subroutine tex_update(self, rgba, stat)
   !< Upload all the pixels, `rgba(4, width, height)`, in place (no copy); the array may change after the call.
   class(texture_object), intent(in)                     :: self       !< Texture.
   integer(int8),         intent(in), contiguous, target :: rgba(:,:,:) !< Pixels: rgba(:, i, j) = R, G, B, A of (i, j).
   integer(int32),        intent(out), optional          :: stat       !< Status.
   endsubroutine tex_update

   module recursive subroutine tex_load(self, path, smooth, stat)
   !< Create the texture from a PNG or JPEG file, its size the image's, and upload the pixels (`fig_read_image`, then
   !< `init` and `update`); an existing texture is replaced. On a failure to read the file the texture is left as it
   !< was. Main thread only, as `init`.
   class(texture_object), intent(inout)         :: self        !< Texture.
   character(len=*),      intent(in)            :: path        !< File name (UTF-8).
   logical,               intent(in),  optional :: smooth      !< Linear filtering when scaled (default: nearest).
   integer(int32),        intent(out), optional :: stat        !< Status: as `fig_read_image`, then as `init`.
   endsubroutine tex_load

   module recursive subroutine tex_destroy(self)
   !< Release the texture (safe in any state). From a task: refused, the texture kept (the GPU texture belongs to the
   !< main thread), the task's status `FIG_ERR_STATE` naming `texture_object%destroy`.
   class(texture_object), intent(inout) :: self !< Texture.
   endsubroutine tex_destroy

   module pure function tex_width(self) result(w)
   !< Width [pixels] (0 when not initialized).
   class(texture_object), intent(in) :: self !< Texture.
   integer(int32)                    :: w    !< Width.
   endfunction tex_width

   module pure function tex_height(self) result(h)
   !< Height [pixels] (0 when not initialized).
   class(texture_object), intent(in) :: self !< Texture.
   integer(int32)                    :: h    !< Height.
   endfunction tex_height

   module pure function tex_is_initialized(self) result(yes)
   !< Whether the texture exists.
   class(texture_object), intent(in) :: self !< Texture.
   logical                           :: yes  !< Initialized.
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
   endsubroutine fig_read_image

   module pure function texture_ref(tex) result(ref)
   !< The `ImTextureRef` of a texture, for the figure_* modules that draw it (not exported by `figure`).
   type(texture_object), intent(in) :: tex !< Texture.
   type(im_texture_ref)             :: ref !< Reference: user texture, by id.
   endfunction texture_ref
endinterface
endmodule figure_texture
