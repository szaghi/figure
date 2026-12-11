!< figure_core_fonts, the core's font atlas calls: fonts added from bytes, Dear ImGui's bitmap font, a font's sources.
module figure_core_fonts
!< figure_core_fonts, the core's font atlas calls: fonts added from bytes, Dear ImGui's bitmap font, a font's sources.
!<
!< szaghi/figure#15 G3 H3, implementation A (over Dear ImGui, through cimgui, with no behaviour of its own): what the
!< hub's font registry (figure_font_registry on the Fortran path) asks of the core's font atlas:
!<
!< - a font added from a font file's bytes (`core_font_add_ttf`: `ImFontAtlas::AddFontFromMemoryTTF` with an
!<   `ImFontConfig` made by its constructor, the bytes not owned by the atlas, a name, a reference size, a vertical
!<   glyph offset and a bound on the advances), as a new font or merged into one as a further source;
!< - Dear ImGui's own bitmap font at a reference size (`core_font_add_default_bitmap`: `AddFontDefaultBitmap`);
!< - a font's sources: their number (`core_font_sources`), one's reference size and bytes (`core_font_source`), one's
!<   bound on the advances and name changed (`core_font_source_set`);
!< - the default font (`core_font_default`, `core_font_set_default`: `ImGuiIO::FontDefault`).
!<
!< A font is a `type(c_ptr)` (`ImFont*`, as figure_core_layout's `cl_push_font` takes it). Kept beside figure_core (one
!< module per subject): implementation B of the core provides the same names when the Fortran path moves to it
!< (figure_ui_atlas's `atlas_add_font` with `merge_mode`, `dst_font`, `glyph_offset` and `glyph_max_advance_x`, and
!< `atlas_add_font_default_bitmap`).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_int, c_int8_t, &
                                        c_int16_t, c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui, only : igGetIO_Nil

implicit none
private
public :: core_font_add_ttf, core_font_add_default_bitmap
public :: core_font_sources, core_font_source, core_font_source_set
public :: core_font_default, core_font_set_default

integer(int32), parameter :: NAME_CAP = 40_int32 !< `ImFontConfig::Name`'s bytes, its NUL included.

type, bind(C) :: im_vector
   !< `ImVector`: size, capacity, data.
   integer(c_int) :: size = 0_c_int     !< Size.
   integer(c_int) :: capacity = 0_c_int !< Capacity.
   type(c_ptr)    :: data = c_null_ptr  !< Data.
endtype im_vector

type, bind(C) :: im_font_config
   !< `ImFontConfig` (imgui.h, 1.93), up to `FontLoaderData`: only ever a view of one Dear ImGui made.
   character(kind=c_char) :: name(NAME_CAP)                  !< Name.
   type(c_ptr)            :: font_data                       !< FontData.
   integer(c_int)         :: font_data_size                  !< FontDataSize.
   logical(c_bool)        :: owned, merge_mode, pixel_snap_h  !< FontDataOwnedByAtlas, MergeMode, PixelSnapH.
   integer(c_int8_t)      :: oversample_h, oversample_v      !< OversampleH, OversampleV.
   integer(c_int16_t)     :: ellipsis_char                   !< EllipsisChar.
   real(c_float)          :: size_pixels                     !< SizePixels.
   type(c_ptr)            :: glyph_ranges, exclude_ranges    !< GlyphRanges, GlyphExcludeRanges.
   real(c_float)          :: glyph_offset(2)                 !< GlyphOffset.
   real(c_float)          :: min_advance_x, max_advance_x     !< GlyphMinAdvanceX, GlyphMaxAdvanceX.
   real(c_float)          :: extra_advance_x                 !< GlyphExtraAdvanceX.
   integer(c_int)         :: font_no, loader_flags           !< FontNo, FontLoaderFlags.
   real(c_float)          :: multiply, density, extra_scale  !< RasterizerMultiply, RasterizerDensity, ExtraSizeScale.
   integer(c_int)         :: flags                           !< Flags.
   type(c_ptr)            :: dst_font, loader, loader_data   !< DstFont, FontLoader, FontLoaderData.
endtype im_font_config

type, bind(C) :: im_font_head
   !< `ImFont`'s first members (imgui.h, 1.93), up to `Sources`.
   type(c_ptr)     :: last_baked, owner_atlas !< LastBaked, OwnerAtlas.
   integer(c_int)  :: flags                   !< Flags.
   real(c_float)   :: density                 !< CurrentRasterizerDensity.
   integer(c_int)  :: font_id                 !< FontId.
   real(c_float)   :: legacy_size             !< LegacySize.
   type(im_vector) :: sources                 !< Sources (`ImFontConfig*`).
endtype im_font_head

type, bind(C) :: im_io_fonts
   !< `ImGuiIO`'s first members (imgui.h, 1.93), up to `FontDefault`.
   integer(c_int) :: config_flags, backend_flags        !< ConfigFlags, BackendFlags.
   real(c_float)  :: display_size(2), framebuffer_scale(2) !< DisplaySize, DisplayFramebufferScale.
   real(c_float)  :: delta_time, ini_saving_rate        !< DeltaTime, IniSavingRate.
   type(c_ptr)    :: ini_filename, log_filename         !< IniFilename, LogFilename.
   type(c_ptr)    :: user_data                          !< UserData.
   type(c_ptr)    :: fonts                              !< Fonts (`ImFontAtlas*`).
   type(c_ptr)    :: font_default                       !< FontDefault (`ImFont*`).
endtype im_io_fonts

interface
   function ImFontConfig_ImFontConfig() result(res) bind(C, name='ImFontConfig_ImFontConfig')
   !< `new ImFontConfig()`: Dear ImGui's defaults.
   import :: c_ptr
   implicit none
   type(c_ptr) :: res !< `ImFontConfig*`.
   endfunction ImFontConfig_ImFontConfig

   subroutine ImFontConfig_destroy(self) bind(C, name='ImFontConfig_destroy')
   !< `delete self`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< `ImFontConfig*`.
   endsubroutine ImFontConfig_destroy

   function ImFontAtlas_AddFontFromMemoryTTF(self, font_data, font_data_size, size_pixels, font_cfg, glyph_ranges) &
      result(res) bind(C, name='ImFontAtlas_AddFontFromMemoryTTF')
   !< `ImFontAtlas::AddFontFromMemoryTTF`.
   import :: c_float, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self           !< `ImFontAtlas*`.
   type(c_ptr),    value :: font_data      !< The bytes.
   integer(c_int), value :: font_data_size !< Their number.
   real(c_float),  value :: size_pixels    !< Reference size [pixels].
   type(c_ptr),    value :: font_cfg       !< `const ImFontConfig*`.
   type(c_ptr),    value :: glyph_ranges   !< `const ImWchar*` (null).
   type(c_ptr)           :: res            !< `ImFont*`, null on a failure.
   endfunction ImFontAtlas_AddFontFromMemoryTTF

   function ImFontAtlas_AddFontDefaultBitmap(self, font_cfg) result(res) bind(C, name='ImFontAtlas_AddFontDefaultBitmap')
   !< `ImFontAtlas::AddFontDefaultBitmap`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self     !< `ImFontAtlas*`.
   type(c_ptr), value :: font_cfg !< `const ImFontConfig*`.
   type(c_ptr)        :: res      !< `ImFont*`.
   endfunction ImFontAtlas_AddFontDefaultBitmap
endinterface

contains
   recursive function core_font_add_ttf(data, data_size, size_pixels, name, merge_into, glyph_offset_y, &
                                        glyph_max_advance_x) result(font)
   !< A font file's bytes added to the atlas: a new font, or merged into `merge_into` as its next source (the glyphs
   !< its sources before lack). The bytes are not copied nor owned: they must stay where they are while the atlas
   !< lives. `name` is the source's name (its first 39 bytes, as `snprintf` into `ImFontConfig::Name`). Null on a
   !< failure.
   type(c_ptr),      intent(in) :: data                !< The font file's bytes.
   integer(c_int),   intent(in) :: data_size           !< Their number.
   real(c_float),    intent(in) :: size_pixels         !< Reference size [pixels].
   character(len=*), intent(in) :: name                !< The source's name.
   type(c_ptr),      intent(in) :: merge_into          !< The font merged into (null: a new font).
   real(c_float),    intent(in) :: glyph_offset_y      !< Vertical offset of every glyph at the reference size [pixels].
   real(c_float),    intent(in) :: glyph_max_advance_x !< Greatest advance at the reference size [pixels].
   type(c_ptr)                  :: font                !< The font (`ImFont*`: the one merged into when merged).
   type(c_ptr)                  :: p                   !< The configuration.
   type(im_font_config), pointer :: cfg                !< Its view.

   p = ImFontConfig_ImFontConfig()
   call c_f_pointer(p, cfg)
   cfg%owned = .false._c_bool
   cfg%merge_mode = logical(c_associated(merge_into), c_bool)
   cfg%dst_font = merge_into
   cfg%glyph_offset(2) = glyph_offset_y
   cfg%max_advance_x = glyph_max_advance_x
   call put_name(cfg, name)
   font = ImFontAtlas_AddFontFromMemoryTTF(atlas(), data, data_size, size_pixels, p, c_null_ptr)
   call ImFontConfig_destroy(p)
   endfunction core_font_add_ttf

   recursive function core_font_add_default_bitmap(size_pixels, glyph_max_advance_x) result(font)
   !< Dear ImGui's own bitmap font (ProggyClean) added to the atlas at an explicit reference size, its advances bound.
   real(c_float), intent(in) :: size_pixels         !< Reference size [pixels].
   real(c_float), intent(in) :: glyph_max_advance_x !< Greatest advance at the reference size [pixels].
   type(c_ptr)               :: font                !< The font (`ImFont*`).
   type(c_ptr)               :: p                   !< The configuration.
   type(im_font_config), pointer :: cfg             !< Its view.

   p = ImFontConfig_ImFontConfig()
   call c_f_pointer(p, cfg)
   cfg%size_pixels = size_pixels
   cfg%max_advance_x = glyph_max_advance_x
   font = ImFontAtlas_AddFontDefaultBitmap(atlas(), p)
   call ImFontConfig_destroy(p)
   endfunction core_font_add_default_bitmap

   recursive function core_font_sources(font) result(n)
   !< A font's sources (`ImFont::Sources.Size`); 0 for a null font.
   type(c_ptr), intent(in)     :: font !< `ImFont*`.
   integer(int32)              :: n    !< Sources.
   type(im_font_head), pointer :: f    !< The font's view.

   n = 0_int32
   if (.not. c_associated(font)) return
   call c_f_pointer(font, f)
   n = int(f%sources%size, int32)
   endfunction core_font_sources

   recursive subroutine core_font_source(font, k, size_pixels, data, data_size)
   !< A font's source `k` (1-based, in 1 to `core_font_sources`): its reference size and its bytes.
   type(c_ptr),    intent(in)  :: font        !< `ImFont*`.
   integer(int32), intent(in)  :: k           !< Source.
   real(c_float),  intent(out) :: size_pixels !< Reference size [pixels].
   type(c_ptr),    intent(out) :: data        !< Its bytes.
   integer(c_int), intent(out) :: data_size   !< Their number.
   type(im_font_config), pointer :: cfg       !< The source's view.

   cfg => source(font, k)
   size_pixels = cfg%size_pixels
   data = cfg%font_data
   data_size = cfg%font_data_size
   endsubroutine core_font_source

   recursive subroutine core_font_source_set(font, k, glyph_max_advance_x, name)
   !< A font's source `k` (1-based) changed: its bound on the advances and, if given, its name (its first 39 bytes).
   !< Before the font draws a glyph (a source's configuration is read as glyphs are baked).
   type(c_ptr),      intent(in)           :: font                !< `ImFont*`.
   integer(int32),   intent(in)           :: k                   !< Source.
   real(c_float),    intent(in)           :: glyph_max_advance_x !< Greatest advance at the reference size [pixels].
   character(len=*), intent(in), optional :: name                !< Name.
   type(im_font_config), pointer          :: cfg                 !< The source's view.

   cfg => source(font, k)
   cfg%max_advance_x = glyph_max_advance_x
   if (present(name)) call put_name(cfg, name)
   endsubroutine core_font_source_set

   recursive function core_font_default() result(font)
   !< The default font (`ImGuiIO::FontDefault`; null: the atlas' first).
   type(c_ptr)                :: font !< `ImFont*`.
   type(im_io_fonts), pointer :: io   !< The IO's view.

   call c_f_pointer(igGetIO_Nil(), io)
   font = io%font_default
   endfunction core_font_default

   recursive subroutine core_font_set_default(font)
   !< Make a font the default (`ImGuiIO::FontDefault`), from the next frame.
   type(c_ptr), intent(in)    :: font !< `ImFont*`.
   type(im_io_fonts), pointer :: io   !< The IO's view.

   call c_f_pointer(igGetIO_Nil(), io)
   io%font_default = font
   endsubroutine core_font_set_default

   ! private

   recursive function atlas() result(fonts)
   !< The context's font atlas (`ImGuiIO::Fonts`).
   type(c_ptr)                :: fonts !< `ImFontAtlas*`.
   type(im_io_fonts), pointer :: io    !< The IO's view.

   call c_f_pointer(igGetIO_Nil(), io)
   fonts = io%fonts
   endfunction atlas

   recursive function source(font, k) result(cfg)
   !< A font's source `k` (1-based).
   type(c_ptr),    intent(in)     :: font    !< `ImFont*`.
   integer(int32), intent(in)     :: k       !< Source.
   type(im_font_config), pointer  :: cfg     !< Its view.
   type(im_font_head), pointer    :: f       !< The font's view.
   type(c_ptr), pointer           :: list(:) !< The sources.

   call c_f_pointer(font, f)
   call c_f_pointer(f%sources%data, list, [f%sources%size])
   call c_f_pointer(list(k), cfg)
   endfunction source

   recursive subroutine put_name(cfg, name)
   !< A source's name: its first 39 bytes and a NUL (`snprintf(cfg.Name, sizeof(cfg.Name), "%s", name)`).
   type(im_font_config), intent(inout) :: cfg  !< Configuration.
   character(len=*),     intent(in)    :: name !< Name.
   integer(int32)                      :: n    !< Bytes copied.
   integer(int32)                      :: i    !< Counter.

   n = min(len(name, int32), NAME_CAP - 1_int32)
   do i = 1_int32, n
      cfg%name(i) = name(i:i)
   enddo
   cfg%name(n + 1_int32) = c_null_char
   endsubroutine put_name
endmodule figure_core_fonts
