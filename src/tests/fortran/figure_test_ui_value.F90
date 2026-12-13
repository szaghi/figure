!< figure_test_ui_value_state, figure_test_ui_value's state and checks (its frame hook is a module procedure).
module figure_test_ui_value_state
!< figure_test_ui_value_state, figure_test_ui_value's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P19, Implementation B's value widgets (figure_ui_widgets_value) against Dear ImGui's. A headless
!< application runs frames; before each frame the same scripted input events are queued to Dear ImGui's IO and to B's
!< context, and the same UI is built on both sides: a window of sliders (`SliderFloat` linear, logarithmic, across
!< zero, without rounding, read-only by flag and by item flag, mixed value; `SliderInt`, one without input and always
!< clamped; `SliderScalar` of `S64` and of `Double`, linear and logarithmic, the default format; `SliderFloat2`/`3`/`4`
!< and `SliderInt2`/`3`/`4`, colour markers on some; `SliderAngle`; `VSliderFloat`, `VSliderInt`, `VSliderScalar`
!< linear and logarithmic) and a window of drags (`DragFloat` unbounded, clamped, read-only, mixed; `DragInt`;
!< `DragScalar` of `S64` without bounds, of `Double` logarithmic, of `Float` at the default speed; `DragInt` wrapping
!< around; `DragFloat2`/`3`/`4`, `DragInt2`/`3`/`4`, `DragScalarN` of `Double`; `DragFloatRange2`, `DragIntRange2`
!< with a second format), B's typed forms called with their defaults where Dear ImGui's get them explicitly. The
!< mouse hovers them, clicks the sliders at many positions (on the grab too), drags sliders and drags by steps of
!< various lengths, past the frames and the bounds, with Shift and Alt held, cancels edits with the right button.
!<
!< On every frame and after every widget the two sides' return values are compared, the program's variables to the
!< bit (every value of both windows), the item status queries (`IsItemHovered`, `IsItemActive`, `IsItemActivated`,
!< `IsItemDeactivated`, `IsItemDeactivatedAfterEdit`, `IsItemEdited`, `IsItemFocused`, `IsItemVisible`), the item's
!< rectangle and the active ID. After each frame's `Render` Dear ImGui's draw data are compared with B's frame list by
!< list: commands (clip rectangle to the bit, texture, offsets, counts), indices, every vertex's position and colour to
!< the bit and its texture coordinates mapped to texels through each atlas's rectangles to 1e-3 texel; then both frames
!< are drawn by figure_render_cpu and no pixel's channel may differ by more than 2. FIGURE_TEST_UI_VALUE_DUMP=dir
!< writes the pictures of failing frames (and every tenth).
!<
!< The characters are loaded in an order (`GLYPHS`: a `~` before the `8`) that keeps the digits off the left border of
!< Dear ImGui's atlas texture: a glyph packed at x = 0 has no padding column on its left there (B's has one), so the
!< CPU renderer's bilinear sampling of its left edge differs (by up to 11 levels on 2 pixels per `8` in the natural
!< order), an atlas layout residual unrelated to the widgets (the draw lists are identical). The glyphs at x = 0 are
!< then `h`, `O`, `~` and `*`: `O` (in `ItemRO`, `DragRO`) stays within the threshold, the others are not shown.
!<
!< Then the text input (P20, `TempInputText`, `TempInputScalar`): Ctrl+click on sliders (linear, logarithmic, `S32`,
!< `S64`, `Double`, a component of `SliderFloat3` and `SliderInt4`, `SliderAngle`, mixed, read-only by flag, where the
!< text is edited, and by item flag, where it is not, with `NoInput`, where the click is a slider's, a vertical
!< slider's, which has none, reversed bounds clamped), double clicks on drags (clamped by `AlwaysClamp`, by
!< `ClampZeroRange` alone, which does not clamp, unbounded `S64`, logarithmic, wrapping, a range's ends, a component of
!< `DragScalarN`, mixed, reversed bounds, `LiveEditOnInputScalar` on `Speed0`); numbers typed, invalid text, blanks around, Enter,
!< Escape, a click away, a click on a drag after the field and on one before it (the field's text kept by the
!< deactivation hook, `InputTextDeactivatedState`, and applied by the field as it is deactivated). With
!< the text fields, `io.WantTextInput` and, when the item owns it, the edit state (`ImGuiInputTextState`: text,
!< cursor, selection, undo state) are compared too.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_int, c_int16_t, &
                                        c_int32_t, c_int64_t, c_int8_t, c_loc, c_null_char, c_null_funptr, c_null_ptr, &
                                        c_ptr, c_double
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real32, real64
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : im_vec2, im_vec4, igBegin, igCalcTextSize, igEnd, igGetDrawListSharedData, igGetFont,       &
                          igGetFontSize, igGetIO_Nil, igGetStyleColorVec4, igSameLine, igSetNextWindowPos,           &
                          igSetNextWindowSize, igSliderFloat, igSliderFloat2, igSliderFloat3, igSliderFloat4,        &
                          igSliderInt, igSliderInt2, igSliderInt3, igSliderInt4, igSliderScalar, igSliderScalarN,     &
                          igSliderAngle, igVSliderFloat, igVSliderInt, igVSliderScalar, igDragFloat, igDragFloat2,   &
                          igDragFloat3, igDragFloat4, igDragInt, igDragInt2, igDragInt3, igDragInt4, igDragScalar,    &
                          igDragScalarN, igDragFloatRange2, igDragIntRange2, igIsItemHovered, igIsItemActive,        &
                          igIsItemActivated, igIsItemDeactivated, igIsItemDeactivatedAfterEdit, igIsItemEdited,      &
                          igIsItemFocused, igIsItemVisible, igGetItemRectMin, igGetItemRectMax, igPushItemFlag,      &
                          igPopItemFlag, igGetItemID
use figure_cimgui_core, only : igGetActiveID
use figure_cimgui_enums, only : ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings, ImGuiCond_FirstUseEver, &
                                ImGuiCol_COUNT, ImGuiItemFlags_MixedValue, ImGuiMod_Shift, ImGuiMod_Alt, ImGuiMod_Ctrl, &
                                ImGuiItemFlags_LiveEditOnInputScalar, ImGuiKey_Enter, ImGuiKey_Escape,                &
                                ImGuiKey_Backspace, ImGuiInputTextFlags_ReadOnly, ImGuiInputTextFlags_CallbackResize
use figure_cimgui_core_enums, only : ImGuiItemFlags_ReadOnly
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_key, io_add_char
use figure_ui_layout, only : ui_same_line
use figure_ui_render, only : ui_render, ui_set_font
use figure_ui_scalar, only : UI_SLIDER_FLAGS_LOGARITHMIC, UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT, UI_SLIDER_FLAGS_NO_INPUT, &
                             UI_SLIDER_FLAGS_WRAP_AROUND, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE, UI_SLIDER_FLAGS_ALWAYS_CLAMP, &
                             UI_SLIDER_FLAGS_READ_ONLY
use figure_ui_scalar_format, only : UI_DATA_TYPE_S32, UI_DATA_TYPE_S64, UI_DATA_TYPE_FLOAT, UI_DATA_TYPE_DOUBLE
use figure_ui_style, only : style_default_theme
use figure_ui_textedit, only : TE_UNDO_STATE_COUNT, TE_UNDO_CHAR_COUNT
use figure_ui_widgets_text, only : ui_input_text_state_active
use figure_ui_widgets_value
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

   function igGetInputTextState(id) result(res) bind(C, name='igGetInputTextState')
   !< ImGui::GetInputTextState, imgui_internal.h.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: id  !< C `ImGuiID`.
   type(c_ptr)           :: res !< C `ImGuiInputTextState*`.
   endfunction igGetInputTextState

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
integer(int32), parameter :: MAXREC = 96_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: MAXEV = 8192_int32      !< Scripted events.
integer(int32), parameter :: NV = 48_int32           !< Values of each kind.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: OI_MACOSX = 92_int32, OI_BLINK = 94_int32, OI_KEEP_ACTIVE = 95_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: EV_POS = 1_int32, EV_DOWN = 2_int32, EV_UP = 3_int32, EV_KDOWN = 4_int32, EV_KUP = 5_int32, &
                             EV_CHAR = 6_int32 !< Event kinds: mouse move, button down, up, key down, up, a character.
integer(int32), parameter :: KEY_NONE = 0_int32      !< No modifier held in a drag.
integer(int32), parameter :: FLOG = UI_SLIDER_FLAGS_LOGARITHMIC       !< Logarithmic.
integer(int32), parameter :: FRO = UI_SLIDER_FLAGS_READ_ONLY          !< Read-only (internal flag).
integer(int32), parameter :: FCLAMP = UI_SLIDER_FLAGS_ALWAYS_CLAMP    !< Always clamp.
integer(int32), parameter :: FMARK = UI_SLIDER_FLAGS_COLOR_MARKERS    !< Colour markers.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ01234567~89 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}@$^' !< The characters the UI uses, loaded before the frames.

type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
type(c_ptr)                :: io_ptr            !< Dear ImGui's IO.
integer(c_int8_t), pointer :: io_raw(:)         !< IO bytes.
type(c_ptr)                :: dfont             !< Dear ImGui's font.
logical                    :: armed = .false.   !< The hook compares this frame.
integer(int32)             :: nfail = 0_int32   !< Failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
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
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's frame, or a group's rect).
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
! the values: Dear ImGui's (g*) and B's (b*), equal at the start
real(c_float),  target     :: gf(NV), bf(NV)    !< Floats.
integer(c_int), target     :: gi(NV), bi(NV)    !< Ints.
integer(int64), target     :: gl(NV), bl(NV)    !< S64.
real(c_double), target     :: gd(NV), bd(NV)    !< Doubles.
integer(int64), target     :: lo64, hi64        !< S64 bounds (Dear ImGui's pointers).
real(c_double), target     :: lod, hid          !< Double bounds.
real(c_float),  target     :: lof, hif          !< Float bounds.
character(kind=c_char, len=16), target :: cfmt  !< A C format (Dear ImGui's pointer).
character(kind=c_char, len=16), target :: cfmt2 !< A second one.
! the script
integer(int32)             :: nev = 0_int32     !< Events.
integer(int32)             :: ev_f(MAXEV)       !< Their frames.
integer(int32)             :: ev_k(MAXEV)       !< Their kinds.
integer(int32)             :: ev_b(MAXEV)       !< Their button or key.
real(c_float)              :: ev_x(MAXEV), ev_y(MAXEV) !< Their positions.
integer(int32)             :: fcur = 0_int32    !< The script's next frame.
integer(int32)             :: nf = 1000000_int32 !< Frames (set when the script is built).
real(c_float)              :: px = 0.0_c_float, py = 0.0_c_float !< The script's mouse.
real(c_float)              :: lpx = -1000.0_c_float, lpy = -1000.0_c_float !< The last press's position.
integer(int32)             :: lpf = -1000_int32 !< Its frame.
! counters (B's, the two sides agreeing)
integer(int32)             :: nchanged = 0_int32 !< Widgets returning true.
integer(int32)             :: nactivated = 0_int32 !< Items activated.
integer(int32)             :: ndeact_edit = 0_int32 !< Items deactivated after an edit.
integer(int32)             :: nhovered = 0_int32 !< Items hovered.
integer(int32)             :: nhover_frames = 0_int32 !< Frames with an item hovered.
integer(int32)             :: nactive_frames = 0_int32 !< Frames with an item active.
integer(int32)             :: nwidgets = 0_int32 !< Widgets compared.
! the text input (P20)
integer(int32)             :: ntemp_frames = 0_int32 !< Frames with a widget's text input active.
integer(int32)             :: ntemp_open = 0_int32 !< Text inputs opened.
integer(int32)             :: nwant_text = 0_int32 !< Frames wanting text input.
integer(int32)             :: nstates = 0_int32 !< Edit states compared.
integer(int32)             :: nsel = 0_int32    !< Edit states with a selection.
integer(int32)             :: last_temp = 0_int32 !< The text input's widget last frame.
character(len=1024)        :: opened = ''       !< The widgets whose text input opened, in order.
integer(int32)             :: last_opened = 0_int32 !< The last one's ID.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_value: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call setup()
   call init_values()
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
      if (.not. app%next_frame()) error stop 'figure_test_ui_value: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT))
      if (ctx%want_text_input .neqv. rd_bool(io_raw, OI_WANT_TEXT)) call fail('frame ' // itoa(f) // ': io.WantTextInput')
      if (ctx%want_text_input) nwant_text = nwant_text + 1_int32
      call script()
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
      if (ctx%temp_input_id /= 0_int32) then
         ntemp_frames = ntemp_frames + 1_int32
         if (ctx%temp_input_id /= last_temp) ntemp_open = ntemp_open + 1_int32
      endif
      last_temp = ctx%temp_input_id
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   if (.not. app%next_frame()) error stop 'figure_test_ui_value: next_frame returned false headless'
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_value: frames compared ', nframes, ', lists ', &
      nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_value: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_value: events ', nev, ', widgets compared ', &
      nwidgets, ', changed ', nchanged, ', activated ', nactivated, ', deactivated after an edit ', ndeact_edit
   write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_value: items hovered ', nhovered, ', frames hovered ', &
      nhover_frames, ', frames active ', nactive_frames
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_value: text inputs opened ', ntemp_open, &
      ', frames with one ', ntemp_frames, ', wanting text ', nwant_text, ', edit states compared ', nstates
   write(output_unit, '(2A)') 'figure_test_ui_value: text inputs of:', trim(opened)
   write(output_unit, '(A,F7.3,A,I0,A,F7.3,A,I0,A,I0,A,F7.3,A,I0,A,F7.3,A,F7.3,A,F7.3)') 'figure_test_ui_value: typed: Float ', &
      bf(1), ', Int ', bi(1), ', Clamped ', bf(21), ', DragInt ', bi(20), ', DragS64 ', bl(20), ', ZeroC ', bf(44), &
      ', RevD ', bi(41), ', RevS ', bf(43), ', Speed0 ', bf(22), ', Drag ', bf(20)
   ok = nfail == 0_int32 .and. nframes >= nf - 3_int32 .and. nchanged >= 120_int32 .and. nactivated >= 80_int32 .and. &
        ndeact_edit >= 40_int32 .and. nhover_frames >= 100_int32 .and. npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. &
        ntemp_open >= 33_int32 .and. ntemp_frames >= 150_int32 .and. nstates >= 150_int32 .and. &
        bf(1) == 0.75_c_float .and. bi(1) == 15_c_int .and. bf(21) == 0.0_c_float .and. bi(20) == 77_c_int .and. &
        bl(20) == 123456789012_int64 .and. bf(44) == 0.0_c_float .and. bi(41) == 25_c_int .and. bf(43) == 0.0_c_float .and. &
        bf(20) == -4.25_c_float
   write(output_unit, '(A,I0)') 'figure_test_ui_value: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine init_values()
   !< The values, the same on both sides.
   integer(int32) :: k !< Counter.

   do k = 1_int32, NV
      gf(k) = 0.05_c_float * real(k, c_float)
      gi(k) = mod(k * 7_int32, 11_int32)
      gl(k) = int(k, int64) * 13_int64 - 40_int64
      gd(k) = 0.03_c_double * real(k, c_double)
   enddo
   gf(1) = 0.25_c_float
   gf(2) = 1.0_c_float
   gf(3) = 0.0_c_float
   gf(4) = 0.5_c_float
   gf(5) = 0.5_c_float
   gf(6) = 0.3_c_float
   gf(7) = 0.7_c_float
   gf(20) = 1.0_c_float
   gf(21) = 0.5_c_float
   gf(22) = 5.0_c_float
   gf(23) = 2.0_c_float
   gf(24) = 0.2_c_float
   gf(25) = 0.8_c_float
   gf(26) = 3.0_c_float
   gf(40) = 0.3_c_float
   gf(41) = 0.0_c_float
   gf(42) = 1.0_c_float
   gi(1) = 3_c_int
   gi(2) = 40_c_int
   gi(3) = 4_c_int
   gi(20) = 10_c_int
   gi(21) = 7_c_int
   gi(22) = 10_c_int
   gi(23) = 30_c_int
   gi(40) = 2_c_int
   gl(1) = -12_int64
   gl(20) = 1000_int64
   gd(1) = 0.5_c_double
   gd(2) = 1.0_c_double
   gd(20) = 1.0_c_double
   gd(40) = 0.0_c_double
   bf = gf
   bi = gi
   bl = gl
   bd = gd
   endsubroutine init_values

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
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_value: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_value: font size ', ctx%font_size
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

   subroutine compare_lists()
   !< The two frames' lists: count, commands, indices, vertices.
   integer(int32) :: l, c, j, p, q !< List, command, counter, pairs.
   real(c_float)  :: dt(2), bt(2), e !< Texels, difference.
   character(len=64) :: who        !< The list's window.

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
   call get_environment_variable('FIGURE_TEST_UI_VALUE_DUMP', dir, dl)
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

   ! the script: gestures expanded into one event a frame (Dear ImGui trickles its queue: one change a frame)

   subroutine add_ev(k, b, x, y)
   !< An event at the script's frame; the frame advances.
   integer(int32), intent(in) :: k    !< Kind.
   integer(int32), intent(in) :: b    !< Button or key.
   real(c_float),  intent(in) :: x, y !< Position (a move).

   if (nev >= MAXEV) error stop 'figure_test_ui_value: too many events'
   nev = nev + 1_int32
   ev_f(nev) = fcur
   ev_k(nev) = k
   ev_b(nev) = b
   ev_x(nev) = x
   ev_y(nev) = y
   fcur = fcur + 1_int32
   endsubroutine add_ev

   subroutine g_move(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x, y !< Position.

   px = x
   py = y
   call add_ev(EV_POS, 0_int32, x, y)
   endsubroutine g_move

   subroutine g_press(b)
   !< A button press at the mouse (a left press near the last one waits out the double-click time first: a double click
   !< on a drag opens Dear ImGui's text input, P20's).
   integer(int32), intent(in) :: b !< Button.

   if (b == 0_int32) then
      if (abs(px - lpx) < 8.0_c_float .and. abs(py - lpy) < 8.0_c_float .and. fcur - lpf < 24_int32) fcur = lpf + 24_int32
      lpx = px
      lpy = py
      lpf = fcur
   endif
   call add_ev(EV_DOWN, b, px, py)
   endsubroutine g_press

   subroutine g_release(b)
   !< A button release.
   integer(int32), intent(in) :: b !< Button.

   call add_ev(EV_UP, b, px, py)
   endsubroutine g_release

   subroutine g_aim(label, fx, fy)
   !< The mouse to a fraction of a recorded rect.
   character(len=*), intent(in) :: label  !< Item.
   real(c_float),    intent(in) :: fx, fy !< Fractions.
   real(c_float)                :: r(4)   !< Rect.

   r = rect_of(label)
   call g_move(r(1) + (r(3) - r(1)) * fx, r(2) + (r(4) - r(2)) * fy)
   endsubroutine g_aim

   subroutine g_click(label, fx, fy)
   !< Aim, press, release, a frame idle.
   character(len=*), intent(in)           :: label  !< Item.
   real(c_float),    intent(in)           :: fx     !< Fraction of the width.
   real(c_float),    intent(in), optional :: fy     !< Fraction of the height (default 0.5).
   real(c_float)                          :: y      !< Fraction.

   y = 0.5_c_float
   if (present(fy)) y = fy
   call g_aim(label, fx, y)
   call g_press(0_int32)
   call g_release(0_int32)
   fcur = fcur + 1_int32
   endsubroutine g_click

   subroutine g_drag(label, fx, fy, dx, dy, n, key)
   !< Aim, (a modifier down,) press, `n` moves by (dx, dy), release, (the modifier up,) a frame idle.
   character(len=*), intent(in)           :: label  !< Item.
   real(c_float),    intent(in)           :: fx, fy !< Fractions.
   real(c_float),    intent(in)           :: dx, dy !< Step [pixels].
   integer(int32),   intent(in)           :: n      !< Steps.
   integer(int32),   intent(in), optional :: key    !< Modifier held.
   integer(int32)                         :: k, m   !< Counter, modifier.

   m = KEY_NONE
   if (present(key)) m = key
   call g_aim(label, fx, fy)
   if (m /= KEY_NONE) call add_ev(EV_KDOWN, m, px, py)
   call g_press(0_int32)
   do k = 1_int32, n
      call g_move(px + dx, py + dy)
   enddo
   call g_release(0_int32)
   if (m /= KEY_NONE) call add_ev(EV_KUP, m, px, py)
   fcur = fcur + 1_int32
   endsubroutine g_drag

   subroutine g_cancel(label, fx, dx, n)
   !< Aim, press, `n` moves, the right button pressed and released (the edit cancelled), the left released.
   character(len=*), intent(in) :: label !< Item.
   real(c_float),    intent(in) :: fx    !< Fraction of the width.
   real(c_float),    intent(in) :: dx    !< Step [pixels].
   integer(int32),   intent(in) :: n     !< Steps.
   integer(int32)               :: k     !< Counter.

   call g_aim(label, fx, 0.5_c_float)
   call g_press(0_int32)
   do k = 1_int32, n
      call g_move(px + dx, py)
   enddo
   call g_press(1_int32)
   call g_release(1_int32)
   call g_move(px + dx, py)
   call g_release(0_int32)
   fcur = fcur + 1_int32
   endsubroutine g_cancel

   subroutine g_temp_edit(label, fx, how, text, done)
   !< The text input of a widget opened (`how`: `C` Ctrl+click, `D` a double click), `text` typed over its text, then
   !< `done`: Enter (`E`), Escape (`X`), a click away (`A`), or nothing (` `: the caller goes on).
   character(len=*), intent(in) :: label !< Widget.
   real(c_float),    intent(in) :: fx    !< Fraction of its width.
   character(len=1), intent(in) :: how   !< Opened by.
   character(len=*), intent(in) :: text  !< Text typed.
   character(len=1), intent(in) :: done  !< Validation.

   call g_aim(label, fx, 0.5_c_float)
   if (how == 'C') then
      call add_ev(EV_KDOWN, ImGuiMod_Ctrl, px, py)
      call g_press(0_int32)
      call g_release(0_int32)
      call add_ev(EV_KUP, ImGuiMod_Ctrl, px, py)
   else
      call g_press(0_int32)
      call g_release(0_int32)
      call add_ev(EV_DOWN, 0_int32, px, py)
      call add_ev(EV_UP, 0_int32, px, py)
      lpf = fcur
   endif
   fcur = fcur + 2_int32
   call g_type(text)
   select case (done)
   case ('E')
      call g_key(ImGuiKey_Enter)
      fcur = fcur + 3_int32
   case ('X')
      call g_key(ImGuiKey_Escape)
      fcur = fcur + 3_int32
   case ('A')
      call g_away()
   endselect
   endsubroutine g_temp_edit

   subroutine g_type(text)
   !< ASCII text typed, a character a frame.
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: i    !< Position.

   do i = 1_int32, len(text, kind=int32)
      call add_ev(EV_CHAR, iachar(text(i:i), int32), px, py)
   enddo
   endsubroutine g_type

   subroutine g_key(key)
   !< A key pressed and released.
   integer(int32), intent(in) :: key !< Key.

   call add_ev(EV_KDOWN, key, px, py)
   call add_ev(EV_KUP, key, px, py)
   endsubroutine g_key

   subroutine g_away()
   !< A click on the drags' window background below its last widget (the active field deactivated).
   real(c_float) :: r(4) !< The last drag's rect.

   r = rect_of('RevS')
   call g_move(r(1) + 4.0_c_float, r(4) + 12.0_c_float)
   call g_press(0_int32)
   call g_release(0_int32)
   fcur = fcur + 24_int32
   endsubroutine g_away

   subroutine build_script()
   !< The gestures, from the rects recorded on the first frames.
   integer(int32) :: k !< Counter.

   fcur = 5_int32
   ! sliders: hovered, clicked at many positions (on the grab too), dragged past the frame, cancelled
   call g_aim('Float', 0.3_c_float, 0.5_c_float)
   fcur = fcur + 2_int32
   do k = 0_int32, 10_int32
      call g_click('Float', 0.01_c_float + 0.097_c_float * real(k, c_float))
   enddo
   call g_click('Float', 0.999_c_float)
   call g_drag('Float', 0.975_c_float, 0.5_c_float, -7.0_c_float, 0.0_c_float, 12_int32)
   call g_drag('Float', 0.5_c_float, 0.3_c_float, -45.0_c_float, 3.0_c_float, 8_int32)
   call g_drag('Float', 0.1_c_float, 0.6_c_float, 60.0_c_float, -2.0_c_float, 7_int32)
   call g_cancel('Float', 0.2_c_float, 9.0_c_float, 5_int32)
   do k = 0_int32, 8_int32
      call g_click('Log##f', 0.005_c_float + 0.124_c_float * real(k, c_float))
   enddo
   call g_drag('Log##f', 0.3_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 10_int32)
   call g_click('Cross##f', 0.3_c_float)
   call g_click('Cross##f', 0.48_c_float)
   call g_click('Cross##f', 0.5_c_float)
   call g_click('Cross##f', 0.53_c_float)
   call g_click('Cross##f', 0.81_c_float)
   call g_drag('Cross##f', 0.4_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 12_int32)
   do k = 0_int32, 6_int32
      call g_click('Int', 0.03_c_float + 0.155_c_float * real(k, c_float))
   enddo
   call g_drag('Int', 0.1_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 20_int32)
   call g_click('Player', 0.62_c_float)
   call g_drag('Player', 0.2_c_float, 0.5_c_float, 25.0_c_float, 0.0_c_float, 12_int32)
   call g_click('S64', 0.17_c_float)
   call g_click('S64', 0.83_c_float)
   call g_drag('S64', 0.4_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 9_int32)
   call g_click('Double', 0.33_c_float)
   call g_drag('Double', 0.33_c_float, 0.5_c_float, 1.5_c_float, 0.0_c_float, 10_int32)
   call g_click('LogD', 0.05_c_float)
   call g_click('LogD', 0.6_c_float)
   call g_click('LogD', 0.97_c_float)
   call g_click('Read-only', 0.8_c_float)
   call g_drag('Read-only', 0.3_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 6_int32)
   call g_drag('NoRound', 0.2_c_float, 0.5_c_float, 3.3_c_float, 0.0_c_float, 9_int32)
   call g_click('Float2', 0.1_c_float)
   call g_click('Float2', 0.55_c_float)
   call g_drag('Float2', 0.3_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 6_int32)
   call g_click('Float3', 0.2_c_float)
   call g_click('Float3', 0.45_c_float)
   call g_click('Float3', 0.66_c_float)
   call g_click('Float4', 0.05_c_float)
   call g_click('Float4', 0.31_c_float)
   call g_click('Float4', 0.49_c_float)
   call g_click('Float4', 0.62_c_float)
   call g_click('Int2', 0.3_c_float)
   call g_click('Int2', 0.6_c_float)
   call g_click('Int3', 0.12_c_float)
   call g_drag('Int3', 0.4_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 8_int32)
   call g_click('Int4', 0.08_c_float)
   call g_click('Int4', 0.4_c_float)
   call g_click('Int4', 0.64_c_float)
   call g_click('Angle', 0.25_c_float)
   call g_click('Angle', 0.71_c_float)
   call g_drag('Angle', 0.5_c_float, 0.5_c_float, -4.0_c_float, 0.0_c_float, 8_int32)
   call g_click('Mixed', 0.4_c_float)
   call g_click('ItemRO', 0.9_c_float)
   call g_drag('ItemRO', 0.2_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 5_int32)
   call g_click('##V1', 0.5_c_float, 0.1_c_float)
   call g_click('##V1', 0.5_c_float, 0.75_c_float)
   call g_drag('##V1', 0.5_c_float, 0.5_c_float, 0.0_c_float, -6.0_c_float, 10_int32)
   call g_click('##V2', 0.5_c_float, 0.2_c_float)
   call g_drag('##V2', 0.5_c_float, 0.9_c_float, 1.0_c_float, -9.0_c_float, 12_int32)
   call g_click('##V3', 0.4_c_float, 0.3_c_float)
   call g_drag('##V3', 0.4_c_float, 0.3_c_float, 0.0_c_float, 7.0_c_float, 10_int32)
   call g_click('V4', 0.3_c_float, 0.15_c_float)
   call g_click('V4', 0.3_c_float, 0.6_c_float)
   call g_cancel('##V1', 0.5_c_float, 2.0_c_float, 4_int32)
   ! drags: small steps (the threshold), long ones, Shift and Alt, clamps and limits, wrap-around, components, ranges
   call g_drag('Drag', 0.5_c_float, 0.5_c_float, 1.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('Drag', 0.3_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('Drag', 0.6_c_float, 0.5_c_float, -3.0_c_float, 1.0_c_float, 10_int32, ImGuiMod_Shift)
   call g_drag('Drag', 0.4_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 10_int32, ImGuiMod_Alt)
   call g_click('Drag', 0.9_c_float)
   call g_drag('Clamped', 0.5_c_float, 0.5_c_float, 10.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('Clamped', 0.5_c_float, 0.5_c_float, -12.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('Clamped', 0.7_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 6_int32, ImGuiMod_Shift)
   call g_drag('DragInt', 0.5_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('DragInt', 0.4_c_float, 0.5_c_float, -1.0_c_float, 0.0_c_float, 9_int32)
   call g_drag('DragS64', 0.5_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('DragS64', 0.3_c_float, 0.5_c_float, -9.0_c_float, 0.0_c_float, 8_int32, ImGuiMod_Shift)
   call g_drag('DragLog', 0.5_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 12_int32)
   call g_drag('DragLog', 0.6_c_float, 0.5_c_float, -11.0_c_float, 0.0_c_float, 14_int32)
   call g_drag('Speed0', 0.5_c_float, 0.5_c_float, 7.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('DragRO', 0.5_c_float, 0.5_c_float, 7.0_c_float, 0.0_c_float, 6_int32)
   call g_drag('Wrap', 0.5_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 20_int32)
   call g_drag('Wrap', 0.3_c_float, 0.5_c_float, -5.0_c_float, 0.0_c_float, 12_int32)
   call g_drag('Drag2', 0.2_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('Drag2', 0.7_c_float, 0.5_c_float, -2.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('Drag3', 0.5_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('Drag4', 0.6_c_float, 0.5_c_float, 1.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('DInt2', 0.2_c_float, 0.5_c_float, 2.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('DInt3', 0.15_c_float, 0.5_c_float, -4.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('DInt4', 0.55_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 8_int32)
   call g_drag('Range', 0.15_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 20_int32)
   call g_drag('Range', 0.5_c_float, 0.5_c_float, -6.0_c_float, 0.0_c_float, 22_int32)
   call g_drag('Range', 0.5_c_float, 0.5_c_float, 9.0_c_float, 0.0_c_float, 20_int32)
   call g_drag('IRange', 0.2_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 20_int32)
   call g_drag('IRange', 0.55_c_float, 0.5_c_float, -7.0_c_float, 0.0_c_float, 20_int32)
   ! the ranges' ends both at 0: the start's bounds meet at 0, read-only (`IRange`, without `AlwaysClamp`, would be
   ! unbounded were it not: 0 to 0 without `ClampZeroRange`), then apart again
   call g_drag('Range', 0.15_c_float, 0.5_c_float, -10.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('Range', 0.5_c_float, 0.5_c_float, -10.0_c_float, 0.0_c_float, 15_int32)
   call g_drag('Range', 0.15_c_float, 0.5_c_float, 5.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('Range', 0.5_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('IRange', 0.2_c_float, 0.5_c_float, -10.0_c_float, 0.0_c_float, 25_int32)
   call g_drag('IRange', 0.55_c_float, 0.5_c_float, -10.0_c_float, 0.0_c_float, 25_int32)
   call g_drag('IRange', 0.2_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 10_int32)
   call g_drag('IRange', 0.55_c_float, 0.5_c_float, 6.0_c_float, 0.0_c_float, 10_int32)
   call g_cancel('Drag', 0.5_c_float, 6.0_c_float, 6_int32)
   call g_drag('DragD3', 0.1_c_float, 0.5_c_float, 3.0_c_float, 0.0_c_float, 7_int32)
   call g_drag('DragD3', 0.75_c_float, 0.5_c_float, -3.0_c_float, 0.0_c_float, 7_int32, ImGuiMod_Alt)
   call g_drag('MixedD', 0.5_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 6_int32)
   call g_drag('Zero', 0.5_c_float, 0.5_c_float, 4.0_c_float, 0.0_c_float, 6_int32)
   ! the text input (P20): Ctrl+click on sliders, double clicks on drags; typed, validated, reverted, deactivated
   call g_temp_edit('Float', 0.9_c_float, 'C', '0.75', 'E')
   call g_temp_edit('Int', 0.5_c_float, 'C', '15', 'E')
   call g_temp_edit('Player', 0.3_c_float, 'C', '', ' ')
   call g_temp_edit('Log##f', 0.4_c_float, 'C', '5e2', 'A')
   call g_temp_edit('S64', 0.5_c_float, 'C', '-999999', 'X')
   call g_temp_edit('Double', 0.5_c_float, 'C', 'abc', 'E')
   call g_temp_edit('LogD', 0.5_c_float, 'C', '  2.5  ', 'E')
   call g_temp_edit('Float3', 0.45_c_float, 'C', '0.5', 'E')
   call g_temp_edit('Int4', 0.64_c_float, 'C', '300', 'E')
   call g_temp_edit('Angle', 0.5_c_float, 'C', '45', 'E')
   call g_temp_edit('Mixed', 0.5_c_float, 'C', '0.2', 'E')
   call g_temp_edit('ItemRO', 0.5_c_float, 'C', '7', 'E')
   call g_temp_edit('Read-only', 0.5_c_float, 'C', '0.9', 'E')
   call g_temp_edit('NoRound', 0.5_c_float, 'C', '0.123456', 'A')
   call g_temp_edit('##V1', 0.5_c_float, 'C', '', ' ')
   call g_temp_edit('RevS', 0.5_c_float, 'C', '7', 'E')
   call g_temp_edit('RevS', 0.5_c_float, 'C', '-3', 'E')
   call g_temp_edit('Drag', 0.5_c_float, 'D', '1.5', 'E')
   call g_temp_edit('Clamped', 0.5_c_float, 'D', '5', 'E')
   call g_temp_edit('Clamped', 0.5_c_float, 'D', '-3', 'E')
   call g_temp_edit('DragInt', 0.5_c_float, 'D', '500', 'E')
   call g_temp_edit('DragS64', 0.5_c_float, 'D', '123456789012', 'E')
   call g_temp_edit('DragLog', 0.5_c_float, 'C', '1000', 'E')
   call g_temp_edit('Wrap', 0.5_c_float, 'D', '12', 'E')
   call g_temp_edit('Range', 0.15_c_float, 'D', '0.9', 'E')
   call g_temp_edit('IRange', 0.55_c_float, 'D', '70', 'E')
   call g_temp_edit('Zero', 0.5_c_float, 'D', '3', 'E')
   call g_temp_edit('DragD3', 0.75_c_float, 'D', '1e-5', 'E')
   call g_temp_edit('MixedD', 0.5_c_float, 'D', '2', 'E')
   call g_temp_edit('ZeroC', 0.5_c_float, 'D', '4', 'E')
   call g_temp_edit('RevD', 0.5_c_float, 'D', '25', 'E')
   call g_temp_edit('Speed0', 0.5_c_float, 'D', '0.625', ' ')
   call g_key(ImGuiKey_Backspace)
   call g_type('1')
   call g_key(ImGuiKey_Escape)
   fcur = fcur + 3_int32
   call g_temp_edit('Drag', 0.5_c_float, 'C', '-4.25', ' ')
   call g_click('Clamped', 0.5_c_float) ! (a drag after it clicked: the field deactivated, its text applied)
   call g_temp_edit('DragInt', 0.5_c_float, 'C', '77', ' ')
   call g_click('Drag', 0.5_c_float) ! (a drag above activated first: the text applied as the field is deactivated)
   call g_temp_edit('Speed0', 0.5_c_float, 'D', '', ' ')
   call g_key(ImGuiKey_Backspace)
   call g_key(ImGuiKey_Enter)
   fcur = fcur + 3_int32
   call g_move(5.0_c_float, 595.0_c_float)
   nf = fcur + 3_int32
   endsubroutine build_script

   subroutine inject(f)
   !< The events of frame `f`, queued to both sides.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: e !< Event.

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
      endselect
   enddo
   endsubroutine inject

   ! the UI

   subroutine script()
   !< The two windows and their widgets, on both sides.
   logical(c_bool) :: vg !< Dear ImGui's Begin result.
   logical         :: vb !< B's Begin result.

   call igSetNextWindowPos(im_vec2(10.0_c_float, 10.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 10.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(385.0_c_float, 580.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vg = igBegin('Sliders' // c_null_char, c_null_ptr, int(ImGuiWindowFlags_NoDocking, c_int))
   vb = ui_begin(ctx, 'Sliders', ImGuiWindowFlags_NoDocking)
   call check_l('Sliders Begin', logical(vg), vb)
   if (vb) call sliders()
   call igEnd()
   call ui_end(ctx)
   call igSetNextWindowPos(im_vec2(405.0_c_float, 10.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 405.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(385.0_c_float, 580.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vg = igBegin('Drags' // c_null_char, c_null_ptr, int(ImGuiWindowFlags_NoDocking, c_int))
   vb = ui_begin(ctx, 'Drags', ImGuiWindowFlags_NoDocking)
   call check_l('Drags Begin', logical(vg), vb)
   if (vb) call drags()
   call igEnd()
   call ui_end(ctx)
   endsubroutine script

   subroutine sliders()
   !< The sliders.
   logical :: cg, cb !< Results.

   cg = logical(igSliderFloat('Float' // c_null_char, c_loc(gf(1)), 0.0_c_float, 1.0_c_float, '%.3f' // c_null_char, 0_c_int))
   cb = ui_slider_float(ctx, 'Float', bf(1), 0.0_c_float, 1.0_c_float)
   call post('Float', cg, cb)
   cg = logical(igSliderFloat('Log##f' // c_null_char, c_loc(gf(2)), 0.001_c_float, 1000.0_c_float, '%.4f' // c_null_char, &
                              int(FLOG, c_int)))
   cb = ui_slider_float(ctx, 'Log##f', bf(2), 0.001_c_float, 1000.0_c_float, '%.4f', FLOG)
   call post('Log##f', cg, cb)
   cg = logical(igSliderFloat('Cross##f' // c_null_char, c_loc(gf(3)), -10.0_c_float, 10.0_c_float, '%.2f' // c_null_char, &
                              int(FLOG, c_int)))
   cb = ui_slider_float(ctx, 'Cross##f', bf(3), -10.0_c_float, 10.0_c_float, '%.2f', FLOG)
   call post('Cross##f', cg, cb)
   cg = logical(igSliderInt('Int' // c_null_char, c_loc(gi(1)), 0_c_int, 10_c_int, '%d' // c_null_char, 0_c_int))
   cb = ui_slider_int(ctx, 'Int', bi(1), 0_int32, 10_int32)
   call post('Int', cg, cb)
   cg = logical(igSliderInt('Player' // c_null_char, c_loc(gi(2)), 0_c_int, 100_c_int, '%d' // c_null_char, &
                            int(ior(UI_SLIDER_FLAGS_NO_INPUT, FCLAMP), c_int)))
   cb = ui_slider_int(ctx, 'Player', bi(2), 0_int32, 100_int32, '%d', ior(UI_SLIDER_FLAGS_NO_INPUT, FCLAMP))
   call post('Player', cg, cb)
   lo64 = -1000_int64
   hi64 = 1000_int64
   cg = logical(igSliderScalar('S64' // c_null_char, int(UI_DATA_TYPE_S64, c_int), c_loc(gl(1)), c_loc(lo64), c_loc(hi64), &
                               c_null_ptr, 0_c_int))
   cb = ui_slider_scalar(ctx, 'S64', bl(1), lo64, hi64)
   call post('S64', cg, cb)
   lod = 0.0_c_double
   hid = 1.0_c_double
   cfmt = '%.6f' // c_null_char
   cg = logical(igSliderScalar('Double' // c_null_char, int(UI_DATA_TYPE_DOUBLE, c_int), c_loc(gd(1)), c_loc(lod), &
                               c_loc(hid), c_loc(cfmt), 0_c_int))
   cb = ui_slider_scalar(ctx, 'Double', bd(1), lod, hid, '%.6f')
   call post('Double', cg, cb)
   lod = 0.001_c_double
   hid = 1000.0_c_double
   cg = logical(igSliderScalar('LogD' // c_null_char, int(UI_DATA_TYPE_DOUBLE, c_int), c_loc(gd(2)), c_loc(lod), &
                               c_loc(hid), c_null_ptr, int(FLOG, c_int)))
   cb = ui_slider_scalar(ctx, 'LogD', bd(2), lod, hid, flags=FLOG)
   call post('LogD', cg, cb)
   cg = logical(igSliderFloat('Read-only' // c_null_char, c_loc(gf(4)), 0.0_c_float, 1.0_c_float, '%.3f' // c_null_char, &
                              int(FRO, c_int)))
   cb = ui_slider_float(ctx, 'Read-only', bf(4), 0.0_c_float, 1.0_c_float, flags=FRO)
   call post('Read-only', cg, cb)
   cg = logical(igSliderFloat('NoRound' // c_null_char, c_loc(gf(6)), 0.0_c_float, 1.0_c_float, '%.1f' // c_null_char, &
                              int(UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT, c_int)))
   cb = ui_slider_float(ctx, 'NoRound', bf(6), 0.0_c_float, 1.0_c_float, '%.1f', UI_SLIDER_FLAGS_NO_ROUND_TO_FORMAT)
   call post('NoRound', cg, cb)
   cg = logical(igSliderFloat2('Float2' // c_null_char, c_loc(gf(8)), 0.0_c_float, 1.0_c_float, '%.3f' // c_null_char, 0_c_int))
   cb = ui_slider_float2(ctx, 'Float2', bf(8:9), 0.0_c_float, 1.0_c_float)
   call post('Float2', cg, cb)
   cg = logical(igSliderFloat3('Float3' // c_null_char, c_loc(gf(10)), 0.0_c_float, 1.0_c_float, '%.3f' // c_null_char, &
                               int(FMARK, c_int)))
   cb = ui_slider_float3(ctx, 'Float3', bf(10:12), 0.0_c_float, 1.0_c_float, flags=FMARK)
   call post('Float3', cg, cb)
   cg = logical(igSliderFloat4('Float4' // c_null_char, c_loc(gf(13)), -1.0_c_float, 1.0_c_float, '%.2f' // c_null_char, &
                               int(FMARK, c_int)))
   cb = ui_slider_float4(ctx, 'Float4', bf(13:16), -1.0_c_float, 1.0_c_float, '%.2f', FMARK)
   call post('Float4', cg, cb)
   cg = logical(igSliderInt2('Int2' // c_null_char, c_loc(gi(4)), 0_c_int, 10_c_int, '%d' // c_null_char, 0_c_int))
   cb = ui_slider_int2(ctx, 'Int2', bi(4:5), 0_int32, 10_int32)
   call post('Int2', cg, cb)
   cg = logical(igSliderInt3('Int3' // c_null_char, c_loc(gi(6)), -5_c_int, 5_c_int, '%d' // c_null_char, int(FMARK, c_int)))
   cb = ui_slider_int3(ctx, 'Int3', bi(6:8), -5_int32, 5_int32, flags=FMARK)
   call post('Int3', cg, cb)
   cg = logical(igSliderInt4('Int4' // c_null_char, c_loc(gi(9)), 0_c_int, 255_c_int, '%d' // c_null_char, 0_c_int))
   cb = ui_slider_int4(ctx, 'Int4', bi(9:12), 0_int32, 255_int32)
   call post('Int4', cg, cb)
   cg = logical(igSliderAngle('Angle' // c_null_char, c_loc(gf(5)), -360.0_c_float, 360.0_c_float, &
                              '%.0f deg' // c_null_char, 0_c_int))
   cb = ui_slider_angle(ctx, 'Angle', bf(5))
   call post('Angle', cg, cb)
   call igPushItemFlag(ImGuiItemFlags_MixedValue, .true._c_bool)
   ctx%current_item_flags = ior(ctx%current_item_flags, ImGuiItemFlags_MixedValue)
   cg = logical(igSliderFloat('Mixed' // c_null_char, c_loc(gf(7)), 0.0_c_float, 1.0_c_float, '%.3f' // c_null_char, 0_c_int))
   cb = ui_slider_float(ctx, 'Mixed', bf(7), 0.0_c_float, 1.0_c_float)
   call post('Mixed', cg, cb)
   call igPopItemFlag()
   ctx%current_item_flags = iand(ctx%current_item_flags, not(ImGuiItemFlags_MixedValue))
   call igPushItemFlag(ImGuiItemFlags_ReadOnly, .true._c_bool)
   ctx%current_item_flags = ior(ctx%current_item_flags, ImGuiItemFlags_ReadOnly)
   cg = logical(igSliderInt('ItemRO' // c_null_char, c_loc(gi(3)), 0_c_int, 10_c_int, '%d' // c_null_char, 0_c_int))
   cb = ui_slider_int(ctx, 'ItemRO', bi(3), 0_int32, 10_int32)
   call post('ItemRO', cg, cb)
   call igPopItemFlag()
   ctx%current_item_flags = iand(ctx%current_item_flags, not(ImGuiItemFlags_ReadOnly))
   cg = logical(igVSliderFloat('##V1' // c_null_char, im_vec2(18.0_c_float, 120.0_c_float), c_loc(gf(40)), 0.0_c_float, &
                               1.0_c_float, '%.3f' // c_null_char, 0_c_int))
   cb = ui_vslider_float(ctx, '##V1', 18.0_c_float, 120.0_c_float, bf(40), 0.0_c_float, 1.0_c_float)
   call post('##V1', cg, cb)
   call igSameLine(0.0_c_float, -1.0_c_float)
   call ui_same_line(ctx)
   cg = logical(igVSliderInt('##V2' // c_null_char, im_vec2(18.0_c_float, 120.0_c_float), c_loc(gi(40)), 0_c_int, 5_c_int, &
                             '%d' // c_null_char, 0_c_int))
   cb = ui_vslider_int(ctx, '##V2', 18.0_c_float, 120.0_c_float, bi(40), 0_int32, 5_int32)
   call post('##V2', cg, cb)
   call igSameLine(0.0_c_float, -1.0_c_float)
   call ui_same_line(ctx)
   lod = -1.0_c_double
   hid = 1.0_c_double
   cfmt = '%.2f' // c_null_char
   cg = logical(igVSliderScalar('##V3' // c_null_char, im_vec2(24.0_c_float, 120.0_c_float), int(UI_DATA_TYPE_DOUBLE, c_int), &
                                c_loc(gd(40)), c_loc(lod), c_loc(hid), c_loc(cfmt), 0_c_int))
   cb = ui_vslider_scalar(ctx, '##V3', 24.0_c_float, 120.0_c_float, bd(40), lod, hid, '%.2f')
   call post('##V3', cg, cb)
   call igSameLine(0.0_c_float, -1.0_c_float)
   call ui_same_line(ctx)
   lof = 0.01_c_float
   hif = 100.0_c_float
   cfmt = '%.1f' // c_null_char
   cg = logical(igVSliderScalar('V4' // c_null_char, im_vec2(40.0_c_float, 120.0_c_float), int(UI_DATA_TYPE_FLOAT, c_int), &
                                c_loc(gf(42)), c_loc(lof), c_loc(hif), c_loc(cfmt), int(FLOG, c_int)))
   cb = ui_vslider_scalar(ctx, 'V4', 40.0_c_float, 120.0_c_float, bf(42), lof, hif, '%.1f', FLOG)
   call post('V4', cg, cb)
   endsubroutine sliders

   subroutine drags()
   !< The drags.
   logical :: cg, cb !< Results.

   cg = logical(igDragFloat('Drag' // c_null_char, c_loc(gf(20)), 0.01_c_float, 0.0_c_float, 0.0_c_float, &
                            '%.3f' // c_null_char, 0_c_int))
   cb = ui_drag_float(ctx, 'Drag', bf(20), 0.01_c_float)
   call post('Drag', cg, cb)
   cg = logical(igDragFloat('Clamped' // c_null_char, c_loc(gf(21)), 0.005_c_float, 0.0_c_float, 1.0_c_float, &
                            '%.3f' // c_null_char, int(FCLAMP, c_int)))
   cb = ui_drag_float(ctx, 'Clamped', bf(21), 0.005_c_float, 0.0_c_float, 1.0_c_float, flags=FCLAMP)
   call post('Clamped', cg, cb)
   cg = logical(igDragInt('DragInt' // c_null_char, c_loc(gi(20)), 0.2_c_float, 0_c_int, 100_c_int, '%d' // c_null_char, &
                          0_c_int))
   cb = ui_drag_int(ctx, 'DragInt', bi(20), 0.2_c_float, 0_int32, 100_int32)
   call post('DragInt', cg, cb)
   cg = logical(igDragScalar('DragS64' // c_null_char, int(UI_DATA_TYPE_S64, c_int), c_loc(gl(20)), 3.7_c_float, c_null_ptr, &
                             c_null_ptr, c_null_ptr, 0_c_int))
   cb = ui_drag_scalar(ctx, 'DragS64', bl(20), 3.7_c_float)
   call post('DragS64', cg, cb)
   lod = 0.01_c_double
   hid = 100.0_c_double
   cfmt = '%.4f' // c_null_char
   cg = logical(igDragScalar('DragLog' // c_null_char, int(UI_DATA_TYPE_DOUBLE, c_int), c_loc(gd(20)), 0.002_c_float, &
                             c_loc(lod), c_loc(hid), c_loc(cfmt), int(ior(FLOG, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE), c_int)))
   cb = ui_drag_scalar(ctx, 'DragLog', bd(20), 0.002_c_float, lod, hid, '%.4f', ior(FLOG, UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE))
   call post('DragLog', cg, cb)
   lof = 0.0_c_float
   hif = 50.0_c_float
   cfmt = '%.2f' // c_null_char
   call igPushItemFlag(ImGuiItemFlags_LiveEditOnInputScalar, .true._c_bool) ! (its text input applied live)
   call ui_push_item_flag(ctx, int(ImGuiItemFlags_LiveEditOnInputScalar, int32), .true.)
   cg = logical(igDragScalar('Speed0' // c_null_char, int(UI_DATA_TYPE_FLOAT, c_int), c_loc(gf(22)), 0.0_c_float, &
                             c_loc(lof), c_loc(hif), c_loc(cfmt), 0_c_int))
   cb = ui_drag_scalar(ctx, 'Speed0', bf(22), 0.0_c_float, lof, hif, '%.2f')
   call post('Speed0', cg, cb)
   call igPopItemFlag()
   call ui_pop_item_flag(ctx)
   cg = logical(igDragFloat('DragRO' // c_null_char, c_loc(gf(23)), 0.1_c_float, 0.0_c_float, 0.0_c_float, &
                            '%.3f' // c_null_char, int(FRO, c_int)))
   cb = ui_drag_float(ctx, 'DragRO', bf(23), 0.1_c_float, flags=FRO)
   call post('DragRO', cg, cb)
   cg = logical(igDragInt('Wrap' // c_null_char, c_loc(gi(21)), 0.5_c_float, 0_c_int, 9_c_int, '%d' // c_null_char, &
                          int(UI_SLIDER_FLAGS_WRAP_AROUND, c_int)))
   cb = ui_drag_int(ctx, 'Wrap', bi(21), 0.5_c_float, 0_int32, 9_int32, flags=UI_SLIDER_FLAGS_WRAP_AROUND)
   call post('Wrap', cg, cb)
   cg = logical(igDragFloat2('Drag2' // c_null_char, c_loc(gf(27)), 0.01_c_float, 0.0_c_float, 0.0_c_float, &
                             '%.3f' // c_null_char, 0_c_int))
   cb = ui_drag_float2(ctx, 'Drag2', bf(27:28), 0.01_c_float)
   call post('Drag2', cg, cb)
   cg = logical(igDragFloat3('Drag3' // c_null_char, c_loc(gf(29)), 0.02_c_float, -1.0_c_float, 1.0_c_float, &
                             '%.3f' // c_null_char, int(FMARK, c_int)))
   cb = ui_drag_float3(ctx, 'Drag3', bf(29:31), 0.02_c_float, -1.0_c_float, 1.0_c_float, flags=FMARK)
   call post('Drag3', cg, cb)
   cg = logical(igDragFloat4('Drag4' // c_null_char, c_loc(gf(32)), 0.5_c_float, 0.0_c_float, 0.0_c_float, &
                             '%.1f' // c_null_char, 0_c_int))
   cb = ui_drag_float4(ctx, 'Drag4', bf(32:35), 0.5_c_float, format='%.1f')
   call post('Drag4', cg, cb)
   cg = logical(igDragInt2('DInt2' // c_null_char, c_loc(gi(24)), 0.3_c_float, 0_c_int, 0_c_int, '%d' // c_null_char, 0_c_int))
   cb = ui_drag_int2(ctx, 'DInt2', bi(24:25), 0.3_c_float)
   call post('DInt2', cg, cb)
   cg = logical(igDragInt3('DInt3' // c_null_char, c_loc(gi(26)), 0.5_c_float, 0_c_int, 20_c_int, '%d' // c_null_char, &
                           int(FMARK, c_int)))
   cb = ui_drag_int3(ctx, 'DInt3', bi(26:28), 0.5_c_float, 0_int32, 20_int32, flags=FMARK)
   call post('DInt3', cg, cb)
   cg = logical(igDragInt4('DInt4' // c_null_char, c_loc(gi(29)), 1.0_c_float, 0_c_int, 0_c_int, '%d' // c_null_char, 0_c_int))
   cb = ui_drag_int4(ctx, 'DInt4', bi(29:32))
   call post('DInt4', cg, cb)
   cg = logical(igDragFloatRange2('Range' // c_null_char, c_loc(gf(24)), c_loc(gf(25)), 0.01_c_float, 0.0_c_float, &
                                  1.0_c_float, '%.2f' // c_null_char, c_null_ptr, int(FCLAMP, c_int)))
   cb = ui_drag_float_range2(ctx, 'Range', bf(24), bf(25), 0.01_c_float, 0.0_c_float, 1.0_c_float, '%.2f', flags=FCLAMP)
   call post('Range', cg, cb)
   cfmt2 = 'Max %d' // c_null_char
   cg = logical(igDragIntRange2('IRange' // c_null_char, c_loc(gi(22)), c_loc(gi(23)), 0.25_c_float, 0_c_int, 50_c_int, &
                                'Min %d' // c_null_char, c_loc(cfmt2), 0_c_int))
   cb = ui_drag_int_range2(ctx, 'IRange', bi(22), bi(23), 0.25_c_float, 0_int32, 50_int32, 'Min %d', 'Max %d')
   call post('IRange', cg, cb)
   cg = logical(igDragScalarN('DragD3' // c_null_char, int(UI_DATA_TYPE_DOUBLE, c_int), c_loc(gd(21)), 3_c_int, 0.05_c_float, &
                              c_null_ptr, c_null_ptr, c_null_ptr, 0_c_int))
   cb = ui_drag_scalar_n(ctx, 'DragD3', bd(21:23), 0.05_c_float)
   call post('DragD3', cg, cb)
   call igPushItemFlag(ImGuiItemFlags_MixedValue, .true._c_bool)
   ctx%current_item_flags = ior(ctx%current_item_flags, ImGuiItemFlags_MixedValue)
   cg = logical(igDragFloat('MixedD' // c_null_char, c_loc(gf(26)), 0.1_c_float, 0.0_c_float, 0.0_c_float, &
                            '%.3f' // c_null_char, 0_c_int))
   cb = ui_drag_float(ctx, 'MixedD', bf(26), 0.1_c_float)
   call post('MixedD', cg, cb)
   call igPopItemFlag()
   ctx%current_item_flags = iand(ctx%current_item_flags, not(ImGuiItemFlags_MixedValue))
   cg = logical(igDragFloat('Zero' // c_null_char, c_loc(gf(41)), 0.1_c_float, 0.0_c_float, 0.0_c_float, &
                            '%.3f' // c_null_char, int(UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE, c_int)))
   cb = ui_drag_float(ctx, 'Zero', bf(41), 0.1_c_float, flags=UI_SLIDER_FLAGS_CLAMP_ZERO_RANGE)
   call post('Zero', cg, cb)
   cg = logical(igDragFloat('ZeroC' // c_null_char, c_loc(gf(44)), 0.1_c_float, 0.0_c_float, 0.0_c_float, &
                            '%.3f' // c_null_char, int(FCLAMP, c_int)))
   cb = ui_drag_float(ctx, 'ZeroC', bf(44), 0.1_c_float, flags=FCLAMP)
   call post('ZeroC', cg, cb)
   cg = logical(igDragInt('RevD' // c_null_char, c_loc(gi(41)), 0.5_c_float, 10_c_int, 0_c_int, '%d' // c_null_char, &
                          int(FCLAMP, c_int)))
   cb = ui_drag_int(ctx, 'RevD', bi(41), 0.5_c_float, 10_int32, 0_int32, flags=FCLAMP)
   call post('RevD', cg, cb)
   cg = logical(igSliderFloat('RevS' // c_null_char, c_loc(gf(43)), 1.0_c_float, 0.0_c_float, '%.3f' // c_null_char, &
                              int(FCLAMP, c_int)))
   cb = ui_slider_float(ctx, 'RevS', bf(43), 1.0_c_float, 0.0_c_float, flags=FCLAMP)
   call post('RevS', cg, cb)
   endsubroutine drags

   ! checks after a widget

   subroutine post(label, cg, cb)
   !< After a widget on both sides: its results, every value to the bit, the item's status, its rect recorded, the edit
   !< state when the item owns it.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: cg    !< Dear ImGui's result.
   logical,          intent(in) :: cb    !< B's result.
   type(im_vec2)                :: p     !< A corner.
   logical                      :: s     !< B's status.

   nwidgets = nwidgets + 1_int32
   call check_l(label // ' result', cg, cb)
   if (cb) nchanged = nchanged + 1_int32
   call check_values(label)
   s = ui_is_item_hovered(ctx, 0_int32)
   call check_l(label // ' IsItemHovered', logical(igIsItemHovered(0_c_int)), s)
   if (s) nhovered = nhovered + 1_int32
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
   if (int(igGetActiveID(), int32) /= ctx%active_id) call fail(label // ' active ID')
   if (int(igGetItemID(), int32) /= ctx%last_item_id) call fail(label // ' item ID')
   call record(label, ctx%last_item_nav_rect)
   call check_state(label)
   if (ctx%temp_input_id /= 0_int32 .and. ctx%temp_input_id == ctx%last_item_id .and. ctx%temp_input_id /= last_opened) then
      opened = trim(opened) // ' ' // label
      last_opened = ctx%temp_input_id
   endif
   if (ctx%temp_input_id == 0_int32) last_opened = 0_int32
   endsubroutine post

   subroutine check_values(label)
   !< Every value of both sides equal to the bit.
   character(len=*), intent(in) :: label !< The widget just called.
   integer(int32)               :: k     !< Value.

   do k = 1_int32, NV
      if (transfer(gf(k), 0_int32) /= transfer(bf(k), 0_int32)) &
         call fail(label // ': float ' // itoa(k) // ' ' // ftoa(gf(k)) // ' ' // ftoa(bf(k)))
      if (gi(k) /= bi(k)) call fail(label // ': int ' // itoa(k) // ' ' // itoa(gi(k)) // ' ' // itoa(bi(k)))
      if (gl(k) /= bl(k)) call fail(label // ': S64 ' // itoa(k))
      if (transfer(gd(k), 0_int64) /= transfer(bd(k), 0_int64)) call fail(label // ': double ' // itoa(k))
   enddo
   if (any(transfer(gf, 0_int32, NV) /= transfer(bf, 0_int32, NV))) then
      bf = gf ! (resynchronised: later failures are new ones)
   endif
   if (any(gi /= bi)) bi = gi
   if (any(gl /= bl)) bl = gl
   if (any(transfer(gd, 0_int64, NV) /= transfer(bd, 0_int64, NV))) bd = gd
   endsubroutine check_values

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
   call cmp_f(label // ': cursor blink timer', s, 108, st%cursor_anim)
   call cmp_b(label // ': edited before', s, 115, st%edited_before)
   call cmp_b(label // ': edited this frame', s, 116, st%edited_this_frame)
   call cmp_b(label // ': validated this frame', s, 117, st%validated_this_frame)
   call cmp_b(label // ': reload wanted', s, 118, st%want_reload_user_buf)
   if (i32(t, 0) /= st%cursor .or. i32(t, 4) /= st%select_start .or. i32(t, 8) /= st%select_end) &
      call fail(label // ': cursor, selection (Dear, B) ' // itoa(i32(t, 0)) // ' ' // itoa(i32(t, 4)) // ' ' // &
                itoa(i32(t, 8)) // ' / ' // itoa(st%cursor) // ' ' // itoa(st%select_start) // ' ' // itoa(st%select_end))
   if (st%select_start /= st%select_end) nsel = nsel + 1_int32
   if (int(t(13), int32) /= st%insert_mode) call fail(label // ': insert mode')
   call cmp_b(label // ': single line', t, 23, st%single_line)
   associate(u => st%undo)
   if (i16(t, 32 + 2584) /= u%undo_point .or. i16(t, 32 + 2586) /= u%redo_point .or. &
       i32(t, 32 + 2588) /= u%undo_char_point .or. i32(t, 32 + 2592) /= u%redo_char_point) then
      call fail(label // ': undo points')
   else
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

   function rect_of(label) result(r)
   !< A recorded rect.
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   if (all(r == 0.0_c_float)) error stop 'figure_test_ui_value: the script aims at an item never recorded'
   endfunction rect_of

   ! helpers

   function style_vec4(idx) result(v)
   !< Dear ImGui's style colour.
   integer(c_int), intent(in) :: idx !< `ImGuiCol_`.
   type(im_vec4)              :: v   !< Colour.
   type(im_vec4), pointer     :: p   !< Its storage.

   call c_f_pointer(igGetStyleColorVec4(idx), p)
   v = p
   endfunction style_vec4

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
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_value: FAIL ', msg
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
endmodule figure_test_ui_value_state

program figure_test_ui_value
!< figure_test_ui_value, the Fortran core's value widgets (sliders, drags) against Dear ImGui's: behaviour and pictures.
!<
!< szaghi/figure#15 P19: see figure_test_ui_value_state.
use figure_test_ui_value_state, only : run

implicit none

call run()
endprogram figure_test_ui_value
