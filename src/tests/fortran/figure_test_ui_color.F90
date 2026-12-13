!< figure_test_ui_color_state, figure_test_ui_color's state and checks (its frame hook is a module procedure).
module figure_test_ui_color_state
!< figure_test_ui_color_state, figure_test_ui_color's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P19 (the colour widgets), Implementation B against Dear ImGui. A headless application runs NF
!< frames; before each frame the same scripted mouse events (moves, left and right presses and releases) are queued to
!< Dear ImGui's IO and to B's context, and the same UI is built on both sides in three windows: colour pickers drawn in
!< place (`ColorPicker4`, `ColorPicker3`) with the `ImGuiColorEditFlags` sets `NoInputs | AlphaBar` (hue bar, alpha bar,
!< side preview, label), `NoInputs | PickerHueWheel` through `ColorPicker3` (`NoAlpha`), `NoInputs | AlphaBar |
!< NoSidePreview | PickerHueWheel | Float`, `NoInputs | NoAlpha` (no picker form: the right click's options popup, its
!< two previews, the wheel picked there and stored), `NoInputs | InputHSV | AlphaBar | PickerHueBar | NoLabel` with a
!< reference colour (`Current`, `Original`, a click on the original restoring it), `NoInputs | NoAlpha | PickerHueWheel
!< | PickerNoRotate | AlphaPreviewHalf`, `AlphaBar` with its three input rows (RGB, HSV, hexadecimal) and `Float |
!< NoAlpha | PickerHueBar | DisplayRGB | DisplayHSV` with two (P11, from pure green); colour edits as FIGURE builds them
!< (`ColorEdit3(NoInputs | NoLabel)`, the gradient editor's; `ColorEdit4(NoInputs | AlphaBar)`; `ColorEdit4(AlphaBar)`,
!< `ig_color_edit`'s, with its input row), their swatches clicked to open the picker popup (its picker, with the three
!< rows, dragged, the popup closed by a click outside), the last one's options popup (HSV picked for the stored display,
!< `Copy as..` and its popup). The mouse drags the saturation-value squares and triangles (inside, then outside:
!< clamped, the closest point), the hue bars and wheels, the alpha bars, through grey and black (the hue and saturation
!< kept); then the rows' drags: P11's HSV row (`DragFloat`, `%0.3f`), its value; its RGB row (`DragFloat`, the R/G/B
!< markers), green dragged past 0, where the colour would turn black and lose its hue (`value_changed_fix_hue_wrap`
!< keeps the hue and halves the value: P11 must never be black; pure green, as the hue 1/3 converts back exactly,
!< where blue's 2/3 leaves a green residue that is not black); P5's RGB row (`DragInt`, `%3d`, the markers), green;
!< its HSV row, the hue; the last edit's HSV row (`DragInt`, `H:%3d`, the letters), the saturation; a right click on a
!< drag of P5 (the row's own options popup: the data type, `Copy as..`), closed by a click outside.
!<
!< The hexadecimal rows (P20: an `InputText` with `CharsUppercase`) are compared as everything else: P5's is clicked,
!< its text selected (Ctrl+A) and typed over in lower case (`#ff8000c0`: each character applied as typed, the colour
!< read back with `%02X`), a partial text (`12 34 zz`: the components not read 0, the alpha 255), signs (`-1+2`), Escape
!< (the text reverted); a double click on P5's red drag types 128 (the drags' text input). The mouse never rests on
!< a swatch long enough for Dear ImGui's tooltip (not modelled: P22) nor drags one (drag and drop, not modelled). The
!< characters are loaded in
!< an order (`GLYPHS`: a `~` before the `8`) that keeps the digits off the left border of Dear ImGui's atlas texture: a
!< glyph packed at x = 0 has no padding column on its left there (B's has one), so the CPU renderer's bilinear sampling
!< of its left edge differs (by up to 35 levels on 3 pixels of each `8` the drags show in the natural order), an atlas
!< layout residual unrelated to the colour widgets (the draw lists are identical).
!<
!< Compared on each frame: every widget's result and its colour bit for bit, the stored options
!< (`io.ConfigColorEditFlags`), `IsPopupOpen`, the last item's queries and rect after each widget; after each frame's
!< `Render` (the native layer's frame hook) Dear ImGui's draw data against B's frame (`ui_render`), list by list
!< (commands, indices, vertices to the bit, texture coordinates mapped through each atlas's rectangles to 1e-3 texel),
!< then the two pictures drawn by figure_render_cpu, pixel by pixel (no channel may differ by more than 2).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_int, c_int16_t, &
                                        c_int32_t, c_int64_t, c_int8_t, c_loc, c_long_long, c_null_char, c_null_funptr, &
                                        c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real64
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : im_vec2, im_texture_ref, igBegin, igEnd, igCalcTextSize, igGetDrawListSharedData, igGetFont,  &
                          igGetFontSize, igGetIO_Nil, igGetStyleColorVec4, igGetStyle, igSameLine, igSetNextWindowPos,   &
                          igSetNextWindowSize, igIsItemHovered, igIsItemActive, igIsItemActivated, igIsItemDeactivated, &
                          igIsItemDeactivatedAfterEdit, igIsItemEdited, igIsItemToggledOpen, igIsItemClicked,           &
                          igIsItemVisible, igIsItemFocused, igGetItemRectMin, igGetItemRectMax, igIsPopupOpen_Str,      &
                          igSetNextItemWidth, igColorPicker3, igColorPicker4, igColorEdit3, igColorEdit4
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiCol_COUNT,                    &
                                ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel, ImGuiColorEditFlags_NoAlpha,  &
                                ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoLabel,                              &
                                ImGuiColorEditFlags_NoSidePreview, ImGuiColorEditFlags_AlphaPreviewHalf,                &
                                ImGuiColorEditFlags_AlphaBar, ImGuiColorEditFlags_Float, ImGuiColorEditFlags_PickerHueBar, &
                                ImGuiColorEditFlags_PickerHueWheel, ImGuiColorEditFlags_PickerNoRotate,                 &
                                ImGuiColorEditFlags_InputHSV, ImGuiColorEditFlags_DefaultOptions_,                      &
                                ImGuiColorEditFlags_DisplayRGB, ImGuiColorEditFlags_DisplayHSV, ImGuiMod_Ctrl,          &
                                ImGuiKey_A, ImGuiKey_Enter, ImGuiKey_Escape
use figure_render, only : render_frame, render_texture
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_key, io_add_char
use figure_ui_layout, only : ui_same_line, ui_set_next_item_width
use figure_ui_popup, only : ui_is_popup_open
use figure_ui_render, only : ui_render, ui_set_font, ui_texture_of
use figure_ui_style, only : style_default_theme
use figure_ui_widgets_color
use figure_ui_window

implicit none
private
public :: run

type, bind(C) :: im_vector
   !< `ImVector`: size, capacity, data.
   integer(c_int) :: size = 0_c_int     !< Size.
   integer(c_int) :: capacity = 0_c_int !< Capacity.
   type(c_ptr)    :: data               !< Data.
endtype im_vector

type, bind(C) :: dear_atlas
   !< `ImFontAtlas`'s first members (imgui.h, 1.93).
   integer(c_int)     :: flags, tex_desired_format, tex_glyph_padding !< Flags, format, padding.
   integer(c_int)     :: tex_min_w, tex_min_h, tex_max_w, tex_max_h  !< Texture limits.
   type(c_ptr)        :: user_data                                   !< UserData.
   type(c_ptr)        :: texref_data                                 !< TexRef._TexData.
   integer(c_int64_t) :: texref_id                                   !< TexRef._TexID.
   type(c_ptr)        :: tex_data                                    !< TexData.
endtype dear_atlas

type, bind(C) :: dear_font
   !< `ImFont`'s first members.
   type(c_ptr)        :: last_baked, owner_atlas  !< LastBaked, OwnerAtlas.
   integer(c_int)     :: flags                    !< Flags.
   real(c_float)      :: density                  !< CurrentRasterizerDensity.
   integer(c_int)     :: font_id                  !< FontId.
   real(c_float)      :: legacy_size              !< LegacySize.
   type(im_vector)    :: sources                  !< Sources.
endtype dear_font

type, bind(C) :: dear_config
   !< `ImFontConfig`.
   character(kind=c_char) :: name(40)                       !< Name.
   type(c_ptr)            :: font_data                      !< FontData.
   integer(c_int)         :: font_data_size                 !< FontDataSize.
   logical(c_bool)        :: owned, merge_mode, pixel_snap_h !< FontDataOwnedByAtlas, MergeMode, PixelSnapH.
   integer(c_int8_t)      :: oversample_h, oversample_v     !< OversampleH, OversampleV.
   integer(c_int16_t)     :: ellipsis_char                  !< EllipsisChar.
   real(c_float)          :: size_pixels                    !< SizePixels.
   type(c_ptr)            :: glyph_ranges, exclude_ranges   !< GlyphRanges, GlyphExcludeRanges.
   real(c_float)          :: glyph_offset(2)                !< GlyphOffset.
   real(c_float)          :: min_adv, max_adv, extra_adv    !< GlyphMin/Max/ExtraAdvanceX.
   integer(c_int)         :: font_no, loader_flags          !< FontNo, FontLoaderFlags.
   real(c_float)          :: multiply, density, extra_scale !< RasterizerMultiply, RasterizerDensity, ExtraSizeScale.
   integer(c_int)         :: flags                          !< Flags.
endtype dear_config

type, bind(C) :: dear_glyph
   !< `ImFontGlyph`.
   integer(c_int) :: bits                   !< Colored:1, Visible:1, SourceIdx:4, Codepoint:26.
   real(c_float)  :: adv, x0, y0, x1, y1    !< AdvanceX, X0, Y0, X1, Y1.
   real(c_float)  :: u0, v0, u1, v1         !< U0, V0, U1, V1.
   integer(c_int) :: pack_id                !< PackId.
endtype dear_glyph

type, bind(C) :: dear_texture
   !< `ImTextureData`'s first members.
   integer(c_int)     :: unique_id, status         !< UniqueID, Status.
   type(c_ptr)        :: backend_data, queue_data  !< BackendUserData, QueueUserData.
   integer(c_int64_t) :: tex_id                    !< TexID.
   integer(c_int)     :: format, width, height, bpp !< Format, Width, Height, BytesPerPixel.
   type(c_ptr)        :: pixels                    !< Pixels.
endtype dear_texture

type, bind(C) :: im_rect
   !< `ImRect`, by value.
   real(c_float) :: x0, y0, x1, y1 !< Min, max.
endtype im_rect

type, bind(C) :: dear_shared
   !< `ImDrawListSharedData`'s first members.
   real(c_float) :: uv_white(2)           !< TexUvWhitePixel.
   type(c_ptr)   :: uv_lines, uv_corners  !< TexUvLines, TexUvCorners.
endtype dear_shared

interface
   subroutine ImGuiIO_AddMousePosEvent(self, x, y) bind(C, name='ImGuiIO_AddMousePosEvent')
   !< ImGuiIO::AddMousePosEvent, imgui.h.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr),   value :: self !< C `ImGuiIO*`.
   real(c_float), value :: x    !< C `float`.
   real(c_float), value :: y    !< C `float`.
   endsubroutine ImGuiIO_AddMousePosEvent

   subroutine ImGuiIO_AddMouseButtonEvent(self, button, down) bind(C, name='ImGuiIO_AddMouseButtonEvent')
   !< ImGuiIO::AddMouseButtonEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self   !< C `ImGuiIO*`.
   integer(c_int),  value :: button !< C `int`.
   logical(c_bool), value :: down   !< C `bool`.
   endsubroutine ImGuiIO_AddMouseButtonEvent

   subroutine ImGuiIO_AddMouseWheelEvent(self, wheel_x, wheel_y) bind(C, name='ImGuiIO_AddMouseWheelEvent')
   !< ImGuiIO::AddMouseWheelEvent, imgui.h.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr),   value :: self    !< C `ImGuiIO*`.
   real(c_float), value :: wheel_x !< C `float`.
   real(c_float), value :: wheel_y !< C `float`.
   endsubroutine ImGuiIO_AddMouseWheelEvent

   subroutine ImGuiIO_AddKeyEvent(self, key, down) bind(C, name='ImGuiIO_AddKeyEvent')
   !< ImGuiIO::AddKeyEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self !< C `ImGuiIO*`.
   integer(c_int),  value :: key  !< C `ImGuiKey`.
   logical(c_bool), value :: down !< C `bool`.
   endsubroutine ImGuiIO_AddKeyEvent

   subroutine ImGuiIO_AddInputCharacter(self, c) bind(C, name='ImGuiIO_AddInputCharacter')
   !< ImGuiIO::AddInputCharacter, imgui.h.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self !< C `ImGuiIO*`.
   integer(c_int), value :: c    !< C `unsigned int`.
   endsubroutine ImGuiIO_AddInputCharacter

   function ImFont_GetFontBaked(self, size, density) result(res) bind(C, name='ImFont_GetFontBaked')
   !< `ImFont::GetFontBaked`.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr), value   :: self    !< Font.
   real(c_float), value :: size    !< Size.
   real(c_float), value :: density !< Density (-1: the font's).
   type(c_ptr)          :: res     !< `ImFontBaked*`.
   endfunction ImFont_GetFontBaked

   function ImFontBaked_FindGlyph(self, c) result(res) bind(C, name='ImFontBaked_FindGlyph')
   !< `ImFontBaked::FindGlyph`.
   import :: c_int16_t, c_ptr
   implicit none
   type(c_ptr), value        :: self !< Baked size.
   integer(c_int16_t), value :: c    !< Code point (`ImWchar`).
   type(c_ptr)               :: res  !< `ImFontGlyph*`.
   endfunction ImFontBaked_FindGlyph

   function ImFontBaked_IsGlyphLoaded(self, c) result(res) bind(C, name='ImFontBaked_IsGlyphLoaded')
   !< `ImFontBaked::IsGlyphLoaded`.
   import :: c_bool, c_int16_t, c_ptr
   implicit none
   type(c_ptr), value        :: self !< Baked size.
   integer(c_int16_t), value :: c    !< Code point (`ImWchar`).
   logical(c_bool)           :: res  !< Loaded.
   endfunction ImFontBaked_IsGlyphLoaded
endinterface

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 760_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 330_int32          !< Frames.
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: NW = 11_int32           !< Colour widgets.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: OI_MACOSX = 92_int32, OI_BLINK = 94_int32, OI_KEEP_ACTIVE = 95_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: NQ = 10_int32           !< Item queries compared.
integer(int32), parameter :: ANY_POPUP = ior(ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel) !< Any popup.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ01234567~89 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}@$^' !< The characters the UI uses, loaded before the frames.
character(len=*), parameter :: QNAME(NQ) = [character(len=20) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'deactivated-edit', 'edited', 'toggled-open', 'clicked', 'visible', &
                                            'focused'] !< The queries' names.
character(len=*), parameter :: LABELS(NW) = [character(len=12) :: 'Bar##p1', 'Wheel##p2', '##p3', 'Opt##p4', 'In##p5', &
                                             '##p6', 'Rot##p7', 'Stop##e1', 'Edit4##e2', 'Full##e3', 'Wrap##p11'] !< Labels.
integer(int32), parameter :: FLAGS(NW) = [ &
   ior(ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_AlphaBar), ImGuiColorEditFlags_PickerHueBar), &
   ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_PickerHueWheel), &
   ior(ior(ior(ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_AlphaBar), ImGuiColorEditFlags_NoSidePreview), &
       ImGuiColorEditFlags_PickerHueWheel), ImGuiColorEditFlags_Float), &
   ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoAlpha), &
   ImGuiColorEditFlags_AlphaBar, &
   ior(ior(ior(ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_InputHSV), ImGuiColorEditFlags_AlphaBar), &
       ImGuiColorEditFlags_PickerHueBar), ImGuiColorEditFlags_NoLabel), &
   ior(ior(ior(ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoAlpha), ImGuiColorEditFlags_PickerHueWheel), &
       ImGuiColorEditFlags_PickerNoRotate), ImGuiColorEditFlags_AlphaPreviewHalf), &
   ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_NoLabel), &
   ior(ImGuiColorEditFlags_NoInputs, ImGuiColorEditFlags_AlphaBar), &
   ImGuiColorEditFlags_AlphaBar, &
   ior(ior(ior(ior(ImGuiColorEditFlags_Float, ImGuiColorEditFlags_NoAlpha), ImGuiColorEditFlags_PickerHueBar), &
       ImGuiColorEditFlags_DisplayRGB), ImGuiColorEditFlags_DisplayHSV)] !< Widgets' flags.
real(c_float), parameter :: WIDTHS(NW) = [200.0_c_float, 170.0_c_float, 170.0_c_float, 170.0_c_float, 130.0_c_float, &
                                          170.0_c_float, 140.0_c_float, 0.0_c_float, 0.0_c_float, 260.0_c_float, &
                                          140.0_c_float] !< Widths.
logical, parameter :: ABAR(NW) = [.true., .false., .true., .false., .true., .true., .false., .false., .true., .false., &
                                  .false.] !< Alpha bars.
real(c_float), parameter :: COL0(4, NW) = reshape([ &
   0.8_c_float, 0.3_c_float, 0.2_c_float, 0.7_c_float, 0.2_c_float, 0.6_c_float, 0.9_c_float, 1.0_c_float, &
   0.5_c_float, 0.5_c_float, 0.1_c_float, 0.4_c_float, 0.1_c_float, 0.9_c_float, 0.4_c_float, 1.0_c_float, &
   0.6_c_float, 0.2_c_float, 0.8_c_float, 0.5_c_float, 0.3_c_float, 0.7_c_float, 0.8_c_float, 0.9_c_float, &
   0.9_c_float, 0.9_c_float, 0.2_c_float, 1.0_c_float, 0.25_c_float, 0.5_c_float, 0.75_c_float, 1.0_c_float, &
   0.9_c_float, 0.1_c_float, 0.5_c_float, 0.6_c_float, 0.3_c_float, 0.7_c_float, 0.3_c_float, 0.7_c_float, &
   0.0_c_float, 0.4_c_float, 0.0_c_float, 1.0_c_float], [4, 11]) !< Start.

type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
type(im_texture_ref)       :: tref              !< A user texture's reference (none here).
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
type(c_ptr)                :: io_ptr            !< Dear ImGui's IO.
integer(c_int8_t), pointer :: io_raw(:)         !< IO bytes.
type(c_ptr)                :: dfont             !< Dear ImGui's font.
integer(int32)             :: oi_cfg = -1_int32 !< ImGuiIO's ConfigColorEditFlags offset (found at the start).
logical                    :: armed = .false.   !< The hook compares this frame.
integer(int32)             :: nfail = 0_int32   !< Failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames compared.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
integer(int64)             :: nlists = 0_int64  !< Lists compared.
integer(int64)             :: ncmds = 0_int64   !< Commands compared.
integer(int64)             :: nvtx = 0_int64    !< Vertices compared.
integer(int64)             :: nidx = 0_int64    !< Indices compared.
integer(int64)             :: nglyphv = 0_int64 !< Vertices mapped through a glyph's rectangle.
integer(int64)             :: nuserv = 0_int64  !< Vertices of a user texture (none here).
integer(int64)             :: npix_bad = 0_int64 !< Pixels over the threshold, all frames.
integer(int64)             :: npix_diff = 0_int64 !< Pixels differing at all, all frames.
integer(int32)             :: nwant_text = 0_int32 !< Frames wanting text input.
integer(int32)             :: nhex_changed = 0_int32 !< Frames P5 changed while its hexadecimal field was active.
logical                    :: hex_changed = .false. !< P5 changed this frame.
integer(int32)             :: max_pix = 0_int32 !< Largest channel difference.
real(c_float)              :: max_tex = 0.0_c_float !< Largest texel difference.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's).
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were compared.
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true (both agreeing).
integer(int32)             :: npressed = 0_int32 !< Widgets returning true (both agreeing).
integer(int32)             :: nchanged(NW) = 0_int32 !< Frames each widget changed its colour (both agreeing).
integer(int32)             :: nopen_frames = 0_int32 !< Frames with a popup open (both agreeing).
integer(int32)             :: ncfg_changes = 0_int32 !< Frames the stored options changed (both agreeing).
integer(int32)             :: last_cfg = 0_int32 !< The stored options, last frame.
real(c_float)              :: geo(2, NW) = 0.0_c_float !< Each widget's top-left (B's), from its item rect.
logical                    :: p11_black = .false. !< P11 black during or after its green's drag (the hue wrap not cancelled).
! the program's variables (Dear ImGui's: `_g`, B's: `_b`)
real(c_float), target      :: col_g(4, NW)      !< Dear ImGui's colours.
real(c_float)              :: col_b(4, NW)      !< B's colours.
real(c_float), target      :: ref_g(4) = [0.6_c_float, 0.4_c_float, 0.5_c_float, 0.25_c_float] !< Dear ImGui's reference.
real(c_float)              :: ref_b(4) = [0.6_c_float, 0.4_c_float, 0.5_c_float, 0.25_c_float] !< B's reference.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s   !< Frame, status.
   logical        :: ok     !< Passed.
   logical        :: wrapped !< P11's hue wrap cancelled.

   col_g = COL0
   col_b = COL0
   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_color: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call setup()
   call find_cfg_offset()
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => b_texture_of
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_test_ui_color: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT))
      if (ctx%want_text_input .neqv. rd_bool(io_raw, OI_WANT_TEXT)) call fail('frame ' // itoa(f) // ': io.WantTextInput')
      if (ctx%want_text_input) nwant_text = nwant_text + 1_int32
      frame_now = f
      call script(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => b_texture_of
   armed = .true.
   if (.not. app%next_frame()) error stop 'figure_test_ui_color: next_frame returned false headless'
   armed = .false.
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_color: frames compared ', nframes, &
      ', lists ', nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_color: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_color: frames wanting text ', nwant_text, &
      ', P5 changed by its hexadecimal field ', nhex_changed
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_color: items queried ', nitems, ', pressed ', npressed, &
      ', frames with a popup open ', nopen_frames, ', stored options changed ', ncfg_changes
   do s = 1_int32, NQ
      write(output_unit, '(3A,I0)') 'figure_test_ui_color: query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   write(output_unit, '(A,11(1X,I0))') 'figure_test_ui_color: frames changed per widget', nchanged
   do s = 1_int32, NW
      write(output_unit, '(3A,4(1X,Z8.8))') 'figure_test_ui_color: final ', trim(LABELS(s)), ':', &
         transfer(col_b(:, s), [0_int32, 0_int32, 0_int32, 0_int32])
   enddo
   ! the hue wrap: P11's green (its only component) dragged past 0 never made it black (the hue kept, the value halved)
   wrapped = .not. p11_black .and. transfer(col_b(1, 11), 0_int32) == 0_int32 .and. &
             transfer(col_b(3, 11), 0_int32) == 0_int32 .and. col_b(2, 11) > 0.0_c_float
   write(output_unit, '(A,L1)') 'figure_test_ui_color: the hue wrap cancelled (P11 not black) ', wrapped
   ok = nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. &
        nwant_text >= 40_int32 .and. nhex_changed >= 10_int32 .and. all(nchanged /= 0_int32) .and. nopen_frames > 20_int32 .and. &
        ncfg_changes >= 2_int32 .and. wrapped
   write(output_unit, '(A,I0)') 'figure_test_ui_color: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine find_cfg_offset()
   !< ImGuiIO's `ConfigColorEditFlags` found by its value (`DefaultOptions_`, B's too), the only such int at an aligned
   !< offset.
   integer(int32) :: k, v, n !< Offset, value, matches.

   n = 0_int32
   do k = 0_int32, IO_SIZE - 4_int32, 4_int32
      v = transfer(io_raw(k + 1:k + 4), v)
      if (v == ImGuiColorEditFlags_DefaultOptions_) then
         oi_cfg = k
         n = n + 1_int32
      endif
   enddo
   if (n /= 1_int32) call fail('ConfigColorEditFlags not found once in ImGuiIO: ' // itoa(n))
   if (ctx%config_color_edit_flags /= ImGuiColorEditFlags_DefaultOptions_) call fail('B''s stored options differ at start')
   last_cfg = ctx%config_color_edit_flags
   endsubroutine find_cfg_offset

   function b_texture_of(tex_data, tex_id, t) result(found)
   !< B's frame's textures: its atlas, or the user texture as Dear ImGui's frame finds it.
   type(c_ptr),          intent(in)  :: tex_data !< The atlas' address, or null.
   integer(c_long_long), intent(in)  :: tex_id   !< A user texture's id.
   type(render_texture), intent(out) :: t        !< Its pixels.
   logical                           :: found    !< It has pixels.

   if (tex_id /= 0_c_long_long .and. associated(dframe%texture_of)) then
      found = dframe%texture_of(c_null_ptr, tex_id, t)
   else
      found = ui_texture_of(tex_data, tex_id, t)
   endif
   endfunction b_texture_of

   ! setup

   subroutine setup()
   !< B's context as Dear ImGui's: style (checked), fonts (Dear ImGui's current font's sources), display, configuration,
   !< time, frame; the characters the UI uses loaded in both atlases.
   type(dear_font),   pointer :: fp       !< Dear ImGui's font.
   type(dear_config), pointer :: cp       !< A source.
   type(c_ptr),       pointer :: sl(:)    !< Sources.
   integer(c_int8_t), pointer :: bytes(:) !< A source's bytes.
   real(c_float),     pointer :: col(:)   !< A colour.
   type(font_config)          :: cfg      !< Configuration.
   type(dear_glyph),  pointer :: gp       !< A glyph (looked up to load it).
   type(im_vec2)              :: v        !< Size.
   real(c_float)              :: ts(2)    !< Size.
   integer(int32)             :: j, g, bf, k, bk !< Counters, font, bake.

   call style_default_theme(ctx%style, 1.0_c_float)
   do k = 0_int32, int(ImGuiCol_COUNT, int32) - 1_int32
      call c_f_pointer(igGetStyleColorVec4(int(k, c_int)), col, [4])
      if (any(col /= ctx%style%colors(:, k))) call fail('style colour differs: ' // itoa(k))
   enddo
   ctx%display_size = [rd_f32(io_raw, OI_DISPLAY), rd_f32(io_raw, OI_DISPLAY + 4_int32)]
   ctx%config_windows_resize_from_edges = rd_bool(io_raw, OI_RESIZE_EDGES)
   ctx%config_windows_move_from_title_bar_only = rd_bool(io_raw, OI_MOVE_TITLE)
   ctx%config_scrollbar_scroll_by_page = rd_bool(io_raw, OI_BY_PAGE)
   ctx%config_input_text_cursor_blink = rd_bool(io_raw, OI_BLINK)
   ctx%config_input_text_enter_keep_active = rd_bool(io_raw, OI_KEEP_ACTIVE)
   ctx%io%config_mac_osx_behaviors = rd_bool(io_raw, OI_MACOSX)
   ! fonts
   dfont = igGetFont()
   call c_f_pointer(dfont, fp)
   call c_f_pointer(fp%sources%data, sl, [fp%sources%size])
   call atlas_init(ctx%atlas)
   bf = 0_int32
   do j = 1_int32, int(fp%sources%size, int32)
      call c_f_pointer(sl(j), cp)
      call c_f_pointer(cp%font_data, bytes, [cp%font_data_size])
      cfg = font_config()
      cfg%name = cname(cp%name)
      cfg%merge_mode = logical(cp%merge_mode)
      cfg%pixel_snap_h = logical(cp%pixel_snap_h)
      cfg%oversample_h = int(cp%oversample_h, int32)
      cfg%oversample_v = int(cp%oversample_v, int32)
      cfg%ellipsis_char = iand(int(cp%ellipsis_char, int32), 65535_int32)
      cfg%size_pixels = cp%size_pixels
      cfg%glyph_offset = cp%glyph_offset
      cfg%glyph_min_advance_x = cp%min_adv
      cfg%glyph_max_advance_x = cp%max_adv
      cfg%glyph_extra_advance_x = cp%extra_adv
      cfg%font_no = int(cp%font_no, int32)
      cfg%rasterizer_multiply = cp%multiply
      cfg%rasterizer_density = cp%density
      cfg%extra_size_scale = cp%extra_scale
      cfg%flags = int(cp%flags, int32)
      if (cfg%merge_mode) cfg%dst_font = bf
      g = atlas_add_font(ctx%atlas, bytes, 0.0_c_float, cfg)
      if (j == 1_int32) bf = g
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_color: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_color: font size ', ctx%font_size
   ! the glyphs, then the ellipsis, loaded on both sides
   v = igCalcTextSize(GLYPHS // c_null_char, c_null_ptr, .false._c_bool, -1.0_c_float)
   ts = ui_calc_text_size(ctx, GLYPHS)
   if (v%x /= ts(1) .or. v%y /= ts(2)) call fail('the glyphs'' text size differs')
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   call c_f_pointer(ImFontBaked_FindGlyph(ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float), &
                                          wchar(ctx%atlas%font(bf)%ellipsis_char)), gp)
   endsubroutine setup

   ! the hook: Dear ImGui's frame against B's

   subroutine hook(width, height, clear) bind(C)
   !< After Dear ImGui's Render: its draw data against B's frame, the lists then the pictures.
   integer(c_int), value      :: width    !< Picture's width [pixels].
   integer(c_int), value      :: height   !< Picture's height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.

   if (.not. armed) return
   nframes = nframes + 1_int32
   call render_frame_from_imgui(dframe)
   call make_pairs()
   call compare_lists()
   call compare_pictures(int(width, int32), int(height, int32), clear)
   endsubroutine hook

   subroutine compare_lists()
   !< The two frames' lists: count, commands, indices, vertices.
   integer(int32)       :: l, c, j, p, q, k    !< List, command, vertex, pairs, index.
   real(c_float)        :: dt(2), bt(2), e     !< Texels, difference.
   character(len=64)    :: who                 !< The list's window.

   if (dframe%nlists /= bframe%nlists) then
      call fail('frame ' // itoa(nframes) // ': lists (Dear, B) ' // itoa(dframe%nlists) // ' ' // itoa(bframe%nlists))
      do l = 1_int32, bframe%nlists
         write(output_unit, '(2A)') '   B list: ', trim(owner_name(owners(l)))
      enddo
      return
   endif
   do l = 1_int32, dframe%nlists
      nlists = nlists + 1_int32
      who = 'frame ' // itoa(nframes) // ' ' // owner_name(owners(l))
      associate(a => dframe%lists(l), b => bframe%lists(l))
      if (a%ncmd /= b%ncmd .or. size(a%vtx) /= size(b%vtx) .or. size(a%idx) /= size(b%idx)) then
         call fail(trim(who) // ': commands, vertices, indices (Dear, B) ' // itoa(a%ncmd) // ' ' // itoa(b%ncmd) // ' ' // &
                   itoa(size(a%vtx, kind=int32)) // ' ' // itoa(size(b%vtx, kind=int32)) // ' ' // &
                   itoa(size(a%idx, kind=int32)) // ' ' // itoa(size(b%idx, kind=int32)))
         call dump_cmds(a, b)
         cycle
      endif
      do c = 1_int32, a%ncmd
         ncmds = ncmds + 1_int32
         if (any(a%clip(:, c) /= b%clip(:, c)) .or. a%vtx_offset(c) /= b%vtx_offset(c) .or. &
             a%idx_offset(c) /= b%idx_offset(c) .or. a%count(c) /= b%count(c)) then
            call fail(trim(who) // ': command ' // itoa(c))
            call dump_cmds(a, b)
            exit
         endif
         if (c_associated(a%tex_data(c))) then
            if (.not. c_associated(b%tex_data(c), ctx%atlas_ref)) call fail(trim(who) // ': the texture of command ' // &
                                                                            itoa(c))
         else
            call fail(trim(who) // ': a user texture in command ' // itoa(c))
         endif
      enddo
      do k = 1_int32, size(b%idx, kind=int32)
         nidx = nidx + 1_int64
         if (a%idx(k) /= b%idx(k)) then
            call fail(trim(who) // ': index ' // itoa(k))
            exit
         endif
      enddo
      do j = 1_int32, size(b%vtx, kind=int32)
         nvtx = nvtx + 1_int64
         if (a%vtx(j)%x /= b%vtx(j)%x .or. a%vtx(j)%y /= b%vtx(j)%y .or. a%vtx(j)%col /= b%vtx(j)%col) then
            call fail(trim(who) // ': vertex ' // itoa(j) // ' ' // ftoa(a%vtx(j)%x) // ' ' // ftoa(a%vtx(j)%y) // ' ' // &
                      ftoa(b%vtx(j)%x) // ' ' // ftoa(b%vtx(j)%y) // ' col ' // itoa(a%vtx(j)%col) // ' ' // &
                      itoa(b%vtx(j)%col))
            exit
         endif
         dt = [a%vtx(j)%u * dtw, a%vtx(j)%v * dth]
         bt = [b%vtx(j)%u * real(ctx%atlas%tex_w, c_float), b%vtx(j)%v * real(ctx%atlas%tex_h, c_float)]
         q = 0_int32
         do p = 1_int32, npairs
            if (bt(1) >= pb(1, p) - TOL .and. bt(1) <= pb(3, p) + TOL .and. bt(2) >= pb(2, p) - TOL .and. &
                bt(2) <= pb(4, p) + TOL) then
               q = p
               exit
            endif
         enddo
         if (q == 0_int32) then
            call fail(trim(who) // ': vertex ' // itoa(j) // ': B''s texture coordinates in no rectangle')
            exit
         endif
         if (pk(q) /= 0_int32) nglyphv = nglyphv + 1_int64
         e = max(abs((dt(1) - pd(1, q)) - (bt(1) - pb(1, q))), abs((dt(2) - pd(2, q)) - (bt(2) - pb(2, q))))
         max_tex = max(max_tex, e)
         if (e > TOL) then
            call fail(trim(who) // ': vertex ' // itoa(j) // ': texture coordinates differ by ' // ftoa(e) // &
                      ' texels (code point ' // itoa(pk(q)) // ')')
            exit
         endif
      enddo
      endassociate
   enddo
   endsubroutine compare_lists

   subroutine compare_pictures(width, height, clear)
   !< Both frames drawn by the CPU renderer; the pixels compared.
   integer(int32), intent(in) :: width    !< Width [pixels].
   integer(int32), intent(in) :: height   !< Height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.
   integer(int8), allocatable, target :: rd(:), rb(:) !< Pictures.
   integer(int32)             :: k, d, m, nbad, st, x, y !< Counter, difference, largest, pixels over, status, pixel.
   character(len=256)         :: dir                  !< Dump directory.
   character(len=:), allocatable :: path              !< Picture path.
   integer(int32)             :: dl                   !< Its length.

   allocate(rd(3 * width * height), rb(3 * width * height))
   call cpu%render(dframe, width, height, clear, rd)
   call cpu%render(bframe, width, height, clear, rb)
   nbad = 0_int32
   do k = 1_int32, width * height
      x = mod(k - 1_int32, width)
      y = (k - 1_int32) / width
      m = 0_int32
      d = abs(iand(int(rd(3 * k - 2), int32), 255_int32) - iand(int(rb(3 * k - 2), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k - 1), int32), 255_int32) - iand(int(rb(3 * k - 1), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k), int32), 255_int32) - iand(int(rb(3 * k), int32), 255_int32))
      m = max(m, d)
      if (m > 0_int32) npix_diff = npix_diff + 1_int64
      if (m > PIX_THRESHOLD) then
         nbad = nbad + 1_int32
         if (nbad <= 4_int32 .and. nprint < 40_int32) write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') &
            'figure_test_ui_color: frame ', nframes, ' pixel ', x, ' ', y, ' differs by ', m
      endif
      max_pix = max(max_pix, m)
   enddo
   npix_bad = npix_bad + int(nbad, int64)
   if (nbad > 0_int32) call fail('frame ' // itoa(nframes) // ': pixels over the threshold ' // itoa(nbad))
   call get_environment_variable('FIGURE_TEST_UI_COLOR_DUMP', dir, dl)
   if (dl > 0_int32 .and. (nbad > 0_int32 .or. mod(nframes, 10_int32) == 1_int32)) then
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_dear.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rd), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_b.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rb), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
   endif
   endsubroutine compare_pictures

   subroutine make_pairs()
   !< The texture rectangles of both atlases, paired: the white pixels and cursors, the lines', the corners', each
   !< glyph of B's bake at the font size with Dear ImGui's same glyph (if loaded: none is loaded here).
   type(dear_font),    pointer :: fp      !< Dear ImGui's font.
   type(dear_atlas),   pointer :: ap      !< Its atlas.
   type(dear_texture), pointer :: tp      !< Its texture.
   type(dear_shared),  pointer :: sp      !< Its shared data.
   type(dear_glyph),   pointer :: gp      !< A glyph.
   real(c_float),      pointer :: ld(:,:), cd(:,:) !< Lines' and corners' coordinates.
   type(c_ptr)                 :: baked   !< Dear ImGui's bake.
   integer(int32)              :: bx, by, bw, bh, bk, g, c !< B's rectangle, bake, glyph, code point.
   real(c_float)               :: btw, bth !< B's texture size.
   logical                     :: found   !< Found.

   call c_f_pointer(dfont, fp)
   call c_f_pointer(fp%owner_atlas, ap)
   call c_f_pointer(ap%tex_data, tp)
   call c_f_pointer(igGetDrawListSharedData(), sp)
   call c_f_pointer(sp%uv_lines, ld, [4, 46])
   call c_f_pointer(sp%uv_corners, cd, [4, 64])
   dtw = real(tp%width, c_float)
   dth = real(tp%height, c_float)
   btw = real(ctx%atlas%tex_w, c_float)
   bth = real(ctx%atlas%tex_h, c_float)
   npairs = 0_int32
   call atlas_rect(ctx%atlas, ctx%atlas%pack_cursors, bx, by, bw, bh, found)
   call add_pair(real(nint(sp%uv_white(1) * dtw - 0.5_c_float), c_float), real(nint(sp%uv_white(2) * dth - 0.5_c_float), &
                 c_float), real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float), 0_int32)
   call atlas_rect(ctx%atlas, ctx%atlas%pack_lines, bx, by, bw, bh, found)
   call add_pair(real(nint(ld(1, 1) * dtw + 0.5_c_float) - 17_int32, c_float), real(nint(ld(3, 1) * dth - 0.5_c_float), &
                 c_float), real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float), 0_int32)
   call atlas_rect(ctx%atlas, ctx%atlas%pack_corners, bx, by, bw, bh, found)
   call add_pair(real(nint(cd(1, 1) * dtw) - 1_int32, c_float), real(nint(cd(2, 1) * dth) - 1_int32, c_float), &
                 real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float), 0_int32)
   bk = atlas_baked(ctx%atlas, ctx%font, ctx%font_size)
   baked = ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float)
   associate(bb => ctx%atlas%baked(bk))
   do g = 1_int32, bb%nglyph
      if (.not. bb%g_visible(g)) cycle
      c = bb%g_cp(g)
      if (.not. logical(ImFontBaked_IsGlyphLoaded(baked, wchar(c)))) cycle
      call c_f_pointer(ImFontBaked_FindGlyph(baked, wchar(c)), gp)
      if (npairs >= MAXPAIR) exit
      npairs = npairs + 1_int32
      pd(:, npairs) = [gp%u0 * dtw, gp%v0 * dth, gp%u1 * dtw, gp%v1 * dth]
      pb(:, npairs) = [bb%g_uv(1, g) * btw, bb%g_uv(2, g) * bth, bb%g_uv(3, g) * btw, bb%g_uv(4, g) * bth]
      pk(npairs) = c
   enddo
   endassociate
   endsubroutine make_pairs

   subroutine add_pair(dx, dy, bx, by, bw, bh, k)
   !< A pair of rectangles of the same size [texels].
   real(c_float),  intent(in) :: dx, dy !< Dear ImGui's upper-left corner.
   real(c_float),  intent(in) :: bx, by !< B's.
   real(c_float),  intent(in) :: bw, bh !< Size.
   integer(int32), intent(in) :: k      !< Kind.

   npairs = npairs + 1_int32
   pd(:, npairs) = [dx, dy, dx + bw, dy + bh]
   pb(:, npairs) = [bx, by, bx + bw, by + bh]
   pk(npairs) = k
   endsubroutine add_pair

   subroutine dump_cmds(a, b)
   !< Both lists' commands printed (the first failures only).
   use figure_render, only : render_list
   type(render_list), intent(in) :: a, b !< Dear ImGui's, B's.
   integer(int32)                :: c    !< Command.

   if (nprint > 12_int32) return
   do c = 1_int32, max(a%ncmd, b%ncmd)
      if (c <= a%ncmd) write(output_unit, '(A,I3,4F9.2,3(1X,I0))') '   Dear', c, a%clip(:, c), a%vtx_offset(c), &
         a%idx_offset(c), a%count(c)
      if (c <= b%ncmd) write(output_unit, '(A,I3,4F9.2,3(1X,I0))') '   B   ', c, b%clip(:, c), b%vtx_offset(c), &
         b%idx_offset(c), b%count(c)
   enddo
   endsubroutine dump_cmds

   function owner_name(w) result(s)
   !< A list's owner.
   integer(int32), intent(in)    :: w !< Window (0: background, -1: foreground).
   character(len=64)             :: s !< Name.

   if (w == 0_int32) then
      s = 'background'
   elseif (w < 0_int32) then
      s = 'foreground'
   else
      s = ctx%windows(w)%name
   endif
   endfunction owner_name

   ! events

   subroutine e_key(key, down)
   !< A key event to both.
   integer(int32), intent(in) :: key  !< Key (`ImGuiKey_*`, `ImGuiMod_*`).
   logical,        intent(in) :: down !< Pressed.

   call ImGuiIO_AddKeyEvent(io_ptr, int(key, c_int), logical(down, c_bool))
   call io_add_key(ctx%io, key, down)
   endsubroutine e_key

   subroutine e_char(c)
   !< A character typed, to both.
   character(len=1), intent(in) :: c !< Character (ASCII).

   call ImGuiIO_AddInputCharacter(io_ptr, int(iachar(c), c_int))
   call io_add_char(ctx%io, int(iachar(c), int32))
   endsubroutine e_char

   subroutine e_btn(button, down)
   !< A button event (0 left, 1 right) to both.
   integer(int32), intent(in) :: button !< Button.
   logical,        intent(in) :: down   !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, int(button, c_int), logical(down, c_bool))
   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine e_btn

   pure function sq() result(s)
   !< The frame height (a swatch's, a bar's width).
   real(c_float) :: s !< Height [pixels].

   s = ctx%font_size + 2.0_c_float * ctx%style%frame_padding(2)
   endfunction sq

   pure function svs(k) result(s)
   !< A picker's saturation-value side (as `ColorPicker4`), the edits' popup pickers 12 frame heights wide.
   integer(int32), intent(in) :: k !< Widget.
   real(c_float)              :: s !< Side [pixels].
   real(c_float)              :: wd !< Width.

   wd = WIDTHS(k)
   if (k == 8_int32 .or. k == 9_int32) wd = sq() * 12.0_c_float
   s = max(sq(), wd - merge(2.0_c_float, 1.0_c_float, ABAR(k)) * (sq() + ctx%style%item_inner_spacing(1)))
   endfunction svs

   subroutine popup_origin(k)
   !< The top popup's picker origin for an edit's popup (its window's contents start, its label's line and the spacing
   !< below).
   integer(int32), intent(in) :: k  !< Widget (8, 9).
   integer(int32)             :: pw !< Popup window.

   if (ctx%n_open_popups < 1_int32) then
      call fail('frame ' // itoa(frame_now) // ': the script aims at a popup not open')
      return
   endif
   pw = ctx%open_popups(ctx%n_open_popups)%window
   if (pw < 1_int32) return
   geo(1, k) = ctx%windows(pw)%cursor_start_pos(1)
   geo(2, k) = ctx%windows(pw)%cursor_start_pos(2) + ctx%font_size + 2.0_c_float * ctx%style%item_spacing(2)
   endsubroutine popup_origin

   function popup_start() result(p)
   !< The top popup window's contents start.
   real(c_float)  :: p(2) !< Start [pixels].
   integer(int32) :: pw   !< Popup window.

   p = 0.0_c_float
   if (ctx%n_open_popups < 1_int32) then
      call fail('frame ' // itoa(frame_now) // ': the script aims at a popup not open')
      return
   endif
   pw = ctx%open_popups(ctx%n_open_popups)%window
   if (pw > 0_int32) p = ctx%windows(pw)%cursor_start_pos
   endfunction popup_start

   subroutine at_sv(k, fx, fy)
   !< The mouse at fractions of a picker's saturation-value square.
   integer(int32), intent(in) :: k      !< Widget.
   real(c_float),  intent(in) :: fx, fy !< Fractions.

   call e_pos(geo(1, k) + svs(k) * fx, geo(2, k) + svs(k) * fy)
   endsubroutine at_sv

   subroutine at_hue(k, fy)
   !< The mouse on a picker's hue bar.
   integer(int32), intent(in) :: k  !< Widget.
   real(c_float),  intent(in) :: fy !< Fraction of its height.

   call e_pos(geo(1, k) + svs(k) + ctx%style%item_inner_spacing(1) + sq() * 0.5_c_float, geo(2, k) + svs(k) * fy)
   endsubroutine at_hue

   subroutine at_alpha(k, fy)
   !< The mouse on a picker's alpha bar.
   integer(int32), intent(in) :: k  !< Widget.
   real(c_float),  intent(in) :: fy !< Fraction of its height.

   call e_pos(geo(1, k) + svs(k) + 2.0_c_float * ctx%style%item_inner_spacing(1) + sq() * 1.5_c_float, &
              geo(2, k) + svs(k) * fy)
   endsubroutine at_alpha

   subroutine at_wheel(k, deg, dx, dy)
   !< The mouse on a picker's hue wheel (an angle, in the middle of the ring) or off its centre.
   integer(int32), intent(in)           :: k      !< Widget.
   real(c_float),  intent(in)           :: deg    !< Angle [degrees] (ignored with dx, dy).
   real(c_float),  intent(in), optional :: dx, dy !< Offset from the centre instead [pixels].
   real(c_float)                        :: cx, cy, r !< Centre, ring's middle radius.

   cx = geo(1, k) + (svs(k) + sq()) * 0.5_c_float
   cy = geo(2, k) + svs(k) * 0.5_c_float
   r = svs(k) * 0.46_c_float
   if (present(dx)) then
      call e_pos(cx + dx, cy + dy)
   else
      call e_pos(cx + r * cos(deg * 0.017453292_c_float), cy + r * sin(deg * 0.017453292_c_float))
   endif
   endsubroutine at_wheel

   subroutine at_row(k, row, n, dx)
   !< The mouse on a component's drag of an input row (the middle of its frame, moved by `dx`): a picker's row below its
   !< saturation-value square (0 the first, RGB, 1 the second, HSV), or E3's row (`k` 10, `row` 0).
   integer(int32), intent(in) :: k   !< Widget (a picker, or 10).
   integer(int32), intent(in) :: row !< Row.
   integer(int32), intent(in) :: n   !< Component, 1-based.
   real(c_float),  intent(in) :: dx  !< Offset [pixels].
   real(c_float)              :: rw, wi, x0, x1, y !< The row's width, the drags' widths, the drag's ends, the ordinate.
   integer(int32)             :: c   !< Components.

   c = merge(3_int32, 4_int32, iand(FLAGS(k), ImGuiColorEditFlags_NoAlpha) /= 0_int32)
   if (k == 10_int32) then
      rw = WIDTHS(k) - sq() - ctx%style%item_inner_spacing(1)
      y = geo(2, k) + 0.5_c_float * sq()
   else
      rw = WIDTHS(k)
      y = geo(2, k) + svs(k) + ctx%style%item_spacing(2) + real(row, c_float) * (sq() + ctx%style%item_spacing(2)) + &
          0.5_c_float * sq()
   endif
   wi = rw - ctx%style%item_inner_spacing(1) * real(c - 1_int32, c_float)
   x0 = geo(1, k) + aint(wi * real(n - 1_int32, c_float) / real(c, c_float)) + &
        real(n - 1_int32, c_float) * ctx%style%item_inner_spacing(1)
   x1 = geo(1, k) + aint(wi * real(n, c_float) / real(c, c_float)) + real(n - 1_int32, c_float) * ctx%style%item_inner_spacing(1)
   call e_pos(0.5_c_float * (x0 + x1) + dx, y)
   endsubroutine at_row

   subroutine e_pos(x, y)
   !< A mouse move to both.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call ImGuiIO_AddMousePosEvent(io_ptr, x, y)
   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.
   real(c_float)              :: p(2), x, y !< A popup's start, a point.

   select case (f)
   ! P1: the square (out of it: clamped), the hue bar, the alpha bar
   case (4)
      call at_sv(1_int32, 0.3_c_float, 0.3_c_float)
   case (6)
      call at_sv(1_int32, 0.6_c_float, 0.5_c_float)
   case (7)
      call at_sv(1_int32, 1.3_c_float, -0.2_c_float)
   case (8)
      call at_sv(1_int32, 0.9_c_float, 0.95_c_float)
   case (11)
      call at_hue(1_int32, 0.2_c_float)
   case (13)
      call at_hue(1_int32, 0.7_c_float)
   case (14)
      call at_hue(1_int32, 1.5_c_float)
   case (15)
      call at_hue(1_int32, 0.4_c_float)
   case (18)
      call at_alpha(1_int32, 0.5_c_float)
   case (20)
      call at_alpha(1_int32, 0.1_c_float)
   case (21)
      call at_alpha(1_int32, -0.3_c_float)
   ! P2 (ColorPicker3): the wheel, then the triangle (out of it: its closest point)
   case (24)
      call at_wheel(2_int32, 30.0_c_float)
   case (26)
      call at_wheel(2_int32, 120.0_c_float)
   case (27)
      call at_wheel(2_int32, 250.0_c_float)
   case (28)
      call at_wheel(2_int32, 340.0_c_float)
   case (31)
      call at_wheel(2_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (33)
      call at_wheel(2_int32, 0.0_c_float, 10.0_c_float, 5.0_c_float)
   case (34)
      call at_wheel(2_int32, 0.0_c_float, 0.0_c_float, -svs(2_int32) * 0.38_c_float)
   case (35)
      call at_wheel(2_int32, 0.0_c_float, -svs(2_int32) * 0.9_c_float, 7.0_c_float)
   ! P3: its wheel, its alpha bar, its triangle
   case (38)
      call at_wheel(3_int32, 200.0_c_float)
   case (40)
      call at_wheel(3_int32, 210.0_c_float)
   case (43)
      call at_alpha(3_int32, 0.3_c_float)
   case (45)
      call at_alpha(3_int32, 0.8_c_float)
   case (48)
      call at_wheel(3_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (50)
      call at_wheel(3_int32, 0.0_c_float, 5.0_c_float, -8.0_c_float)
   ! P6 (InputHSV): the square through grey and black, the hue bar to 1, the original swatch
   case (53)
      call at_sv(6_int32, 0.2_c_float, 0.8_c_float)
   case (55)
      call at_sv(6_int32, 0.0_c_float, 0.0_c_float)
   case (56)
      call at_sv(6_int32, 0.5_c_float, 1.0_c_float)
   case (59)
      call at_hue(6_int32, 0.9_c_float)
   case (61)
      call at_hue(6_int32, 1.0_c_float)
   case (64)
      x = geo(1, 6) + svs(6_int32) + 3.0_c_float * ctx%style%item_inner_spacing(1) + 2.0_c_float * sq()
      y = geo(2, 6) + 2.0_c_float * (ctx%font_size + ctx%style%item_spacing(2)) + 2.0_c_float * sq() + &
          ctx%style%item_spacing(2)
      call e_pos(x + 1.5_c_float * sq(), y + sq())
   case (67)
      call at_sv(6_int32, 0.5_c_float, 0.5_c_float)
   ! P7 (not rotated): its wheel, its triangle
   case (69)
      call at_wheel(7_int32, 45.0_c_float)
   case (71)
      call at_wheel(7_int32, 135.0_c_float)
   case (74)
      call at_wheel(7_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (76)
      call at_wheel(7_int32, 0.0_c_float, 3.0_c_float, 3.0_c_float)
   ! P4: the options popup by a right click, its second form (the wheel) picked and stored, the wheel dragged
   case (80)
      call at_sv(4_int32, 0.5_c_float, 0.5_c_float)
   case (86)
      p = popup_start()
      call e_pos(p(1) + 40.0_c_float, p(2) + ctx%font_size * 8.0_c_float - sq() + 2.0_c_float * ctx%style%item_spacing(2) + &
                 40.0_c_float)
   case (90)
      call at_wheel(4_int32, 60.0_c_float)
   case (92)
      call at_wheel(4_int32, 200.0_c_float)
   ! E1: its swatch opens the picker popup (a wheel now), the wheel and the triangle dragged, a click outside closes it
   case (95)
      call e_pos(geo(1, 8) + 0.5_c_float * sq(), geo(2, 8) + 0.5_c_float * sq())
   case (100)
      call popup_origin(8_int32)
      call at_wheel(8_int32, 90.0_c_float)
   case (102)
      call at_wheel(8_int32, 180.0_c_float)
   case (105)
      call at_wheel(8_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (107)
      call at_wheel(8_int32, 0.0_c_float, 5.0_c_float, 5.0_c_float)
   case (110, 125, 160)
      call e_pos(600.0_c_float, 700.0_c_float) ! the void
   ! E2: its swatch opens the picker popup, its alpha bar dragged, a click outside closes it
   case (115)
      call e_pos(geo(1, 9) + 0.5_c_float * sq(), geo(2, 9) + 0.5_c_float * sq())
   case (120)
      call popup_origin(9_int32)
      call at_alpha(9_int32, 0.3_c_float)
   case (122)
      call at_alpha(9_int32, 0.7_c_float)
   ! P5 (its three input rows; a wheel since the options popup stored it): the wheel, the triangle
   case (130)
      call at_wheel(5_int32, 30.0_c_float)
   case (132)
      call at_wheel(5_int32, 100.0_c_float)
   case (135)
      call at_wheel(5_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (137)
      call at_wheel(5_int32, 0.0_c_float, 4.0_c_float, -4.0_c_float)
   ! E3: its swatch's options popup by a right click, HSV picked, `Copy as..` and an item of its popup
   case (140)
      call e_pos(geo(1, 10) + WIDTHS(10) - 0.5_c_float * sq(), geo(2, 10) + 0.5_c_float * sq())
   case (145)
      p = popup_start()
      call e_pos(p(1) + 0.5_c_float * sq(), p(2) + sq() + ctx%style%item_spacing(2) + 0.5_c_float * sq())
   case (150)
      p = popup_start()
      call e_pos(p(1) + 30.0_c_float, p(2) + 5.0_c_float * (sq() + ctx%style%item_spacing(2)) + &
                 2.0_c_float * ctx%style%item_spacing(2) + 0.5_c_float * sq())
   case (155)
      p = popup_start()
      call e_pos(p(1) + 20.0_c_float, p(2) + 0.5_c_float * ctx%font_size)
   ! P1 again: to black and back (the saved hue), to grey and back (the saved saturation)
   case (170)
      call at_sv(1_int32, 0.5_c_float, 0.5_c_float)
   case (172)
      call at_sv(1_int32, 0.5_c_float, 1.2_c_float)
   case (173)
      call at_sv(1_int32, 0.5_c_float, 0.3_c_float)
   case (176)
      call at_sv(1_int32, 0.6_c_float, 0.5_c_float)
   case (178)
      call at_sv(1_int32, -0.5_c_float, 0.5_c_float)
   case (179)
      call at_sv(1_int32, 0.6_c_float, 0.4_c_float)
   case (182)
      call e_pos(600.0_c_float, 700.0_c_float)
   ! the input rows' drags: P11's HSV row (`Float`), its value; its RGB row (`Float`), green dragged past 0 to black (the
   ! hue wrap cancelled); P5's RGB row (`Uint8`, the markers), green; its HSV row, the hue; E3's HSV row (`Uint8`, the
   ! letters), the saturation; a right click on P5's red (the row's options popup), closed by a click outside
   case (185)
      call at_row(11_int32, 1_int32, 3_int32, 0.0_c_float)
   case (187)
      call at_row(11_int32, 1_int32, 3_int32, 12.0_c_float)
   case (188)
      call at_row(11_int32, 1_int32, 3_int32, 24.0_c_float)
   case (192)
      call at_row(11_int32, 0_int32, 2_int32, 0.0_c_float)
   case (194)
      call at_row(11_int32, 0_int32, 2_int32, -40.0_c_float)
   case (195)
      call at_row(11_int32, 0_int32, 2_int32, -90.0_c_float)
   case (196)
      call at_row(11_int32, 0_int32, 2_int32, -160.0_c_float)
   case (200)
      call at_row(5_int32, 0_int32, 2_int32, 0.0_c_float)
   case (202)
      call at_row(5_int32, 0_int32, 2_int32, 10.0_c_float)
   case (203)
      call at_row(5_int32, 0_int32, 2_int32, 25.0_c_float)
   case (207)
      call at_row(5_int32, 1_int32, 1_int32, 0.0_c_float)
   case (209)
      call at_row(5_int32, 1_int32, 1_int32, -8.0_c_float)
   case (210)
      call at_row(5_int32, 1_int32, 1_int32, -15.0_c_float)
   case (214)
      call at_row(10_int32, 0_int32, 2_int32, 0.0_c_float)
   case (216)
      call at_row(10_int32, 0_int32, 2_int32, -20.0_c_float)
   case (217)
      call at_row(10_int32, 0_int32, 2_int32, -30.0_c_float)
   case (221)
      call at_row(5_int32, 0_int32, 1_int32, 0.0_c_float)
   case (228)
      call e_pos(600.0_c_float, 700.0_c_float)
   ! P5's hexadecimal row (P20): clicked, its text selected and typed over (each character applied), a partial text,
   ! signs, Escape; a double click on P5's red drag types 128; a click outside ends each
   case (236)
      call at_row(5_int32, 2_int32, 1_int32, 0.0_c_float)
   case (240, 260, 280)
      call e_key(int(ImGuiMod_Ctrl, int32), .true.)
   case (241, 261, 281)
      call e_key(int(ImGuiKey_A, int32), .true.)
   case (242, 262, 282)
      call e_key(int(ImGuiKey_A, int32), .false.)
   case (243, 263, 283)
      call e_key(int(ImGuiMod_Ctrl, int32), .false.)
   case (244:252)
      call e_char('#ff8000c0'(f - 243:f - 243))
   case (264:271)
      call e_char('12 34 zz'(f - 263:f - 263))
   case (284:288)
      call e_char('#-1+2'(f - 283:f - 283))
   case (293)
      call e_char('7')
   case (295)
      call e_key(int(ImGuiKey_Escape, int32), .true.)
   case (296)
      call e_key(int(ImGuiKey_Escape, int32), .false.)
   case (298)
      call e_pos(600.0_c_float, 700.0_c_float)
   case (305)
      call at_row(5_int32, 0_int32, 1_int32, 0.0_c_float)
   case (310:312)
      call e_char('128'(f - 309:f - 309))
   case (314)
      call e_key(int(ImGuiKey_Enter, int32), .true.)
   case (315)
      call e_key(int(ImGuiKey_Enter, int32), .false.)
   case (318)
      call e_pos(600.0_c_float, 700.0_c_float)
   endselect
   select case (f)
   case (5, 12, 19, 25, 32, 39, 44, 49, 54, 60, 65, 70, 75, 87, 91, 96, 101, 106, 111, 116, 121, 126, 131, 136, 146, 151, &
         156, 161, 171, 177, 186, 193, 201, 208, 215, 229, 237, 299, 306, 308, 319)
      call e_btn(0_int32, .true.)
   case (9, 16, 22, 29, 36, 41, 46, 51, 57, 62, 66, 72, 77, 88, 93, 97, 103, 108, 112, 117, 123, 127, 133, 138, 147, 152, &
         157, 162, 174, 180, 189, 197, 204, 211, 218, 230, 238, 300, 307, 309, 320)
      call e_btn(0_int32, .false.)
   case (81, 141, 222)
      call e_btn(1_int32, .true.)
   case (82, 142, 223)
      call e_btn(1_int32, .false.)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and widgets of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.
   logical(c_bool)            :: vg !< Dear ImGui's Begin result.
   logical                    :: vb !< B's Begin result.
   integer(int32)             :: cfg_g !< Dear ImGui's stored options.

   call both_window('Edits', 10.0_c_float, 10.0_c_float, 780.0_c_float, 90.0_c_float, vg, vb)
   if (vb) then
      call both_edit(8_int32)
      call both_same_line()
      call both_edit(9_int32)
      call both_same_line()
      call both_edit(10_int32)
   endif
   call both_end()
   call both_window('Pickers', 10.0_c_float, 110.0_c_float, 780.0_c_float, 400.0_c_float, vg, vb)
   if (vb) then
      call both_picker(1_int32)
      call both_same_line()
      call both_picker(2_int32)
      call both_same_line()
      call both_picker(3_int32)
      call both_picker(4_int32)
      call both_same_line()
      call both_picker(6_int32)
      call both_same_line()
      call both_picker(7_int32)
   endif
   call both_end()
   call both_window('Inputs', 10.0_c_float, 520.0_c_float, 580.0_c_float, 230.0_c_float, vg, vb)
   if (vb) then
      call both_picker(5_int32)
      call both_same_line()
      call both_picker(11_int32)
   endif
   call both_end()
   call check_any_popup()
   if (f >= 244_int32 .and. f <= 297_int32 .and. ctx%want_text_input .and. hex_changed) nhex_changed = nhex_changed + 1_int32
   cfg_g = transfer(io_raw(oi_cfg + 1:oi_cfg + 4), cfg_g)
   if (cfg_g /= ctx%config_color_edit_flags) then
      call fail('frame ' // itoa(f) // ': the stored options differ (Dear, B) ' // itoa(cfg_g) // ' ' // &
                itoa(ctx%config_color_edit_flags))
   elseif (cfg_g /= last_cfg) then
      ncfg_changes = ncfg_changes + 1_int32
      last_cfg = cfg_g
   endif
   endsubroutine script

   ! the same calls on both sides

   subroutine both_window(name, x, y, sx, sy, vg, vb)
   !< `Begin` of a window placed and sized once.
   character(len=*), intent(in)  :: name   !< Name.
   real(c_float),    intent(in)  :: x, y   !< Position.
   real(c_float),    intent(in)  :: sx, sy !< Size.
   logical(c_bool),  intent(out) :: vg     !< Dear ImGui's result.
   logical,          intent(out) :: vb     !< B's result.

   call igSetNextWindowPos(im_vec2(x, y), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, x, y, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(sx, sy), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, sx, sy, ImGuiCond_FirstUseEver)
   vg = igBegin(name // c_null_char, c_null_ptr, int(ImGuiWindowFlags_NoDocking, c_int))
   vb = ui_begin(ctx, name, ImGuiWindowFlags_NoDocking)
   call check_l(name // ' Begin', logical(vg), vb)
   endsubroutine both_window

   subroutine both_end()
   !< `End` on both sides.

   call igEnd()
   call ui_end(ctx)
   endsubroutine both_end

   subroutine both_same_line()
   !< `SameLine()` on both sides.

   call igSameLine(0.0_c_float, -1.0_c_float)
   call ui_same_line(ctx)
   endsubroutine both_same_line

   subroutine check_any_popup()
   !< `IsPopupOpen("", AnyPopupId | AnyPopupLevel)` on both sides.
   logical :: pg, pb !< Results.

   pg = logical(igIsPopupOpen_Str(c_null_char, int(ANY_POPUP, c_int)))
   pb = ui_is_popup_open(ctx, '', ANY_POPUP)
   if (pg .neqv. pb) then
      call fail('frame ' // itoa(frame_now) // ': IsPopupOpen(any) differs (Dear ' // merge('T', 'F', pg) // ')')
   elseif (pb) then
      nopen_frames = nopen_frames + 1_int32
   endif
   endsubroutine check_any_popup

   subroutine both_picker(k)
   !< A colour picker (`ColorPicker4`, `ColorPicker3` for the second, the reference colour for the sixth).
   integer(int32), intent(in) :: k      !< Widget.
   character(len=:), allocatable :: lab !< Label.
   logical                    :: rg, rb !< Results.

   lab = trim(LABELS(k))
   call igSetNextItemWidth(WIDTHS(k))
   call ui_set_next_item_width(ctx, WIDTHS(k))
   select case (k)
   case (2)
      rg = logical(igColorPicker3(lab // c_null_char, c_loc(col_g(1, k)), int(FLAGS(k), c_int)))
      rb = ui_color_picker3(ctx, lab, col_b(1:3, k), FLAGS(k))
   case (6)
      rg = logical(igColorPicker4(lab // c_null_char, c_loc(col_g(1, k)), int(FLAGS(k), c_int), c_loc(ref_g)))
      rb = ui_color_picker4(ctx, lab, col_b(:, k), FLAGS(k), ref_b)
   case default
      rg = logical(igColorPicker4(lab // c_null_char, c_loc(col_g(1, k)), int(FLAGS(k), c_int), c_null_ptr))
      rb = ui_color_picker4(ctx, lab, col_b(:, k), FLAGS(k))
   endselect
   call widget_done(k, lab, rg, rb)
   geo(:, k) = ctx%last_item_rect(1:2)
   endsubroutine both_picker

   subroutine both_edit(k)
   !< A colour edit (`ColorEdit3` for the first, `ColorEdit4`).
   integer(int32), intent(in) :: k      !< Widget.
   character(len=:), allocatable :: lab !< Label.
   logical                    :: rg, rb !< Results.

   lab = trim(LABELS(k))
   if (WIDTHS(k) > 0.0_c_float) then
      call igSetNextItemWidth(WIDTHS(k))
      call ui_set_next_item_width(ctx, WIDTHS(k))
   endif
   if (k == 8_int32) then
      rg = logical(igColorEdit3(lab // c_null_char, c_loc(col_g(1, k)), int(FLAGS(k), c_int)))
      rb = ui_color_edit3(ctx, lab, col_b(1:3, k), FLAGS(k))
   else
      rg = logical(igColorEdit4(lab // c_null_char, c_loc(col_g(1, k)), int(FLAGS(k), c_int)))
      rb = ui_color_edit4(ctx, lab, col_b(:, k), FLAGS(k))
   endif
   call widget_done(k, lab, rg, rb)
   if (ctx%n_open_popups == 0_int32 .or. k == 10_int32) geo(:, k) = ctx%last_item_rect(1:2)
   endsubroutine both_edit

   subroutine widget_done(k, lab, rg, rb)
   !< A colour widget's result, colour (bit for bit) and last item compared.
   integer(int32),   intent(in) :: k   !< Widget.
   character(len=*), intent(in) :: lab !< Label.
   logical,          intent(in) :: rg  !< Dear ImGui's result.
   logical,          intent(in) :: rb  !< B's result.
   integer(int32)               :: j   !< Component.

   call pressed(lab, rg, rb)
   if (rg .and. rb) nchanged(k) = nchanged(k) + 1_int32
   if (k == 5_int32) hex_changed = rg .and. rb
   if (k == 11_int32 .and. frame_now >= 192_int32 .and. all(col_b(1:3, k) == 0.0_c_float)) p11_black = .true.
   do j = 1_int32, 4_int32
      if (transfer(col_g(j, k), 0_int32) /= transfer(col_b(j, k), 0_int32)) then
         call fail('frame ' // itoa(frame_now) // ' ' // lab // ': component ' // itoa(j) // ' (Dear, B) ' // &
                   ftoa(col_g(j, k)) // ' ' // ftoa(col_b(j, k)))
         col_b(j, k) = col_g(j, k)
      endif
   enddo
   call status(lab)
   endsubroutine widget_done

   subroutine status(label)
   !< The last item's queries and rect compared; the rect recorded for the script.
   character(len=*), intent(in) :: label !< The item.
   logical                      :: qg(NQ), qb(NQ) !< Dear ImGui's and B's answers.
   type(im_vec2)                :: vmin, vmax     !< Dear ImGui's rect.
   integer(int32)               :: k              !< Query.

   qg(1) = logical(igIsItemHovered(0_c_int))
   qb(1) = ui_is_item_hovered(ctx)
   qg(2) = logical(igIsItemActive())
   qb(2) = ui_is_item_active(ctx)
   qg(3) = logical(igIsItemActivated())
   qb(3) = ui_is_item_activated(ctx)
   qg(4) = logical(igIsItemDeactivated())
   qb(4) = ui_is_item_deactivated(ctx)
   qg(5) = logical(igIsItemDeactivatedAfterEdit())
   qb(5) = ui_is_item_deactivated_after_edit(ctx)
   qg(6) = logical(igIsItemEdited())
   qb(6) = ui_is_item_edited(ctx)
   qg(7) = logical(igIsItemToggledOpen())
   qb(7) = ui_is_item_toggled_open(ctx)
   qg(8) = logical(igIsItemClicked(0_c_int))
   qb(8) = ui_is_item_clicked(ctx, 0_int32)
   qg(9) = logical(igIsItemVisible())
   qb(9) = ui_is_item_visible(ctx)
   qg(10) = logical(igIsItemFocused())
   qb(10) = ui_is_item_focused(ctx)
   nitems = nitems + 1_int64
   do k = 1_int32, NQ
      if (qg(k) .neqv. qb(k)) then
         call fail('frame ' // itoa(frame_now) // ' ' // label // ': ' // trim(QNAME(k)) // ' differs (Dear ' // &
                   merge('T', 'F', qg(k)) // ')')
      elseif (qb(k)) then
         qtrue(k) = qtrue(k) + 1_int32
      endif
   enddo
   vmin = igGetItemRectMin()
   vmax = igGetItemRectMax()
   if (vmin%x /= ctx%last_item_rect(1) .or. vmin%y /= ctx%last_item_rect(2) .or. vmax%x /= ctx%last_item_rect(3) .or. &
       vmax%y /= ctx%last_item_rect(4)) call fail('frame ' // itoa(frame_now) // ' ' // label // ': item rect differs ' // &
       ftoa(vmin%x) // ' ' // ftoa(vmin%y) // ' ' // ftoa(vmax%x) // ' ' // ftoa(vmax%y) // ' B ' // &
       ftoa(ctx%last_item_rect(1)) // ' ' // ftoa(ctx%last_item_rect(2)) // ' ' // ftoa(ctx%last_item_rect(3)) // ' ' // &
       ftoa(ctx%last_item_rect(4)))
   call record(label, ctx%last_item_rect)
   call check_alpha(label)
   endsubroutine status

   subroutine check_alpha(label)
   !< The style's alpha equal on both sides.
   character(len=*), intent(in) :: label !< Where.
   real(c_float), pointer       :: st(:) !< Dear ImGui's style's first floats.

   call c_f_pointer(igGetStyle(), st, [5])
   if (st(4) /= ctx%style%alpha) call fail('frame ' // itoa(frame_now) // ' ' // label // ': the style''s alpha differs')
   endsubroutine check_alpha

   subroutine pressed(label, pg, pb)
   !< A widget's results compared; counted when true.
   character(len=*), intent(in) :: label !< The widget.
   logical,          intent(in) :: pg    !< Dear ImGui's.
   logical,          intent(in) :: pb    !< B's.

   if (pg .neqv. pb) then
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': the result differs (Dear ' // merge('T', 'F', pg) // ')')
   elseif (pb) then
      npressed = npressed + 1_int32
   endif
   endsubroutine pressed

   subroutine record(label, r)
   !< Keep B's rect of an item by label.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         rec_rect(:, i) = r
         return
      endif
   enddo
   if (nrec >= MAXREC) return
   nrec = nrec + 1_int32
   rec_label(nrec) = label
   rec_rect(:, nrec) = r
   endsubroutine record

   ! helpers

   subroutine check_l(label, a, b)
   !< Two logicals equal.
   character(len=*), intent(in) :: label !< What.
   logical,          intent(in) :: a     !< Dear ImGui's.
   logical,          intent(in) :: b     !< B's.

   if (a .neqv. b) call fail(label // ' differs')
   endsubroutine check_l

   subroutine fail(msg)
   !< A failure (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_color: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   pure function ftoa(x) result(s)
   !< A float as text.
   real(c_float), intent(in)     :: x !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=24)             :: b !< Buffer.

   write(b, '(ES15.8)') x
   s = trim(adjustl(b))
   endfunction ftoa

   function cname(name) result(s)
   !< A C string of a fixed buffer as a Fortran string.
   character(kind=c_char), intent(in) :: name(:) !< Buffer.
   character(len=:), allocatable      :: s       !< String.
   integer(int32)                     :: n       !< Length.

   n = 0_int32
   do while (n < size(name, kind=int32))
      if (name(n + 1_int32) == c_null_char) exit
      n = n + 1_int32
   enddo
   allocate(character(len=n) :: s)
   do n = 1_int32, len(s, kind=int32)
      s(n:n) = name(n)
   enddo
   endfunction cname

   function wchar(c) result(wc)
   !< A code point as `ImWchar` (unsigned 16 bits in a signed integer).
   integer(int32), intent(in) :: c  !< Code point.
   integer(c_int16_t)         :: wc !< `ImWchar`.

   wc = int(iand(c, 65535_int32) - 65536_int32 * (iand(c, 65535_int32) / 32768_int32), c_int16_t)
   endfunction wchar

   function rd_f32(raw, off) result(v)
   !< A float at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   real(c_float)                 :: v      !< Value.

   v = transfer(raw(off + 1:off + 4), v)
   endfunction rd_f32

   function rd_bool(raw, off) result(v)
   !< A bool at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   logical                       :: v      !< Value.

   v = raw(off + 1) /= 0_c_int8_t
   endfunction rd_bool
endmodule figure_test_ui_color_state

program figure_test_ui_color
!< figure_test_ui_color, the Fortran core's colour pickers and colour edits against Dear ImGui's: results, colours,
!< stored options, item queries, lists, pictures.
!<
!< szaghi/figure#15 P19: see figure_test_ui_color_state.
use figure_test_ui_color_state, only : run

implicit none

call run()
endprogram figure_test_ui_color
