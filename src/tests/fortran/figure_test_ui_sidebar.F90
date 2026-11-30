!< figure_test_ui_sidebar_state, figure_test_ui_sidebar's state and checks (its frame hook is a module procedure).
module figure_test_ui_sidebar_state
!< figure_test_ui_sidebar_state, figure_test_ui_sidebar's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P18, Implementation B: the main viewport's work area and FIGURE's side bars, and `TextEx`'s
!< long-text path. A headless application runs NF frames; before each frame the same scripted mouse events are queued
!< to Dear ImGui's IO and to B's context, and the same UI is built on both sides:
!< - the main menu bar as FIGURE makes it: `BeginMainMenuBar` at the start of the frame (a text and two buttons) and
!<   again at its end, appended to (a button), as the native layer's frame bar opens and closes it; from frame
!<   TALL_FROM on the taller bar of `frame_bar_begin` (`BeginViewportSideBar("##MainMenuBar")` with the menu bar
!<   offset and the frame padding that centre the menus in it, Dear ImGui's `NextWindowData.MenuBarOffsetMinVal`
!<   written at its offset in the context, found at run time and checked);
!< - side bars on the four edges as `fig_begin_side_bar` makes them (`NoScrollbar`, `NoScrollWithMouse`,
!<   `NoSavedSettings`): a tool bar at the top, bars on the left and the right, a status bar at the bottom; the left
!<   bar widened and the status bar left out for some frames;
!< - windows placed relative to the work area (`GetMainViewport()->WorkPos`, `WorkSize`): a scrolled window at its
!<   corner, a window centred at a fraction of it with a size from it (as the file browser's), a notification at its
!<   bottom-right corner with size constraints from it (as `draw_notifications`), a window dragged by its title bar
!<   far outside it (clamped to the work rect less the visibility padding), an auto-resized window larger than it
!<   (its size bounded by the work size less the safe area);
!< - in the scrolled window long texts (`TextUnformatted` and `TextEx` of several thousand lines, over 2000 bytes:
!<   the long-text path, with and without the widths of the clipped lines; wrapped texts over 2000 bytes, at the
!<   window's edge and at a position) scrolled by the wheel, the scrollbar and `SetScrollY` so that lines are skipped
!<   above and below the clip rect.
!<
!< Compared, to the bit: after each NewFrame the main viewport's position, size, work position and work size; after
!< each Begin the window's position and size; after each item its rect, its hovered state, a button's result; the
!< scrolled window's scroll and largest scroll. After each frame's `Render` (the native layer's frame hook) Dear
!< ImGui's draw data against B's frame (`ui_render`), list by list: commands, indices, vertices (positions and colours
!< to the bit, texture coordinates mapped through each atlas's rectangles), then the pictures through
!< figure_render_cpu (no pixel's channel may differ by more than 2). B's fonts are Dear ImGui's current font's
!< sources, its style FIGURE's theme (checked colour by colour).
!<
!< The characters are loaded in an order (`GLYPHS`: a `@` between the `q` and the `h`) that keeps the shown glyphs'
!< left edges off the left border of both atlas textures: a glyph packed at x = 0 has no padding column on its left,
!< so the CPU renderer's bilinear sampling of its left edge differs from the other atlas's (in the natural order
!< B's `h` lands there: 1498 pixels over the threshold, by 3 levels), an atlas layout residual unrelated to the
!< side bars and the texts (the draw lists are identical). The glyphs at x = 0 are printed at the start and the end.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_int, c_int16_t, &
                                        c_int32_t, c_int64_t, c_int8_t, c_loc, c_null_char, c_null_funptr, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : im_vec2, igBegin, igBeginMainMenuBar, igBeginMenuBar, igButton, igCalcTextSize, igDummy,     &
                          igEnd, igEndMainMenuBar, igGetCurrentContext, igGetDrawListSharedData, igGetFont,            &
                          igGetFontSize, igGetFrameHeight, igGetIO_Nil, igGetItemRectMax, igGetItemRectMin,            &
                          igGetMainViewport, igGetScrollMaxY, igGetScrollY, igGetStyle, igGetStyleColorVec4,           &
                          igGetWindowPos, igGetWindowSize, igIsItemHovered, igPopStyleVar, igPopTextWrapPos,           &
                          igPushStyleVar_Float, igPushStyleVar_Vec2, igPushTextWrapPos, igSameLine,                    &
                          igSetNextWindowPos, igSetNextWindowSize, igSetScrollY_Float, igTextUnformatted
use figure_cimgui_enums, only : ImGuiCol_COUNT, ImGuiCond_Always, ImGuiCond_FirstUseEver, ImGuiDir_Down, ImGuiDir_Left, &
                                ImGuiDir_Right, ImGuiDir_Up, ImGuiStyleVar_FramePadding, ImGuiStyleVar_WindowBorderSize, &
                                ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_MenuBar, ImGuiWindowFlags_NoCollapse, &
                                ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_NoDocking,                               &
                                ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoNav,    &
                                ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoScrollbar,                         &
                                ImGuiWindowFlags_NoScrollWithMouse
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line, ui_dummy, ui_push_text_wrap_pos, ui_pop_text_wrap_pos, ui_text_item,      &
                             ui_get_scroll_y, ui_get_scroll_max_y, ui_set_scroll_y, ui_get_frame_height
use figure_ui_render, only : ui_render, ui_set_font
use figure_ui_style, only : style_default_theme
use figure_ui_widgets, only : ui_text, ui_button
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

type, bind(C) :: dear_viewport
   !< `ImGuiViewport`'s first members (imgui.h, 1.93).
   integer(c_int) :: id, flags                    !< ID, Flags.
   real(c_float)  :: pos(2), size(2), fb_scale(2) !< Pos, Size, FramebufferScale.
   real(c_float)  :: work_pos(2), work_size(2)    !< WorkPos, WorkSize.
endtype dear_viewport

interface
   function igBeginViewportSideBar(name, viewport, dir, axis_size, flags) result(res) bind(C, name='igBeginViewportSideBar')
   !< ImGui::BeginViewportSideBar, imgui_internal.h.
   import :: c_bool, c_char, c_float, c_int, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: name(*)   !< C `const char*`.
   type(c_ptr),            value      :: viewport  !< C `ImGuiViewport*`.
   integer(c_int),         value      :: dir       !< C `ImGuiDir`.
   real(c_float),          value      :: axis_size !< C `float`.
   integer(c_int),         value      :: flags     !< C `ImGuiWindowFlags`.
   logical(c_bool)                    :: res       !< Begin's result.
   endfunction igBeginViewportSideBar

   subroutine igTextEx(text, text_end, flags) bind(C, name='igTextEx')
   !< ImGui::TextEx, imgui_internal.h.
   import :: c_char, c_int, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: text(*)  !< C `const char*`.
   type(c_ptr),            value      :: text_end !< C `const char*` (null).
   integer(c_int),         value      :: flags    !< C `ImGuiTextFlags`.
   endsubroutine igTextEx

   subroutine igSetNextWindowSizeConstraints(size_min, size_max, cb, data) bind(C, name='igSetNextWindowSizeConstraints')
   !< ImGui::SetNextWindowSizeConstraints, imgui.h.
   import :: c_ptr, im_vec2
   implicit none
   type(im_vec2), value :: size_min !< C `ImVec2`.
   type(im_vec2), value :: size_max !< C `ImVec2`.
   type(c_ptr),   value :: cb       !< C `ImGuiSizeCallback` (null).
   type(c_ptr),   value :: data     !< C `void*`.
   endsubroutine igSetNextWindowSizeConstraints

   subroutine igBringWindowToDisplayFront(window) bind(C, name='igBringWindowToDisplayFront')
   !< ImGui::BringWindowToDisplayFront, imgui_internal.h.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: window !< C `ImGuiWindow*`.
   endsubroutine igBringWindowToDisplayFront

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
integer(int32), parameter :: NF = 76_int32           !< Frames.
integer(int32), parameter :: TALL_FROM = 42_int32    !< First frame of the taller main menu bar.
real(c_float),  parameter :: TALL_H = 31.0_c_float   !< The taller bar's height [pixels].
integer(int32), parameter :: N_LONG1 = 3000_int32    !< Lines of the first long text.
integer(int32), parameter :: N_LONG2 = 700_int32     !< Lines of the wrapped long text.
integer(int32), parameter :: N_LONG3 = 1200_int32    !< Lines of the long text measured whole.
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: CTX_SIZE = 11640_int32  !< sizeof(ImGuiContext) (1.93, FIGURE's build).
integer(int32), parameter :: OG_CURRENT = 5664_int32 !< offsetof(ImGuiContext, CurrentWindow).
integer(int32), parameter :: OW_FLAGS = 20_int32     !< offsetof(ImGuiWindow, Flags).
integer(int32), parameter :: ONW_POS = 20_int32      !< offsetof(ImGuiNextWindowData, PosVal).
integer(int32), parameter :: ONW_MENU = 168_int32    !< offsetof(ImGuiNextWindowData, MenuBarOffsetMinVal).
integer(int32), parameter :: OS_FRAME_PAD = 76_int32, OS_SAFE_PAD = 300_int32 !< ImGuiStyle offsets.
character(len=*), parameter :: GLYPHS = 'abcdefgq@hijklmnopqrstuvwxyzABCDEFGHIJKLMNWOPQRSTUVXYZ01234567~89 .,;:!?''"#%&()' &
                                        //'*+-/<=>[]_{|}@$^' !< The characters the UI uses, loaded first (see the header).
character(len=*), parameter :: WORDS = 'alpha beta gamma delta epsilon zeta eta theta iota kappa lambda mu nu xi omicron ' &
                                       //'pi rho sigma tau upsilon phi chi psi omega ' !< Words of the long texts.

type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
type(c_ptr)                :: io_ptr            !< Dear ImGui's IO.
integer(c_int8_t), pointer :: io_raw(:)         !< IO bytes.
integer(c_int8_t), pointer :: g_raw(:)          !< Dear ImGui's context bytes.
integer(c_int8_t), pointer :: st_raw(:)         !< Dear ImGui's style bytes.
integer(int32)             :: og_menu = -1_int32 !< offsetof(ImGuiContext, NextWindowData.MenuBarOffsetMinVal).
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
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's).
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npressed = 0_int32 !< Buttons pressed (both agreeing).
integer(int32)             :: nhover_frames = 0_int32 !< Frames with an item hovered (B).
integer(int32)             :: nactive_frames = 0_int32 !< Frames with an item active (B).
integer(int32)             :: nwork = 0_int32   !< Work rects compared.
integer(int32)             :: nwin = 0_int32    !< Window rects compared.
integer(int32)             :: nitem = 0_int32   !< Item rects compared.
integer(int32)             :: nclamp_min = 0_int32 !< Frames the dragged window is clamped at the work area's top-left.
integer(int32)             :: nclamp_max = 0_int32 !< ... at its bottom-right.
integer(int32)             :: nbig = 0_int32    !< Frames the large auto-resized window is bounded by the work size.
integer(int32)             :: nwork_changes = 0_int32 !< Frames the work rect changed.
integer(int32)             :: nskip_above = 0_int32 !< Frames the long texts had lines above the clip rect.
real(c_float)              :: last_work(4) = 0.0_c_float !< Last frame's work rect (B's).
real(c_float)              :: max_scroll = 0.0_c_float !< Largest scroll of the long texts' window.
character(len=:), allocatable :: long1, long2, long3 !< Long texts, null-terminated.
integer(int32)             :: n1, n2, n3        !< Their lengths (without the null).
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_sidebar: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call c_f_pointer(igGetCurrentContext(), g_raw, [CTX_SIZE])
   call c_f_pointer(igGetStyle(), st_raw, [OS_SAFE_PAD + 8_int32])
   call setup()
   call find_menu_offset()
   call make_long_texts()
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_test_ui_sidebar: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT), rd_bool(io_raw, OI_WANT_TEXT))
      call script(f)
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   armed = .true.
   if (.not. app%next_frame()) error stop 'figure_test_ui_sidebar: next_frame returned false headless'
   armed = .false.
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   write(output_unit, '(2A)') 'figure_test_ui_sidebar: glyphs at x = 0 at the end: ', glyphs_at_x0()
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_sidebar: frames compared ', nframes, ', lists ', &
      nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_sidebar: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_sidebar: work rects compared ', nwork, &
      ' (changed ', nwork_changes, '), window rects ', nwin, ', item rects ', nitem, ', pressed ', npressed
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,F9.1)') 'figure_test_ui_sidebar: frames clamped top-left ', nclamp_min, &
      ', bottom-right ', nclamp_max, ', auto-fit bounded ', nbig, ', lines skipped above ', nskip_above, &
      ', largest scroll ', max_scroll
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_sidebar: frames hovered ', nhover_frames, ', frames active ', &
      nactive_frames
   ok = nfail == 0_int32 .and. nframes >= NF - 1_int32 .and. npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. &
        nwork >= NF .and. nwork_changes >= 4_int32 .and. npressed >= 4_int32 .and. nclamp_min > 0_int32 .and. &
        nclamp_max > 0_int32 .and. nbig > 0_int32 .and. nskip_above >= 10_int32 .and. nhover_frames >= 10_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_sidebar: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! setup

   subroutine find_menu_offset()
   !< Dear ImGui's `NextWindowData` found in its context (`SetNextWindowPos` of a marker, read back, its condition
   !< checked), the marker withdrawn; `MenuBarOffsetMinVal` is at its offset in the structure (checked at frame 1:
   !< `BeginMainMenuBar` resets it to zero).
   real(c_float), parameter :: MX = 12345.625_c_float, MY = -9876.375_c_float !< Marker.
   integer(int32)           :: k  !< Offset.

   call igSetNextWindowPos(im_vec2(MX, MY), ImGuiCond_Always, im_vec2(0.0_c_float, 0.0_c_float))
   do k = 0_int32, CTX_SIZE - 8_int32, 4_int32
      if (rd_f32(g_raw, k) == MX .and. rd_f32(g_raw, k + 4_int32) == MY) then
         if (rd_i32(g_raw, k - ONW_POS + 4_int32) == int(ImGuiCond_Always, int32)) then
            og_menu = k - ONW_POS + ONW_MENU
            call wr_i32(g_raw, k - ONW_POS, 0_int32) ! HasFlags: the marker withdrawn
            exit
         endif
      endif
   enddo
   if (og_menu < 0_int32) call fail('NextWindowData not found in the context')
   endsubroutine find_menu_offset

   subroutine make_long_texts()
   !< The long texts: lines of words of varying lengths (from the characters loaded), null-terminated.
   integer(int32) :: k !< Line.

   long1 = ''
   do k = 1_int32, N_LONG1
      long1 = long1 // 'Line ' // itoa(k) // ': ' // some_words(k, 1_int32 + mod(k * 7_int32, 13_int32))
      if (k < N_LONG1) long1 = long1 // achar(10)
   enddo
   n1 = len(long1, kind=int32)
   long1 = long1 // c_null_char
   long2 = ''
   do k = 1_int32, N_LONG2
      long2 = long2 // 'Paragraph ' // itoa(k) // ' ' // some_words(k, 8_int32 + mod(k * 5_int32, 17_int32)) // achar(10)
   enddo
   n2 = len(long2, kind=int32)
   long2 = long2 // c_null_char
   long3 = ''
   do k = 1_int32, N_LONG3
      long3 = long3 // 'Measured ' // itoa(k) // ' ' // some_words(k + 3_int32, 1_int32 + mod(k * 11_int32, 9_int32))
      if (mod(k, 97_int32) == 0_int32) long3 = long3 // ' ' // some_words(k, 14_int32) ! a few wider lines
      if (k < N_LONG3) long3 = long3 // achar(10)
   enddo
   n3 = len(long3, kind=int32)
   long3 = long3 // c_null_char
   write(output_unit, '(A,3(1X,I0))') 'figure_test_ui_sidebar: long texts (bytes)', n1, n2, n3
   endsubroutine make_long_texts

   function some_words(seed, n) result(s)
   !< n words of the list, from one chosen by seed.
   integer(int32), intent(in)    :: seed !< Seed.
   integer(int32), intent(in)    :: n    !< Words.
   character(len=:), allocatable :: s    !< Words, space-separated.
   integer(int32)                :: j, a, b, m !< Counter, word's bounds, words in the list.

   m = 24_int32
   s = ''
   do j = 0_int32, n - 1_int32
      call nth_word(mod(seed + j * 3_int32, m), a, b)
      if (j > 0_int32) s = s // ' '
      s = s // WORDS(a:b)
   enddo
   endfunction some_words

   subroutine nth_word(i, a, b)
   !< The bounds of the i-th word (0-based) of the list.
   integer(int32), intent(in)  :: i    !< Word.
   integer(int32), intent(out) :: a, b !< Bounds.
   integer(int32)              :: j, k !< Counters.

   a = 1_int32
   do j = 1_int32, i
      k = index(WORDS(a:), ' ')
      a = a + k
   enddo
   b = a + index(WORDS(a:), ' ') - 2_int32
   endsubroutine nth_word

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
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_sidebar: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_sidebar: font size ', ctx%font_size
   ! the glyphs, then the ellipsis, loaded on both sides
   v = igCalcTextSize(GLYPHS // c_null_char, c_null_ptr, .false._c_bool, -1.0_c_float)
   ts = ui_calc_text_size(ctx, GLYPHS)
   if (v%x /= ts(1) .or. v%y /= ts(2)) call fail('the glyphs'' text size differs')
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   call c_f_pointer(ImFontBaked_FindGlyph(ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float), &
                                          wchar(ctx%atlas%font(bf)%ellipsis_char)), gp)
   ! the glyphs packed at x = 0 in Dear ImGui's atlas (no padding column on their left: see the header)
   write(output_unit, '(2A)') 'figure_test_ui_sidebar: glyphs at x = 0 in Dear ImGui''s atlas: ', glyphs_at_x0()
   endsubroutine setup

   function glyphs_at_x0() result(at0)
   !< The characters of `GLYPHS` whose glyphs Dear ImGui's atlas, then B's, packs at x = 0 (no padding column on their
   !< left).
   character(len=:), allocatable :: at0 !< The glyphs at x = 0, Dear ImGui's then B's.
   type(dear_font),    pointer   :: fp  !< Dear ImGui's font.
   type(dear_atlas),   pointer   :: ap  !< Its atlas.
   type(dear_texture), pointer   :: tp  !< Its texture.
   type(dear_glyph),   pointer   :: gp  !< A glyph.
   integer(int32)                :: j   !< Counter.
   integer(int32)                :: bk  !< B's bake.
   integer(int32)                :: g   !< B's glyph.

   call c_f_pointer(dfont, fp)
   call c_f_pointer(fp%owner_atlas, ap)
   call c_f_pointer(ap%tex_data, tp)
   at0 = ''
   do j = 1_int32, len(GLYPHS, kind=int32)
      call c_f_pointer(ImFontBaked_FindGlyph(ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float), &
                                             wchar(iachar(GLYPHS(j:j), int32))), gp)
      if (gp%u0 * real(tp%width, c_float) < 0.5_c_float) at0 = at0 // GLYPHS(j:j)
   enddo
   at0 = at0 // ', in B''s: '
   bk = atlas_baked(ctx%atlas, ctx%font, ctx%font_size)
   do j = 1_int32, len(GLYPHS, kind=int32)
      g = atlas_find_glyph(ctx%atlas, bk, iachar(GLYPHS(j:j), int32))
      if (g <= 0_int32) cycle
      if (ctx%atlas%baked(bk)%g_uv(1, g) * real(ctx%atlas%tex_w, c_float) < 0.5_c_float) at0 = at0 // GLYPHS(j:j)
   enddo
   endfunction glyphs_at_x0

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
   call get_environment_variable('FIGURE_TEST_UI_SIDEBAR_DUMP', dir, dl)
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

   subroutine e_btn(down)
   !< A left button event to both.
   logical, intent(in) :: down !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, 0_c_int, logical(down, c_bool))
   call io_add_mouse_button(ctx%io, 0_int32, down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel event to both.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call ImGuiIO_AddMouseWheelEvent(io_ptr, x, y)
   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine e_wheel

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

   function wnd(name) result(w)
   !< B's window of a name.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   if (w == 0_int32) error stop 'figure_test_ui_sidebar: a window of the script is missing'
   endfunction wnd

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: m(2) !< Mouse.
   integer(int32)             :: w    !< Window.

   m = ctx%io%mouse_pos
   select case (f)
   case (4) ! a button of the main menu bar: hover, press, release
      call aim('File')
   case (5, 9, 58, 62)
      call e_btn(.true.)
   case (6, 10, 59, 63)
      call e_btn(.false.)
   case (8) ! the left bar's button
      call aim('Tool A')
   case (12)
      call aim('Right 1')
   case (14)
      call aim('Move')
   case (16) ! drag Free far to the top-left: clamped
      w = wnd('Free')
      call e_pos(ctx%windows(w)%pos(1) + 40.0_c_float, ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%title_bar_height)
   case (17, 25)
      call e_btn(.true.)
   case (18)
      call e_pos(-150.0_c_float, -120.0_c_float)
   case (19)
      call e_pos(-420.0_c_float, -380.0_c_float)
   case (21, 28)
      call e_btn(.false.)
   case (23) ! then far to the bottom-right, by its body (its title bar is off the display, clamped there)
      w = wnd('Free')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 40.0_c_float, &
                 ctx%windows(w)%pos(2) + ctx%windows(w)%size(2) - 40.0_c_float)
   case (26)
      call e_pos(1100.0_c_float, 900.0_c_float)
   case (27)
      call e_pos(1300.0_c_float, 1000.0_c_float)
   case (30) ! the wheel over the long texts
      call aim('Long')
   case (31)
      call e_wheel(0.0_c_float, -2.0_c_float)
   case (32)
      call e_wheel(0.0_c_float, -3.0_c_float)
   case (36) ! the scrollbar of the long texts: a click in its track, a drag
      w = wnd('Long')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 0.5_c_float * ctx%style%scrollbar_size, &
                 ctx%windows(w)%inner_rect(2) + 0.6_c_float * (ctx%windows(w)%inner_rect(4) - ctx%windows(w)%inner_rect(2)))
   case (37)
      call e_btn(.true.)
   case (38, 39)
      call e_pos(m(1), m(2) + 25.0_c_float)
   case (40)
      call e_btn(.false.)
   case (46, 54)
      call aim('Long')
   case (47)
      call e_wheel(0.0_c_float, -4.0_c_float)
   case (55)
      call e_wheel(0.0_c_float, 2.0_c_float)
   case (57) ! the button appended to the main menu bar
      call aim('Help')
   case (61) ! the centred window's button
      call aim('OK')
   case (65) ! over the large auto-resized window
      call e_pos(400.0_c_float, 300.0_c_float)
   case (66)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (70)
      call aim('Ready')
   case (73)
      call e_pos(790.0_c_float, 595.0_c_float)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The side bars and windows of frame `f`, on both sides.
   integer(int32), intent(in) :: f !< Frame.

   call cmp_viewport(f)
   call main_bar_open(f)
   call side_bar('##toolbar', ImGuiDir_Up, 34.0_c_float, f)
   call side_bar('##left', ImGuiDir_Left, merge(150.0_c_float, 110.0_c_float, f >= 50_int32), f)
   call side_bar('##right', ImGuiDir_Right, 90.0_c_float, f)
   if (f < 50_int32 .or. f > 59_int32) call side_bar('##status', ImGuiDir_Down, 26.0_c_float, f)
   call win_long(f)
   call win_free()
   call win_browser()
   call win_note()
   if (f >= 64_int32 .and. f <= 69_int32) call win_big()
   call main_bar_close()
   endsubroutine script

   subroutine cmp_viewport(f)
   !< The main viewport after NewFrame: position, size, work position and size, to the bit.
   integer(int32), intent(in)   :: f  !< Frame.
   type(dear_viewport), pointer :: vp !< Dear ImGui's.
   real(c_float)                :: r(4) !< B's work rect.

   call c_f_pointer(igGetMainViewport(), vp)
   nwork = nwork + 1_int32
   if (any(vp%pos /= 0.0_c_float) .or. any(vp%size /= ctx%display_size)) call fail('frame ' // itoa(f) // &
      ': the main viewport''s rect differs: ' // ftoa(vp%pos(1)) // ' ' // ftoa(vp%pos(2)) // ' ' // ftoa(vp%size(1)) // &
      ' ' // ftoa(vp%size(2)))
   if (any(vp%work_pos /= ctx%work_pos) .or. any(vp%work_size /= ctx%work_size)) call fail('frame ' // itoa(f) // &
      ': work rect (Dear, B) ' // ftoa(vp%work_pos(1)) // ' ' // ftoa(vp%work_pos(2)) // ' ' // ftoa(vp%work_size(1)) // &
      ' ' // ftoa(vp%work_size(2)) // ' / ' // ftoa(ctx%work_pos(1)) // ' ' // ftoa(ctx%work_pos(2)) // ' ' // &
      ftoa(ctx%work_size(1)) // ' ' // ftoa(ctx%work_size(2)))
   r = ui_viewport_work_rect(ctx)
   if (any(r /= last_work)) nwork_changes = nwork_changes + 1_int32
   last_work = r
   endsubroutine cmp_viewport

   subroutine main_bar_open(f)
   !< The main menu bar opened first in the frame: Dear ImGui's `BeginMainMenuBar`, or from frame TALL_FROM the
   !< taller bar of the native layer's `frame_bar_begin`; a text and two buttons.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vg !< Dear ImGui's result.
   logical                    :: vb !< B's result.

   if (f < TALL_FROM) then
      if (f == 1_int32) then ! the offset checked: BeginMainMenuBar resets it
         call wr_f32(g_raw, og_menu, 777.5_c_float)
         call wr_f32(g_raw, og_menu + 4_int32, 333.25_c_float)
      endif
      vg = logical(igBeginMainMenuBar())
      if (f == 1_int32 .and. (rd_f32(g_raw, og_menu) /= 0.0_c_float .or. rd_f32(g_raw, og_menu + 4_int32) /= 0.0_c_float)) &
         call fail('MenuBarOffsetMinVal is not at the offset found')
      vb = ui_begin_main_menu_bar(ctx)
   else
      call tall_bar_begin(vg, vb)
   endif
   call check_l('main menu bar begun', vg, vb)
   if (.not. vb) return
   call cmp_window('##MainMenuBar')
   call both_text('FIGURE')
   call both_button('File')
   call both_button('Edit')
   call both_text('|')
   call igEndMainMenuBar()
   call ui_end_main_menu_bar(ctx)
   endsubroutine main_bar_open

   subroutine tall_bar_begin(vg, vb)
   !< The native layer's `frame_bar_begin` with a bar taller than a frame: the menu bar offset down by half the extra
   !< height, the frame padding that makes the menu bar the whole bar, `BeginViewportSideBar("##MainMenuBar")`, the
   !< settings flag cleared and the menu bar begun, on both sides.
   logical, intent(out) :: vg      !< Dear ImGui's result.
   logical, intent(out) :: vb      !< B's result.
   integer(int32)       :: fl      !< Flags.
   integer(int32)       :: cw      !< Dear ImGui's current window (bytes).
   integer(c_int8_t), pointer :: wb(:) !< Its bytes.
   real(c_float)        :: menu, extra, offy, pad, fp(2), sp(2) !< Frame height, extra, offset, padding, style.
   type(c_ptr)          :: wp      !< Window pointer.
   logical(c_bool)      :: mb      !< BeginMenuBar's result.
   logical              :: bb      !< B's BeginMenuBar's result.

   fl = ior(ior(ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoSavedSettings), ImGuiWindowFlags_MenuBar)
   ! Dear ImGui
   fp = [rd_f32(st_raw, OS_FRAME_PAD), rd_f32(st_raw, OS_FRAME_PAD + 4_int32)]
   sp = [rd_f32(st_raw, OS_SAFE_PAD), rd_f32(st_raw, OS_SAFE_PAD + 4_int32)]
   menu = igGetFrameHeight()
   extra = im_floor(0.5_c_float * (TALL_H - menu))
   offy = max(sp(2) - fp(2), 0.0_c_float) + extra
   call wr_f32(g_raw, og_menu, sp(1))
   call wr_f32(g_raw, og_menu + 4_int32, offy)
   pad = max(0.0_c_float, 0.5_c_float * (TALL_H - offy - igGetFontSize()))
   call igPushStyleVar_Vec2(ImGuiStyleVar_FramePadding, im_vec2(fp(1), pad))
   vg = logical(igBeginViewportSideBar('##MainMenuBar' // c_null_char, igGetMainViewport(), ImGuiDir_Up, TALL_H, &
                                       int(fl, c_int)))
   call igPopStyleVar(1_c_int)
   call wr_f32(g_raw, og_menu, 0.0_c_float)
   call wr_f32(g_raw, og_menu + 4_int32, 0.0_c_float)
   if (.not. vg) then
      call igEnd()
   else
      wp = transfer(g_raw(OG_CURRENT + 1:OG_CURRENT + 8), c_null_ptr)
      call c_f_pointer(wp, wb, [OW_FLAGS + 4_int32])
      cw = rd_i32(wb, OW_FLAGS)
      call wr_i32(wb, OW_FLAGS, iand(cw, not(int(ImGuiWindowFlags_NoSavedSettings, int32))))
      mb = igBeginMenuBar()
   endif
   ! B
   fp = ctx%style%frame_padding
   menu = ui_get_frame_height(ctx)
   extra = im_floor(0.5_c_float * (TALL_H - menu))
   ctx%nw_menu_bar_offset_min = [ctx%style%display_safe_area_padding(1), &
                                 max(ctx%style%display_safe_area_padding(2) - ctx%style%frame_padding(2), 0.0_c_float) + extra]
   pad = max(0.0_c_float, 0.5_c_float * (TALL_H - ctx%nw_menu_bar_offset_min(2) - ctx%font_size))
   ctx%style%frame_padding(2) = pad
   vb = ui_begin_viewport_side_bar(ctx, '##MainMenuBar', int(ImGuiDir_Up, int32), TALL_H, fl)
   ctx%style%frame_padding = fp
   ctx%nw_menu_bar_offset_min = 0.0_c_float
   if (.not. vb) then
      call ui_end(ctx)
   else
      ctx%windows(ctx%current_window)%flags = iand(ctx%windows(ctx%current_window)%flags, &
                                                   not(int(ImGuiWindowFlags_NoSavedSettings, int32)))
      bb = ui_begin_menu_bar(ctx)
      call check_l('tall bar BeginMenuBar', logical(mb), bb)
   endif
   endsubroutine tall_bar_begin

   subroutine main_bar_close()
   !< The main menu bar appended to at the end of the frame (the native layer's `frame_bar_close`): a button.

   call check_l('main menu bar appended', logical(igBeginMainMenuBar()), ui_begin_main_menu_bar(ctx))
   call cmp_window('##MainMenuBar (appended)')
   call both_button('Help')
   call igEndMainMenuBar()
   call ui_end_main_menu_bar(ctx)
   endsubroutine main_bar_close

   subroutine side_bar(name, dir, sz, f)
   !< A side bar as `fig_begin_side_bar` begins it, with a few items.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int),   intent(in) :: dir  !< Edge.
   real(c_float),    intent(in) :: sz   !< Thickness.
   integer(int32),   intent(in) :: f    !< Frame.
   integer(int32)               :: fl   !< Flags.
   logical                      :: vg   !< Dear ImGui's result.
   logical                      :: vb   !< B's result.

   fl = ior(ior(ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoScrollWithMouse), ImGuiWindowFlags_NoSavedSettings)
   vg = logical(igBeginViewportSideBar(name // c_null_char, igGetMainViewport(), dir, sz, int(fl, c_int)))
   vb = ui_begin_viewport_side_bar(ctx, name, int(dir, int32), sz, fl)
   call check_l(name // ' begun', vg, vb)
   call cmp_window(name)
   if (vb) then
      select case (name)
      case ('##toolbar')
         call both_button('Select')
         call both_same_line()
         call both_button('Move')
         call both_same_line()
         call both_button('Zoom')
      case ('##left')
         call both_text('Tools')
         call both_button('Tool A')
         call both_button('Tool B')
      case ('##right')
         call both_text('Props')
         call both_button('Right 1')
      case default
         call both_text('Ready')
         call both_same_line()
         call both_text('frame ' // itoa(f))
      endselect
   endif
   call igEnd()
   call ui_end(ctx)
   endsubroutine side_bar

   subroutine win_long(f)
   !< The long texts' window, at the work area's corner: TextUnformatted and TextEx of thousands of lines, wrapped
   !< texts over 2000 bytes; scrolled by the script.
   integer(int32), intent(in)   :: f  !< Frame.
   type(dear_viewport), pointer :: vp !< Dear ImGui's viewport.
   logical                      :: vg, vb !< Begin's results.
   real(c_float)                :: target !< Scroll set.
   real(c_float)                :: clip_top !< The window's clip rect top.

   call c_f_pointer(igGetMainViewport(), vp)
   call igSetNextWindowPos(im_vec2(vp%work_pos(1) + 8.0_c_float, vp%work_pos(2) + 8.0_c_float), ImGuiCond_Always, &
                           im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, ctx%work_pos(1) + 8.0_c_float, ctx%work_pos(2) + 8.0_c_float, ImGuiCond_Always)
   call igSetNextWindowSize(im_vec2(360.0_c_float, 330.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 360.0_c_float, 330.0_c_float, ImGuiCond_FirstUseEver)
   vg = logical(igBegin('Long' // c_null_char, c_null_ptr, int(ImGuiWindowFlags_NoSavedSettings, c_int)))
   vb = ui_begin(ctx, 'Long', ImGuiWindowFlags_NoSavedSettings)
   call check_l('Long begun', vg, vb)
   call cmp_window('Long')
   if (vb) then
      call record('Long', ctx%windows(ctx%current_window)%inner_rect)
      target = -1.0_c_float
      select case (f)
      case (33)
         target = 20000.0_c_float
      case (44)
         target = 46800.5_c_float
      case (52)
         target = 64000.0_c_float
      case (60)
         target = 80000.0_c_float
      case (68)
         target = 1000000.0_c_float
      endselect
      if (target >= 0.0_c_float) then
         call igSetScrollY_Float(target)
         call ui_set_scroll_y(ctx, target)
      endif
      call cmp_r('Long scroll', igGetScrollY(), ui_get_scroll_y(ctx))
      call cmp_r('Long scroll max', igGetScrollMaxY(), ui_get_scroll_max_y(ctx))
      max_scroll = max(max_scroll, ui_get_scroll_y(ctx))
      clip_top = ctx%windows(ctx%current_window)%clip_rect(2)
      call both_text('Long texts')
      if (clip_top - ctx%windows(ctx%current_window)%cursor_pos(2) > ctx%font_size) nskip_above = nskip_above + 1_int32
      call igTextUnformatted(long1, c_null_ptr) ! the long-text path, the clipped lines not measured
      call ui_text(ctx, long1(1:n1))
      call cmp_item('long1')
      call igTextEx(long3, c_null_ptr, 0_c_int) ! the long-text path, every line measured
      call ui_text_item(ctx, long3(1:n3))
      call cmp_item('long3')
      call igPushTextWrapPos(0.0_c_float) ! wrapped at the window's edge: the common path
      call ui_push_text_wrap_pos(ctx, 0.0_c_float)
      call igTextUnformatted(long2, c_null_ptr)
      call ui_text(ctx, long2(1:n2))
      call cmp_item('long2')
      call igPopTextWrapPos()
      call ui_pop_text_wrap_pos(ctx)
      call igPushTextWrapPos(230.0_c_float) ! wrapped at a position
      call ui_push_text_wrap_pos(ctx, 230.0_c_float)
      call igTextUnformatted(long2(1:5000) // c_null_char, c_null_ptr)
      call ui_text(ctx, long2(1:5000))
      call cmp_item('long2 at 230')
      call igPopTextWrapPos()
      call ui_pop_text_wrap_pos(ctx)
      call both_text('The end')
   endif
   call igEnd()
   call ui_end(ctx)
   endsubroutine win_long

   subroutine win_free()
   !< A titled window placed in the work area once, then dragged by the script (clamped to the work rect).
   type(dear_viewport), pointer :: vp     !< Dear ImGui's viewport.
   logical                      :: vg, vb !< Begin's results.
   real(c_float)                :: vis(4) !< B's visibility rect.
   real(c_float)                :: pad(2) !< Visibility padding.

   call c_f_pointer(igGetMainViewport(), vp)
   call igSetNextWindowPos(im_vec2(vp%work_pos(1) + 0.45_c_float * vp%work_size(1), vp%work_pos(2) + 20.0_c_float), &
                           ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, ctx%work_pos(1) + 0.45_c_float * ctx%work_size(1), ctx%work_pos(2) + 20.0_c_float, &
                               ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(200.0_c_float, 140.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 200.0_c_float, 140.0_c_float, ImGuiCond_FirstUseEver)
   vg = logical(igBegin('Free' // c_null_char, c_null_ptr, int(ImGuiWindowFlags_NoSavedSettings, c_int)))
   vb = ui_begin(ctx, 'Free', ImGuiWindowFlags_NoSavedSettings)
   call check_l('Free begun', vg, vb)
   call cmp_window('Free')
   associate(win => ctx%windows(ctx%current_window))
   pad = max(ctx%style%display_window_padding, ctx%style%display_safe_area_padding)
   vis = ui_viewport_work_rect(ctx)
   vis(1:2) = vis(1:2) + pad
   vis(3:4) = vis(3:4) - pad
   if (win%pos(1) == aint(vis(1) - win%size(1)) .and. win%pos(2) == aint(vis(2) - win%size(2))) &
      nclamp_min = nclamp_min + 1_int32
   if (win%pos(1) == aint(vis(3)) .and. win%pos(2) == aint(vis(4))) nclamp_max = nclamp_max + 1_int32
   endassociate
   if (vb) then
      call both_text('Drag me')
      call both_button('Free button')
   endif
   call igEnd()
   call ui_end(ctx)
   endsubroutine win_free

   subroutine win_browser()
   !< A window centred at a fraction of the work area, its size from the work size (as the file browser's).
   type(dear_viewport), pointer :: vp     !< Dear ImGui's viewport.
   logical                      :: vg, vb !< Begin's results.
   real(c_float)                :: fs     !< Font size.
   real(c_float)                :: s(2)   !< Size.

   call c_f_pointer(igGetMainViewport(), vp)
   fs = igGetFontSize()
   s = [min(vp%work_size(1) - 2.0_c_float * fs, max(0.3_c_float * vp%work_size(1), 14.0_c_float * fs)), &
        min(vp%work_size(2) - 2.0_c_float * fs, max(0.3_c_float * vp%work_size(2), 8.0_c_float * fs))]
   call igSetNextWindowSize(im_vec2(s(1), s(2)), ImGuiCond_Always)
   call igSetNextWindowPos(im_vec2(vp%work_pos(1) + 0.72_c_float * vp%work_size(1), &
                                   vp%work_pos(2) + 0.32_c_float * vp%work_size(2)), ImGuiCond_Always, &
                           im_vec2(0.5_c_float, 0.5_c_float))
   fs = ctx%font_size
   s = [min(ctx%work_size(1) - 2.0_c_float * fs, max(0.3_c_float * ctx%work_size(1), 14.0_c_float * fs)), &
        min(ctx%work_size(2) - 2.0_c_float * fs, max(0.3_c_float * ctx%work_size(2), 8.0_c_float * fs))]
   call ui_set_next_window_size(ctx, s(1), s(2), ImGuiCond_Always)
   call ui_set_next_window_pos(ctx, ctx%work_pos(1) + 0.72_c_float * ctx%work_size(1), &
                               ctx%work_pos(2) + 0.32_c_float * ctx%work_size(2), ImGuiCond_Always, 0.5_c_float, 0.5_c_float)
   vg = logical(igBegin('Browser' // c_null_char, c_null_ptr, &
                        int(ior(ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoCollapse), c_int)))
   vb = ui_begin(ctx, 'Browser', ior(ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoCollapse))
   call check_l('Browser begun', vg, vb)
   call cmp_window('Browser')
   if (vb) then
      call both_text('Centred in the work area')
      call both_button('OK')
   endif
   call igEnd()
   call ui_end(ctx)
   endsubroutine win_browser

   subroutine win_note()
   !< A notification at the work area's bottom-right corner, as the native layer's `draw_notifications` places it.
   type(dear_viewport), pointer :: vp     !< Dear ImGui's viewport.
   logical                      :: vg, vb !< Begin's results.
   real(c_float)                :: fs, width, margin !< Font size, width, margin.
   real(c_float)                :: border !< B's border size kept.
   integer(int32)               :: fl     !< Flags.
   character(len=*), parameter  :: MSG = 'The work area ends where the side bars begin: this note sits in its corner.' !< Text.

   fl = ior(ior(ior(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize), ImGuiWindowFlags_NoNav), &
            ior(ior(ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoSavedSettings), &
                ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoMove)))
   call c_f_pointer(igGetMainViewport(), vp)
   fs = igGetFontSize()
   width = 16.0_c_float * fs
   margin = 0.75_c_float * fs
   call igSetNextWindowPos(im_vec2(vp%work_pos(1) + vp%work_size(1) - margin, vp%work_pos(2) + vp%work_size(2) - margin), &
                           ImGuiCond_Always, im_vec2(1.0_c_float, 1.0_c_float))
   call igSetNextWindowSizeConstraints(im_vec2(width, 0.0_c_float), im_vec2(width, vp%work_size(2)), c_null_ptr, c_null_ptr)
   call igPushStyleVar_Float(ImGuiStyleVar_WindowBorderSize, 1.0_c_float)
   fs = ctx%font_size
   width = 16.0_c_float * fs
   margin = 0.75_c_float * fs
   call ui_set_next_window_pos(ctx, ctx%work_pos(1) + ctx%work_size(1) - margin, ctx%work_pos(2) + ctx%work_size(2) - margin, &
                               ImGuiCond_Always, 1.0_c_float, 1.0_c_float)
   call ui_set_next_window_size_constraints(ctx, width, 0.0_c_float, width, ctx%work_size(2))
   border = ctx%style%window_border_size
   ctx%style%window_border_size = 1.0_c_float
   vg = logical(igBegin('##figure notification 1' // c_null_char, c_null_ptr, int(fl, c_int)))
   vb = ui_begin(ctx, '##figure notification 1', fl)
   call check_l('note begun', vg, vb)
   call igBringWindowToDisplayFront(transfer(g_raw(OG_CURRENT + 1:OG_CURRENT + 8), c_null_ptr))
   call ui_bring_window_to_display_front(ctx, ctx%current_window)
   call cmp_window('note')
   if (vb) then
      call both_text('(i)')
      call both_same_line()
      call igPushTextWrapPos(width - rd_f32(st_raw, 20_int32))
      call ui_push_text_wrap_pos(ctx, width - ctx%style%window_padding(1))
      call both_text(MSG)
      call igPopTextWrapPos()
      call ui_pop_text_wrap_pos(ctx)
   endif
   call igEnd()
   call ui_end(ctx)
   call igPopStyleVar(1_c_int)
   ctx%style%window_border_size = border
   endsubroutine win_note

   subroutine win_big()
   !< An auto-resized window whose contents are larger than the work area: its size bounded by the work size less
   !< twice the display's safe area.
   type(dear_viewport), pointer :: vp     !< Dear ImGui's viewport.
   logical                      :: vg, vb !< Begin's results.
   integer(int32)               :: fl     !< Flags.

   fl = ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings)
   call c_f_pointer(igGetMainViewport(), vp)
   call igSetNextWindowPos(im_vec2(vp%work_pos(1), vp%work_pos(2)), ImGuiCond_Always, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, ctx%work_pos(1), ctx%work_pos(2), ImGuiCond_Always)
   vg = logical(igBegin('Big' // c_null_char, c_null_ptr, int(fl, c_int)))
   vb = ui_begin(ctx, 'Big', fl)
   call check_l('Big begun', vg, vb)
   call cmp_window('Big')
   associate(win => ctx%windows(ctx%current_window))
   if (win%size_full(2) == ctx%work_size(2) - 2.0_c_float * ctx%style%display_safe_area_padding(2)) nbig = nbig + 1_int32
   endassociate
   if (vb) then
      call both_text('Larger than the work area')
      call igDummy(im_vec2(1500.0_c_float, 1200.0_c_float))
      call ui_dummy(ctx, 1500.0_c_float, 1200.0_c_float)
      call cmp_item('Big dummy')
   endif
   call igEnd()
   call ui_end(ctx)
   endsubroutine win_big

   ! comparisons

   subroutine cmp_window(label)
   !< The current window's position and size, after Begin, to the bit.
   character(len=*), intent(in) :: label !< What.
   type(im_vec2)                :: p, s  !< Dear ImGui's.

   p = igGetWindowPos()
   s = igGetWindowSize()
   nwin = nwin + 1_int32
   associate(win => ctx%windows(ctx%current_window))
   if (p%x /= win%pos(1) .or. p%y /= win%pos(2) .or. s%x /= win%size(1) .or. s%y /= win%size(2)) &
      call fail('frame ' // itoa(ctx%frame_count) // ' ' // label // ': window rect (Dear, B) ' // ftoa(p%x) // ' ' // &
                ftoa(p%y) // ' ' // ftoa(s%x) // ' ' // ftoa(s%y) // ' / ' // ftoa(win%pos(1)) // ' ' // ftoa(win%pos(2)) // &
                ' ' // ftoa(win%size(1)) // ' ' // ftoa(win%size(2)))
   endassociate
   endsubroutine cmp_window

   subroutine cmp_item(label)
   !< The last item's rect and hovered state, to the bit; B's rect recorded.
   character(len=*), intent(in) :: label  !< What.
   type(im_vec2)                :: a, b   !< Dear ImGui's rect.
   logical                      :: hg, hb !< Hovered.

   a = igGetItemRectMin()
   b = igGetItemRectMax()
   hg = logical(igIsItemHovered(0_c_int))
   hb = ui_is_item_hovered(ctx)
   nitem = nitem + 1_int32
   if (a%x /= ctx%last_item_rect(1) .or. a%y /= ctx%last_item_rect(2) .or. b%x /= ctx%last_item_rect(3) .or. &
       b%y /= ctx%last_item_rect(4)) &
      call fail('frame ' // itoa(ctx%frame_count) // ' ' // label // ': item rect (Dear, B) ' // ftoa(a%x) // ' ' // &
                ftoa(a%y) // ' ' // ftoa(b%x) // ' ' // ftoa(b%y) // ' / ' // ftoa(ctx%last_item_rect(1)) // ' ' // &
                ftoa(ctx%last_item_rect(2)) // ' ' // ftoa(ctx%last_item_rect(3)) // ' ' // ftoa(ctx%last_item_rect(4)))
   call check_l('frame ' // itoa(ctx%frame_count) // ' ' // label // ' hovered', hg, hb)
   call record(label, ctx%last_item_rect)
   endsubroutine cmp_item

   subroutine cmp_r(label, a, b)
   !< Two reals equal to the bit.
   character(len=*), intent(in) :: label !< What.
   real(c_float),    intent(in) :: a     !< Dear ImGui's.
   real(c_float),    intent(in) :: b     !< B's.

   if (a /= b) call fail('frame ' // itoa(ctx%frame_count) // ' ' // label // ' (Dear, B) ' // ftoa(a) // ' ' // ftoa(b))
   endsubroutine cmp_r

   subroutine both_text(text)
   !< TextUnformatted on both sides.
   character(len=*), intent(in) :: text !< Text.

   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text(ctx, text)
   call cmp_item(text)
   endsubroutine both_text

   subroutine both_button(label)
   !< Button on both sides.
   character(len=*), intent(in) :: label !< Label.
   logical(c_bool)              :: pg    !< Dear ImGui's result.
   logical                      :: pb    !< B's result.

   pg = igButton(label // c_null_char, im_vec2(0.0_c_float, 0.0_c_float))
   pb = ui_button(ctx, label, 0.0_c_float, 0.0_c_float)
   call check_l('frame ' // itoa(ctx%frame_count) // ' ' // label // ' pressed', logical(pg), pb)
   if (pb) npressed = npressed + 1_int32
   call cmp_item(label)
   endsubroutine both_button

   subroutine both_same_line()
   !< SameLine() on both sides.

   call igSameLine(0.0_c_float, -1.0_c_float)
   call ui_same_line(ctx)
   endsubroutine both_same_line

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
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_sidebar: FAIL ', msg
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

   function rd_i32(raw, off) result(v)
   !< An int at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   integer(int32)                :: v      !< Value.

   v = transfer(raw(off + 1:off + 4), v)
   endfunction rd_i32

   subroutine wr_i32(raw, off, v)
   !< An int written at a byte offset.
   integer(c_int8_t), intent(inout) :: raw(:) !< Bytes.
   integer(int32),    intent(in)    :: off    !< Offset.
   integer(int32),    intent(in)    :: v      !< Value.

   raw(off + 1:off + 4) = transfer(v, raw(1:4))
   endsubroutine wr_i32

   subroutine wr_f32(raw, off, v)
   !< A float written at a byte offset.
   integer(c_int8_t), intent(inout) :: raw(:) !< Bytes.
   integer(int32),    intent(in)    :: off    !< Offset.
   real(c_float),     intent(in)    :: v      !< Value.

   raw(off + 1:off + 4) = transfer(v, raw(1:4))
   endsubroutine wr_f32
endmodule figure_test_ui_sidebar_state

program figure_test_ui_sidebar
!< figure_test_ui_sidebar, the main viewport's work area, FIGURE's side bars and long texts: B against Dear ImGui.
!<
!< szaghi/figure#15 P18: see figure_test_ui_sidebar_state.
use figure_test_ui_sidebar_state, only : run

implicit none

call run()
endprogram figure_test_ui_sidebar
