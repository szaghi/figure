!< figure_test_ui_widgets_state, figure_test_ui_widgets's state and checks (its frame hook is a module procedure).
module figure_test_ui_widgets_state
!< figure_test_ui_widgets_state, figure_test_ui_widgets's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P19, Implementation B's basic widgets against Dear ImGui's. A headless application runs NF frames;
!< before each frame the same scripted mouse events are queued to Dear ImGui's IO and to B's context, and the same UI
!< is built on both sides in three windows: check boxes (one of flags, mixed), radio buttons (both forms), selectables
!< (toggled, by value, double-click, disabled, sized, overlapped by a button), tree nodes (default, open on the arrow
!< and on a double click, leaf, bullet, framed, spanning the full and the available width, selected, opened once and
!< forced closed by `SetNextItemOpen`, `TreePush`), collapsing headers (plain, open by default, with a close button),
!< a child of tree nodes most of them clipped (scrolled by the wheel), progress bars (a fraction, indeterminate with and
!< without an overlay, an overlay text), images of a user texture (plain, a part, rounded and bordered, a background),
!< an image button, colour buttons (opaque, alpha over a checkerboard, half preview, no background, HSV, no border,
!< mixed), a disabled block (a check box, a button, a colour button not dimmed, a selectable; a nested block not
!< disabled) and an item disabled by `PushItemFlag`. The mouse clicks, double-clicks, holds and drags off the items.
!<
!< Every widget's return value and the program variable it changes are compared on each frame, and after each widget
!< the last item's queries (`IsItemHovered`, `IsItemActive`, `IsItemActivated`, `IsItemDeactivated`,
!< `IsItemDeactivatedAfterEdit`, `IsItemEdited`, `IsItemToggledOpen`, `IsItemClicked`, `IsItemVisible`,
!< `IsItemFocused`, its rect to the bit) and the style's alpha. After each frame's `Render` (the native layer's frame
!< hook) Dear ImGui's draw data are compared with B's frame (`ui_render`), list by list: the commands (clip rectangle,
!< texture, offsets, count), the indices, every vertex's position and colour to the bit and its texture coordinates
!< mapped to texels through each atlas's rectangles to 1e-3 texel (to the bit on the user texture's commands). Then the
!< two frames are drawn by figure_render_cpu (the user texture's pixels on both) and compared pixel by pixel: no
!< pixel's channel may differ by more than 2.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_int, c_int16_t, &
                                        c_int32_t, c_int64_t, c_int8_t, c_loc, c_long_long, c_null_char, c_null_funptr, &
                                        c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real64
use figure, only : app_object, texture_object
use figure_texture, only : texture_ref
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : im_vec2, im_vec4, im_texture_ref, igBegin, igEnd, igBeginChild_Str, igEndChild, igButton,     &
                          igCalcTextSize, igGetDrawListSharedData, igGetFont, igGetFontSize, igGetIO_Nil,                &
                          igGetStyleColorVec4, igGetStyle, igSameLine, igSetNextWindowPos, igSetNextWindowSize,          &
                          igTextUnformatted, igCheckbox, igCheckboxFlags_IntPtr, igRadioButton_Bool,                     &
                          igRadioButton_IntPtr, igSelectable_Bool, igSelectable_BoolPtr, igTreeNode_Str,                 &
                          igTreeNodeEx_Str, igTreePush_Str, igTreePop, igSetNextItemOpen, igCollapsingHeader_TreeNodeFlags, &
                          igCollapsingHeader_BoolPtr, igProgressBar, igImage, igImageButton, igColorButton,              &
                          igBeginDisabled, igEndDisabled, igPushItemFlag, igPopItemFlag, igIsItemHovered, igIsItemActive, &
                          igIsItemActivated, igIsItemDeactivated, igIsItemDeactivatedAfterEdit, igIsItemEdited,         &
                          igIsItemToggledOpen, igIsItemClicked, igIsItemVisible, igIsItemFocused, igGetItemRectMin,      &
                          igGetItemRectMax, igIsMouseDoubleClicked_Nil, igGetID_Str, igTreeNodeGetOpen, igImageWithBg,      &
                          igPushStyleVar_Float, igPopStyleVar, igGetTreeNodeToLabelSpacing
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiCond_Once, ImGuiCond_Always, ImGuiWindowFlags_NoDocking,   &
                                ImGuiChildFlags_Borders, ImGuiCol_COUNT, ImGuiItemFlags_Disabled,                         &
                                ImGuiSelectableFlags_AllowDoubleClick, ImGuiSelectableFlags_Disabled,                     &
                                ImGuiSelectableFlags_AllowOverlap, ImGuiSelectableFlags_SpanAllColumns,                   &
                                ImGuiSelectableFlags_Highlight, ImGuiTreeNodeFlags_OpenOnArrow,                           &
                                ImGuiTreeNodeFlags_OpenOnDoubleClick, ImGuiTreeNodeFlags_Leaf, ImGuiTreeNodeFlags_Bullet, &
                                ImGuiTreeNodeFlags_NoTreePushOnOpen, ImGuiTreeNodeFlags_SpanFullWidth,                    &
                                ImGuiTreeNodeFlags_SpanAvailWidth, ImGuiTreeNodeFlags_DefaultOpen,                        &
                                ImGuiTreeNodeFlags_Selected, ImGuiTreeNodeFlags_Framed, ImGuiTreeNodeFlags_FramePadding,  &
                                ImGuiTreeNodeFlags_SpanLabelWidth, ImGuiColorEditFlags_NoTooltip,                         &
                                ImGuiColorEditFlags_NoDragDrop, ImGuiColorEditFlags_AlphaPreviewHalf,                     &
                                ImGuiColorEditFlags_AlphaNoBg, ImGuiColorEditFlags_InputHSV, ImGuiColorEditFlags_NoBorder, &
                                ImGuiColorEditFlags_AlphaOpaque, ImGuiColorEditFlags_NoAlpha, ImGuiItemFlags_MixedValue,       &
                                ImGuiStyleVar_FrameBorderSize, ImGuiStyleVar_FrameRounding, ImGuiStyleVar_ImageRounding,  &
                                ImGuiStyleVar_ImageBorderSize
use figure_render, only : render_frame, render_texture
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line
use figure_ui_render, only : ui_render, ui_set_font, ui_texture_of
use figure_ui_style, only : style_default_theme
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_widgets_basic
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
integer(int32), parameter :: NF = 126_int32          !< Frames.
integer(int32), parameter :: MAXREC = 96_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: NQ = 10_int32           !< Item queries compared.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters the UI uses, loaded before the frames.
character(len=*), parameter :: QNAME(NQ) = [character(len=20) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'deactivated-edit', 'edited', 'toggled-open', 'clicked', 'visible', &
                                            'focused'] !< The queries' names.

type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
type(texture_object)       :: tex               !< The user texture.
type(im_texture_ref)       :: tref              !< Its reference (Dear ImGui's).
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
integer(int64)             :: nuserv = 0_int64  !< Vertices of the user texture (coordinates to the bit).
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
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were compared.
integer(int64)             :: nopen = 0_int64   !< Stored open states compared.
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true (both agreeing).
integer(int32)             :: npressed = 0_int32 !< Widgets returning true (both agreeing).
integer(int32)             :: ntoggled = 0_int32 !< Tree nodes and headers toggled.
integer(int32)             :: ndouble = 0_int32 !< Frames with a double click (both agreeing).
! the program's variables (Dear ImGui's: `_g`, B's: `_b`)
logical(c_bool), target    :: chk_g(4) = [.false._c_bool, .true._c_bool, .false._c_bool, .true._c_bool] !< Check boxes.
logical                    :: chk_b(4) = [.false., .true., .false., .true.] !< Check boxes.
integer(c_int),  target    :: flg_g = 1_c_int   !< Check box flags.
integer(int32)             :: flg_b = 1_int32   !< Check box flags.
integer(c_int),  target    :: rv_g = 1_c_int    !< Radio value.
integer(int32)             :: rv_b = 1_int32    !< Radio value.
logical                    :: rbool = .false.   !< The bool radio's state (shared: changed when both agree).
logical(c_bool), target    :: sel_g(4) = .false._c_bool !< Selectables toggled.
logical                    :: sel_b(4) = .false. !< Selectables toggled.
logical                    :: sel2 = .false.    !< The selectable by value (shared).
logical(c_bool), target    :: vis_g = .true._c_bool !< The closable header.
logical                    :: vis_b = .true.    !< The closable header.
character(kind=c_char), target :: cbuf(64)     !< A C string.
integer(int32)             :: nkept = 0_int32   !< Style variables pushed (B).
integer(int32)             :: kept_k(8)         !< Which.
real(c_float)              :: kept_v(8)         !< Their values before.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_widgets: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call setup()
   call make_texture()
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => b_texture_of
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_test_ui_widgets: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT), rd_bool(io_raw, OI_WANT_TEXT))
      frame_now = f
      call script(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => b_texture_of
   armed = .true.
   if (.not. app%next_frame()) error stop 'figure_test_ui_widgets: next_frame returned false headless'
   armed = .false.
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   call tex%destroy()
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_widgets: frames compared ', nframes, &
      ', lists ', nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, ', user texture ', nuserv, &
      '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_widgets: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_widgets: items queried ', nitems, ', pressed ', &
      npressed, ', toggled open ', ntoggled, ', double clicks ', ndouble, ', open states ', nopen
   do s = 1_int32, NQ
      write(output_unit, '(3A,I0)') 'figure_test_ui_widgets: query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   write(output_unit, '(A,4L2,A,I0,A,I0,A,4L2,A,L2,A,L2)') 'figure_test_ui_widgets: final check boxes', chk_b, ', flags ', &
      flg_b, ', radio ', rv_b, ', selectables', sel_b, ', by value', sel2, ', header visible', vis_b
   ok = nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. nopen > 0_int64 .and. npix_bad == 0_int64 .and. &
        nglyphv > 0_int64 .and. &
        nuserv > 0_int64 .and. npressed == 14_int32 .and. ntoggled == 9_int32 .and. ndouble >= 2_int32 .and. &
        all(qtrue > 0_int32) .and. .not. vis_b .and. all(chk_b .eqv. [.true., .false., .false., .true.]) .and. &
        flg_b == 0_int32 .and. rv_b == 2_int32 .and. all(sel_b .eqv. [.true., .false., .false., .false.]) .and. sel2
   write(output_unit, '(A,I0)') 'figure_test_ui_widgets: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine make_texture()
   !< The user texture: 4 x 3 pixels of distinct colours, nearest sampling.
   integer(int8)  :: px(4, 4, 3) !< Pixels.
   integer(int32) :: i, j        !< Counters.

   do j = 1_int32, 3_int32
      do i = 1_int32, 4_int32
         px(1, i, j) = int(iand(40_int32 * i + 30_int32, 255_int32) - merge(256_int32, 0_int32, &
                           iand(40_int32 * i + 30_int32, 255_int32) > 127_int32), int8)
         px(2, i, j) = int(60_int32 * j - merge(256_int32, 0_int32, 60_int32 * j > 127_int32), int8)
         px(3, i, j) = int(100_int32 - 20_int32 * i, int8)
         px(4, i, j) = -1_int8
      enddo
   enddo
   call tex%init(4_int32, 3_int32, .false.)
   call tex%update(px)
   tref = texture_ref(tex)
   endsubroutine make_texture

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
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_widgets: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_widgets: font size ', ctx%font_size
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
   !< The two frames' lists: count, commands, indices, vertices (the user texture's coordinates to the bit).
   integer(int32)       :: l, c, j, p, q, k !< List, command, counters, pairs.
   real(c_float)        :: dt(2), bt(2), e  !< Texels, difference.
   character(len=64)    :: who              !< The list's window.
   logical, allocatable :: user(:)          !< Vertices of a user texture's command.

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
      allocate(user(size(a%vtx)))
      user = .false.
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
            if (a%tex_id(c) /= tref%TexID .or. b%tex_id(c) /= tref%TexID .or. c_associated(b%tex_data(c))) &
               call fail(trim(who) // ': the user texture of command ' // itoa(c))
            do k = a%idx_offset(c) + 1_int32, a%idx_offset(c) + a%count(c)
               j = a%vtx_offset(c) + iand(int(a%idx(k), int32), 65535_int32) + 1_int32
               if (j >= 1_int32 .and. j <= size(user, kind=int32)) user(j) = .true.
            enddo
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
         if (user(j)) then
            nuserv = nuserv + 1_int64
            if (a%vtx(j)%u /= b%vtx(j)%u .or. a%vtx(j)%v /= b%vtx(j)%v) then
               call fail(trim(who) // ': vertex ' // itoa(j) // ': the user texture''s coordinates differ')
               exit
            endif
            cycle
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
      deallocate(user)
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
   call get_environment_variable('FIGURE_TEST_UI_WIDGETS_DUMP', dir, dl)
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

   function wnd(name) result(w)
   !< B's window of a name.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   if (w == 0_int32) error stop 'figure_test_ui_widgets: a window of the script is missing'
   endfunction wnd

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: m(2) !< Mouse.

   m = ctx%io%mouse_pos
   select case (f)
   case (4)
      call aim('Check A')
   case (8)
      call aim('Check B##b')
   case (12)
      call aim('Flags 1|2')
   case (18)
      call aim('Radio 2')
   case (22)
      call aim('Bool radio')
   case (26)
      call aim('Sel 1')
   case (30)
      call aim('Sel 2')
   case (34)
      call aim('Sel dbl')
   case (40)
      call aim('Sel disabled')
   case (44)
      call aim('On row')
   case (48)
      call aim('Row##ov', 0.85_c_float)
   case (52)
      call aim('Tree A')
   case (56)
      call aim('Tree B', 0.7_c_float)
   case (60)
      call aim('Tree B', dx=4.0_c_float)
   case (64)
      call aim('Bullet node')
   case (68)
      call aim('Tree B', 0.7_c_float)
   case (74)
      call aim('Framed')
   case (78)
      call aim('Header')
   case (82)
      call aim('Header open')
   case (86)
      call aim('#HCLOSE')
   case (90)
      call aim('imgbtn')
   case (94)
      call aim('col alpha')
   case (98)
      call aim('Dis check')
   case (102)
      call aim('Flag sel')
   case (106)
      call aim('Span full', 0.9_c_float)
   case (110)
      call aim('Check A')
   case (112) ! held, dragged off the item, released outside: no press
      call e_pos(m(1), m(2) + 80.0_c_float)
   case (115)
      call aim('nodes')
   case (116, 117)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (119)
      call aim('Node 8')
   case (123)
      call e_pos(5.0_c_float, 595.0_c_float)
   endselect
   ! the clicks: a press on the frame after the aim, a release the frame after (a second click for double clicks)
   select case (f)
   case (5, 9, 13, 15, 19, 23, 27, 31, 35, 37, 41, 45, 49, 53, 57, 61, 65, 69, 71, 75, 79, 83, 87, 91, 95, 99, 103, 107, &
         111, 120)
      call e_btn(.true.)
   case (6, 10, 14, 16, 20, 24, 28, 32, 36, 38, 42, 46, 50, 54, 58, 62, 66, 70, 72, 76, 80, 84, 88, 92, 96, 100, 104, &
         108, 113, 121)
      call e_btn(.false.)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.
   logical(c_bool)            :: vg !< Dear ImGui's Begin result.
   logical                    :: vb !< B's Begin result.
   integer(int32)             :: i  !< Counter.
   real(c_float)              :: r(4) !< A rect.

   if (logical(igIsMouseDoubleClicked_Nil(0_c_int)) .neqv. ui_is_mouse_double_clicked(ctx, 0_int32)) then
      call fail('frame ' // itoa(f) // ': IsMouseDoubleClicked differs')
   elseif (ui_is_mouse_double_clicked(ctx, 0_int32)) then
      ndouble = ndouble + 1_int32
   endif
   ! Widgets: check boxes, radio buttons, selectables, trees
   if (igGetTreeNodeToLabelSpacing() /= ui_get_tree_node_to_label_spacing(ctx)) &
      call fail('frame ' // itoa(f) // ': GetTreeNodeToLabelSpacing differs')
   call both_window('Widgets', 10.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vg, vb)
   if (vb) then
      call both_checkbox('Check A', 1_int32)
      call both_same_line()
      call both_checkbox('Check B##b', 2_int32)
      call both_flags('Flags 1|2')
      call both_radio_int('Radio 1', 1_int32)
      call both_same_line()
      call both_radio_int('Radio 2', 2_int32)
      call both_same_line()
      call both_push_style(1_int32, 1.0_c_float) ! a frame border: the radio's circles
      call both_push_style(2_int32, 3.0_c_float)
      call both_radio_int('Radio 3', 3_int32)
      call both_pop_style(2_int32)
      call both_radio_bool('Bool radio')
      call both_sel_toggle('Sel 1', 1_int32)
      if (both_sel('Sel 2', sel2, 0_int32)) sel2 = .not. sel2
      if (both_sel('Sel dbl', .false., ImGuiSelectableFlags_AllowDoubleClick)) continue
      if (both_sel('Sel disabled', .true., ImGuiSelectableFlags_Disabled)) call fail('a disabled selectable pressed')
      if (both_sel('Sized##s', .true., 0_int32, 120.0_c_float, 0.0_c_float)) continue
      call both_same_line()
      if (both_sel('Tall##h', .false., ImGuiSelectableFlags_Highlight, 0.0_c_float, 26.0_c_float)) continue
      if (both_sel('Row##ov', .false., ImGuiSelectableFlags_AllowOverlap)) continue
      call both_same_line(40.0_c_float)
      call both_button('On row')
      if (f >= 100_int32) call both_next_open(.false., ImGuiCond_Always)
      if (both_tree('Tree A')) then
         call both_text('Inside A')
         if (both_tree_ex('Tree B', ior(ImGuiTreeNodeFlags_OpenOnArrow, ImGuiTreeNodeFlags_OpenOnDoubleClick))) then
            if (both_tree_ex('Leaf', ior(ImGuiTreeNodeFlags_Leaf, ImGuiTreeNodeFlags_NoTreePushOnOpen))) continue
            if (both_tree_ex('Bullet node', ImGuiTreeNodeFlags_Bullet)) then
               call both_text('Under the bullet')
               call both_tree_pop()
            endif
            call both_tree_pop()
         endif
         call both_tree_pop()
      endif
      if (both_tree_ex('Span full', ior(ior(ImGuiTreeNodeFlags_SpanFullWidth, ImGuiTreeNodeFlags_DefaultOpen), &
                                        ImGuiTreeNodeFlags_Selected))) then
         call both_text('Under span')
         call both_tree_pop()
      endif
      call both_next_open(.true., ImGuiCond_Once)
      if (both_tree_ex('Once', 0_int32)) then
         call both_text('Opened once')
         call both_tree_pop()
      endif
      if (both_tree_ex('Framed', ImGuiTreeNodeFlags_Framed)) then
         call both_text('In the frame')
         call both_tree_pop()
      endif
      if (both_tree_ex('Span avail', ior(ImGuiTreeNodeFlags_SpanAvailWidth, ImGuiTreeNodeFlags_OpenOnArrow))) &
         call both_tree_pop()
      if (both_tree_ex('Label width##lw', ior(ImGuiTreeNodeFlags_SpanLabelWidth, ImGuiTreeNodeFlags_FramePadding))) &
         call both_tree_pop()
      call both_tree_push('pushed')
      call both_sel_toggle('Pushed sel', 2_int32)
      call both_tree_pop()
   endif
   call both_end()
   ! Lists: headers, a child of tree nodes (most of them clipped)
   call both_window('Lists', 400.0_c_float, 10.0_c_float, 390.0_c_float, 300.0_c_float, vg, vb)
   if (vb) then
      if (both_header('Header', 0_int32)) call both_text('Header body')
      if (both_header('Header open', ImGuiTreeNodeFlags_DefaultOpen)) call both_checkbox('In header', 3_int32)
      if (both_header_close('Closable header', 0_int32)) call both_text('Closable body')
      if (vis_b) then
         r = ctx%last_item_rect
         r(1) = max(r(1), r(3) - ctx%style%frame_padding(1) - ctx%font_size)
         r(2) = r(2) + ctx%style%frame_padding(2)
         r(3) = r(1) + ctx%font_size
         r(4) = r(2) + ctx%font_size
         call record('#HCLOSE', r)
      endif
      vg = igBeginChild_Str('nodes' // c_null_char, im_vec2(0.0_c_float, 110.0_c_float), int(ImGuiChildFlags_Borders, c_int), &
                            0_c_int)
      vb = ui_begin_child(ctx, 'nodes', 0.0_c_float, 110.0_c_float, ImGuiChildFlags_Borders)
      call check_l('nodes BeginChild', logical(vg), vb)
      call record('nodes', ui_window_rect(ctx%windows(ctx%current_window)))
      if (vb) then
         do i = 1_int32, 14_int32
            call both_next_open(mod(i, 3_int32) == 0_int32, ImGuiCond_Once)
            if (both_tree_ex('Node ' // itoa(i), 0_int32)) then
               call both_text('Leaf ' // itoa(i))
               call both_tree_pop()
            endif
         enddo
      endif
      call igEndChild()
      call ui_end_child(ctx)
      call both_text('After the child')
   endif
   call both_end()
   ! Media: progress bars, images, colour buttons, disabled items
   call both_window('Media', 400.0_c_float, 320.0_c_float, 390.0_c_float, 270.0_c_float, vg, vb)
   if (vb) then
      call both_progress(0.35_c_float, 200.0_c_float, 0.0_c_float)
      call both_progress(-0.07_c_float * real(f, c_float), 200.0_c_float, 0.0_c_float, 'Busy')
      call both_progress(-0.05_c_float * real(f, c_float), 200.0_c_float, 0.0_c_float)
      call both_push_style(1_int32, 1.0_c_float)
      call both_push_style(2_int32, 4.0_c_float)
      call both_progress(0.8_c_float, -1.0_c_float, 0.0_c_float, 'Custom overlay')
      call both_pop_style(2_int32)
      call both_image('img1', 32.0_c_float, 24.0_c_float, [0.0_c_float, 0.0_c_float], [1.0_c_float, 1.0_c_float])
      call both_same_line()
      call both_image('img2', 32.0_c_float, 24.0_c_float, [0.25_c_float, 0.0_c_float], [0.75_c_float, 1.0_c_float], &
                      [0.2_c_float, 0.2_c_float, 0.2_c_float, 1.0_c_float])
      call both_same_line()
      call both_push_style(3_int32, 4.0_c_float)
      call both_push_style(4_int32, 2.0_c_float)
      call both_image('img3', 30.0_c_float, 22.0_c_float, [0.0_c_float, 0.0_c_float], [1.0_c_float, 1.0_c_float])
      call both_pop_style(2_int32)
      call both_same_line()
      call both_image_button('imgbtn', 24.0_c_float, 18.0_c_float, [0.1_c_float, 0.3_c_float, 0.5_c_float, 1.0_c_float])
      call both_color('col opaque', [0.8_c_float, 0.2_c_float, 0.1_c_float, 1.0_c_float], 0_int32)
      call both_same_line()
      call both_color('col alpha', [0.2_c_float, 0.6_c_float, 0.9_c_float, 0.5_c_float], 0_int32)
      call both_same_line()
      call both_color('col half', [0.9_c_float, 0.9_c_float, 0.2_c_float, 0.3_c_float], ImGuiColorEditFlags_AlphaPreviewHalf, &
                      40.0_c_float, 0.0_c_float)
      call both_same_line()
      call both_color('col halfnobg', [0.3_c_float, 0.9_c_float, 0.2_c_float, 0.3_c_float], &
                      ior(ImGuiColorEditFlags_AlphaPreviewHalf, ImGuiColorEditFlags_AlphaNoBg), 40.0_c_float, 0.0_c_float)
      call both_same_line()
      call both_color('col nobg', [0.7_c_float, 0.3_c_float, 0.9_c_float, 0.4_c_float], ImGuiColorEditFlags_AlphaNoBg)
      call both_same_line()
      call both_color('col hsv', [0.6_c_float, 0.7_c_float, 0.8_c_float, 1.0_c_float], ImGuiColorEditFlags_InputHSV)
      call both_same_line()
      call both_color('col noborder', [0.1_c_float, 0.8_c_float, 0.4_c_float, 1.0_c_float], ImGuiColorEditFlags_NoBorder, &
                      30.0_c_float, 14.0_c_float)
      call both_same_line()
      call both_color('col noalpha', [0.9_c_float, 0.5_c_float, 0.1_c_float, 0.5_c_float], &
                      ior(ImGuiColorEditFlags_NoAlpha, ImGuiColorEditFlags_AlphaPreviewHalf))
      call both_same_line()
      call both_color('col opq', [0.5_c_float, 0.5_c_float, 0.9_c_float, 0.2_c_float], ImGuiColorEditFlags_AlphaOpaque)
      call both_push_style(1_int32, 1.0_c_float)
      call both_push_style(2_int32, 5.0_c_float)
      call both_color('col border', [0.2_c_float, 0.2_c_float, 0.9_c_float, 0.6_c_float], 0_int32, 36.0_c_float, &
                      0.0_c_float)
      call both_same_line()
      call both_color('col halfr', [0.9_c_float, 0.2_c_float, 0.6_c_float, 0.6_c_float], &
                      ImGuiColorEditFlags_AlphaPreviewHalf, 44.0_c_float, 0.0_c_float)
      call both_pop_style(2_int32)
      call both_same_line()
      call both_push_flag(int(ImGuiItemFlags_MixedValue, int32), .true.)
      call both_color('col mixed', [0.5_c_float, 0.5_c_float, 0.5_c_float, 1.0_c_float], 0_int32, 30.0_c_float, &
                      0.0_c_float)
      call both_pop_flag()
      call both_begin_disabled(.true.)
      call both_checkbox('Dis check', 4_int32)
      call both_same_line()
      call both_button('Dis button')
      call both_same_line()
      call both_color('Dis col', [0.9_c_float, 0.4_c_float, 0.1_c_float, 0.5_c_float], 0_int32)
      call both_same_line()
      if (both_sel('Dis sel', .false., 0_int32, 60.0_c_float, 0.0_c_float)) call fail('a selectable in a disabled block pressed')
      call both_begin_disabled(.false.)
      call both_button('Nested')
      call both_end_disabled()
      call both_end_disabled()
      call both_same_line()
      call both_push_flag(int(ImGuiItemFlags_Disabled, int32), .true.)
      if (both_sel('Flag sel', .false., 0_int32, 80.0_c_float, 0.0_c_float)) call fail('a selectable disabled by its flag pressed')
      call both_pop_flag()
      call both_begin_disabled(.false.)
      call both_text('Not disabled')
      call both_end_disabled()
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

   subroutine both_checkbox(label, k)
   !< `Checkbox` of the program's check box `k`.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: k     !< Check box.

   call pressed(label, logical(igCheckbox(label // c_null_char, c_loc(chk_g(k)))), ui_checkbox(ctx, label, chk_b(k)))
   call check_l('frame ' // itoa(frame_now) // ' ' // label // ' value', logical(chk_g(k)), chk_b(k))
   call status(label)
   endsubroutine both_checkbox

   subroutine both_flags(label)
   !< `CheckboxFlags` of bits 1|2 of the program's flags.
   character(len=*), intent(in) :: label !< Label.

   call pressed(label, logical(igCheckboxFlags_IntPtr(label // c_null_char, c_loc(flg_g), 3_c_int)), &
                ui_checkbox_flags(ctx, label, flg_b, 3_int32))
   if (int(flg_g, int32) /= flg_b) call fail('frame ' // itoa(frame_now) // ' ' // label // ': the flags differ')
   call status(label)
   endsubroutine both_flags

   subroutine both_radio_int(label, v)
   !< `RadioButton(label, &v, v_button)` of the program's radio value.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: v     !< This button's value.

   call pressed(label, logical(igRadioButton_IntPtr(label // c_null_char, c_loc(rv_g), int(v, c_int))), &
                ui_radio_button(ctx, label, rv_b, v))
   if (int(rv_g, int32) /= rv_b) call fail('frame ' // itoa(frame_now) // ' ' // label // ': the radio value differs')
   call status(label)
   endsubroutine both_radio_int

   subroutine both_radio_bool(label)
   !< `RadioButton(label, active)`, the program toggling its state on a press.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pg, pb !< Results.

   pg = logical(igRadioButton_Bool(label // c_null_char, logical(rbool, c_bool)))
   pb = ui_radio_button(ctx, label, rbool)
   call pressed(label, pg, pb)
   call status(label)
   if (pg .and. pb) rbool = .not. rbool
   endsubroutine both_radio_bool

   subroutine both_sel_toggle(label, k)
   !< `Selectable(label, &p_selected)` of the program's selectable `k`.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: k     !< Selectable.

   call pressed(label, logical(igSelectable_BoolPtr(label // c_null_char, c_loc(sel_g(k)), 0_c_int, &
                                                    im_vec2(0.0_c_float, 0.0_c_float))), &
                ui_selectable_toggle(ctx, label, sel_b(k)))
   call check_l('frame ' // itoa(frame_now) // ' ' // label // ' value', logical(sel_g(k)), sel_b(k))
   call status(label)
   endsubroutine both_sel_toggle

   function both_sel(label, selected, flags, sx, sy) result(res)
   !< `Selectable(label, selected, flags, size)`.
   character(len=*), intent(in)           :: label    !< Label.
   logical,          intent(in)           :: selected !< Selected.
   integer(int32),   intent(in)           :: flags    !< Flags.
   real(c_float),    intent(in), optional :: sx, sy   !< Size.
   logical                                :: res      !< Both pressed.
   real(c_float)                          :: s(2)     !< Size.
   logical                                :: pg, pb   !< Results.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   pg = logical(igSelectable_Bool(label // c_null_char, logical(selected, c_bool), int(flags, c_int), im_vec2(s(1), s(2))))
   pb = ui_selectable(ctx, label, selected, flags, s(1), s(2))
   call pressed(label, pg, pb)
   call status(label)
   res = pg .and. pb
   endfunction both_sel

   function both_tree(label) result(res)
   !< `TreeNode(label)`.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: res   !< Open (both).
   logical                      :: og, ob !< Results.
   integer(int32)               :: idg, idb !< The node's ID.

   call open_id(label, idg, idb)
   og = logical(igTreeNode_Str(label // c_null_char))
   ob = ui_tree_node(ctx, label)
   if (og .neqv. ob) call fail('frame ' // itoa(frame_now) // ' ' // label // ': open differs')
   call status(label)
   call open_state(label, idg, idb, 0_int32)
   res = og .and. ob
   if (og .neqv. ob) error stop 'figure_test_ui_widgets: the tree nodes diverged (unbalanced TreePop would follow)'
   endfunction both_tree

   function both_tree_ex(label, flags) result(res)
   !< `TreeNodeEx(label, flags)`.
   character(len=*), intent(in) :: label  !< Label.
   integer(int32),   intent(in) :: flags  !< Flags.
   logical                      :: res    !< Open (both).
   logical                      :: og, ob !< Results.
   integer(int32)               :: idg, idb !< The node's ID.

   call open_id(label, idg, idb)
   og = logical(igTreeNodeEx_Str(label // c_null_char, int(flags, c_int)))
   ob = ui_tree_node_ex(ctx, label, flags)
   if (og .neqv. ob) call fail('frame ' // itoa(frame_now) // ' ' // label // ': open differs')
   call status(label)
   call open_state(label, idg, idb, flags)
   res = og .and. ob
   if (og .neqv. ob) error stop 'figure_test_ui_widgets: the tree nodes diverged (unbalanced TreePop would follow)'
   endfunction both_tree_ex

   subroutine open_id(label, idg, idb)
   !< A tree node's ID on both sides, before it is submitted (compared).
   character(len=*), intent(in)  :: label !< Label.
   integer(int32),   intent(out) :: idg   !< Dear ImGui's.
   integer(int32),   intent(out) :: idb   !< B's.

   idg = int(igGetID_Str(label // c_null_char), int32)
   idb = ui_get_id(ctx, label)
   if (idg /= idb) call fail('frame ' // itoa(frame_now) // ' ' // label // ': the ID differs')
   endsubroutine open_id

   subroutine open_state(label, idg, idb, flags)
   !< A tree node's open state in its window's storage on both sides (`TreeNodeGetOpen`), compared.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: idg   !< Dear ImGui's ID.
   integer(int32),   intent(in) :: idb   !< B's ID.
   integer(int32),   intent(in) :: flags !< Its flags.
   logical                      :: og, ob !< Stored states.

   og = logical(igTreeNodeGetOpen(int(idg, c_int), int(flags, c_int)))
   ob = ui_tree_node_get_open(ctx, idb, flags)
   nopen = nopen + 1_int64
   if (og .neqv. ob) call fail('frame ' // itoa(frame_now) // ' ' // label // ': the stored open state differs')
   endsubroutine open_state

   subroutine both_tree_pop()
   !< `TreePop` on both sides.

   call igTreePop()
   call ui_tree_pop(ctx)
   endsubroutine both_tree_pop

   subroutine both_tree_push(str_id)
   !< `TreePush(str_id)` on both sides.
   character(len=*), intent(in) :: str_id !< Identifier.

   call igTreePush_Str(str_id // c_null_char)
   call ui_tree_push(ctx, str_id)
   endsubroutine both_tree_push

   subroutine both_next_open(is_open, cond)
   !< `SetNextItemOpen` on both sides.
   logical,        intent(in) :: is_open !< Open.
   integer(c_int), intent(in) :: cond    !< Condition.

   call igSetNextItemOpen(logical(is_open, c_bool), cond)
   call ui_set_next_item_open(ctx, is_open, int(cond, int32))
   endsubroutine both_next_open

   function both_header(label, flags) result(res)
   !< `CollapsingHeader(label, flags)`.
   character(len=*), intent(in) :: label  !< Label.
   integer(int32),   intent(in) :: flags  !< Flags.
   logical                      :: res    !< Open (both).
   logical                      :: og, ob !< Results.
   integer(int32)               :: idg, idb !< The header's ID.

   call open_id(label, idg, idb)
   og = logical(igCollapsingHeader_TreeNodeFlags(label // c_null_char, int(flags, c_int)))
   ob = ui_collapsing_header(ctx, label, flags)
   if (og .neqv. ob) call fail('frame ' // itoa(frame_now) // ' ' // label // ': open differs')
   call status(label)
   call open_state(label, idg, idb, flags)
   res = og .and. ob
   endfunction both_header

   function both_header_close(label, flags) result(res)
   !< `CollapsingHeader(label, &p_visible, flags)`.
   character(len=*), intent(in) :: label  !< Label.
   integer(int32),   intent(in) :: flags  !< Flags.
   logical                      :: res    !< Open (both).
   logical                      :: og, ob !< Results.

   og = logical(igCollapsingHeader_BoolPtr(label // c_null_char, c_loc(vis_g), int(flags, c_int)))
   ob = ui_collapsing_header_close(ctx, label, vis_b, flags)
   if (og .neqv. ob) call fail('frame ' // itoa(frame_now) // ' ' // label // ': open differs')
   call check_l('frame ' // itoa(frame_now) // ' ' // label // ' visible', logical(vis_g), vis_b)
   call status(label)
   res = og .and. ob
   endfunction both_header_close

   subroutine both_progress(fraction, sx, sy, overlay)
   !< `ProgressBar(fraction, size, overlay)`.
   real(c_float),    intent(in)           :: fraction !< Fraction.
   real(c_float),    intent(in)           :: sx, sy   !< Size.
   character(len=*), intent(in), optional :: overlay  !< Overlay.
   integer(int32)                         :: i        !< Counter.

   if (present(overlay)) then
      do i = 1_int32, len(overlay, kind=int32)
         cbuf(i) = overlay(i:i)
      enddo
      cbuf(len(overlay, kind=int32) + 1_int32) = c_null_char
      call igProgressBar(fraction, im_vec2(sx, sy), c_loc(cbuf))
      call ui_progress_bar(ctx, fraction, sx, sy, overlay)
   else
      call igProgressBar(fraction, im_vec2(sx, sy), c_null_ptr)
      call ui_progress_bar(ctx, fraction, sx, sy)
   endif
   call status('progress')
   endsubroutine both_progress

   subroutine both_image(label, sx, sy, uv0, uv1, bg)
   !< `ImageWithBg(tex, size, uv0, uv1, bg)` (`Image` without a background) of the user texture.
   character(len=*), intent(in)           :: label    !< Recorded as.
   real(c_float),    intent(in)           :: sx, sy   !< Size.
   real(c_float),    intent(in)           :: uv0(2)   !< Upper-left texture coordinates.
   real(c_float),    intent(in)           :: uv1(2)   !< Lower-right ones.
   real(c_float),    intent(in), optional :: bg(4)    !< Background.

   if (present(bg)) then
      call igImageWithBg(tref, im_vec2(sx, sy), im_vec2(uv0(1), uv0(2)), im_vec2(uv1(1), uv1(2)), &
                         im_vec4(bg(1), bg(2), bg(3), bg(4)), im_vec4(1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float))
      call ui_image(ctx, c_null_ptr, tref%TexID, sx, sy, uv0, uv1, bg)
   else
      call igImage(tref, im_vec2(sx, sy), im_vec2(uv0(1), uv0(2)), im_vec2(uv1(1), uv1(2)))
      call ui_image(ctx, c_null_ptr, tref%TexID, sx, sy, uv0, uv1)
   endif
   call status(label)
   endsubroutine both_image

   subroutine both_image_button(label, sx, sy, bg)
   !< `ImageButton(label, tex, size, (0,0), (1,1), bg, white)` of the user texture.
   character(len=*), intent(in) :: label  !< Identifier.
   real(c_float),    intent(in) :: sx, sy !< Image's size.
   real(c_float),    intent(in) :: bg(4)  !< Background.

   call pressed(label, logical(igImageButton(label // c_null_char, tref, im_vec2(sx, sy), im_vec2(0.0_c_float, 0.0_c_float), &
                                             im_vec2(1.0_c_float, 1.0_c_float), im_vec4(bg(1), bg(2), bg(3), bg(4)), &
                                             im_vec4(1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float))), &
                ui_image_button(ctx, label, c_null_ptr, tref%TexID, sx, sy, bg_col=bg))
   call status(label)
   endsubroutine both_image_button

   subroutine both_color(label, col, flags, sx, sy)
   !< `ColorButton(label, col, flags | NoTooltip | NoDragDrop, size)`.
   character(len=*), intent(in)           :: label  !< Identifier.
   real(c_float),    intent(in)           :: col(4) !< Colour.
   integer(int32),   intent(in)           :: flags  !< Flags.
   real(c_float),    intent(in), optional :: sx, sy !< Size.
   real(c_float)                          :: s(2)   !< Size.
   integer(int32)                         :: f      !< Flags.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   f = ior(flags, ior(ImGuiColorEditFlags_NoTooltip, ImGuiColorEditFlags_NoDragDrop))
   call pressed(label, logical(igColorButton(label // c_null_char, im_vec4(col(1), col(2), col(3), col(4)), int(f, c_int), &
                                             im_vec2(s(1), s(2)))), ui_color_button(ctx, label, col, f, s(1), s(2)))
   call status(label)
   endsubroutine both_color

   subroutine both_button(label)
   !< `Button(label)`.
   character(len=*), intent(in) :: label !< Label.

   call pressed(label, logical(igButton(label // c_null_char, im_vec2(0.0_c_float, 0.0_c_float))), ui_button(ctx, label))
   call status(label)
   endsubroutine both_button

   subroutine both_text(text)
   !< `TextUnformatted(text)`.
   character(len=*), intent(in) :: text !< Text.

   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text(ctx, text)
   endsubroutine both_text

   subroutine both_same_line(offset)
   !< `SameLine(offset)` on both sides.
   real(c_float), intent(in), optional :: offset !< Offset from the window's left (default 0: after the item).
   real(c_float)                       :: o      !< Offset.

   o = 0.0_c_float
   if (present(offset)) o = offset
   call igSameLine(o, -1.0_c_float)
   call ui_same_line(ctx, o)
   endsubroutine both_same_line

   subroutine both_begin_disabled(disabled)
   !< `BeginDisabled(disabled)` on both sides.
   logical, intent(in) :: disabled !< Disabled.

   call igBeginDisabled(logical(disabled, c_bool))
   call ui_begin_disabled(ctx, disabled)
   call check_alpha('BeginDisabled')
   endsubroutine both_begin_disabled

   subroutine both_end_disabled()
   !< `EndDisabled` on both sides.

   call igEndDisabled()
   call ui_end_disabled(ctx)
   call check_alpha('EndDisabled')
   endsubroutine both_end_disabled

   subroutine both_push_flag(option, enabled)
   !< `PushItemFlag(option, enabled)` on both sides.
   integer(int32), intent(in) :: option  !< Flag.
   logical,        intent(in) :: enabled !< Set.

   call igPushItemFlag(int(option, c_int), logical(enabled, c_bool))
   call ui_push_item_flag(ctx, option, enabled)
   endsubroutine both_push_flag

   subroutine both_pop_flag()
   !< `PopItemFlag` on both sides.

   call igPopItemFlag()
   call ui_pop_item_flag(ctx)
   endsubroutine both_pop_flag

   subroutine both_push_style(k, v)
   !< `PushStyleVar` of a float on both sides (B: the field set, its value kept): 1 FrameBorderSize, 2 FrameRounding,
   !< 3 ImageRounding, 4 ImageBorderSize.
   integer(int32), intent(in) :: k !< Which.
   real(c_float),  intent(in) :: v !< Value.

   nkept = nkept + 1_int32
   kept_k(nkept) = k
   select case (k)
   case (1)
      call igPushStyleVar_Float(ImGuiStyleVar_FrameBorderSize, v)
      kept_v(nkept) = ctx%style%frame_border_size
      ctx%style%frame_border_size = v
   case (2)
      call igPushStyleVar_Float(ImGuiStyleVar_FrameRounding, v)
      kept_v(nkept) = ctx%style%frame_rounding
      ctx%style%frame_rounding = v
   case (3)
      call igPushStyleVar_Float(ImGuiStyleVar_ImageRounding, v)
      kept_v(nkept) = ctx%style%image_rounding
      ctx%style%image_rounding = v
   case default
      call igPushStyleVar_Float(ImGuiStyleVar_ImageBorderSize, v)
      kept_v(nkept) = ctx%style%image_border_size
      ctx%style%image_border_size = v
   endselect
   endsubroutine both_push_style

   subroutine both_pop_style(n)
   !< `PopStyleVar(n)` on both sides.
   integer(int32), intent(in) :: n !< Variables popped.
   integer(int32)             :: i !< Counter.

   call igPopStyleVar(int(n, c_int))
   do i = 1_int32, n
      select case (kept_k(nkept))
      case (1)
         ctx%style%frame_border_size = kept_v(nkept)
      case (2)
         ctx%style%frame_rounding = kept_v(nkept)
      case (3)
         ctx%style%image_rounding = kept_v(nkept)
      case default
         ctx%style%image_border_size = kept_v(nkept)
      endselect
      nkept = nkept - 1_int32
   enddo
   endsubroutine both_pop_style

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
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_widgets: FAIL ', msg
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
endmodule figure_test_ui_widgets_state

program figure_test_ui_widgets
!< figure_test_ui_widgets, the Fortran core's basic widgets against Dear ImGui's: results, item queries, lists, pictures.
!<
!< szaghi/figure#15 P19: see figure_test_ui_widgets_state.
use figure_test_ui_widgets_state, only : run

implicit none

call run()
endprogram figure_test_ui_widgets
