!< figure_test_ui_dock_state, figure_test_ui_dock's state and checks (its frame hook is a module procedure).
module figure_test_ui_dock_state
!< figure_test_ui_dock_state, figure_test_ui_dock's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P24 (K2), Implementation B: docking as a tiling tree, against Dear ImGui in the same program. A
!< headless application runs NF frames; before each frame the same scripted mouse events are queued to Dear ImGui's IO
!< and to B's context, and the same UI is built on both sides:
!< - the dock layout FIGURE builds (figure_dock's calls: the native layer's `fig_dock_layout_begin`, `fig_dock_split`,
!<   `fig_dock_window`, `fig_dock_layout_end`, `fig_dock_space` on Dear ImGui's side, figure_ui_dock's
!<   `ui_fig_dock_layout_begin`, `ui_dock_builder_split_node`, `_dock_window`, `_finish`, `ui_fig_dock_space` on B's):
!<   the dock space 'main' over the main viewport (pass-through central node, `NoTabBar`: a node shows its first
!<   window, the tab bars are figure_test_ui_dock_tabs'), split left 0.35 ('Tree'), the rest split down 0.3 ('Log'
!<   below, 'Mesh' in the central node above); 'Notes' and 'Extra' floating;
!< - the splitters dragged: Tree's against the right part, Mesh's against Log's (the touching nodes limit it, the nodes
!<   beyond keep their size), later the left part's (Tree's node and Notes' after the drop) against the right one: Tree's
!<   node keeps its size, Notes' takes the change (`WantLockSizeOnce`);
!< - 'Notes' dragged by its title bar onto Tree's node's right drop rectangle (a split of that node, the previews drawn
!<   on the foreground list), 'Extra' onto the dock space's outer bottom one (a split of the root);
!< - 'Props' dragged onto the bottom drop rectangle of Notes' node (a split of a split);
!< - 'Log' not submitted for some frames (its node hidden, its sibling taking the space, then shown again where it was);
!< - 'Mesh' moved by `SetNextWindowPos` (`ig_set_next_window`): undocked, an ordinary floating window; the central node
!<   left empty passes the mouse through to what is behind (the dock space's hit-test hole, its background drawn
!<   around it); 'Mesh' clicked last, focused;
!< - the main menu bar from F_MENU on: the work area shrinks, the dock space with it, the nodes without the central node
!<   resized by their `SizeRef` ratios (rounded).
!<
!< Compared, to the bit: after each Begin the window's position, size, dock ID and docked state; after the windows the
!< dock tree from the root (each node's ID, flags, split axis, position, size, `SizeRef`, visibility, windows, host,
!< visible window, central node, selected tab), the count of nodes, the hovered window; after each frame's `Render`
!< (the native layer's frame hook) Dear ImGui's draw data against B's frame, list by list (commands, indices, vertices,
!< texture coordinates mapped through each atlas's rectangles), then the pictures through figure_render_cpu (no pixel's
!< channel may differ by more than 2); at F_INI Dear ImGui's ini text of the windows (`[Window]`, with `DockId`) against
!< B's.
!<
!< The saved layout (K8): at the end B's settings are saved as FIGURE's INI (printed), read into a fresh context, and the
!< same UI run there for three frames: its dock tree and its last frame equal the session's to the bit. The same text is
!< then read back into the session's own context, its windows docked (cleared first, as FIGURE's `apply_layout`:
!< `ClearIniSettings`, `LoadIniSettingsFromMemory`), and the UI run there for six frames: its dock tree (each node's
!< windows too) equals the fresh context's.
!<
!< The characters are loaded in figure_test_ui_dock's order (`GLYPHS`), which keeps the shown glyphs off the atlases'
!< left edge (the atlas layout residual of figure_test_ui_value's header).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_funloc, c_int, &
                                        c_int16_t, c_int32_t, c_int64_t, c_int8_t, c_loc, c_null_char, c_null_funptr, &
                                        c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write, fig_dock_layout_begin, fig_dock_split, fig_dock_window, &
                            fig_dock_layout_end, fig_dock_space, fig_window_dock, fig_dock_id
use figure_cimgui, only : im_vec2, igBegin, igCalcTextSize, igEnd, igGetCurrentContext, igGetDrawListSharedData, igGetFont, &
                          igGetFontSize, igGetIO_Nil, igGetMainViewport, igGetStyle, igGetStyleColorVec4, igGetWindowPos, &
                          igGetWindowSize, igSetNextWindowPos, igSetNextWindowSize, igTextUnformatted, &
                          igSaveIniSettingsToMemory, igBeginMainMenuBar, igEndMainMenuBar
use figure_cimgui_enums, only : ImGuiCol_COUNT, ImGuiCond_Always, ImGuiCond_FirstUseEver, ImGuiDir_Down, ImGuiDir_Left, &
                                ImGuiDir_Right, ImGuiDir_Up, ImGuiDir_None
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_dock
use figure_ui_dock_data, only : ui_dock_find_node, ui_dock_node, UI_DNF_NO_TAB_BAR
use figure_ui_hash, only : ui_hash_str
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos
use figure_ui_render, only : ui_render, ui_set_font
use figure_ui_settings, only : ui_settings_clear, ui_settings_save_string, ui_settings_load_string
use figure_ui_style, only : style_default_theme
use figure_ui_widgets, only : ui_text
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
   function igDockBuilderGetNode(node_id) result(res) bind(C, name='igDockBuilderGetNode')
   !< DockBuilderGetNode (imgui_internal.h).
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: node_id !< C `ImGuiID`.
   type(c_ptr)           :: res     !< C `ImGuiDockNode*`.
   endfunction igDockBuilderGetNode

   function igIsWindowDocked() result(res) bind(C, name='igIsWindowDocked')
   !< IsWindowDocked.
   import :: c_bool
   implicit none
   logical(c_bool) :: res !< Docked.
   endfunction igIsWindowDocked

   function igGetWindowDockID() result(res) bind(C, name='igGetWindowDockID')
   !< GetWindowDockID.
   import :: c_int
   implicit none
   integer(c_int) :: res !< Dock ID.
   endfunction igGetWindowDockID

   function strlen(s) result(n) bind(C, name='strlen')
   !< strlen.
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr), value :: s !< C string.
   integer(c_size_t)  :: n !< Length.
   endfunction strlen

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
integer(int32), parameter :: NF = 124_int32          !< Frames.
integer(int32), parameter :: F_INI = 118_int32       !< The frame Dear ImGui's ini text is compared.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
logical,        parameter :: RT_CLICK = .false.  !< The round trip clicks the window under the mouse (not here: Mesh, focused
                                                 !< at the end of the session, is the last window begun, focused there too).
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: CTX_SIZE = 11640_int32  !< sizeof(ImGuiContext) (1.93, FIGURE's build).
integer(int32), parameter :: OG_HOVERED = 5672_int32 !< offsetof(ImGuiContext, HoveredWindow).
integer(int32), parameter :: OG_NODES = 10608_int32  !< offsetof(ImGuiContext, DockContext.Nodes) (an ImGuiStorage).
integer(int32), parameter :: OW_ID = 16_int32        !< offsetof(ImGuiWindow, ID).
! ImGuiDockNode (imgui_internal.h 1.93 docking, FIGURE's build: scratchpad offsets program)
integer(int32), parameter :: ON_SIZEOF = 216_int32   !< sizeof(ImGuiDockNode).
integer(int32), parameter :: ON_ID = 0_int32, ON_SHARED = 4_int32, ON_LOCAL = 8_int32, ON_MERGED = 16_int32 !< Offsets.
integer(int32), parameter :: ON_PARENT = 24_int32, ON_CHILD = 32_int32, ON_WINDOWS = 48_int32 !< ...
integer(int32), parameter :: ON_POS = 72_int32, ON_SIZE = 80_int32, ON_SIZE_REF = 88_int32, ON_AXIS = 96_int32 !< ...
integer(int32), parameter :: ON_HOST = 144_int32, ON_VISIBLE_WINDOW = 152_int32, ON_CENTRAL = 160_int32 !< ...
integer(int32), parameter :: ON_LAST_FOCUSED = 192_int32, ON_SELECTED = 196_int32, ON_BITS = 208_int32 !< ...
integer(int32), parameter :: ON_TABBAR = 64_int32  !< offsetof(ImGuiDockNode, TabBar).
integer(int32), parameter :: TB_SIZEOF = 72_int32, TB_TABS = 8_int32, TB_SELECTED = 32_int32, TB_NEXT = 36_int32 !< ImGuiTabBar.
integer(int32), parameter :: TB_VISIBLE = 44_int32, TB_RECT = 56_int32, TABITEM_SIZEOF = 56_int32 !< ... ImGuiTabItem.
character(len=*), parameter :: GLYPHS = 'abcdefgq@hijklmnopqrstuvwxyzABCDEFGHIJKLMNWOPQRSTUVXYZ01234567~89 .,;:!?''"#%&()' &
                                        //'*+-/<=>[]_{|}@$^' !< The characters the UI uses, loaded first (see the header).
integer(int32), parameter :: NWINS = 6_int32         !< Windows.
character(len=5), parameter :: NAMES(NWINS) = ['Tree ', 'Log  ', 'Notes', 'Extra', 'Props', 'Mesh '] !< Windows, in Begin order.

type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(ui_context), target   :: ctx2              !< A fresh context reading the saved layout.
type(ui_context), pointer  :: bc => null()      !< B's context the UI is built in.
logical                    :: dear_on = .true.  !< The UI built on Dear ImGui's side too (false: the round trip).
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: bframe_last       !< B's last frame of the session.
type(render_frame)         :: bframe2           !< The fresh context's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
type(c_ptr)                :: io_ptr            !< Dear ImGui's IO.
integer(c_int8_t), pointer :: io_raw(:)         !< IO bytes.
integer(c_int8_t), pointer :: g_raw(:)          !< Dear ImGui's context bytes.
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
integer(int32)             :: nwin = 0_int32    !< Window rects compared.
integer(int32)             :: nnodes = 0_int32  !< Nodes compared.
integer(int32)             :: ntrees = 0_int32  !< Trees compared.
integer(int32)             :: ntabbars = 0_int32 !< Tab bars compared.
integer(int32)             :: nhover = 0_int32  !< Hovered windows compared.
integer(int32)             :: nsplit_held = 0_int32 !< Frames a dock splitter is held (B).
integer(int32)             :: ndocked_notes = 0_int32 !< Frames 'Notes' is docked (B).
integer(int32)             :: ndocked_extra = 0_int32 !< Frames 'Extra' is docked (B).
integer(int32)             :: ndocked_props = 0_int32 !< Frames 'Props' is docked below 'Notes' (B).
integer(int32)             :: nmesh_floating = 0_int32 !< Frames 'Mesh' floats after its undock (B).
integer(int32)             :: nlog_hidden = 0_int32 !< Frames Log's node is hidden (B).
integer(int32)             :: nhole = 0_int32   !< Frames the dock space has a hit-test hole (B).
integer(int32)             :: nhole_hover = 0_int32 !< Frames the mouse is in the hole, hovering no dock space window.
integer(int32)             :: npreview = 0_int32 !< Frames a drop is previewed on the foreground list (B).
integer(int32)             :: nini = 0_int32    !< Ini texts compared.
integer(int32)             :: nrt_nodes = 0_int32 !< Round trip: nodes compared.
integer(int32)             :: nrt_bad = 0_int32 !< Round trip: values differing.
integer(int64)             :: nrt_vtx = 0_int64 !< Round trip: vertices compared.
logical                    :: rt_frame_ok = .false. !< Round trip: the last frame equal.
integer(int32)             :: ids_d(4) = 0_int32 !< Dear ImGui's nodes of the layout: Tree's, the rest, Log's, Mesh's.
integer(int32)             :: ids_b(4) = 0_int32 !< B's.
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
real(c_float)              :: drag_to(2) = 0.0_c_float   !< The current drag's target [pixels].
real(c_float)              :: drag_from(2) = 0.0_c_float !< ... its start [pixels].
character(len=:), allocatable :: ini_text      !< The saved layout (FIGURE's INI).

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_dock: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call c_f_pointer(igGetCurrentContext(), g_raw, [CTX_SIZE])
   bc => ctx
   call setup(ctx)
   call ui_dock_enable(ctx, .true.)
   call e_pos(790.0_c_float, 590.0_c_float)
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_test_ui_dock: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT), rd_bool(io_raw, OI_WANT_TEXT))
      call script(f)
      call tally(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   armed = .true.
   if (.not. app%next_frame()) error stop 'figure_test_ui_dock: next_frame returned false headless'
   armed = .false.
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   bframe_last = bframe
   call round_trip()
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_dock: frames compared ', nframes, ', lists ', &
      nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_dock: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_dock: trees compared ', ntrees, ', nodes ', nnodes, &
      ', window rects ', nwin, ', hovered windows ', nhover, ', ini texts ', nini
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_dock: frames splitter held ', &
      nsplit_held, ', Notes docked ', ndocked_notes, ', Extra docked ', ndocked_extra, ', Props docked ', ndocked_props, &
      ', Mesh floating ', nmesh_floating, &
      ', Log''s node hidden ', nlog_hidden, ', hole ', nhole, ' (hovered through ', nhole_hover, '), drops previewed ', npreview
   write(output_unit, '(A,I0,A,I0,A,I0,A,L1)') 'figure_test_ui_dock: round trip: nodes compared ', nrt_nodes, &
      ', values differing ', nrt_bad, ', vertices ', nrt_vtx, ', frame equal ', rt_frame_ok
   ok = nfail == 0_int32 .and. nframes >= NF - 1_int32 .and. npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. &
        nnodes > 0_int32 .and. nsplit_held >= 10_int32 .and. ndocked_notes >= 20_int32 .and. ndocked_extra >= 10_int32 .and. &
        ndocked_props >= 10_int32 .and. &
        nmesh_floating >= 10_int32 .and. nlog_hidden >= 5_int32 .and. nhole >= 10_int32 .and. nhole_hover >= 1_int32 .and. &
        npreview >= 6_int32 .and. nini == 1_int32 .and. nrt_nodes > 0_int32 .and. nrt_bad == 0_int32 .and. rt_frame_ok
   write(output_unit, '(A,I0)') 'figure_test_ui_dock: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine tally(f)
   !< The scenario's counters, from B's state after frame `f`'s UI.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: w, n !< Window, node.

   if (ctx%active_id /= 0_int32 .and. ctx%active_id_window /= 0_int32) then
      if (iand(ctx%windows(ctx%active_id_window)%flags, ImGuiWindowFlags_DockNodeHost) /= 0_int32) &
         nsplit_held = nsplit_held + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'Notes')
   if (w /= 0_int32) then
      if (ctx%windows(w)%dock_is_active) ndocked_notes = ndocked_notes + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'Extra')
   if (w /= 0_int32) then
      if (ctx%windows(w)%dock_is_active) ndocked_extra = ndocked_extra + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'Props')
   if (w /= 0_int32) then
      if (ctx%windows(w)%dock_is_active) ndocked_props = ndocked_props + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'Mesh')
   if (w /= 0_int32 .and. f > 88_int32) then
      if (.not. ctx%windows(w)%dock_is_active .and. ctx%windows(w)%dock_node == 0_int32) nmesh_floating = nmesh_floating + 1_int32
   endif
   n = ui_dock_find_node(ctx%dock, ids_b(3))
   if (n /= 0_int32) then
      if (.not. ctx%dock%nodes(n)%is_visible) nlog_hidden = nlog_hidden + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'WindowOverViewport_11111111/DockSpace_' // hex8(fig_dock_id('main', 4_c_int)))
   if (w /= 0_int32) then
      if (ctx%windows(w)%hit_test_hole_size(1) /= 0_int32) then
         nhole = nhole + 1_int32
         if (f >= 92_int32 .and. f <= 94_int32 .and. ctx%hovered_window /= w .and. &
             ctx%hovered_window /= ctx%windows(w)%parent) nhole_hover = nhole_hover + 1_int32
      endif
   endif
   if (ctx%fg_frame == ctx%frame_count .and. ctx%drag_drop_active) npreview = npreview + 1_int32
   endsubroutine tally

   function hex8(id) result(s)
   !< An ID as 8 upper-case hexadecimal digits (`%08X`).
   integer(c_int), intent(in) :: id !< ID.
   character(len=8)           :: s  !< Text.

   write(s, '(Z8.8)') iand(int(id, int64), 4294967295_int64)
   endfunction hex8

   ! set-up and the frame hook

   subroutine setup(ctx)
   !< B's context as Dear ImGui's: style (checked), fonts (Dear ImGui's current font's sources), display, configuration,
   !< time, frame; the characters the UI uses loaded in both atlases.
   type(ui_context), intent(inout), target :: ctx !< B's context set up (the session's, or the round trip's).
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
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_dock: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_dock: font size ', ctx%font_size
   ! the glyphs, then the ellipsis, loaded on both sides
   v = igCalcTextSize(GLYPHS // c_null_char, c_null_ptr, .false._c_bool, -1.0_c_float)
   ts = ui_calc_text_size(ctx, GLYPHS)
   if (v%x /= ts(1) .or. v%y /= ts(2)) call fail('the glyphs'' text size differs')
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   call c_f_pointer(ImFontBaked_FindGlyph(ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float), &
                                          wchar(ctx%atlas%font(bf)%ellipsis_char)), gp)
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
   call get_environment_variable('FIGURE_TEST_UI_DOCK_DUMP', dir, dl)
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

   ! events

   subroutine inject(f)
   !< The events queued before frame `f` (positions from B's state at the end of the last frame).
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: m(2) !< Mouse.
   integer(int32)             :: w, n !< Window, node.
   logical                    :: ok   !< Drop offered.

   m = ctx%io%mouse_pos
   select case (f)
   case (8) ! the splitter between Tree's node and the rest
      n = ui_dock_find_node(ctx%dock, ids_b(1))
      call e_pos(ctx%dock%nodes(n)%pos(1) + ctx%dock%nodes(n)%size(1) + 1.0_c_float, &
                 ctx%dock%nodes(n)%pos(2) + 0.5_c_float * ctx%dock%nodes(n)%size(2))
   case (10, 24, 36, 58, 76, 98, 111)
      call e_btn(.true.)
   case (12, 14, 16)
      call e_pos(m(1) + 15.0_c_float, m(2))
   case (19, 31, 50, 72, 88, 106, 112)
      call e_btn(.false.)
   case (22) ! the splitter between Mesh's node and Log's
      n = ui_dock_find_node(ctx%dock, ids_b(3))
      call e_pos(ctx%dock%nodes(n)%pos(1) + 0.5_c_float * ctx%dock%nodes(n)%size(1), ctx%dock%nodes(n)%pos(2) - 1.0_c_float)
   case (26, 28)
      call e_pos(m(1), m(2) - 20.0_c_float)
   case (34) ! 'Notes' by its title bar
      w = wnd('Notes')
      drag_from = [ctx%windows(w)%pos(1) + 30.0_c_float, ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%title_bar_height]
      call e_pos(drag_from(1), drag_from(2))
   case (38) ! ... to the right drop rectangle of Tree's node
      ok = ui_dock_calc_drop_pos(ctx, ids_b(1), wnd('Notes'), ImGuiDir_Right, .false., drag_to)
      if (.not. ok) call fail('no right drop offered on Tree''s node')
      call glide(1_int32)
   case (40, 42, 44)
      call glide((f - 36_int32) / 2_int32)
   case (56) ! 'Extra' by its title bar
      w = wnd('Extra')
      drag_from = [ctx%windows(w)%pos(1) + 30.0_c_float, ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%title_bar_height]
      call e_pos(drag_from(1), drag_from(2))
   case (60) ! ... to the dock space's outer bottom drop rectangle
      ok = ui_dock_calc_drop_pos(ctx, int(fig_dock_id('main', 4_c_int), int32), wnd('Extra'), ImGuiDir_Down, .true., drag_to)
      if (.not. ok) call fail('no outer bottom drop offered on the dock space')
      call glide(1_int32)
   case (62, 64, 66)
      call glide((f - 58_int32) / 2_int32)
   case (74) ! 'Props' by its title bar ...
      w = wnd('Props')
      drag_from = [ctx%windows(w)%pos(1) + 30.0_c_float, ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%title_bar_height]
      call e_pos(drag_from(1), drag_from(2))
   case (78) ! ... to the bottom drop rectangle of Notes' node
      ok = ui_dock_calc_drop_pos(ctx, ctx%dock%nodes(ctx%windows(wnd('Notes'))%dock_node)%id, wnd('Props'), ImGuiDir_Down, &
                                 .false., drag_to)
      if (.not. ok) call fail('no bottom drop offered on Notes'' node')
      call glide(1_int32)
   case (80, 82, 84)
      call glide((f - 76_int32) / 2_int32)
   case (92) ! into the empty central node: the hole
      n = ui_dock_find_node(ctx%dock, ids_b(4))
      call e_pos(ctx%dock%nodes(n)%pos(1) + 0.5_c_float * ctx%dock%nodes(n)%size(1), &
                 ctx%dock%nodes(n)%pos(2) + 0.5_c_float * ctx%dock%nodes(n)%size(2))
   case (96) ! the splitter between the left part (Tree's node and Notes') and the right: Tree's node keeps its size
      n = ui_dock_find_node(ctx%dock, ids_b(1))
      call e_pos(ctx%dock%nodes(n)%pos(1) + ctx%dock%nodes(n)%size(1) + 1.0_c_float, &
                 ctx%dock%nodes(n)%pos(2) + 0.5_c_float * ctx%dock%nodes(n)%size(2))
   case (100, 102, 104)
      call e_pos(m(1) - 10.0_c_float, m(2))
   case (110) ! 'Mesh' (floating) by its title bar: focused
      w = wnd('Mesh')
      call e_pos(ctx%windows(w)%pos(1) + 40.0_c_float, ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%title_bar_height)
   case (114) ! rest in Tree's contents
      w = wnd('Tree')
      call e_pos(ctx%windows(w)%pos(1) + 12.0_c_float, ctx%windows(w)%pos(2) + ctx%windows(w)%size(2) - 12.0_c_float)
   endselect
   endsubroutine inject

   subroutine glide(k)
   !< The k-th of four steps from `drag_from` to `drag_to`.
   integer(int32), intent(in) :: k !< Step (1 to 4).
   real(c_float)              :: t !< Fraction.

   t = real(k, c_float) / 4.0_c_float
   call e_pos(drag_from(1) + (drag_to(1) - drag_from(1)) * t, drag_from(2) + (drag_to(2) - drag_from(2)) * t)
   endsubroutine glide

   function wnd(name) result(w)
   !< B's window of a name.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   if (w == 0_int32) error stop 'figure_test_ui_dock: a window of the script is missing'
   endfunction wnd

   ! the UI

   subroutine script(f)
   !< The dock space and the windows of frame `f`, on both sides.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: k !< Window.

   if (f >= 108_int32) call menu_bar() ! the work area shrinks: the dock space too, its splits by their ratios
   call layout()
   do k = 1_int32, NWINS
      if (k == 2_int32 .and. f >= 76_int32 .and. f <= 84_int32) cycle ! 'Log' not submitted
      call window_k(k, f)
   enddo
   if (.not. dear_on) return
   call cmp_tree()
   call cmp_hovered()
   if (f == F_INI) call cmp_ini()
   endsubroutine script

   subroutine layout()
   !< FIGURE's dock layout, built once, and the dock space over the viewport.
   integer(c_int)  :: root, nd, st, a, b, c, d !< Dear ImGui's: dock space, needed, status, nodes.
   integer(int32)  :: rb, ab, bb, cb, db, r    !< B's.
   logical         :: needed                   !< B's layout to build.

   root = fig_dock_id('main', 4_c_int)
   rb = ui_hash_str('main', 0_int32)
   if (dear_on .and. rb /= int(root, int32)) call fail('the dock space''s ID differs')
   nd = 0_c_int
   if (dear_on) st = fig_dock_layout_begin(root, nd)
   needed = ui_fig_dock_layout_begin(bc, rb)
   if (dear_on .and. (needed .neqv. nd == 1_c_int)) call fail('fig_dock_layout_begin differs')
   if (needed) then
      if (dear_on) then
         st = fig_dock_split(root, int(ImGuiDir_Left, c_int), 0.35_c_double, a, b)
         st = fig_dock_window('Tree', 4_c_int, a)
         st = fig_dock_split(b, int(ImGuiDir_Down, c_int), 0.3_c_double, c, d)
         st = fig_dock_window('Log', 3_c_int, c)
         st = fig_dock_window('Mesh', 4_c_int, d)
         st = fig_dock_layout_end(root)
         ids_d = int([a, b, c, d], int32)
      endif
      r = ui_dock_builder_split_node(bc, rb, ImGuiDir_Left, real(0.35_c_double, c_float), ab, bb)
      call ui_dock_builder_dock_window(bc, 'Tree', ab)
      r = ui_dock_builder_split_node(bc, bb, ImGuiDir_Down, real(0.3_c_double, c_float), cb, db)
      call ui_dock_builder_dock_window(bc, 'Log', cb)
      call ui_dock_builder_dock_window(bc, 'Mesh', db)
      call ui_dock_builder_finish(bc, rb)
      ids_b = [ab, bb, cb, db]
      if (dear_on .and. any(ids_b /= ids_d)) call fail('the split nodes'' IDs differ')
   endif
   if (dear_on) st = fig_dock_space(root, int(UI_DNF_NO_TAB_BAR, c_int))
   call ui_fig_dock_space(bc, rb, UI_DNF_NO_TAB_BAR)
   endsubroutine layout

   subroutine window_k(k, f)
   !< The window `NAMES(k)` of frame `f`.
   integer(int32), intent(in) :: k    !< Window.
   integer(int32), intent(in) :: f    !< Frame.
   character(len=:), allocatable :: name !< Name.
   logical(c_bool) :: vd   !< Dear ImGui's Begin.
   logical         :: vb   !< B's.
   integer(c_int)  :: did, ddocked, st !< Dear ImGui's dock ID, docked, status.

   name = trim(NAMES(k))
   select case (name)
   case ('Notes')
      call both_next(500.0_c_float, 380.0_c_float, 220.0_c_float, 140.0_c_float, ImGuiCond_FirstUseEver)
   case ('Extra')
      call both_next(40.0_c_float, 460.0_c_float, 200.0_c_float, 110.0_c_float, ImGuiCond_FirstUseEver)
   case ('Props')
      call both_next(560.0_c_float, 250.0_c_float, 180.0_c_float, 90.0_c_float, ImGuiCond_FirstUseEver)
   case ('Mesh')
      if (f >= 88_int32) call both_next(20.0_c_float, 380.0_c_float, 180.0_c_float, 140.0_c_float, ImGuiCond_Always)
   endselect
   if (dear_on) vd = igBegin(name // c_null_char, c_null_ptr, 0_c_int)
   vb = ui_begin(bc, name)
   if (dear_on) then
      call check_l(name // ': Begin', logical(vd), vb)
      call cmp_window(name)
      st = fig_window_dock(did, ddocked)
      if (int(did, int32) /= ui_get_window_dock_id(bc) .or. (ddocked == 1_c_int .neqv. ui_is_window_docked(bc))) &
         call fail('frame ' // itoa(bc%frame_count) // ' ' // name // ': dock ID, docked (Dear, B) ' // itoa(int(did, int32)) &
                   // ' ' // itoa(int(ddocked, int32)) // ' / ' // itoa(ui_get_window_dock_id(bc)) // ' ' // &
                   merge('1', '0', ui_is_window_docked(bc)))
   endif
   call both_text(name // ' contents')
   call both_text('value = 1.25, flag = on')
   if (dear_on) call igEnd()
   call ui_end(bc)
   endsubroutine window_k

   subroutine menu_bar()
   !< The main menu bar (`BeginMainMenuBar`) on both sides, a text in it.
   logical(c_bool) :: vd !< Dear ImGui's.
   logical         :: vb !< B's.

   if (dear_on) vd = igBeginMainMenuBar()
   vb = ui_begin_main_menu_bar(bc)
   if (dear_on) call check_l('frame ' // itoa(bc%frame_count) // ': BeginMainMenuBar', logical(vd), vb)
   if (vb) then
      call both_text('File')
      if (dear_on) call igEndMainMenuBar()
      call ui_end_main_menu_bar(bc)
   endif
   endsubroutine menu_bar

   subroutine both_next(x, y, sx, sy, cond)
   !< The next window's position and size, on both sides.
   real(c_float),  intent(in) :: x, y   !< Position [pixels].
   real(c_float),  intent(in) :: sx, sy !< Size [pixels].
   integer(c_int), intent(in) :: cond   !< ImGuiCond.

   if (dear_on) then
      call igSetNextWindowPos(im_vec2(x, y), cond, im_vec2(0.0_c_float, 0.0_c_float))
      call igSetNextWindowSize(im_vec2(sx, sy), cond)
   endif
   call ui_set_next_window_pos(bc, x, y, int(cond, int32))
   call ui_set_next_window_size(bc, sx, sy, int(cond, int32))
   endsubroutine both_next

   subroutine both_text(text)
   !< A text item on both sides.
   character(len=*), intent(in) :: text !< Text.

   if (dear_on) call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text(bc, text)
   endsubroutine both_text

   subroutine cmp_window(label)
   !< The current window's position and size, after Begin, to the bit.
   character(len=*), intent(in) :: label !< What.
   type(im_vec2)                :: p, s  !< Dear ImGui's.

   p = igGetWindowPos()
   s = igGetWindowSize()
   nwin = nwin + 1_int32
   associate(win => bc%windows(bc%current_window))
   if (p%x /= win%pos(1) .or. p%y /= win%pos(2) .or. s%x /= win%size(1) .or. s%y /= win%size(2)) &
      call fail('frame ' // itoa(bc%frame_count) // ' ' // label // ': window rect (Dear, B) ' // ftoa(p%x) // ' ' // &
                ftoa(p%y) // ' ' // ftoa(s%x) // ' ' // ftoa(s%y) // ' / ' // ftoa(win%pos(1)) // ' ' // ftoa(win%pos(2)) // &
                ' ' // ftoa(win%size(1)) // ' ' // ftoa(win%size(2)))
   endassociate
   endsubroutine cmp_window

   ! the dock tree

   subroutine cmp_tree()
   !< Dear ImGui's dock tree from the dock space against B's, node by node; the nodes counted.
   integer(int32)              :: root   !< Dock space ID.
   integer(int32)              :: nd, nb !< Nodes counted.
   integer(int32)              :: k      !< Pair.
   type(im_vector), pointer    :: v      !< `DockContext.Nodes.Data`.
   integer(c_int8_t), pointer  :: pairs(:) !< Its pairs.

   ntrees = ntrees + 1_int32
   root = int(fig_dock_id('main', 4_c_int), int32)
   call cmp_node(igDockBuilderGetNode(int(root, c_int)), ui_dock_find_node(bc%dock, root), 'root')
   call c_f_pointer(c_loc(g_raw(OG_NODES + 1)), v)
   nd = 0_int32
   if (v%size > 0_c_int) then
      call c_f_pointer(v%data, pairs, [16_int32 * v%size])
      do k = 0_int32, v%size - 1_int32
         if (any(pairs(16_int32 * k + 9_int32:16_int32 * k + 16_int32) /= 0_c_int8_t)) nd = nd + 1_int32
      enddo
   endif
   nb = 0_int32
   do k = 1_int32, bc%dock%n_nodes
      if (bc%dock%nodes(k)%in_use) nb = nb + 1_int32
   enddo
   if (nd /= nb) call fail('frame ' // itoa(bc%frame_count) // ': nodes (Dear, B) ' // itoa(nd) // ' ' // itoa(nb))
   endsubroutine cmp_tree

   recursive subroutine cmp_node(dp, bn, path)
   !< A node of Dear ImGui's (`dp`) against B's (`bn`), then their children.
   type(c_ptr),      intent(in) :: dp   !< Dear ImGui's node (null: none).
   integer(int32),   intent(in) :: bn   !< B's node (0: none).
   character(len=*), intent(in) :: path !< Where in the tree.
   integer(c_int8_t), pointer   :: r(:) !< Dear ImGui's node's bytes.
   type(c_ptr),      pointer    :: wl(:) !< Its windows.
   character(len=:), allocatable :: who !< Label.
   integer(int32)               :: k, nw, bits !< Counter, windows, flags byte.
   type(c_ptr)                  :: cp(2) !< Children.

   who = 'frame ' // itoa(bc%frame_count) // ' node ' // path
   if (.not. c_associated(dp) .or. bn == 0_int32) then
      if (c_associated(dp) .or. bn /= 0_int32) call fail(who // ': present on one side only')
      return
   endif
   nnodes = nnodes + 1_int32
   call c_f_pointer(dp, r, [ON_SIZEOF])
   associate(n => bc%dock%nodes(bn))
   call cmp_i(who // ' ID', rd_i32(r, ON_ID), n%id)
   call cmp_i(who // ' shared flags', rd_i32(r, ON_SHARED), n%shared_flags)
   call cmp_i(who // ' local flags', rd_i32(r, ON_LOCAL), n%local_flags)
   call cmp_i(who // ' merged flags', rd_i32(r, ON_MERGED), n%merged_flags)
   call cmp_i(who // ' split axis', rd_i32(r, ON_AXIS), n%split_axis)
   call cmp_f(who // ' pos', [rd_f32(r, ON_POS), rd_f32(r, ON_POS + 4_int32)], n%pos)
   call cmp_f(who // ' size', [rd_f32(r, ON_SIZE), rd_f32(r, ON_SIZE + 4_int32)], n%size)
   call cmp_f(who // ' size_ref', [rd_f32(r, ON_SIZE_REF), rd_f32(r, ON_SIZE_REF + 4_int32)], n%size_ref)
   bits = iand(int(r(ON_BITS + 2_int32), int32), 255_int32)
   call check_l(who // ' visible', iand(bits, 8_int32) /= 0_int32, n%is_visible)
   call cmp_i(who // ' last focused node', rd_i32(r, ON_LAST_FOCUSED), n%last_focused_node_id)
   call cmp_i(who // ' selected tab', rd_i32(r, ON_SELECTED), n%selected_tab_id)
   call cmp_i(who // ' host window', window_id_at(r, ON_HOST), bwin_id(n%host_window))
   call cmp_i(who // ' visible window', window_id_at(r, ON_VISIBLE_WINDOW), bwin_id(n%visible_window))
   call cmp_i(who // ' central node', node_id_at(r, ON_CENTRAL), bnode_id(n%central_node))
   nw = rd_i32(r, ON_WINDOWS)
   call cmp_i(who // ' windows', nw, n%n_windows)
   if (nw == n%n_windows .and. nw > 0_int32) then
      call c_f_pointer(transfer(r(ON_WINDOWS + 9_int32:ON_WINDOWS + 16_int32), c_null_ptr), wl, [nw])
      do k = 1_int32, nw
         call cmp_i(who // ' window ' // itoa(k), window_id(wl(k)), bc%windows(n%windows(k))%id)
      enddo
   endif
   call cmp_tab_bar(who, transfer(r(ON_TABBAR + 1_int32:ON_TABBAR + 8_int32), c_null_ptr), n%tab_bar)
   cp(1) = transfer(r(ON_CHILD + 1_int32:ON_CHILD + 8_int32), c_null_ptr)
   cp(2) = transfer(r(ON_CHILD + 9_int32:ON_CHILD + 16_int32), c_null_ptr)
   call cmp_node(cp(1), n%child(1), path // '.0')
   call cmp_node(cp(2), n%child(2), path // '.1')
   endassociate
   endsubroutine cmp_node

   subroutine cmp_tab_bar(who, dp, h)
   !< A node's tab bar, Dear ImGui's (`dp`) against B's (`h`): present on both or neither; the selected, next selected
   !< and visible tabs, the tabs' IDs in order, the bar's rectangle.
   character(len=*), intent(in) :: who  !< Label.
   type(c_ptr),      intent(in) :: dp   !< Dear ImGui's tab bar (null: none).
   integer(int32),   intent(in) :: h    !< B's (0: none).
   integer(c_int8_t), pointer   :: r(:) !< Its bytes.
   integer(c_int8_t), pointer   :: tabs(:) !< Its tabs' bytes.
   integer(int32)               :: k, nt !< Counter, tabs.

   if (.not. c_associated(dp) .or. h == 0_int32) then
      if (c_associated(dp) .or. h /= 0_int32) call fail(who // ': tab bar present on one side only')
      return
   endif
   ntabbars = ntabbars + 1_int32
   call c_f_pointer(dp, r, [TB_SIZEOF])
   associate(tb => bc%tab_bars(h))
   call cmp_i(who // ' tab bar selected', rd_i32(r, TB_SELECTED), tb%selected_tab_id)
   call cmp_i(who // ' tab bar next selected', rd_i32(r, TB_NEXT), tb%next_selected_tab_id)
   call cmp_i(who // ' tab bar visible contents', rd_i32(r, TB_VISIBLE), tb%visible_tab_contents_id)
   call cmp_f(who // ' tab bar rect min', [rd_f32(r, TB_RECT), rd_f32(r, TB_RECT + 4_int32)], tb%bar_rect(1:2))
   call cmp_f(who // ' tab bar rect max', [rd_f32(r, TB_RECT + 8_int32), rd_f32(r, TB_RECT + 12_int32)], tb%bar_rect(3:4))
   nt = rd_i32(r, TB_TABS)
   call cmp_i(who // ' tabs', nt, tb%n_tabs)
   if (nt == tb%n_tabs .and. nt > 0_int32) then
      call c_f_pointer(transfer(r(TB_TABS + 9_int32:TB_TABS + 16_int32), c_null_ptr), tabs, [TABITEM_SIZEOF * nt])
      do k = 1_int32, nt
         call cmp_i(who // ' tab ' // itoa(k), rd_i32(tabs, TABITEM_SIZEOF * (k - 1_int32)), tb%tabs(k)%id)
      enddo
   endif
   endassociate
   endsubroutine cmp_tab_bar

   function window_id(p) result(id)
   !< An `ImGuiWindow*`'s ID (0: null).
   type(c_ptr), intent(in)    :: p   !< Window.
   integer(int32)             :: id  !< ID.
   integer(c_int8_t), pointer :: r(:) !< Its bytes.

   id = 0_int32
   if (.not. c_associated(p)) return
   call c_f_pointer(p, r, [OW_ID + 4_int32])
   id = rd_i32(r, OW_ID)
   endfunction window_id

   function window_id_at(r, off) result(id)
   !< The ID of the window pointed to at an offset of a node's bytes.
   integer(c_int8_t), intent(in) :: r(:) !< Bytes.
   integer(int32),    intent(in) :: off  !< Offset.
   integer(int32)                :: id   !< ID (0: none).

   id = window_id(transfer(r(off + 1_int32:off + 8_int32), c_null_ptr))
   endfunction window_id_at

   function node_id_at(r, off) result(id)
   !< The ID of the node pointed to at an offset of a node's bytes.
   integer(c_int8_t), intent(in) :: r(:) !< Bytes.
   integer(int32),    intent(in) :: off  !< Offset.
   integer(int32)                :: id   !< ID (0: none).
   type(c_ptr)                   :: p    !< Node.
   integer(c_int8_t), pointer    :: q(:) !< Its bytes.

   id = 0_int32
   p = transfer(r(off + 1_int32:off + 8_int32), c_null_ptr)
   if (.not. c_associated(p)) return
   call c_f_pointer(p, q, [4])
   id = rd_i32(q, 0_int32)
   endfunction node_id_at

   function bwin_id(w) result(id)
   !< B's window's ID (0: none).
   integer(int32), intent(in) :: w  !< Window.
   integer(int32)             :: id !< ID.

   id = 0_int32
   if (w /= 0_int32) id = bc%windows(w)%id
   endfunction bwin_id

   function bnode_id(n) result(id)
   !< B's node's ID (0: none).
   integer(int32), intent(in) :: n  !< Node.
   integer(int32)             :: id !< ID.

   id = 0_int32
   if (n /= 0_int32) id = bc%dock%nodes(n)%id
   endfunction bnode_id

   subroutine cmp_hovered()
   !< The hovered window, by ID.
   type(c_ptr) :: p !< Dear ImGui's.

   nhover = nhover + 1_int32
   p = transfer(g_raw(OG_HOVERED + 1_int32:OG_HOVERED + 8_int32), c_null_ptr)
   call cmp_i('frame ' // itoa(bc%frame_count) // ': hovered window', window_id(p), bwin_id(bc%hovered_window))
   endsubroutine cmp_hovered

   subroutine cmp_ini()
   !< Dear ImGui's ini text of the windows (`[Window]` sections, with their `DockId`) against B's.
   type(c_ptr)                   :: p      !< Dear ImGui's text.
   character(kind=c_char), pointer :: t(:) !< Its characters.
   character(len=:), allocatable :: dtext  !< Dear ImGui's.
   character(len=:), allocatable :: btext  !< B's.
   integer(int32)                :: k, n   !< Counter, length.

   p = igSaveIniSettingsToMemory(c_null_ptr)
   n = int(strlen(p), int32)
   call c_f_pointer(p, t, [n])
   allocate(character(len=n) :: dtext)
   do k = 1_int32, n
      dtext(k:k) = t(k)
   enddo
   call ui_settings_save(ctx, btext)
   nini = nini + 1_int32
   if (window_sections(dtext) /= window_sections(btext)) then
      call fail('the ini texts'' [Window] sections differ')
      write(output_unit, '(A)') 'Dear ImGui:', window_sections(dtext), 'B:', window_sections(btext)
   endif
   endsubroutine cmp_ini

   function window_sections(text) result(s)
   !< The `[Window]` sections of an ini text, without Dear ImGui's session dates (`LastUsed=`).
   character(len=*), intent(in)  :: text !< Ini text.
   character(len=:), allocatable :: s    !< Those sections.
   integer(int32)                :: p, q !< Line.
   logical                       :: on   !< In a window section.

   s = ''
   on = .false.
   p = 1_int32
   do while (p <= len(text, kind=int32))
      q = index(text(p:), new_line('a'), kind=int32)
      if (q == 0_int32) then
         q = len(text, kind=int32) + 1_int32
      else
         q = p + q - 1_int32
      endif
      if (q > p) then
         if (text(p:p) == '[') on = index(text(p:q - 1_int32), '[Window][') == 1
      endif
      if (on .and. q > p) then ! Dear ImGui's session date (`LastUsed`, not B's: P18) dropped
         if (index(text(p:q - 1_int32), 'LastUsed=') /= 1) s = s // text(p:q - 1_int32) // new_line('a')
      elseif (on) then
         s = s // new_line('a')
      endif
      p = q + 1_int32
   enddo
   endfunction window_sections

   ! the saved layout

   subroutine round_trip()
   !< B's settings saved as FIGURE's INI, read into a fresh context running the session's last UI for six frames (with
   !< `RT_CLICK`, the window under the mouse clicked, focused as in the session): its tree and its frame equal the
   !< session's; then read back into the session's context (cleared first), six frames: its tree equals the fresh one's.
   integer(int32) :: f, st !< Frame, status.

   call ui_settings_save_string(ctx, ini_text)
   write(output_unit, '(A)') 'figure_test_ui_dock: the saved layout (FIGURE''s INI):'
   write(output_unit, '(A)') ini_text
   call setup(ctx2)
   call ui_dock_enable(ctx2, .true.)
   call ui_settings_load_string(ctx2, ini_text, st)
   if (st /= 0_int32) call fail('the saved layout is not read: ' // itoa(st))
   bc => ctx2
   dear_on = .false.
   call io_add_mouse_pos(ctx2%io, ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))
   do f = 1_int32, 6_int32
      if (f > 1_int32) then
         call ui_end_frame(ctx2)
         call ui_render(ctx2, bframe2, owners)
      endif
      if (RT_CLICK .and. f == 3_int32) call io_add_mouse_button(ctx2%io, 0_int32, .true.) ! the session's focus: the window
      if (RT_CLICK .and. f == 4_int32) call io_add_mouse_button(ctx2%io, 0_int32, .false.) ! under the mouse, clicked
      call ui_new_frame(ctx2, 1.0_c_float / 60.0_c_float, .false.)
      call script(NF)
   enddo
   call ui_end_frame(ctx2)
   call ui_render(ctx2, bframe2, owners)
   call rt_node(ui_dock_find_node(ctx%dock, ui_hash_str('main', 0_int32)), &
                ui_dock_find_node(ctx2%dock, ui_hash_str('main', 0_int32)))
   rt_frame_ok = same_frame(bframe_last, bframe2)
   bc => ctx
   ! the same text read back into the session's context, its windows existing and docked (the hub's apply_layout)
   call ui_settings_clear(ctx)
   call ui_settings_load_string(ctx, ini_text, st)
   if (st /= 0_int32) call fail('the saved layout is not read back: ' // itoa(st))
   do f = 1_int32, 6_int32
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
      endif
      call ui_new_frame(ctx, 1.0_c_float / 60.0_c_float, .false.)
      call script(NF)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   call rt_node(ui_dock_find_node(ctx%dock, ui_hash_str('main', 0_int32)), &
                ui_dock_find_node(ctx2%dock, ui_hash_str('main', 0_int32)))
   dear_on = .true.
   endsubroutine round_trip

   recursive subroutine rt_node(a, b)
   !< The session's node against the fresh context's, then their children.
   integer(int32), intent(in) :: a !< Session's node.
   integer(int32), intent(in) :: b !< Fresh context's node.
   integer(int32)             :: k !< Counter.

   if (a == 0_int32 .or. b == 0_int32) then
      if (a /= b) nrt_bad = nrt_bad + 1_int32
      return
   endif
   nrt_nodes = nrt_nodes + 1_int32
   associate(x => ctx%dock%nodes(a), y => ctx2%dock%nodes(b))
   if (x%id /= y%id .or. x%split_axis /= y%split_axis .or. x%merged_flags /= y%merged_flags .or. &
       any(x%pos /= y%pos) .or. any(x%size /= y%size) .or. any(x%size_ref /= y%size_ref) .or. &
       (x%is_visible .neqv. y%is_visible) .or. x%n_windows /= y%n_windows .or. x%selected_tab_id /= y%selected_tab_id) then
      nrt_bad = nrt_bad + 1_int32
      write(output_unit, '(A,Z8.8,A,4ES15.8,A,4ES15.8)') 'figure_test_ui_dock: round trip: node ', x%id, ' session ', &
         x%pos, x%size, ' fresh ', y%pos, y%size
   endif
   do k = 1_int32, min(x%n_windows, y%n_windows)
      if (ctx%windows(x%windows(k))%id /= ctx2%windows(y%windows(k))%id) nrt_bad = nrt_bad + 1_int32
   enddo
   call rt_node(x%child(1), y%child(1))
   call rt_node(x%child(2), y%child(2))
   endassociate
   endsubroutine rt_node

   function same_frame(a, b) result(same)
   !< Two of B's frames equal to the bit: lists, commands, indices, vertices (positions, texture coordinates, colours).
   type(render_frame), intent(in) :: a, b !< Frames.
   logical                        :: same !< Equal.
   integer(int32)                 :: l, c, j !< List, command, counter.

   same = a%nlists == b%nlists
   if (.not. same) then
      write(output_unit, '(A,2(1X,I0))') 'figure_test_ui_dock: round trip: lists', a%nlists, b%nlists
      return
   endif
   do l = 1_int32, a%nlists
      associate(x => a%lists(l), y => b%lists(l))
      if (x%ncmd /= y%ncmd .or. size(x%vtx) /= size(y%vtx) .or. size(x%idx) /= size(y%idx)) then
         same = .false.
         write(output_unit, '(A,I0,6(1X,I0))') 'figure_test_ui_dock: round trip: list ', l, x%ncmd, y%ncmd, &
            size(x%vtx), size(y%vtx), size(x%idx), size(y%idx)
         cycle
      endif
      do c = 1_int32, x%ncmd
         if (any(x%clip(:, c) /= y%clip(:, c)) .or. x%count(c) /= y%count(c) .or. x%idx_offset(c) /= y%idx_offset(c) &
             .or. x%vtx_offset(c) /= y%vtx_offset(c)) same = .false.
      enddo
      if (any(x%idx /= y%idx)) same = .false.
      do j = 1_int32, size(x%vtx, kind=int32)
         nrt_vtx = nrt_vtx + 1_int64
         if (x%vtx(j)%x /= y%vtx(j)%x .or. x%vtx(j)%y /= y%vtx(j)%y .or. x%vtx(j)%u /= y%vtx(j)%u .or. &
             x%vtx(j)%v /= y%vtx(j)%v .or. x%vtx(j)%col /= y%vtx(j)%col) then
            if (same) write(output_unit, '(A,I0,A,I0,6ES15.7,2(1X,I0))') 'figure_test_ui_dock: round trip: list ', l, &
               ' vertex ', j, x%vtx(j)%x, x%vtx(j)%y, x%vtx(j)%u, y%vtx(j)%x, y%vtx(j)%y, y%vtx(j)%u, x%vtx(j)%col, y%vtx(j)%col
            same = .false.
         endif
      enddo
      endassociate
   enddo
   endfunction same_frame

   ! checks

   subroutine cmp_i(label, a, b)
   !< Two integers equal.
   character(len=*), intent(in) :: label !< What.
   integer(int32),   intent(in) :: a     !< Dear ImGui's.
   integer(int32),   intent(in) :: b     !< B's.

   if (a /= b) call fail(label // ' (Dear, B) ' // itoa(a) // ' ' // itoa(b))
   endsubroutine cmp_i

   subroutine cmp_f(label, a, b)
   !< Two pairs of floats equal to the bit.
   character(len=*), intent(in) :: label !< What.
   real(c_float),    intent(in) :: a(2)  !< Dear ImGui's.
   real(c_float),    intent(in) :: b(2)  !< B's.

   if (any(a /= b)) call fail(label // ' (Dear, B) ' // ftoa(a(1)) // ' ' // ftoa(a(2)) // ' / ' // ftoa(b(1)) // ' ' // &
                              ftoa(b(2)))
   endsubroutine cmp_f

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
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_dock: FAIL ', msg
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
endmodule figure_test_ui_dock_state

program figure_test_ui_dock
!< figure_test_ui_dock, docking as K2's tiling tree: B against Dear ImGui, and the saved layout's round trip.
!<
!< szaghi/figure#15 P24: see figure_test_ui_dock_state.
use figure_test_ui_dock_state, only : run

implicit none

call run()
endprogram figure_test_ui_dock
