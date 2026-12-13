!< figure_core_fonts, the core's font atlas calls: fonts added from bytes, Dear ImGui's bitmap font, a font's sources.
module figure_core_fonts
!< figure_core_fonts, the core's font atlas calls: fonts added from bytes, Dear ImGui's bitmap font, a font's sources.
!<
!< szaghi/figure#15 G3 H9, implementation B of the seam (src/paths/fortran/core/seam/): A's public interface
!< (src/paths/imgui/core/figure_core_fonts.F90) over the context's atlas (figure_core_state's `cs_ctx%atlas`,
!< figure_ui_atlas):
!<
!< - a font added from a font file's bytes (`core_font_add_ttf`: `atlas_add_font` with a `font_config` as Dear ImGui's
!<   constructor makes it, a name, a vertical glyph offset, a bound on the advances, `merge_mode` and `dst_font` for a
!<   source merged into a font); the bytes are copied into the atlas (B's atlas owns its sources' bytes, A's does not:
!<   the caller keeps them alive either way);
!< - Dear ImGui's own bitmap font (`core_font_add_default_bitmap`: `atlas_add_font_default_bitmap` with a template, as
!<   A passes one);
!< - a font's sources: their number, one's reference size and bytes (the atlas' copy), one's bound on the advances and
!<   name changed;
!< - the default font (figure_core_state's `cs_font_default`, Dear ImGui's `io.FontDefault`: 0 the atlas' first),
!<   used by `core_new_frame`.
!<
!< A font is a `type(c_ptr)` that encodes the atlas font's handle (figure_core_state's `core_font_ptr`,
!< `core_font_index`), never dereferenced. Without a context a font cannot be added (null).
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_float, c_int, c_int8_t, c_loc, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_core_state, only : core_font_index, core_font_ptr, cs_ctx, cs_font_default
use figure_ui_atlas, only : atlas_add_font, atlas_add_font_default_bitmap, font_config

implicit none
private
public :: core_font_add_ttf, core_font_add_default_bitmap
public :: core_font_sources, core_font_source, core_font_source_set
public :: core_font_default, core_font_set_default

integer(int32), parameter :: NAME_CAP = 40_int32 !< `ImFontConfig::Name`'s bytes, its NUL included.

contains
   recursive function core_font_add_ttf(data, data_size, size_pixels, name, merge_into, glyph_offset_y, &
                                        glyph_max_advance_x) result(font)
   !< A font file's bytes added to the atlas: a new font, or merged into `merge_into` as its next source (the glyphs
   !< its sources before lack). The bytes are not copied nor owned: they must stay where they are while the atlas
   !< lives. `name` is the source's name (its first 39 bytes, as `snprintf` into `ImFontConfig::Name`). Null on a
   !< failure. B: `atlas_add_font` (the bytes copied).
   type(c_ptr),      intent(in) :: data                !< The font file's bytes.
   integer(c_int),   intent(in) :: data_size           !< Their number.
   real(c_float),    intent(in) :: size_pixels         !< Reference size [pixels].
   character(len=*), intent(in) :: name                !< The source's name.
   type(c_ptr),      intent(in) :: merge_into          !< The font merged into (null: a new font).
   real(c_float),    intent(in) :: glyph_offset_y      !< Vertical offset of every glyph at the reference size [pixels].
   real(c_float),    intent(in) :: glyph_max_advance_x !< Greatest advance at the reference size [pixels].
   type(c_ptr)                  :: font                !< The font (`ImFont*`: the one merged into when merged).
   type(font_config)            :: cfg                 !< The configuration.
   integer(c_int8_t), pointer   :: bytes(:)            !< The bytes.
   integer(int32)               :: f                   !< The atlas font.

   font = c_null_ptr
   if (.not. allocated(cs_ctx) .or. .not. c_associated(data) .or. data_size <= 0_c_int) return
   cfg = font_config()
   cfg%merge_mode = c_associated(merge_into)
   if (cfg%merge_mode) then
      cfg%dst_font = core_font_index(merge_into)
      if (cfg%dst_font <= 0_int32 .or. cfg%dst_font > cs_ctx%atlas%nfont) return
   endif
   cfg%glyph_offset(2) = glyph_offset_y
   cfg%glyph_max_advance_x = glyph_max_advance_x
   cfg%name = name(1:min(len(name), NAME_CAP - 1_int32))
   call c_f_pointer(data, bytes, [data_size])
   f = atlas_add_font(cs_ctx%atlas, bytes, size_pixels, cfg)
   font = core_font_ptr(f)
   endfunction core_font_add_ttf

   recursive function core_font_add_default_bitmap(size_pixels, glyph_max_advance_x) result(font)
   !< Dear ImGui's own bitmap font (ProggyClean) added to the atlas at an explicit reference size, its advances bound.
   !< B: `atlas_add_font_default_bitmap` with a template (Dear ImGui's constructor's defaults, as A passes one).
   real(c_float), intent(in) :: size_pixels         !< Reference size [pixels].
   real(c_float), intent(in) :: glyph_max_advance_x !< Greatest advance at the reference size [pixels].
   type(c_ptr)               :: font                !< The font (`ImFont*`).
   type(font_config)         :: cfg                 !< The configuration.

   font = c_null_ptr
   if (.not. allocated(cs_ctx)) return
   cfg = font_config()
   cfg%size_pixels = size_pixels
   cfg%glyph_max_advance_x = glyph_max_advance_x
   font = core_font_ptr(atlas_add_font_default_bitmap(cs_ctx%atlas, cfg))
   endfunction core_font_add_default_bitmap

   recursive function core_font_sources(font) result(n)
   !< A font's sources (`ImFont::Sources.Size`); 0 for a null font.
   type(c_ptr), intent(in) :: font !< `ImFont*`.
   integer(int32)          :: n    !< Sources.
   integer(int32)          :: f    !< The atlas font.

   n = 0_int32
   f = font_of(font)
   if (f == 0_int32) return
   n = cs_ctx%atlas%font(f)%nsrc
   endfunction core_font_sources

   recursive subroutine core_font_source(font, k, size_pixels, data, data_size)
   !< A font's source `k` (1-based, in 1 to `core_font_sources`): its reference size and its bytes (B: the atlas' copy).
   type(c_ptr),    intent(in)  :: font        !< `ImFont*`.
   integer(int32), intent(in)  :: k           !< Source.
   real(c_float),  intent(out) :: size_pixels !< Reference size [pixels].
   type(c_ptr),    intent(out) :: data        !< Its bytes.
   integer(c_int), intent(out) :: data_size   !< Their number.
   integer(int32)              :: s           !< The source.

   size_pixels = 0.0_c_float
   data = c_null_ptr
   data_size = 0_c_int
   s = source_of(font, k)
   if (s == 0_int32) return
   size_pixels = cs_ctx%atlas%src(s)%cfg%size_pixels
   if (.not. allocated(cs_ctx%atlas%src(s)%data)) return
   if (size(cs_ctx%atlas%src(s)%data) == 0) return
   data = c_loc_i8(cs_ctx%atlas%src(s)%data)
   data_size = int(size(cs_ctx%atlas%src(s)%data), c_int)
   endsubroutine core_font_source

   recursive subroutine core_font_source_set(font, k, glyph_max_advance_x, name)
   !< A font's source `k` (1-based) changed: its bound on the advances and, if given, its name (its first 39 bytes).
   !< Before the font draws a glyph (a source's configuration is read as glyphs are baked).
   type(c_ptr),      intent(in)           :: font                !< `ImFont*`.
   integer(int32),   intent(in)           :: k                   !< Source.
   real(c_float),    intent(in)           :: glyph_max_advance_x !< Greatest advance at the reference size [pixels].
   character(len=*), intent(in), optional :: name                !< Name.
   integer(int32)                         :: s                   !< The source.

   s = source_of(font, k)
   if (s == 0_int32) return
   cs_ctx%atlas%src(s)%cfg%glyph_max_advance_x = glyph_max_advance_x
   if (present(name)) cs_ctx%atlas%src(s)%cfg%name = name(1:min(len(name), NAME_CAP - 1_int32))
   endsubroutine core_font_source_set

   recursive function core_font_default() result(font)
   !< The default font (`ImGuiIO::FontDefault`; null: the atlas' first). B: `cs_font_default`.
   type(c_ptr) :: font !< `ImFont*`.

   font = core_font_ptr(cs_font_default)
   endfunction core_font_default

   recursive subroutine core_font_set_default(font)
   !< Make a font the default (`ImGuiIO::FontDefault`), from the next frame. B: `cs_font_default`.
   type(c_ptr), intent(in) :: font !< `ImFont*`.

   cs_font_default = core_font_index(font)
   endsubroutine core_font_set_default

   ! ---- private ---------------------------------------------------------------------------------------------------------
   recursive function font_of(font) result(f)
   !< The atlas font a seam's font stands for, 0 for null, out of range or without a context.
   type(c_ptr), intent(in) :: font !< `ImFont*`.
   integer(int32)          :: f    !< The atlas font.

   f = 0_int32
   if (.not. allocated(cs_ctx)) return
   f = core_font_index(font)
   if (f < 0_int32 .or. f > cs_ctx%atlas%nfont) f = 0_int32
   endfunction font_of

   recursive function source_of(font, k) result(s)
   !< A font's source `k` (1-based) as the atlas' source index, 0 if none.
   type(c_ptr),    intent(in) :: font !< `ImFont*`.
   integer(int32), intent(in) :: k    !< Source.
   integer(int32)             :: s    !< The atlas source.
   integer(int32)             :: f    !< The atlas font.

   s = 0_int32
   f = font_of(font)
   if (f == 0_int32) return
   if (k < 1_int32 .or. k > cs_ctx%atlas%font(f)%nsrc) return
   s = cs_ctx%atlas%font(f)%src(k)
   endfunction source_of

   function c_loc_i8(a) result(p)
   !< The address of a source's bytes.
   integer(c_int8_t), intent(in), target :: a(:) !< Bytes.
   type(c_ptr)                           :: p    !< Address.

   p = c_loc(a(1))
   endfunction c_loc_i8
endmodule figure_core_fonts
