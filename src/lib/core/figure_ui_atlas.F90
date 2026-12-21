!< figure_ui_atlas, the Fortran core's font atlas: fonts, baked sizes, glyphs rasterized on demand, one growing texture.
module figure_ui_atlas
!< figure_ui_atlas, the Fortran core's font atlas: fonts, baked sizes, glyphs rasterized on demand, one growing texture.
!<
!< szaghi/figure#15 P17, Implementation B (K6: stb_truetype, no Fortran rasterizer). Dear ImGui 1.93's dynamic font
!< system (imgui_draw.cpp: `ImFontAtlas`, `ImFontBaked`, the `ImFontAtlasBuild*` and `ImFontAtlasPack*` functions, the
!< stb_truetype loader `ImGui_ImplStbTrueType_*`), the same behaviour in Fortran:
!<
!< - **fonts** added from memory (`atlas_add_font`, a `font_config` as `ImFontConfig`): a font is its sources, the first
!<   one and those merged into it (`merge_mode`), asked in order for each glyph; each source's scale is stb_truetype's
!<   for a 1-pixel height, times its size over the first source's for a merged one (`FontSrcInit`); from compressed
!<   bytes (`atlas_add_font_compressed`, `AddFontFromMemoryCompressedTTF`) or base85 text
!<   (`atlas_add_font_compressed_base85`), unpacked once by figure_ui_decompress; Dear ImGui's embedded ProggyClean
!<   (`atlas_add_font_default_bitmap`, `AddFontDefaultBitmap`: figure_ui_proggy's bytes and its configuration);
!< - **baked sizes** made on demand (`atlas_baked`, `ImFont::GetFontBaked`): a font at a size (rounded to a pixel) and a
!<   rasterizer density, its ascent and descent, its glyphs, the advance of each code point loaded so far;
!< - **glyphs** rasterized on demand (`atlas_find_glyph`, `ImFontBaked::FindGlyph`) with the same oversampling (2
!<   horizontally up to 36 pixels, unless the pixels are snapped), density, offsets, pixel snapping and advance
!<   clamping; the fallback glyph (the first of U+FFFD, `?`, space the font has, else a blank one), the tab (four
!<   spaces), the ellipsis (U+2026 or U+0085 if the font has one, else three dots baked from `.`);
!< - **one texture** (RGBA or alpha only), rectangles packed by stb_rect_pack with a pixel of padding, grown (height
!<   before width, powers of two) or repacked (when a fifth of it is discarded) when full, the bakes unused for two
!<   frames discarded first; it holds the white pixels and mouse cursors, the lines' and the corners' textures
!<   (figure_ui_atlas_data) as Dear ImGui's does; a cursor's place and texture coordinates are
!<   `atlas_mouse_cursor_tex_data`'s (`ImFontAtlasGetMouseCursorTexData`, the software cursor's). The padding is on a
!<   rectangle's right and bottom only, as Dear ImGui's: a glyph at the left column or the top row has none there, so
!<   the texture is handed out with a transparent border (`render_texture`'s `border`, GL_CLAMP_TO_BORDER) that stands
!<   for it, and a glyph draws the same pixels wherever it was packed, whatever order the glyphs were asked in;
!< - **textures replaced, not changed in place**: growing or repacking makes a new texture (`ImFontAtlasTextureAdd`)
!<   and keeps the old one, pixels and size, until the next frame (`WantDestroyNextFrame`, freed by `atlas_new_frame`):
!<   the draw commands written before the replacement sample the old texture with the old coordinates, those after it
!<   the new one. A texture is an `atlas_texture_data` (`ImTextureData`) in a fixed array of ATLAS_MAX_TEXTURES (the
!<   current one and those replaced in the frame), `tex_cur` the current one; draw commands reference a texture by its
!<   record's address (`ImTextureRef._TexData`), taken once the atlas is in its place (`atlas_bind_refs`, `tex_ref`),
!<   and a renderer finds its pixels back with `atlas_texture_from_ref`;
!< - **the renderer's protocol** of each texture, as `ImTextureData`'s: its status (`ATLAS_TEX_*`, `ImTextureStatus`:
!<   to create when added, to update with the regions changed listed in `updates` once the renderer has it, to destroy
!<   the frame after it was replaced), the renderer's id (`tex_id`), the frames it waited to be destroyed; the renderer
!<   answers by setting the id and the status (`atlas_texture_set_status`, `ImTextureData::SetStatus`), a back end
!<   without a GPU by `atlas_textures_ack`; `atlas_new_frame` forgets the uploads done and frees a replaced texture the
!<   renderer destroyed, or never had (no id: at once, as before any renderer answers).
!<
!< The glyph's bitmap is stb_truetype's, called from C with Dear ImGui's configuration (figure_ui_stb), and the metrics
!< are computed in `real(c_float)` in Dear ImGui's order: on the same font a glyph is the same advance, box and bytes on
!< both cores. Only the placement in the texture differs (the order glyphs are asked in), so the texture coordinates do.
!<
!< Handles are integer indices (a font, a baked size, a glyph of a baked size), never pointers; a baked size's handle
!< and its glyphs' are valid in the frame they were obtained (`atlas_new_frame` may reuse discarded bakes' slots), as
!< Dear ImGui's `ImFontBaked*`. A glyph's data are the baked size's arrays (`g_*`, structure of arrays). The atlas must
!< not be copied once initialised (stb_truetype and stb_rect_pack keep addresses of its buffers), and must be a
!< `target` for `atlas_texture` and `atlas_bind_refs` (the texture handed out points at its pixels, the references are
!< its textures' addresses).
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_float, c_int, c_int8_t, c_loc, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_render, only : render_texture
use figure_ui_decompress, only : decode85_size, decode85, stb_decompress_length, stb_decompress
use figure_ui_proggy, only : PROGGY_CLEAN_COMPRESSED
use figure_ui_atlas_data, only : CURSOR_W, CURSOR_H, CURSOR_DATA, N_CURSORS, N_LINES, N_CORNERS, cursors_draw, &
                                 lines_size, lines_draw, corners_size, corners_draw
use figure_ui_stb, only : fig_stbtt_fontinfo_size, fig_stbrp_context_size, fig_stbrp_node_size, fig_stbtt_font_offset, &
                          fig_stbtt_init_font, fig_stbtt_scale_for_pixel_height, fig_stbtt_font_vmetrics,            &
                          fig_stbtt_find_glyph, fig_stbtt_glyph_hmetrics, fig_stbtt_glyph_box,                       &
                          fig_stbtt_glyph_box_subpixel, fig_stbtt_make_glyph_prefilter, fig_stbrp_init_target,       &
                          fig_stbrp_pack_rects

implicit none
private
public :: font_config, font_source, font_face, baked_font, font_atlas, atlas_texture_data
public :: atlas_init, atlas_destroy, atlas_add_font, atlas_new_frame, atlas_baked, atlas_set_density
public :: atlas_add_font_compressed, atlas_add_font_compressed_base85, atlas_add_font_default_bitmap
public :: atlas_bind_refs, atlas_texture_from_ref
public :: atlas_find_glyph, atlas_find_glyph_no_fallback, atlas_char_advance, atlas_load_advance, atlas_glyph_in_font
public :: atlas_rect, atlas_texture, atlas_take_update, atlas_mouse_cursor_tex_data
public :: ATLAS_ALPHA8, ATLAS_RGBA32, ATLAS_NO_POWER_OF_TWO_HEIGHT, ATLAS_NO_MOUSE_CURSORS, ATLAS_NO_BAKED_LINES
public :: ATLAS_NO_BAKED_CORNERS, FONT_NO_LOAD_GLYPHS, FONT_LOCK_BAKED_SIZES, FONT_IMPLICIT_REF_SIZE
public :: GLYPH_UNUSED, GLYPH_NOT_FOUND, RECT_INVALID, MAX_SOURCES, UNICODE_MAX, UNICODE_INVALID, TAB_SIZE
public :: LOAD_ADVANCE_ONLY_SIZE, ATLAS_MAX_TEXTURES
public :: atlas_textures_ack, atlas_texture_set_status
public :: ATLAS_TEX_OK, ATLAS_TEX_DESTROYED, ATLAS_TEX_WANT_CREATE, ATLAS_TEX_WANT_UPDATES, ATLAS_TEX_WANT_DESTROY

integer(int32), parameter :: ATLAS_ALPHA8 = 1_int32 !< Texture format: alpha only (1 byte a pixel).
integer(int32), parameter :: ATLAS_RGBA32 = 4_int32 !< Texture format: RGBA, white with the glyph's alpha (4 bytes).
integer(int32), parameter :: ATLAS_NO_POWER_OF_TWO_HEIGHT = 1_int32 !< `ImFontAtlasFlags_NoPowerOfTwoHeight`.
integer(int32), parameter :: ATLAS_NO_MOUSE_CURSORS = 2_int32 !< `ImFontAtlasFlags_NoMouseCursors`.
integer(int32), parameter :: ATLAS_NO_BAKED_LINES = 4_int32   !< `ImFontAtlasFlags_NoBakedLines`.
integer(int32), parameter :: ATLAS_NO_BAKED_CORNERS = 8_int32 !< `ImFontAtlasFlags_NoBakedRoundCorners`.
integer(int32), parameter :: FONT_NO_LOAD_GLYPHS = 4_int32    !< `ImFontFlags_NoLoadGlyphs`.
integer(int32), parameter :: FONT_LOCK_BAKED_SIZES = 8_int32  !< `ImFontFlags_LockBakedSizes`.
integer(int32), parameter :: FONT_IMPLICIT_REF_SIZE = 16_int32 !< `ImFontFlags_ImplicitRefSize`.
integer(int32), parameter :: GLYPH_UNUSED = 0_int32     !< A code point's lookup: not loaded yet.
integer(int32), parameter :: GLYPH_NOT_FOUND = -1_int32 !< ... no source has it (the fallback drawn).
integer(int32), parameter :: RECT_INVALID = -1_int32    !< `ImFontAtlasRectId_Invalid`.
integer(int32), parameter :: MAX_SOURCES = 16_int32     !< Sources of a font at most (`ImFontGlyph::SourceIdx`, 4 bits).
integer(int32), parameter :: NO_EXCLUDE(2, 32) = 0_int32 !< font_config's ranges' default (a named array: a scalar
                                                        !< default resets only its first element, HDFor#3 B8, #21).
integer(int32), parameter :: NO_SOURCES(MAX_SOURCES) = 0_int32 !< baked_font's sources' default (as NO_EXCLUDE).
integer(int32), parameter :: UNICODE_MAX = 65535_int32  !< IM_UNICODE_CODEPOINT_MAX (16-bit `ImWchar`).
integer(int32), parameter :: UNICODE_INVALID = 65533_int32 !< IM_UNICODE_CODEPOINT_INVALID, U+FFFD.
integer(int32), parameter :: TAB_SIZE = 4_int32         !< IM_TABSIZE.
real(c_float),  parameter :: LOAD_ADVANCE_ONLY_SIZE = 128.0_c_float !< IMGUI_FONT_SIZE_THRESHOLD_FOR_LOADADVANCEXONLYMODE.
integer(int32), parameter :: RECT_INDEX_MASK = 524287_int32       !< ImFontAtlasRectId_IndexMask_, 0x7FFFF.
integer(int32), parameter :: RECT_GEN_SHIFT = 20_int32            !< ImFontAtlasRectId_GenerationShift_.
integer(int32), parameter :: RECT_GEN_MAX = 1023_int32            !< 10-bit generations.
real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float)          !< FLT_MAX.
integer(int32), parameter :: ATLAS_MAX_TEXTURES = 16_int32 !< Textures at once: the current one and those replaced in
                                                           !< the frame (a frame replacing more stops).
integer(int32), parameter :: ATLAS_TEX_OK = 0_int32           !< `ImTextureStatus_OK`.
integer(int32), parameter :: ATLAS_TEX_DESTROYED = 1_int32    !< `ImTextureStatus_Destroyed`.
integer(int32), parameter :: ATLAS_TEX_WANT_CREATE = 2_int32  !< `ImTextureStatus_WantCreate`.
integer(int32), parameter :: ATLAS_TEX_WANT_UPDATES = 3_int32 !< `ImTextureStatus_WantUpdates`.
integer(int32), parameter :: ATLAS_TEX_WANT_DESTROY = 4_int32 !< `ImTextureStatus_WantDestroy`.
integer(int64), parameter :: TEX_ID_HEADLESS = -huge(1_int64) - 1_int64 !< 0x8000000000000000: a headless back end's
                                                           !< ids, the `UniqueID` in the low bits.

type :: font_config
   !< A font source's configuration, Dear ImGui's `ImFontConfig` (its defaults).
   character(len=40) :: name = ''                        !< Name (for display).
   logical           :: merge_mode = .false.             !< Merged into a font added before (`dst_font`, else the
                                                         !< last one).
   logical           :: pixel_snap_h = .false.           !< Advances rounded to pixels, no horizontal oversampling.
   integer(int32)    :: oversample_h = 0_int32           !< Horizontal oversampling (0: 2 up to 36 pixels, else 1).
   integer(int32)    :: oversample_v = 0_int32           !< Vertical oversampling (0: 1).
   integer(int32)    :: ellipsis_char = 0_int32          !< The ellipsis' code point (0: U+2026, U+0085 or baked).
   real(c_float)     :: size_pixels = 0.0_c_float        !< Reference size [pixels] (merged: 0 takes the font's).
   real(c_float)     :: glyph_offset(2) = [0.0_c_float, 0.0_c_float] !< Offset of every glyph at the reference size [pixels].
   real(c_float)     :: glyph_min_advance_x = 0.0_c_float !< Least advance at the reference size [pixels].
   real(c_float)     :: glyph_max_advance_x = FLT_MAX    !< Greatest advance at the reference size [pixels].
   real(c_float)     :: glyph_extra_advance_x = 0.0_c_float !< Spacing added to every advance [pixels].
   integer(int32)    :: font_no = 0_int32                !< Font of a collection file, 0-based.
   real(c_float)     :: rasterizer_multiply = 1.0_c_float !< Alpha multiplier of the bitmaps.
   real(c_float)     :: rasterizer_density = 1.0_c_float !< Rasterization density.
   real(c_float)     :: extra_size_scale = 1.0_c_float   !< Extra scale of the glyphs.
   integer(int32)    :: flags = 0_int32                  !< `FONT_*` flags (a new font's).
   integer(int32)    :: dst_font = 0_int32               !< The font merged into (0: the last added).
   integer(int32)    :: n_exclude = 0_int32              !< Excluded ranges.
   integer(int32)    :: exclude(2, 32) = NO_EXCLUDE      !< Code point ranges this source does not give (first, last).
endtype font_config

type :: font_source
   !< A font source: its configuration, its bytes, stb_truetype's parse of them (`ImGui_ImplStbTrueType_FontSrcData`).
   type(font_config)              :: cfg                       !< Configuration.
   integer(c_int8_t), allocatable :: data(:)                   !< The font file's bytes.
   integer(c_int8_t), allocatable :: info(:)                   !< A `stbtt_fontinfo` (keeps the address of data).
   real(c_float)                  :: scale_factor = 0.0_c_float !< Scale for a 1-pixel size (merged: relative).
   integer(int32)                 :: font = 0_int32            !< The font it belongs to.
endtype font_source

type :: font_face
   !< A font (`ImFont`): its sources, its special code points.
   integer(int32) :: font_id = 0_int32                !< Unique id.
   integer(int32) :: flags = 0_int32                  !< `FONT_*` flags.
   real(c_float)  :: legacy_size = 0.0_c_float        !< The first source's size [pixels].
   real(c_float)  :: density = 1.0_c_float            !< Current rasterizer density (`CurrentRasterizerDensity`).
   integer(int32) :: nsrc = 0_int32                   !< Sources.
   integer(int32) :: src(MAX_SOURCES) = NO_SOURCES       !< ... in order.
   integer(int32) :: ellipsis_char = 0_int32          !< The ellipsis' code point.
   integer(int32) :: fallback_char = 0_int32          !< The fallback's code point (0: none found).
   logical        :: ellipsis_auto_bake = .false.     !< The ellipsis is baked from three dots.
   integer(int32) :: last_baked = 0_int32             !< The baked size last asked (this frame).
endtype font_face

type :: baked_font
   !< A font at a size (`ImFontBaked`): its metrics, the code points' lookups and its glyphs (structure of arrays).
   integer(int32)              :: font = 0_int32              !< Its font (0: a free slot).
   real(c_float)               :: size = 0.0_c_float          !< Size [pixels].
   real(c_float)               :: density = 1.0_c_float       !< Rasterizer density.
   real(c_float)               :: ascent = 0.0_c_float        !< Ascent [pixels].
   real(c_float)               :: descent = 0.0_c_float       !< Descent [pixels].
   real(c_float)               :: fallback_advance = 0.0_c_float !< The fallback glyph's advance.
   integer(int32)              :: fallback_glyph = 0_int32    !< The fallback glyph (0: not set up yet).
   logical                     :: load_no_fallback = .false.  !< Loading without falling back.
   logical                     :: load_no_render_on_layout = .false. !< Layout loads advances only.
   logical                     :: want_destroy = .false.      !< Discarded (its slot freed at the next frame).
   integer(int32)              :: last_used_frame = 0_int32   !< Frame it was last asked in.
   integer(int64)              :: metrics_surface = 0_int64   !< Pixels of its glyphs.
   integer(int32)              :: n_index = 0_int32           !< Code points indexed (0 to n_index - 1).
   real(c_float),  allocatable :: index_advance(:)            !< (0:) each code point's advance (-1: not loaded).
   integer(int32), allocatable :: index_lookup(:)             !< (0:) its glyph (GLYPH_UNUSED, GLYPH_NOT_FOUND).
   integer(int32)              :: nglyph = 0_int32            !< Glyphs.
   integer(int32)              :: glyph_cap = 0_int32         !< Room for glyphs.
   integer(int32), allocatable :: g_cp(:)                     !< A glyph's code point.
   integer(int32), allocatable :: g_src(:)                    !< ... its source, 0-based in the font.
   logical,        allocatable :: g_visible(:)                !< ... it has pixels.
   real(c_float),  allocatable :: g_adv(:)                    !< ... its advance [pixels].
   real(c_float),  allocatable :: g_box(:,:)                  !< ... (4, :) X0, Y0, X1, Y1 from the pen [pixels].
   real(c_float),  allocatable :: g_uv(:,:)                   !< ... (4, :) U0, V0, U1, V1.
   integer(int32), allocatable :: g_pack(:)                   !< ... its rectangle's id (RECT_INVALID: none).
endtype baked_font

type :: atlas_texture_data
   !< A texture (`ImTextureData`): its size and pixels, kept to the next frame once replaced; the renderer's protocol
   !< (its status, the renderer's id, the regions to upload, the frames it waits to be destroyed).
   integer(int32)                 :: unique_id = 0_int32  !< `UniqueID`, from 1 (0: a free slot).
   integer(int32)                 :: width = 0_int32      !< Width [pixels].
   integer(int32)                 :: height = 0_int32     !< Height [pixels].
   integer(int32)                 :: bpp = 0_int32        !< Bytes per pixel.
   integer(c_int8_t), allocatable :: pixels(:)            !< Its bytes, rows from the top.
   logical                        :: want_destroy_next_frame = .false. !< Replaced: to destroy at the next frame.
   integer(int32)                 :: status = ATLAS_TEX_DESTROYED !< `Status` (`ATLAS_TEX_*`, `ImTextureStatus`).
   integer(int64)                 :: tex_id = 0_int64     !< `TexID`: the renderer's id (0: none, `ImTextureID_Invalid`).
   integer(int32)                 :: unused_frames = 0_int32 !< `UnusedFrames`: frames waiting to be destroyed.
   integer(int32)                 :: update_rect(4) = [65535_int32, 65535_int32, 0_int32, 0_int32] !< `UpdateRect`: x, y,
                                                          !< w, h of the regions changed since the last upload.
   integer(int32)                 :: n_updates = 0_int32  !< `Updates.Size`.
   integer(int32), allocatable    :: updates(:,:)         !< `Updates`: (4, n_updates) x, y, w, h of each region to
                                                          !< upload (grown by doubling, kept).
endtype atlas_texture_data

type :: font_atlas
   !< The atlas: the texture, its packer, the fonts, their sources and baked sizes.
   logical                        :: ready = .false.         !< Initialised.
   integer(int32)                 :: flags = 0_int32         !< `ATLAS_*` flags.
   integer(int32)                 :: bpp = ATLAS_RGBA32      !< Texture format: bytes per pixel.
   integer(int32)                 :: padding = 1_int32       !< Pixels between rectangles.
   integer(int32)                 :: tex_min_w = 512_int32   !< Least texture size [pixels].
   integer(int32)                 :: tex_min_h = 128_int32   !< ...
   integer(int32)                 :: tex_max_w = 8192_int32  !< Greatest texture size [pixels].
   integer(int32)                 :: tex_max_h = 8192_int32  !< ...
   integer(int32)                 :: tex_w = 0_int32         !< Texture width [pixels].
   integer(int32)                 :: tex_h = 0_int32         !< Texture height [pixels].
   type(atlas_texture_data)       :: tex(ATLAS_MAX_TEXTURES) !< The textures (`TexList`): the current one, those
                                                             !< replaced in the frame.
   integer(int32)                 :: tex_cur = 0_int32       !< The current one (`TexData`; 0: none).
   integer(int32)                 :: tex_next_id = 1_int32   !< Next texture's `UniqueID`.
   type(c_ptr)                    :: tex_ref(ATLAS_MAX_TEXTURES) = c_null_ptr !< Their addresses (`atlas_bind_refs`).
   integer(int64)                 :: tex_version = 0_int64   !< Changes when the texture is replaced (grown, repacked).
   logical                        :: upd_any = .false.       !< Pixels changed since `atlas_take_update`.
   integer(int32)                 :: upd(4) = 0_int32        !< ... where: x0, y0, x1, y1 (x1, y1 excluded).
   real(c_float)                  :: uv_scale(2) = 0.0_c_float  !< 1 / width, 1 / height.
   real(c_float)                  :: uv_white(2) = 0.0_c_float  !< The white pixel's texture coordinates.
   real(c_float)                  :: uv_lines(4, N_LINES) = 0.0_c_float !< The lines' textures: u0, u1, v, 1 / width.
   real(c_float)                  :: uv_corners(4, N_CORNERS) = 0.0_c_float !< The corners': u0, v0, u1, v1.
   integer(c_int8_t), allocatable :: pack_ctx(:)             !< The `stbrp_context` (must not move).
   integer(c_int8_t), allocatable :: pack_nodes(:)           !< Its nodes (must not move while packing).
   integer(int32)                 :: nrect = 0_int32         !< Rectangles (`Rects`).
   integer(int32), allocatable    :: rect(:,:)               !< (4, 0:) x, y, w, h [pixels] (padding excluded).
   integer(int32)                 :: nri = 0_int32           !< Rectangle ids (`RectsIndex`).
   integer(int32), allocatable    :: ri_target(:)            !< (0:) an id's rectangle, or the next free id.
   integer(int32), allocatable    :: ri_gen(:)               !< (0:) its generation.
   logical,        allocatable    :: ri_used(:)              !< (0:) in use.
   integer(int32)                 :: ri_free = -1_int32      !< First free id (-1: none).
   integer(int32)                 :: packed_count = 0_int32  !< Rectangles packed in this texture.
   integer(int32)                 :: packed_surface = 0_int32 !< ... their pixels, padding included.
   integer(int32)                 :: discarded_count = 0_int32 !< Rectangles discarded since the last repack.
   integer(int32)                 :: discarded_surface = 0_int32 !< ... their pixels.
   integer(int32)                 :: max_rect(2) = 0_int32   !< Largest rectangle packed.
   integer(int32)                 :: max_bounds(2) = 0_int32 !< Extent of the packed rectangles.
   logical                        :: lock_resize = .false.   !< Packing without making room (repacking).
   integer(int32)                 :: pack_cursors = RECT_INVALID !< The white pixels' and cursors' rectangle.
   integer(int32)                 :: pack_lines = RECT_INVALID   !< The lines'.
   integer(int32)                 :: pack_corners = RECT_INVALID !< The corners'.
   integer(int32)                 :: nsrc = 0_int32          !< Sources.
   type(font_source), allocatable :: src(:)                  !< ... in the order added.
   integer(int32)                 :: nfont = 0_int32         !< Fonts.
   type(font_face),   allocatable :: font(:)                 !< ...
   integer(int32)                 :: font_next_id = 1_int32  !< Next font id.
   integer(int32)                 :: nbaked = 0_int32        !< Baked slots used.
   type(baked_font),  allocatable :: baked(:)                !< Baked sizes.
   integer(int32)                 :: frame = 0_int32         !< Frame count.
   integer(c_int8_t), allocatable :: tmp(:)                  !< Work: a glyph's bitmap.
endtype font_atlas

contains
   subroutine atlas_init(at, bpp, flags)
   !< Initialise an atlas (`ImFontAtlasBuildInit`): its first texture (512 by 128), the white pixels, cursors, lines
   !< and corners packed and drawn. A second call starts again from nothing.
   type(font_atlas), intent(inout)        :: at    !< Atlas.
   integer(int32),   intent(in), optional :: bpp   !< Format: ATLAS_RGBA32 (default) or ATLAS_ALPHA8.
   integer(int32),   intent(in), optional :: flags !< `ATLAS_*` flags (default none).

   call atlas_destroy(at)
   if (present(bpp)) at%bpp = bpp
   if (present(flags)) at%flags = flags
   allocate(at%pack_ctx(fig_stbrp_context_size()))
   allocate(at%rect(4, 0:63), at%ri_target(0:63), at%ri_gen(0:63), at%ri_used(0:63))
   allocate(at%src(4), at%font(4), at%baked(8))
   at%ready = .true.
   call texture_add(at, upper_pow2(at%tex_min_w), upper_pow2(at%tex_min_h))
   call pack_init(at)
   call update_tex_data(at)
   endsubroutine atlas_init

   subroutine atlas_destroy(at)
   !< Everything freed; the atlas back to its defaults.
   type(font_atlas), intent(inout) :: at !< Atlas.
   type(font_atlas)                :: fresh !< Defaults.
   integer(int32)                  :: k     !< Texture.

   do k = 1_int32, ATLAS_MAX_TEXTURES
      if (allocated(at%tex(k)%pixels)) deallocate(at%tex(k)%pixels)
      call texture_forget(at%tex(k))
   enddo
   at%tex_cur = 0_int32
   if (allocated(at%pack_ctx)) deallocate(at%pack_ctx)
   if (allocated(at%pack_nodes)) deallocate(at%pack_nodes)
   if (allocated(at%rect)) deallocate(at%rect)
   if (allocated(at%ri_target)) deallocate(at%ri_target)
   if (allocated(at%ri_gen)) deallocate(at%ri_gen)
   if (allocated(at%ri_used)) deallocate(at%ri_used)
   if (allocated(at%src)) deallocate(at%src)
   if (allocated(at%font)) deallocate(at%font)
   if (allocated(at%baked)) deallocate(at%baked)
   if (allocated(at%tmp)) deallocate(at%tmp)
   at%ready = fresh%ready
   at%flags = fresh%flags
   at%bpp = fresh%bpp
   at%tex_w = 0_int32
   at%tex_h = 0_int32
   at%upd_any = .false.
   at%nrect = 0_int32
   at%nri = 0_int32
   at%ri_free = -1_int32
   at%packed_count = 0_int32
   at%packed_surface = 0_int32
   at%discarded_count = 0_int32
   at%discarded_surface = 0_int32
   at%max_rect = 0_int32
   at%max_bounds = 0_int32
   at%lock_resize = .false.
   at%pack_cursors = RECT_INVALID
   at%pack_lines = RECT_INVALID
   at%pack_corners = RECT_INVALID
   at%nsrc = 0_int32
   at%nfont = 0_int32
   at%font_next_id = 1_int32
   at%nbaked = 0_int32
   at%frame = 0_int32
   endsubroutine atlas_destroy

   function atlas_add_font(at, data, size_pixels, cfg) result(f)
   !< A font source added from memory (`ImFontAtlas::AddFontFromMemoryTTF`, `AddFont`): a new font, or merged into one
   !< (`cfg%merge_mode`); its bytes copied. The font's handle; 0 if the bytes are not a font (nothing added).
   type(font_atlas),  intent(inout) :: at          !< Atlas.
   integer(c_int8_t), intent(in)    :: data(:)     !< The font file's bytes (TrueType or OpenType).
   real(c_float),     intent(in)    :: size_pixels !< Reference size [pixels] (0: the configuration's).
   type(font_config), intent(in)    :: cfg         !< Configuration.
   integer(int32)                   :: f           !< The font.
   integer(int32)                   :: s           !< The source.
   logical                          :: first       !< The atlas' first font.

   if (.not. at%ready) call atlas_init(at)
   first = at%nfont == 0_int32
   if (.not. cfg%merge_mode) then
      if (at%nfont == size(at%font, kind=int32)) call grow_fonts(at)
      at%nfont = at%nfont + 1_int32
      f = at%nfont
      at%font(f) = font_face()
      at%font(f)%font_id = at%font_next_id
      at%font_next_id = at%font_next_id + 1_int32
      at%font(f)%flags = cfg%flags
      at%font(f)%legacy_size = cfg%size_pixels
      if (size_pixels > 0.0_c_float) at%font(f)%legacy_size = size_pixels
      at%font(f)%density = cfg%rasterizer_density
   else
      if (first) error stop 'figure_ui_atlas: cannot merge into no font'
      f = cfg%dst_font
      if (f <= 0_int32) f = at%nfont
      if (at%font(f)%nsrc >= MAX_SOURCES) error stop 'figure_ui_atlas: a font has 16 sources at most'
      call font_discard_bakes(at, f, 0_int32)
   endif
   if (at%nsrc == size(at%src, kind=int32)) call grow_sources(at)
   at%nsrc = at%nsrc + 1_int32
   s = at%nsrc
   at%src(s)%cfg = cfg
   if (size_pixels > 0.0_c_float) at%src(s)%cfg%size_pixels = size_pixels
   at%src(s)%cfg%dst_font = f
   at%src(s)%font = f
   if (allocated(at%src(s)%data)) deallocate(at%src(s)%data)
   allocate(at%src(s)%data(size(data)))
   at%src(s)%data(:) = data(:)
   at%font(f)%nsrc = at%font(f)%nsrc + 1_int32
   at%font(f)%src(at%font(f)%nsrc) = s
   if (.not. source_init(at, s)) then ! rolled back
      deallocate(at%src(s)%data)
      if (allocated(at%src(s)%info)) deallocate(at%src(s)%info)
      at%nsrc = at%nsrc - 1_int32
      at%font(f)%nsrc = at%font(f)%nsrc - 1_int32
      if (.not. cfg%merge_mode) at%nfont = at%nfont - 1_int32
      f = 0_int32
      return
   endif
   if (.not. cfg%merge_mode) call font_discard_bakes(at, f, 0_int32)
   call setup_special_glyphs(at, f, s)
   endfunction atlas_add_font

   function atlas_add_font_compressed(at, cdata, size_pixels, cfg) result(f)
   !< A font source from stb_compress'd bytes (`ImFontAtlas::AddFontFromMemoryCompressedTTF`): unpacked
   !< (figure_ui_decompress's `stb_decompress`), then added as `atlas_add_font`; 0 if the bytes do not unpack (Dear
   !< ImGui does not check) or are not a font.
   type(font_atlas),  intent(inout) :: at          !< Atlas.
   integer(c_int8_t), intent(in)    :: cdata(:)    !< Compressed bytes.
   real(c_float),     intent(in)    :: size_pixels !< Reference size [pixels] (0: the configuration's).
   type(font_config), intent(in)    :: cfg         !< Configuration.
   integer(int32)                   :: f           !< The font.
   integer(c_int8_t), allocatable   :: buf(:)      !< The font file's bytes.
   integer(int32)                   :: n           !< Their number.

   f = 0_int32
   if (size(cdata) < 16) return
   n = stb_decompress_length(cdata)
   if (n <= 0_int32) return
   allocate(buf(n))
   call stb_decompress(buf, cdata, n)
   if (n == 0_int32) return
   f = atlas_add_font(at, buf, size_pixels, cfg)
   endfunction atlas_add_font_compressed

   function atlas_add_font_compressed_base85(at, text, size_pixels, cfg) result(f)
   !< A font source from base85 text of stb_compress'd bytes (`ImFontAtlas::AddFontFromMemoryCompressedBase85TTF`):
   !< decoded (`decode85`), then added as `atlas_add_font_compressed`.
   type(font_atlas),  intent(inout) :: at          !< Atlas.
   character(len=*),  intent(in)    :: text        !< Base85 text (up to its end or its first NUL).
   real(c_float),     intent(in)    :: size_pixels !< Reference size [pixels] (0: the configuration's).
   type(font_config), intent(in)    :: cfg         !< Configuration.
   integer(int32)                   :: f           !< The font.
   integer(c_int8_t), allocatable   :: cdata(:)    !< The compressed bytes.

   allocate(cdata(decode85_size(text)))
   call decode85(text, cdata)
   f = atlas_add_font_compressed(at, cdata, size_pixels, cfg)
   endfunction atlas_add_font_compressed_base85

   function atlas_add_font_default_bitmap(at, cfg_template) result(f)
   !< Dear ImGui's embedded ProggyClean.ttf (`ImFontAtlas::AddFontDefaultBitmap`, figure_ui_proggy), its configuration
   !< as Dear ImGui sets it: without a template the pixels snapped; a size of 0 taken as 13 (an implicit reference
   !< size, `FONT_IMPLICIT_REF_SIZE`); the name `ProggyClean.ttf` if none; the ellipsis U+0085; every glyph one pixel
   !< lower per 13 of size.
   type(font_atlas),  intent(inout)        :: at           !< Atlas.
   type(font_config), intent(in), optional :: cfg_template !< Configuration (default `font_config()`).
   integer(int32)                          :: f            !< The font.
   type(font_config)                       :: cfg          !< Configuration used.

   if (present(cfg_template)) then
      cfg = cfg_template
   else
      cfg = font_config()
      cfg%pixel_snap_h = .true.
   endif
   if (cfg%size_pixels <= 0.0_c_float) then
      cfg%size_pixels = 13.0_c_float
      cfg%flags = ior(cfg%flags, FONT_IMPLICIT_REF_SIZE)
   endif
   if (len_trim(cfg%name) == 0) cfg%name = 'ProggyClean.ttf'
   cfg%ellipsis_char = 133_int32
   cfg%glyph_offset(2) = cfg%glyph_offset(2) + 1.0_c_float * (cfg%size_pixels / 13.0_c_float)
   f = atlas_add_font_compressed(at, PROGGY_CLEAN_COMPRESSED, cfg%size_pixels, cfg)
   endfunction atlas_add_font_default_bitmap

   subroutine atlas_set_density(at, f, density)
   !< A font's current rasterizer density (`ImFont::CurrentRasterizerDensity`), the one `atlas_baked` uses by default.
   type(font_atlas), intent(inout) :: at      !< Atlas.
   integer(int32),   intent(in)    :: f       !< Font.
   real(c_float),    intent(in)    :: density !< Density.

   at%font(f)%density = density
   endsubroutine atlas_set_density

   subroutine atlas_new_frame(at)
   !< A new frame (`ImFontAtlasUpdateNewFrame`): the frame counted, the textures' status (the uploads done forgotten,
   !< the textures replaced in the last frame asked destroyed, those the renderer destroyed or never had freed), the
   !< fonts' last baked sizes forgotten, the discarded bakes' slots freed.
   type(font_atlas), intent(inout) :: at !< Atlas.
   integer(int32)                  :: k  !< Counter.

   at%frame = at%frame + 1_int32
   do k = 1_int32, ATLAS_MAX_TEXTURES ! the textures' status (ImFontAtlasUpdateNewFrame)
      if (at%tex(k)%unique_id > 0_int32) call texture_new_frame(at%tex(k))
   enddo
   do k = 1_int32, at%nfont
      at%font(k)%last_baked = 0_int32
   enddo
   do k = 1_int32, at%nbaked
      if (at%baked(k)%want_destroy) then
         at%baked(k)%want_destroy = .false.
         at%baked(k)%font = 0_int32
      endif
   enddo
   endsubroutine atlas_new_frame

   recursive function atlas_baked(at, f, size, density) result(bk)
   !< A font at a size (`ImFont::GetFontBaked`): the size rounded to a pixel, the density the font's current one if
   !< negative or absent; made if new. 0 if none can be had (sizes locked and none made).
   type(font_atlas), intent(inout)        :: at      !< Atlas.
   integer(int32),   intent(in)           :: f       !< Font.
   real(c_float),    intent(in)           :: size    !< Size [pixels].
   real(c_float),    intent(in), optional :: density !< Rasterizer density.
   integer(int32)                         :: bk      !< Baked size.
   real(c_float)                          :: sz, d   !< Size rounded, density.

   sz = im_round(size)
   d = at%font(f)%density
   if (present(density)) then
      if (density >= 0.0_c_float) d = density
   endif
   bk = at%font(f)%last_baked
   if (bk > 0_int32) then
      if (at%baked(bk)%size == sz .and. at%baked(bk)%density == d) return
   endif
   bk = baked_get_or_add(at, f, sz, d)
   if (bk == 0_int32) return
   at%baked(bk)%last_used_frame = at%frame
   at%font(f)%last_baked = bk
   endfunction atlas_baked

   recursive function atlas_find_glyph(at, bk, c) result(g)
   !< A code point's glyph, loaded if new; the fallback glyph if no source has it (`ImFontBaked::FindGlyph`).
   type(font_atlas), intent(inout) :: at !< Atlas.
   integer(int32),   intent(in)    :: bk !< Baked size.
   integer(int32),   intent(in)    :: c  !< Code point.
   integer(int32)                  :: g  !< Glyph.
   real(c_float)                   :: a  !< Unused.

   if (c < at%baked(bk)%n_index) then
      g = at%baked(bk)%index_lookup(c)
      if (g == GLYPH_NOT_FOUND) then
         g = at%baked(bk)%fallback_glyph
         return
      endif
      if (g /= GLYPH_UNUSED) return
   endif
   g = load_glyph(at, bk, c, .false., a)
   if (g == 0_int32) g = at%baked(bk)%fallback_glyph
   endfunction atlas_find_glyph

   recursive function atlas_find_glyph_no_fallback(at, bk, c) result(g)
   !< A code point's glyph, loaded if new; 0 if no source has it (`ImFontBaked::FindGlyphNoFallback`).
   type(font_atlas), intent(inout) :: at !< Atlas.
   integer(int32),   intent(in)    :: bk !< Baked size.
   integer(int32),   intent(in)    :: c  !< Code point.
   integer(int32)                  :: g  !< Glyph.
   real(c_float)                   :: a  !< Unused.

   if (c < at%baked(bk)%n_index) then
      g = at%baked(bk)%index_lookup(c)
      if (g == GLYPH_NOT_FOUND) then
         g = 0_int32
         return
      endif
      if (g /= GLYPH_UNUSED) return
   endif
   at%baked(bk)%load_no_fallback = .true.
   g = load_glyph(at, bk, c, .false., a)
   at%baked(bk)%load_no_fallback = .false.
   endfunction atlas_find_glyph_no_fallback

   recursive function atlas_char_advance(at, bk, c) result(adv)
   !< A code point's advance [pixels at the baked size] (`ImFontBaked::GetCharAdvance`).
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32),   intent(in)    :: bk  !< Baked size.
   integer(int32),   intent(in)    :: c   !< Code point.
   real(c_float)                   :: adv !< Advance.

   if (c < at%baked(bk)%n_index) then
      adv = at%baked(bk)%index_advance(c)
      if (adv >= 0.0_c_float) return
   endif
   adv = atlas_load_advance(at, bk, c)
   endfunction atlas_char_advance

   recursive function atlas_load_advance(at, bk, c) result(adv)
   !< A code point's advance not indexed yet (`ImFontBaked_BuildLoadGlyphAdvanceX`): from 128 pixels up only the
   !< advance is loaded (the glyph when drawn), and a code point no source has gives 0 the first time, as Dear ImGui's.
   type(font_atlas), intent(inout) :: at   !< Atlas.
   integer(int32),   intent(in)    :: bk   !< Baked size.
   integer(int32),   intent(in)    :: c    !< Code point.
   real(c_float)                   :: adv  !< Advance.
   integer(int32)                  :: g    !< Glyph.
   real(c_float)                   :: only !< The advance alone.

   if (at%baked(bk)%size >= LOAD_ADVANCE_ONLY_SIZE .or. at%baked(bk)%load_no_render_on_layout) then
      only = 0.0_c_float
      g = load_glyph(at, bk, c, .true., only)
      adv = only
      if (g > 0_int32) adv = at%baked(bk)%g_adv(g)
   else
      g = load_glyph(at, bk, c, .false., only)
      adv = at%baked(bk)%fallback_advance
      if (g > 0_int32) adv = at%baked(bk)%g_adv(g)
   endif
   endfunction atlas_load_advance

   function atlas_glyph_in_font(at, f, c) result(found)
   !< Some source of the font has the code point (`ImFont::IsGlyphInFont`).
   type(font_atlas), intent(in) :: at    !< Atlas.
   integer(int32),   intent(in) :: f     !< Font.
   integer(int32),   intent(in) :: c     !< Code point.
   logical                      :: found !< Found.
   integer(int32)               :: k     !< Source.

   found = .false.
   do k = 1_int32, at%font(f)%nsrc
      if (fig_stbtt_find_glyph(at%src(at%font(f)%src(k))%info, int(c, c_int)) /= 0_c_int) then
         found = .true.
         return
      endif
   enddo
   endfunction atlas_glyph_in_font

   subroutine atlas_rect(at, id, x, y, w, h, found)
   !< A packed rectangle (`ImFontAtlas::GetCustomRect`): its upper-left pixel and size; not found for an invalid or
   !< discarded id.
   type(font_atlas), intent(in)  :: at         !< Atlas.
   integer(int32),   intent(in)  :: id         !< Rectangle id.
   integer(int32),   intent(out) :: x, y, w, h !< Rectangle [pixels].
   logical,          intent(out) :: found      !< Valid.
   integer(int32)                :: t          !< Its index.

   x = 0_int32
   y = 0_int32
   w = 0_int32
   h = 0_int32
   t = rect_safe(at, id)
   found = t >= 0_int32
   if (.not. found) return
   x = at%rect(1, t)
   y = at%rect(2, t)
   w = at%rect(3, t)
   h = at%rect(4, t)
   endsubroutine atlas_rect

   function atlas_mouse_cursor_tex_data(at, cursor, offset, size_, uv_border, uv_fill) result(ok)
   !< `ImFontAtlasGetMouseCursorTexData`: a mouse cursor's hot spot and size [pixels] and its border's and fill's
   !< texture coordinates (u0, v0, u1, v1) in the current texture; false for `ImGuiMouseCursor_None`, a shape out of
   !< range or an atlas without cursors (`ImFontAtlasFlags_NoMouseCursors`).
   type(font_atlas), intent(in)  :: at           !< Atlas.
   integer(int32),   intent(in)  :: cursor       !< `ImGuiMouseCursor_` (0 to 10).
   real(c_float),    intent(out) :: offset(2)    !< Hot spot [pixels].
   real(c_float),    intent(out) :: size_(2)     !< Size [pixels].
   real(c_float),    intent(out) :: uv_border(4) !< The border's (black) texture coordinates.
   real(c_float),    intent(out) :: uv_fill(4)   !< The fill's (white) texture coordinates.
   logical                       :: ok           !< The cursor exists.
   integer(int32)                :: x, y, w, h   !< The cursors' rectangle [pixels].
   real(c_float)                 :: pos(2)       !< The cursor's place in the texture [pixels].

   offset = 0.0_c_float
   size_ = 0.0_c_float
   uv_border = 0.0_c_float
   uv_fill = 0.0_c_float
   ok = cursor >= 0_int32 .and. cursor < N_CURSORS .and. iand(at%flags, ATLAS_NO_MOUSE_CURSORS) == 0_int32
   if (.not. ok) return
   call atlas_rect(at, at%pack_cursors, x, y, w, h, ok)
   if (.not. ok) return
   pos = [CURSOR_DATA(1, cursor) + real(x, c_float), CURSOR_DATA(2, cursor) + real(y, c_float)]
   size_ = CURSOR_DATA(3:4, cursor)
   offset = CURSOR_DATA(5:6, cursor)
   uv_border(1:2) = pos * at%uv_scale
   uv_border(3:4) = (pos + size_) * at%uv_scale
   pos(1) = pos(1) + real(CURSOR_W + 1_int32, c_float)
   uv_fill(1:2) = pos * at%uv_scale
   uv_fill(3:4) = (pos + size_) * at%uv_scale
   endfunction atlas_mouse_cursor_tex_data

   subroutine atlas_texture(at, tex)
   !< The current texture as a renderer reads it (figure_render's `render_texture`): its pixels in place (the atlas a
   !< target; valid until the frame after the texture is replaced, `tex_version`), linear filtering, a transparent
   !< border.
   type(font_atlas), intent(in), target :: at  !< Atlas.
   type(render_texture), intent(out)    :: tex !< Texture.

   tex%width = at%tex_w
   tex%height = at%tex_h
   tex%channels = at%bpp
   tex%pixels => at%tex(at%tex_cur)%pixels
   tex%smooth = .true.
   tex%border = .true.
   endsubroutine atlas_texture

   subroutine atlas_bind_refs(at)
   !< The textures' references taken (`tex_ref`: each texture record's address, the draw commands' texture data), once
   !< the atlas is in its place: it must be a target that does not move while they are used.
   type(font_atlas), intent(inout), target :: at !< Atlas.
   integer(int32)                          :: k  !< Texture.

   do k = 1_int32, ATLAS_MAX_TEXTURES
      at%tex_ref(k) = c_loc(at%tex(k))
   enddo
   endsubroutine atlas_bind_refs

   function atlas_texture_from_ref(ref, tex) result(found)
   !< A texture referenced by a draw command (`ref`, one of `tex_ref`), as a renderer reads it: its pixels in place,
   !< linear filtering, a transparent border; not found for a null reference or a texture freed.
   type(c_ptr),          intent(in)  :: ref   !< Reference.
   type(render_texture), intent(out) :: tex   !< Texture.
   logical                           :: found !< It has pixels.
   type(atlas_texture_data), pointer :: td    !< The texture.

   found = .false.
   if (.not. c_associated(ref)) return
   call c_f_pointer(ref, td)
   if (td%unique_id <= 0_int32 .or. .not. allocated(td%pixels)) return
   tex%width = td%width
   tex%height = td%height
   tex%channels = td%bpp
   tex%pixels => td%pixels
   tex%smooth = .true.
   tex%border = .true.
   found = .true.
   endfunction atlas_texture_from_ref

   subroutine atlas_take_update(at, any, rect)
   !< The pixels changed since the last call (a renderer's upload): whether any and their bounding rectangle (x0, y0,
   !< x1, y1, the ends excluded); cleared.
   type(font_atlas), intent(inout) :: at      !< Atlas.
   logical,          intent(out)   :: any     !< Something changed.
   integer(int32),   intent(out)   :: rect(4) !< Where.

   any = at%upd_any
   rect = at%upd
   at%upd_any = .false.
   at%upd = 0_int32
   endsubroutine atlas_take_update

   ! private: fonts and sources

   function source_init(at, s) result(ok)
   !< A source's font parsed and its scale (`ImGui_ImplStbTrueType_FontSrcInit`).
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32),   intent(in)    :: s   !< Source.
   logical                         :: ok  !< Parsed.
   integer(c_int)                  :: off !< The font's offset in its file.
   real(c_float)                   :: ref_size !< The font's reference size.

   ok = .false.
   off = fig_stbtt_font_offset(at%src(s)%data, int(at%src(s)%cfg%font_no, c_int))
   if (off < 0_c_int) return
   if (allocated(at%src(s)%info)) deallocate(at%src(s)%info)
   allocate(at%src(s)%info(fig_stbtt_fontinfo_size()))
   if (fig_stbtt_init_font(at%src(s)%info, at%src(s)%data, off) == 0_c_int) return
   ref_size = at%src(at%font(at%src(s)%font)%src(1))%cfg%size_pixels
   associate(cfg => at%src(s)%cfg)
      if (cfg%merge_mode .and. cfg%size_pixels == 0.0_c_float) cfg%size_pixels = ref_size
      at%src(s)%scale_factor = fig_stbtt_scale_for_pixel_height(at%src(s)%info, 1.0_c_float)
      if (cfg%merge_mode .and. cfg%size_pixels /= 0.0_c_float .and. ref_size /= 0.0_c_float) &
         at%src(s)%scale_factor = at%src(s)%scale_factor * (cfg%size_pixels / ref_size)
      at%src(s)%scale_factor = at%src(s)%scale_factor * cfg%extra_size_scale
   endassociate
   ok = .true.
   endfunction source_init

   subroutine setup_special_glyphs(at, f, s)
   !< The fallback and ellipsis code points (`ImFontAtlasBuildSetupFontSpecialGlyphs`), once a source is added.
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32),   intent(in)    :: f   !< Font.
   integer(int32),   intent(in)    :: s   !< The source added.
   integer(int32)                  :: cand(3), k !< Candidates, counter.

   if (at%font(f)%fallback_char == 0_int32) then
      cand = [UNICODE_INVALID, iachar('?', int32), iachar(' ', int32)]
      do k = 1_int32, 3_int32
         if (atlas_glyph_in_font(at, f, cand(k))) then
            at%font(f)%fallback_char = cand(k)
            exit
         endif
      enddo
   endif
   if (at%font(f)%ellipsis_char == 0_int32) then
      cand = [at%src(s)%cfg%ellipsis_char, 8230_int32, 133_int32] ! U+2026, U+0085
      do k = 1_int32, 3_int32
         if (cand(k) /= 0_int32) then
            if (atlas_glyph_in_font(at, f, cand(k))) then
               at%font(f)%ellipsis_char = cand(k)
               exit
            endif
         endif
      enddo
   endif
   if (at%font(f)%ellipsis_char == 0_int32) then
      at%font(f)%ellipsis_char = 133_int32
      at%font(f)%ellipsis_auto_bake = .true.
   endif
   endsubroutine setup_special_glyphs

   subroutine font_discard_bakes(at, f, unused_frames)
   !< A font's bakes unused for `unused_frames` frames discarded (`ImFontAtlasFontDiscardBakes`; 0: all of them).
   type(font_atlas), intent(inout) :: at            !< Atlas.
   integer(int32),   intent(in)    :: f             !< Font.
   integer(int32),   intent(in)    :: unused_frames !< Frames.
   integer(int32)                  :: k             !< Baked slot.

   do k = 1_int32, at%nbaked
      if (at%baked(k)%last_used_frame + unused_frames > at%frame) cycle
      if (at%baked(k)%font /= f .or. at%baked(k)%want_destroy) cycle
      call baked_discard(at, k)
   enddo
   endsubroutine font_discard_bakes

   recursive subroutine discard_bakes(at, unused_frames)
   !< Every bake unused for `unused_frames` frames discarded, but locked fonts' (`ImFontAtlasBuildDiscardBakes`).
   type(font_atlas), intent(inout) :: at            !< Atlas.
   integer(int32),   intent(in)    :: unused_frames !< Frames.
   integer(int32)                  :: k             !< Baked slot.

   do k = 1_int32, at%nbaked
      if (at%baked(k)%font == 0_int32) cycle
      if (at%baked(k)%last_used_frame + unused_frames > at%frame) cycle
      if (at%baked(k)%want_destroy) cycle
      if (iand(at%font(at%baked(k)%font)%flags, FONT_LOCK_BAKED_SIZES) /= 0_int32) cycle
      call baked_discard(at, k)
   enddo
   endsubroutine discard_bakes

   ! private: baked sizes

   recursive function baked_get_or_add(at, f, size, density) result(bk)
   !< The bake of a font at a size and density, made if new (`ImFontAtlasBakedGetOrAdd`).
   type(font_atlas), intent(inout) :: at      !< Atlas.
   integer(int32),   intent(in)    :: f       !< Font.
   real(c_float),    intent(in)    :: size    !< Size, rounded [pixels].
   real(c_float),    intent(in)    :: density !< Density.
   integer(int32)                  :: bk      !< Baked size (0: none).
   integer(int32)                  :: k       !< Slot.

   do k = 1_int32, at%nbaked
      if (at%baked(k)%font /= f .or. at%baked(k)%want_destroy) cycle
      if (at%baked(k)%size == size .and. at%baked(k)%density == density) then
         bk = k
         return
      endif
   enddo
   if (iand(at%font(f)%flags, FONT_LOCK_BAKED_SIZES) /= 0_int32) then
      bk = baked_closest(at, f, size, density)
      if (bk > 0_int32) return
   endif
   bk = baked_add(at, f, size, density)
   endfunction baked_get_or_add

   function baked_closest(at, f, size, density) result(bk)
   !< The closest bake of a font (`ImFontAtlasBakedGetClosestMatch`): the same density first, a larger size unless a
   !< smaller one is closer than half.
   type(font_atlas), intent(in) :: at      !< Atlas.
   integer(int32),   intent(in) :: f       !< Font.
   real(c_float),    intent(in) :: size    !< Size [pixels].
   real(c_float),    intent(in) :: density !< Density.
   integer(int32)               :: bk      !< Baked size (0: none).
   integer(int32)               :: step, k, larger, smaller !< Pass, slot, the matches.

   bk = 0_int32
   do step = 0_int32, 1_int32
      larger = 0_int32
      smaller = 0_int32
      do k = 1_int32, at%nbaked
         if (at%baked(k)%font /= f .or. at%baked(k)%want_destroy) cycle
         if (step == 0_int32 .and. at%baked(k)%density /= density) cycle
         if (at%baked(k)%size > size) then
            if (larger == 0_int32) then
               larger = k
            elseif (at%baked(k)%size < at%baked(larger)%size) then
               larger = k
            endif
         endif
         if (at%baked(k)%size < size) then
            if (smaller == 0_int32) then
               smaller = k
            elseif (at%baked(k)%size > at%baked(smaller)%size) then
               smaller = k
            endif
         endif
      enddo
      if (larger > 0_int32) then
         if (smaller == 0_int32) then
            bk = larger
            return
         endif
         if (at%baked(larger)%size >= size * 2.0_c_float .and. at%baked(smaller)%size > size * 0.5_c_float) then
            bk = larger
            return
         endif
      endif
      if (smaller > 0_int32) then
         bk = smaller
         return
      endif
   enddo
   endfunction baked_closest

   recursive function baked_add(at, f, fsize, density) result(bk)
   !< A new bake (`ImFontAtlasBakedAdd`): its ascent and descent (`FontBakedInit`), the space hidden, the tab added.
   type(font_atlas), intent(inout) :: at      !< Atlas.
   integer(int32),   intent(in)    :: f       !< Font.
   real(c_float),    intent(in)    :: fsize   !< Size, rounded [pixels].
   real(c_float),    intent(in)    :: density !< Density.
   integer(int32)                  :: bk      !< Baked size.
   integer(int32)                  :: k, s    !< Counters.
   integer(c_int)                  :: asc, dsc, gap !< Vertical metrics [font units].
   real(c_float)                   :: scale   !< Layout scale.

   bk = 0_int32
   do k = 1_int32, at%nbaked
      if (at%baked(k)%font == 0_int32 .and. .not. at%baked(k)%want_destroy) then
         bk = k
         exit
      endif
   enddo
   if (bk == 0_int32) then
      if (at%nbaked == size(at%baked, kind=int32)) call grow_baked(at)
      at%nbaked = at%nbaked + 1_int32
      bk = at%nbaked
   endif
   associate(b => at%baked(bk))
      b%font = f
      b%size = fsize
      b%density = density
      b%ascent = 0.0_c_float
      b%descent = 0.0_c_float
      b%fallback_advance = 0.0_c_float
      b%fallback_glyph = 0_int32
      b%load_no_fallback = .false.
      b%load_no_render_on_layout = .false.
      b%want_destroy = .false.
      b%last_used_frame = at%frame
      b%metrics_surface = 0_int64
      b%n_index = 0_int32
      b%nglyph = 0_int32
   endassociate
   do k = 1_int32, at%font(f)%nsrc
      s = at%font(f)%src(k)
      if (at%src(s)%cfg%merge_mode) cycle
      scale = (at%src(s)%scale_factor * fsize) / at%src(s)%cfg%extra_size_scale
      call fig_stbtt_font_vmetrics(at%src(s)%info, asc, dsc, gap)
      at%baked(bk)%ascent = ceil_f(real(asc, c_float) * scale)
      at%baked(bk)%descent = floor_f(real(dsc, c_float) * scale)
   enddo
   call setup_blanks(at, bk)
   endfunction baked_add

   recursive subroutine setup_blanks(at, bk)
   !< The space hidden, the tab four spaces wide unless the font has one (`ImFontAtlasBuildSetupFontBakedBlanks`).
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32),   intent(in)    :: bk  !< Baked size.
   integer(int32)                  :: sp, tab, g !< Glyphs.
   real(c_float)                   :: z(4) !< A blank box.

   sp = atlas_find_glyph_no_fallback(at, bk, 32_int32)
   if (sp > 0_int32) at%baked(bk)%g_visible(sp) = .false.
   tab = atlas_find_glyph_no_fallback(at, bk, 9_int32)
   if (tab == 0_int32 .and. sp > 0_int32) then
      z = 0.0_c_float
      g = add_glyph(at, bk, 0_int32, 9_int32, at%baked(bk)%g_adv(sp) * real(TAB_SIZE, c_float), z, .false., &
                    RECT_INVALID, 0_int32)
   endif
   endsubroutine setup_blanks

   recursive subroutine setup_fallback(at, bk)
   !< The fallback glyph (`ImFontAtlasBuildSetupFontBakedFallback`): the font's fallback code point, else a blank glyph
   !< (code point 0) as wide as a space (or 0.4 of the size).
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32),   intent(in)    :: bk  !< Baked size.
   integer(int32)                  :: g, sp !< Glyphs.
   real(c_float)                   :: adv, z(4) !< Advance, a blank box.

   g = 0_int32
   if (at%font(at%baked(bk)%font)%fallback_char /= 0_int32) &
      g = atlas_find_glyph_no_fallback(at, bk, at%font(at%baked(bk)%font)%fallback_char)
   if (g == 0_int32) then
      sp = atlas_find_glyph_no_fallback(at, bk, 32_int32)
      if (sp > 0_int32) then
         adv = at%baked(bk)%g_adv(sp)
      else
         adv = im_round(at%baked(bk)%size * 0.40_c_float)
      endif
      z = 0.0_c_float
      g = add_glyph(at, bk, 0_int32, 0_int32, adv, z, .false., RECT_INVALID, 0_int32)
   endif
   at%baked(bk)%fallback_glyph = g
   at%baked(bk)%fallback_advance = at%baked(bk)%g_adv(g)
   endsubroutine setup_fallback

   recursive subroutine baked_discard(at, bk)
   !< A bake discarded (`ImFontAtlasBakedDiscard`): its rectangles freed, its glyphs dropped, its slot freed at the
   !< next frame.
   type(font_atlas), intent(inout) :: at !< Atlas.
   integer(int32),   intent(in)    :: bk !< Baked size.
   integer(int32)                  :: g  !< Glyph.

   do g = 1_int32, at%baked(bk)%nglyph
      if (at%baked(bk)%g_pack(g) /= RECT_INVALID) call pack_discard_rect(at, at%baked(bk)%g_pack(g))
   enddo
   at%baked(bk)%nglyph = 0_int32
   at%baked(bk)%n_index = 0_int32
   at%baked(bk)%fallback_glyph = 0_int32
   at%baked(bk)%fallback_advance = 0.0_c_float
   at%baked(bk)%ascent = 0.0_c_float
   at%baked(bk)%descent = 0.0_c_float
   at%baked(bk)%metrics_surface = 0_int64
   at%baked(bk)%want_destroy = .true.
   at%font(at%baked(bk)%font)%last_baked = 0_int32
   endsubroutine baked_discard

   ! private: glyphs

   recursive function load_glyph(at, bk, c, only_advance, adv_out) result(g)
   !< A code point loaded (`ImFontBaked_BuildLoadGlyph`): from the first source that has it, rasterized and packed, or
   !< only its advance (`only_advance`, given in adv_out); not found: the fallback set up and the code point marked.
   type(font_atlas), intent(inout) :: at           !< Atlas.
   integer(int32),   intent(in)    :: bk           !< Baked size.
   integer(int32),   intent(in)    :: c            !< Code point.
   logical,          intent(in)    :: only_advance !< Load the advance only.
   real(c_float),    intent(inout) :: adv_out      !< The advance (only_advance).
   integer(int32)                  :: g            !< Glyph (0: none).
   integer(int32)                  :: f, k, s, e   !< Font, source counter, source, range.
   integer(c_int)                  :: gi           !< Glyph index in the source.
   logical                         :: skip         !< Excluded.

   g = 0_int32
   f = at%baked(bk)%font
   if (iand(at%font(f)%flags, FONT_NO_LOAD_GLYPHS) /= 0_int32) then
      if (at%baked(bk)%fallback_glyph == 0_int32 .and. .not. at%baked(bk)%load_no_fallback) call setup_fallback(at, bk)
      return
   endif
   if (c == at%font(f)%ellipsis_char .and. at%font(f)%ellipsis_auto_bake) then
      g = setup_ellipsis(at, bk)
      if (g > 0_int32) return
   endif
   do k = 1_int32, at%font(f)%nsrc
      s = at%font(f)%src(k)
      skip = .false.
      do e = 1_int32, at%src(s)%cfg%n_exclude
         if (c >= at%src(s)%cfg%exclude(1, e) .and. c <= at%src(s)%cfg%exclude(2, e)) skip = .true.
      enddo
      if (skip) cycle
      gi = fig_stbtt_find_glyph(at%src(s)%info, int(c, c_int))
      if (gi == 0_c_int) cycle
      if (.not. only_advance) then
         g = source_load_glyph(at, s, bk, gi, c, k - 1_int32)
         if (g == 0_int32) cycle
         return
      else
         adv_out = source_advance(at, s, bk, gi)
         call add_advance_only(at, bk, s, c, adv_out)
         return
      endif
   enddo
   if (at%baked(bk)%load_no_fallback) return
   if (at%baked(bk)%fallback_glyph == 0_int32) call setup_fallback(at, bk)
   call grow_index(at, bk, c + 1_int32)
   at%baked(bk)%index_advance(c) = at%baked(bk)%fallback_advance
   at%baked(bk)%index_lookup(c) = GLYPH_NOT_FOUND
   endfunction load_glyph

   subroutine oversample(at, s, bk, ovh, ovv)
   !< A source's oversampling at a bake (`ImFontAtlasBuildGetOversampleFactors`).
   type(font_atlas), intent(in)  :: at       !< Atlas.
   integer(int32),   intent(in)  :: s, bk    !< Source, baked size.
   integer(int32),   intent(out) :: ovh, ovv !< Horizontal, vertical.
   real(c_float)                 :: raster   !< Rasterized size.

   raster = (at%baked(bk)%size * at%baked(bk)%density) * at%src(s)%cfg%rasterizer_density
   if (at%src(s)%cfg%oversample_h /= 0_int32) then
      ovh = at%src(s)%cfg%oversample_h
   elseif (raster > 36.0_c_float .or. at%src(s)%cfg%pixel_snap_h) then
      ovh = 1_int32
   else
      ovh = 2_int32
   endif
   ovv = 1_int32
   if (at%src(s)%cfg%oversample_v /= 0_int32) ovv = at%src(s)%cfg%oversample_v
   endsubroutine oversample

   function source_advance(at, s, bk, gi) result(adv)
   !< A glyph's advance from its source, unclamped (the loader's metrics-only mode).
   type(font_atlas), intent(in) :: at     !< Atlas.
   integer(int32),   intent(in) :: s, bk  !< Source, baked size.
   integer(c_int),   intent(in) :: gi     !< Glyph index.
   real(c_float)                :: adv    !< Advance [pixels].
   integer(c_int)               :: a, lsb !< Advance, bearing [font units].

   call fig_stbtt_glyph_hmetrics(at%src(s)%info, gi, a, lsb)
   adv = real(a, c_float) * (at%src(s)%scale_factor * at%baked(bk)%size)
   endfunction source_advance

   recursive function source_load_glyph(at, s, bk, gi, c, src_idx) result(g)
   !< A glyph rasterized from a source (`ImGui_ImplStbTrueType_FontBakedLoadGlyph`) and added; 0 if no room.
   type(font_atlas), intent(inout) :: at      !< Atlas.
   integer(int32),   intent(in)    :: s, bk   !< Source, baked size.
   integer(c_int),   intent(in)    :: gi      !< Glyph index.
   integer(int32),   intent(in)    :: c       !< Code point.
   integer(int32),   intent(in)    :: src_idx !< The source's place in its font, 0-based.
   integer(int32)                  :: g       !< Glyph.
   integer(int32)                  :: ovh, ovv, w, h, id, t, n !< Oversampling, size, rectangle, bytes.
   integer(c_int)                  :: x0, y0, x1, y1, a, lsb !< Box, metrics.
   real(c_float)                   :: sfl, rd, srx, sry, adv, ref_size, os, offx, offy, rh, rv, sub_x, sub_y !< Scales.
   real(c_float)                   :: box(4)  !< X0, Y0, X1, Y1.

   g = 0_int32
   call oversample(at, s, bk, ovh, ovv)
   sfl = at%src(s)%scale_factor * at%baked(bk)%size
   rd = at%src(s)%cfg%rasterizer_density * at%baked(bk)%density
   srx = ((at%src(s)%scale_factor * at%baked(bk)%size) * rd) * real(ovh, c_float)
   sry = ((at%src(s)%scale_factor * at%baked(bk)%size) * rd) * real(ovv, c_float)
   call fig_stbtt_glyph_box_subpixel(at%src(s)%info, gi, srx, sry, 0.0_c_float, 0.0_c_float, x0, y0, x1, y1)
   call fig_stbtt_glyph_hmetrics(at%src(s)%info, gi, a, lsb)
   adv = real(a, c_float) * sfl
   if (x0 == x1 .or. y0 == y1) then
      box = 0.0_c_float
      g = add_glyph(at, bk, s, c, adv, box, .false., RECT_INVALID, src_idx)
      return
   endif
   w = int(x1 - x0, int32) + ovh - 1_int32
   h = int(y1 - y0, int32) + ovv - 1_int32
   id = pack_add_rect(at, w, h, -1_int32)
   if (id == RECT_INVALID) return
   call fig_stbtt_glyph_box(at%src(s)%info, gi, srx, sry, x0, y0, x1, y1)
   n = w * h
   if (.not. allocated(at%tmp)) allocate(at%tmp(max(n, 4096_int32)))
   if (size(at%tmp, kind=int32) < n) then
      deallocate(at%tmp)
      allocate(at%tmp(n))
   endif
   at%tmp(1:n) = 0_c_int8_t
   call fig_stbtt_make_glyph_prefilter(at%src(s)%info, at%tmp, int(w, c_int), int(h, c_int), int(w, c_int), srx, sry, &
                                       0.0_c_float, 0.0_c_float, int(ovh, c_int), int(ovv, c_int), sub_x, sub_y, gi)
   ref_size = at%src(at%font(at%baked(bk)%font)%src(1))%cfg%size_pixels
   os = 1.0_c_float
   if (ref_size /= 0.0_c_float) os = at%baked(bk)%size / ref_size
   offx = floor_f(at%src(s)%cfg%glyph_offset(1) * os + 0.5_c_float)
   offy = floor_f(at%src(s)%cfg%glyph_offset(2) * os + 0.5_c_float)
   offx = offx + sub_x
   offy = offy + (sub_y + im_round(at%baked(bk)%ascent))
   rh = 1.0_c_float / (real(ovh, c_float) * rd)
   rv = 1.0_c_float / (real(ovv, c_float) * rd)
   t = rect_index(at, id)
   box(1) = real(x0, c_float) * rh + offx
   box(2) = real(y0, c_float) * rv + offy
   box(3) = real(int(x0, int32) + at%rect(3, t), c_float) * rh + offx
   box(4) = real(int(y0, int32) + at%rect(4, t), c_float) * rv + offy
   call set_glyph_bitmap(at, s, t, w)
   g = add_glyph(at, bk, s, c, adv, box, .true., id, src_idx)
   endfunction source_load_glyph

   subroutine set_glyph_bitmap(at, s, t, pitch)
   !< A glyph's bitmap (`at%tmp`) copied into its rectangle, multiplied, the region marked for upload
   !< (`ImFontAtlasBakedSetFontGlyphBitmap`).
   type(font_atlas), intent(inout) :: at    !< Atlas.
   integer(int32),   intent(in)    :: s     !< Source.
   integer(int32),   intent(in)    :: t     !< Rectangle index.
   integer(int32),   intent(in)    :: pitch !< The bitmap's row pitch [bytes].
   integer(int32)                  :: x, y, w, h, i, j, o, v !< Rectangle, counters, offset, value.
   real(c_float)                   :: mul   !< Multiplier.

   x = at%rect(1, t)
   y = at%rect(2, t)
   w = at%rect(3, t)
   h = at%rect(4, t)
   mul = at%src(s)%cfg%rasterizer_multiply
   do j = 0_int32, h - 1_int32
      do i = 0_int32, w - 1_int32
         v = iand(int(at%tmp(j * pitch + i + 1_int32), int32), 255_int32)
         if (mul /= 1.0_c_float) v = int(min(int(real(v, c_float) * mul, int64), 255_int64), int32)
         o = ((y + j) * at%tex_w + x + i) * at%bpp + 1_int32
         if (at%bpp == 1_int32) then
            at%tex(at%tex_cur)%pixels(o) = to_byte(v)
         else
            at%tex(at%tex_cur)%pixels(o) = -1_c_int8_t
            at%tex(at%tex_cur)%pixels(o + 1_int32) = -1_c_int8_t
            at%tex(at%tex_cur)%pixels(o + 2_int32) = -1_c_int8_t
            at%tex(at%tex_cur)%pixels(o + 3_int32) = to_byte(v)
         endif
      enddo
   enddo
   call queue_upload(at, x, y, w, h)
   endsubroutine set_glyph_bitmap

   function add_glyph(at, bk, s, c, adv, box, visible, id, src_idx) result(g)
   !< A glyph added to a bake (`ImFontAtlasBakedAddFontGlyph`): its coordinates from its rectangle, its advance clamped
   !< and snapped by its source (none for the atlas' own: tab, fallback, ellipsis), the code point indexed.
   type(font_atlas), intent(inout) :: at      !< Atlas.
   integer(int32),   intent(in)    :: bk      !< Baked size.
   integer(int32),   intent(in)    :: s       !< Source (0: none).
   integer(int32),   intent(in)    :: c       !< Code point.
   real(c_float),    intent(in)    :: adv     !< Advance [pixels].
   real(c_float),    intent(in)    :: box(4)  !< X0, Y0, X1, Y1 [pixels].
   logical,          intent(in)    :: visible !< It has pixels.
   integer(int32),   intent(in)    :: id      !< Its rectangle (RECT_INVALID: none).
   integer(int32),   intent(in)    :: src_idx !< Its source's place in the font.
   integer(int32)                  :: g       !< Glyph.
   integer(int32)                  :: t       !< Rectangle index.
   real(c_float)                   :: a, ref_size, os, lo, hi, off !< Advance, scale, clamp, recentring.

   if (at%baked(bk)%nglyph == at%baked(bk)%glyph_cap) call grow_glyphs(at, bk)
   at%baked(bk)%nglyph = at%baked(bk)%nglyph + 1_int32
   g = at%baked(bk)%nglyph
   if (g >= 65534_int32) error stop 'figure_ui_atlas: too many glyphs in a baked size'
   associate(b => at%baked(bk))
      b%g_cp(g) = c
      b%g_src(g) = src_idx
      b%g_visible(g) = visible
      b%g_box(:, g) = box
      b%g_uv(:, g) = 0.0_c_float
      b%g_pack(g) = id
      a = adv
   endassociate
   if (id /= RECT_INVALID) then
      t = rect_index(at, id)
      at%baked(bk)%g_uv(1, g) = real(at%rect(1, t), c_float) * at%uv_scale(1)
      at%baked(bk)%g_uv(2, g) = real(at%rect(2, t), c_float) * at%uv_scale(2)
      at%baked(bk)%g_uv(3, g) = real(at%rect(1, t) + at%rect(3, t), c_float) * at%uv_scale(1)
      at%baked(bk)%g_uv(4, g) = real(at%rect(2, t) + at%rect(4, t), c_float) * at%uv_scale(2)
      at%baked(bk)%metrics_surface = at%baked(bk)%metrics_surface + int(at%rect(3, t) * at%rect(4, t), int64)
   endif
   if (s > 0_int32) then
      ref_size = at%src(at%font(at%baked(bk)%font)%src(1))%cfg%size_pixels
      os = 1.0_c_float
      if (ref_size /= 0.0_c_float) os = at%baked(bk)%size / ref_size
      lo = at%src(s)%cfg%glyph_min_advance_x * os
      hi = FLT_MAX
      if (at%src(s)%cfg%glyph_max_advance_x < FLT_MAX) hi = at%src(s)%cfg%glyph_max_advance_x * os
      a = clamp_f(adv, lo, hi)
      if (a /= adv) then
         off = (a - adv) * 0.5_c_float
         if (at%src(s)%cfg%pixel_snap_h) off = trunc_f(off)
         at%baked(bk)%g_box(1, g) = at%baked(bk)%g_box(1, g) + off
         at%baked(bk)%g_box(3, g) = at%baked(bk)%g_box(3, g) + off
      endif
      if (at%src(s)%cfg%pixel_snap_h) a = im_round(a)
      a = a + at%src(s)%cfg%glyph_extra_advance_x
   endif
   at%baked(bk)%g_adv(g) = a
   call grow_index(at, bk, c + 1_int32)
   at%baked(bk)%index_advance(c) = a
   at%baked(bk)%index_lookup(c) = g
   endfunction add_glyph

   subroutine add_advance_only(at, bk, s, c, adv)
   !< A code point's advance indexed without its glyph (`ImFontAtlasBakedAddFontGlyphAdvancedX`).
   type(font_atlas), intent(inout) :: at     !< Atlas.
   integer(int32),   intent(in)    :: bk, s  !< Baked size, source.
   integer(int32),   intent(in)    :: c      !< Code point.
   real(c_float),    intent(in)    :: adv    !< Advance [pixels], unclamped.
   real(c_float)                   :: a, ref_size, os, hi !< Advance, scale, bound.

   ref_size = at%src(at%font(at%baked(bk)%font)%src(1))%cfg%size_pixels
   os = 1.0_c_float
   if (ref_size /= 0.0_c_float) os = at%baked(bk)%size / ref_size
   hi = FLT_MAX
   if (at%src(s)%cfg%glyph_max_advance_x < FLT_MAX) hi = at%src(s)%cfg%glyph_max_advance_x * os
   a = clamp_f(adv, at%src(s)%cfg%glyph_min_advance_x * os, hi)
   if (at%src(s)%cfg%pixel_snap_h) a = im_round(a)
   a = a + at%src(s)%cfg%glyph_extra_advance_x
   call grow_index(at, bk, c + 1_int32)
   at%baked(bk)%index_advance(c) = a
   endsubroutine add_advance_only

   recursive function setup_ellipsis(at, bk) result(g)
   !< The ellipsis baked from three dots, a pixel apart (`ImFontAtlasBuildSetupFontBakedEllipsis`); 0 if no dot.
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32),   intent(in)    :: bk  !< Baked size.
   integer(int32)                  :: g   !< Glyph.
   integer(int32)                  :: dot, dot_id, dw, dh, id, td, t, n, j, i, so, dsto, nb !< Dot, rectangles.
   real(c_float)                   :: step, box(4), adv !< The dots' step, the box, the advance.

   g = 0_int32
   dot = atlas_find_glyph_no_fallback(at, bk, iachar('.', int32))
   if (dot == 0_int32) dot = atlas_find_glyph_no_fallback(at, bk, 65294_int32) ! U+FF0E
   if (dot == 0_int32) return
   dot_id = at%baked(bk)%g_pack(dot)
   td = rect_index(at, dot_id)
   dw = at%rect(3, td)
   dh = at%rect(4, td)
   step = (at%baked(bk)%g_box(3, dot) - at%baked(bk)%g_box(1, dot)) + real(1_int32, c_float)
   id = pack_add_rect(at, dw * 3_int32 + 2_int32, dh, -1_int32)
   adv = (at%baked(bk)%g_box(1, dot) + step * 3.0_c_float) - real(1_int32, c_float)
   if (at%baked(bk)%g_adv(dot) >= adv) adv = at%baked(bk)%g_adv(dot) ! ImMax
   box(1) = at%baked(bk)%g_box(1, dot)
   box(2) = at%baked(bk)%g_box(2, dot)
   box(3) = (at%baked(bk)%g_box(1, dot) + step * real(3_int32, c_float)) - real(1_int32, c_float)
   box(4) = at%baked(bk)%g_box(4, dot)
   g = add_glyph(at, bk, 0_int32, at%font(at%baked(bk)%font)%ellipsis_char, adv, box, .true., id, 0_int32)
   td = rect_index(at, dot_id)
   t = rect_index(at, id)
   nb = dw * at%bpp
   do n = 0_int32, 2_int32
      do j = 0_int32, dh - 1_int32
         so = ((at%rect(2, td) + j) * at%tex_w + at%rect(1, td)) * at%bpp
         dsto = ((at%rect(2, t) + j) * at%tex_w + at%rect(1, t) + (dw + 1_int32) * n) * at%bpp
         do i = 1_int32, nb
            at%tex(at%tex_cur)%pixels(dsto + i) = at%tex(at%tex_cur)%pixels(so + i)
         enddo
      enddo
   enddo
   call queue_upload(at, at%rect(1, t), at%rect(2, t), at%rect(3, t), at%rect(4, t))
   endfunction setup_ellipsis

   subroutine grow_index(at, bk, n)
   !< A bake's code point index covering 0 to n - 1 (`ImFontBaked_BuildGrowIndex`): new entries not loaded.
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32),   intent(in)    :: bk  !< Baked size.
   integer(int32),   intent(in)    :: n   !< Code points.
   real(c_float),  allocatable     :: a(:) !< Grown advances.
   integer(int32), allocatable     :: l(:) !< Grown lookups.
   integer(int32)                  :: cap, old, i !< Capacity, old size, counter.

   old = at%baked(bk)%n_index
   if (n <= old) return
   cap = 0_int32
   if (allocated(at%baked(bk)%index_advance)) cap = size(at%baked(bk)%index_advance, kind=int32)
   if (n > cap) then
      cap = max(n, min(2_int32 * cap, UNICODE_MAX + 1_int32), 256_int32)
      allocate(a(0:cap - 1_int32), l(0:cap - 1_int32))
      do i = 0_int32, old - 1_int32
         a(i) = at%baked(bk)%index_advance(i)
         l(i) = at%baked(bk)%index_lookup(i)
      enddo
      call move_alloc(a, at%baked(bk)%index_advance)
      call move_alloc(l, at%baked(bk)%index_lookup)
   endif
   do i = old, n - 1_int32
      at%baked(bk)%index_advance(i) = -1.0_c_float
      at%baked(bk)%index_lookup(i) = GLYPH_UNUSED
   enddo
   at%baked(bk)%n_index = n
   endsubroutine grow_index

   ! private: texture and packing

   subroutine texture_add(at, w, h)
   !< A new texture, cleared (`ImFontAtlasTextureAdd`): the current one kept to the next frame (`WantDestroyNextFrame`),
   !< the new one current, its scale, a new version, all of it to upload.
   type(font_atlas), intent(inout) :: at   !< Atlas.
   integer(int32),   intent(in)    :: w, h !< Size [pixels].
   integer(int32)                  :: k, t !< Slot, the new texture.

   t = 0_int32
   do k = 1_int32, ATLAS_MAX_TEXTURES
      if (at%tex(k)%unique_id == 0_int32) then
         t = k
         exit
      endif
   enddo
   if (t == 0_int32) error stop 'figure_ui_atlas: too many textures replaced in a frame'
   if (at%tex_cur > 0_int32) at%tex(at%tex_cur)%want_destroy_next_frame = .true.
   at%tex(t)%unique_id = at%tex_next_id
   at%tex_next_id = at%tex_next_id + 1_int32
   at%tex(t)%width = w
   at%tex(t)%height = h
   at%tex(t)%bpp = at%bpp
   at%tex(t)%want_destroy_next_frame = .false.
   if (allocated(at%tex(t)%pixels)) deallocate(at%tex(t)%pixels)
   allocate(at%tex(t)%pixels(w * h * at%bpp))
   at%tex(t)%pixels(:) = 0_c_int8_t
   at%tex(t)%status = ATLAS_TEX_WANT_CREATE ! ImTextureData::Create
   at%tex(t)%tex_id = 0_int64
   at%tex(t)%unused_frames = 0_int32
   at%tex(t)%update_rect = [65535_int32, 65535_int32, 0_int32, 0_int32]
   at%tex(t)%n_updates = 0_int32
   at%tex_cur = t
   at%tex_w = w
   at%tex_h = h
   at%uv_scale(1) = 1.0_c_float / real(w, c_float)
   at%uv_scale(2) = 1.0_c_float / real(h, c_float)
   at%tex_version = at%tex_version + 1_int64
   at%upd_any = .true.
   at%upd = [0_int32, 0_int32, w, h]
   endsubroutine texture_add

   subroutine pack_init(at)
   !< The packer over the current texture (`ImFontAtlasPackInit`), a node per two columns; the counts reset.
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32)                  :: nn  !< Nodes.

   nn = at%tex_w / 2_int32
   if (allocated(at%pack_nodes)) then
      if (size(at%pack_nodes, kind=int32) /= nn * fig_stbrp_node_size()) deallocate(at%pack_nodes)
   endif
   if (.not. allocated(at%pack_nodes)) allocate(at%pack_nodes(nn * fig_stbrp_node_size()))
   call fig_stbrp_init_target(at%pack_ctx, int(at%tex_w, c_int), int(at%tex_h, c_int), at%pack_nodes, int(nn, c_int))
   at%packed_surface = 0_int32
   at%packed_count = 0_int32
   at%max_rect = 0_int32
   at%max_bounds = 0_int32
   endsubroutine pack_init

   recursive function pack_add_rect(at, w, h, overwrite) result(id)
   !< A rectangle packed (`ImFontAtlasPackAddRect`), the texture grown or repacked when full (at most three times);
   !< its id (`overwrite` reuses an existing one, repacking), RECT_INVALID if it cannot fit.
   type(font_atlas), intent(inout) :: at        !< Atlas.
   integer(int32),   intent(in)    :: w, h      !< Size [pixels].
   integer(int32),   intent(in)    :: overwrite !< Id entry to reuse (-1: a new id).
   integer(int32)                  :: id        !< Its id.
   integer(c_int)                  :: r(6)      !< A `stbrp_rect`.
   integer(int32)                  :: attempts, x, y, k !< Attempts left, position, entry.

   if (w <= 0_int32 .or. w > 65535_int32 .or. h <= 0_int32 .or. h > 65535_int32) &
      error stop 'figure_ui_atlas: rectangle size out of range'
   at%max_rect(1) = max(at%max_rect(1), w)
   at%max_rect(2) = max(at%max_rect(2), h)
   x = 0_int32
   y = 0_int32
   do attempts = 3_int32, 0_int32, -1_int32
      r = [0_c_int, int(w + at%padding, c_int), int(h + at%padding, c_int), 0_c_int, 0_c_int, 0_c_int]
      k = int(fig_stbrp_pack_rects(at%pack_ctx, r, 1_c_int), int32)
      x = int(r(4), int32)
      y = int(r(5), int32)
      if (r(6) /= 0_c_int) exit
      if (attempts == 0_int32 .or. at%lock_resize) then
         id = RECT_INVALID
         return
      endif
      call make_space(at)
   enddo
   at%max_bounds(1) = max(at%max_bounds(1), x + w + at%padding)
   at%max_bounds(2) = max(at%max_bounds(2), y + h + at%padding)
   at%packed_count = at%packed_count + 1_int32
   at%packed_surface = at%packed_surface + (w + at%padding) * (h + at%padding)
   if (at%nrect > ubound(at%rect, 2)) call grow_rects(at)
   at%rect(:, at%nrect) = [x, y, w, h]
   at%nrect = at%nrect + 1_int32
   if (overwrite >= 0_int32) then
      at%ri_target(overwrite) = at%nrect - 1_int32
      id = ior(overwrite, ishft(at%ri_gen(overwrite), RECT_GEN_SHIFT))
      return
   endif
   if (at%ri_free < 0_int32) then
      if (at%nri > ubound(at%ri_target, 1)) call grow_rect_index(at)
      k = at%nri
      at%nri = at%nri + 1_int32
      at%ri_gen(k) = 0_int32
   else
      k = at%ri_free
      at%ri_free = at%ri_target(k)
   endif
   at%ri_target(k) = at%nrect - 1_int32
   at%ri_used(k) = .true.
   id = ior(k, ishft(at%ri_gen(k), RECT_GEN_SHIFT))
   endfunction pack_add_rect

   function rect_index(at, id) result(t)
   !< A valid id's rectangle (`ImFontAtlasPackGetRect`); stops on an invalid one.
   type(font_atlas), intent(in) :: at !< Atlas.
   integer(int32),   intent(in) :: id !< Id.
   integer(int32)               :: t  !< Rectangle index, 0-based.

   t = rect_safe(at, id)
   if (t < 0_int32) error stop 'figure_ui_atlas: invalid rectangle id'
   endfunction rect_index

   function rect_safe(at, id) result(t)
   !< An id's rectangle, -1 if invalid or discarded (`ImFontAtlasPackGetRectSafe`).
   type(font_atlas), intent(in) :: at !< Atlas.
   integer(int32),   intent(in) :: id !< Id.
   integer(int32)               :: t  !< Rectangle index, 0-based (-1: none).
   integer(int32)               :: k  !< Entry.

   t = -1_int32
   if (id == RECT_INVALID) return
   k = iand(id, RECT_INDEX_MASK)
   if (k >= at%nri) return
   if (at%ri_gen(k) /= ishft(id, -RECT_GEN_SHIFT) .or. .not. at%ri_used(k)) return
   t = at%ri_target(k)
   endfunction rect_safe

   recursive subroutine pack_discard_rect(at, id)
   !< A rectangle given back (`ImFontAtlasPackDiscardRect`): its id freed (a new generation), its surface counted as
   !< discarded until the next repack.
   type(font_atlas), intent(inout) :: at !< Atlas.
   integer(int32),   intent(in)    :: id !< Id.
   integer(int32)                  :: k, t !< Entry, rectangle.

   t = rect_index(at, id)
   k = iand(id, RECT_INDEX_MASK)
   at%ri_used(k) = .false.
   at%ri_target(k) = at%ri_free
   at%ri_gen(k) = iand(at%ri_gen(k) + 1_int32, RECT_GEN_MAX)
   if (at%ri_gen(k) == 0_int32) at%ri_gen(k) = 1_int32
   at%ri_free = k
   at%discarded_count = at%discarded_count + 1_int32
   at%discarded_surface = at%discarded_surface + (at%rect(3, t) + at%padding) * (at%rect(4, t) + at%padding)
   at%rect(3, t) = 0_int32
   at%rect(4, t) = 0_int32
   endsubroutine pack_discard_rect

   recursive subroutine make_space(at)
   !< Room made (`ImFontAtlasTextureMakeSpace`): the bakes unused for two frames discarded, then the texture grown,
   !< or repacked at its size when a fifth of it is discarded.
   type(font_atlas), intent(inout) :: at !< Atlas.

   call discard_bakes(at, 2_int32)
   if (real(at%discarded_surface, c_float) < real(at%packed_surface, c_float) * 0.20_c_float) then
      call texture_grow(at, -1_int32, -1_int32)
   else
      call texture_repack(at, (at%tex_w), (at%tex_h)) ! copies: the repack sets the size
   endif
   endsubroutine make_space

   recursive subroutine texture_grow(at, old_w, old_h)
   !< The texture grown (`ImFontAtlasTextureGrow`): height before width, so it stays roughly square, at least the
   !< largest rectangle, within the least and greatest sizes.
   type(font_atlas), intent(inout) :: at           !< Atlas.
   integer(int32),   intent(in)    :: old_w, old_h !< The size to grow from (-1: the current).
   integer(int32)                  :: ow, oh, nw, nh !< Old and new sizes.

   ow = old_w
   oh = old_h
   if (ow == -1_int32) ow = at%tex_w
   if (oh == -1_int32) oh = at%tex_h
   if (oh <= ow) then
      nw = ow
      nh = oh * 2_int32
   else
      nw = ow * 2_int32
      nh = oh
   endif
   nw = max(nw, upper_pow2(at%max_rect(1) + at%padding))
   nh = max(nh, upper_pow2(at%max_rect(2) + at%padding))
   nw = min(max(nw, at%tex_min_w), at%tex_max_w)
   nh = min(max(nh, at%tex_min_h), at%tex_max_h)
   if (nw == ow .and. nh == oh) return
   call texture_repack(at, nw, nh)
   endsubroutine texture_grow

   recursive subroutine texture_repack(at, w, h)
   !< The rectangles repacked into a new texture (`ImFontAtlasTextureRepack`), in id order, their pixels copied from
   !< the old texture (kept to the next frame), the discarded ones dropped; the glyphs' and the fixed pictures'
   !< coordinates refreshed. Grown instead if they do not fit (the new texture dropped at the next frame, the old one
   !< current again).
   type(font_atlas), intent(inout) :: at                     !< Atlas.
   integer(int32),   intent(in)    :: w, h                   !< New size [pixels].
   integer(int32),    allocatable  :: old_rect(:,:)          !< The old rectangles.
   integer(int32),    allocatable  :: old_target(:)          !< The old ids' rectangles.
   integer(int32)                  :: ow, oh, onrect, k, t, id, nt, bk, g, j, i, so, dso, nb !< Counters.
   integer(int32)                  :: ot, cur                !< The old texture, the new one.
   real(c_float)                   :: old_uv(2)              !< Old scale.

   at%lock_resize = .true.
   ow = at%tex_w
   oh = at%tex_h
   old_uv = at%uv_scale
   ot = at%tex_cur
   call texture_add(at, w, h)
   cur = at%tex_cur
   call pack_init(at)
   onrect = at%nrect
   call move_alloc(at%rect, old_rect)
   allocate(at%rect(4, 0:ubound(old_rect, 2)))
   at%nrect = 0_int32
   allocate(old_target(0:max(at%nri - 1_int32, 0_int32)))
   do k = 0_int32, at%nri - 1_int32
      old_target(k) = at%ri_target(k)
   enddo
   do k = 0_int32, at%nri - 1_int32
      if (.not. at%ri_used(k)) cycle
      t = old_target(k)
      if (old_rect(3, t) == 0_int32 .and. old_rect(4, t) == 0_int32) cycle
      id = pack_add_rect(at, old_rect(3, t), old_rect(4, t), k)
      if (id == RECT_INVALID) then ! undone: the old texture back, then grown
         deallocate(at%rect)
         call move_alloc(old_rect, at%rect)
         at%nrect = onrect
         do i = 0_int32, at%nri - 1_int32
            at%ri_target(i) = old_target(i)
         enddo
         at%tex(cur)%want_destroy_next_frame = .true. ! ImFontAtlasBuildSetTexture(atlas, old_tex)
         at%tex(ot)%want_destroy_next_frame = .false.
         at%tex_cur = ot
         at%tex_w = ow
         at%tex_h = oh
         at%uv_scale = old_uv
         at%tex_version = at%tex_version + 1_int64
         call texture_grow(at, w, h)
         return
      endif
      nt = at%ri_target(k)
      nb = old_rect(3, t) * at%bpp
      do j = 0_int32, old_rect(4, t) - 1_int32
         so = ((old_rect(2, t) + j) * ow + old_rect(1, t)) * at%bpp
         dso = ((at%rect(2, nt) + j) * at%tex_w + at%rect(1, nt)) * at%bpp
         do i = 1_int32, nb
            at%tex(cur)%pixels(dso + i) = at%tex(ot)%pixels(so + i)
         enddo
      enddo
   enddo
   at%discarded_count = 0_int32
   at%discarded_surface = 0_int32
   do bk = 1_int32, at%nbaked
      if (at%baked(bk)%font == 0_int32) cycle
      do g = 1_int32, at%baked(bk)%nglyph
         if (at%baked(bk)%g_pack(g) == RECT_INVALID) cycle
         t = rect_index(at, at%baked(bk)%g_pack(g))
         at%baked(bk)%g_uv(1, g) = real(at%rect(1, t), c_float) * at%uv_scale(1)
         at%baked(bk)%g_uv(2, g) = real(at%rect(2, t), c_float) * at%uv_scale(2)
         at%baked(bk)%g_uv(3, g) = real(at%rect(1, t) + at%rect(3, t), c_float) * at%uv_scale(1)
         at%baked(bk)%g_uv(4, g) = real(at%rect(2, t) + at%rect(4, t), c_float) * at%uv_scale(2)
      enddo
   enddo
   call update_tex_data(at)
   at%lock_resize = .false.
   endsubroutine texture_repack

   recursive subroutine update_tex_data(at)
   !< The white pixels and cursors, the lines and the corners: packed and drawn if new, their coordinates refreshed
   !< (`ImFontAtlasBuildUpdateTexData`).
   type(font_atlas), intent(inout) :: at          !< Atlas.
   integer(int32)                  :: x, y, w, h  !< A rectangle.
   logical                         :: found       !< It exists.
   logical                         :: cursors     !< With cursors.

   cursors = iand(at%flags, ATLAS_NO_MOUSE_CURSORS) == 0_int32
   call atlas_rect(at, at%pack_cursors, x, y, w, h, found)
   if (.not. found) then
      if (cursors) then
         at%pack_cursors = add_custom_rect(at, CURSOR_W * 2_int32 + 1_int32, CURSOR_H)
      else
         at%pack_cursors = add_custom_rect(at, 2_int32, 2_int32)
      endif
      call atlas_rect(at, at%pack_cursors, x, y, w, h, found)
      call cursors_draw(at%tex(at%tex_cur)%pixels, at%tex_w, at%bpp, x, y, cursors)
   endif
   at%uv_white(1) = (real(x, c_float) + 0.5_c_float) * at%uv_scale(1)
   at%uv_white(2) = (real(y, c_float) + 0.5_c_float) * at%uv_scale(2)
   if (iand(at%flags, ATLAS_NO_BAKED_LINES) == 0_int32) then
      call atlas_rect(at, at%pack_lines, x, y, w, h, found)
      if (.not. found) then
         call lines_size(w, h)
         at%pack_lines = add_custom_rect(at, w, h)
         call atlas_rect(at, at%pack_lines, x, y, w, h, found)
         found = .false.
      endif
      call lines_draw(at%tex(at%tex_cur)%pixels, at%tex_w, at%bpp, x, y, w, at%uv_scale, .not. found, at%uv_lines)
   endif
   if (iand(at%flags, ATLAS_NO_BAKED_CORNERS) == 0_int32) then
      call atlas_rect(at, at%pack_corners, x, y, w, h, found)
      if (.not. found) then
         call corners_size(w, h)
         at%pack_corners = add_custom_rect(at, w, h)
         call atlas_rect(at, at%pack_corners, x, y, w, h, found)
         found = .false.
      endif
      call corners_draw(at%tex(at%tex_cur)%pixels, at%tex_w, at%bpp, x, y, w, h, at%uv_scale, .not. found, &
                        at%uv_corners)
   endif
   endsubroutine update_tex_data

   recursive function add_custom_rect(at, w, h) result(id)
   !< A rectangle of the atlas' own (`ImFontAtlas::AddCustomRect`), marked for upload.
   type(font_atlas), intent(inout) :: at   !< Atlas.
   integer(int32),   intent(in)    :: w, h !< Size [pixels].
   integer(int32)                  :: id   !< Its id.
   integer(int32)                  :: t    !< Rectangle.

   id = pack_add_rect(at, w, h, -1_int32)
   if (id == RECT_INVALID) error stop 'figure_ui_atlas: no room for the atlas pictures'
   t = rect_index(at, id)
   call queue_upload(at, at%rect(1, t), at%rect(2, t), at%rect(3, t), at%rect(4, t))
   endfunction add_custom_rect

   subroutine queue_upload(at, x, y, w, h)
   !< A region of the texture changed (`ImFontAtlasTextureBlockQueueUpload` on the current texture): added to the region
   !< to upload (`atlas_take_update`'s), to the texture's `UpdateRect`, and to its `Updates` when the renderer has it
   !< (status OK or WantUpdates, then WantUpdates).
   type(font_atlas), intent(inout) :: at         !< Atlas.
   integer(int32),   intent(in)    :: x, y, w, h !< Region.

   if (at%tex_cur > 0_int32) call texture_queue_upload(at%tex(at%tex_cur), x, y, w, h)
   if (.not. at%upd_any) then
      at%upd = [x, y, x + w, y + h]
      at%upd_any = .true.
      return
   endif
   at%upd(1) = min(at%upd(1), x)
   at%upd(2) = min(at%upd(2), y)
   at%upd(3) = max(at%upd(3), x + w)
   at%upd(4) = max(at%upd(4), y + h)
   endsubroutine queue_upload

   ! the textures' protocol (ImTextureData's)

   subroutine atlas_textures_ack(at)
   !< The textures' requests answered by a back end without a GPU (FIGURE's headless and remote loops,
   !< `figure_loop_textures_ack`): a texture to create or update gets its id (its `UniqueID` with the top bit set) and
   !< is OK; a texture to destroy is destroyed (id 0).
   type(font_atlas), intent(inout) :: at !< Atlas.
   integer(int32)                  :: k  !< Slot.

   do k = 1_int32, ATLAS_MAX_TEXTURES
      associate(td => at%tex(k))
      if (td%unique_id <= 0_int32) cycle
      if (td%status == ATLAS_TEX_WANT_CREATE .or. td%status == ATLAS_TEX_WANT_UPDATES) then
         td%tex_id = ior(TEX_ID_HEADLESS, int(td%unique_id, int64))
         call atlas_texture_set_status(td, ATLAS_TEX_OK)
      elseif (td%status == ATLAS_TEX_WANT_DESTROY) then
         td%tex_id = 0_int64
         call atlas_texture_set_status(td, ATLAS_TEX_DESTROYED)
      endif
      endassociate
   enddo
   endsubroutine atlas_textures_ack

   subroutine atlas_texture_set_status(td, status)
   !< A texture's status as its renderer sets it (`ImTextureData::SetStatus`): destroyed by the renderer while the atlas
   !< still wants it (not replaced, its pixels there), it is to create again.
   type(atlas_texture_data), intent(inout) :: td     !< Texture.
   integer(int32),           intent(in)    :: status !< `ATLAS_TEX_*`.

   td%status = status
   if (status == ATLAS_TEX_DESTROYED .and. .not. td%want_destroy_next_frame .and. allocated(td%pixels)) &
      td%status = ATLAS_TEX_WANT_CREATE
   endsubroutine atlas_texture_set_status

   subroutine texture_queue_upload(td, x, y, w, h)
   !< `ImFontAtlasTextureBlockQueueUpload`'s texture part: the region added to `UpdateRect`, and to `Updates` when the
   !< renderer has the texture (status OK or WantUpdates, which it becomes).
   type(atlas_texture_data), intent(inout) :: td         !< Texture.
   integer(int32),           intent(in)    :: x, y, w, h !< Region [pixels].
   integer(int32)                          :: x1, y1     !< The rectangle's new ends.
   integer(int32), allocatable             :: grown(:,:) !< Updates grown.

   x1 = max(merge(0_int32, td%update_rect(1) + td%update_rect(3), td%update_rect(3) == 0_int32), x + w)
   y1 = max(merge(0_int32, td%update_rect(2) + td%update_rect(4), td%update_rect(4) == 0_int32), y + h)
   td%update_rect(1) = min(td%update_rect(1), x)
   td%update_rect(2) = min(td%update_rect(2), y)
   td%update_rect(3) = x1 - td%update_rect(1)
   td%update_rect(4) = y1 - td%update_rect(2)
   if (td%status /= ATLAS_TEX_OK .and. td%status /= ATLAS_TEX_WANT_UPDATES) return
   td%status = ATLAS_TEX_WANT_UPDATES
   if (.not. allocated(td%updates)) allocate(td%updates(4, 16))
   if (td%n_updates >= size(td%updates, 2, kind=int32)) then
      allocate(grown(4, 2_int32 * size(td%updates, 2, kind=int32)))
      grown(:, 1:td%n_updates) = td%updates(:, 1:td%n_updates)
      call move_alloc(grown, td%updates)
   endif
   td%n_updates = td%n_updates + 1_int32
   td%updates(:, td%n_updates) = [x, y, w, h]
   endsubroutine texture_queue_upload

   subroutine texture_new_frame(td)
   !< A texture's status at a new frame (`ImFontAtlasUpdateNewFrame`): OK, its uploads forgotten; destroyed by the
   !< renderer, freed when it was replaced, else to create again; replaced in the last frame, to destroy (frames
   !< counted while it waits); to destroy and never given to the renderer (no id), freed.
   type(atlas_texture_data), intent(inout) :: td     !< Texture.
   logical                                 :: remove !< Freed.

   remove = .false.
   if (td%status == ATLAS_TEX_OK) then
      td%n_updates = 0_int32
      td%update_rect = [65535_int32, 65535_int32, 0_int32, 0_int32]
   endif
   if (td%status == ATLAS_TEX_DESTROYED) then
      if (td%want_destroy_next_frame) then
         remove = .true.
      else
         td%status = ATLAS_TEX_WANT_CREATE
      endif
   elseif (td%want_destroy_next_frame .and. td%status /= ATLAS_TEX_WANT_DESTROY) then
      td%status = ATLAS_TEX_WANT_DESTROY
   endif
   if (td%status == ATLAS_TEX_WANT_DESTROY) td%unused_frames = td%unused_frames + 1_int32
   if (td%status == ATLAS_TEX_WANT_DESTROY .and. td%tex_id == 0_int64) remove = .true.
   if (remove) call texture_forget(td)
   endsubroutine texture_new_frame

   subroutine texture_forget(td)
   !< A texture freed: its slot free (`UniqueID` 0), its protocol back to a new record's.
   type(atlas_texture_data), intent(inout) :: td !< Texture.

   if (allocated(td%pixels)) deallocate(td%pixels)
   td%unique_id = 0_int32
   td%want_destroy_next_frame = .false.
   td%status = ATLAS_TEX_DESTROYED
   td%tex_id = 0_int64
   td%unused_frames = 0_int32
   td%update_rect = [65535_int32, 65535_int32, 0_int32, 0_int32]
   td%n_updates = 0_int32
   endsubroutine texture_forget

   ! private: storage

   subroutine grow_fonts(at)
   !< Room for more fonts.
   type(font_atlas), intent(inout) :: at  !< Atlas.
   type(font_face), allocatable    :: n(:) !< Grown.
   integer(int32)                  :: k   !< Counter.

   allocate(n(2_int32 * size(at%font, kind=int32)))
   do k = 1_int32, at%nfont
      n(k) = at%font(k)
   enddo
   call move_alloc(n, at%font)
   endsubroutine grow_fonts

   subroutine grow_sources(at)
   !< Room for more sources; their bytes and parses moved, not copied (their addresses kept).
   type(font_atlas), intent(inout) :: at  !< Atlas.
   type(font_source), allocatable  :: n(:) !< Grown.
   integer(int32)                  :: k   !< Counter.

   allocate(n(2_int32 * size(at%src, kind=int32)))
   do k = 1_int32, at%nsrc
      n(k)%cfg = at%src(k)%cfg
      n(k)%scale_factor = at%src(k)%scale_factor
      n(k)%font = at%src(k)%font
      call move_alloc(at%src(k)%data, n(k)%data)
      call move_alloc(at%src(k)%info, n(k)%info)
   enddo
   call move_alloc(n, at%src)
   endsubroutine grow_sources

   subroutine grow_baked(at)
   !< Room for more bakes; their arrays moved.
   type(font_atlas), intent(inout) :: at  !< Atlas.
   type(baked_font), allocatable   :: n(:) !< Grown.
   integer(int32)                  :: k   !< Counter.

   allocate(n(2_int32 * size(at%baked, kind=int32)))
   do k = 1_int32, at%nbaked
      call baked_move(at%baked(k), n(k))
   enddo
   call move_alloc(n, at%baked)
   endsubroutine grow_baked

   subroutine baked_move(a, b)
   !< A bake moved from a to b (its arrays moved, not copied).
   type(baked_font), intent(inout) :: a !< From.
   type(baked_font), intent(inout) :: b !< To.

   b%font = a%font
   b%size = a%size
   b%density = a%density
   b%ascent = a%ascent
   b%descent = a%descent
   b%fallback_advance = a%fallback_advance
   b%fallback_glyph = a%fallback_glyph
   b%load_no_fallback = a%load_no_fallback
   b%load_no_render_on_layout = a%load_no_render_on_layout
   b%want_destroy = a%want_destroy
   b%last_used_frame = a%last_used_frame
   b%metrics_surface = a%metrics_surface
   b%n_index = a%n_index
   b%nglyph = a%nglyph
   b%glyph_cap = a%glyph_cap
   if (allocated(a%index_advance)) call move_alloc(a%index_advance, b%index_advance)
   if (allocated(a%index_lookup)) call move_alloc(a%index_lookup, b%index_lookup)
   if (allocated(a%g_cp)) call move_alloc(a%g_cp, b%g_cp)
   if (allocated(a%g_src)) call move_alloc(a%g_src, b%g_src)
   if (allocated(a%g_visible)) call move_alloc(a%g_visible, b%g_visible)
   if (allocated(a%g_adv)) call move_alloc(a%g_adv, b%g_adv)
   if (allocated(a%g_box)) call move_alloc(a%g_box, b%g_box)
   if (allocated(a%g_uv)) call move_alloc(a%g_uv, b%g_uv)
   if (allocated(a%g_pack)) call move_alloc(a%g_pack, b%g_pack)
   endsubroutine baked_move

   subroutine grow_glyphs(at, bk)
   !< Room for more glyphs in a bake.
   type(font_atlas), intent(inout) :: at   !< Atlas.
   integer(int32),   intent(in)    :: bk   !< Baked size.
   integer(int32),   allocatable   :: icp(:), isrc(:), ipk(:) !< Grown integers.
   logical,          allocatable   :: vis(:) !< Grown flags.
   real(c_float),    allocatable   :: adv(:), box(:,:), uv(:,:) !< Grown reals.
   integer(int32)                  :: cap, n, g !< Capacity, glyphs, counter.

   n = at%baked(bk)%nglyph
   cap = max(64_int32, 2_int32 * at%baked(bk)%glyph_cap)
   allocate(icp(cap), isrc(cap), ipk(cap), vis(cap), adv(cap), box(4, cap), uv(4, cap))
   do g = 1_int32, n
      icp(g) = at%baked(bk)%g_cp(g)
      isrc(g) = at%baked(bk)%g_src(g)
      ipk(g) = at%baked(bk)%g_pack(g)
      vis(g) = at%baked(bk)%g_visible(g)
      adv(g) = at%baked(bk)%g_adv(g)
      box(:, g) = at%baked(bk)%g_box(:, g)
      uv(:, g) = at%baked(bk)%g_uv(:, g)
   enddo
   call move_alloc(icp, at%baked(bk)%g_cp)
   call move_alloc(isrc, at%baked(bk)%g_src)
   call move_alloc(ipk, at%baked(bk)%g_pack)
   call move_alloc(vis, at%baked(bk)%g_visible)
   call move_alloc(adv, at%baked(bk)%g_adv)
   call move_alloc(box, at%baked(bk)%g_box)
   call move_alloc(uv, at%baked(bk)%g_uv)
   at%baked(bk)%glyph_cap = cap
   endsubroutine grow_glyphs

   subroutine grow_rects(at)
   !< Room for more rectangles.
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32), allocatable     :: n(:,:) !< Grown.
   integer(int32)                  :: k   !< Counter.

   allocate(n(4, 0:2_int32 * (ubound(at%rect, 2) + 1_int32) - 1_int32))
   do k = 0_int32, at%nrect - 1_int32
      n(:, k) = at%rect(:, k)
   enddo
   call move_alloc(n, at%rect)
   endsubroutine grow_rects

   subroutine grow_rect_index(at)
   !< Room for more rectangle ids.
   type(font_atlas), intent(inout) :: at  !< Atlas.
   integer(int32), allocatable     :: t(:), g(:) !< Grown.
   logical,        allocatable     :: u(:) !< Grown.
   integer(int32)                  :: k, cap !< Counter, capacity.

   cap = 2_int32 * (ubound(at%ri_target, 1) + 1_int32)
   allocate(t(0:cap - 1_int32), g(0:cap - 1_int32), u(0:cap - 1_int32))
   do k = 0_int32, at%nri - 1_int32
      t(k) = at%ri_target(k)
      g(k) = at%ri_gen(k)
      u(k) = at%ri_used(k)
   enddo
   call move_alloc(t, at%ri_target)
   call move_alloc(g, at%ri_gen)
   call move_alloc(u, at%ri_used)
   endsubroutine grow_rect_index

   ! private: Dear ImGui's arithmetic

   pure function im_round(x) result(y)
   !< `IM_ROUND`, `(float)(int)(x + 0.5f)` (positive values; aint is a library call with ifx).
   real(c_float), intent(in) :: x !< Value.
   real(c_float)             :: y !< Rounded.

   y = real(int(x + 0.5_c_float, int32), c_float)
   endfunction im_round

   pure function trunc_f(x) result(y)
   !< `ImTrunc`, `(float)(int)x`.
   real(c_float), intent(in) :: x !< Value.
   real(c_float)             :: y !< Truncated.

   y = aint(x)
   endfunction trunc_f

   pure function floor_f(x) result(y)
   !< `floorf`.
   real(c_float), intent(in) :: x !< Value.
   real(c_float)             :: y !< Floor.

   y = aint(x)
   if (y > x) y = y - 1.0_c_float
   endfunction floor_f

   pure function ceil_f(x) result(y)
   !< `ceilf`.
   real(c_float), intent(in) :: x !< Value.
   real(c_float)             :: y !< Ceiling.

   y = aint(x)
   if (y < x) y = y + 1.0_c_float
   endfunction ceil_f

   pure function clamp_f(v, lo, hi) result(y)
   !< `ImClamp`: `v < lo ? lo : v > hi ? hi : v`.
   real(c_float), intent(in) :: v, lo, hi !< Value, bounds.
   real(c_float)             :: y         !< Clamped.

   if (v < lo) then
      y = lo
   elseif (v > hi) then
      y = hi
   else
      y = v
   endif
   endfunction clamp_f

   pure function upper_pow2(v) result(p)
   !< `ImUpperPowerOfTwo`: the least power of two not below v (0 for 0).
   integer(int32), intent(in) :: v !< Value.
   integer(int32)             :: p !< Power of two.

   p = 0_int32
   if (v <= 0_int32) return
   p = 1_int32
   do while (p < v)
      p = p * 2_int32
   enddo
   endfunction upper_pow2

   pure function to_byte(v) result(b)
   !< A value 0 to 255 as a byte.
   integer(int32), intent(in) :: v !< Value.
   integer(c_int8_t)          :: b !< Byte.

   b = int(v - 256_int32 * (v / 128_int32), c_int8_t)
   endfunction to_byte
endmodule figure_ui_atlas
