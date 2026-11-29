!< figure_test_ui_popup_state, figure_test_ui_popup's state and checks (its frame hook is a module procedure).
module figure_test_ui_popup_state
!< figure_test_ui_popup_state, figure_test_ui_popup's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P19 (combos, list boxes) and P22's base (popups), Implementation B against Dear ImGui. A headless
!< application runs NF frames; before each frame the same scripted mouse events (moves, left and right clicks, wheel
!< steps) are queued to Dear ImGui's IO and to B's context, and the same UI is built on both sides in two windows:
!< combo boxes as FIGURE builds them (`BeginCombo` + `PushID` + `Selectable` + `SetItemDefaultFocus`) with the flags
!< 0, `NoArrowButton`, `HeightLarge` (a long list scrolled to its current item on opening, then by the wheel),
!< `HeightSmall`, `PopupAlignLeft` (a narrow combo of wide items), `NoPreview`, `WidthFitPreview`, one at the window's
!< bottom (its popup above it); Dear ImGui's `Combo` of an array (through a list clipper, the popup 5 items high) and
!< of a zero-separated string; a popup opened by a button (`OpenPopup`, `BeginPopup`) holding a second one (stacked
!< popups, the second closed by a click in the first); a context popup of an item (`BeginPopupContextItem`), of a
!< window (`BeginPopupContextWindow`, reopened elsewhere by a second right click) and of the void
!< (`BeginPopupContextVoid`); list boxes: Dear ImGui's `ListBox`, FIGURE's (`BeginListBox` + `ImGuiListClipper` of a
!< known height + `IncludeItemByIndex` + `Selectable` + `SetItemDefaultFocus`), a plain one. The mouse opens combos,
!< hovers and picks items, clicks outside to close, clicks another combo while one is open, scrolls the popups and the
!< list boxes.
!<
!< The script's scenario is checked as it ran (the same on both sides by construction): the picks (frame, which, item)
!< and the frames each popup was begun. A right release over a window whose popup was closed by the right press
!< reopens the window's context popup, which takes the focus at its Begin, so the void's context popup asked next in
!< the same frame finds no window hovered and replaces it at the same level (Dear ImGui's ordering, reproduced).
!< The items avoid a lowercase `h`: that glyph lies at the left border of Dear ImGui's atlas texture (no padding
!< column there) and inside B's, so the CPU renderer's bilinear sampling of its left edge differs by up to 4 levels
!< on 8 pixels per glyph, an atlas layout residual unrelated to the popups (the draw lists are identical).
!<
!< Compared on each frame: every widget's result and the item picked, `IsPopupOpen` (named and any), the clippers'
!< ranges, each popup window's position, size, scroll and `Appearing`, the last item's queries and rect after each
!< widget; after each frame's `Render` (the native layer's frame hook) Dear ImGui's draw data against B's frame
!< (`ui_render`), list by list (commands, indices, vertices to the bit, texture coordinates mapped through each
!< atlas's rectangles to 1e-3 texel), then the two pictures drawn by figure_render_cpu, pixel by pixel (no channel may
!< differ by more than 2).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_int, c_int16_t, &
                                        c_int32_t, c_int64_t, c_int8_t, c_loc, c_long_long, c_null_char, c_null_funptr, &
                                        c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real64
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : im_vec2, im_texture_ref, igBegin, igEnd, igButton, igCalcTextSize, igGetDrawListSharedData,    &
                          igGetFont, igGetFontSize, igGetIO_Nil, igGetStyleColorVec4, igGetStyle, igSameLine,            &
                          igSetNextWindowPos, igSetNextWindowSize, igTextUnformatted, igSelectable_Bool, igIsItemHovered, &
                          igIsItemActive, igIsItemActivated, igIsItemDeactivated, igIsItemDeactivatedAfterEdit,         &
                          igIsItemEdited, igIsItemToggledOpen, igIsItemClicked, igIsItemVisible, igIsItemFocused,      &
                          igGetItemRectMin, igGetItemRectMax, igBeginCombo, igEndCombo, igCombo_Str_arr, igCombo_Str,  &
                          igBeginListBox, igEndListBox, igListBox_Str_arr, igOpenPopup_Str, igBeginPopup, igEndPopup,  &
                          igBeginPopupContextItem, igBeginPopupContextWindow, igBeginPopupContextVoid,                 &
                          igIsPopupOpen_Str, igSetItemDefaultFocus, igGetWindowPos, igGetWindowSize, igPushID_Int,     &
                          igPopID, igGetScrollY, igIsWindowAppearing, igSetNextItemWidth, igSetCursorPosY,             &
                          igGetTextLineHeightWithSpacing
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiCol_COUNT,                    &
                                ImGuiComboFlags_NoArrowButton, ImGuiComboFlags_HeightLarge, ImGuiComboFlags_HeightSmall, &
                                ImGuiComboFlags_PopupAlignLeft, ImGuiComboFlags_NoPreview, ImGuiComboFlags_WidthFitPreview, &
                                ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel
use figure_render, only : render_frame, render_texture
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_clipper
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line, ui_get_window_pos, ui_get_window_size, ui_get_scroll_y, ui_set_next_item_width, &
                             ui_set_cursor_pos_y, ui_get_text_line_height_with_spacing
use figure_ui_popup
use figure_ui_render, only : ui_render, ui_set_font, ui_texture_of
use figure_ui_style, only : style_default_theme
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_widgets_combo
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

type, bind(C) :: dear_clipper
   !< `ImGuiListClipper`'s first members.
   integer(c_int) :: display_start !< DisplayStart.
   integer(c_int) :: display_end   !< DisplayEnd.
endtype dear_clipper

interface
   function ImGuiListClipper_ImGuiListClipper() result(res) bind(C, name='ImGuiListClipper_ImGuiListClipper')
   !< `ImGuiListClipper::ImGuiListClipper()`.
   import :: c_ptr
   implicit none
   type(c_ptr) :: res !< Clipper.
   endfunction ImGuiListClipper_ImGuiListClipper

   subroutine ImGuiListClipper_destroy(self) bind(C, name='ImGuiListClipper_destroy')
   !< `ImGuiListClipper::~ImGuiListClipper()`.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< Clipper.
   endsubroutine ImGuiListClipper_destroy

   subroutine ImGuiListClipper_Begin(self, items_count, items_height) bind(C, name='ImGuiListClipper_Begin')
   !< `ImGuiListClipper::Begin`.
   import :: c_float, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self         !< Clipper.
   integer(c_int), value :: items_count  !< Items.
   real(c_float),  value :: items_height !< Height.
   endsubroutine ImGuiListClipper_Begin

   subroutine ImGuiListClipper_IncludeItemByIndex(self, item_index) bind(C, name='ImGuiListClipper_IncludeItemByIndex')
   !< `ImGuiListClipper::IncludeItemByIndex`.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self       !< Clipper.
   integer(c_int), value :: item_index !< Item.
   endsubroutine ImGuiListClipper_IncludeItemByIndex

   function ImGuiListClipper_Step(self) result(res) bind(C, name='ImGuiListClipper_Step')
   !< `ImGuiListClipper::Step`.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: self !< Clipper.
   logical(c_bool)    :: res  !< A range.
   endfunction ImGuiListClipper_Step
endinterface

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 192_int32          !< Frames.
integer(int32), parameter :: MAXREC = 256_int32      !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: NCUR = 13_int32         !< Combos and list boxes.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: NQ = 10_int32           !< Item queries compared.
integer(int32), parameter :: ANY_POPUP = ior(ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel) !< Any popup.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters the UI uses, loaded before the frames.
character(len=*), parameter :: QNAME(NQ) = [character(len=20) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'deactivated-edit', 'edited', 'toggled-open', 'clicked', 'visible', &
                                            'focused'] !< The queries' names.
character(len=*), parameter :: ITEMS_A(6) = [character(len=8) :: 'Alfa', 'Beta', 'Gamma', 'Delta', 'Epsilon', 'Zeta'] !< ..
character(len=*), parameter :: ITEMS_WIDE(5) = [character(len=24) :: 'A quite long entry', 'Small one', &
                                                'Another long one, too', 'Mid size', 'X'] !< Wide items.
character(len=*), parameter :: ZEROS = 'One' // char(0) // 'Two' // char(0) // 'Three' // char(0) // 'Four' // char(0) &
                                       // char(0) !< Items separated by zeros.
character(len=*), parameter :: ITEMS_PLAIN(4) = [character(len=6) :: 'One', 'Two', 'Three', 'Four'] !< Plain list.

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
integer(int32)             :: npopup_cmp = 0_int32 !< Popup windows compared (position, size, scroll).
integer(int32)             :: nappearing = 0_int32 !< Popup windows appearing (both agreeing).
integer(int32)             :: nopen_frames = 0_int32 !< Frames with a popup open (both agreeing).
integer(int32)             :: nclip_steps = 0_int32 !< Clipper steps compared.
integer(int32)             :: npicks(NCUR) = 0_int32 !< Items picked per combo or list box (both agreeing).
integer(int32)             :: npopup_open(5) = 0_int32 !< Frames each popup was begun: menu, sub, item, window, void.
integer(int32)             :: npick_log = 0_int32 !< Picks logged.
integer(int32)             :: pick_log(3, 64) = 0_int32 !< Picks: frame, which, item.
! the program's variables (Dear ImGui's: `_g`, B's: `_b`): the current items, 0-based
integer(c_int),  target    :: cur_g(NCUR) = [1, 0, 29, 7, 0, 2, 3, 0, 9, 1, 3, 12, 0] !< Dear ImGui's.
integer(int32)             :: cur_b(NCUR) = [1, 0, 29, 7, 0, 2, 3, 0, 9, 1, 3, 12, 0] !< B's.
character(len=8)           :: items_long(40)    !< Long list.
character(len=10)          :: items_helper(12)  !< The `Combo` helper's items.
character(len=8)           :: items_rows(20)    !< `ListBox`'s rows.
character(len=8)           :: items_fig(30)     !< FIGURE's list box's items.
character(kind=c_char), target :: hbuf(12, 12)  !< The helper's items as C strings.
character(kind=c_char), target :: rbuf(10, 20)  !< The rows as C strings.
type(c_ptr),            target :: hptr(12)      !< Their pointers.
type(c_ptr),            target :: rptr(20)      !< Their pointers.
character(kind=c_char), target :: cbuf(64)      !< A C string.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_popup: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call setup()
   call make_items()
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => b_texture_of
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_test_ui_popup: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT), rd_bool(io_raw, OI_WANT_TEXT))
      frame_now = f
      call script(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => b_texture_of
   armed = .true.
   if (.not. app%next_frame()) error stop 'figure_test_ui_popup: next_frame returned false headless'
   armed = .false.
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_popup: frames compared ', nframes, &
      ', lists ', nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_popup: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_popup: items queried ', nitems, ', pressed ', &
      npressed, ', popup windows compared ', npopup_cmp, ' (appearing ', nappearing, '), frames with a popup open ', &
      nopen_frames, ', clipper steps ', nclip_steps
   do s = 1_int32, NQ
      write(output_unit, '(3A,I0)') 'figure_test_ui_popup: query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   write(output_unit, '(A,13(1X,I0))') 'figure_test_ui_popup: picks', npicks
   write(output_unit, '(A,64(1X,I0,":",I0,"=",I0))') 'figure_test_ui_popup: picks (frame:which=item)', &
      pick_log(:, 1:npick_log)
   write(output_unit, '(A,13(1X,I0))') 'figure_test_ui_popup: final items', cur_b
   write(output_unit, '(A,5(1X,I0))') 'figure_test_ui_popup: frames begun (menu, sub, item, window, void)', npopup_open
   ok = nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. &
        npopup_cmp > 80_int32 .and. nappearing >= 8_int32 .and. nclip_steps > 20_int32 .and. &
        npick_log == 11_int32 .and. all(npopup_open == [15, 6, 5, 5, 10])
   if (ok) ok = all(reshape(pick_log(:, 1:11), [33]) == [12, 1, 4, 35, 3, 14, 48, 9, 3, 56, 10, 2, 72, 8, 1, 122, 11, 1, &
                                                        130, 11, 13, 134, 12, 2, 141, 12, 16, 145, 13, 1, 185, 6, 3])
   write(output_unit, '(A,I0)') 'figure_test_ui_popup: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine make_items()
   !< The lists' items, and the C strings of those Dear ImGui's helpers read.
   integer(int32) :: i, k !< Counters.

   do i = 1_int32, 40_int32
      write(items_long(i), '(A,I2.2)') 'Item ', i
   enddo
   do i = 1_int32, 12_int32
      write(items_helper(i), '(A,I0)') 'Helper ', i
      hbuf(:, i) = c_null_char
      do k = 1_int32, len_trim(items_helper(i), kind=int32)
         hbuf(k, i) = items_helper(i)(k:k)
      enddo
      hptr(i) = c_loc(hbuf(1, i))
   enddo
   do i = 1_int32, 20_int32
      write(items_rows(i), '(A,I2.2)') 'Row ', i
      rbuf(:, i) = c_null_char
      do k = 1_int32, len_trim(items_rows(i), kind=int32)
         rbuf(k, i) = items_rows(i)(k:k)
      enddo
      rptr(i) = c_loc(rbuf(1, i))
   enddo
   do i = 1_int32, 30_int32
      write(items_fig(i), '(A,I2.2)') 'Entry ', i
   enddo
   endsubroutine make_items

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
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_popup: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_popup: font size ', ctx%font_size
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
   call get_environment_variable('FIGURE_TEST_UI_POPUP_DUMP', dir, dl)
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
   if (w == 0_int32) error stop 'figure_test_ui_popup: a window of the script is missing'
   endfunction wnd

   subroutine e_btn2(button, down)
   !< A button event (0 left, 1 right) to both.
   integer(int32), intent(in) :: button !< Button.
   logical,        intent(in) :: down   !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, int(button, c_int), logical(down, c_bool))
   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine e_btn2

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   case (4, 14, 147, 159, 163, 167)
      call aim('Combo A')
   case (8)
      call aim('Combo A:Gamma')
   case (10)
      call aim('Combo A:Epsilon')
   case (18, 62, 112)
      call e_pos(395.0_c_float, 400.0_c_float) ! the void between the windows
   case (22)
      call aim('Long')
   case (27)
      call aim('Long popup')
   case (28, 29, 43, 125, 126, 127)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (31)
      call e_wheel(0.0_c_float, 3.0_c_float)
   case (33)
      call aim('Long popup', fy=0.3_c_float)
   case (37)
      call aim('Helper')
   case (42)
      call aim('combo popup', fy=0.6_c_float)
   case (45)
      call e_wheel(0.0_c_float, 2.0_c_float)
   case (50)
      call aim('Zeros')
   case (54)
      call aim('combo popup', fy=0.7_c_float)
   case (58)
      call aim('Left##al')
   case (66)
      call aim('Bottom')
   case (70)
      call aim('Bottom popup', fy=0.3_c_float)
   case (74)
      call aim('Open menu')
   case (78)
      call aim('Menu 2')
   case (80)
      call aim('Sub')
   case (84)
      call aim('Sub 1')
   case (86)
      call aim('Menu 1')
   case (92)
      call aim('Ctx target')
   case (96)
      call aim('Ctx B')
   case (100)
      call e_pos(600.0_c_float, 520.0_c_float) ! the lists' window, under the lists
   case (104)
      call e_pos(700.0_c_float, 450.0_c_float)
   case (108)
      call aim('Win ctx 2')
   case (116)
      call aim('Void 1')
   case (120)
      call aim('List A', fy=0.3_c_float)
   case (124)
      call aim('List A')
   case (132)
      call aim('##FigList')
   case (136, 138)
      call e_wheel(0.0_c_float, -2.0_c_float)
   case (143)
      call aim('Plain:Two')
   case (151)
      call aim('Helper') ! a click outside the open popup on another combo: the popup closed, the combo not opened
   case (155)
      call aim('Time##na')
   case (171)
      call aim('Small')
   case (175)
      call e_pos(395.0_c_float, 400.0_c_float)
   case (179)
      call aim('NoPrev##np', dx=8.0_c_float) ! on the arrow (the item's rect spans the label)
   case (183)
      call aim('NoPrev##np popup', fy=0.5_c_float)
   case (187)
      call aim('Fit##wf')
   case (191)
      call e_pos(5.0_c_float, 595.0_c_float)
   endselect
   select case (f)
   case (5, 11, 15, 19, 23, 34, 38, 47, 51, 55, 59, 63, 67, 71, 75, 81, 87, 89, 97, 109, 117, 121, 129, 133, 140, 144, 148, &
         152, 156, 160, 164, 168, 172, 176, 180, 184, 188)
      call e_btn2(0_int32, .true.)
   case (6, 12, 16, 20, 24, 35, 39, 48, 52, 56, 60, 64, 68, 72, 76, 82, 88, 90, 98, 110, 118, 122, 130, 134, 141, 145, 149, &
         153, 157, 161, 165, 169, 173, 177, 181, 185, 189)
      call e_btn2(0_int32, .false.)
   case (93, 101, 105, 113)
      call e_btn2(1_int32, .true.)
   case (94, 102, 106, 114)
      call e_btn2(1_int32, .false.)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.
   logical(c_bool)            :: vg !< Dear ImGui's Begin result.
   logical                    :: vb !< B's Begin result.

   call both_window('Popups', 10.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vg, vb)
   call check_any_popup('Popups', .true.)
   if (vb) then
      call both_combo_lib(1_int32, 'Combo A', ITEMS_A, 0_int32)
      call both_combo_lib(2_int32, 'Time##na', items_long(1:12), ImGuiComboFlags_NoArrowButton)
      call both_combo_lib(3_int32, 'Long', items_long, ImGuiComboFlags_HeightLarge)
      call both_combo_lib(4_int32, 'Small', items_long(1:10), ImGuiComboFlags_HeightSmall)
      call both_combo_lib(5_int32, 'Left##al', ITEMS_WIDE, ImGuiComboFlags_PopupAlignLeft, 60.0_c_float)
      call both_combo_lib(6_int32, 'NoPrev##np', ITEMS_A, ImGuiComboFlags_NoPreview)
      call both_combo_lib(7_int32, 'Fit##wf', ITEMS_A, ImGuiComboFlags_WidthFitPreview)
      call both_combo_helper(9_int32, 'Helper')
      call both_combo_zeros(10_int32, 'Zeros')
      call both_menu()
      call both_button('Ctx target')
      call both_ctx_item()
      call igSetCursorPosY(530.0_c_float)
      call ui_set_cursor_pos_y(ctx, 530.0_c_float)
      call both_combo_lib(8_int32, 'Bottom', ITEMS_A, 0_int32)
   endif
   call both_end()
   call both_window('Lists', 400.0_c_float, 10.0_c_float, 390.0_c_float, 580.0_c_float, vg, vb)
   call check_any_popup('Lists', .false.)
   if (vb) then
      call both_list_dear(11_int32, 'List A')
      call both_list_fig(12_int32, '##FigList', 100.0_c_float)
      call both_list_plain(13_int32, 'Plain')
      call both_ctx_window()
      call both_ctx_void()
   endif
   call both_end()
   if (f == NF) call check_any_popup('end', .false.)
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

   subroutine check_any_popup(where, count)
   !< `IsPopupOpen("", AnyPopupId | AnyPopupLevel)` on both sides.
   character(len=*), intent(in) :: where !< Where.
   logical,          intent(in) :: count !< Count the frame when open.
   logical                      :: pg, pb !< Results.

   pg = logical(igIsPopupOpen_Str(c_null_char, int(ANY_POPUP, c_int)))
   pb = ui_is_popup_open(ctx, '', ANY_POPUP)
   if (pg .neqv. pb) then
      call fail('frame ' // itoa(frame_now) // ' ' // where // ': IsPopupOpen(any) differs (Dear ' // merge('T', 'F', pg) // &
                ')')
   elseif (pb .and. count) then
      nopen_frames = nopen_frames + 1_int32
   endif
   endsubroutine check_any_popup

   subroutine popup_window(label)
   !< The current (popup) window's position, size, scroll and `Appearing` compared; its rect recorded.
   character(len=*), intent(in) :: label !< Label.
   type(im_vec2)                :: p, s  !< Dear ImGui's position, size.
   real(c_float)                :: bp(2), bs(2) !< B's.
   logical                      :: ag    !< Dear ImGui's Appearing.

   p = igGetWindowPos()
   s = igGetWindowSize()
   bp = ui_get_window_pos(ctx)
   bs = ui_get_window_size(ctx)
   npopup_cmp = npopup_cmp + 1_int32
   if (p%x /= bp(1) .or. p%y /= bp(2) .or. s%x /= bs(1) .or. s%y /= bs(2)) &
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': position, size (Dear) ' // ftoa(p%x) // ' ' // &
                ftoa(p%y) // ' ' // ftoa(s%x) // ' ' // ftoa(s%y) // ' (B) ' // ftoa(bp(1)) // ' ' // ftoa(bp(2)) // ' ' // &
                ftoa(bs(1)) // ' ' // ftoa(bs(2)))
   if (igGetScrollY() /= ui_get_scroll_y(ctx)) call fail('frame ' // itoa(frame_now) // ' ' // label // &
                                                         ': scroll differs ' // ftoa(igGetScrollY()) // ' ' // &
                                                         ftoa(ui_get_scroll_y(ctx)))
   ag = logical(igIsWindowAppearing())
   if (ag .neqv. ctx%windows(ctx%current_window)%appearing) then
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': Appearing differs')
   elseif (ag) then
      nappearing = nappearing + 1_int32
   endif
   call record(label, ui_window_rect(ctx%windows(ctx%current_window)))
   endsubroutine popup_window

   subroutine picked(k, label, pg, pb)
   !< A combo's or list box's results and current items compared; a pick counted.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: pg    !< Dear ImGui's result.
   logical,          intent(in) :: pb    !< B's result.

   call pressed(label, pg, pb)
   if (pg .and. pb) then
      npicks(k) = npicks(k) + 1_int32
      if (npick_log < size(pick_log, 2)) then
         npick_log = npick_log + 1_int32
         pick_log(:, npick_log) = [frame_now, k, cur_b(k)]
      endif
   endif
   if (int(cur_g(k), int32) /= cur_b(k)) then
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': current item (Dear, B) ' // itoa(int(cur_g(k), int32)) // &
                ' ' // itoa(cur_b(k)))
      cur_b(k) = int(cur_g(k), int32)
   endif
   endsubroutine picked

   subroutine both_combo_lib(k, label, items, flags, width)
   !< A combo as FIGURE builds it: `BeginCombo` + `PushID(i)` + `Selectable` + `SetItemDefaultFocus` + `EndCombo`.
   integer(int32),   intent(in)           :: k        !< Which.
   character(len=*), intent(in)           :: label    !< Label.
   character(len=*), intent(in)           :: items(:) !< Items.
   integer(int32),   intent(in)           :: flags    !< `ImGuiComboFlags`.
   real(c_float),    intent(in), optional :: width    !< Item width.
   logical                                :: og, ob   !< Open.
   logical                                :: pg, pb   !< Selectables' results.
   logical                                :: changed_g, changed_b !< Picked.
   integer(int32)                         :: i, n     !< Item, items.

   n = size(items, kind=int32)
   if (present(width)) then
      call igSetNextItemWidth(width)
      call ui_set_next_item_width(ctx, width)
   endif
   if (cur_b(k) >= 0_int32 .and. cur_b(k) < n) then
      og = logical(igBeginCombo(label // c_null_char, trim(items(cur_g(k) + 1)) // c_null_char, int(flags, c_int)))
      ob = ui_begin_combo(ctx, label, trim(items(cur_b(k) + 1_int32)), flags)
   else
      og = logical(igBeginCombo(label // c_null_char, c_null_char, int(flags, c_int)))
      ob = ui_begin_combo(ctx, label, '', flags)
   endif
   if (og .neqv. ob) then
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': BeginCombo differs')
      error stop 'figure_test_ui_popup: the combos diverged'
   endif
   changed_g = .false.
   changed_b = .false.
   if (ob) then
      call popup_window(label // ' popup')
      do i = 1_int32, n
         call igPushID_Int(int(i, c_int))
         call ui_push_id_int(ctx, i)
         pg = logical(igSelectable_Bool(trim(items(i)) // c_null_char, logical(i - 1 == cur_g(k), c_bool), 0_c_int, &
                                        im_vec2(0.0_c_float, 0.0_c_float)))
         pb = ui_selectable(ctx, trim(items(i)), i - 1_int32 == cur_b(k))
         call status(label // ':' // trim(items(i)))
         if (i - 1 == cur_g(k)) call igSetItemDefaultFocus()
         if (i - 1_int32 == cur_b(k)) call ui_set_item_default_focus(ctx)
         if (pg) then
            cur_g(k) = int(i - 1_int32, c_int)
            changed_g = .true.
         endif
         if (pb) then
            cur_b(k) = i - 1_int32
            changed_b = .true.
         endif
         call igPopID()
         call ui_pop_id(ctx)
      enddo
      call igEndCombo()
      call ui_end_combo(ctx)
   endif
   call status(label)
   call picked(k, label, changed_g, changed_b)
   endsubroutine both_combo_lib

   subroutine record_combo_popup()
   !< The rect of the combo popup at depth 0 recorded when shown.
   integer(int32) :: w !< Window.

   w = ui_find_window_by_name(ctx, '##Combo_00')
   if (w == 0_int32) return
   if (ctx%windows(w)%active .and. .not. ctx%windows(w)%hidden) call record('combo popup', ui_window_rect(ctx%windows(w)))
   endsubroutine record_combo_popup

   subroutine both_combo_helper(k, label)
   !< Dear ImGui's `Combo` of an array, 5 items high.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pg, pb !< Results.

   pg = logical(igCombo_Str_arr(label // c_null_char, c_loc(cur_g(k)), c_loc(hptr), 12_c_int, 5_c_int))
   pb = ui_combo(ctx, label, cur_b(k), items_helper, 5_int32)
   call record_combo_popup()
   call status(label)
   call picked(k, label, pg, pb)
   endsubroutine both_combo_helper

   subroutine both_combo_zeros(k, label)
   !< Dear ImGui's `Combo` of a zero-separated string.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pg, pb !< Results.

   pg = logical(igCombo_Str(label // c_null_char, c_loc(cur_g(k)), ZEROS // c_null_char, -1_c_int))
   pb = ui_combo_zeros(ctx, label, cur_b(k), ZEROS)
   call record_combo_popup()
   call status(label)
   call picked(k, label, pg, pb)
   endsubroutine both_combo_zeros

   function both_sel(label, selected) result(res)
   !< `Selectable(label, selected)`.
   character(len=*), intent(in)           :: label    !< Label.
   logical,          intent(in), optional :: selected !< Selected.
   logical                                :: res      !< Pressed (both).
   logical                                :: pg, pb   !< Results.
   logical                                :: sel      !< Selected.

   sel = .false.
   if (present(selected)) sel = selected
   pg = logical(igSelectable_Bool(label // c_null_char, logical(sel, c_bool), 0_c_int, im_vec2(0.0_c_float, 0.0_c_float)))
   pb = ui_selectable(ctx, label, sel)
   call pressed(label, pg, pb)
   call status(label)
   res = pg .and. pb
   endfunction both_sel

   function both_button_r(label) result(res)
   !< `Button(label)`, its result.
   character(len=*), intent(in) :: label  !< Label.
   logical                      :: res    !< Pressed (both).
   logical                      :: pg, pb !< Results.

   pg = logical(igButton(label // c_null_char, im_vec2(0.0_c_float, 0.0_c_float)))
   pb = ui_button(ctx, label)
   call pressed(label, pg, pb)
   call status(label)
   res = pg .and. pb
   endfunction both_button_r

   subroutine both_open_popup(str_id)
   !< `OpenPopup(str_id)` on both sides.
   character(len=*), intent(in) :: str_id !< Identifier.
   logical(c_bool)              :: r      !< Dear ImGui's result.

   r = igOpenPopup_Str(str_id // c_null_char, 0_c_int)
   call ui_open_popup(ctx, str_id)
   endsubroutine both_open_popup

   function both_begin_popup(str_id) result(res)
   !< `BeginPopup(str_id)` on both sides.
   character(len=*), intent(in) :: str_id !< Identifier.
   logical                      :: res    !< Begun (both).
   logical                      :: og, ob !< Results.

   call check_l('frame ' // itoa(frame_now) // ' IsPopupOpen(' // str_id // ')', &
                logical(igIsPopupOpen_Str(str_id // c_null_char, 0_c_int)), ui_is_popup_open(ctx, str_id))
   og = logical(igBeginPopup(str_id // c_null_char, 0_c_int))
   ob = ui_begin_popup(ctx, str_id)
   if (og .neqv. ob) then
      call fail('frame ' // itoa(frame_now) // ' BeginPopup(' // str_id // ') differs')
      error stop 'figure_test_ui_popup: the popups diverged'
   endif
   res = ob
   endfunction both_begin_popup

   subroutine both_end_popup()
   !< `EndPopup` on both sides.

   call igEndPopup()
   call ui_end_popup(ctx)
   endsubroutine both_end_popup

   subroutine both_menu()
   !< A button opening a popup that holds a button opening a second popup.
   integer(int32) :: i !< Counter.

   if (both_button_r('Open menu')) call both_open_popup('menu')
   if (both_begin_popup('menu')) then
      npopup_open(1) = npopup_open(1) + 1_int32
      call popup_window('menu popup')
      call both_text('Menu title')
      do i = 1_int32, 3_int32
         if (both_sel('Menu ' // itoa(i))) continue
      enddo
      if (both_button_r('Sub')) call both_open_popup('sub')
      if (both_begin_popup('sub')) then
         npopup_open(2) = npopup_open(2) + 1_int32
         call popup_window('sub popup')
         if (both_sel('Sub 1')) continue
         if (both_sel('Sub 2')) continue
         call both_end_popup()
      endif
      call both_end_popup()
   endif
   endsubroutine both_menu

   subroutine set_cbuf(s)
   !< A C string in `cbuf`.
   character(len=*), intent(in) :: s !< Text.
   integer(int32)               :: k !< Counter.

   cbuf = c_null_char
   do k = 1_int32, min(len(s, kind=int32), 63_int32)
      cbuf(k) = s(k:k)
   enddo
   endsubroutine set_cbuf

   subroutine both_ctx_item()
   !< `BeginPopupContextItem("ctx item")` over the last item.
   logical :: og, ob !< Results.

   call set_cbuf('ctx item')
   og = logical(igBeginPopupContextItem(c_loc(cbuf), 0_c_int))
   ob = ui_begin_popup_context_item(ctx, 'ctx item')
   if (og .neqv. ob) then
      call fail('frame ' // itoa(frame_now) // ' BeginPopupContextItem differs')
      error stop 'figure_test_ui_popup: the popups diverged'
   endif
   if (.not. ob) return
   npopup_open(3) = npopup_open(3) + 1_int32
   call popup_window('ctx item popup')
   if (both_sel('Ctx A')) continue
   if (both_sel('Ctx B')) continue
   call both_end_popup()
   endsubroutine both_ctx_item

   subroutine both_ctx_window()
   !< `BeginPopupContextWindow()` of the current window.
   logical :: og, ob !< Results.

   og = logical(igBeginPopupContextWindow(c_null_ptr, 0_c_int))
   ob = ui_begin_popup_context_window(ctx)
   if (og .neqv. ob) then
      call fail('frame ' // itoa(frame_now) // ' BeginPopupContextWindow differs')
      error stop 'figure_test_ui_popup: the popups diverged'
   endif
   if (.not. ob) return
   npopup_open(4) = npopup_open(4) + 1_int32
   call popup_window('window ctx popup')
   if (both_sel('Win ctx 1')) continue
   if (both_sel('Win ctx 2')) continue
   call both_end_popup()
   endsubroutine both_ctx_window

   subroutine both_ctx_void()
   !< `BeginPopupContextVoid()`.
   logical :: og, ob !< Results.

   og = logical(igBeginPopupContextVoid(c_null_ptr, 0_c_int))
   ob = ui_begin_popup_context_void(ctx)
   if (og .neqv. ob) then
      call fail('frame ' // itoa(frame_now) // ' BeginPopupContextVoid differs')
      error stop 'figure_test_ui_popup: the popups diverged'
   endif
   if (.not. ob) return
   npopup_open(5) = npopup_open(5) + 1_int32
   call popup_window('void ctx popup')
   if (both_sel('Void 1')) continue
   if (both_sel('Void 2')) continue
   call both_end_popup()
   endsubroutine both_ctx_void

   subroutine both_list_dear(k, label)
   !< Dear ImGui's `ListBox` of 20 rows, 5 high.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pg, pb !< Results.

   pg = logical(igListBox_Str_arr(label // c_null_char, c_loc(cur_g(k)), c_loc(rptr), 20_c_int, 5_c_int))
   pb = ui_list_box(ctx, label, cur_b(k), items_rows, 5_int32)
   call status(label)
   call picked(k, label, pg, pb)
   endsubroutine both_list_dear

   subroutine both_list_fig(k, label, height)
   !< FIGURE's list box: `BeginListBox((0, h))`, a list clipper of the rows' height, the current item included,
   !< selectables, the current one the default focus.
   integer(int32),   intent(in) :: k      !< Which.
   character(len=*), intent(in) :: label  !< Label.
   real(c_float),    intent(in) :: height !< Height.
   type(ui_list_clipper)        :: clip   !< B's clipper.
   type(dear_clipper), pointer  :: dc     !< Dear ImGui's.
   type(c_ptr)                  :: cp     !< Its address.
   logical                      :: og, ob !< Open.
   logical                      :: sg, sb !< Steps.
   logical                      :: pg, pb !< Selectables.
   logical                      :: changed_g, changed_b !< Picked.
   real(c_float)                :: rg, rb !< Rows' height.
   integer(int32)               :: i, n   !< Item, items.

   n = size(items_fig, kind=int32)
   og = logical(igBeginListBox(label // c_null_char, im_vec2(0.0_c_float, height)))
   ob = ui_begin_list_box(ctx, label, 0.0_c_float, height)
   if (og .neqv. ob) then
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': BeginListBox differs')
      error stop 'figure_test_ui_popup: the list boxes diverged'
   endif
   changed_g = .false.
   changed_b = .false.
   if (ob) then
      rg = igGetTextLineHeightWithSpacing()
      rb = ui_get_text_line_height_with_spacing(ctx)
      if (rg /= rb) call fail('the rows'' height differs')
      cp = ImGuiListClipper_ImGuiListClipper()
      call c_f_pointer(cp, dc)
      call ImGuiListClipper_Begin(cp, int(n, c_int), rg)
      call ui_clipper_begin(clip, ctx, n, rb)
      if (cur_g(k) >= 0 .and. cur_g(k) < n) call ImGuiListClipper_IncludeItemByIndex(cp, cur_g(k))
      if (cur_b(k) >= 0_int32 .and. cur_b(k) < n) call ui_clipper_include_item(clip, cur_b(k))
      do
         sg = logical(ImGuiListClipper_Step(cp))
         sb = ui_clipper_step(clip, ctx)
         if (sg .neqv. sb .or. (sb .and. (dc%display_start /= clip%display_start .or. &
                                          dc%display_end /= clip%display_end))) then
            call fail('frame ' // itoa(frame_now) // ' ' // label // ': the clipper''s step differs (Dear) ' // &
                      itoa(int(dc%display_start, int32)) // ' ' // itoa(int(dc%display_end, int32)) // ' (B) ' // &
                      itoa(clip%display_start) // ' ' // itoa(clip%display_end))
            error stop 'figure_test_ui_popup: the clippers diverged'
         endif
         if (.not. sb) exit
         nclip_steps = nclip_steps + 1_int32
         do i = clip%display_start, clip%display_end - 1_int32
            call igPushID_Int(int(i, c_int))
            call ui_push_id_int(ctx, i)
            pg = logical(igSelectable_Bool(trim(items_fig(i + 1)) // c_null_char, logical(i == cur_g(k), c_bool), 0_c_int, &
                                           im_vec2(0.0_c_float, 0.0_c_float)))
            pb = ui_selectable(ctx, trim(items_fig(i + 1_int32)), i == cur_b(k))
            call status(label // ':' // trim(items_fig(i + 1_int32)))
            if (i == cur_g(k)) call igSetItemDefaultFocus()
            if (i == cur_b(k)) call ui_set_item_default_focus(ctx)
            if (pg) then
               cur_g(k) = int(i, c_int)
               changed_g = .true.
            endif
            if (pb) then
               cur_b(k) = i
               changed_b = .true.
            endif
            call igPopID()
            call ui_pop_id(ctx)
         enddo
      enddo
      call ImGuiListClipper_destroy(cp)
      call igEndListBox()
      call ui_end_list_box(ctx)
   endif
   call status(label)
   call picked(k, label, changed_g, changed_b)
   endsubroutine both_list_fig

   subroutine both_list_plain(k, label)
   !< A list box of 200 pixels' width and the default height, of four selectables.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: og, ob !< Open.
   logical                      :: pg, pb !< Selectables.
   logical                      :: changed_g, changed_b !< Picked.
   integer(int32)               :: i     !< Item.

   og = logical(igBeginListBox(label // c_null_char, im_vec2(200.0_c_float, 0.0_c_float)))
   ob = ui_begin_list_box(ctx, label, 200.0_c_float, 0.0_c_float)
   if (og .neqv. ob) then
      call fail('frame ' // itoa(frame_now) // ' ' // label // ': BeginListBox differs')
      error stop 'figure_test_ui_popup: the list boxes diverged'
   endif
   changed_g = .false.
   changed_b = .false.
   if (ob) then
      do i = 1_int32, 4_int32
         pg = logical(igSelectable_Bool(trim(ITEMS_PLAIN(i)) // c_null_char, logical(i - 1 == cur_g(k), c_bool), 0_c_int, &
                                        im_vec2(0.0_c_float, 0.0_c_float)))
         pb = ui_selectable(ctx, trim(ITEMS_PLAIN(i)), i - 1_int32 == cur_b(k))
         call status(label // ':' // trim(ITEMS_PLAIN(i)))
         if (pg) then
            cur_g(k) = int(i - 1_int32, c_int)
            changed_g = .true.
         endif
         if (pb) then
            cur_b(k) = i - 1_int32
            changed_b = .true.
         endif
      enddo
      call igEndListBox()
      call ui_end_list_box(ctx)
   endif
   call status(label)
   call picked(k, label, changed_g, changed_b)
   endsubroutine both_list_plain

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
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_popup: FAIL ', msg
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
endmodule figure_test_ui_popup_state

program figure_test_ui_popup
!< figure_test_ui_popup, the Fortran core's popups, combos and list boxes against Dear ImGui's: results, popup windows,
!< item queries, lists, pictures.
!<
!< szaghi/figure#15 P19, P22: see figure_test_ui_popup_state.
use figure_test_ui_popup_state, only : run

implicit none

call run()
endprogram figure_test_ui_popup
