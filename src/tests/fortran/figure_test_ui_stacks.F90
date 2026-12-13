!< figure_test_ui_stacks_state, figure_test_ui_stacks's state and checks (its frame hook is a module procedure).
module figure_test_ui_stacks_state
!< figure_test_ui_stacks_state, figure_test_ui_stacks's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P18, Implementation B's style and font stacks (figure_ui_stack) and FIGURE's aligned groups
!< (figure_ui_widgets_figure's `ui_fig_align_*`) against Dear ImGui's and the native layer's. A headless application
!< runs NF frames; before each frame the same scripted mouse events are queued to Dear ImGui's IO and to B's context,
!< and the same UI is built on both sides in four windows:
!<
!< - colours and variables: nested `PushStyleColor` (the `ImU32` and the `ImVec4` forms), `PushStyleVar` (the float
!<   and the `ImVec2` forms: frame padding and rounding, item spacing changing with the frame, alpha, disabled alpha),
!<   `PushStyleVarX`, `PushStyleVarY`, popped one and several at a time around buttons and check boxes, a disabled
!<   block inside them, `PushItemFlag` and `PushTextWrapPos`; FIGURE's by-name pushes (the native `fig_push_style_color`,
!<   `fig_push_style_var` of a float, a pair, a logical and an integer field, `fig_pop_style`) against
!<   `ui_push_style_color` and `ui_push_style_field`;
!< - fonts: `PushFont` of FIGURE's font at 20, 9.4 (rounded to 9) and a size cycling 12, 18, 24 with the frame, of
!<   ProggyClean (loaded by the native `fig_push_font('proggy')`) at the current size and at 13, nested, the last
!<   around a child window;
!< - aligned groups: the native `fig_align_begin`, `fig_align_end`, `fig_align_next` (centred and right: a title
!<   whose width changes with the frame, buttons at the right, items of a known width, a group of a cycling font size,
!<   a group wider than the line, nested groups) against `ui_fig_align_*`;
!< - error recovery: on some frames pushes left open in a child window (a colour, a variable, a font) and in a window
!<   (an item flag, a disabled block, a group, a colour, a variable, a font), repaired by `EndChild` and `End` on both
!<   sides (FIGURE's checks in mode 'report': Dear ImGui's assertions off, its messages reported by the next
!<   `next_frame`, counted against B's `error_count`; their texts, in order, against the messages B's error callback
!<   is handed, figure_ui_stack's `ui_error_log`).
!<
!< After every push and pop the two styles are compared whole (every field FIGURE names, read on Dear ImGui's side by
!< the native `fig_style_var`, every colour, `FontSizeBase`), with the current font and font size. After each item its
!< rect and the last item's queries are compared to the bit; after each frame's `Render` (the native layer's frame
!< hook) Dear ImGui's draw data against B's frame (`ui_render`), list by list: commands, indices, every vertex's
!< position and colour to the bit, its texture coordinates mapped to texels through each atlas's rectangles (every
!< baked size of both fonts) to 1e-3 texel; then the two frames drawn by figure_render_cpu and compared pixel by pixel
!< (no channel may differ by more than 2). FIGURE_TEST_UI_STACKS_DUMP=dir writes the pictures of failing frames (and
!< every tenth). A last part runs B alone: pops without pushes, a window left open at the end of the frame, the
!< stacks grown past their first allocation; B's messages of these errors (Dear ImGui's texts) checked in order.
!<
!< The glyphs are loaded before the frames, every size of every font in the same order on both sides (FIGURE's own
!< start loads some at 15 pixels on Dear ImGui's side first), and the UI's texts avoid the characters that then lie at
!< x = 0 of either atlas at the sizes they are shown in: a glyph there has no padding column on its left, and the CPU
!< renderer's bilinear sampling of its left edge reads the glyph's own first column instead of the padding (up to 15
!< levels where two quads of the glyph overlap, as the two `t` of `button` at 12 pixels in B's atlas; see
!< figure_test_ui_value's header), an atlas layout residual unrelated to the stacks (the draw lists equal). The test
!< reports any shown glyph at x = 0 of either atlas and fails on it.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_funloc, c_int, &
                                        c_int16_t, c_int32_t, c_int64_t, c_int8_t, c_loc, c_null_char, c_null_funptr, &
                                        c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real64
use figure, only : app_object, figure_last_error
use figure_c_native, only : fig_set_frame_hook, fig_image_write, fig_style_var, fig_push_style_color, fig_push_style_var, &
                            fig_pop_style, fig_push_font, fig_pop_font, fig_align_begin, fig_align_end, fig_align_next
use figure_cimgui, only : im_vec2, im_vec4, igBegin, igEnd, igButton, igCalcTextSize, igCheckbox, igGetDrawListSharedData, &
                          igGetFont, igGetFontSize, igGetIO_Nil, igGetStyleColorVec4, igGetStyle, igSameLine,              &
                          igSetNextWindowPos, igSetNextWindowSize, igTextUnformatted, igIsItemHovered, igIsItemActive,     &
                          igIsItemActivated, igIsItemDeactivated, igIsItemClicked, igIsItemVisible, igGetItemRectMin,      &
                          igGetItemRectMax, igGetMouseCursor, igPushStyleColor_U32, igPushStyleColor_Vec4,                 &
                          igPopStyleColor, igPushStyleVar_Float, igPushStyleVar_Vec2, igPushStyleVarX, igPushStyleVarY,   &
                          igPopStyleVar, igPushFont, igPopFont, igPushItemFlag, igPopItemFlag, igPushTextWrapPos,         &
                          igPopTextWrapPos, igBeginDisabled, igEndDisabled, igBeginGroup, igBeginChild_Str, igEndChild
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiCol_COUNT, ImGuiCol_Button,     &
                                ImGuiCol_Text, ImGuiCol_ButtonHovered, ImGuiCol_CheckMark,                               &
                                ImGuiStyleVar_FramePadding, ImGuiStyleVar_FrameRounding, ImGuiStyleVar_ItemSpacing,      &
                                ImGuiStyleVar_Alpha, ImGuiStyleVar_DisabledAlpha, ImGuiStyleVar_ItemInnerSpacing,        &
                                ImGuiStyleVar_FrameBorderSize, ImGuiItemFlags_ButtonRepeat, ImGuiChildFlags_Borders
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos
use figure_ui_layout, only : ui_same_line, ui_begin_group, ui_push_text_wrap_pos, ui_pop_text_wrap_pos
use figure_ui_render, only : ui_render, ui_set_font, ui_texture_of
use figure_ui_stack
use figure_ui_style, only : style_default_theme, style_get_var, style_var_index, style_var_name, UI_STYLE_VARS
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_widgets_basic, only : ui_checkbox
use figure_ui_widgets_figure, only : ui_fig_align_begin, ui_fig_align_end, ui_fig_align_next, UI_ALIGN_CENTRE, &
                                     UI_ALIGN_RIGHT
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
integer(int32), parameter :: NF = 150_int32          !< Frames.
integer(int32), parameter :: MAXREC = 96_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 4096_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: NQ = 6_int32            !< Item queries compared.
integer(int32), parameter :: NSIZES = 6_int32        !< Sizes of FIGURE's font the UI uses.
integer(int32), parameter :: NPSIZES = 2_int32       !< Sizes of ProggyClean the UI uses.
integer(int32), parameter :: NREC_FRAMES = 4_int32   !< Frames with pushes left open.
real(c_float),  parameter :: FSIZES(NSIZES) = [15.0_c_float, 20.0_c_float, 9.0_c_float, 12.0_c_float, 18.0_c_float, &
                                               24.0_c_float] !< FIGURE's font's sizes (the base first).
real(c_float),  parameter :: PSIZES(NPSIZES) = [20.0_c_float, 13.0_c_float] !< ProggyClean's sizes.
real(c_float),  parameter :: CYCLE(3) = [12.0_c_float, 18.0_c_float, 24.0_c_float] !< The cycling size.
integer(int32), parameter :: REC_FRAMES(NREC_FRAMES) = [33_int32, 34_int32, 80_int32, 121_int32] !< Pushes left open.
character(len=*), parameter :: SACRIFICE = '~`^|\$@#' !< Characters loaded first and never shown.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"%&()*+-/<=>[]_' &
                                        //'{}' !< The characters the UI may use, loaded before the frames.
character(len=*), parameter :: QNAME(NQ) = [character(len=12) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'clicked', 'visible'] !< The queries' names.

type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
type(c_ptr)                :: io_ptr            !< Dear ImGui's IO.
integer(c_int8_t), pointer :: io_raw(:)         !< IO bytes.
type(c_ptr)                :: dfont             !< Dear ImGui's FIGURE font.
type(c_ptr)                :: dprog             !< Dear ImGui's ProggyClean.
integer(int32)             :: bfont = 0_int32   !< B's FIGURE font.
integer(int32)             :: bprog = 0_int32   !< B's ProggyClean.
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
integer(int64)             :: nprogv = 0_int64  !< ... through a glyph of ProggyClean.
integer(int64)             :: nsizev(NSIZES) = 0_int64 !< ... through a glyph of FIGURE's font of each size.
integer(int64)             :: nzero = 0_int64   !< Vertices of a glyph at x = 0 of either atlas.
integer(int32)             :: zero_seen(16) = 0_int32 !< Those glyphs (code point and size kind), reported once.
integer(int32)             :: nzs = 0_int32     !< Glyphs at x = 0 reported.
integer(int64)             :: npix_bad = 0_int64 !< Pixels over the threshold, all frames.
integer(int64)             :: npix_diff = 0_int64 !< Pixels differing at all, all frames.
integer(int32)             :: max_pix = 0_int32 !< Largest channel difference.
real(c_float)              :: max_tex = 0.0_c_float !< Largest texel difference.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's).
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
integer(int32)             :: ps(MAXPAIR)       !< Their font and size (0: special, -1: ProggyClean, k: FSIZES(k)).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were compared.
integer(int64)             :: nstyles = 0_int64 !< Styles compared whole.
integer(int64)             :: nvalues = 0_int64 !< Style values compared.
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true (both agreeing).
integer(int32)             :: npressed = 0_int32 !< Widgets returning true (both agreeing).
integer(int32)             :: nredraw = 0_int32 !< Aligned groups asking for one more frame (B).
integer(int32)             :: nshift = 0_int32  !< Aligned groups and items moved right (both).
integer(int32)             :: berr_frame = 0_int32 !< B's errors repaired in the frame being built.
integer(int32)             :: berr_prev = 0_int32  !< ... in the frame before.
integer(int32)             :: nerr_b = 0_int32  !< B's errors repaired in the frames compared.
integer(int32)             :: nerr_d = 0_int32  !< Dear ImGui's, from the reports.
integer(int32), parameter  :: BMSG_MAX = 32_int32 !< B's error messages kept per frame.
character(len=64)          :: bmsg(BMSG_MAX) = ''      !< B's error messages (its error callback) as they come.
character(len=64)          :: bmsg_f(BMSG_MAX) = ''    !< ... those of the frame built (its script).
character(len=64)          :: bmsg_prev(BMSG_MAX) = '' !< ... of the frame before.
integer(int32)             :: nbmsg = 0_int32      !< B's error messages as they come.
integer(int32)             :: nbmsg_f = 0_int32    !< ... of the frame built.
integer(int32)             :: nbmsg_prev = 0_int32 !< ... of the frame before.
integer(int32)             :: nmsg_same = 0_int32  !< Error messages found the same, in the same order, on both sides.
logical(c_bool), target    :: chk_g(3) = .false. !< Check boxes (Dear ImGui's).
logical                    :: chk_b(3) = .false. !< Check boxes (B's).

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   integer(int32) :: e0   !< B's errors before a frame's UI.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_stacks: next_frame returned false headless'
   enddo
   call app%set_checks('report')
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call setup()
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => ui_texture_of
         armed = .true.
      endif
      berr_prev = berr_frame
      bmsg_prev = bmsg_f
      nbmsg_prev = nbmsg_f
      call next(f)
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT), rd_bool(io_raw, OI_WANT_TEXT))
      frame_now = f
      e0 = ctx%error_count
      nbmsg = 0_int32
      call script(f)
      berr_frame = ctx%error_count - e0
      bmsg_f = bmsg
      nbmsg_f = nbmsg
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   armed = .true.
   berr_prev = berr_frame
   bmsg_prev = bmsg_f
   nbmsg_prev = nbmsg_f
   call next(NF + 1_int32)
   armed = .false.
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   call app%destroy()
   call b_alone()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_stacks: frames compared ', nframes, &
      ', lists ', nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, ', ProggyClean ', nprogv, &
      '), indices ', nidx
   write(output_unit, '(A,6(1X,I0))') 'figure_test_ui_stacks: glyph vertices per size 15 20 9 12 18 24:', nsizev
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_stacks: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_stacks: items queried ', nitems, &
      ', styles compared ', nstyles, ' (values ', nvalues, '), pressed ', npressed, ', aligned moves ', nshift, &
      ', redraws asked ', nredraw
   write(output_unit, '(A,I0)') 'figure_test_ui_stacks: error messages the same as Dear ImGui''s ', nmsg_same
   write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_stacks: errors repaired, B ', nerr_b, ', Dear ImGui ', nerr_d, &
      ', vertices of glyphs at x = 0 of either atlas ', nzero
   do s = 1_int32, NQ
      write(output_unit, '(3A,I0)') 'figure_test_ui_stacks: query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   ok = nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. npix_bad == 0_int64 .and. nprogv > 0_int64 .and. &
        all(nsizev > 0_int64) .and. npressed >= 4_int32 .and. all(qtrue > 0_int32) .and. nshift > 0_int32 .and. &
        nredraw > 0_int32 .and. nerr_b == 9_int32 * NREC_FRAMES .and. nerr_d == nerr_b .and. nmsg_same == nerr_b .and. &
        nzero == 0_int64 .and. &
        any(chk_b)
   write(output_unit, '(A,I0)') 'figure_test_ui_stacks: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine next(f)
   !< `next_frame`: Dear ImGui's frame rendered (the hook compares it), the next one opened; the usage errors of the
   !< frame ended (Dear ImGui's repairs, reported in mode 'report') counted against B's.
   integer(int32), intent(in) :: f !< The frame about to begin.
   integer(int32)             :: s !< Status.
   integer(int32)             :: n !< Messages.
   character(len=:), allocatable :: msg !< Report.
   integer(int32)             :: k    !< B's message.
   integer                    :: p, j !< Where the next is looked for, found.

   if (.not. app%next_frame(stat=s)) error stop 'figure_test_ui_stacks: next_frame returned false headless'
   n = 0_int32
   if (s /= 0_int32) then
      msg = figure_last_error()
      n = count_sub(msg, 'Dear ImGui:')
      if (n == 0_int32) call fail('frame ' // itoa(f) // ': next_frame failed: ' // msg)
   endif
   nerr_d = nerr_d + n
   nerr_b = nerr_b + berr_prev
   if (n /= berr_prev) call fail('frame ' // itoa(f - 1_int32) // ': errors repaired (Dear, B) ' // itoa(n) // ' ' // &
                                 itoa(berr_prev))
   if (nbmsg_prev /= berr_prev) call fail('frame ' // itoa(f - 1_int32) // ': B''s error callback called ' // &
                                          itoa(nbmsg_prev) // ' times, errors ' // itoa(berr_prev))
   if (n > 0_int32) then ! Dear ImGui's messages, each 'Dear ImGui: ' and its text, in B's order
      p = 1
      do k = 1_int32, min(nbmsg_prev, BMSG_MAX)
         j = index(msg(p:), 'Dear ImGui: ' // trim(bmsg_prev(k)))
         if (j == 0) then
            call fail('frame ' // itoa(f - 1_int32) // ': B''s error "' // trim(bmsg_prev(k)) // &
                      '" not in Dear ImGui''s report (in order): ' // msg)
            exit
         endif
         p = p + j
         nmsg_same = nmsg_same + 1_int32
      enddo
   endif
   endsubroutine next

   ! setup

   subroutine setup()
   !< B's context as Dear ImGui's: style (checked), fonts (FIGURE's and ProggyClean, from Dear ImGui's sources),
   !< display, configuration; every size's glyphs loaded in both atlases.
   integer(int32)           :: k, s  !< Counter, status.
   integer(int32)           :: kk    !< Colour.
   real(c_float),   pointer :: col(:) !< A colour.

   call style_default_theme(ctx%style, 1.0_c_float)
   ctx%error_callback = c_funloc(on_b_error) ! Dear ImGui's error texts (figure_ui_stack's ui_error_log)
   do kk = 0_int32, int(ImGuiCol_COUNT, int32) - 1_int32
      call c_f_pointer(igGetStyleColorVec4(int(kk, c_int)), col, [4])
      if (any(col /= ctx%style%colors(:, kk))) call fail('style colour differs: ' // itoa(kk))
   enddo
   ctx%display_size = [rd_f32(io_raw, OI_DISPLAY), rd_f32(io_raw, OI_DISPLAY + 4_int32)]
   ctx%config_windows_resize_from_edges = rd_bool(io_raw, OI_RESIZE_EDGES)
   ctx%config_windows_move_from_title_bar_only = rd_bool(io_raw, OI_MOVE_TITLE)
   ctx%config_scrollbar_scroll_by_page = rd_bool(io_raw, OI_BY_PAGE)
   call atlas_init(ctx%atlas)
   dfont = igGetFont()
   bfont = add_font(dfont)
   s = int(fig_push_font('proggy', 6_c_int, 0.0_c_double), int32)
   if (s /= 0_int32) error stop 'figure_test_ui_stacks: fig_push_font(proggy) failed'
   dprog = igGetFont()
   s = int(fig_pop_font(), int32)
   if (c_associated(dprog, dfont)) error stop 'figure_test_ui_stacks: ProggyClean is FIGURE''s font'
   bprog = add_font(dprog)
   call ui_set_font(ctx, bfont, igGetFontSize())
   write(output_unit, '(A,F6.2,A,F6.2)') 'figure_test_ui_stacks: font size ', ctx%font_size, ', size base ', &
      ctx%style%font_size_base
   call check_style('setup')
   ! the glyphs of every size: the characters never shown first, then those the UI shows, then the ellipsis
   do k = 1_int32, NSIZES
      call preload(dfont, bfont, FSIZES(k))
   enddo
   do k = 1_int32, NPSIZES
      call preload(dprog, bprog, PSIZES(k))
   enddo
   call check_style('glyphs loaded')
   endsubroutine setup

   function add_font(dp) result(bf)
   !< Dear ImGui's font `dp` added to B's atlas from its sources (their bytes and configurations).
   type(c_ptr), intent(in)    :: dp       !< Dear ImGui's font.
   integer(int32)             :: bf       !< B's font.
   type(dear_font),   pointer :: fp       !< Dear ImGui's font.
   type(dear_config), pointer :: cp       !< A source.
   type(c_ptr),       pointer :: sl(:)    !< Sources.
   integer(c_int8_t), pointer :: bytes(:) !< A source's bytes.
   type(font_config)          :: cfg      !< Configuration.
   integer(int32)             :: j, g     !< Counter, font.

   call c_f_pointer(dp, fp)
   call c_f_pointer(fp%sources%data, sl, [fp%sources%size])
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
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_stacks: font source ', j, ': ', trim(cfg%name)
   enddo
   if (bf == 0_int32) error stop 'figure_test_ui_stacks: a font not added'
   call atlas_set_density(ctx%atlas, bf, fp%density)
   endfunction add_font

   subroutine preload(dp, bf, size)
   !< A font's glyphs at a size loaded on both sides, in the same order (pushed as the UI pushes it).
   type(c_ptr),    intent(in) :: dp   !< Dear ImGui's font.
   integer(int32), intent(in) :: bf   !< B's.
   real(c_float),  intent(in) :: size !< Size before scaling [pixels].
   type(dear_glyph), pointer  :: gp   !< A glyph (looked up to load it).
   type(im_vec2)              :: v    !< Size.
   real(c_float)              :: ts(2) !< Size.
   integer(int32)             :: bk, g !< Bake, glyph.

   call igPushFont(dp, size)
   call ui_push_font(ctx, bf, size)
   call check_style('preload push ' // ftoa(size))
   v = igCalcTextSize(SACRIFICE // GLYPHS // c_null_char, c_null_ptr, .false._c_bool, -1.0_c_float)
   ts = ui_calc_text_size(ctx, SACRIFICE // GLYPHS)
   if (v%x /= ts(1) .or. v%y /= ts(2)) call fail('the glyphs'' text size differs at ' // ftoa(size))
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   call c_f_pointer(ImFontBaked_FindGlyph(ImFont_GetFontBaked(dp, ctx%font_size, -1.0_c_float), &
                                          wchar(ctx%atlas%font(bf)%ellipsis_char)), gp)
   call igPopFont()
   call ui_pop_font(ctx)
   endsubroutine preload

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
   !< glyph of every B bake of either font with Dear ImGui's same glyph of its bake of that size (if loaded).
   type(dear_font),    pointer :: fp      !< Dear ImGui's font.
   type(dear_atlas),   pointer :: ap      !< Its atlas.
   type(dear_texture), pointer :: tp      !< Its texture.
   type(dear_shared),  pointer :: sp      !< Its shared data.
   type(dear_glyph),   pointer :: gp      !< A glyph.
   real(c_float),      pointer :: ld(:,:), cd(:,:) !< Lines' and corners' coordinates.
   type(c_ptr)                 :: baked   !< Dear ImGui's bake.
   type(c_ptr)                 :: dp      !< Dear ImGui's font of a bake.
   integer(int32)              :: bx, by, bw, bh, bk, g, c, k, kind !< B's rectangle, bake, glyph, code point, size.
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
                 c_float), real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float))
   call atlas_rect(ctx%atlas, ctx%atlas%pack_lines, bx, by, bw, bh, found)
   call add_pair(real(nint(ld(1, 1) * dtw + 0.5_c_float) - 17_int32, c_float), real(nint(ld(3, 1) * dth - 0.5_c_float), &
                 c_float), real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float))
   call atlas_rect(ctx%atlas, ctx%atlas%pack_corners, bx, by, bw, bh, found)
   call add_pair(real(nint(cd(1, 1) * dtw) - 1_int32, c_float), real(nint(cd(2, 1) * dth) - 1_int32, c_float), &
                 real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float))
   do bk = 1_int32, ctx%atlas%nbaked
      if (ctx%atlas%baked(bk)%nglyph <= 0_int32) cycle
      if (ctx%atlas%baked(bk)%font == bfont) then
         dp = dfont
         kind = 0_int32
         do k = 1_int32, NSIZES
            if (ctx%atlas%baked(bk)%size == FSIZES(k)) kind = k
         enddo
      elseif (ctx%atlas%baked(bk)%font == bprog) then
         dp = dprog
         kind = -1_int32
      else
         cycle
      endif
      baked = ImFont_GetFontBaked(dp, ctx%atlas%baked(bk)%size, -1.0_c_float)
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
         ps(npairs) = kind
      enddo
      endassociate
   enddo
   endsubroutine make_pairs

   subroutine add_pair(dx, dy, bx, by, bw, bh)
   !< A pair of special rectangles of the same size [texels].
   real(c_float),  intent(in) :: dx, dy !< Dear ImGui's upper-left corner.
   real(c_float),  intent(in) :: bx, by !< B's.
   real(c_float),  intent(in) :: bw, bh !< Size.

   npairs = npairs + 1_int32
   pd(:, npairs) = [dx, dy, dx + bw, dy + bh]
   pb(:, npairs) = [bx, by, bx + bw, by + bh]
   pk(npairs) = 0_int32
   ps(npairs) = 0_int32
   endsubroutine add_pair

   subroutine compare_lists()
   !< The two frames' lists: count, commands, indices, vertices.
   integer(int32)       :: l, c, j, p, q    !< List, command, counters, pairs.
   real(c_float)        :: dt(2), bt(2), e  !< Texels, difference.
   character(len=64)    :: who              !< The list's window.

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
         if (pk(q) /= 0_int32) then
            nglyphv = nglyphv + 1_int64
            if (ps(q) < 0_int32) nprogv = nprogv + 1_int64
            if (ps(q) > 0_int32) nsizev(ps(q)) = nsizev(ps(q)) + 1_int64
            if (pd(1, q) == 0.0_c_float .or. pb(1, q) == 0.0_c_float) then
               nzero = nzero + 1_int64
               if (.not. any(zero_seen(1:nzs) == pk(q) * 16_int32 + ps(q) + 1_int32) .and. nzs < 16_int32) then
                  nzs = nzs + 1_int32
                  zero_seen(nzs) = pk(q) * 16_int32 + ps(q) + 1_int32
                  call fail(trim(who) // ': a glyph shown at x = 0 of ' // merge('Dear ImGui''s', 'B''s         ', &
                            pd(1, q) == 0.0_c_float) // ' atlas: ''' // achar(pk(q)) // ''', size kind ' // itoa(ps(q)))
               endif
            endif
         endif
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
   call get_environment_variable('FIGURE_TEST_UI_STACKS_DUMP', dir, dl)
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

   ! events

   subroutine e_pos(x, y)
   !< A mouse move to both.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call ImGuiIO_AddMousePosEvent(io_ptr, x, y)
   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_btn(button, down)
   !< A mouse button event to both.
   integer(int32), intent(in) :: button !< Button (0 left, 1 right, 2 middle).
   logical,        intent(in) :: down   !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, int(button, c_int), logical(down, c_bool))
   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine e_btn

   subroutine aim(label, fx, fy)
   !< The mouse to a recorded item (at fractions of its rect).
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: fx    !< Fraction of the width (default 0.5).
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height (default 0.5).
   real(c_float)                          :: r(4), ax, ay !< Rect, fractions.
   integer(int32)                         :: i     !< Counter.

   ax = 0.5_c_float
   ay = 0.5_c_float
   if (present(fx)) ax = fx
   if (present(fy)) ay = fy
   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   if (all(r == 0.0_c_float)) call fail('the script aims at an item never recorded: ' // label)
   call e_pos(r(1) + (r(3) - r(1)) * ax, r(2) + (r(4) - r(2)) * ay)
   endsubroutine aim

   subroutine inject(f)
   !< The events queued before frame `f`: hovers and clicks over the styled items.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   case (4)
      call aim('Coloured')
   case (6, 12, 19, 26, 41, 48, 55, 62, 70, 87, 94, 101, 108, 130, 137)
      call e_btn(0_int32, .true.)
   case (7, 14, 20, 28, 42, 50, 56, 63, 71, 88, 95, 102, 109, 131, 138)
      call e_btn(0_int32, .false.)
   case (10)
      call aim('Faded')
   case (17)
      call aim('Check')
   case (24)
      call aim('Aligned text')
   case (39)
      call aim('Big')
   case (46)
      call aim('Proggy box')
   case (53)
      call aim('Slide')
   case (60)
      call aim('Inner key')
   case (68)
      call aim('Inner spaced')
   case (85)
      call aim('OK')
   case (92)
      call aim('Right 120')
   case (99)
      call aim('Centre 80')
   case (106)
      call aim('Sized')
   case (115)
      call aim('Greyed out')
   case (128)
      call aim('Fix up')
   case (135)
      call aim('Wrapped at 140 pixels: a long line of words.', 0.3_c_float, 0.3_c_float)
   case (142)
      call e_pos(5.0_c_float, 595.0_c_float)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.

   call win_colours(f)
   call win_fonts(f)
   call win_align(f)
   call win_recover(f)
   endsubroutine script

   subroutine win_colours(f)
   !< Colours and variables pushed and popped, nested, around items; FIGURE's by-name pushes.
   integer(int32), intent(in) :: f  !< Frame.
   logical(c_bool)            :: vg !< Dear ImGui's Begin result.
   logical                    :: vb !< B's Begin result.
   integer(int32)             :: s  !< Status.

   call both_window('Colours', 10.0_c_float, 10.0_c_float, 380.0_c_float, 280.0_c_float, vg, vb)
   if (vb) then
      call both_text('Plain text')
      call push_color_u32(int(ImGuiCol_Button, int32), packed(200_int32, 60_int32, 40_int32, 255_int32))
      call push_color_vec4(int(ImGuiCol_Text, int32), [0.95_c_float, 0.9_c_float, 0.3_c_float, 1.0_c_float])
      call both_button('Coloured')
      call push_var_vec2(int(ImGuiStyleVar_FramePadding, int32), [10.0_c_float, 6.0_c_float])
      call push_var_float(int(ImGuiStyleVar_FrameRounding, int32), 6.0_c_float)
      call both_button('Padded')
      call both_same_line()
      call both_checkbox('Check', 1_int32)
      call push_var_vec2(int(ImGuiStyleVar_ItemSpacing, int32), [14.0_c_float, real(2_int32 + mod(f, 5_int32), c_float)])
      call push_var_float(int(ImGuiStyleVar_Alpha, int32), 0.55_c_float)
      call both_button('Faded')
      call both_same_line()
      call both_button('Faded too')
      call pop_var(2_int32)
      call pop_color(1_int32)
      call both_text('Text colour restored')
      call push_var_x(int(ImGuiStyleVar_ItemInnerSpacing, int32), 12.0_c_float)
      call push_var_y(int(ImGuiStyleVar_FramePadding, int32), 1.0_c_float)
      call both_checkbox('Inner spaced', 2_int32)
      call pop_var(2_int32)
      call pop_var(2_int32)
      call pop_color(1_int32)
      ! FIGURE's by-name pushes: native fig_push_style_* against B's
      s = int(fig_push_style_color(0_c_int, 'ButtonHovered', 13_c_int, [0.2_c_float, 0.7_c_float, 0.3_c_float, &
                                                                        1.0_c_float]), int32)
      call ui_push_style_color(ctx, int(ImGuiCol_ButtonHovered, int32), [0.2_c_float, 0.7_c_float, 0.3_c_float, 1.0_c_float])
      call check_style('fig_push_style_color ButtonHovered', s)
      call push_field('GrabRounding', [3.0_c_float, 0.0_c_float], 1_int32)
      call push_field('ButtonTextAlign', [0.1_c_float, 0.9_c_float], 2_int32)
      call push_field('AntiAliasedLines', [0.0_c_float, 0.0_c_float], 1_int32)
      call push_field('WindowMenuButtonPosition', [1.0_c_float, 0.0_c_float], 1_int32)
      call push_field('FrameBorderSize', [real(mod(f, 3_int32), c_float), 0.0_c_float], 1_int32)
      call both_button('Aligned text', 200.0_c_float, 32.0_c_float)
      s = int(fig_pop_style(1_c_int, 5_c_int), int32)
      call ui_pop_style_var(ctx, 5_int32)
      call check_style('fig_pop_style(1, 5)', s)
      s = int(fig_pop_style(0_c_int, 1_c_int), int32)
      call ui_pop_style_color(ctx)
      call check_style('fig_pop_style(0, 1)', s)
      ! a disabled block under a pushed alpha, an item flag, a wrap position
      call push_var_float(int(ImGuiStyleVar_DisabledAlpha, int32), 0.3_c_float)
      call push_var_float(int(ImGuiStyleVar_Alpha, int32), 0.8_c_float)
      call igBeginDisabled(.true._c_bool)
      call ui_begin_disabled(ctx)
      call check_style('BeginDisabled')
      call both_button('Greyed out')
      call igEndDisabled()
      call ui_end_disabled(ctx)
      call pop_var(1_int32)
      call pop_var(1_int32)
      call igPushItemFlag(ImGuiItemFlags_ButtonRepeat, .true._c_bool)
      call ui_push_item_flag(ctx, int(ImGuiItemFlags_ButtonRepeat, int32), .true.)
      call both_button('Repeat')
      call igPopItemFlag()
      call ui_pop_item_flag(ctx)
      call igPushTextWrapPos(140.0_c_float)
      call ui_push_text_wrap_pos(ctx, 140.0_c_float)
      call both_text('Wrapped at 140 pixels: a long line of words.')
      call igPopTextWrapPos()
      call ui_pop_text_wrap_pos(ctx)
      call both_text('After the wrapped text')
   endif
   call both_end()
   endsubroutine win_colours

   subroutine win_fonts(f)
   !< Fonts pushed and popped, nested, at several sizes, one around a child window.
   integer(int32), intent(in) :: f  !< Frame.
   logical(c_bool)            :: vg !< Dear ImGui's Begin result.
   logical                    :: vb !< B's Begin result.
   integer(int32)             :: s  !< Status.

   call both_window('Fonts', 400.0_c_float, 10.0_c_float, 390.0_c_float, 290.0_c_float, vg, vb)
   if (vb) then
      call both_text('Base font')
      call push_font(.false., 20.0_c_float)
      call both_text('Twenty pixels')
      call both_button('Big')
      s = int(fig_push_font('proggy', 6_c_int, 0.0_c_double), int32) ! FIGURE's push, the size kept
      call ui_push_font(ctx, bprog)
      call check_style('fig_push_font(proggy, 0)', s)
      call both_text('Proggy, large')
      call push_font(.true., 13.0_c_float)
      call both_text('Proggy, small')
      call both_checkbox('Proggy box', 3_int32)
      call pop_font()
      s = int(fig_pop_font(), int32)
      call ui_pop_font(ctx)
      call check_style('fig_pop_font', s)
      call pop_font()
      call push_font(.false., 9.4_c_float)
      call both_text('Tiny nine')
      call pop_font()
      call push_font(.false., CYCLE(mod(f / 7_int32, 3_int32) + 1_int32))
      call both_text('Sliding size')
      call both_button('Slide')
      vg = igBeginChild_Str('fchild' // c_null_char, im_vec2(0.0_c_float, 70.0_c_float), &
                            int(ImGuiChildFlags_Borders, c_int), 0_c_int)
      vb = ui_begin_child(ctx, 'fchild', 0.0_c_float, 70.0_c_float, int(ImGuiChildFlags_Borders, int32))
      call check_l('fchild BeginChild', logical(vg), vb)
      if (vb) then
         call both_text('Inside')
         call both_button('Inner key')
      endif
      call igEndChild()
      call ui_end_child(ctx)
      call status('fchild')
      call pop_font()
      call both_text('After the child')
   endif
   call both_end()
   endsubroutine win_fonts

   subroutine win_align(f)
   !< FIGURE's aligned groups and items.
   integer(int32), intent(in) :: f  !< Frame.
   logical(c_bool)            :: vg !< Dear ImGui's Begin result.
   logical                    :: vb !< B's Begin result.
   character(len=40)          :: title !< A title of a width changing with the frame.

   call both_window('Align', 10.0_c_float, 300.0_c_float, 380.0_c_float, 290.0_c_float, vg, vb)
   if (vb) then
      title = 'Title' // repeat('=', mod(f / 3_int32, 9_int32))
      call align_begin('title', UI_ALIGN_CENTRE)
      call both_text(trim(title))
      call align_end('title')
      call align_begin('buttons', UI_ALIGN_RIGHT)
      call both_button('Cancel')
      call both_same_line()
      call both_button('OK')
      call align_end('buttons')
      call align_next(120.0_real64, UI_ALIGN_RIGHT)
      call both_button('Right 120', 120.0_c_float, 0.0_c_float)
      call align_next(80.0_real64, UI_ALIGN_CENTRE)
      call both_button('Centre 80', 80.0_c_float, 0.0_c_float)
      call align_next(77.3_real64, UI_ALIGN_CENTRE)
      call both_text('Odd width')
      call push_font(.false., CYCLE(mod(f / 5_int32, 3_int32) + 1_int32))
      call align_begin('sized', UI_ALIGN_RIGHT)
      call both_button('Sized')
      call align_end('sized')
      call pop_font()
      call align_begin('wide', UI_ALIGN_CENTRE)
      call both_button('Wider than the line', 500.0_c_float, 0.0_c_float)
      call align_end('wide')
      call align_begin('outer', UI_ALIGN_RIGHT)
      call both_text('Outer')
      call align_begin('inner', UI_ALIGN_CENTRE)
      call both_text('Inner' // repeat('+', mod(f / 4_int32, 5_int32)))
      call align_end('inner')
      call align_end('outer')
      call align_begin('nowhere', 0_int32)
      call both_text('Kept in place')
      call align_end('nowhere')
   endif
   call both_end()
   endsubroutine win_align

   subroutine win_recover(f)
   !< On some frames, pushes left open in a child window and in the window, repaired by their ends.
   integer(int32), intent(in) :: f    !< Frame.
   logical(c_bool)            :: vg   !< Dear ImGui's Begin result.
   logical                    :: vb   !< B's Begin result.
   logical                    :: leak !< This frame leaves pushes open.

   leak = any(REC_FRAMES == f)
   call both_window('Recover', 400.0_c_float, 310.0_c_float, 390.0_c_float, 280.0_c_float, vg, vb)
   if (vb) then
      call both_text('Recovery')
      vg = igBeginChild_Str('rchild' // c_null_char, im_vec2(0.0_c_float, 90.0_c_float), &
                            int(ImGuiChildFlags_Borders, c_int), 0_c_int)
      vb = ui_begin_child(ctx, 'rchild', 0.0_c_float, 90.0_c_float, int(ImGuiChildFlags_Borders, int32))
      call check_l('rchild BeginChild', logical(vg), vb)
      if (vb) then
         if (leak) then
            call push_color_vec4(int(ImGuiCol_Text, int32), [0.4_c_float, 0.9_c_float, 0.9_c_float, 1.0_c_float])
            call push_var_vec2(int(ImGuiStyleVar_FramePadding, int32), [9.0_c_float, 9.0_c_float])
            call push_font(.false., 18.0_c_float)
         endif
         call both_button('In the child')
      endif
      call igEndChild()
      call ui_end_child(ctx)
      call status('rchild')
      call check_style('after EndChild')
      if (leak) then
         call igPushItemFlag(ImGuiItemFlags_ButtonRepeat, .true._c_bool)
         call ui_push_item_flag(ctx, int(ImGuiItemFlags_ButtonRepeat, int32), .true.)
         call igBeginDisabled(.true._c_bool)
         call ui_begin_disabled(ctx)
         call igBeginGroup()
         call ui_begin_group(ctx)
         call push_color_u32(int(ImGuiCol_CheckMark, int32), packed(10_int32, 250_int32, 90_int32, 255_int32))
         call push_var_float(int(ImGuiStyleVar_FrameBorderSize, int32), 2.0_c_float)
         call push_font(.true., 13.0_c_float)
         call both_text('Left open')
      endif
      call both_button('Fix up')
   endif
   call both_end()
   call check_style('after End of Recover')
   endsubroutine win_recover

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

   subroutine both_text(text)
   !< `TextUnformatted` on both sides.
   character(len=*), intent(in) :: text !< Text.

   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text(ctx, text)
   call status(text)
   endsubroutine both_text

   subroutine both_same_line()
   !< `SameLine()` on both sides.

   call igSameLine(0.0_c_float, -1.0_c_float)
   call ui_same_line(ctx)
   endsubroutine both_same_line

   subroutine both_button(label, sx, sy)
   !< `Button` on both sides.
   character(len=*), intent(in)           :: label  !< Label.
   real(c_float),    intent(in), optional :: sx, sy !< Size.
   real(c_float)                          :: s(2)   !< Size.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   call pressed(label, logical(igButton(label // c_null_char, im_vec2(s(1), s(2)))), ui_button(ctx, label, s(1), s(2)))
   call status(label)
   endsubroutine both_button

   subroutine both_checkbox(label, k)
   !< `Checkbox` on both sides, the value `k`.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: k     !< Value.

   call pressed(label, logical(igCheckbox(label // c_null_char, c_loc(chk_g(k)))), ui_checkbox(ctx, label, chk_b(k)))
   if (logical(chk_g(k)) .neqv. chk_b(k)) call fail('frame ' // itoa(frame_now) // ' ' // label // ': values differ')
   call status(label)
   endsubroutine both_checkbox

   subroutine push_color_u32(idx, col)
   !< `PushStyleColor(idx, ImU32)` on both sides.
   integer(int32),     intent(in) :: idx !< Colour.
   integer(c_int32_t), intent(in) :: col !< Packed colour.

   call igPushStyleColor_U32(int(idx, c_int), int(col, c_int))
   call ui_push_style_color(ctx, idx, col)
   call check_style('PushStyleColor(U32) ' // itoa(idx))
   endsubroutine push_color_u32

   subroutine push_color_vec4(idx, col)
   !< `PushStyleColor(idx, ImVec4)` on both sides.
   integer(int32), intent(in) :: idx    !< Colour.
   real(c_float),  intent(in) :: col(4) !< Colour.

   call igPushStyleColor_Vec4(int(idx, c_int), im_vec4(col(1), col(2), col(3), col(4)))
   call ui_push_style_color(ctx, idx, col)
   call check_style('PushStyleColor(Vec4) ' // itoa(idx))
   endsubroutine push_color_vec4

   subroutine pop_color(n)
   !< `PopStyleColor(n)` on both sides.
   integer(int32), intent(in) :: n !< Pops.

   call igPopStyleColor(int(n, c_int))
   call ui_pop_style_color(ctx, n)
   call check_style('PopStyleColor ' // itoa(n))
   endsubroutine pop_color

   subroutine push_var_float(idx, v)
   !< `PushStyleVar(idx, float)` on both sides.
   integer(int32), intent(in) :: idx !< Variable.
   real(c_float),  intent(in) :: v   !< Value.

   call igPushStyleVar_Float(int(idx, c_int), v)
   call ui_push_style_var(ctx, idx, v)
   call check_style('PushStyleVar(float) ' // itoa(idx))
   endsubroutine push_var_float

   subroutine push_var_vec2(idx, v)
   !< `PushStyleVar(idx, ImVec2)` on both sides.
   integer(int32), intent(in) :: idx  !< Variable.
   real(c_float),  intent(in) :: v(2) !< Value.

   call igPushStyleVar_Vec2(int(idx, c_int), im_vec2(v(1), v(2)))
   call ui_push_style_var(ctx, idx, v)
   call check_style('PushStyleVar(ImVec2) ' // itoa(idx))
   endsubroutine push_var_vec2

   subroutine push_var_x(idx, v)
   !< `PushStyleVarX` on both sides.
   integer(int32), intent(in) :: idx !< Variable.
   real(c_float),  intent(in) :: v   !< Value.

   call igPushStyleVarX(int(idx, c_int), v)
   call ui_push_style_var_x(ctx, idx, v)
   call check_style('PushStyleVarX ' // itoa(idx))
   endsubroutine push_var_x

   subroutine push_var_y(idx, v)
   !< `PushStyleVarY` on both sides.
   integer(int32), intent(in) :: idx !< Variable.
   real(c_float),  intent(in) :: v   !< Value.

   call igPushStyleVarY(int(idx, c_int), v)
   call ui_push_style_var_y(ctx, idx, v)
   call check_style('PushStyleVarY ' // itoa(idx))
   endsubroutine push_var_y

   subroutine pop_var(n)
   !< `PopStyleVar(n)` on both sides.
   integer(int32), intent(in) :: n !< Pops.

   call igPopStyleVar(int(n, c_int))
   call ui_pop_style_var(ctx, n)
   call check_style('PopStyleVar ' // itoa(n))
   endsubroutine pop_var

   subroutine push_field(name, v, count)
   !< FIGURE's by-name push (`fig_push_style_var`) and B's by field index.
   character(len=*), intent(in) :: name  !< Field.
   real(c_float),    intent(in) :: v(2)  !< Value(s).
   integer(int32),   intent(in) :: count !< Values.
   integer(int32)               :: s     !< Status.

   s = int(fig_push_style_var(0_c_int, name, len(name, c_int), real(v, c_double), int(count, c_int)), int32)
   call ui_push_style_field(ctx, style_var_index(name), v)
   call check_style('fig_push_style_var ' // name, s)
   endsubroutine push_field

   subroutine push_font(proggy, size)
   !< `PushFont(font, size)` on both sides (FIGURE's font or ProggyClean).
   logical,       intent(in) :: proggy !< ProggyClean (else FIGURE's font).
   real(c_float), intent(in) :: size   !< Size before scaling (0: the current).

   if (proggy) then
      call igPushFont(dprog, size)
      call ui_push_font(ctx, bprog, size)
   else
      call igPushFont(c_null_ptr, size)
      call ui_push_font(ctx, size_base=size)
   endif
   call check_style('PushFont ' // ftoa(size))
   endsubroutine push_font

   subroutine pop_font()
   !< `PopFont` on both sides.

   call igPopFont()
   call ui_pop_font(ctx)
   call check_style('PopFont')
   endsubroutine pop_font

   subroutine align_begin(id, where)
   !< `fig_align_begin` and `ui_fig_align_begin`.
   character(len=*), intent(in) :: id    !< Group.
   integer(int32),   intent(in) :: where !< 1 centre, 2 right, 0 not moved.
   integer(int32)               :: s     !< Status.
   real(c_float)                :: x0    !< B's cursor before.

   x0 = ctx%windows(ctx%current_window)%cursor_pos(1)
   s = int(fig_align_begin(id, len(id, c_int), int(where, c_int)), int32)
   if (s /= 0_int32) call fail('fig_align_begin ' // id // ' failed')
   if (.not. ui_fig_align_begin(ctx, id, where)) call fail('ui_fig_align_begin ' // id // ' refused')
   if (ctx%windows(ctx%current_window)%cursor_pos(1) /= x0) nshift = nshift + 1_int32
   endsubroutine align_begin

   subroutine align_end(id)
   !< `fig_align_end` and `ui_fig_align_end`; the group's rect compared.
   character(len=*), intent(in) :: id !< Group.
   logical                      :: rd !< One more frame wanted.

   call fig_align_end()
   call ui_fig_align_end(ctx, rd)
   if (rd) nredraw = nredraw + 1_int32
   call status('align ' // id)
   endsubroutine align_end

   subroutine align_next(width, where)
   !< `fig_align_next` and `ui_fig_align_next`.
   real(real64),   intent(in) :: width !< Item's width.
   integer(int32), intent(in) :: where !< 1 centre, 2 right.
   real(c_float)              :: x0    !< B's cursor before.

   x0 = ctx%windows(ctx%current_window)%cursor_pos(1)
   call fig_align_next(real(width, c_double), int(where, c_int))
   call ui_fig_align_next(ctx, width, where)
   if (ctx%windows(ctx%current_window)%cursor_pos(1) /= x0) nshift = nshift + 1_int32
   endsubroutine align_next

   ! checks

   subroutine check_style(where, stat)
   !< The two styles compared whole (every field FIGURE names, every colour, FontSizeBase), and the current font and
   !< its size.
   character(len=*), intent(in)           :: where !< After what.
   integer(int32),   intent(in), optional :: stat  !< A native call's status (0 expected).
   real(c_float),    pointer              :: col(:), st(:) !< A colour; the style's first floats.
   real(c_double)                         :: dv(2) !< Dear ImGui's value.
   real(c_float)                          :: bv(2) !< B's.
   integer(c_int)                         :: n     !< Values.
   integer(int32)                         :: i, k, s !< Field, colour, status.
   character(len=:), allocatable          :: nm    !< Field's name.
   logical                                :: same  !< The current fonts correspond.

   nstyles = nstyles + 1_int64
   if (present(stat)) then
      if (stat /= 0_int32) call fail('frame ' // itoa(frame_now) // ' ' // where // ': the native call failed')
   endif
   do k = 0_int32, int(ImGuiCol_COUNT, int32) - 1_int32
      call c_f_pointer(igGetStyleColorVec4(int(k, c_int)), col, [4])
      nvalues = nvalues + 4_int64
      if (any(col /= ctx%style%colors(:, k))) then
         call fail('frame ' // itoa(frame_now) // ' ' // where // ': colour ' // itoa(k) // ' differs')
         exit
      endif
   enddo
   do i = 1_int32, UI_STYLE_VARS
      nm = trim(style_var_name(i))
      dv = 0.0_c_double
      n = 0_c_int
      s = int(fig_style_var(0_c_int, nm, len(nm, c_int), 0_c_int, dv, n), int32)
      call style_get_var(ctx%style, i, bv)
      nvalues = nvalues + int(n, int64)
      if (s /= 0_int32) then
         call fail('fig_style_var ' // nm // ' failed')
      elseif (dv(1) /= real(bv(1), c_double) .or. (n == 2_c_int .and. dv(2) /= real(bv(2), c_double))) then
         call fail('frame ' // itoa(frame_now) // ' ' // where // ': ' // nm // ' differs: Dear ' // &
                   ftoa(real(dv(1), c_float)) // ' ' // ftoa(real(dv(2), c_float)) // ', B ' // ftoa(bv(1)) // ' ' // &
                   ftoa(bv(2)))
         exit
      endif
   enddo
   call c_f_pointer(igGetStyle(), st, [4])
   nvalues = nvalues + 3_int64
   if (st(1) /= ctx%style%font_size_base) call fail('frame ' // itoa(frame_now) // ' ' // where // &
                                                    ': FontSizeBase differs: Dear ' // ftoa(st(1)) // ', B ' // &
                                                    ftoa(ctx%style%font_size_base))
   if (igGetFontSize() /= ctx%font_size) call fail('frame ' // itoa(frame_now) // ' ' // where // &
                                                   ': the font size differs: Dear ' // ftoa(igGetFontSize()) // ', B ' // &
                                                   ftoa(ctx%font_size))
   same = (c_associated(igGetFont(), dfont) .and. ctx%font == bfont) .or. &
          (c_associated(igGetFont(), dprog) .and. ctx%font == bprog)
   if (.not. same) call fail('frame ' // itoa(frame_now) // ' ' // where // ': the current fonts differ')
   endsubroutine check_style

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
   qg(5) = logical(igIsItemClicked(0_c_int))
   qb(5) = ui_is_item_clicked(ctx, 0_int32)
   qg(6) = logical(igIsItemVisible())
   qb(6) = ui_is_item_visible(ctx)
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
   if (int(igGetMouseCursor(), int32) /= ctx%mouse_cursor) &
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': the mouse cursor differs')
   endsubroutine status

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

   ! B alone

   subroutine b_alone()
   !< B's stacks and repairs where Dear ImGui's would assert or be reached by FIGURE's own repair: pops without
   !< pushes, a wrong kind of variable, a window and a child left open at the end of the frame, the stacks grown past
   !< their first allocation and brought back.
   integer(int32)  :: e0, k    !< Errors before, counter.
   real(c_float)   :: kept(4)  !< A colour kept.
   real(c_float)   :: fp(2)    !< Frame padding kept.
   real(c_float)   :: fs, fb   !< Font size, size base kept.
   logical         :: v        !< Begin's result.

   call ui_new_frame(ctx, 1.0_c_float / 60.0_c_float)
   v = ui_begin(ctx, 'Alone')
   kept = ctx%style%colors(:, ImGuiCol_Button)
   fp = ctx%style%frame_padding
   fs = ctx%font_size
   fb = ctx%style%font_size_base
   e0 = ctx%error_count
   nbmsg = 0_int32
   call ui_pop_style_color(ctx)
   call ui_pop_style_var(ctx, 3_int32)
   call ui_pop_font(ctx)
   call ui_push_style_var(ctx, int(ImGuiStyleVar_FramePadding, int32), 3.0_c_float) ! a pair's variable, one number
   call ui_push_style_var(ctx, int(ImGuiStyleVar_Alpha, int32), [1.0_c_float, 1.0_c_float]) ! a number's, a pair
   call ui_push_style_var_x(ctx, int(ImGuiStyleVar_Alpha, int32), 1.0_c_float)
   call ui_push_style_var(ctx, 99_int32, 1.0_c_float)
   call ui_push_style_color(ctx, -1_int32, kept)
   if (ctx%error_count - e0 /= 8_int32) call fail('B alone: wrong pops and pushes counted ' // itoa(ctx%error_count - e0))
   call b_messages('wrong pops and pushes', [character(len=64) :: 'Calling PopStyleColor() too many times!', &
                   'Calling PopStyleVar() too many times!', 'Calling PopFont() too many times!',          &
                   'Calling PushStyleVar() variant with wrong type!', 'Calling PushStyleVar() variant with wrong type!', &
                   'Calling PushStyleVar() variant with wrong type!', 'Calling PushStyleVar() variant with wrong type!'])
   if (ctx%n_color_stack /= 0_int32 .or. ctx%n_var_stack /= 0_int32 .or. ctx%n_font_stack /= 0_int32) &
      call fail('B alone: a wrong push or pop changed a stack')
   ! the stacks grown past their first allocation (16) and popped back
   do k = 1_int32, 40_int32
      call ui_push_style_color(ctx, int(ImGuiCol_Button, int32), [real(k, c_float) / 40.0_c_float, 0.0_c_float, &
                                                                  0.0_c_float, 1.0_c_float])
      call ui_push_style_var(ctx, int(ImGuiStyleVar_FramePadding, int32), [real(k, c_float), 1.0_c_float])
      call ui_push_font(ctx, size_base=real(8_int32 + k, c_float))
   enddo
   if (ctx%font_size /= 48.0_c_float .or. ctx%style%frame_padding(1) /= 40.0_c_float) &
      call fail('B alone: the 40th pushes not current')
   call ui_pop_style_color(ctx, 40_int32)
   call ui_pop_style_var(ctx, 40_int32)
   do k = 1_int32, 40_int32
      call ui_pop_font(ctx)
   enddo
   if (any(ctx%style%colors(:, ImGuiCol_Button) /= kept) .or. any(ctx%style%frame_padding /= fp) .or. &
       ctx%font_size /= fs .or. ctx%style%font_size_base /= fb) call fail('B alone: 40 pushes not undone')
   ! a window and a child left open, pushes in both: the frame's end repairs them
   e0 = ctx%error_count
   nbmsg = 0_int32
   call ui_push_style_color(ctx, int(ImGuiCol_Button, int32), [1.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float])
   v = ui_begin(ctx, 'Left open')
   call ui_push_style_var(ctx, int(ImGuiStyleVar_FramePadding, int32), [7.0_c_float, 7.0_c_float])
   v = ui_begin_child(ctx, 'open child', 0.0_c_float, 50.0_c_float)
   call ui_push_font(ctx, size_base=30.0_c_float)
   call ui_end_frame(ctx)
   ! errors: 3 windows (the child, 'Left open', 'Alone'), the font, the variable, the colour
   if (ctx%error_count - e0 /= 6_int32) call fail('B alone: the frame''s end repaired ' // itoa(ctx%error_count - e0))
   call b_messages('the frame''s end', [character(len=64) :: 'Missing EndChild()', 'Missing PopFont()', &
                   'Missing End()', 'Missing PopStyleVar()', 'Missing End()', 'Missing PopStyleColor()'])
   if (ctx%n_stack /= 0_int32 .or. ctx%n_color_stack /= 0_int32 .or. ctx%n_var_stack /= 0_int32 .or. &
       ctx%n_font_stack /= 0_int32) call fail('B alone: stacks left after the frame''s end')
   if (any(ctx%style%colors(:, ImGuiCol_Button) /= kept) .or. any(ctx%style%frame_padding /= fp) .or. &
       ctx%font_size /= fs .or. ctx%style%font_size_base /= fb) call fail('B alone: the frame''s end did not restore')
   ! recovery off: nothing repaired
   ctx%config_error_recovery = .false.
   call ui_new_frame(ctx, 1.0_c_float / 60.0_c_float)
   v = ui_begin(ctx, 'No recovery')
   call ui_push_style_var(ctx, int(ImGuiStyleVar_FramePadding, int32), [5.0_c_float, 5.0_c_float])
   call ui_end(ctx)
   if (ctx%n_var_stack /= 1_int32) call fail('B alone: repaired with the recovery off')
   call ui_pop_style_var(ctx)
   call ui_end_frame(ctx)
   ctx%config_error_recovery = .true.
   write(output_unit, '(A,I0)') 'figure_test_ui_stacks: B alone, errors counted ', ctx%error_count
   endsubroutine b_alone

   ! helpers

   subroutine on_b_error(c, user_data, msg) bind(C)
   !< B's error callback (`ctx%error_callback`, Dear ImGui's `ImGuiErrorCallback`): the message kept for the frame.
   type(c_ptr), value              :: c         !< Context (null).
   type(c_ptr), value              :: user_data !< User data (null).
   type(c_ptr), value              :: msg       !< Message, NUL-terminated.
   character(kind=c_char), pointer :: m(:)      !< Its bytes.
   integer                         :: k         !< Byte.

   nbmsg = nbmsg + 1_int32
   if (nbmsg > BMSG_MAX) return
   bmsg(nbmsg) = ''
   call c_f_pointer(msg, m, [64])
   do k = 1, 64
      if (m(k) == c_null_char) exit
      bmsg(nbmsg)(k:k) = m(k)
   enddo
   if (c_associated(c) .or. c_associated(user_data)) call fail('B''s error callback: a context or user data given')
   endsubroutine on_b_error

   subroutine b_messages(what, expected)
   !< B's error messages since `nbmsg` was reset: `expected`, in order (Dear ImGui's texts).
   character(len=*),  intent(in) :: what        !< The case.
   character(len=64), intent(in) :: expected(:) !< Messages.
   integer(int32)                :: k           !< Message.

   if (nbmsg /= size(expected, kind=int32)) then
      call fail('B alone: ' // what // ': error messages ' // itoa(nbmsg) // ', expected ' // &
                itoa(size(expected, kind=int32)))
      return
   endif
   do k = 1_int32, nbmsg
      if (bmsg(k) /= expected(k)) call fail('B alone: ' // what // ': message ' // itoa(k) // ' "' // trim(bmsg(k)) // &
                                            '", expected "' // trim(expected(k)) // '"')
   enddo
   endsubroutine b_messages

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
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_stacks: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   pure function packed(r, g, b, a) result(col)
   !< `IM_COL32(r, g, b, a)`.
   integer(int32), intent(in) :: r, g, b, a !< Components, 0-255.
   integer(c_int32_t)         :: col        !< Packed colour.

   col = ior(ior(r, ishft(g, 8_int32)), ior(ishft(b, 16_int32), ishft(a, 24_int32)))
   endfunction packed

   pure function count_sub(s, sub) result(n)
   !< Occurrences of `sub` in `s`.
   character(len=*), intent(in) :: s   !< Text.
   character(len=*), intent(in) :: sub !< Searched.
   integer(int32)               :: n   !< Occurrences.
   integer(int32)               :: i, j !< Positions.

   n = 0_int32
   i = 1_int32
   do
      j = index(s(i:), sub)
      if (j == 0) exit
      n = n + 1_int32
      i = i + j - 1_int32 + len(sub, int32)
      if (i > len(s, int32)) exit
   enddo
   endfunction count_sub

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
endmodule figure_test_ui_stacks_state

program figure_test_ui_stacks
!< figure_test_ui_stacks, the Fortran core's style and font stacks and FIGURE's aligned groups against Dear ImGui's
!< and the native layer's: style values, item rects, lists, pictures, error recovery.
!<
!< szaghi/figure#15 P18: see figure_test_ui_stacks_state.
use figure_test_ui_stacks_state, only : run

implicit none

call run()
endprogram figure_test_ui_stacks
