!< figure_test_ui_figure_state, figure_test_ui_figure's state and checks (its frame hook is a module procedure).
module figure_test_ui_figure_state
!< figure_test_ui_figure_state, figure_test_ui_figure's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P19, Implementation B's last widgets of FIGURE's public API (figure_ui_widgets_figure) against
!< Dear ImGui's and the native layer's. A headless application runs NF frames; before each frame the same scripted mouse
!< and key events are queued to Dear ImGui's IO and to B's context, and the same UI is built on both sides in four
!< windows: text links (`TextLink`, after a text, after a button on a framed line, and `TextLinkOpenURL`) and tool
!< buttons (`fig_tool_button`: selected in the style's accent, a given width, a given height and an accent, toggled
!< by its clicks); splitters (`fig_splitter` across and down, the least size given and the frame height's) around
!< range drags (`fig_drag_range` of `S32`, `S64`, `Float` with a format, `Double`, one whose lower end is fixed:
!< read-only); list boxes (`fig_list_box`, the default height and a height in pixels, rows clipped and scrolled by the
!< wheel); a canvas (`fig_canvas`, its three buttons, a double click, a drag with Ctrl held, the wheel it owns) in a
!< window scrolled by the wheel elsewhere. Dear ImGui's side calls `igTextLink`, `igTextLinkOpenURL` and the native
!< glue's own functions (`fig_splitter`, `fig_tool_button`, `fig_drag_range`, `fig_list_box`, `fig_canvas`), B's
!< `ui_text_link`, `ui_text_link_open_url`, `ui_fig_*`.
!<
!< Every widget's result and the program variables it changes are compared on each frame (the splitters' sizes, the
!< ranges' ends, the list boxes' current items to the bit, every field of the canvas's event), and after each widget
!< the last item's queries (`IsItemHovered`, `IsItemActive`, `IsItemActivated`, `IsItemDeactivated`,
!< `IsItemDeactivatedAfterEdit`, `IsItemEdited`, `IsItemToggledOpen`, `IsItemClicked`, `IsItemVisible`,
!< `IsItemFocused`, its rect to the bit) and the mouse cursor asked for. After each frame's `Render` (the native layer's
!< frame hook) Dear ImGui's draw data are compared with B's frame (`ui_render`), list by list: the commands (clip
!< rectangle, texture, offsets, count), the indices, every vertex's position and colour to the bit and its texture
!< coordinates mapped to texels through each atlas's rectangles (every baked size: the tool buttons' icons are drawn at
!< 1.8 font sizes) to 1e-3 texel. Then the two frames are drawn by figure_render_cpu and compared pixel by pixel: no
!< pixel's channel may differ by more than 2. FIGURE_TEST_UI_FIGURE_DUMP=dir writes the pictures of failing frames (and
!< every tenth).
!<
!< The link to a URL is clicked once: the URL B's `TextLinkOpenURL` gives the context's `open_in_shell` (G3, H7) equals
!< the one Dear ImGui gave the native layer's `Platform_OpenInShellFn` (`test_opened_url`), each opened once.
!< The link to a URL is hovered for three frames at most: Dear ImGui's tooltip of it (`SetItemTooltip`, P22) needs the
!< mouse to rest on it longer. The characters Dear ImGui's atlas puts at x = 0 (here `h`, `O`, `8`; see
!< figure_test_ui_value's header) and `k` differ by 3 levels on their left edge over the list boxes' and the title bars'
!< backgrounds (the draw lists equal): the list's items and the titles do not show them.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_funloc, c_int, &
                                        c_int16_t, c_int32_t, c_int64_t, c_int8_t, c_loc, c_long_long, c_null_char,    &
                                        c_null_funptr, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real32, real64
use figure, only : app_object
use figure_icons, only : ICON_HOME, ICON_FOLDER, ICON_STAR
use figure_testing, only : test_opened_url
use figure_c_native, only : fig_set_frame_hook, fig_image_write, fig_splitter, fig_tool_button, fig_drag_range, &
                            fig_list_box, fig_canvas, fig_canvas_event
use figure_cimgui, only : im_vec2, im_vec4, igBegin, igEnd, igButton, igCalcTextSize, igGetDrawListSharedData, igGetFont, &
                          igGetFontSize, igGetIO_Nil, igGetStyleColorVec4, igGetStyle, igSameLine, igSetNextWindowPos,    &
                          igSetNextWindowSize, igTextUnformatted, igTextLink, igTextLinkOpenURL, igDummy,                 &
                          igIsItemHovered, igIsItemActive, igIsItemActivated, igIsItemDeactivated,                        &
                          igIsItemDeactivatedAfterEdit, igIsItemEdited, igIsItemToggledOpen, igIsItemClicked,             &
                          igIsItemVisible, igIsItemFocused, igGetItemRectMin, igGetItemRectMax, igGetMouseCursor,         &
                          igGetScrollY
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiCol_COUNT, ImGuiMod_Ctrl,      &
                                ImGuiSliderFlags_AlwaysClamp, ImGuiSliderFlags_ClampZeroRange, ImGuiDataType_S32,      &
                                ImGuiDataType_S64, ImGuiDataType_Float, ImGuiDataType_Double
use figure_cimgui, only : igSetItemKeyOwner_Nil
use figure_cimgui_enums, only : ImGuiKey_MouseWheelY, ImGuiKey_MouseWheelX
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel, io_add_key
use figure_ui_layout, only : ui_same_line, ui_dummy, ui_get_scroll_y
use figure_ui_render, only : ui_render, ui_set_font, ui_texture_of
use figure_ui_style, only : style_default_theme
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_widgets_figure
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
integer(int32), parameter :: NF = 140_int32          !< Frames.
integer(int32), parameter :: MAXREC = 96_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 2048_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: NQ = 10_int32           !< Item queries compared.
integer(int32), parameter :: NROWS = 12_int32        !< The long list box's items.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters the UI uses, loaded before the frames.
character(len=*), parameter :: QNAME(NQ) = [character(len=20) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'deactivated-edit', 'edited', 'toggled-open', 'clicked', 'visible', &
                                            'focused'] !< The queries' names.
character(len=12), parameter :: ITEMS(NROWS) = [character(len=12) :: 'Amber', 'Bravo', 'Cobalt', 'Delta', 'Ember', &
                                                 'Foxtrot', 'Golf', 'Hotel', 'India', 'Juliett', 'Kilo', 'Lima'] !< Items.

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
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
integer(int64)             :: nlists = 0_int64  !< Lists compared.
integer(int64)             :: ncmds = 0_int64   !< Commands compared.
integer(int64)             :: nvtx = 0_int64    !< Vertices compared.
integer(int64)             :: nidx = 0_int64    !< Indices compared.
integer(int64)             :: nglyphv = 0_int64 !< Vertices mapped through a glyph's rectangle.
integer(int64)             :: nbigv = 0_int64   !< ... through a glyph of a size other than the font's.
integer(int64)             :: npix_bad = 0_int64 !< Pixels over the threshold, all frames.
integer(int64)             :: npix_diff = 0_int64 !< Pixels differing at all, all frames.
character(len=:), allocatable :: url_b           !< The URL B's link opened (`ctx%open_in_shell`, G3).
integer(int32)             :: nopen_b = 0_int32  !< Opened by B.
integer(int32)             :: max_pix = 0_int32 !< Largest channel difference.
real(c_float)              :: max_tex = 0.0_c_float !< Largest texel difference.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's).
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
logical                    :: pbig(MAXPAIR)     !< A glyph of a size other than the font's.
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were compared.
integer(int64)             :: nvalues = 0_int64 !< Values compared (sizes, ends, items, events' fields).
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true (both agreeing).
integer(int32)             :: npressed = 0_int32 !< Widgets returning true (both agreeing).
integer(int32)             :: ncursor = 0_int32 !< Items after which a cursor other than the arrow was asked (both).
integer(int32)             :: ntoggled = 0_int32 !< Items toggled open (none here).
integer(int32)             :: nkeyown = 0_int32 !< Frames the canvas's SetItemKeyOwner took the wheel (both).
integer(int32)             :: nev(8) = 0_int32  !< Canvas events seen (both): clicked l/r/m, double, released, drag,
                                                !< wheel, ctrl.
! the program's variables (Dear ImGui's: `_g`, B's: `_b`)
logical                    :: tsel = .false.    !< The third tool button selected (shared: toggled when both agree).
real(c_double)             :: sv_g(2) = [60.0_c_double, 80.0_c_double]  !< The panes across: sizes.
real(real64)               :: sv_b(2) = [60.0_real64, 80.0_real64]      !< ...
real(c_double)             :: sh_g(2) = [150.0_c_double, 150.0_c_double] !< The panes side by side: sizes.
real(real64)               :: sh_b(2) = [150.0_real64, 150.0_real64]    !< ...
integer(c_int32_t), target :: ri_g(2) = [10_c_int32_t, 60_c_int32_t]   !< `S32` range.
integer(int32)             :: ri_b(2) = [10_int32, 60_int32]           !< ...
integer(c_int64_t), target :: rl_g(2) = [-5_c_int64_t, 5000000000_c_int64_t] !< `S64` range.
integer(int64)             :: rl_b(2) = [-5_int64, 5000000000_int64]   !< ...
real(c_float),      target :: rf_g(2) = [0.25_c_float, 0.75_c_float]  !< `Float` range.
real(real32)               :: rf_b(2) = [0.25_real32, 0.75_real32]    !< ...
real(c_double),     target :: rd_g(2) = [-1.5_c_double, 2.5_c_double] !< `Double` range.
real(real64)               :: rd_b(2) = [-1.5_real64, 2.5_real64]     !< ...
integer(c_int32_t), target :: rx_g(2) = [0_c_int32_t, 0_c_int32_t]    !< A range fixed at its lower bound.
integer(int32)             :: rx_b(2) = [0_int32, 0_int32]            !< ...
integer(c_int)             :: cur_g(2) = [2_c_int, -1_c_int]          !< The list boxes' current items.
integer(int32)             :: cur_b(2) = [2_int32, -1_int32]          !< ...

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.
   character(len=:), allocatable :: url_d !< The URL Dear ImGui's link opened (the native layer's record).

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_figure: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call setup()
   url_b = ''
   ctx%open_in_shell => open_in_shell_b
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => ui_texture_of
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_test_ui_figure: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT), rd_bool(io_raw, OI_WANT_TEXT))
      frame_now = f
      call script(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   armed = .true.
   if (.not. app%next_frame()) error stop 'figure_test_ui_figure: next_frame returned false headless'
   armed = .false.
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   url_d = test_opened_url()
   call app%destroy()
   write(output_unit, '(5A,I0)') 'figure_test_ui_figure: URL opened, Dear ImGui "', url_d, '", B "', url_b, '", ', &
      nopen_b
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_figure: frames compared ', nframes, &
      ', lists ', nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, ', of other sizes ', nbigv, &
      '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_figure: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_figure: items queried ', nitems, ', values ', nvalues, &
      ', pressed ', npressed, ', cursors ', ncursor
   write(output_unit, '(A,8(1X,I0))') 'figure_test_ui_figure: canvas events (clicks l r m, double, released, drag, '// &
      'wheel, ctrl)', nev
   do s = 1_int32, NQ
      write(output_unit, '(3A,I0)') 'figure_test_ui_figure: query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   write(output_unit, '(A,2F8.2,A,2F8.2,A,2I5,A,2I12,A,2F8.3,A,2F8.3,A,2I4,A,2I4,A,L2)') 'figure_test_ui_figure: final '// &
      'sizes', sv_b, ' |', sh_b, ', ranges', ri_b, ' |', rl_b, ' |', rf_b, ' |', rd_b, ' |', rx_b, ', items', cur_b, &
      ', tool selected', tsel
   ok = nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. &
        nbigv > 0_int64 .and. npressed >= 8_int32 .and. ncursor > 0_int32 .and. all(nev > 0_int32) .and. &
        all(qtrue([1, 2, 3, 4, 5, 6, 8, 9]) > 0_int32) .and. tsel .and. any(sv_b /= [60.0_real64, 80.0_real64]) .and. &
        any(sh_b /= [150.0_real64, 150.0_real64]) .and. any(ri_b /= [10_int32, 60_int32]) .and. &
        any(rl_b /= [-5_int64, 5000000000_int64]) .and. any(rf_b /= [0.25_real32, 0.75_real32]) .and. &
        any(rd_b /= [-1.5_real64, 2.5_real64]) .and. all(rx_b == [0_int32, 0_int32]) .and. cur_b(1) /= 2_int32 .and. &
        cur_b(2) >= 0_int32 .and. url_b == 'https://example.org/figure' .and. url_d == url_b .and. nopen_b == 1_int32 &
        .and. nkeyown > 0_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_figure: frames the canvas took the wheel (SetItemKeyOwner) ', nkeyown
   write(output_unit, '(A,I0)') 'figure_test_ui_figure: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   function open_in_shell_b(url) result(opened)
   !< B's `Platform_OpenInShellFn` here: the URL recorded (as the native layer's in headless mode, which opens nothing).
   character(len=*), intent(in) :: url    !< URL.
   logical                      :: opened !< Opened.

   url_b = url
   nopen_b = nopen_b + 1_int32
   opened = .true.
   endfunction open_in_shell_b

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
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_figure: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_figure: font size ', ctx%font_size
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
   !< glyph of every B bake with Dear ImGui's same glyph of its bake of that size (if loaded).
   type(dear_font),    pointer :: fp      !< Dear ImGui's font.
   type(dear_atlas),   pointer :: ap      !< Its atlas.
   type(dear_texture), pointer :: tp      !< Its texture.
   type(dear_shared),  pointer :: sp      !< Its shared data.
   type(dear_glyph),   pointer :: gp      !< A glyph.
   real(c_float),      pointer :: ld(:,:), cd(:,:) !< Lines' and corners' coordinates.
   type(c_ptr)                 :: baked   !< Dear ImGui's bake.
   integer(int32)              :: bx, by, bw, bh, bk, g, c, bf !< B's rectangle, bake, glyph, code point, font's bake.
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
   bf = atlas_baked(ctx%atlas, ctx%font, ctx%font_size)
   do bk = 1_int32, ctx%atlas%nbaked
      if (ctx%atlas%baked(bk)%font /= ctx%font .or. ctx%atlas%baked(bk)%nglyph <= 0_int32) cycle
      baked = ImFont_GetFontBaked(dfont, ctx%atlas%baked(bk)%size, -1.0_c_float)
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
         pbig(npairs) = bk /= bf
      enddo
      endassociate
   enddo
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
   pbig(npairs) = .false.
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
         if (pk(q) /= 0_int32) nglyphv = nglyphv + 1_int64
         if (pbig(q)) nbigv = nbigv + 1_int64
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
   call get_environment_variable('FIGURE_TEST_UI_FIGURE_DUMP', dir, dl)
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

   subroutine e_move(dx, dy)
   !< A mouse move by an offset to both.
   real(c_float), intent(in) :: dx !< Abscissa's change.
   real(c_float), intent(in) :: dy !< Ordinate's change.

   call e_pos(ctx%io%mouse_pos(1) + dx, ctx%io%mouse_pos(2) + dy)
   endsubroutine e_move

   subroutine e_btn(button, down)
   !< A mouse button event to both.
   integer(int32), intent(in) :: button !< Button (0 left, 1 right, 2 middle).
   logical,        intent(in) :: down   !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, int(button, c_int), logical(down, c_bool))
   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel event to both.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call ImGuiIO_AddMouseWheelEvent(io_ptr, x, y)
   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine e_wheel

   subroutine e_ctrl(down)
   !< The Ctrl modifier to both.
   logical, intent(in) :: down !< Pressed.

   call ImGuiIO_AddKeyEvent(io_ptr, ImGuiMod_Ctrl, logical(down, c_bool))
   call io_add_key(ctx%io, int(ImGuiMod_Ctrl, int32), down)
   endsubroutine e_ctrl

   subroutine aim(label, fx, fy, dx)
   !< The mouse to a recorded item (at fractions of its rect, or at a distance from its left).
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: fx    !< Fraction of the width (default 0.5).
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height (default 0.5).
   real(c_float),    intent(in), optional :: dx    !< Distance from the left [pixels] (instead of `fx`).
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
   if (present(dx)) then
      call e_pos(r(1) + dx, r(2) + (r(4) - r(2)) * ay)
   else
      call e_pos(r(1) + (r(3) - r(1)) * ax, r(2) + (r(4) - r(2)) * ay)
   endif
   endsubroutine aim

   function rect_of(label, k) result(v)
   !< A component of a recorded item's rect.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: k     !< Component (1 x0, 2 y0, 3 x1, 4 y1).
   real(c_float)                :: v     !< Value.
   integer(int32)               :: i     !< Counter.

   v = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) v = rec_rect(k, i)
   enddo
   endfunction rect_of

   function wnd(name) result(w)
   !< B's window of a name.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   if (w == 0_int32) error stop 'figure_test_ui_figure: a window of the script is missing'
   endfunction wnd


   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   ! links and tool buttons
   case (4)
      call aim('manual')
   case (5, 9, 14, 21, 25, 29)
      call e_btn(0_int32, .true.)
   case (6, 11, 15, 22, 26, 30)
      call e_btn(0_int32, .false.)
   case (8)
      call aim('Docs##second')
   case (13)
      call aim('Website')
   case (16)
      call e_pos(300.0_c_float, 200.0_c_float)
   case (18)
      call aim('After button')
   case (20)
      call aim('Home')
   case (24)
      call aim('Files##t2', 0.3_c_float, 0.8_c_float)
   case (28)
      call aim('Star')
   ! splitters
   case (34)
      call e_pos(0.5_c_float * (rect_of('##hsplit', 1_int32) + rect_of('##hsplit', 3_int32)), & ! the hover extent:
                 rect_of('##hsplit', 4_int32) + 3.5_c_float)                                  ! 3.5 pixels under the bar
   case (36)
      call aim('##hsplit', 0.5_c_float, 0.5_c_float)
   case (40, 48)
      call e_btn(0_int32, .true.)
   case (41)
      call e_move(0.0_c_float, 12.0_c_float)
   case (42)
      call e_move(3.0_c_float, 30.0_c_float)
   case (43)
      call e_move(0.0_c_float, -200.0_c_float)
   case (44, 51)
      call e_btn(0_int32, .false.)
   case (46)
      call aim('##vsplit', 0.5_c_float, 0.3_c_float)
   case (49)
      call e_move(-40.0_c_float, 2.0_c_float)
   case (50)
      call e_move(300.0_c_float, 0.0_c_float)
   ! ranges
   case (54)
      call aim('Int range', 0.2_c_float)
   case (55, 61, 67, 72, 77, 82)
      call e_btn(0_int32, .true.)
   case (56)
      call e_move(15.0_c_float, 0.0_c_float)
   case (57)
      call e_move(200.0_c_float, 0.0_c_float)
   case (58, 63, 69, 74, 79, 84)
      call e_btn(0_int32, .false.)
   case (60)
      call aim('Int range', 0.6_c_float)
   case (62)
      call e_move(-300.0_c_float, 0.0_c_float)
   case (66)
      call aim('Long range', 0.2_c_float)
   case (68)
      call e_move(7.0_c_float, 0.0_c_float)
   case (71)
      call aim('Float range', 0.6_c_float)
   case (73)
      call e_move(-9.0_c_float, 0.0_c_float)
   case (76)
      call aim('Double range', 0.2_c_float)
   case (78)
      call e_move(25.0_c_float, 0.0_c_float)
   case (81)
      call aim('Fixed', 0.2_c_float)
   case (83)
      call e_move(10.0_c_float, 0.0_c_float)
   ! list boxes
   case (88)
      call aim('Pick', 0.3_c_float, 0.55_c_float)
   case (89, 96, 100)
      call e_btn(0_int32, .true.)
   case (90, 97, 101)
      call e_btn(0_int32, .false.)
   case (92, 93)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (95)
      call aim('Pick', 0.3_c_float, 0.9_c_float)
   case (99)
      call aim('Short##l2', 0.3_c_float, 0.5_c_float)
   ! the canvas
   case (104)
      call aim('canvas')
   case (105)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (107, 120, 122)
      call e_btn(0_int32, .true.)
   case (108)
      call e_move(20.0_c_float, 10.0_c_float)
   case (109)
      call e_ctrl(.true.)
   case (110)
      call e_move(5.0_c_float, -3.0_c_float)
   case (111, 121, 123)
      call e_btn(0_int32, .false.)
   case (112)
      call e_ctrl(.false.)
   case (114)
      call e_btn(1_int32, .true.)
   case (115)
      call e_btn(1_int32, .false.)
   case (117)
      call e_btn(2_int32, .true.)
   case (118)
      call e_btn(2_int32, .false.)
   case (125)
      call aim('After the canvas')
   case (126, 127)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (130)
      call aim('canvas', 0.8_c_float, 0.5_c_float)
   case (131)
      call e_wheel(0.5_c_float, 1.0_c_float)
   case (134)
      call e_pos(395.0_c_float, 595.0_c_float)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.
   logical(c_bool)            :: vg !< Dear ImGui's Begin result.
   logical                    :: vb !< B's Begin result.

   call both_window('Texts', 10.0_c_float, 10.0_c_float, 380.0_c_float, 250.0_c_float, vg, vb)
   if (vb) then
      call both_text('Read the')
      call both_same_line()
      call both_link('manual')
      call both_same_line()
      call both_text('now.')
      call both_link('Docs##second')
      call both_link('Website', 'https://example.org/figure')
      call both_button('Btn')
      call both_same_line()
      call both_link('After button')
      if (both_tool('Home', ICON_HOME, 0.0_real64, 0.0_real64, .true., &
                    [0.0_real64, 0.0_real64, 0.0_real64, -1.0_real64])) continue
      call both_same_line()
      if (both_tool('Files##t2', ICON_FOLDER, 90.0_real64, 0.0_real64, .false., &
                    [0.9_real64, 0.3_real64, 0.2_real64, 1.0_real64])) continue
      call both_same_line()
      if (both_tool('Star', ICON_STAR, 0.0_real64, 70.0_real64, tsel, [0.2_real64, 0.7_real64, 0.3_real64, 1.0_real64])) &
         tsel = .not. tsel
   endif
   call both_end()
   call both_window('Panes', 400.0_c_float, 10.0_c_float, 390.0_c_float, 290.0_c_float, vg, vb)
   if (vb) then
      call both_text('Top pane')
      call both_splitter('##hsplit', .true., sv_g, sv_b, -1.0_real64)
      call both_text('Bottom pane')
      call both_range_i32('Int range', ri_g, ri_b, 0_int32, 100_int32)
      call both_range_i64('Long range', rl_g, rl_b, -100_int64, 9000000000_int64)
      call both_range_r32('Float range', rf_g, rf_b, 0.0_real32, 1.0_real32, '%.2f')
      call both_range_r64('Double range', rd_g, rd_b, -10.0_real64, 10.0_real64)
      call both_range_i32('Fixed', rx_g, rx_b, 0_int32, 100_int32)
      call both_splitter('##vsplit', .false., sh_g, sh_b, 30.0_real64)
   endif
   call both_end()
   call both_window('Lists', 10.0_c_float, 270.0_c_float, 380.0_c_float, 320.0_c_float, vg, vb)
   if (vb) then
      call both_list('Pick', 1_int32, ITEMS, 0.0_real64)
      call both_list('Short##l2', 2_int32, ITEMS(1:3), 60.0_real64)
      call both_text('After the lists')
   endif
   call both_end()
   call both_window('Canvas', 400.0_c_float, 310.0_c_float, 390.0_c_float, 280.0_c_float, vg, vb)
   if (vb) then
      call both_text('Above the canvas')
      call both_canvas('canvas', -10.0_real64, 120.0_real64)
      call both_text('After the canvas')
      call igDummy(im_vec2(10.0_c_float, 300.0_c_float))
      call ui_dummy(ctx, 10.0_c_float, 300.0_c_float)
      if (igGetScrollY() /= ui_get_scroll_y(ctx)) call fail('frame ' // itoa(f) // ': the canvas window''s scroll differs')
   endif
   call both_end()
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

   subroutine both_button(label)
   !< `Button` on both sides.
   character(len=*), intent(in) :: label !< Label.

   call pressed(label, logical(igButton(label // c_null_char, im_vec2(0.0_c_float, 0.0_c_float))), ui_button(ctx, label))
   call status(label)
   endsubroutine both_button

   subroutine both_link(label, url)
   !< `TextLink`, or `TextLinkOpenURL` with a URL, on both sides.
   character(len=*), intent(in)           :: label !< Label.
   character(len=*), intent(in), optional :: url   !< URL.
   character(kind=c_char, len=:), allocatable, target :: cu !< The URL as a C string.

   if (present(url)) then
      cu = url // c_null_char
      call pressed(label, logical(igTextLinkOpenURL(label // c_null_char, c_loc(cu))), &
                   ui_text_link_open_url(ctx, label, url))
   else
      call pressed(label, logical(igTextLink(label // c_null_char)), ui_text_link(ctx, label))
   endif
   call status(label)
   endsubroutine both_link

   function both_tool(label, icon, width, height, selected, accent) result(res)
   !< `fig_tool_button` and `ui_fig_tool_button`.
   character(len=*), intent(in) :: label     !< Label.
   character(len=*), intent(in) :: icon      !< Icon.
   real(real64),     intent(in) :: width     !< Width.
   real(real64),     intent(in) :: height    !< Height.
   logical,          intent(in) :: selected  !< Selected.
   real(real64),     intent(in) :: accent(4) !< Accent.
   logical                      :: res       !< Clicked (both).
   logical                      :: rg        !< Dear ImGui's.

   rg = fig_tool_button(label, len(label, c_int), icon, len(icon, c_int), real(width, c_double), real(height, c_double), &
                        merge(1_c_int, 0_c_int, selected), real(accent, c_double)) == 1_c_int
   res = ui_fig_tool_button(ctx, label, icon, width, height, selected, accent)
   call pressed(label, rg, res)
   res = res .and. rg
   call status(label)
   endfunction both_tool

   subroutine both_splitter(id, vertical, sg, sb, min_size)
   !< `fig_splitter` and `ui_fig_splitter`; the sizes compared to the bit.
   character(len=*), intent(in)    :: id       !< Identifier.
   logical,          intent(in)    :: vertical !< The panes one above the other.
   real(c_double),   intent(inout) :: sg(2)    !< Dear ImGui's sizes.
   real(real64),     intent(inout) :: sb(2)    !< B's sizes.
   real(real64),     intent(in)    :: min_size !< Least size.
   integer(c_int)                  :: cg       !< Dear ImGui's changed.
   integer(c_int)                  :: st       !< Status.
   logical                         :: cb       !< B's changed.

   st = fig_splitter(id, len(id, c_int), merge(1_c_int, 0_c_int, vertical), sg, real(min_size, c_double), cg)
   if (st /= 0_c_int) call fail('fig_splitter failed')
   cb = ui_fig_splitter(ctx, id, vertical, sb, min_size)
   call pressed(id, cg == 1_c_int, cb)
   nvalues = nvalues + 2_int64
   if (any(real(sg, real64) /= sb)) call fail('frame ' // itoa(frame_now) // ' ' // id // ': sizes differ ' // &
                                              ftoa(real(sg(1), c_float)) // ' ' // ftoa(real(sb(1), c_float)))
   call status(id)
   endsubroutine both_splitter

   subroutine both_range_i32(label, vg, vb, vmin, vmax)
   !< `fig_drag_range` and `ui_fig_drag_range` of `S32` ends.
   character(len=*),           intent(in)    :: label     !< Label.
   integer(c_int32_t), target, intent(inout) :: vg(2)     !< Dear ImGui's ends.
   integer(int32),             intent(inout) :: vb(2)     !< B's ends.
   integer(int32),             intent(in)    :: vmin, vmax !< Bounds.
   integer(c_int32_t), target                :: bg(2)     !< Dear ImGui's bounds.

   bg = [vmin, vmax]
   call pressed(label, fig_drag_range(label // c_null_char, ImGuiDataType_S32, c_loc(vg(1)), c_loc(vg(2)), 1.0_c_float, &
                                      c_loc(bg(1)), c_loc(bg(2)), c_null_ptr, range_flags()) == 1_c_int,               &
                ui_fig_drag_range(ctx, label, vb(1), vb(2), 1.0_c_float, vmin, vmax, flags=range_flags()))
   nvalues = nvalues + 2_int64
   if (any(vg /= vb)) call fail('frame ' // itoa(frame_now) // ' ' // label // ': ends differ')
   call status(label)
   endsubroutine both_range_i32

   subroutine both_range_i64(label, vg, vb, vmin, vmax)
   !< `fig_drag_range` and `ui_fig_drag_range` of `S64` ends.
   character(len=*),           intent(in)    :: label     !< Label.
   integer(c_int64_t), target, intent(inout) :: vg(2)     !< Dear ImGui's ends.
   integer(int64),             intent(inout) :: vb(2)     !< B's ends.
   integer(int64),             intent(in)    :: vmin, vmax !< Bounds.
   integer(c_int64_t), target                :: bg(2)     !< Dear ImGui's bounds.

   bg = [vmin, vmax]
   call pressed(label, fig_drag_range(label // c_null_char, ImGuiDataType_S64, c_loc(vg(1)), c_loc(vg(2)), 1.0_c_float, &
                                      c_loc(bg(1)), c_loc(bg(2)), c_null_ptr, range_flags()) == 1_c_int,               &
                ui_fig_drag_range(ctx, label, vb(1), vb(2), 1.0_c_float, vmin, vmax, flags=range_flags()))
   nvalues = nvalues + 2_int64
   if (any(vg /= vb)) call fail('frame ' // itoa(frame_now) // ' ' // label // ': ends differ')
   call status(label)
   endsubroutine both_range_i64

   subroutine both_range_r32(label, vg, vb, vmin, vmax, format)
   !< `fig_drag_range` and `ui_fig_drag_range` of `Float` ends, with a format.
   character(len=*),      intent(in)    :: label      !< Label.
   real(c_float), target, intent(inout) :: vg(2)      !< Dear ImGui's ends.
   real(real32),          intent(inout) :: vb(2)      !< B's ends.
   real(real32),          intent(in)    :: vmin, vmax !< Bounds.
   character(len=*),      intent(in)    :: format     !< Format.
   real(c_float), target                :: bg(2)      !< Dear ImGui's bounds.
   character(kind=c_char, len=:), allocatable, target :: cf !< C format.

   bg = [vmin, vmax]
   cf = format // c_null_char
   call pressed(label, fig_drag_range(label // c_null_char, ImGuiDataType_Float, c_loc(vg(1)), c_loc(vg(2)), 0.01_c_float, &
                                      c_loc(bg(1)), c_loc(bg(2)), c_loc(cf), range_flags()) == 1_c_int,                 &
                ui_fig_drag_range(ctx, label, vb(1), vb(2), 0.01_c_float, vmin, vmax, format, range_flags()))
   nvalues = nvalues + 2_int64
   if (any(vg /= vb)) call fail('frame ' // itoa(frame_now) // ' ' // label // ': ends differ')
   call status(label)
   endsubroutine both_range_r32

   subroutine both_range_r64(label, vg, vb, vmin, vmax)
   !< `fig_drag_range` and `ui_fig_drag_range` of `Double` ends, the default format.
   character(len=*),       intent(in)    :: label      !< Label.
   real(c_double), target, intent(inout) :: vg(2)      !< Dear ImGui's ends.
   real(real64),           intent(inout) :: vb(2)      !< B's ends.
   real(real64),           intent(in)    :: vmin, vmax !< Bounds.
   real(c_double), target                :: bg(2)      !< Dear ImGui's bounds.

   bg = [vmin, vmax]
   call pressed(label, fig_drag_range(label // c_null_char, ImGuiDataType_Double, c_loc(vg(1)), c_loc(vg(2)), 0.1_c_float, &
                                      c_loc(bg(1)), c_loc(bg(2)), c_null_ptr, range_flags()) == 1_c_int,                 &
                ui_fig_drag_range(ctx, label, vb(1), vb(2), 0.1_c_float, vmin, vmax, flags=range_flags()))
   nvalues = nvalues + 2_int64
   if (any(vg /= vb)) call fail('frame ' // itoa(frame_now) // ' ' // label // ': ends differ')
   call status(label)
   endsubroutine both_range_r64

   pure function range_flags() result(f)
   !< The flags `ig_drag_range` gives (figure_numbers' `range_core`).
   integer(int32) :: f !< Flags.

   f = ior(int(ImGuiSliderFlags_AlwaysClamp, int32), int(ImGuiSliderFlags_ClampZeroRange, int32))
   endfunction range_flags

   subroutine both_list(label, k, items_in, height)
   !< `fig_list_box` and `ui_fig_list_box` of the list box `k`'s current item.
   character(len=*), intent(in) :: label       !< Label.
   integer(int32),   intent(in) :: k           !< List box.
   character(len=*), intent(in) :: items_in(:) !< Items.
   real(real64),     intent(in) :: height      !< Height.
   character(kind=c_char, len=:), allocatable :: flat !< The items, one after the other.
   integer(int32)               :: i           !< Item.

   flat = ''
   do i = 1_int32, size(items_in, kind=int32)
      flat = flat // items_in(i)
   enddo
   call pressed(label, fig_list_box(label // c_null_char, cur_g(k), flat, len(items_in, c_int), &
                                    size(items_in, kind=c_int), real(height, c_double)) == 1_c_int, &
                ui_fig_list_box(ctx, label, cur_b(k), items_in, height))
   nvalues = nvalues + 1_int64
   if (cur_g(k) /= cur_b(k)) call fail('frame ' // itoa(frame_now) // ' ' // label // ': current items differ')
   call status(label)
   endsubroutine both_list

   subroutine both_canvas(id, width, height)
   !< `fig_canvas` and `ui_fig_canvas`; every field of the event compared.
   character(len=*), intent(in) :: id     !< Identifier.
   real(real64),     intent(in) :: width  !< Width.
   real(real64),     intent(in) :: height !< Height.
   type(fig_canvas_event)       :: eg     !< Dear ImGui's event.
   type(ui_canvas_event)        :: eb     !< B's.
   integer(c_int)               :: st     !< Status.
   logical                      :: kg, kb !< SetItemKeyOwner's results.

   st = fig_canvas(id, len(id, c_int), real(width, c_double), real(height, c_double), 0_c_long_long, eg)
   if (st /= 0_c_int) call fail('fig_canvas failed')
   call ui_fig_canvas(ctx, id, width, height, eb)
   call ev_l('hovered', eg%hovered, eb%hovered)
   call ev_l('active', eg%active, eb%active)
   call ev_l3('clicked', eg%clicked, eb%clicked)
   call ev_l3('double_clicked', eg%double_clicked, eb%double_clicked)
   call ev_l3('down', eg%down, eb%down)
   call ev_l3('released', eg%released, eb%released)
   call ev_l('ctrl', eg%ctrl, eb%ctrl)
   call ev_l('shift', eg%shift, eb%shift)
   call ev_l('alt', eg%alt, eb%alt)
   call ev_l('super', eg%super, eb%super)
   call ev_r('mouse', eg%mouse, eb%mouse)
   call ev_r('drag', eg%drag, eb%drag)
   call ev_r('delta', eg%delta, eb%delta)
   call ev_r('wheel', [eg%wheel, eg%wheel_h], [eb%wheel, eb%wheel_h])
   call ev_r('origin', eg%origin, eb%origin)
   call ev_r('size', eg%size, eb%size)
   if (eb%clicked(1)) nev(1) = nev(1) + 1_int32
   if (eb%clicked(2)) nev(2) = nev(2) + 1_int32
   if (eb%clicked(3)) nev(3) = nev(3) + 1_int32
   if (eb%double_clicked(1)) nev(4) = nev(4) + 1_int32
   if (any(eb%released)) nev(5) = nev(5) + 1_int32
   if (any(eb%drag /= 0.0_c_float)) nev(6) = nev(6) + 1_int32
   if (eb%wheel /= 0.0_c_float) nev(7) = nev(7) + 1_int32
   if (eb%ctrl .and. eb%active) nev(8) = nev(8) + 1_int32
   ! G3 H9: SetItemKeyOwner(key) on the canvas (the item drawn last) against B's public ui_set_item_key_owner
   kg = logical(igSetItemKeyOwner_Nil(int(ImGuiKey_MouseWheelY, c_int)))
   kb = ui_set_item_key_owner(ctx, int(ImGuiKey_MouseWheelY, int32))
   if (kg .neqv. kb) call fail('frame ' // itoa(frame_now) // ': SetItemKeyOwner(MouseWheelY) differs')
   if (kb) nkeyown = nkeyown + 1_int32
   kg = logical(igSetItemKeyOwner_Nil(int(ImGuiKey_MouseWheelX, c_int)))
   kb = ui_set_item_key_owner(ctx, int(ImGuiKey_MouseWheelX, int32))
   if (kg .neqv. kb) call fail('frame ' // itoa(frame_now) // ': SetItemKeyOwner(MouseWheelX) differs')
   call status(id)
   contains
      subroutine ev_l(name, a, b)
      !< A flag of the event.
      character(len=*), intent(in) :: name !< Field.
      integer(c_int),   intent(in) :: a    !< Dear ImGui's.
      logical,          intent(in) :: b    !< B's.

      nvalues = nvalues + 1_int64
      if ((a == 1_c_int) .neqv. b) call fail('frame ' // itoa(frame_now) // ' canvas event: ' // name // ' differs')
      endsubroutine ev_l

      subroutine ev_l3(name, a, b)
      !< A flag per button of the event.
      character(len=*), intent(in) :: name !< Field.
      integer(c_int),   intent(in) :: a(3) !< Dear ImGui's.
      logical,          intent(in) :: b(3) !< B's.
      integer(int32)               :: i    !< Button.

      do i = 1_int32, 3_int32
         call ev_l(name // '(' // itoa(i) // ')', a(i), b(i))
      enddo
      endsubroutine ev_l3

      subroutine ev_r(name, a, b)
      !< Values of the event, to the bit.
      character(len=*), intent(in) :: name !< Field.
      real(c_double),   intent(in) :: a(:) !< Dear ImGui's.
      real(c_float),    intent(in) :: b(:) !< B's.

      nvalues = nvalues + size(a, kind=int64)
      if (any(a /= real(b, c_double))) call fail('frame ' // itoa(frame_now) // ' canvas event: ' // name // ' differs ' // &
                                                 ftoa(real(a(1), c_float)) // ' ' // ftoa(b(1)))
      endsubroutine ev_r
   endsubroutine both_canvas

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
   if (qb(7)) ntoggled = ntoggled + 1_int32
   vmin = igGetItemRectMin()
   vmax = igGetItemRectMax()
   if (vmin%x /= ctx%last_item_rect(1) .or. vmin%y /= ctx%last_item_rect(2) .or. vmax%x /= ctx%last_item_rect(3) .or. &
       vmax%y /= ctx%last_item_rect(4)) call fail('frame ' // itoa(frame_now) // ' ' // label // ': item rect differs ' // &
       ftoa(vmin%x) // ' ' // ftoa(vmin%y) // ' ' // ftoa(vmax%x) // ' ' // ftoa(vmax%y) // ' B ' // &
       ftoa(ctx%last_item_rect(1)) // ' ' // ftoa(ctx%last_item_rect(2)) // ' ' // ftoa(ctx%last_item_rect(3)) // ' ' // &
       ftoa(ctx%last_item_rect(4)))
   call record(label, ctx%last_item_rect)
   call check_alpha(label)
   if (int(igGetMouseCursor(), int32) /= ctx%mouse_cursor) then
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': the mouse cursor differs (Dear ' // &
                itoa(int(igGetMouseCursor(), int32)) // ', B ' // itoa(ctx%mouse_cursor) // ')')
   elseif (ctx%mouse_cursor /= 0_int32) then
      ncursor = ncursor + 1_int32
   endif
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
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_figure: FAIL ', msg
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
endmodule figure_test_ui_figure_state

program figure_test_ui_figure
!< figure_test_ui_figure, the Fortran core's text links, splitter and FIGURE's own widgets against Dear ImGui's and the
!< native layer's: results, values, item queries, lists, pictures.
!<
!< szaghi/figure#15 P19: see figure_test_ui_figure_state.
use figure_test_ui_figure_state, only : run

implicit none

call run()
endprogram figure_test_ui_figure
