!< figure_test_ui_numeric_state, figure_test_ui_numeric's state and checks (its frame hook is a module procedure).
module figure_test_ui_numeric_state
!< figure_test_ui_numeric_state, figure_test_ui_numeric's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P20, Implementation B's numeric fields (figure_ui_widgets_number over figure_ui_widgets_text) against
!< Dear ImGui's. A headless application runs frames; before each frame the same scripted input events (mouse moves and
!< buttons, keys with their modifiers, characters) are queued to Dear ImGui's IO and to B's context, and the same UI is
!< built on both sides: a window of fields with step buttons and without (`InputInt` with its default steps and without
!< any, `InputFloat` without a step and with one, `InputDouble` with steps, `InputScalar` of `S64` with steps and of
!< `S64` near its largest value, of `S32` near its smallest (the steps saturated), of `Double` with FIGURE's `%.6g` and
!< `EnterReturnsTrue`, of `Float` `ReadOnly` with a step (its buttons disabled), `InputInt` with `CharsHexadecimal`
!< (`%08X`) and with `EnterReturnsTrue`) and a window of the multi-component forms (`InputFloat2`/`3`/`4`,
!< `InputInt2`/`3`/`4`, `InputScalarN` of `S32` with steps as FIGURE's vector fields, of `Double` with `%.6g`, of `S64`)
!< and of the item flags `LiveEditOnInputScalar` (applied at every edit) and `MixedValue`; B's typed forms are called
!< with their defaults where Dear ImGui's get them explicitly. The script clicks the fields, types numbers (signs,
!< exponents, a comma read as the decimal point, blanks around), invalid text (left as it was), an empty text,
!< validates with Enter, reverts with Escape, deactivates by clicking elsewhere and on another field (the text applied
!< the frame after), clicks the step buttons, with Ctrl held (the fast step), holds one down (the button's repeat), up
!< to the data types' limits.
!<
!< On every frame and after every widget the two sides' return values are compared, the program's values to the bit,
!< the item status queries, the item's ID and rectangle, the active ID, and, when the item owns the edit state, Dear
!< ImGui's `ImGuiInputTextState` against B's (the text, its length, the text to revert to, the cursor and the
!< selection, the scroll, the flags kept, stb's undo state); `io.WantTextInput` each frame. After each frame's `Render`
!< the draw lists are compared to the bit (vertices, indices, commands) and both frames drawn by figure_render_cpu: no
!< pixel's channel may differ by more than 2. FIGURE_TEST_UI_NUMERIC_DUMP=dir writes the pictures of failing frames
!< (and every tenth).
!<
!< The characters are loaded in an order (`GLYPHS`, as figure_test_ui_value's: a `~` before the `8`) that keeps the
!< digits off the left border of Dear ImGui's atlas texture (a glyph packed at x = 0 has no padding column there: an
!< atlas residual unrelated to the fields); no label shows the glyphs packed there (`h`, `O`, `~`, `*`). Keys are pressed
!< only while a field is active (keyboard navigation, P23, is not in B), the text typed only into an active field.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_int, c_int16_t, &
                                        c_int32_t, c_int64_t, c_int8_t, c_loc, c_null_char, c_null_funptr, c_null_ptr, &
                                        c_ptr, c_double
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real32, real64
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : im_vec2, im_vec4, igBegin, igCalcTextSize, igEnd, igGetDrawListSharedData, igGetFont,       &
                          igGetFontSize, igGetIO_Nil, igGetStyleColorVec4, igSetNextWindowPos, igSetNextWindowSize,  &
                          igInputInt, igInputInt2, igInputInt3, igInputInt4, igInputFloat, igInputFloat2,            &
                          igInputFloat3, igInputFloat4, igInputDouble, igInputScalar, igInputScalarN,                &
                          igIsItemHovered, igIsItemActive, igIsItemActivated, igIsItemDeactivated,                  &
                          igIsItemDeactivatedAfterEdit, igIsItemEdited, igIsItemFocused, igIsItemVisible,           &
                          igGetItemRectMin, igGetItemRectMax, igPushItemFlag, igPopItemFlag, igGetItemID
use figure_cimgui_core, only : igGetActiveID
use figure_cimgui_enums, only : ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings, ImGuiCond_FirstUseEver, &
                                ImGuiCol_COUNT, ImGuiItemFlags_MixedValue, ImGuiItemFlags_LiveEditOnInputScalar,       &
                                ImGuiMod_Ctrl, ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_ReadOnly,     &
                                ImGuiInputTextFlags_CharsHexadecimal, ImGuiInputTextFlags_CallbackResize,              &
                                ImGuiKey_Enter, ImGuiKey_Escape, ImGuiKey_Backspace, ImGuiKey_LeftArrow, ImGuiKey_End, &
                                ImGuiKey_Home, ImGuiKey_A, ImGuiKey_Z
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_key, io_add_char
use figure_ui_layout, only : ui_calc_item_width
use figure_ui_render, only : ui_render, ui_set_font
use figure_ui_scalar_format, only : UI_DATA_TYPE_S32, UI_DATA_TYPE_S64, UI_DATA_TYPE_DOUBLE
use figure_ui_style, only : style_default_theme
use figure_ui_textedit, only : TE_UNDO_STATE_COUNT, TE_UNDO_CHAR_COUNT
use figure_ui_widgets_number
use figure_ui_widgets_text, only : ui_input_text_state_active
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
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: MAXEV = 8192_int32      !< Scripted events.
integer(int32), parameter :: NV = 24_int32           !< Values of each kind.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: OI_MACOSX = 92_int32, OI_BLINK = 94_int32, OI_KEEP_ACTIVE = 95_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: EV_POS = 1_int32, EV_DOWN = 2_int32, EV_UP = 3_int32, EV_KDOWN = 4_int32, EV_KUP = 5_int32, &
                             EV_CHAR = 6_int32 !< Event kinds: mouse move, button down, up, key down, up, a character.
integer(int32), parameter :: P_FIELD = 0_int32, P_MINUS = 1_int32, P_PLUS = 2_int32 !< Parts of a field with steps.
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
integer(int32)             :: npix_fail = 0_int32 !< Frames failing the pictures.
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
character(len=32)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (the field, or the group with steps).
real(c_float)              :: rec_iw(MAXREC)    !< Items recorded: the item width they were laid out with.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
real(c_float)              :: iw_now = 0.0_c_float !< The item width before the widget being called.
! the values: Dear ImGui's (g*) and B's (b*), equal at the start
real(c_float),  target     :: gf(NV), bf(NV)    !< Floats.
integer(c_int), target     :: gi(NV), bi(NV)    !< Ints.
integer(int64), target     :: gl(NV), bl(NV)    !< S64.
real(c_double), target     :: gd(NV), bd(NV)    !< Doubles.
integer(int64), target     :: sl(2)             !< S64 steps (Dear ImGui's pointers).
integer(c_int), target     :: si(2)             !< S32 steps.
real(c_float),  target     :: sf(2)             !< Float steps.
character(kind=c_char, len=16), target :: cfmt  !< A C format (Dear ImGui's pointer).
! the script
integer(int32)             :: nev = 0_int32     !< Events.
integer(int32)             :: ev_f(MAXEV)       !< Their frames.
integer(int32)             :: ev_k(MAXEV)       !< Their kinds.
integer(int32)             :: ev_b(MAXEV)       !< Their button, key or character.
real(c_float)              :: ev_x(MAXEV), ev_y(MAXEV) !< Their positions.
integer(int32)             :: fcur = 0_int32    !< The script's next frame.
integer(int32)             :: nf = 1000000_int32 !< Frames (set when the script is built).
real(c_float)              :: px = 0.0_c_float, py = 0.0_c_float !< The script's mouse.
! counters (B's, the two sides agreeing)
integer(int32)             :: nchanged = 0_int32 !< Widgets returning true.
integer(int32)             :: nactivated = 0_int32 !< Items activated.
integer(int32)             :: ndeact_edit = 0_int32 !< Items deactivated after an edit.
integer(int32)             :: nedited = 0_int32 !< Items edited.
integer(int32)             :: nhover_frames = 0_int32 !< Frames with an item hovered.
integer(int32)             :: nactive_frames = 0_int32 !< Frames with an item active.
integer(int32)             :: nwant_text = 0_int32 !< Frames wanting text input.
integer(int32)             :: nwidgets = 0_int32 !< Widgets compared.
integer(int32)             :: nstates = 0_int32 !< Edit states compared.
integer(int32)             :: nsel = 0_int32    !< States with a selection.
integer(int32)             :: nvalue_changes = 0_int32 !< Values changed (B's, a frame to the next).
real(c_float)              :: bf_prev(NV)       !< B's floats last frame.
integer(c_int)             :: bi_prev(NV)       !< B's ints last frame.
integer(int64)             :: bl_prev(NV)       !< B's S64 last frame.
real(c_double)             :: bd_prev(NV)       !< B's doubles last frame.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_numeric: next_frame returned false headless'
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
      if (.not. app%next_frame()) error stop 'figure_test_ui_numeric: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT))
      if (ctx%want_text_input .neqv. rd_bool(io_raw, OI_WANT_TEXT)) call fail('frame ' // itoa(f) // ': io.WantTextInput')
      if (ctx%want_text_input) nwant_text = nwant_text + 1_int32
      call script()
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
      call count_changes()
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   if (.not. app%next_frame()) error stop 'figure_test_ui_numeric: next_frame returned false headless'
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_numeric: frames compared ', nframes, ', lists ', &
      nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_numeric: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_numeric: events ', nev, ', widgets compared ', &
      nwidgets, ', changed ', nchanged, ', edited ', nedited, ', activated ', nactivated, ', deactivated after an edit ', &
      ndeact_edit
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_numeric: frames hovered ', nhover_frames, &
      ', active ', nactive_frames, ', wanting text ', nwant_text, ', edit states compared ', nstates, ' (selection ', &
      nsel, '), value changes ', nvalue_changes
   write(output_unit, '(A,I0,A,I0,A,ES24.16,A,I0)') 'figure_test_ui_numeric: final Int ', bi(1), ', S64 near the top ', &
      bl(2), ', Double ', bd(1), ', S32 near the bottom ', bi(3)
   write(output_unit, '(A,I0,A,I0,1X,I0,A,F6.3)') 'figure_test_ui_numeric: final Hex ', bi(4), ', IN##s ', bi(15), bi(16), &
      ', Fixed ', bf(3)
   ok = nfail == 0_int32 .and. nframes >= nf - 3_int32 .and. nchanged >= 40_int32 .and. nactivated >= 20_int32 .and. &
        ndeact_edit >= 15_int32 .and. nstates >= 200_int32 .and. nsel >= 20_int32 .and. nvalue_changes >= 40_int32 .and. &
        npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. bl(2) == huge(0_int64) .and. bi(3) == -huge(0_c_int) - 1_c_int .and. &
        bi(4) == 48880_c_int .and. bi(15) == 48_c_int .and. bi(16) == 1000_c_int .and. bf(3) == 4.0_c_float
   write(output_unit, '(A,I0)') 'figure_test_ui_numeric: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine init_values()
   !< The values, the same on both sides.
   integer(int32) :: k !< Counter.

   do k = 1_int32, NV
      gf(k) = 0.25_c_float * real(k, c_float)
      gi(k) = k * 3_c_int
      gl(k) = int(k, int64) * 11_int64 - 7_int64
      gd(k) = 0.125_c_double * real(k, c_double)
   enddo
   gi(1) = 5_c_int
   gi(3) = -2147483600_c_int
   gi(4) = 255_c_int
   gl(1) = 1000_int64
   gl(2) = huge(0_int64) - 20_int64
   gd(1) = 1.5_c_double
   gd(2) = 0.1_c_double
   gf(1) = 2.5_c_float
   gf(3) = 4.0_c_float
   bf = gf
   bi = gi
   bl = gl
   bd = gd
   bf_prev = bf
   bi_prev = bi
   bl_prev = bl
   bd_prev = bd
   endsubroutine init_values

   subroutine count_changes()
   !< B's values changed since the last frame, counted.
   integer(int32) :: k !< Value.

   do k = 1_int32, NV
      if (transfer(bf(k), 0_int32) /= transfer(bf_prev(k), 0_int32)) nvalue_changes = nvalue_changes + 1_int32
      if (bi(k) /= bi_prev(k)) nvalue_changes = nvalue_changes + 1_int32
      if (bl(k) /= bl_prev(k)) nvalue_changes = nvalue_changes + 1_int32
      if (transfer(bd(k), 0_int64) /= transfer(bd_prev(k), 0_int64)) nvalue_changes = nvalue_changes + 1_int32
   enddo
   bf_prev = bf
   bi_prev = bi
   bl_prev = bl
   bd_prev = bd
   endsubroutine count_changes

   ! setup

   subroutine setup()
   !< B's context as Dear ImGui's: style (checked), fonts (Dear ImGui's current font's sources), display, configuration;
   !< the characters the UI uses loaded in both atlases.
   type(dear_font),   pointer :: fp       !< Dear ImGui's font.
   type(dear_config), pointer :: cp       !< A source.
   type(c_ptr),       pointer :: sl_(:)   !< Sources.
   integer(c_int8_t), pointer :: bytes(:) !< A source's bytes.
   real(c_float),     pointer :: col(:)   !< A colour.
   type(font_config)          :: cfg      !< Configuration.
   type(dear_glyph),  pointer :: gp       !< A glyph (looked up to load it).
   type(im_vec2)              :: v        !< Size.
   real(c_float)              :: ts(2)    !< Size.
   integer(int32)             :: j, g, bfn, k, bk !< Counters, font, bake.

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
   dfont = igGetFont()
   call c_f_pointer(dfont, fp)
   call c_f_pointer(fp%sources%data, sl_, [fp%sources%size])
   call atlas_init(ctx%atlas)
   bfn = 0_int32
   do j = 1_int32, int(fp%sources%size, int32)
      call c_f_pointer(sl_(j), cp)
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
      if (cfg%merge_mode) cfg%dst_font = bfn
      g = atlas_add_font(ctx%atlas, bytes, 0.0_c_float, cfg)
      if (j == 1_int32) bfn = g
   enddo
   call atlas_set_density(ctx%atlas, bfn, fp%density)
   call ui_set_font(ctx, bfn, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_numeric: font size ', ctx%font_size
   v = igCalcTextSize(GLYPHS // c_null_char, c_null_ptr, .false._c_bool, -1.0_c_float)
   ts = ui_calc_text_size(ctx, GLYPHS)
   if (v%x /= ts(1) .or. v%y /= ts(2)) call fail('the glyphs'' text size differs')
   bk = atlas_baked(ctx%atlas, bfn, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bfn)%ellipsis_char)
   call c_f_pointer(ImFontBaked_FindGlyph(ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float), &
                                          wchar(ctx%atlas%font(bfn)%ellipsis_char)), gp)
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
   character(len=64) :: who        !< The list's window.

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
         cycle
      endif
      do c = 1_int32, a%ncmd
         ncmds = ncmds + 1_int32
         if (any(a%clip(:, c) /= b%clip(:, c)) .or. a%vtx_offset(c) /= b%vtx_offset(c) .or. &
             a%idx_offset(c) /= b%idx_offset(c) .or. a%count(c) /= b%count(c)) then
            call fail(trim(who) // ': command ' // itoa(c))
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
   call get_environment_variable('FIGURE_TEST_UI_NUMERIC_DUMP', dir, dl)
   if (dl > 0_int32 .and. (nbad > 0_int32 .or. mod(nframes, 10_int32) == 1_int32)) then
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_dear.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rd), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_b.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rb), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
   endif
   endsubroutine compare_pictures

   function owner_name(w_) result(s)
   !< A list's owner.
   integer(int32), intent(in) :: w_ !< Window (0: background, -1: foreground).
   character(len=64)          :: s  !< Name.

   if (w_ == 0_int32) then
      s = 'background'
   elseif (w_ < 0_int32) then
      s = 'foreground'
   else
      s = ctx%windows(w_)%name
   endif
   endfunction owner_name

   subroutine record(label, r, iw)
   !< Keep B's rect of an item by label, and the item width it was laid out with.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: r(4)  !< Rect.
   real(c_float),    intent(in) :: iw    !< Item width.
   integer(int32)               :: i     !< Counter.

   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         rec_rect(:, i) = r
         rec_iw(i) = iw
         return
      endif
   enddo
   if (nrec >= MAXREC) return
   nrec = nrec + 1_int32
   rec_label(nrec) = label
   rec_rect(:, nrec) = r
   rec_iw(nrec) = iw
   endsubroutine record

   ! the script: gestures expanded into one event a frame (Dear ImGui trickles its queue: one change a frame)

   subroutine add_ev(k, b, x, y)
   !< An event at the script's frame; the frame advances.
   integer(int32), intent(in) :: k    !< Kind.
   integer(int32), intent(in) :: b    !< Button, key or character.
   real(c_float),  intent(in) :: x, y !< Position (a move).

   if (nev >= MAXEV) error stop 'figure_test_ui_numeric: too many events'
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

   subroutine g_aim(label, comp, ncomp, part, fx)
   !< The mouse on a part of a recorded field: component `comp` of `ncomp` (`PushMultiItemsWidths`' split), its text
   !< field at the fraction `fx` of its width (`P_FIELD`) or the middle of its `-` or `+` button (a field with steps:
   !< the field narrowed by two frame heights and their spacing).
   character(len=*), intent(in) :: label  !< Item.
   integer(int32),   intent(in) :: comp   !< Component (1-based).
   integer(int32),   intent(in) :: ncomp  !< Components.
   integer(int32),   intent(in) :: part   !< `P_FIELD`, `P_MINUS`, `P_PLUS`.
   real(c_float),    intent(in) :: fx     !< Fraction of the text field's width.
   real(c_float)                :: r(4), iw, iis, bs, wi, x0, wc, fw, prev, next !< Rect, widths, positions.
   integer(int32)               :: i, k   !< Counters.

   call rect_of(label, r, iw)
   iis = ctx%style%item_inner_spacing(1)
   bs = ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float
   wi = iw - iis * real(ncomp - 1_int32, c_float)
   x0 = r(1)
   prev = 0.0_c_float
   wc = iw
   do i = 1_int32, comp
      next = real(int(wi * real(i, c_float) / real(ncomp, c_float)), c_float)
      if (ncomp == 1_int32) next = iw
      wc = max(next - prev, 1.0_c_float)
      if (i < comp) x0 = x0 + wc + iis
      prev = next
   enddo
   k = part
   if (k == P_FIELD) then
      if (fx < 0.0_c_float) then ! (no steps: the whole component)
         fw = wc
      else
         fw = max(1.0_c_float, wc - (bs + iis) * 2.0_c_float)
      endif
      call g_move(real(int(x0 + fw * abs(fx)), c_float), real(int(r(2) + bs * 0.5_c_float), c_float))
   else
      fw = max(1.0_c_float, wc - (bs + iis) * 2.0_c_float)
      call g_move(real(int(x0 + fw + iis + bs * (real(k, c_float) - 0.5_c_float) + iis * real(k - 1_int32, c_float)), &
                       c_float), real(int(r(2) + bs * 0.5_c_float), c_float))
   endif
   endsubroutine g_aim

   subroutine g_click(label, comp, ncomp, part, fx, mods, wait)
   !< Aim, (modifiers down,) press, release, (modifiers up,) frames idle (default 24: past the double-click time).
   character(len=*), intent(in)           :: label  !< Item.
   integer(int32),   intent(in)           :: comp   !< Component.
   integer(int32),   intent(in)           :: ncomp  !< Components.
   integer(int32),   intent(in)           :: part   !< Part.
   real(c_float),    intent(in)           :: fx     !< Fraction (a negative one: a field without steps).
   integer(int32),   intent(in), optional :: mods   !< `ImGuiMod_Ctrl` held.
   integer(int32),   intent(in), optional :: wait   !< Frames idle after.
   integer(int32)                         :: m, n   !< Modifiers, frames.

   m = 0_int32
   if (present(mods)) m = mods
   n = 24_int32
   if (present(wait)) n = wait
   call g_aim(label, comp, ncomp, part, fx)
   if (m /= 0_int32) call add_ev(EV_KDOWN, m, px, py)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   if (m /= 0_int32) call add_ev(EV_KUP, m, px, py)
   call g_wait(n)
   endsubroutine g_click

   subroutine g_hold(label, part, frames)
   !< Aim at a step button of a one-component field, press, hold `frames` frames (the button repeats), release.
   character(len=*), intent(in) :: label  !< Item.
   integer(int32),   intent(in) :: part   !< `P_MINUS`, `P_PLUS`.
   integer(int32),   intent(in) :: frames !< Frames held.

   call g_aim(label, 1_int32, 1_int32, part, 0.5_c_float)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call g_wait(frames)
   call add_ev(EV_UP, 0_int32, px, py)
   call g_wait(24_int32)
   endsubroutine g_hold

   subroutine g_key(key, mods)
   !< A key pressed with modifiers (each a frame down before, up after).
   integer(c_int), intent(in)           :: key  !< Key.
   integer(int32), intent(in), optional :: mods !< `ImGuiMod_*` held.
   integer(int32)                       :: m    !< Modifiers.

   m = 0_int32
   if (present(mods)) m = mods
   if (m /= 0_int32) call add_ev(EV_KDOWN, m, px, py)
   call add_ev(EV_KDOWN, int(key, int32), px, py)
   call add_ev(EV_KUP, int(key, int32), px, py)
   if (m /= 0_int32) call add_ev(EV_KUP, m, px, py)
   endsubroutine g_key

   subroutine g_type(text)
   !< ASCII text typed, a character a frame.
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: i    !< Position.

   do i = 1_int32, len(text, kind=int32)
      call add_ev(EV_CHAR, iachar(text(i:i), int32), px, py)
   enddo
   endsubroutine g_type

   subroutine g_enter()
   !< Enter pressed (the field validated), then frames idle.
   call g_key(ImGuiKey_Enter)
   call g_wait(3_int32)
   endsubroutine g_enter

   subroutine g_away()
   !< A click on the background of the first window, below its fields (the active field deactivated).
   call g_move(30.0_c_float, 560.0_c_float)
   call add_ev(EV_DOWN, 0_int32, px, py)
   call add_ev(EV_UP, 0_int32, px, py)
   call g_wait(24_int32)
   endsubroutine g_away

   subroutine g_edit(label, comp, ncomp, fx, text, how)
   !< A field clicked (its text all selected), `text` typed over it, then validated by `how`: Enter (`E`), Escape
   !< (`X`), a click away (`A`), or nothing (` `: the caller goes on).
   character(len=*), intent(in) :: label !< Item.
   integer(int32),   intent(in) :: comp  !< Component.
   integer(int32),   intent(in) :: ncomp !< Components.
   real(c_float),    intent(in) :: fx    !< Fraction (negative: a field without steps).
   character(len=*), intent(in) :: text  !< Text typed.
   character(len=1), intent(in) :: how   !< Validation.

   call g_click(label, comp, ncomp, P_FIELD, fx, wait=3_int32)
   call g_type(text)
   select case (how)
   case ('E')
      call g_enter()
   case ('X')
      call g_key(ImGuiKey_Escape)
      call g_wait(3_int32)
   case ('A')
      call g_away()
   endselect
   endsubroutine g_edit

   subroutine build_script()
   !< The gestures, from the rects recorded on the first frames.
   integer(int32) :: ctrl !< Modifier.

   ctrl = int(ImGuiMod_Ctrl, int32)
   fcur = 5_int32
   ! Int: hovered, typed and validated, the buttons, with Ctrl, held (repeat), Escape, invalid and empty texts
   call g_aim('Int', 1_int32, 1_int32, P_FIELD, 0.3_c_float)
   call g_wait(3_int32)
   call g_edit('Int', 1_int32, 1_int32, 0.3_c_float, '42', 'E')
   call g_click('Int', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('Int', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('Int', 1_int32, 1_int32, P_MINUS, 0.5_c_float)
   call g_click('Int', 1_int32, 1_int32, P_PLUS, 0.5_c_float, ctrl)
   call g_click('Int', 1_int32, 1_int32, P_MINUS, 0.5_c_float, ctrl)
   call g_hold('Int', P_PLUS, 50_int32)
   call g_edit('Int', 1_int32, 1_int32, 0.2_c_float, '999', 'X')
   call g_edit('Int', 1_int32, 1_int32, 0.2_c_float, 'abc', 'E')
   call g_edit('Int', 1_int32, 1_int32, 0.2_c_float, '  -17  ', 'E')
   call g_click('Int', 1_int32, 1_int32, P_FIELD, 0.2_c_float, wait=3_int32)
   call g_key(ImGuiKey_Backspace)
   call g_enter()
   call g_edit('Int', 1_int32, 1_int32, 0.2_c_float, '+8x', 'E')
   ! NoStep: no buttons; typed, deactivated by a click away (applied the frame after)
   call g_edit('NoStep', 1_int32, 1_int32, -0.5_c_float, '123456', 'A')
   call g_edit('NoStep', 1_int32, 1_int32, -0.5_c_float, '99999999999', 'E')
   ! Float: a decimal, a comma as the point, an exponent, a deactivation by a click on another field
   call g_edit('Float', 1_int32, 1_int32, -0.4_c_float, '3.25', 'E')
   call g_edit('Float', 1_int32, 1_int32, -0.4_c_float, '1,5', 'E')
   call g_edit('Float', 1_int32, 1_int32, -0.4_c_float, '-2.5e-3', 'E')
   call g_edit('Float', 1_int32, 1_int32, -0.4_c_float, '7.125', ' ')
   call g_edit('NoStep', 1_int32, 1_int32, -0.5_c_float, '77', 'E')
   ! FStep: the steps (0.5, fast 5) and the format %.2f
   call g_click('FStep', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('FStep', 1_int32, 1_int32, P_MINUS, 0.5_c_float, ctrl)
   call g_edit('FStep', 1_int32, 1_int32, 0.5_c_float, '0.333333', 'E')
   call g_click('FStep', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   ! Double: steps, typed with many digits, cursor moves and a deletion in the middle
   call g_click('Double', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('Double', 1_int32, 1_int32, P_PLUS, 0.5_c_float, ctrl)
   call g_edit('Double', 1_int32, 1_int32, 0.5_c_float, '3.14159265358979', ' ')
   call g_key(ImGuiKey_Home)
   call g_key(ImGuiKey_Z, ctrl)
   call g_key(ImGuiKey_End)
   call g_key(ImGuiKey_LeftArrow)
   call g_key(ImGuiKey_Backspace)
   call g_enter()
   ! S64: steps, typed large; S64max: the step saturated at the largest value; IntMin: at the smallest
   call g_click('S64', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('S64', 1_int32, 1_int32, P_MINUS, 0.5_c_float, ctrl)
   call g_edit('S64', 1_int32, 1_int32, 0.4_c_float, '-123456789012345', 'E')
   call g_click('S64max', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('S64max', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('S64max', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('S64max', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_click('IntMin', 1_int32, 1_int32, P_MINUS, 0.5_c_float)
   call g_click('IntMin', 1_int32, 1_int32, P_MINUS, 0.5_c_float, ctrl)
   ! Enter##d: EnterReturnsTrue, %.6g; Fixed: read-only (selected, not edited; the buttons disabled)
   call g_edit('Enter##d', 1_int32, 1_int32, -0.3_c_float, '6.02e23', 'E')
   call g_edit('Enter##d', 1_int32, 1_int32, -0.3_c_float, '0.000123', 'A')
   call g_edit('Fixed', 1_int32, 1_int32, 0.3_c_float, '55', 'E')
   call g_click('Fixed', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   ! Hex: %08X, CharsHexadecimal
   call g_edit('Hex', 1_int32, 1_int32, 0.3_c_float, 'beefxz', 'E')
   call g_click('Hex', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   ! EnterI: EnterReturnsTrue with steps
   call g_edit('EnterI', 1_int32, 1_int32, 0.3_c_float, '31', 'E')
   call g_click('EnterI', 1_int32, 1_int32, P_MINUS, 0.5_c_float)
   call g_edit('EnterI', 1_int32, 1_int32, 0.3_c_float, '64', 'A')
   ! the second window: components (a click on the next one deactivates the last), live edit, mixed value
   call g_edit('F2', 1_int32, 2_int32, -0.5_c_float, '1.25', ' ')
   call g_edit('F2', 2_int32, 2_int32, -0.5_c_float, '-8', 'E')
   call g_edit('F3', 2_int32, 3_int32, -0.5_c_float, '0.5', 'E')
   call g_edit('F4', 4_int32, 4_int32, -0.5_c_float, '12', 'A')
   call g_edit('I2', 1_int32, 2_int32, -0.5_c_float, '-4', 'E')
   call g_edit('I3', 3_int32, 3_int32, -0.5_c_float, '300', ' ')
   call g_edit('I4', 1_int32, 4_int32, -0.5_c_float, '7', 'E')
   call g_click('IN##s', 1_int32, 2_int32, P_PLUS, 0.5_c_float)
   call g_click('IN##s', 2_int32, 2_int32, P_MINUS, 0.5_c_float, ctrl)
   call g_edit('IN##s', 2_int32, 2_int32, 0.5_c_float, '1000', 'E')
   call g_edit('DN', 1_int32, 2_int32, -0.5_c_float, '2.5e-7', 'E')
   call g_edit('DN', 2_int32, 2_int32, -0.5_c_float, '-1e300', 'A')
   call g_edit('S64N', 2_int32, 3_int32, -0.5_c_float, '9223372036854775807', 'E')
   call g_edit('S64N', 3_int32, 3_int32, -0.5_c_float, '-5', 'E')
   call g_edit('Live', 1_int32, 1_int32, 0.4_c_float, '2.75', ' ')
   call g_key(ImGuiKey_Backspace)
   call g_type('5')
   call g_key(ImGuiKey_Escape)
   call g_wait(3_int32)
   call g_click('Live', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_edit('Mixed', 1_int32, 1_int32, 0.4_c_float, '12', 'E')
   call g_edit('Mixed', 1_int32, 1_int32, 0.4_c_float, '', 'E')
   call g_click('Mixed', 1_int32, 1_int32, P_PLUS, 0.5_c_float)
   call g_key(ImGuiKey_A, ctrl) ! (no field active: the key reaches nothing)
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
   vg = igBegin('Numbers' // c_null_char, c_null_ptr, int(ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings), &
                c_int))
   vb = ui_begin(ctx, 'Numbers', ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings))
   call check_l('Numbers Begin', logical(vg), vb)
   if (vb) call numbers()
   call igEnd()
   call ui_end(ctx)
   call igSetNextWindowPos(im_vec2(405.0_c_float, 10.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 405.0_c_float, 10.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(385.0_c_float, 580.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 385.0_c_float, 580.0_c_float, ImGuiCond_FirstUseEver)
   vg = igBegin('Vectors' // c_null_char, c_null_ptr, int(ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings), &
                c_int))
   vb = ui_begin(ctx, 'Vectors', ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings))
   call check_l('Vectors Begin', logical(vg), vb)
   if (vb) call vectors()
   call igEnd()
   call ui_end(ctx)
   endsubroutine script

   subroutine numbers()
   !< The first window: fields of one value.
   logical :: cg, cb !< Results.

   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputInt('Int' // c_null_char, c_loc(gi(1)), 1_c_int, 100_c_int, 0_c_int))
   cb = ui_input_int(ctx, 'Int', bi(1))
   call post('Int', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputInt('NoStep' // c_null_char, c_loc(gi(2)), 0_c_int, 0_c_int, 0_c_int))
   cb = ui_input_int(ctx, 'NoStep', bi(2), 0_int32, 0_int32)
   call post('NoStep', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputFloat('Float' // c_null_char, c_loc(gf(1)), 0.0_c_float, 0.0_c_float, '%.3f' // c_null_char, 0_c_int))
   cb = ui_input_float(ctx, 'Float', bf(1))
   call post('Float', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputFloat('FStep' // c_null_char, c_loc(gf(2)), 0.5_c_float, 5.0_c_float, '%.2f' // c_null_char, 0_c_int))
   cb = ui_input_float(ctx, 'FStep', bf(2), 0.5_c_float, 5.0_c_float, '%.2f')
   call post('FStep', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputDouble('Double' // c_null_char, c_loc(gd(1)), 0.25_c_double, 10.0_c_double, '%.6f' // c_null_char, &
                              0_c_int))
   cb = ui_input_double(ctx, 'Double', bd(1), 0.25_c_double, 10.0_c_double)
   call post('Double', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   sl = [7_int64, 1000_int64]
   cg = logical(igInputScalar('S64' // c_null_char, int(UI_DATA_TYPE_S64, c_int), c_loc(gl(1)), c_loc(sl(1)), c_loc(sl(2)), &
                              c_null_ptr, 0_c_int))
   cb = ui_input_scalar(ctx, 'S64', bl(1), 7_int64, 1000_int64)
   call post('S64', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cfmt = '%lld' // c_null_char
   cg = logical(igInputScalar('S64max' // c_null_char, int(UI_DATA_TYPE_S64, c_int), c_loc(gl(2)), c_loc(sl(1)), c_null_ptr, &
                              c_loc(cfmt), 0_c_int))
   cb = ui_input_scalar(ctx, 'S64max', bl(2), 7_int64, format='%lld')
   call post('S64max', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   si = [30_c_int, 1000_c_int]
   cg = logical(igInputScalar('IntMin' // c_null_char, int(UI_DATA_TYPE_S32, c_int), c_loc(gi(3)), c_loc(si(1)), c_loc(si(2)), &
                              c_null_ptr, 0_c_int))
   cb = ui_input_scalar(ctx, 'IntMin', bi(3), 30_int32, 1000_int32)
   call post('IntMin', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cfmt = '%.6g' // c_null_char
   cg = logical(igInputScalar('Enter##d' // c_null_char, int(UI_DATA_TYPE_DOUBLE, c_int), c_loc(gd(2)), c_null_ptr, c_null_ptr, &
                              c_loc(cfmt), ImGuiInputTextFlags_EnterReturnsTrue))
   cb = ui_input_scalar(ctx, 'Enter##d', bd(2), format='%.6g', flags=int(ImGuiInputTextFlags_EnterReturnsTrue, int32))
   call post('Enter##d', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   sf = [1.0_c_float, 10.0_c_float]
   cfmt = '%.1f' // c_null_char
   cg = logical(igInputScalar('Fixed' // c_null_char, int(8, c_int), c_loc(gf(3)), c_loc(sf(1)), c_null_ptr, c_loc(cfmt), &
                              ImGuiInputTextFlags_ReadOnly))
   cb = ui_input_scalar(ctx, 'Fixed', bf(3), 1.0_real32, format='%.1f', flags=int(ImGuiInputTextFlags_ReadOnly, int32))
   call post('Fixed', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputInt('Hex' // c_null_char, c_loc(gi(4)), 1_c_int, 16_c_int, ImGuiInputTextFlags_CharsHexadecimal))
   cb = ui_input_int(ctx, 'Hex', bi(4), 1_int32, 16_int32, int(ImGuiInputTextFlags_CharsHexadecimal, int32))
   call post('Hex', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputInt('EnterI' // c_null_char, c_loc(gi(5)), 2_c_int, 20_c_int, ImGuiInputTextFlags_EnterReturnsTrue))
   cb = ui_input_int(ctx, 'EnterI', bi(5), 2_int32, 20_int32, int(ImGuiInputTextFlags_EnterReturnsTrue, int32))
   call post('EnterI', cg, cb)
   endsubroutine numbers

   subroutine vectors()
   !< The second window: the multi-component forms, the live edit, the mixed value.
   logical :: cg, cb !< Results.

   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputFloat2('F2' // c_null_char, c_loc(gf(4)), '%.3f' // c_null_char, 0_c_int))
   cb = ui_input_float2(ctx, 'F2', bf(4:5))
   call post('F2', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputFloat3('F3' // c_null_char, c_loc(gf(6)), '%.2f' // c_null_char, 0_c_int))
   cb = ui_input_float3(ctx, 'F3', bf(6:8), '%.2f')
   call post('F3', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputFloat4('F4' // c_null_char, c_loc(gf(9)), '%.1f' // c_null_char, 0_c_int))
   cb = ui_input_float4(ctx, 'F4', bf(9:12), '%.1f')
   call post('F4', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputInt2('I2' // c_null_char, c_loc(gi(6)), 0_c_int))
   cb = ui_input_int2(ctx, 'I2', bi(6:7))
   call post('I2', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputInt3('I3' // c_null_char, c_loc(gi(8)), 0_c_int))
   cb = ui_input_int3(ctx, 'I3', bi(8:10))
   call post('I3', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputInt4('I4' // c_null_char, c_loc(gi(11)), 0_c_int))
   cb = ui_input_int4(ctx, 'I4', bi(11:14))
   call post('I4', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   si = [3_c_int, 30_c_int]
   cfmt = '%d' // c_null_char
   cg = logical(igInputScalarN('IN##s' // c_null_char, int(UI_DATA_TYPE_S32, c_int), c_loc(gi(15)), 2_c_int, c_loc(si(1)), &
                               c_loc(si(2)), c_loc(cfmt), 0_c_int))
   cb = ui_input_scalar_n(ctx, 'IN##s', bi(15:16), 3_int32, 30_int32, '%d')
   call post('IN##s', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cfmt = '%.6g' // c_null_char
   cg = logical(igInputScalarN('DN' // c_null_char, int(UI_DATA_TYPE_DOUBLE, c_int), c_loc(gd(3)), 2_c_int, c_null_ptr, &
                               c_null_ptr, c_loc(cfmt), 0_c_int))
   cb = ui_input_scalar_n(ctx, 'DN', bd(3:4), format='%.6g')
   call post('DN', cg, cb)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputScalarN('S64N' // c_null_char, int(UI_DATA_TYPE_S64, c_int), c_loc(gl(3)), 3_c_int, c_null_ptr, &
                               c_null_ptr, c_null_ptr, 0_c_int))
   cb = ui_input_scalar_n(ctx, 'S64N', bl(3:5))
   call post('S64N', cg, cb)
   call igPushItemFlag(ImGuiItemFlags_LiveEditOnInputScalar, .true._c_bool)
   call ui_push_item_flag(ctx, int(ImGuiItemFlags_LiveEditOnInputScalar, int32), .true.)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputFloat('Live' // c_null_char, c_loc(gf(13)), 0.1_c_float, 1.0_c_float, '%.3f' // c_null_char, 0_c_int))
   cb = ui_input_float(ctx, 'Live', bf(13), 0.1_c_float, 1.0_c_float)
   call post('Live', cg, cb)
   call igPopItemFlag()
   call ui_pop_item_flag(ctx)
   call igPushItemFlag(ImGuiItemFlags_MixedValue, .true._c_bool)
   call ui_push_item_flag(ctx, int(ImGuiItemFlags_MixedValue, int32), .true.)
   iw_now = ui_calc_item_width(ctx)
   cg = logical(igInputInt('Mixed' // c_null_char, c_loc(gi(17)), 1_c_int, 10_c_int, 0_c_int))
   cb = ui_input_int(ctx, 'Mixed', bi(17), 1_int32, 10_int32)
   call post('Mixed', cg, cb)
   call igPopItemFlag()
   call ui_pop_item_flag(ctx)
   endsubroutine vectors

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
   call check_l(label // ' IsItemHovered', logical(igIsItemHovered(0_c_int)), ui_is_item_hovered(ctx, 0_int32))
   call check_l(label // ' IsItemActive', logical(igIsItemActive()), ui_is_item_active(ctx))
   s = ui_is_item_activated(ctx)
   call check_l(label // ' IsItemActivated', logical(igIsItemActivated()), s)
   if (s) nactivated = nactivated + 1_int32
   call check_l(label // ' IsItemDeactivated', logical(igIsItemDeactivated()), ui_is_item_deactivated(ctx))
   s = ui_is_item_deactivated_after_edit(ctx)
   call check_l(label // ' IsItemDeactivatedAfterEdit', logical(igIsItemDeactivatedAfterEdit()), s)
   if (s) ndeact_edit = ndeact_edit + 1_int32
   s = ui_is_item_edited(ctx)
   call check_l(label // ' IsItemEdited', logical(igIsItemEdited()), s)
   if (s) nedited = nedited + 1_int32
   call check_l(label // ' IsItemFocused', logical(igIsItemFocused()), ui_is_item_focused(ctx))
   call check_l(label // ' IsItemVisible', logical(igIsItemVisible()), ui_is_item_visible(ctx))
   p = igGetItemRectMin()
   if (p%x /= ctx%last_item_rect(1) .or. p%y /= ctx%last_item_rect(2)) call fail(label // ' item rect min')
   p = igGetItemRectMax()
   if (p%x /= ctx%last_item_rect(3) .or. p%y /= ctx%last_item_rect(4)) call fail(label // ' item rect max')
   if (int(igGetItemID(), int32) /= ctx%last_item_id) call fail(label // ' item ID')
   if (int(igGetActiveID(), int32) /= ctx%active_id) call fail(label // ' active ID')
   call record(label, ctx%last_item_rect, iw_now)
   call check_state(label)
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
   if (any(transfer(gf, 0_int32, NV) /= transfer(bf, 0_int32, NV))) bf = gf ! (resynchronised: later failures are new)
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

   subroutine rect_of(label, r, iw)
   !< A recorded rect and item width.
   character(len=*), intent(in)  :: label !< Label.
   real(c_float),    intent(out) :: r(4)  !< Rect.
   real(c_float),    intent(out) :: iw    !< Item width.
   integer(int32)                :: i     !< Counter.

   r = 0.0_c_float
   iw = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         r = rec_rect(:, i)
         iw = rec_iw(i)
      endif
   enddo
   if (all(r == 0.0_c_float)) error stop 'figure_test_ui_numeric: the script aims at an item never recorded'
   endsubroutine rect_of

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
   if (index(msg, 'pixels over') > 0) then
      npix_fail = npix_fail + 1_int32
      if (npix_fail > 5_int32) return
   endif
   if (nprint < 60_int32) write(output_unit, '(2A)') 'figure_test_ui_numeric: FAIL ', msg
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
endmodule figure_test_ui_numeric_state

program figure_test_ui_numeric
!< figure_test_ui_numeric, the Fortran core's numeric fields (`InputScalar` and its forms) against Dear ImGui's.
!<
!< szaghi/figure#15 P20: see figure_test_ui_numeric_state.
use figure_test_ui_numeric_state, only : run

implicit none

call run()
endprogram figure_test_ui_numeric
