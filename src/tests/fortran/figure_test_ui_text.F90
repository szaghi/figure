!< figure_test_ui_text_state, figure_test_ui_text's state and checks (its frame hook is a module procedure).
module figure_test_ui_text_state
!< figure_test_ui_text_state, figure_test_ui_text's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P20, Implementation B's text fields (figure_ui_widgets_text over figure_ui_textedit and
!< figure_ui_keys) against Dear ImGui's. A headless application runs frames; before each frame the same scripted
!< input events (mouse moves and buttons, keys with their modifiers, characters, the clipboard's contents) are queued
!< to Dear ImGui's IO and to B's context, and the same UI is built on both sides: a window of single-line fields
!< (`InputText` typed in ASCII and multi-byte UTF-8, with a hint, `CharsDecimal`, `CharsHexadecimal | CharsUppercase`,
!< `CharsNoBlank`, `EnterReturnsTrue | AutoSelectAll`, `Password`, `ReadOnly` by flag and by item flag, a buffer of 8
!< bytes, a resizable text with a hint, `ElideLeft`, `EnterReturnsTrue` and a completion callback as FIGURE's file
!< dialog's path, `CallbackHistory | CallbackAlways` as the Markdown find bar's, `EscapeClearsAll`, a character filter
!< callback, `AlwaysOverwrite`, `NoUndoRedo | NoHorizontalScroll`, a mixed value) and a window of multi-line ones
!< (`AllowTabInput` with a long text scrolled both ways, a resizable `WordWrap` one as FIGURE's text buffers,
!< `CtrlEnterForNewLine`, a read-only one). The fake clipboards of both sides (the platform's clipboard functions, Dear
!< ImGui's replaced for the test) are filled by the script and compared, as are the IME requests (Dear ImGui's
!< `Platform_SetImeDataFn` replaced: called on the frames B's `ime_changed` is set, with the same data) and
!< `io.WantTextInput`.
!<
!< On every frame and after every field the two sides' return values are compared, the buffers byte by byte (the
!< whole fixed buffers, NULs after the text included), the item status queries, the item's rectangle, the active ID,
!< the mouse cursor, and, when the field owns the edit state, Dear ImGui's `ImGuiInputTextState` (read through
!< `igGetInputTextState`) against B's: the text, its length and the text to revert to, the cursor and the selection,
!< the preferred x, the scroll, the line count, the wrap width, the cursor's blink timer, the flags kept, and stb's
!< undo state (the records and bytes in use, the undo and redo points). After each frame's `Render` the draw lists are
!< compared to the bit (vertices, indices, commands) and both frames drawn by figure_render_cpu: no pixel's channel may
!< differ by more than 2. FIGURE_TEST_UI_TEXT_DUMP=dir writes the pictures of failing frames (and every tenth).
!<
!< The characters are loaded in an order (`GLYPHS`, with Latin-1 letters never shown) that keeps every glyph shown off
!< x = 0 in both atlases: a glyph packed there has no padding column on its left, so the CPU renderer's bilinear
!< sampling of its left edge differs between the two (an atlas layout residual unrelated to the fields; the draw lists
!< are identical); the glyphs at x = 0 are printed at the start.
!<
!< Keys are pressed only while a field is active and two frames after its activation (keyboard navigation, P23, is
!< not in B: Dear ImGui's navigation must not see a key no field owns), and Tab only in the field that takes it.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_funptr, c_int, &
                                        c_int16_t, c_int32_t, c_int64_t, c_int8_t, c_loc, c_null_char, c_null_funptr, &
                                        c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : im_vec2, im_vec4, igBegin, igCalcTextSize, igEnd, igGetDrawListSharedData, igGetFont,       &
                          igGetFontSize, igGetIO_Nil, igGetStyleColorVec4, igSetNextWindowPos, igSetNextWindowSize,  &
                          igIsItemHovered, igIsItemActive, igIsItemActivated, igIsItemDeactivated,                  &
                          igIsItemDeactivatedAfterEdit, igIsItemEdited, igIsItemFocused, igIsItemVisible,           &
                          igGetItemRectMin, igGetItemRectMax, igPushItemFlag, igPopItemFlag, igGetItemID,            &
                          igGetMouseCursor, igGetPlatformIO_Nil
use figure_cimgui_core, only : igGetActiveID
use figure_cimgui_enums, only : ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings, ImGuiCond_FirstUseEver, &
                                ImGuiCol_COUNT, ImGuiItemFlags_MixedValue, ImGuiMod_Shift, ImGuiMod_Ctrl,              &
                                ImGuiInputTextFlags_CharsDecimal, ImGuiInputTextFlags_CharsHexadecimal,               &
                                ImGuiInputTextFlags_CharsUppercase, ImGuiInputTextFlags_CharsNoBlank,                 &
                                ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_AutoSelectAll,              &
                                ImGuiInputTextFlags_Password, ImGuiInputTextFlags_ReadOnly,                           &
                                ImGuiInputTextFlags_CallbackCompletion, ImGuiInputTextFlags_CallbackHistory,          &
                                ImGuiInputTextFlags_CallbackAlways, ImGuiInputTextFlags_CallbackCharFilter,           &
                                ImGuiInputTextFlags_CallbackResize, ImGuiInputTextFlags_EscapeClearsAll,              &
                                ImGuiInputTextFlags_AlwaysOverwrite, ImGuiInputTextFlags_NoUndoRedo,                  &
                                ImGuiInputTextFlags_NoHorizontalScroll, ImGuiInputTextFlags_ElideLeft,                &
                                ImGuiInputTextFlags_AllowTabInput, ImGuiInputTextFlags_WordWrap,                      &
                                ImGuiInputTextFlags_CtrlEnterForNewLine, ImGuiKey_LeftArrow, ImGuiKey_RightArrow,     &
                                ImGuiKey_UpArrow, ImGuiKey_DownArrow, ImGuiKey_PageUp, ImGuiKey_PageDown,             &
                                ImGuiKey_Home, ImGuiKey_End, ImGuiKey_Delete, ImGuiKey_Backspace, ImGuiKey_Enter,     &
                                ImGuiKey_Escape, ImGuiKey_Tab, ImGuiKey_A, ImGuiKey_C, ImGuiKey_V, ImGuiKey_X,        &
                                ImGuiKey_Y, ImGuiKey_Z, ImGuiKey_Insert
use figure_cimgui_core_enums, only : ImGuiItemFlags_ReadOnly
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_key, io_add_char
use figure_ui_render, only : ui_render, ui_set_font
use figure_ui_style, only : style_default_theme
use figure_ui_textedit, only : TE_UNDO_STATE_COUNT, TE_UNDO_CHAR_COUNT
use figure_ui_widgets_text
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

type, bind(C) :: dear_shared
   !< `ImDrawListSharedData`'s first members.
   real(c_float) :: uv_white(2)           !< TexUvWhitePixel.
   type(c_ptr)   :: uv_lines, uv_corners  !< TexUvLines, TexUvCorners.
endtype dear_shared

type, bind(C) :: dear_cb_data
   !< `ImGuiInputTextCallbackData` (imgui.h, 1.93).
   type(c_ptr)        :: ctx             !< Ctx.
   integer(c_int)     :: event_flag      !< EventFlag.
   integer(c_int)     :: flags           !< Flags.
   type(c_ptr)        :: user_data       !< UserData.
   integer(c_int)     :: id              !< ID.
   integer(c_int)     :: event_key       !< EventKey.
   integer(c_int16_t) :: event_char      !< EventChar (`ImWchar`).
   logical(c_bool)    :: event_activated !< EventActivated.
   logical(c_bool)    :: buf_dirty       !< BufDirty.
   type(c_ptr)        :: buf             !< Buf.
   integer(c_int)     :: buf_text_len    !< BufTextLen.
   integer(c_int)     :: buf_size        !< BufSize.
   integer(c_int)     :: cursor_pos      !< CursorPos.
   integer(c_int)     :: selection_start !< SelectionStart.
   integer(c_int)     :: selection_end   !< SelectionEnd.
endtype dear_cb_data

type, bind(C) :: dear_ime_data
   !< `ImGuiPlatformImeData`.
   logical(c_bool) :: want_visible      !< WantVisible.
   logical(c_bool) :: want_text_input   !< WantTextInput.
   real(c_float)   :: input_pos(2)      !< InputPos.
   real(c_float)   :: input_line_height !< InputLineHeight.
   integer(c_int)  :: viewport_id       !< ViewportId.
endtype dear_ime_data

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

   function igInputText(label, buf, buf_size, flags, callback, user_data) result(res) bind(C, name='igInputText')
   !< ImGui::InputText, imgui.h.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: label(*)  !< C `const char*`.
   type(c_ptr),            value      :: buf       !< C `char*`.
   integer(c_size_t),      value      :: buf_size  !< C `size_t`.
   integer(c_int),         value      :: flags     !< C `ImGuiInputTextFlags`.
   type(c_funptr),         value      :: callback  !< C `ImGuiInputTextCallback`.
   type(c_ptr),            value      :: user_data !< C `void*`.
   logical(c_bool)                    :: res       !< C `bool`.
   endfunction igInputText

   function igInputTextWithHint(label, hint, buf, buf_size, flags, callback, user_data) result(res) &
      bind(C, name='igInputTextWithHint')
   !< ImGui::InputTextWithHint, imgui.h.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: label(*)  !< C `const char*`.
   character(kind=c_char), intent(in) :: hint(*)   !< C `const char*`.
   type(c_ptr),            value      :: buf       !< C `char*`.
   integer(c_size_t),      value      :: buf_size  !< C `size_t`.
   integer(c_int),         value      :: flags     !< C `ImGuiInputTextFlags`.
   type(c_funptr),         value      :: callback  !< C `ImGuiInputTextCallback`.
   type(c_ptr),            value      :: user_data !< C `void*`.
   logical(c_bool)                    :: res       !< C `bool`.
   endfunction igInputTextWithHint

   function igInputTextMultiline(label, buf, buf_size, size, flags, callback, user_data) result(res) &
      bind(C, name='igInputTextMultiline')
   !< ImGui::InputTextMultiline, imgui.h.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t, im_vec2
   implicit none
   character(kind=c_char), intent(in) :: label(*)  !< C `const char*`.
   type(c_ptr),            value      :: buf       !< C `char*`.
   integer(c_size_t),      value      :: buf_size  !< C `size_t`.
   type(im_vec2),          value      :: size      !< C `ImVec2`.
   integer(c_int),         value      :: flags     !< C `ImGuiInputTextFlags`.
   type(c_funptr),         value      :: callback  !< C `ImGuiInputTextCallback`.
   type(c_ptr),            value      :: user_data !< C `void*`.
   logical(c_bool)                    :: res       !< C `bool`.
   endfunction igInputTextMultiline

   function igGetInputTextState(id) result(res) bind(C, name='igGetInputTextState')
   !< ImGui::GetInputTextState, imgui_internal.h.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: id  !< C `ImGuiID`.
   type(c_ptr)           :: res !< C `ImGuiInputTextState*`.
   endfunction igGetInputTextState

   subroutine ImGuiInputTextCallbackData_DeleteChars(self, pos, n) bind(C, name='ImGuiInputTextCallbackData_DeleteChars')
   !< ImGuiInputTextCallbackData::DeleteChars, imgui.h.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self !< C `ImGuiInputTextCallbackData*`.
   integer(c_int), value :: pos  !< C `int`.
   integer(c_int), value :: n    !< C `int`.
   endsubroutine ImGuiInputTextCallbackData_DeleteChars

   subroutine ImGuiInputTextCallbackData_InsertChars(self, pos, text, text_end) &
      bind(C, name='ImGuiInputTextCallbackData_InsertChars')
   !< ImGuiInputTextCallbackData::InsertChars, imgui.h.
   import :: c_char, c_int, c_ptr
   implicit none
   type(c_ptr),            value      :: self     !< C `ImGuiInputTextCallbackData*`.
   integer(c_int),         value      :: pos      !< C `int`.
   character(kind=c_char), intent(in) :: text(*)  !< C `const char*`.
   type(c_ptr),            value      :: text_end !< C `const char*` (NULL: to the NUL).
   endsubroutine ImGuiInputTextCallbackData_InsertChars

   subroutine ImGuiInputTextCallbackData_SelectAll(self) bind(C, name='ImGuiInputTextCallbackData_SelectAll')
   !< ImGuiInputTextCallbackData::SelectAll, imgui.h.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< C `ImGuiInputTextCallbackData*`.
   endsubroutine ImGuiInputTextCallbackData_SelectAll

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
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXEV = 8192_int32      !< Scripted events.
integer(int32), parameter :: NFIELD = 21_int32       !< Fields.
integer(int32), parameter :: NBUF = 2048_int32       !< The largest fixed buffer.
integer(int32), parameter :: NRES = 4096_int32       !< Dear ImGui's resizable buffers.
integer(int32), parameter :: MAXCLIP = 4096_int32    !< The fake clipboards' capacity.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: OI_MACOSX = 92_int32, OI_BLINK = 94_int32, OI_KEEP_ACTIVE = 95_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: PIO_SIZE = 360_int32    !< sizeof(ImGuiPlatformIO).
integer(int32), parameter :: EV_POS = 1_int32, EV_DOWN = 2_int32, EV_UP = 3_int32, EV_KDOWN = 4_int32, EV_KUP = 5_int32, &
                             EV_CHAR = 6_int32, EV_CLIP = 7_int32, EV_QUERY = 8_int32 !< Event kinds: mouse move, button
                             !< down, up, key down, up, a character, the clipboards set, the find bar's selection asked.
integer(int32), parameter :: K_SINGLE = 1_int32, K_HINT = 2_int32, K_MULTI = 3_int32 !< Field kinds.
integer(int32), parameter :: F_PATH = 10_int32, F_FIND = 11_int32, F_FILTER = 13_int32, F_MIXED = 16_int32, &
                             F_ITEMRO = 17_int32, F_WRAP = 19_int32 !< Fields with special handling.
character(len=*), parameter :: GLYPHS = '9!sþïÞEc+jëæ^''*~mÌ6ÐöÖ}[àÃð<$èÒ7Â/ÚpãäiíB' // &
                                        'órÆ"ûL=VZbüâ)ôhG4PýÙ3ËÁguÿSOwÏ€NÍyÅtñÛÔY ' // &
                                        'FØkøXò8,%ù:0vßÀfê5HDa&(Üì—Õ._eÊJzáQlnKÄÝåq' // &
                                        'õÓ@xo]É{È1-|TA2Ç>W;dú#çîÎéCU?IMR�' !< The characters
   !< loaded before the frames (some never shown), in an order that keeps the ones shown off x = 0 in both atlases.


type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
integer(int32)             :: owners(64)        !< B's lists' windows.
type(c_ptr)                :: io_ptr            !< Dear ImGui's IO.
integer(c_int8_t), pointer :: io_raw(:)         !< IO bytes.
type(c_ptr)                :: pio_ptr           !< Dear ImGui's platform IO.
type(c_funptr), pointer    :: pio_fn(:)         !< Its function pointers (the first eight).
type(c_funptr)             :: kept_fn(3)        !< The application's clipboard and IME functions, put back at the end.
type(c_ptr)                :: dfont             !< Dear ImGui's font.
logical                    :: armed = .false.   !< The hook compares this frame.
integer(int32)             :: nfail = 0_int32   !< Failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: npix_fail = 0_int32 !< Frames failing the pictures (the first five printed).
integer(int32)             :: nframes = 0_int32 !< Frames compared.
integer(int64)             :: nlists = 0_int64  !< Lists compared.
integer(int64)             :: ncmds = 0_int64   !< Commands compared.
integer(int64)             :: nvtx = 0_int64    !< Vertices compared.
integer(int64)             :: nidx = 0_int64    !< Indices compared.
integer(int64)             :: nglyphv = 0_int64 !< Vertices mapped through a glyph's rectangle.
integer(int64)             :: npix_bad = 0_int64 !< Pixels over the threshold, all frames.
integer(int64)             :: npix_diff = 0_int64 !< Pixels differing at all, all frames.
integer(int32)             :: max_pix = 0_int32 !< Largest channel difference.
real(c_float)              :: max_tex = 0.0_c_float !< Largest texel difference.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
! the fields
character(len=16)          :: flabel(NFIELD)    !< Labels.
integer(int32)             :: fkind(NFIELD)     !< Kinds (`K_*`).
integer(int32)             :: fcap(NFIELD)      !< Fixed buffers' capacities (0: resizable).
integer(int32)             :: fflags(NFIELD)    !< Flags.
real(c_float)              :: fsize(2, NFIELD)  !< Multi-line sizes.
character(kind=c_char), target :: gbuf(NBUF, NFIELD) !< Dear ImGui's fixed buffers.
character(len=NBUF)        :: bbuf(NFIELD)      !< B's.
character(kind=c_char), target :: gres_path(NRES) !< Dear ImGui's resizable path.
character(kind=c_char), target :: gres_wrap(NRES) !< Dear ImGui's resizable wrapped text.
character(len=:), allocatable :: bres_path      !< B's resizable path.
character(len=:), allocatable :: bres_wrap      !< B's resizable wrapped text.
! the callbacks' state, per side
integer(int32)             :: g_step = 0_int32, b_step = 0_int32 !< The find bar's step.
logical                    :: g_dropdown = .false., b_dropdown = .false. !< The find bar's list asked.
logical                    :: g_query = .false., b_query = .false. !< The find bar's text to be selected.
integer(int32)             :: g_ncb = 0_int32, b_ncb = 0_int32 !< Callbacks called.
! the clipboards and the IME
character(kind=c_char), target :: dclip(MAXCLIP + 1) !< Dear ImGui's clipboard (NUL-terminated).
character(len=:), allocatable :: bclip          !< B's clipboard.
logical                    :: dime_called = .false. !< Dear ImGui's Platform_SetImeDataFn called since the last check.
type(dear_ime_data)        :: dime              !< Its data.
integer(int32)             :: nime = 0_int32    !< IME data changes seen.
integer(int32)             :: nclip_set = 0_int32 !< Clipboard writes (B's).
integer(int32)             :: nclip_get = 0_int32 !< Clipboard reads (B's).
character(len=128)         :: clip_texts(8)     !< The script's clipboard contents.
! the script
integer(int32)             :: nev = 0_int32     !< Events.
integer(int32)             :: ev_f(MAXEV)       !< Their frames.
integer(int32)             :: ev_k(MAXEV)       !< Their kinds.
integer(int32)             :: ev_b(MAXEV)       !< Their button, key, character or clipboard text.
real(c_float)              :: ev_x(MAXEV), ev_y(MAXEV) !< Their positions.
integer(int32)             :: fcur = 0_int32    !< The script's next frame.
integer(int32)             :: nf = 1000000_int32 !< Frames (set when the script is built).
real(c_float)              :: px = 0.0_c_float, py = 0.0_c_float !< The script's mouse.
! counters (B's, the two sides agreeing)
integer(int32)             :: nchanged = 0_int32 !< Fields returning true.
integer(int32)             :: nactivated = 0_int32 !< Fields activated.
integer(int32)             :: ndeact_edit = 0_int32 !< Fields deactivated after an edit.
integer(int32)             :: nhover_frames = 0_int32 !< Frames with a field hovered.
integer(int32)             :: nactive_frames = 0_int32 !< Frames with a field active.
integer(int32)             :: nwidgets = 0_int32 !< Fields compared.
integer(int32)             :: nstates = 0_int32 !< Edit states compared.
integer(int32)             :: nsel = 0_int32    !< States with a selection.
integer(int32)             :: nundo = 0_int32   !< States with undo records.
integer(int32)             :: nredo = 0_int32   !< States with redo records.
integer(int32)             :: nfull_undo = 0_int32 !< States with the undo records' arrays full (or one short).
integer(int32)             :: nscroll = 0_int32 !< States scrolled (x or y).
integer(int32)             :: nwant_text = 0_int32 !< Frames wanting text input.
integer(int32)             :: max_len = 0_int32 !< Longest text edited.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_text: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   pio_ptr = igGetPlatformIO_Nil()
   call c_f_pointer(pio_ptr, pio_fn, [8])
   kept_fn = [pio_fn(1), pio_fn(2), pio_fn(6)]
   pio_fn(1) = c_funloc(dear_get_clipboard)
   pio_fn(2) = c_funloc(dear_set_clipboard)
   pio_fn(6) = c_funloc(dear_set_ime_data)
   ctx%get_clipboard_text => b_get_clipboard
   ctx%set_clipboard_text => b_set_clipboard
   dclip = c_null_char
   allocate(character(len=0) :: bclip)
   call setup()
   call init_fields()
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   f = 0_int32
   do
      f = f + 1_int32
      if (f > nf) exit
      if (f == 4_int32) call build_script()
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_test_ui_text: next_frame returned false headless'
      armed = .false.
      if (f > 1_int32) call check_frame_end()
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT))
      if (ctx%want_text_input .neqv. rd_bool(io_raw, OI_WANT_TEXT)) call fail('frame ' // itoa(f) // ': io.WantTextInput')
      if (ctx%want_text_input) nwant_text = nwant_text + 1_int32
      call script()
      if (int(igGetMouseCursor(), int32) /= ctx%mouse_cursor) call fail('frame ' // itoa(f) // ': mouse cursor')
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   if (.not. app%next_frame()) error stop 'figure_test_ui_text: next_frame returned false headless'
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   pio_fn(1) = kept_fn(1)
   pio_fn(2) = kept_fn(2)
   pio_fn(6) = kept_fn(3)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_text: frames compared ', nframes, ', lists ', &
      nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_text: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_text: events ', nev, ', fields compared ', &
      nwidgets, ', changed ', nchanged, ', activated ', nactivated, ', deactivated after an edit ', ndeact_edit
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_text: edit states compared ', nstates, &
      ' (selection ', nsel, ', undo ', nundo, ', redo ', nredo, ', scrolled ', nscroll, ', undo full ', nfull_undo, &
      '), longest text ', max_len
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_text: frames hovered ', nhover_frames, &
      ', active ', nactive_frames, ', wanting text ', nwant_text, ', IME changes ', nime, ', clipboard writes ', &
      nclip_set, ', reads ', nclip_get
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_text: callbacks (Dear, B) ', g_ncb, ' ', b_ncb
   ok = nfail == 0_int32 .and. nframes >= nf - 3_int32 .and. nchanged >= 40_int32 .and. nactivated >= 20_int32 .and. &
        ndeact_edit >= 8_int32 .and. nstates >= 500_int32 .and. nsel >= 50_int32 .and. nundo >= 100_int32 .and. &
        nredo >= 10_int32 .and. nfull_undo > 0_int32 .and. nscroll >= 50_int32 .and. nime >= 10_int32 .and. &
        nclip_set >= 3_int32 .and. &
        nclip_get >= 3_int32 .and. npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. b_ncb > 10_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_text: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! fields

   subroutine def(k, label, kind, cap, flags, text, sx, sy)
   !< A field: its label, kind, capacity, flags, initial text (both sides), size.
   integer(int32),   intent(in)           :: k      !< Field.
   character(len=*), intent(in)           :: label  !< Label.
   integer(int32),   intent(in)           :: kind   !< Kind.
   integer(int32),   intent(in)           :: cap    !< Capacity (0: resizable).
   integer(int32),   intent(in)           :: flags  !< Flags.
   character(len=*), intent(in)           :: text   !< Initial text.
   real(c_float),    intent(in), optional :: sx, sy !< Size.
   integer(int32)                         :: i      !< Counter.

   flabel(k) = label
   fkind(k) = kind
   fcap(k) = cap
   fflags(k) = flags
   fsize(:, k) = 0.0_c_float
   if (present(sx)) fsize(1, k) = sx
   if (present(sy)) fsize(2, k) = sy
   gbuf(:, k) = c_null_char
   bbuf(k) = repeat(achar(0), NBUF)
   do i = 1_int32, len(text, kind=int32)
      gbuf(i, k) = text(i:i)
   enddo
   if (len(text) > 0) bbuf(k)(1:len(text)) = text
   endsubroutine def

   subroutine init_fields()
   !< The fields and their initial texts.
   character(len=*), parameter :: LINES = 'The first line of the multi-line field, long enough to scroll it sideways ' // &
      'when the cursor goes to its end.' // achar(10) // 'second line' // achar(10) // 'third: ünïcödé €uro' // achar(10) // &
      'fourth' // achar(10) // 'fifth line' // achar(10) // achar(10) // 'seventh after an empty one' // achar(10) // &
      'eighth' // achar(10) // 'ninth' // achar(10) // 'tenth line' // achar(10) // 'eleventh' // achar(10) // &
      'twelfth' // achar(10) // 'thirteenth, the last' !< The multi-line field's text.
   character(len=*), parameter :: PARA = 'Word wrapping keeps the words whole: this paragraph is wrapped at the ' // &
      'field''s width, a verylongwordthatcannotfitonasinglelineofthefieldisthencut, then more words.' // achar(10) // &
      'A second paragraph after a new line.' !< The wrapped field's text.
   character(len=*), parameter :: RO = 'Read-only lines' // achar(10) // 'can be selected' // achar(10) // &
      'and copied' // achar(10) // 'but not changed' // achar(10) // 'line five' // achar(10) // 'line six' // &
      achar(10) // 'line seven' // achar(10) // 'line eight' !< The read-only multi-line field's text.
   integer(int32) :: i !< Counter.

   call def(1, 'Name', K_SINGLE, 64, 0, 'Hello world, ünïcode!')
   call def(2, 'Hint##h', K_HINT, 32, 0, '')
   call def(3, 'Decimal', K_SINGLE, 16, int(ImGuiInputTextFlags_CharsDecimal), '3.14')
   call def(4, 'Hex', K_SINGLE, 16, int(ior(ImGuiInputTextFlags_CharsHexadecimal, ImGuiInputTextFlags_CharsUppercase)), 'BEEF')
   call def(5, 'NoBlank', K_SINGLE, 16, int(ImGuiInputTextFlags_CharsNoBlank), 'ab')
   call def(6, 'Enter', K_SINGLE, 32, int(ior(ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_AutoSelectAll)), &
            'press enter')
   call def(7, 'Password', K_SINGLE, 32, int(ImGuiInputTextFlags_Password), 'secret')
   call def(8, 'ReadOnly', K_SINGLE, 64, int(ImGuiInputTextFlags_ReadOnly), 'read only text, select me')
   call def(9, 'Tiny', K_SINGLE, 8, 0, 'abc')
   call def(F_PATH, 'Path', K_HINT, 0, int(ior(ior(ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_ElideLeft), &
            ImGuiInputTextFlags_CallbackCompletion)), '/home/user/projects/figure/src/very/long/path')
   call def(F_FIND, 'Find', K_HINT, 64, int(ior(ImGuiInputTextFlags_CallbackHistory, ImGuiInputTextFlags_CallbackAlways)), '')
   call def(12, 'Escape', K_SINGLE, 32, int(ImGuiInputTextFlags_EscapeClearsAll), 'clear me')
   call def(F_FILTER, 'Filter', K_SINGLE, 32, int(ImGuiInputTextFlags_CallbackCharFilter), '')
   call def(14, 'Overwrite', K_SINGLE, 32, int(ImGuiInputTextFlags_AlwaysOverwrite), 'overwrite')
   call def(15, 'NoUndo', K_SINGLE, 96, int(ior(ImGuiInputTextFlags_NoUndoRedo, ImGuiInputTextFlags_NoHorizontalScroll)), &
            'no undo')
   call def(F_MIXED, 'Mixed', K_SINGLE, 32, 0, 'mixed')
   call def(F_ITEMRO, 'ItemRO', K_SINGLE, 32, 0, 'item read-only')
   call def(18, 'Multi', K_MULTI, NBUF, int(ImGuiInputTextFlags_AllowTabInput), LINES, 360.0_c_float, 150.0_c_float)
   call def(F_WRAP, 'Wrap', K_MULTI, 0, int(ImGuiInputTextFlags_WordWrap), '', 360.0_c_float, 120.0_c_float)
   call def(20, 'CtrlNL', K_MULTI, 256, int(ImGuiInputTextFlags_CtrlEnterForNewLine), 'line1', 360.0_c_float, 60.0_c_float)
   call def(21, 'MultiRO', K_MULTI, 512, int(ImGuiInputTextFlags_ReadOnly), RO, 360.0_c_float, 80.0_c_float)
   gres_path = c_null_char
   bres_path = '/home/user/projects/figure/src/very/long/path'
   do i = 1_int32, len(bres_path, kind=int32)
      gres_path(i) = bres_path(i:i)
   enddo
   gres_wrap = c_null_char
   bres_wrap = PARA
   do i = 1_int32, len(bres_wrap, kind=int32)
      gres_wrap(i) = bres_wrap(i:i)
   enddo
   clip_texts(1) = 'pasted'
   clip_texts(2) = 'ünï€—' // char(240) // char(159) // char(152) // char(128) // 'x'
   clip_texts(3) = 'two' // achar(10) // 'lines'
   clip_texts(4) = '12a,5e-3'
   clip_texts(5) = 'a b c'
   clip_texts(6) = ''
   clip_texts(7) = 'tab' // achar(9) // 'in'
   clip_texts(8) = 'üüüü'
   endsubroutine init_fields

   ! setup

   subroutine setup()
   !< B's context as Dear ImGui's: style (checked), fonts (Dear ImGui's current font's sources), display, configuration;
   !< the characters the UI uses loaded in both atlases.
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
   write(output_unit, '(A,L1,A,L1)') 'figure_test_ui_text: cursor blink ', ctx%config_input_text_cursor_blink, &
      ', macOS behaviours ', ctx%io%config_mac_osx_behaviors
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
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_text: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_text: font size ', ctx%font_size
   v = igCalcTextSize(GLYPHS // c_null_char, c_null_ptr, .false._c_bool, -1.0_c_float)
   ts = ui_calc_text_size(ctx, GLYPHS)
   if (v%x /= ts(1) .or. v%y /= ts(2)) call fail('the glyphs'' text size differs')
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   call c_f_pointer(ImFontBaked_FindGlyph(ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float), &
                                          wchar(ctx%atlas%font(bf)%ellipsis_char)), gp)
   call report_x0_glyphs()
   endsubroutine setup

   subroutine report_x0_glyphs()
   !< The glyphs Dear ImGui's atlas packed at x = 0 (no padding column on their left there: an atlas residual).
   type(c_ptr)                :: baked !< Dear ImGui's bake.
   type(dear_glyph), pointer  :: gp    !< A glyph.
   type(dear_font),  pointer  :: fp    !< Font.
   type(dear_atlas), pointer  :: ap    !< Atlas.
   type(dear_texture), pointer :: tp   !< Texture.
   integer(int32)             :: c     !< Code point.
   character(len=256)         :: list  !< Their code points.
   integer(int32)             :: bk, g !< B's bake, glyph.

   call c_f_pointer(dfont, fp)
   call c_f_pointer(fp%owner_atlas, ap)
   call c_f_pointer(ap%tex_data, tp)
   baked = ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float)
   list = ''
   do c = 32_int32, 8364_int32
      if (.not. logical(ImFontBaked_IsGlyphLoaded(baked, wchar(c)))) cycle
      call c_f_pointer(ImFontBaked_FindGlyph(baked, wchar(c)), gp)
      if (iand(ishft(gp%bits, -1), 1_c_int) == 0_c_int) cycle
      if (gp%u0 * real(tp%width, c_float) < 0.5_c_float) list = trim(list) // ' ' // itoa(c)
      if (gp%v0 * real(tp%height, c_float) < 0.5_c_float) list = trim(list) // ' y' // itoa(c)
      if (abs(gp%u1 * real(tp%width, c_float) - real(tp%width, c_float)) < 0.5_c_float) list = trim(list) // ' r' // itoa(c)
   enddo
   write(output_unit, '(2A)') 'figure_test_ui_text: glyphs at x = 0 in Dear ImGui''s atlas:', trim(list)
   list = ''
   bk = atlas_baked(ctx%atlas, ctx%font, ctx%font_size)
   do g = 1_int32, ctx%atlas%baked(bk)%nglyph
      if (.not. ctx%atlas%baked(bk)%g_visible(g)) cycle
      if (ctx%atlas%baked(bk)%g_uv(1, g) * real(ctx%atlas%tex_w, c_float) < 0.5_c_float) &
         list = trim(list) // ' ' // itoa(ctx%atlas%baked(bk)%g_cp(g))
   enddo
   write(output_unit, '(2A)') 'figure_test_ui_text: glyphs at x = 0 in B''s atlas:', trim(list)
   endsubroutine report_x0_glyphs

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

   subroutine make_pairs()
   !< The texture rectangles of both atlases, paired: the white pixels and cursors, the lines', the corners', each
   !< glyph of B's bake at the font size with Dear ImGui's same glyph.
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

   subroutine compare_lists()
   !< The two frames' lists: count, commands, indices, vertices.
   integer(int32) :: l, c, j, p, q !< List, command, counter, pairs.
   real(c_float)  :: dt(2), bt(2), e !< Texels, difference.
   character(len=96) :: who        !< The list's window.

   if (dframe%nlists /= bframe%nlists) then
      call fail('frame ' // itoa(nframes) // ': lists (Dear, B) ' // itoa(dframe%nlists) // ' ' // itoa(bframe%nlists))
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
         if (.not. c_associated(a%tex_data(c)) .or. .not. c_associated(b%tex_data(c), ctx%atlas_ref)) &
            call fail(trim(who) // ': the texture of command ' // itoa(c))
      enddo
      do j = 1_int32, size(a%idx, kind=int32)
         nidx = nidx + 1_int64
         if (a%idx(j) /= b%idx(j)) then
            call fail(trim(who) // ': index ' // itoa(j))
            exit
         endif
      enddo
      do j = 1_int32, size(a%vtx, kind=int32)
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

   subroutine compare_pictures(width, height, clear)
   !< Both frames drawn by the CPU renderer; the pixels compared.
   integer(int32), intent(in) :: width    !< Width [pixels].
   integer(int32), intent(in) :: height   !< Height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.
   integer(int8), allocatable, target :: rd(:), rb(:) !< Pictures.
   integer(int32)             :: k, d, m, nbad, st    !< Counter, difference, largest, pixels over, status.
   character(len=256)         :: dir                  !< Dump directory.
   character(len=:), allocatable :: path              !< Picture path.
   integer(int32)             :: dl                   !< Its length.

   allocate(rd(3 * width * height), rb(3 * width * height))
   call cpu%render(dframe, width, height, clear, rd)
   call cpu%render(bframe, width, height, clear, rb)
   nbad = 0_int32
   do k = 1_int32, width * height
      m = 0_int32
      d = abs(iand(int(rd(3 * k - 2), int32), 255_int32) - iand(int(rb(3 * k - 2), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k - 1), int32), 255_int32) - iand(int(rb(3 * k - 1), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k), int32), 255_int32) - iand(int(rb(3 * k), int32), 255_int32))
      m = max(m, d)
      if (m > 0_int32) npix_diff = npix_diff + 1_int64
      if (m > PIX_THRESHOLD) nbad = nbad + 1_int32
      max_pix = max(max_pix, m)
   enddo
   npix_bad = npix_bad + int(nbad, int64)
   if (nbad > 0_int32) call fail('frame ' // itoa(nframes) // ': pixels over the threshold ' // itoa(nbad))
   call get_environment_variable('FIGURE_TEST_UI_TEXT_DUMP', dir, dl)
   if (dl > 0_int32 .and. (nbad > 0_int32 .or. mod(nframes, 10_int32) == 1_int32)) then
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_dear.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rd), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_b.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rb), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
   endif
   endsubroutine compare_pictures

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

   subroutine check_frame_end()
   !< After both sides ended a frame: the IME requests (Dear ImGui's call on the frames B found its data changed, the
   !< same data) and the clipboards.
   integer(int32) :: n !< Clipboard bytes.
   integer(int32) :: i !< Counter.

   if (dime_called .neqv. ctx%ime_changed) then
      call fail('frame ' // itoa(nframes) // ': IME data changed (Dear, B) ' // ltoa(dime_called) // ' ' // &
                ltoa(ctx%ime_changed))
   elseif (dime_called) then
      nime = nime + 1_int32
      if ((logical(dime%want_visible) .neqv. ctx%ime_want_visible) .or. &
          (logical(dime%want_text_input) .neqv. ctx%ime_want_text_input) .or. &
          any(transfer(dime%input_pos, 0_int32, 2) /= transfer(ctx%ime_input_pos, 0_int32, 2)) .or. &
          transfer(dime%input_line_height, 0_int32) /= transfer(ctx%ime_input_line_height, 0_int32)) &
         call fail('frame ' // itoa(nframes) // ': IME data ' // ftoa(dime%input_pos(1)) // ' ' // ftoa(dime%input_pos(2)) // &
                   ' ' // ftoa(ctx%ime_input_pos(1)) // ' ' // ftoa(ctx%ime_input_pos(2)))
   endif
   dime_called = .false.
   n = clip_len()
   if (n /= len(bclip, kind=int32)) then
      call fail('frame ' // itoa(nframes) // ': clipboard length (Dear, B) ' // itoa(n) // ' ' // itoa(len(bclip, kind=int32)))
   else
      do i = 1_int32, n
         if (dclip(i) /= bclip(i:i)) then
            call fail('frame ' // itoa(nframes) // ': clipboard byte ' // itoa(i))
            exit
         endif
      enddo
   endif
   endsubroutine check_frame_end

   function clip_len() result(n)
   !< Dear ImGui's clipboard's length.
   integer(int32) :: n !< Bytes.

   n = 0_int32
   do while (n < MAXCLIP)
      if (dclip(n + 1) == c_null_char) exit
      n = n + 1_int32
   enddo
   endfunction clip_len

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

   function rect_of(label) result(r)
   !< A recorded rect.
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   if (all(r == 0.0_c_float)) error stop 'figure_test_ui_text: the script aims at an item never recorded'
   endfunction rect_of

   ! the platform's functions: clipboards and IME, Dear ImGui's and B's

   function dear_get_clipboard(gctx) result(text) bind(C)
   !< Dear ImGui's `Platform_GetClipboardTextFn`: the fake clipboard.
   type(c_ptr), value :: gctx !< Context.
   type(c_ptr)        :: text !< Text.

   if (c_associated(gctx)) continue
   text = c_loc(dclip)
   endfunction dear_get_clipboard

   subroutine dear_set_clipboard(gctx, text) bind(C)
   !< Dear ImGui's `Platform_SetClipboardTextFn`: the fake clipboard set.
   type(c_ptr), value                   :: gctx    !< Context.
   type(c_ptr), value                   :: text    !< Text (NUL-terminated).
   character(kind=c_char), pointer      :: t(:)    !< Its characters.
   integer(int32)                       :: n       !< Length.

   if (c_associated(gctx)) continue
   call c_f_pointer(text, t, [MAXCLIP])
   dclip = c_null_char
   n = 0_int32
   do while (n < MAXCLIP)
      if (t(n + 1) == c_null_char) exit
      dclip(n + 1) = t(n + 1)
      n = n + 1_int32
   enddo
   endsubroutine dear_set_clipboard

   subroutine dear_set_ime_data(gctx, viewport, data) bind(C)
   !< Dear ImGui's `Platform_SetImeDataFn`: the data kept for the check.
   type(c_ptr), value  :: gctx     !< Context.
   type(c_ptr), value  :: viewport !< Viewport.
   type(c_ptr), value  :: data     !< `ImGuiPlatformImeData*`.
   type(dear_ime_data), pointer :: d !< Data.

   if (c_associated(gctx) .and. c_associated(viewport)) continue
   call c_f_pointer(data, d)
   dime = d
   dime_called = .true.
   endsubroutine dear_set_ime_data

   subroutine b_get_clipboard(text, has_text)
   !< B's `get_clipboard_text`: the fake clipboard.
   character(len=:), allocatable, intent(out) :: text     !< Text.
   logical,                       intent(out) :: has_text !< A text.

   text = bclip
   has_text = .true.
   nclip_get = nclip_get + 1_int32
   endsubroutine b_get_clipboard

   subroutine b_set_clipboard(text)
   !< B's `set_clipboard_text`: the fake clipboard set.
   character(len=*), intent(in) :: text !< Text.

   bclip = text
   nclip_set = nclip_set + 1_int32
   endsubroutine b_set_clipboard

   ! the callbacks, Dear ImGui's and B's

   function dear_cb(data) result(r) bind(C)
   !< Dear ImGui's callback of the path, find and filter fields (by event): the path completed, the find bar's step and
   !< selection, the filter's characters ('x' dropped, 'q' made 'Q'); a resize keeps the (large enough) buffer.
   type(c_ptr), value          :: data !< `ImGuiInputTextCallbackData*`.
   integer(c_int)              :: r    !< Result.
   type(dear_cb_data), pointer :: d    !< Data.

   r = 0_c_int
   call c_f_pointer(data, d)
   if (d%event_flag == ImGuiInputTextFlags_CallbackResize) then
      return ! (B's resizable texts resize themselves: not counted)
   endif
   g_ncb = g_ncb + 1_int32
   if (.false.) then
   elseif (d%event_flag == ImGuiInputTextFlags_CallbackCompletion) then
      call ImGuiInputTextCallbackData_DeleteChars(data, 0_c_int, d%buf_text_len)
      call ImGuiInputTextCallbackData_InsertChars(data, 0_c_int, '/home/user/completed/' // c_null_char, c_null_ptr)
   elseif (d%event_flag == ImGuiInputTextFlags_CallbackHistory) then
      g_step = merge(-1_int32, 1_int32, d%event_key == ImGuiKey_UpArrow)
      if (d%event_key == ImGuiKey_DownArrow) g_dropdown = .true.
   elseif (d%event_flag == ImGuiInputTextFlags_CallbackAlways) then
      if (g_query) then
         call ImGuiInputTextCallbackData_SelectAll(data)
         g_query = .false.
      endif
   elseif (d%event_flag == ImGuiInputTextFlags_CallbackCharFilter) then
      if (d%event_char == int(ichar('x'), c_int16_t)) then
         r = 1_c_int
      elseif (d%event_char == int(ichar('q'), c_int16_t)) then
         d%event_char = int(ichar('Q'), c_int16_t)
      endif
   endif
   endfunction dear_cb

   function b_cb(data) result(r)
   !< B's callback, the same as `dear_cb`.
   type(ui_input_text_callback_data), intent(inout) :: data !< Data.
   integer(int32)                                   :: r    !< Result.

   r = 0_int32
   b_ncb = b_ncb + 1_int32
   if (data%event_flag == ImGuiInputTextFlags_CallbackCompletion) then
      call ui_callback_delete_chars(data, 0_int32, data%buf_text_len)
      call ui_callback_insert_chars(data, 0_int32, '/home/user/completed/')
   elseif (data%event_flag == ImGuiInputTextFlags_CallbackHistory) then
      b_step = merge(-1_int32, 1_int32, data%event_key == ImGuiKey_UpArrow)
      if (data%event_key == ImGuiKey_DownArrow) b_dropdown = .true.
   elseif (data%event_flag == ImGuiInputTextFlags_CallbackAlways) then
      if (b_query) then
         call ui_callback_select_all(data)
         b_query = .false.
      endif
   elseif (data%event_flag == ImGuiInputTextFlags_CallbackCharFilter) then
      if (data%event_char == ichar('x')) then
         r = 1_int32
      elseif (data%event_char == ichar('q')) then
         data%event_char = ichar('Q')
      endif
   endif
   endfunction b_cb

   ! the script: gestures expanded into one event a frame

   subroutine add_ev(k, b, x, y)
   !< An event at the script's frame; the frame advances.
   integer(int32), intent(in) :: k    !< Kind.
   integer(int32), intent(in) :: b    !< Button, key, character, clipboard text.
   real(c_float),  intent(in) :: x, y !< Position (a move).

   if (nev >= MAXEV) error stop 'figure_test_ui_text: too many events'
   nev = nev + 1_int32
   ev_f(nev) = fcur
   ev_k(nev) = k
   ev_b(nev) = b
   ev_x(nev) = x
   ev_y(nev) = y
   fcur = fcur + 1_int32
   endsubroutine add_ev

   subroutine g_wait(n)
   !< Frames without events.
   integer(int32), intent(in) :: n !< Frames.

   fcur = fcur + n
   endsubroutine g_wait

   subroutine g_move(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x, y !< Position.

   px = x
   py = y
   call add_ev(EV_POS, 0_int32, x, y)
   endsubroutine g_move

   subroutine g_aim(label, fx, fy)
   !< The mouse to a fraction of a recorded rect.
   character(len=*), intent(in) :: label  !< Item.
   real(c_float),    intent(in) :: fx, fy !< Fractions.
   real(c_float)                :: r(4)   !< Rect.

   r = rect_of(label)
   call g_move(real(int(r(1) + (r(3) - r(1)) * fx), c_float), real(int(r(2) + (r(4) - r(2)) * fy), c_float))
   endsubroutine g_aim

   subroutine g_click(label, fx, fy, wait)
   !< Aim, press, release (then frames idle, default 3: the double-click time out of the way is the caller's).
   character(len=*), intent(in)           :: label !< Item.
   real(c_float),    intent(in)           :: fx    !< Fraction of the width.
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height (default 0.5).
   integer(int32),   intent(in), optional :: wait  !< Frames idle after.
   real(c_float)                          :: y     !< Fraction.
   integer(int32)                         :: n     !< Frames idle.

   y = 0.5_c_float
   if (present(fy)) y = fy
   n = 3_int32
   if (present(wait)) n = wait
   call g_aim(label, fx, y)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   call g_wait(n)
   endsubroutine g_click

   subroutine g_multi_click(label, fx, n, fy)
   !< n clicks at the same point, one frame apart (a double or triple click), then a pause beyond the double-click
   !< time.
   character(len=*), intent(in)           :: label !< Item.
   real(c_float),    intent(in)           :: fx    !< Fraction of the width.
   integer(int32),   intent(in)           :: n     !< Clicks.
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height.
   integer(int32)                         :: k     !< Counter.
   real(c_float)                          :: y     !< Fraction.

   y = 0.5_c_float
   if (present(fy)) y = fy
   call g_aim(label, fx, y)
   do k = 1_int32, n
      call add_ev(EV_DOWN, 0_int32, px, py)
      call add_ev(EV_UP, 0_int32, px, py)
   enddo
   call g_wait(24_int32)
   endsubroutine g_multi_click

   subroutine g_drag(label, fx, fy, dx, dy, n, shift)
   !< Aim, (Shift down,) press, n moves by (dx, dy), release, (Shift up,) frames idle beyond the double-click time.
   character(len=*), intent(in)           :: label  !< Item.
   real(c_float),    intent(in)           :: fx, fy !< Fractions.
   real(c_float),    intent(in)           :: dx, dy !< Step [pixels].
   integer(int32),   intent(in)           :: n      !< Steps.
   logical,          intent(in), optional :: shift  !< Shift held.
   integer(int32)                         :: k      !< Counter.
   logical                                :: s      !< Shift.

   s = .false.
   if (present(shift)) s = shift
   call g_aim(label, fx, fy)
   if (s) call add_ev(EV_KDOWN, int(ImGuiMod_Shift, int32), px, py)
   call add_ev(EV_DOWN, 0_int32, px, py)
   do k = 1_int32, n
      call g_move(px + dx, py + dy)
   enddo
   call add_ev(EV_UP, 0_int32, px, py)
   if (s) call add_ev(EV_KUP, int(ImGuiMod_Shift, int32), px, py)
   call g_wait(24_int32)
   endsubroutine g_drag

   subroutine g_key(key, mods, hold)
   !< A key pressed with modifiers (each a frame down before, up after), held `hold` frames (default 1).
   integer(c_int), intent(in)           :: key  !< Key.
   integer(int32), intent(in), optional :: mods !< `ImGuiMod_*` held.
   integer(int32), intent(in), optional :: hold !< Frames held.
   integer(int32)                       :: m, h !< Modifiers, frames.

   m = 0_int32
   if (present(mods)) m = mods
   h = 1_int32
   if (present(hold)) h = hold
   if (iand(m, int(ImGuiMod_Ctrl, int32)) /= 0_int32) call add_ev(EV_KDOWN, int(ImGuiMod_Ctrl, int32), px, py)
   if (iand(m, int(ImGuiMod_Shift, int32)) /= 0_int32) call add_ev(EV_KDOWN, int(ImGuiMod_Shift, int32), px, py)
   call add_ev(EV_KDOWN, int(key, int32), px, py)
   if (h > 1_int32) call g_wait(h - 1_int32)
   call add_ev(EV_KUP, int(key, int32), px, py)
   if (iand(m, int(ImGuiMod_Shift, int32)) /= 0_int32) call add_ev(EV_KUP, int(ImGuiMod_Shift, int32), px, py)
   if (iand(m, int(ImGuiMod_Ctrl, int32)) /= 0_int32) call add_ev(EV_KUP, int(ImGuiMod_Ctrl, int32), px, py)
   endsubroutine g_key

   subroutine g_keys(key, n, mods)
   !< A key pressed n times.
   integer(c_int), intent(in)           :: key  !< Key.
   integer(int32), intent(in)           :: n    !< Times.
   integer(int32), intent(in), optional :: mods !< Modifiers.
   integer(int32)                       :: k    !< Counter.

   do k = 1_int32, n
      if (present(mods)) then
         call g_key(key, mods)
      else
         call g_key(key)
      endif
   enddo
   endsubroutine g_keys

   subroutine g_type(text)
   !< UTF-8 text typed, a character a frame (its code points as a backend sends them).
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: i, c, n !< Position, code point, bytes.

   i = 1_int32
   do while (i <= len(text, kind=int32))
      call utf8_next(text, i, c, n)
      i = i + n
      call add_ev(EV_CHAR, c, px, py)
   enddo
   endsubroutine g_type

   subroutine g_clip(k)
   !< Both clipboards set to the script's text k.
   integer(int32), intent(in) :: k !< Text.

   call add_ev(EV_CLIP, k, px, py)
   endsubroutine g_clip

   subroutine g_away()
   !< A click on the background of the first window (the active field loses the focus).
   real(c_float) :: r(4) !< The last field's rect.

   r = rect_of('ItemRO')
   call g_move(r(1) + 4.0_c_float, r(4) + 40.0_c_float)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   call g_wait(24_int32)
   endsubroutine g_away

   subroutine build_script()
   !< The gestures, from the rects recorded on the first frames.
   integer(int32) :: ctrl, shift, cs !< Modifiers.

   ctrl = int(ImGuiMod_Ctrl, int32)
   shift = int(ImGuiMod_Shift, int32)
   cs = ior(ctrl, shift)
   fcur = 5_int32
   ! Name: hovered, activated, typed in ASCII and UTF-8, moved by characters, words, ends; selections; deletions;
   ! undo and redo; key repeats; clipboard round trips; double and triple clicks; drags; horizontal scrolling
   call g_aim('Name', 0.2_c_float, 0.5_c_float)
   call g_wait(3_int32)
   call g_click('Name', 0.3_c_float)
   call g_type('abc')
   call g_type('é€—' // char(240) // char(159) // char(152) // char(128))
   call g_keys(ImGuiKey_LeftArrow, 3_int32)
   call g_keys(ImGuiKey_LeftArrow, 2_int32, shift)
   call g_key(ImGuiKey_RightArrow)
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_End)
   call g_keys(ImGuiKey_LeftArrow, 2_int32, ctrl)
   call g_key(ImGuiKey_RightArrow, ctrl)
   call g_key(ImGuiKey_Home, shift)
   call g_key(ImGuiKey_Delete)
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_Y, ctrl)
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_Z, cs)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_Backspace, hold=30_int32)
   call g_type('again, words here')
   call g_key(ImGuiKey_Backspace, ctrl)
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_Delete, ctrl)
   call g_key(ImGuiKey_RightArrow, hold=25_int32)
   call g_key(ImGuiKey_LeftArrow, shift, hold=20_int32)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_C, ctrl)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_Home)
   call g_keys(ImGuiKey_RightArrow, 4_int32, shift)
   call g_key(ImGuiKey_X, ctrl)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_V, ctrl)
   call g_keys(ImGuiKey_Z, 12_int32, ctrl)
   call g_keys(ImGuiKey_Y, 4_int32, ctrl)
   call g_clip(2_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_clip(3_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_Insert, shift)
   call g_key(ImGuiKey_Home, shift)
   call g_key(ImGuiKey_Insert, ctrl)
   call g_key(ImGuiKey_Delete, shift)
   call g_keys(ImGuiKey_Z, 3_int32, ctrl)
   call g_multi_click('Name', 0.35_c_float, 2_int32)
   call g_multi_click('Name', 0.2_c_float, 3_int32)
   call g_drag('Name', 0.1_c_float, 0.5_c_float, 9.0_c_float, 0.0_c_float, 10_int32)
   call g_click('Name', 0.9_c_float, wait=24_int32)
   call g_aim('Name', 0.15_c_float, 0.5_c_float)
   call add_ev(EV_KDOWN, shift, px, py)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   call add_ev(EV_KUP, shift, px, py)
   call g_wait(24_int32)
   call g_drag('Name', 0.6_c_float, 0.5_c_float, 30.0_c_float, 0.0_c_float, 12_int32)
   call g_drag('Name', 0.5_c_float, 0.5_c_float, -40.0_c_float, 3.0_c_float, 10_int32)
   call g_key(ImGuiKey_End)
   call g_type(' and a long tail typed past the width of the field')
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_End, shift)
   call g_key(ImGuiKey_LeftArrow)
   call g_key(ImGuiKey_RightArrow, ctrl, hold=24_int32)
   call g_key(ImGuiKey_Escape)
   call g_wait(4_int32)
   ! Name again then straight to the hint field (the deactivated field's text kept a frame)
   call g_click('Name', 0.5_c_float)
   call g_type('x')
   call g_wait(2_int32)
   call g_click('Hint##h', 0.5_c_float)
   call g_type('hi')
   call g_keys(ImGuiKey_Backspace, 2_int32)
   call g_wait(40_int32)
   call g_type('end')
   call g_away()
   ! the filters
   call g_click('Decimal', 0.9_c_float)
   call g_key(ImGuiKey_End)
   call g_type('1a2,5x-' // char(239) // char(188) // char(147))
   call g_clip(4_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_Enter)
   call g_click('Hex', 0.9_c_float)
   call g_key(ImGuiKey_End)
   call g_type('deadbeefg' // char(239) // char(188) // char(161))
   call g_key(ImGuiKey_Enter)
   call g_click('NoBlank', 0.9_c_float)
   call g_key(ImGuiKey_End)
   call g_type('a b' // achar(9) // 'c' // char(227) // char(128) // char(128) // 'd')
   call g_clip(5_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_away()
   ! Enter returns true, all selected at activation
   call g_click('Enter', 0.5_c_float)
   call g_type('new')
   call g_key(ImGuiKey_Enter)
   call g_click('Enter', 0.2_c_float, wait=4_int32)
   call g_key(ImGuiKey_Enter)
   ! password: no word moves, no copy
   call g_click('Password', 0.5_c_float)
   call g_type('pw word')
   call g_key(ImGuiKey_LeftArrow, ctrl)
   call g_key(ImGuiKey_RightArrow, ctrl)
   call g_key(ImGuiKey_Home, shift)
   call g_key(ImGuiKey_C, ctrl)
   call g_key(ImGuiKey_X, ctrl)
   call g_key(ImGuiKey_Delete)
   call g_type('s3cr3t')
   call g_multi_click('Password', 0.4_c_float, 2_int32)
   call g_away()
   ! read-only: selected, copied, not changed
   call g_click('ReadOnly', 0.3_c_float)
   call g_drag('ReadOnly', 0.1_c_float, 0.5_c_float, 8.0_c_float, 0.0_c_float, 8_int32)
   call g_key(ImGuiKey_C, ctrl)
   call g_type('zz')
   call g_key(ImGuiKey_Backspace)
   call g_key(ImGuiKey_Delete)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_C, ctrl)
   call g_keys(ImGuiKey_RightArrow, 3_int32, ctrl)
   call g_multi_click('ReadOnly', 0.5_c_float, 2_int32)
   call g_away()
   ! a buffer of 8 bytes: typing and pasting cut at its capacity, at a whole code point
   call g_click('Tiny', 0.5_c_float)
   call g_key(ImGuiKey_End)
   call g_type('defghij')
   call g_keys(ImGuiKey_Backspace, 3_int32)
   call g_clip(8_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_V, ctrl)
   call g_away()
   ! the path field: elided while inactive, completed by Tab, validated by Enter
   call g_aim('Path', 0.5_c_float, 0.5_c_float)
   call g_wait(2_int32)
   call g_click('Path', 0.5_c_float)
   call g_key(ImGuiKey_Tab)
   call g_type('sub/dir')
   call g_key(ImGuiKey_Tab)
   call g_type('more')
   call g_key(ImGuiKey_Enter)
   call g_click('Path', 0.8_c_float)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_Delete)
   call g_wait(3_int32)
   call g_type('/short')
   call g_away()
   ! the find bar: its text selected by the callback, the arrows' history steps
   call add_ev(EV_QUERY, 0_int32, px, py)
   call g_click('Find', 0.5_c_float)
   call g_type('query')
   call add_ev(EV_QUERY, 0_int32, px, py)
   call g_wait(2_int32)
   call g_key(ImGuiKey_UpArrow)
   call g_key(ImGuiKey_DownArrow)
   call g_key(ImGuiKey_DownArrow, hold=24_int32)
   call g_key(ImGuiKey_Escape)
   call g_wait(3_int32)
   ! Escape clears all, then deactivates
   call g_click('Escape', 0.5_c_float)
   call g_type('x')
   call g_key(ImGuiKey_Escape)
   call g_key(ImGuiKey_Escape)
   call g_wait(3_int32)
   ! the character filter callback
   call g_click('Filter', 0.5_c_float)
   call g_type('axqzxq')
   call g_clip(1_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_away()
   ! overwrite mode
   call g_click('Overwrite', 0.25_c_float)
   call g_type('XY')
   call g_key(ImGuiKey_End)
   call g_type('Z')
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_Z, ctrl)
   call g_away()
   ! no undo, no horizontal scroll
   call g_click('NoUndo', 0.5_c_float)
   call g_key(ImGuiKey_End)
   call g_type(' and a text longer than the field is wide, never scrolled')
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_End)
   call g_away()
   ! the mixed value: '-' shown while inactive, all selected at activation
   call g_click('Mixed', 0.5_c_float)
   call g_type('m')
   call g_key(ImGuiKey_Enter)
   call g_wait(3_int32)
   ! the item read-only flag
   call g_click('ItemRO', 0.5_c_float)
   call g_keys(ImGuiKey_RightArrow, 3_int32, shift)
   call g_key(ImGuiKey_C, ctrl)
   call g_type('no')
   call g_away()
   ! the multi-line field: Tab, Enter, pages, lines, scrolling, mouse across lines
   call g_click('Multi', 0.3_c_float, 0.2_c_float)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_Tab)
   call g_type('tabbed')
   call g_key(ImGuiKey_Enter)
   call g_type('new line')
   call g_type(repeat('ab', 53)) ! more edits than stb's 99 undo records: the oldest dropped
   call g_keys(ImGuiKey_Z, 3_int32, ctrl)
   call g_key(ImGuiKey_Y, ctrl)
   call g_key(ImGuiKey_End, ctrl)
   call g_key(ImGuiKey_PageUp)
   call g_key(ImGuiKey_PageDown)
   call g_keys(ImGuiKey_UpArrow, 4_int32)
   call g_keys(ImGuiKey_DownArrow, 2_int32, shift)
   call g_key(ImGuiKey_PageUp, shift)
   call g_key(ImGuiKey_RightArrow)
   call g_key(ImGuiKey_DownArrow, ctrl)
   call g_key(ImGuiKey_DownArrow, ctrl)
   call g_key(ImGuiKey_UpArrow, ctrl)
   call g_key(ImGuiKey_Home, ctrl)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_DownArrow, hold=30_int32)
   call g_key(ImGuiKey_Backspace, hold=20_int32)
   call g_drag('Multi', 0.2_c_float, 0.3_c_float, 6.0_c_float, 9.0_c_float, 8_int32)
   call g_multi_click('Multi', 0.4_c_float, 2_int32, 0.5_c_float)
   call g_multi_click('Multi', 0.4_c_float, 3_int32, 0.5_c_float)
   call g_key(ImGuiKey_C, ctrl)
   call g_key(ImGuiKey_End, ctrl)
   call g_key(ImGuiKey_V, ctrl)
   call g_clip(7_int32)
   call g_key(ImGuiKey_V, ctrl)
   call g_keys(ImGuiKey_Z, 6_int32, ctrl)
   call g_key(ImGuiKey_Home, cs)
   call g_key(ImGuiKey_Delete)
   call g_key(ImGuiKey_Z, ctrl)
   call g_away()
   ! the wrapped field: moves across wrapped lines, ends of wrapped lines, a word cut
   call g_click('Wrap', 0.5_c_float, 0.2_c_float)
   call g_keys(ImGuiKey_DownArrow, 2_int32)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_Home)
   call g_keys(ImGuiKey_RightArrow, 3_int32, ctrl)
   call g_key(ImGuiKey_End, shift)
   call g_keys(ImGuiKey_DownArrow, 3_int32)
   call g_key(ImGuiKey_UpArrow)
   call g_type(' inserted words to rewrap the paragraph')
   call g_key(ImGuiKey_Enter)
   call g_type('and a new line')
   call g_drag('Wrap', 0.3_c_float, 0.3_c_float, 10.0_c_float, 6.0_c_float, 8_int32)
   call g_multi_click('Wrap', 0.6_c_float, 3_int32, 0.4_c_float)
   call g_key(ImGuiKey_A, ctrl)
   call g_key(ImGuiKey_Delete)
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_End, ctrl)
   call g_away()
   ! Ctrl+Enter for a new line: Enter validates
   call g_click('CtrlNL', 0.5_c_float)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_Enter, ctrl)
   call g_type('line2')
   call g_key(ImGuiKey_Enter, shift)
   call g_type('line3')
   call g_key(ImGuiKey_Enter)
   call g_wait(3_int32)
   ! the read-only multi-line field
   call g_click('MultiRO', 0.5_c_float, 0.3_c_float)
   call g_key(ImGuiKey_PageDown)
   call g_key(ImGuiKey_End, ctrl)
   call g_key(ImGuiKey_PageUp, shift)
   call g_key(ImGuiKey_C, ctrl)
   call g_type('no')
   call g_drag('MultiRO', 0.2_c_float, 0.2_c_float, 5.0_c_float, 7.0_c_float, 9_int32)
   call g_away()
   ! back to the first field, focus lost by a click elsewhere after an edit
   call g_click('Name', 0.5_c_float)
   call g_type(' bye')
   call g_click('Multi', 0.5_c_float, 0.5_c_float)
   call g_key(ImGuiKey_End)
   call g_away()
   call g_move(5.0_c_float, 595.0_c_float)
   nf = fcur + 4_int32
   endsubroutine build_script

   subroutine inject(f)
   !< The events of frame `f`, queued to both sides.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: e, n, i !< Event, length, counter.

   do e = 1_int32, nev
      if (ev_f(e) /= f) cycle
      select case (ev_k(e))
      case (EV_POS)
         call ImGuiIO_AddMousePosEvent(io_ptr, ev_x(e), ev_y(e))
         call io_add_mouse_pos(ctx%io, ev_x(e), ev_y(e))
      case (EV_DOWN, EV_UP)
         call ImGuiIO_AddMouseButtonEvent(io_ptr, int(ev_b(e), c_int), logical(ev_k(e) == EV_DOWN, c_bool))
         call io_add_mouse_button(ctx%io, ev_b(e), ev_k(e) == EV_DOWN)
      case (EV_KDOWN, EV_KUP)
         call ImGuiIO_AddKeyEvent(io_ptr, int(ev_b(e), c_int), logical(ev_k(e) == EV_KDOWN, c_bool))
         call io_add_key(ctx%io, ev_b(e), ev_k(e) == EV_KDOWN)
      case (EV_CHAR)
         call ImGuiIO_AddInputCharacter(io_ptr, int(ev_b(e), c_int))
         call io_add_char(ctx%io, ev_b(e))
      case (EV_CLIP)
         n = len_trim(clip_texts(ev_b(e)), kind=int32)
         dclip = c_null_char
         do i = 1_int32, n
            dclip(i) = clip_texts(ev_b(e))(i:i)
         enddo
         bclip = clip_texts(ev_b(e))(1:n)
      case (EV_QUERY)
         g_query = .true.
         b_query = .true.
      endselect
   enddo
   endsubroutine inject

   ! the UI

   subroutine script()
   !< The two windows and their fields, on both sides.
   logical(c_bool) :: vg !< Dear ImGui's Begin result.
   logical         :: vb !< B's Begin result.
   integer(int32)  :: k  !< Field.

   call igSetNextWindowPos(im_vec2(10.0_c_float, 10.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 10.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(385.0_c_float, 580.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vg = igBegin('Single' // c_null_char, c_null_ptr, int(ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings), &
                c_int))
   vb = ui_begin(ctx, 'Single', ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings))
   call check_l('Single Begin', logical(vg), vb)
   if (vb) then
      do k = 1_int32, 17_int32
         call field(k)
      enddo
   endif
   call igEnd()
   call ui_end(ctx)
   call igSetNextWindowPos(im_vec2(405.0_c_float, 10.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 405.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(385.0_c_float, 580.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vg = igBegin('Multi-line' // c_null_char, c_null_ptr, &
                int(ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings), c_int))
   vb = ui_begin(ctx, 'Multi-line', ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings))
   call check_l('Multi-line Begin', logical(vg), vb)
   if (vb) then
      do k = 18_int32, NFIELD
         call field(k)
      enddo
   endif
   call igEnd()
   call ui_end(ctx)
   endsubroutine script

   subroutine field(k)
   !< A field on both sides, then the checks.
   integer(int32), intent(in) :: k  !< Field.
   logical                    :: cg !< Dear ImGui's result.
   logical                    :: cb !< B's result.
   character(len=:), allocatable :: lab !< Label.
   type(c_funptr)             :: gcb !< Dear ImGui's callback.
   integer(int32)             :: fl  !< Flags.

   lab = trim(flabel(k))
   fl = fflags(k)
   gcb = c_null_funptr
   if (k == F_PATH .or. k == F_FIND .or. k == F_FILTER .or. k == F_WRAP) gcb = c_funloc(dear_cb)
   if (k == F_MIXED) then
      call igPushItemFlag(ImGuiItemFlags_MixedValue, .true._c_bool)
      call ui_push_item_flag(ctx, int(ImGuiItemFlags_MixedValue, int32), .true.)
   elseif (k == F_ITEMRO) then
      call igPushItemFlag(ImGuiItemFlags_ReadOnly, .true._c_bool)
      call ui_push_item_flag(ctx, int(ImGuiItemFlags_ReadOnly, int32), .true.)
   endif
   select case (k)
   case (F_PATH)
      cg = logical(igInputTextWithHint(lab // c_null_char, 'folder' // c_null_char, c_loc(gres_path), &
                                       int(NRES, c_size_t), int(ior(fl, int(ImGuiInputTextFlags_CallbackResize, int32)), c_int), &
                                       gcb, c_null_ptr))
      cb = ui_input_text_with_hint_resizable(ctx, lab, 'folder', bres_path, fl, b_cb)
   case (F_WRAP)
      cg = logical(igInputTextMultiline(lab // c_null_char, c_loc(gres_wrap), int(NRES, c_size_t), &
                                        im_vec2(fsize(1, k), fsize(2, k)), &
                                        int(ior(fl, int(ImGuiInputTextFlags_CallbackResize, int32)), c_int), gcb, c_null_ptr))
      cb = ui_input_text_multiline_resizable(ctx, lab, bres_wrap, fsize(1, k), fsize(2, k), fl, b_cb)
   case default
      select case (fkind(k))
      case (K_SINGLE)
         cg = logical(igInputText(lab // c_null_char, c_loc(gbuf(1, k)), int(fcap(k), c_size_t), int(fl, c_int), gcb, &
                                  c_null_ptr))
         cb = ui_input_text(ctx, lab, bbuf(k)(1:fcap(k)), fl, b_cb)
      case (K_HINT)
         cg = logical(igInputTextWithHint(lab // c_null_char, hint_of(k) // c_null_char, c_loc(gbuf(1, k)), &
                                          int(fcap(k), c_size_t), int(fl, c_int), gcb, c_null_ptr))
         cb = ui_input_text_with_hint(ctx, lab, hint_of(k), bbuf(k)(1:fcap(k)), fl, b_cb)
      case default
         cg = logical(igInputTextMultiline(lab // c_null_char, c_loc(gbuf(1, k)), int(fcap(k), c_size_t), &
                                           im_vec2(fsize(1, k), fsize(2, k)), int(fl, c_int), gcb, c_null_ptr))
         cb = ui_input_text_multiline(ctx, lab, bbuf(k)(1:fcap(k)), fsize(1, k), fsize(2, k), fl, b_cb)
      endselect
   endselect
   call post(k, lab, cg, cb)
   if (k == F_MIXED .or. k == F_ITEMRO) then
      call igPopItemFlag()
      call ui_pop_item_flag(ctx)
   endif
   endsubroutine field

   function hint_of(k) result(h)
   !< A field's hint.
   integer(int32), intent(in)    :: k !< Field.
   character(len=:), allocatable :: h !< Hint.

   if (k == F_FIND) then
      h = 'find'
   else
      h = 'type here...'
   endif
   endfunction hint_of

   ! checks after a field

   subroutine post(k, label, cg, cb)
   !< After a field on both sides: its result, its buffer to the byte, the callbacks' effects, the item's status, its
   !< rect recorded, the edit state when the field owns it.
   integer(int32),   intent(in) :: k     !< Field.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: cg    !< Dear ImGui's result.
   logical,          intent(in) :: cb    !< B's result.
   type(im_vec2)                :: p     !< A corner.
   logical                      :: s     !< B's status.

   nwidgets = nwidgets + 1_int32
   call check_l(label // ' result', cg, cb)
   if (cb) nchanged = nchanged + 1_int32
   call check_buffer(k, label)
   if (g_step /= b_step .or. (g_dropdown .neqv. b_dropdown) .or. (g_query .neqv. b_query)) &
      call fail(label // ': callback effects')
   call check_l(label // ' IsItemHovered', logical(igIsItemHovered(0_c_int)), ui_is_item_hovered(ctx, 0_int32))
   call check_l(label // ' IsItemActive', logical(igIsItemActive()), ui_is_item_active(ctx))
   s = ui_is_item_activated(ctx)
   call check_l(label // ' IsItemActivated', logical(igIsItemActivated()), s)
   if (s) nactivated = nactivated + 1_int32
   call check_l(label // ' IsItemDeactivated', logical(igIsItemDeactivated()), ui_is_item_deactivated(ctx))
   s = ui_is_item_deactivated_after_edit(ctx)
   call check_l(label // ' IsItemDeactivatedAfterEdit', logical(igIsItemDeactivatedAfterEdit()), s)
   if (s) ndeact_edit = ndeact_edit + 1_int32
   call check_l(label // ' IsItemEdited', logical(igIsItemEdited()), ui_is_item_edited(ctx))
   call check_l(label // ' IsItemFocused', logical(igIsItemFocused()), ui_is_item_focused(ctx))
   call check_l(label // ' IsItemVisible', logical(igIsItemVisible()), ui_is_item_visible(ctx))
   p = igGetItemRectMin()
   if (p%x /= ctx%last_item_rect(1) .or. p%y /= ctx%last_item_rect(2)) call fail(label // ' item rect min')
   p = igGetItemRectMax()
   if (p%x /= ctx%last_item_rect(3) .or. p%y /= ctx%last_item_rect(4)) call fail(label // ' item rect max')
   if (int(igGetItemID(), int32) /= ctx%last_item_id) call fail(label // ' item ID')
   if (int(igGetActiveID(), int32) /= ctx%active_id) call fail(label // ' active ID')
   call record(label, ctx%last_item_nav_rect) ! the frame (the label beside it is not the field's)
   call check_state(label)
   endsubroutine post

   subroutine check_buffer(k, label)
   !< A field's buffer on both sides: every byte of a fixed buffer, the text of a resizable one.
   integer(int32),   intent(in) :: k     !< Field.
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: i, n  !< Counter, length.

   if (k == F_PATH .or. k == F_WRAP) then
      if (k == F_PATH) then
         n = cstr_len(gres_path)
         call cmp_text(gres_path, n, bres_path)
         max_len = max(max_len, n)
      else
         n = cstr_len(gres_wrap)
         call cmp_text(gres_wrap, n, bres_wrap)
         max_len = max(max_len, n)
      endif
      return
   endif
   do i = 1_int32, fcap(k)
      if (gbuf(i, k) /= bbuf(k)(i:i)) then
         call fail(label // ': buffer byte ' // itoa(i) // ': ' // itoa(ichar(gbuf(i, k))) // ' ' // &
                   itoa(ichar(bbuf(k)(i:i))))
         do n = 1_int32, fcap(k) ! (resynchronised: later failures are new ones)
            bbuf(k)(n:n) = gbuf(n, k)
         enddo
         exit
      endif
   enddo
   max_len = max(max_len, cstr_len(gbuf(1:fcap(k), k)))
   contains
      subroutine cmp_text(g, ng, b)
      !< A resizable text.
      character(kind=c_char), intent(in) :: g(:) !< Dear ImGui's.
      integer(int32),         intent(in) :: ng   !< Its length.
      character(len=*),       intent(in) :: b    !< B's.
      integer(int32)                     :: j    !< Counter.

      if (ng /= len(b, kind=int32)) then
         call fail(label // ': text length (Dear, B) ' // itoa(ng) // ' ' // itoa(len(b, kind=int32)))
         return
      endif
      do j = 1_int32, ng
         if (g(j) /= b(j:j)) then
            call fail(label // ': text byte ' // itoa(j))
            return
         endif
      enddo
      endsubroutine cmp_text
   endsubroutine check_buffer

   subroutine check_state(label)
   !< The edit state, when the last item owns it on one side: owned on both, and Dear ImGui's `ImGuiInputTextState`
   !< and its stb state against B's.
   character(len=*), intent(in) :: label !< Label.
   integer(c_int8_t), pointer   :: s(:)  !< Dear ImGui's state's bytes.
   integer(c_int8_t), pointer   :: t(:)  !< Its stb state's bytes.
   character(kind=c_char), pointer :: txt(:) !< A text.
   type(c_ptr)                  :: sp    !< Dear ImGui's state.
   integer(int32)               :: id, n, i, k, flags !< Item, length, counters, flags.
   logical                      :: owned !< B's state is the item's.

   id = ctx%last_item_id
   sp = igGetInputTextState(int(id, c_int))
   owned = ui_input_text_state_active(ctx, id)
   if (c_associated(sp) .neqv. owned) then
      call fail(label // ': edit state owned (Dear, B) ' // ltoa(c_associated(sp)) // ' ' // ltoa(owned))
      return
   endif
   if (.not. owned) return
   nstates = nstates + 1_int32
   call c_f_pointer(sp, s, [128])
   call c_f_pointer(transfer(s(9:16), sp), t, [2628])
   associate(st => ctx%input_text_state)
   flags = i32(s, 16)
   if (flags /= st%flags) call fail(label // ': state flags ' // itoa(flags) // ' ' // itoa(st%flags))
   n = i32(s, 24)
   if (n /= st%text_len) call fail(label // ': state text length ' // itoa(n) // ' ' // itoa(st%text_len))
   if (iand(flags, int(ImGuiInputTextFlags_ReadOnly, int32)) == 0_int32 .and. n == st%text_len .and. n > 0_int32) then
      call c_f_pointer(transfer(s(49:56), sp), txt, [n])
      do i = 1_int32, n
         if (txt(i) /= st%text(i:i)) then
            call fail(label // ': state text byte ' // itoa(i))
            exit
         endif
      enddo
   endif
   n = i32(s, 56) - 1_int32
   if (n /= st%revert_len) then
      call fail(label // ': text to revert to, length ' // itoa(n) // ' ' // itoa(st%revert_len))
   elseif (n > 0_int32) then
      call c_f_pointer(transfer(s(65:72), sp), txt, [n])
      do i = 1_int32, n
         if (txt(i) /= st%revert(i:i)) then
            call fail(label // ': text to revert to, byte ' // itoa(i))
            exit
         endif
      enddo
   endif
   if (iand(flags, int(ImGuiInputTextFlags_CallbackResize, int32)) == 0_int32 .and. i32(s, 88) /= st%buf_capacity) &
      call fail(label // ': buffer capacity')
   call cmp_f(label // ': scroll x', s, 92, st%scroll(1))
   call cmp_f(label // ': scroll y', s, 96, st%scroll(2))
   if (i32(s, 100) /= st%line_count) call fail(label // ': line count ' // itoa(i32(s, 100)) // ' ' // itoa(st%line_count))
   call cmp_f(label // ': wrap width', s, 104, st%wrap_width)
   call cmp_f(label // ': cursor blink timer', s, 108, st%cursor_anim)
   call cmp_b(label // ': cursor follow', s, 112, st%cursor_follow)
   call cmp_b(label // ': cursor centre', s, 113, st%cursor_center_y)
   call cmp_b(label // ': select-all mouse lock', s, 114, st%selected_all_mouse_lock)
   call cmp_b(label // ': edited before', s, 115, st%edited_before)
   call cmp_b(label // ': edited this frame', s, 116, st%edited_this_frame)
   call cmp_b(label // ': validated this frame', s, 117, st%validated_this_frame)
   call cmp_b(label // ': reload wanted', s, 118, st%want_reload_user_buf)
   if (int(s(120), int32) /= st%last_move_dir) call fail(label // ': last move direction')
   ! stb
   if (i32(t, 0) /= st%cursor .or. i32(t, 4) /= st%select_start .or. i32(t, 8) /= st%select_end) &
      call fail(label // ': cursor, selection (Dear, B) ' // itoa(i32(t, 0)) // ' ' // itoa(i32(t, 4)) // ' ' // &
                itoa(i32(t, 8)) // ' / ' // itoa(st%cursor) // ' ' // itoa(st%select_start) // ' ' // itoa(st%select_end))
   if (st%select_start /= st%select_end) nsel = nsel + 1_int32
   if (st%scroll(1) /= 0.0_c_float .or. st%scroll(2) /= 0.0_c_float) nscroll = nscroll + 1_int32
   if (int(t(13), int32) /= st%insert_mode) call fail(label // ': insert mode')
   if (i32(t, 16) /= st%row_count_per_page) call fail(label // ': rows per page')
   call cmp_b(label // ': has preferred x', t, 22, st%has_preferred_x)
   call cmp_b(label // ': single line', t, 23, st%single_line)
   call cmp_f(label // ': preferred x', t, 28, st%preferred_x)
   associate(u => st%undo)
   if (i16(t, 32 + 2584) /= u%undo_point .or. i16(t, 32 + 2586) /= u%redo_point .or. &
       i32(t, 32 + 2588) /= u%undo_char_point .or. i32(t, 32 + 2592) /= u%redo_char_point) then
      call fail(label // ': undo points (Dear, B) ' // itoa(i16(t, 32 + 2584)) // ' ' // itoa(i16(t, 32 + 2586)) // ' ' // &
                itoa(i32(t, 32 + 2588)) // ' ' // itoa(i32(t, 32 + 2592)) // ' / ' // itoa(u%undo_point) // ' ' // &
                itoa(u%redo_point) // ' ' // itoa(u%undo_char_point) // ' ' // itoa(u%redo_char_point))
   else
      if (u%undo_point > 0_int32) nundo = nundo + 1_int32
      if (u%undo_point + TE_UNDO_STATE_COUNT - u%redo_point >= TE_UNDO_STATE_COUNT - 1_int32) nfull_undo = nfull_undo + 1_int32
      if (u%redo_point < TE_UNDO_STATE_COUNT) nredo = nredo + 1_int32
      do k = 0_int32, TE_UNDO_STATE_COUNT - 1_int32
         if (k >= u%undo_point .and. k < u%redo_point) cycle
         if (i32(t, 32 + 16 * k) /= u%rec_where(k) .or. i32(t, 36 + 16 * k) /= u%rec_insert(k) .or. &
             i32(t, 40 + 16 * k) /= u%rec_delete(k) .or. i32(t, 44 + 16 * k) /= u%rec_storage(k)) then
            call fail(label // ': undo record ' // itoa(k))
            exit
         endif
      enddo
      do k = 0_int32, TE_UNDO_CHAR_COUNT - 1_int32
         if (k >= u%undo_char_point .and. k < u%redo_char_point) cycle
         if (int(t(32 + 1584 + k + 1), int32) /= ichar(u%chars(k + 1:k + 1), int32) - &
             merge(256_int32, 0_int32, ichar(u%chars(k + 1:k + 1), int32) > 127_int32)) then
            call fail(label // ': undo byte ' // itoa(k))
            exit
         endif
      enddo
   endif
   endassociate
   endassociate
   endsubroutine check_state

   subroutine cmp_f(what, b, off, v)
   !< A float at a byte offset against B's, to the bit.
   character(len=*),  intent(in) :: what   !< What.
   integer(c_int8_t), intent(in) :: b(:)   !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   real(c_float),     intent(in) :: v      !< B's value.
   real(c_float)                 :: d      !< Dear ImGui's.

   d = transfer(b(off + 1:off + 4), d)
   if (transfer(d, 0_int32) /= transfer(v, 0_int32)) call fail(what // ' ' // ftoa(d) // ' ' // ftoa(v))
   endsubroutine cmp_f

   subroutine cmp_b(what, b, off, v)
   !< A bool at a byte offset against B's.
   character(len=*),  intent(in) :: what !< What.
   integer(c_int8_t), intent(in) :: b(:) !< Bytes.
   integer(int32),    intent(in) :: off  !< Offset.
   logical,           intent(in) :: v    !< B's value.

   if ((b(off + 1) /= 0_c_int8_t) .neqv. v) call fail(what)
   endsubroutine cmp_b

   function i32(b, off) result(v)
   !< A 32-bit integer at a byte offset.
   integer(c_int8_t), intent(in) :: b(:) !< Bytes.
   integer(int32),    intent(in) :: off  !< Offset.
   integer(int32)                :: v    !< Value.

   v = transfer(b(off + 1:off + 4), v)
   endfunction i32

   function i16(b, off) result(v)
   !< A 16-bit integer at a byte offset.
   integer(c_int8_t), intent(in) :: b(:) !< Bytes.
   integer(int32),    intent(in) :: off  !< Offset.
   integer(int32)                :: v    !< Value.
   integer(c_int16_t)            :: h    !< As read.

   h = transfer(b(off + 1:off + 2), h)
   v = int(h, int32)
   endfunction i16

   ! helpers

   subroutine utf8_next(text, i, c, n)
   !< The code point at byte i of UTF-8 text and its bytes (well-formed text).
   character(len=*), intent(in)  :: text !< Text.
   integer(int32),   intent(in)  :: i    !< Byte.
   integer(int32),   intent(out) :: c    !< Code point.
   integer(int32),   intent(out) :: n    !< Bytes.
   integer(int32)                :: b, k !< Lead byte, counter.

   b = ichar(text(i:i), int32)
   if (b < 128_int32) then
      c = b
      n = 1_int32
      return
   elseif (b < 224_int32) then
      c = iand(b, 31_int32)
      n = 2_int32
   elseif (b < 240_int32) then
      c = iand(b, 15_int32)
      n = 3_int32
   else
      c = iand(b, 7_int32)
      n = 4_int32
   endif
   do k = 1_int32, n - 1_int32
      c = ior(ishft(c, 6), iand(ichar(text(i + k:i + k), int32), 63_int32))
   enddo
   endsubroutine utf8_next

   function cstr_len(s) result(n)
   !< The length of a NUL-terminated C string.
   character(kind=c_char), intent(in) :: s(:) !< String.
   integer(int32)                     :: n    !< Length.

   n = 0_int32
   do while (n < size(s, kind=int32))
      if (s(n + 1) == c_null_char) exit
      n = n + 1_int32
   enddo
   endfunction cstr_len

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
   if (index(msg, 'pixels over') > 0) then
      npix_fail = npix_fail + 1_int32
      if (npix_fail > 5_int32) return
   endif
   if (nprint < 60_int32) write(output_unit, '(2A)') 'figure_test_ui_text: FAIL ', msg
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

   pure function ltoa(l) result(s)
   !< A logical as text.
   logical, intent(in)           :: l !< Value.
   character(len=:), allocatable :: s !< Text.

   if (l) then
      s = 'T'
   else
      s = 'F'
   endif
   endfunction ltoa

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
endmodule figure_test_ui_text_state

program figure_test_ui_text
!< figure_test_ui_text, the Fortran core's text fields against Dear ImGui's: editing, behaviour and pictures.
!<
!< szaghi/figure#15 P20: see figure_test_ui_text_state.
use figure_test_ui_text_state, only : run

implicit none

call run()
endprogram figure_test_ui_text
