!< figure_test_ui_window, the Fortran core's windows and layout (figure_ui_window, figure_ui_layout) against Dear ImGui.
program figure_test_ui_window
!< figure_test_ui_window, the Fortran core's windows and layout (figure_ui_window, figure_ui_layout) against Dear ImGui.
!<
!< szaghi/figure#15 P17-P18, Implementation B. A headless application runs NF frames. Before each frame the same
!< scripted mouse events are queued to Dear ImGui's IO and to B's context (`ui_context%io`); after Dear ImGui's
!< `NewFrame`, B's `ui_new_frame` runs with the frame's `DeltaTime`, and the same sequence of calls is made on both
!< sides: windows (`Begin` with the flags FIGURE uses: title bar, MenuBar, NoTitleBar, NoResize, NoMove,
!< AlwaysAutoResize, NoSavedSettings, HorizontalScrollbar, a close button), `SetNextWindowPos` (conditions, pivot),
!< `SetNextWindowSize`, `SetNextWindowSizeConstraints`, `SetNextWindowContentSize`, `SetNextWindowBgAlpha`, child
!< windows (Borders, AutoResizeY + AlwaysUseWindowPadding, FrameStyle by ID, HorizontalScrollbar), and the layout
!< calls (text, buttons, `SameLine`, `NewLine`, `Spacing`, `Dummy`, `Indent`/`Unindent`, groups, `PushItemWidth`,
!< `SetNextItemWidth`, `CalcItemWidth`, `PushMultiItemsWidths`, `PushTextWrapPos`, `AlignTextToFramePadding`,
!< `InvisibleButton`, `SetScrollHereY`, `SetScrollX/Y`). Text sizes come from Dear ImGui's `CalcTextSize` through
!< the context's `calc_text_size` hook, so that the layouts compare exactly.
!<
!< Compared, bit for bit: after each Begin and before each End every window's position, sizes, contents sizes,
!< decorations, scroll and largest scroll, scrollbars, the outer-clipped, inner, inner-clip, work, clip and content
!< rects, the layout cursor (`DC.CursorPos`, `CursorPosPrevLine`, `CursorStartPos`, `CursorMaxPos`, line sizes, text
!< base offsets, indent, item width, wrap position), flags, IDs, its state (active, appearing, hidden, collapsed,
!< skip items, auto-fit frames, resize border hovered/held, focus order); after each item its rect, ID, status flags,
!< the button's result, IsItemHovered, IsItemActive, the hovered and active IDs; after each NewFrame the hovered
!< window, the window under the moving one, the moving and the wheeling windows, the focused window and ID, the
!< active ID (its window, click offset, button, source), the hovered IDs and timer, the mouse button's owner, the
!< display order and the focus order of the windows. Dear ImGui's internals are read at the offsets of its
!< `ImGuiWindow`/`ImGuiContext`/`ImGuiIO` (1.93, FIGURE's build), checked at run time against the API.
!<
!< The mouse script: hover and click a button, drag a title bar, resize by the bottom-right grip and by the right
!< border, wheel over a window and over a child window, click to focus and bring to front, drag a scrollbar, double
!< clicks on a title bar (collapse, expand), a window appearing (focus, focused ID) and closed by its close button, a
!< click in the void, a horizontal wheel, the collapse button. Settings: an ini entry loaded on both sides before a
!< window is created, the saved entries compared.
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_double, c_f_pointer, c_float, c_funptr, c_int, c_int16_t, &
                                        c_int8_t, c_loc, c_null_char, c_null_funptr, c_null_ptr, c_ptr, c_size_t, &
                                        c_associated
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object
use figure_cimgui, only : im_vec2, igAlignTextToFramePadding, igBegin, igBeginChild_ID, igBeginChild_Str, igBeginGroup, &
                          igButton, igCalcItemWidth, igCalcTextSize, igDummy, igEnd, igEndChild, igEndGroup,         &
                          igGetCurrentContext, igGetFontSize, igGetFrameCount, igGetIO_Nil, igGetItemRectMax,        &
                          igGetItemRectMin, igGetStyle, igGetTime, igIndent, igInvisibleButton, igIsItemActive,      &
                          igIsItemHovered, igIsWindowHovered, igLoadIniSettingsFromMemory, igNewLine,               &
                          igPopItemWidth, igPopTextWrapPos, igPushItemWidth, igPushTextWrapPos, igSameLine,         &
                          igSaveIniSettingsToMemory, igSetNextItemWidth, igSetNextWindowBgAlpha,                    &
                          igSetNextWindowContentSize, igSetNextWindowPos, igSetNextWindowSize, igSetScrollHereY,    &
                          igSpacing, igTextUnformatted, igUnindent, igSetNextWindowCollapsed, igSetNextWindowFocus
use figure_cimgui_core, only : igGetCurrentWindow
use figure_cimgui_enums, only : ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove,    &
                                ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings,                &
                                ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_MenuBar,                     &
                                ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoFocusOnAppearing,                    &
                                ImGuiChildFlags_Borders, ImGuiChildFlags_AutoResizeY,                               &
                                ImGuiChildFlags_AlwaysUseWindowPadding, ImGuiChildFlags_FrameStyle, ImGuiCond_Always, &
                                ImGuiCond_FirstUseEver, ImGuiCond_Appearing, ImGuiHoveredFlags_ChildWindows
use figure_ui_context
use figure_ui_layout
use figure_ui_style, only : style_default_theme
use figure_ui_window
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel

implicit none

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

   function igFindWindowByName(name) result(res) bind(C, name='igFindWindowByName')
   !< ImGui::FindWindowByName, imgui_internal.h.
   import :: c_char, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: name(*) !< C `const char*`.
   type(c_ptr)                        :: res     !< C `ImGuiWindow*`.
   endfunction igFindWindowByName

   subroutine igSetNextWindowSizeConstraints(size_min, size_max, cb, data) bind(C, name='igSetNextWindowSizeConstraints')
   !< ImGui::SetNextWindowSizeConstraints, imgui.h.
   import :: c_funptr, c_ptr, im_vec2
   implicit none
   type(im_vec2),  value :: size_min !< C `ImVec2`.
   type(im_vec2),  value :: size_max !< C `ImVec2`.
   type(c_funptr), value :: cb       !< C `ImGuiSizeCallback`.
   type(c_ptr),    value :: data     !< C `void*`.
   endsubroutine igSetNextWindowSizeConstraints

   subroutine igPushMultiItemsWidths(components, width_full) bind(C, name='igPushMultiItemsWidths')
   !< ImGui::PushMultiItemsWidths, imgui_internal.h.
   import :: c_float, c_int
   implicit none
   integer(c_int), value :: components !< C `int`.
   real(c_float),  value :: width_full !< C `float`.
   endsubroutine igPushMultiItemsWidths

   subroutine igSetScrollY_Float(scroll_y) bind(C, name='igSetScrollY_Float')
   !< ImGui::SetScrollY(float), imgui.h.
   import :: c_float
   implicit none
   real(c_float), value :: scroll_y !< C `float`.
   endsubroutine igSetScrollY_Float

   subroutine igSetScrollFromPosY_Float(local_y, center_y_ratio) bind(C, name='igSetScrollFromPosY_Float')
   !< ImGui::SetScrollFromPosY(float, float), imgui.h.
   import :: c_float
   implicit none
   real(c_float), value :: local_y        !< C `float`.
   real(c_float), value :: center_y_ratio !< C `float`.
   endsubroutine igSetScrollFromPosY_Float

   subroutine igSetScrollX_Float(scroll_x) bind(C, name='igSetScrollX_Float')
   !< ImGui::SetScrollX(float), imgui.h.
   import :: c_float
   implicit none
   real(c_float), value :: scroll_x !< C `float`.
   endsubroutine igSetScrollX_Float
endinterface

! ImGuiWindow (imgui_internal.h 1.93, FIGURE's build; offsetof with the library's definitions)
integer(int32), parameter :: WIN_SIZE = 1264_int32 !< sizeof(ImGuiWindow).
integer(int32), parameter :: OW_NAME = 8_int32, OW_ID = 16_int32, OW_FLAGS = 20_int32, OW_CHILD_FLAGS = 28_int32 !< Offsets.
integer(int32), parameter :: OW_POS = 96_int32, OW_SIZE = 104_int32, OW_SIZE_FULL = 112_int32 !< Offsets.
integer(int32), parameter :: OW_CONTENT = 120_int32, OW_CONTENT_IDEAL = 128_int32, OW_CONTENT_EXPLICIT = 136_int32 !< Offsets.
integer(int32), parameter :: OW_PADDING = 144_int32, OW_ROUNDING = 152_int32, OW_BORDER = 156_int32 !< Offsets.
integer(int32), parameter :: OW_TITLE_H = 160_int32, OW_MENU_H = 164_int32, OW_DECO_X1 = 168_int32, & !< Offsets.
                             OW_DECO_Y1 = 172_int32
integer(int32), parameter :: OW_DECO_X2 = 176_int32, OW_DECO_Y2 = 180_int32, OW_MOVE_ID = 196_int32 !< Offsets.
integer(int32), parameter :: OW_CHILD_ID = 204_int32, OW_SCROLL = 212_int32, OW_SCROLL_MAX = 220_int32 !< Offsets.
integer(int32), parameter :: OW_SB_SIZES = 252_int32, OW_SB_X = 260_int32, OW_SB_Y = 261_int32, OW_ACTIVE = 265_int32 !< Offsets.
integer(int32), parameter :: OW_WAS_ACTIVE = 266_int32, OW_COLLAPSED = 268_int32, OW_SKIP = 270_int32 !< Offsets.
integer(int32), parameter :: OW_APPEARING = 272_int32, OW_HIDDEN = 273_int32, OW_BORDER_HOV = 277_int32 !< Offsets.
integer(int32), parameter :: OW_BORDER_HELD = 278_int32, OW_BEGIN_COUNT = 280_int32, OW_ORDER_PARENT = 284_int32 !< Offsets.
integer(int32), parameter :: OW_ORDER_CTX = 286_int32, OW_FOCUS_ORDER = 288_int32, OW_FIT_X = 296_int32 !< Offsets.
integer(int32), parameter :: OW_FIT_Y = 297_int32, OW_OUTER_CLIPPED = 616_int32, OW_INNER = 632_int32 !< Offsets.
integer(int32), parameter :: OW_INNER_CLIP = 648_int32, OW_WORK = 664_int32, OW_CLIP = 696_int32 !< Offsets.
integer(int32), parameter :: OW_CONTENT_REGION = 712_int32, OW_FONT_REF = 792_int32, OW_NAV_LAST_IDS = 1128_int32 !< Offsets.
integer(int32), parameter :: OW_CURSOR = 344_int32, OW_CURSOR_PREV = 352_int32, OW_CURSOR_START = 360_int32 !< Offsets.
integer(int32), parameter :: OW_CURSOR_MAX = 368_int32, OW_CURR_LINE = 384_int32, OW_PREV_LINE = 392_int32 !< Offsets.
integer(int32), parameter :: OW_CURR_BASE = 400_int32, OW_PREV_BASE = 404_int32, OW_SAME_LINE = 408_int32 !< Offsets.
integer(int32), parameter :: OW_INDENT = 412_int32, OW_GROUP_OFFSET = 420_int32, OW_NAV_MASK = 436_int32 !< Offsets.
integer(int32), parameter :: OW_ITEM_WIDTH = 572_int32, OW_ITEM_WIDTH_DEF = 576_int32, OW_WRAP = 580_int32 !< Offsets.
! ImGuiContext
integer(int32), parameter :: CTX_SIZE = 11640_int32 !< sizeof(ImGuiContext).
integer(int32), parameter :: OG_TIME = 24_int32, OG_FRAME = 4_int32, OG_FONT_SIZE = 4912_int32, OG_WINDOWS = 5568_int32 !< Offsets.
integer(int32), parameter :: OG_FOCUS = 5584_int32, OG_CURRENT = 5664_int32, OG_HOVERED_W = 5672_int32 !< Offsets.
integer(int32), parameter :: OG_HOVERED_UNDER = 5680_int32, OG_MOVING = 5696_int32, OG_WHEELING = 5704_int32 !< Offsets.
integer(int32), parameter :: OG_WHEEL_TIMER = 5728_int32, OG_WHEEL_AVG = 5740_int32, OG_HOVERED_ID = 5768_int32 !< Offsets.
integer(int32), parameter :: OG_HOVERED_PREV = 5772_int32, OG_HOVERED_TIMER = 5780_int32, & !< Offsets.
                             OG_HOVERED_DISABLED = 5789_int32
integer(int32), parameter :: OG_ACTIVE_ID = 5792_int32, OG_ACTIVE_ALIVE = 5796_int32, OG_ACTIVE_JUST = 5804_int32 !< Offsets.
integer(int32), parameter :: OG_ACTIVE_BUTTON = 5813_int32, OG_CLICK_OFFSET = 5820_int32, OG_ACTIVE_SOURCE = 5828_int32 !< Offsets.
integer(int32), parameter :: OG_ACTIVE_WINDOW = 5832_int32, OG_ACTIVE_PREV = 5840_int32, OG_KEYS_OWNER = 5924_int32 !< Offsets.
integer(int32), parameter :: OG_LAST_ID = 8208_int32, OG_LAST_FLAGS = 8212_int32, OG_LAST_STATUS = 8216_int32 !< Offsets.
integer(int32), parameter :: OG_NAV_CURSOR_VISIBLE = 8748_int32, OG_NAV_ID = 8752_int32, OG_NAV_WINDOW = 8760_int32 !< Offsets.
integer(int32), parameter :: OG_NAV_LAYER = 8772_int32, OG_MOUSE_CURSOR = 9936_int32, OG_SEEK_MODE = 10370_int32 !< Offsets.
integer(int32), parameter :: OG_SEEK_DELTA = 10372_int32, OG_BORDER_PAD = 5652_int32 !< Offsets.
integer(int32), parameter :: OWN_MOUSE_LEFT = OG_KEYS_OWNER + (656_int32 - 512_int32) * 12_int32 !< KeysOwnerData[MouseLeft].
! ImGuiIO
integer(int32), parameter :: IO_SIZE = 3080_int32, OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< Offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< Offsets.
! ImGuiStyle (the fields the layout reads, checked against B's style)
integer(int32), parameter :: STYLE_SIZE = 1380_int32 !< sizeof(ImGuiStyle).
integer(int32), parameter :: NF = 124_int32  !< Frames.
integer(int32), parameter :: MAXREC = 256_int32 !< Item rects recorded.

type(app_object)           :: app           !< Application.
type(ui_context), target   :: ctx           !< B's context.
type(c_ptr)                :: io_ptr        !< Dear ImGui's IO.
type(c_ptr)                :: g_ptr         !< Dear ImGui's context.
integer(c_int8_t), pointer :: io_raw(:)     !< IO bytes.
integer(c_int8_t), pointer :: g_raw(:)      !< Context bytes.
integer(int32)             :: f             !< Frame.
integer(int32)             :: nbad          !< Values differing.
integer(int64)             :: ncmp          !< Values compared.
integer(int32)             :: nprint        !< Differences printed.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's).
integer(int32)             :: nrec          !< Items recorded.
logical(c_bool), target    :: eps_open_g    !< Dear ImGui's close flag of Epsilon.
logical                    :: eps_open_b    !< B's close flag of Epsilon.
integer(int32)             :: npressed      !< Buttons pressed (both sides agreeing).
integer(int32)             :: nhovered      !< Items hovered.
integer(int32)             :: nactive       !< Items active.
integer(int32)             :: nmoves        !< Frames with a moving window.
integer(int32)             :: nscroll       !< Frames with a window scrolled.
integer(int32)             :: ncollapsed    !< Frames with Alpha collapsed.
integer(int32)             :: nfocus_changes !< Focus changes seen.
integer(int32)             :: last_nav      !< Last focused window seen (B).
integer(int32)             :: nstyle_bad    !< Style fields differing.
integer(int32)             :: nset_bad      !< Settings values differing.
logical                    :: offsets_ok    !< Offsets read what the API returns.
logical                    :: test_passed(4) !< Offsets and style, states, the script's reach, settings.
real(c_float)              :: dt            !< Frame time.
logical                    :: want_text     !< WantTextInput.

call app%init_headless(640_int32, 480_int32)
do f = 1_int32, 3_int32
   if (.not. app%next_frame()) error stop 'figure_test_ui_window: next_frame returned false headless'
enddo
io_ptr = igGetIO_Nil()
call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
g_ptr = igGetCurrentContext()
call c_f_pointer(g_ptr, g_raw, [CTX_SIZE])
nbad = 0_int32
ncmp = 0_int64
nprint = 0_int32
nrec = 0_int32
npressed = 0_int32
nhovered = 0_int32
nactive = 0_int32
nmoves = 0_int32
nscroll = 0_int32
ncollapsed = 0_int32
nfocus_changes = 0_int32
last_nav = 0_int32
eps_open_g = .true.
eps_open_b = .true.
call setup()
do f = 1_int32, NF
   call inject(f)
   if (f > 1_int32) call ui_end_frame(ctx)
   if (.not. app%next_frame()) error stop 'figure_test_ui_window: next_frame returned false headless'
   dt = rd_f32(io_raw, OI_DT)
   want_text = rd_bool(io_raw, OI_WANT_TEXT)
   call ui_new_frame(ctx, dt, want_text)
   call check_context('new frame')
   call script(f)
   call check_context('end of script')
   if (ctx%moving_window > 0_int32) nmoves = nmoves + 1_int32
   if (ctx%nav_window /= last_nav) nfocus_changes = nfocus_changes + 1_int32
   last_nav = ctx%nav_window
   if (f == NF - 2_int32) call check_settings()
enddo
call ui_end_frame(ctx)
call app%destroy()
test_passed(1) = offsets_ok .and. nstyle_bad == 0_int32
test_passed(2) = nbad == 0_int32
test_passed(3) = npressed >= 2_int32 .and. nhovered >= 10_int32 .and. nactive >= 5_int32 .and. nmoves >= 3_int32 .and. &
                 nscroll >= 10_int32 .and. ncollapsed >= 3_int32 .and. nfocus_changes >= 3_int32
test_passed(4) = nset_bad == 0_int32
write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_window: frames ', NF, ', values compared ', ncmp, ', differing ', nbad
write(output_unit, '(A,7(I0,A))') 'figure_test_ui_window: pressed ', npressed, ', hovered ', nhovered, ', active ', &
   nactive, ', frames moving ', nmoves, ', frames scrolled ', nscroll, ', frames collapsed ', ncollapsed, &
   ', focus changes ', nfocus_changes, ''
write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_window: style fields differing ', nstyle_bad, &
                                  ', settings values differing ', nset_bad
write(output_unit, '(A,*(L2))') 'figure_test_ui_window checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! setup

   subroutine setup()
   !< B's context set as Dear ImGui's: style, font size, display, configuration, time and frame; the windows of the
   !< application (none expected) listed; an ini entry loaded on both sides.
   type(c_ptr)                :: sp     !< Style.
   integer(c_int8_t), pointer :: st(:)  !< Style bytes.
   character(len=*), parameter :: INI = '[Window][Zeta]' // new_line('a') // 'Pos=210,260' // new_line('a') // &
                                        'Size=180,120' // new_line('a') // 'Collapsed=0' // new_line('a') // & !< Ini text.
                                        new_line('a')
   character(kind=c_char, len=len(INI) + 1) :: cini !< Ini text, C string.
   integer(int32)             :: n      !< Windows.
   integer(int32)             :: i      !< Counter.

   call style_default_theme(ctx%style, 1.0_c_float)
   sp = igGetStyle()
   call c_f_pointer(sp, st, [STYLE_SIZE])
   nstyle_bad = 0_int32
   call sty('Alpha', rd_f32(st, 12_int32), ctx%style%alpha)
   call sty('WindowPadding', rd_f32(st, 20_int32), ctx%style%window_padding(1), rd_f32(st, 24_int32), &
            ctx%style%window_padding(2))
   call sty('WindowRounding', rd_f32(st, 28_int32), ctx%style%window_rounding)
   call sty('WindowBorderSize', rd_f32(st, 32_int32), ctx%style%window_border_size)
   call sty('WindowBorderHoverPadding', rd_f32(st, 36_int32), ctx%style%window_border_hover_padding)
   call sty('WindowMinSize', rd_f32(st, 40_int32), ctx%style%window_min_size(1), rd_f32(st, 44_int32), &
            ctx%style%window_min_size(2))
   call sty('ChildRounding', rd_f32(st, 60_int32), ctx%style%child_rounding)
   call sty('ChildBorderSize', rd_f32(st, 64_int32), ctx%style%child_border_size)
   call sty('PopupBorderSize', rd_f32(st, 72_int32), ctx%style%popup_border_size)
   call sty('FramePadding', rd_f32(st, 76_int32), ctx%style%frame_padding(1), rd_f32(st, 80_int32), &
            ctx%style%frame_padding(2))
   call sty('FrameRounding', rd_f32(st, 84_int32), ctx%style%frame_rounding)
   call sty('FrameBorderSize', rd_f32(st, 88_int32), ctx%style%frame_border_size)
   call sty('ItemSpacing', rd_f32(st, 92_int32), ctx%style%item_spacing(1), rd_f32(st, 96_int32), ctx%style%item_spacing(2))
   call sty('ItemInnerSpacing', rd_f32(st, 100_int32), ctx%style%item_inner_spacing(1), rd_f32(st, 104_int32), &
            ctx%style%item_inner_spacing(2))
   call sty('TouchExtraPadding', rd_f32(st, 116_int32), ctx%style%touch_extra_padding(1), rd_f32(st, 120_int32), &
            ctx%style%touch_extra_padding(2))
   call sty('IndentSpacing', rd_f32(st, 124_int32), ctx%style%indent_spacing)
   call sty('ScrollbarSize', rd_f32(st, 132_int32), ctx%style%scrollbar_size)
   call sty('ScrollbarPadding', rd_f32(st, 140_int32), ctx%style%scrollbar_padding)
   call sty('GrabMinSize', rd_f32(st, 144_int32), ctx%style%grab_min_size)
   call sty('DisplayWindowPadding', rd_f32(st, 292_int32), ctx%style%display_window_padding(1), rd_f32(st, 296_int32), &
            ctx%style%display_window_padding(2))
   call sty('DisplaySafeAreaPadding', rd_f32(st, 300_int32), ctx%style%display_safe_area_padding(1), rd_f32(st, 304_int32), &
            ctx%style%display_safe_area_padding(2))
   if (rd_i32(st, 56_int32) /= ctx%style%window_menu_button_position) then
      nstyle_bad = nstyle_bad + 1_int32
      write(output_unit, '(A)') 'style: WindowMenuButtonPosition differs'
   endif
   ctx%font_size = igGetFontSize()
   ctx%calc_text_size => imgui_text_size
   ctx%display_size = [rd_f32(io_raw, OI_DISPLAY), rd_f32(io_raw, OI_DISPLAY + 4_int32)]
   ctx%config_windows_resize_from_edges = rd_bool(io_raw, OI_RESIZE_EDGES)
   ctx%config_windows_move_from_title_bar_only = rd_bool(io_raw, OI_MOVE_TITLE)
   ctx%config_scrollbar_scroll_by_page = rd_bool(io_raw, OI_BY_PAGE)
   ctx%io%time = igGetTime()
   ctx%frame_count = igGetFrameCount()
   offsets_ok = rd_f32(g_raw, OG_FONT_SIZE) == ctx%font_size .and. rd_i32(g_raw, OG_FRAME) == ctx%frame_count .and. &
                rd_f64(g_raw, OG_TIME) == ctx%io%time .and. ctx%display_size(1) == 640.0_c_float .and. &
                ctx%display_size(2) == 480.0_c_float
   if (.not. offsets_ok) write(output_unit, '(A)') 'figure_test_ui_window: the context or IO read differ from the API'
   n = rd_i32(g_raw, OG_WINDOWS)
   write(output_unit, '(A,I0,A)') 'figure_test_ui_window: Dear ImGui has ', n, ' windows at start:'
   do i = 1_int32, n
      write(output_unit, '(2A)') '  ', trim(window_name(vec_ptr(OG_WINDOWS, i)))
   enddo
   cini = INI // c_null_char
   call igLoadIniSettingsFromMemory(cini, int(len(INI), c_size_t))
   call ui_settings_load(ctx, INI)
   endsubroutine setup

   subroutine sty(name, a, b, a2, b2)
   !< A style field of Dear ImGui's against B's.
   character(len=*), intent(in)           :: name !< Field.
   real(c_float),    intent(in)           :: a    !< Dear ImGui's.
   real(c_float),    intent(in)           :: b    !< B's.
   real(c_float),    intent(in), optional :: a2   !< Dear ImGui's, y.
   real(c_float),    intent(in), optional :: b2   !< B's, y.

   if (a /= b) then
      nstyle_bad = nstyle_bad + 1_int32
      write(output_unit, '(3A,2ES16.8)') 'style: ', name, ' differs:', a, b
   endif
   if (present(a2)) then
      if (a2 /= b2) then
         nstyle_bad = nstyle_bad + 1_int32
         write(output_unit, '(3A,2ES16.8)') 'style: ', name, '.y differs:', a2, b2
      endif
   endif
   endsubroutine sty

   function imgui_text_size(text, wrap_width) result(text_size)
   !< B's text measurement in this test: Dear ImGui's `CalcTextSize(text, NULL, false, wrap_width)`.
   character(len=*), intent(in) :: text         !< Text.
   real(c_float),    intent(in) :: wrap_width   !< Wrap width.
   real(c_float)                :: text_size(2) !< Size.
   character(kind=c_char, len=512) :: buf       !< C string.
   type(im_vec2)                :: v            !< Size.
   integer(int32)               :: n            !< Length.

   n = min(len(text), 511)
   buf(1:n) = text(1:n)
   buf(n + 1:n + 1) = c_null_char
   v = igCalcTextSize(buf, c_null_ptr, .false._c_bool, wrap_width)
   text_size = [v%x, v%y]
   endfunction imgui_text_size

   ! events

   subroutine e_pos(x, y)
   !< A mouse move to both.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call ImGuiIO_AddMousePosEvent(io_ptr, x, y)
   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_btn(b, down)
   !< A button event to both.
   integer(int32), intent(in) :: b    !< Button.
   logical,        intent(in) :: down !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, int(b, c_int), logical(down, c_bool))
   call io_add_mouse_button(ctx%io, b, down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel event to both.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call ImGuiIO_AddMouseWheelEvent(io_ptr, x, y)
   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine e_wheel

   function rect_of(label) result(r)
   !< B's rect of a recorded item (zeros if never recorded).
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   endfunction rect_of

   function wnd(name) result(w)
   !< B's window of a name.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   if (w == 0_int32) error stop 'figure_test_ui_window: a window of the script is missing'
   endfunction wnd

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: r(4) !< Rect.
   integer(int32)             :: w    !< Window.
   real(c_float)              :: m(2) !< Mouse.

   m = ctx%io%mouse_pos
   select case (f)
   case (6) ! hover OK, click it
      r = rect_of('OK##a')
      call e_pos(0.5_c_float * (r(1) + r(3)), 0.5_c_float * (r(2) + r(4)))
   case (8)
      call e_btn(0, .true.)
   case (10)
      call e_btn(0, .false.)
   case (12) ! drag Alpha's title bar
      w = wnd('Alpha')
      call e_pos(ctx%windows(w)%pos(1) + 60.0_c_float, ctx%windows(w)%pos(2) + 6.0_c_float)
   case (14)
      call e_btn(0, .true.)
   case (16, 18, 20)
      call e_pos(m(1) + 20.0_c_float, m(2) + 15.0_c_float)
   case (22)
      call e_btn(0, .false.)
   case (24) ! resize Alpha by its bottom-right grip
      w = wnd('Alpha')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 3.0_c_float, &
                 ctx%windows(w)%pos(2) + ctx%windows(w)%size(2) - 3.0_c_float)
   case (26)
      call e_btn(0, .true.)
   case (28, 30)
      call e_pos(m(1) + 30.0_c_float, m(2) + 25.0_c_float)
   case (32)
      call e_btn(0, .false.)
   case (34) ! resize Alpha by its right border
      w = wnd('Alpha')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) + 1.0_c_float, &
                 ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%size(2))
   case (36)
      call e_btn(0, .true.)
   case (38)
      call e_pos(m(1) + 25.0_c_float, m(2) + 3.0_c_float)
   case (40)
      call e_btn(0, .false.)
   case (42) ! wheel over Alpha's contents
      w = wnd('Alpha')
      call e_pos(ctx%windows(w)%pos(1) + 0.5_c_float * ctx%windows(w)%size(1), &
                 ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%size(2))
   case (44)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (46)
      call e_wheel(0.0_c_float, -2.0_c_float)
   case (48)
      call e_wheel(0.0_c_float, 1.0_c_float)
   case (50) ! drag Alpha's vertical scrollbar
      w = wnd('Alpha')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 0.5_c_float * ctx%style%scrollbar_size, &
                 ctx%windows(w)%inner_rect(2) + 10.0_c_float)
   case (52)
      call e_btn(0, .true.)
   case (54, 56)
      call e_pos(m(1), m(2) + 20.0_c_float)
   case (58)
      call e_btn(0, .false.)
   case (60) ! wheel over Beta's first child
      r = rect_of('kid1')
      call e_pos(0.5_c_float * (r(1) + r(3)), 0.5_c_float * (r(2) + r(4)))
   case (62, 63)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (64) ! click Beta's empty space: focus, front
      w = wnd('Beta')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 30.0_c_float, ctx%windows(w)%pos(2) + 30.0_c_float)
   case (65)
      call e_btn(0, .true.)
   case (67)
      call e_btn(0, .false.)
   case (72, 80) ! double clicks on Alpha's title bar: collapse, expand
      w = wnd('Alpha')
      call e_pos(ctx%windows(w)%pos(1) + 90.0_c_float, ctx%windows(w)%pos(2) + 6.0_c_float)
      call e_btn(0, .true.)
   case (73, 75, 81, 83)
      call e_btn(0, .false.)
   case (74, 82)
      call e_btn(0, .true.)
   case (86) ! Epsilon's close button
      r = rect_of('Epsilon#CLOSE')
      call e_pos(0.5_c_float * (r(1) + r(3)), 0.5_c_float * (r(2) + r(4)))
   case (87)
      call e_btn(0, .true.)
   case (89)
      call e_btn(0, .false.)
   case (91) ! a click in the void
      call e_pos(625.0_c_float, 8.0_c_float)
   case (92)
      call e_btn(0, .true.)
   case (93)
      call e_btn(0, .false.)
   case (95) ! a horizontal wheel over Delta
      w = wnd('Delta')
      call e_pos(ctx%windows(w)%pos(1) + 40.0_c_float, ctx%windows(w)%pos(2) + 40.0_c_float)
   case (97, 98)
      call e_wheel(-1.0_c_float, 0.0_c_float)
   case (100) ! Alpha's collapse button
      w = wnd('Alpha')
      call e_pos(ctx%windows(w)%pos(1) + ctx%style%frame_padding(1) + 0.5_c_float * ctx%font_size + &
                 ctx%windows(w)%window_border_size, ctx%windows(w)%pos(2) + ctx%style%frame_padding(2) + &
                 0.5_c_float * ctx%font_size)
   case (102)
      call e_btn(0, .true.)
   case (104)
      call e_btn(0, .false.)
   case (106) ! hover Zeta
      w = wnd('Zeta')
      call e_pos(ctx%windows(w)%pos(1) + 20.0_c_float, ctx%windows(w)%pos(2) + 40.0_c_float)
   case (108) ! click Delta's button
      r = rect_of('Delta button')
      call e_pos(0.5_c_float * (r(1) + r(3)), 0.5_c_float * (r(2) + r(4)))
   case (109, 114)
      call e_btn(0, .true.)
   case (111, 118)
      call e_btn(0, .false.)
   case (113) ! press Gamma's button, leave it held, come back, release inside
      r = rect_of('Gamma button')
      call e_pos(0.5_c_float * (r(1) + r(3)), 0.5_c_float * (r(2) + r(4)))
   case (115)
      call e_pos(m(1) - 60.0_c_float, m(2))
   case (116)
      call e_pos(m(1) + 60.0_c_float, m(2))
   endselect
   endsubroutine inject

   ! the script, on both sides

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f       !< Frame.
   logical(c_bool)            :: vg      !< Dear ImGui's Begin result.
   logical                    :: vb      !< B's Begin result.
   integer(int32)             :: i       !< Counter.
   integer(int32)             :: fl      !< Flags.
   character(len=16)          :: lab     !< Label.

   ! Alpha: title bar, close-less, resizable, saved settings
   call igSetNextWindowPos(im_vec2(30.0_c_float, 30.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 30.0_c_float, 30.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(250.0_c_float, 220.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 250.0_c_float, 220.0_c_float, ImGuiCond_FirstUseEver)
   call both_begin('Alpha', ImGuiWindowFlags_NoDocking, vg, vb)
   if (ui_window_rect_collapsed('Alpha')) ncollapsed = ncollapsed + 1_int32
   if (vb) then
      call both_text('Hello, layout')
      call both_button('OK##a')
      call both_same_line(0.0_c_float, -1.0_c_float)
      call both_button('Cancel')
      call igPushTextWrapPos(0.0_c_float)
      call ui_push_text_wrap_pos(ctx, 0.0_c_float)
      call both_text('A longer text that wraps at the right edge of the window, line after line.')
      call igPopTextWrapPos()
      call ui_pop_text_wrap_pos(ctx)
      call igIndent(0.0_c_float)
      call ui_indent(ctx)
      call both_button('Indented')
      call igUnindent(0.0_c_float)
      call ui_unindent(ctx)
      call igBeginGroup()
      call ui_begin_group(ctx)
      call both_button('G1')
      call both_button('G2', 60.0_c_float, 0.0_c_float)
      call igEndGroup()
      call ui_end_group(ctx)
      call both_item('group')
      call both_same_line(0.0_c_float, 12.0_c_float)
      call both_button('after group')
      call both_dummy(100.0_c_float, 20.0_c_float)
      call igSpacing()
      call ui_spacing(ctx)
      call igNewLine()
      call ui_new_line(ctx)
      call both_cursor('new line')
      call igPushItemWidth(-50.0_c_float)
      call ui_push_item_width(ctx, -50.0_c_float)
      call cmp_r('CalcItemWidth (push -50)', igCalcItemWidth(), ui_calc_item_width(ctx))
      call igSetNextItemWidth(80.0_c_float)
      call ui_set_next_item_width(ctx, 80.0_c_float)
      call cmp_r('CalcItemWidth (next 80)', igCalcItemWidth(), ui_calc_item_width(ctx))
      call igPushMultiItemsWidths(3_c_int, 200.0_c_float)
      call ui_push_multi_items_widths(ctx, 3_int32, 200.0_c_float)
      do i = 1_int32, 3_int32
         call cmp_r('CalcItemWidth (multi)', igCalcItemWidth(), ui_calc_item_width(ctx))
         call igPopItemWidth()
         call ui_pop_item_width(ctx)
      enddo
      call igPopItemWidth()
      call ui_pop_item_width(ctx)
      call igAlignTextToFramePadding()
      call ui_align_text_to_frame_padding(ctx)
      call both_text('Aligned:')
      call both_same_line(0.0_c_float, -1.0_c_float)
      call both_invisible('inv', 120.0_c_float, 30.0_c_float)
      do i = 1_int32, 12_int32
         write(lab, '(A,I0)') 'Row ', i
         call both_button(trim(lab), -1.0_c_float, 0.0_c_float)
         if (i == 6_int32 .and. (f == 47_int32 .or. f == 108_int32)) then
            call igSetScrollHereY(0.5_c_float)
            call ui_set_scroll_here_y(ctx, 0.5_c_float)
         endif
      enddo
      call both_same_line(150.0_c_float, -1.0_c_float)
      call both_text('right')
      call both_cursor('end of Alpha')
      if (ctx%windows(ctx%current_window)%scroll(2) > 0.0_c_float) nscroll = nscroll + 1_int32
   endif
   call both_end('Alpha')
   ! Beta: horizontal scrollbar, no settings, children
   call igSetNextWindowPos(im_vec2(300.0_c_float, 40.0_c_float), ImGuiCond_Appearing, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 300.0_c_float, 40.0_c_float, ImGuiCond_Appearing)
   call igSetNextWindowSize(im_vec2(300.0_c_float, 210.0_c_float), ImGuiCond_Appearing)
   call ui_set_next_window_size(ctx, 300.0_c_float, 210.0_c_float, ImGuiCond_Appearing)
   fl = ior(ior(ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_NoSavedSettings), &
            ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_MenuBar))
   call both_begin('Beta', fl, vg, vb)
   if (vb) then
      call both_text('Children:')
      call both_begin_child('kid1', 0.0_c_float, 80.0_c_float, ImGuiChildFlags_Borders, 0_int32)
      if (ctx%windows(ctx%current_window)%scroll(2) > 0.0_c_float) nscroll = nscroll + 1_int32
      do i = 1_int32, 8_int32
         write(lab, '(A,I0)') 'Item ', i
         call both_button(trim(lab))
      enddo
      call both_end_child('kid1')
      call both_begin_child('kid2', 200.0_c_float, 0.0_c_float, &
                            ior(ImGuiChildFlags_AutoResizeY, ImGuiChildFlags_AlwaysUseWindowPadding), 0_int32)
      call both_button('k2 a')
      call both_same_line(0.0_c_float, -1.0_c_float)
      call both_button('k2 b')
      if (f > 30_int32) call both_text('k2 later')
      call both_end_child('kid2')
      call both_dummy(520.0_c_float, 10.0_c_float)
      call both_begin_child_id(12345_int32, 120.0_c_float, 40.0_c_float, ImGuiChildFlags_FrameStyle)
      call both_text('framed')
      call both_end_child('framed')
      call both_begin_child('log', 0.0_c_float, 60.0_c_float, ImGuiChildFlags_Borders, ImGuiWindowFlags_HorizontalScrollbar)
      call both_dummy(400.0_c_float, 90.0_c_float)
      call both_end_child('log')
   endif
   call both_end('Beta')
   ! Gamma: auto-resized, placed by a pivot
   call igSetNextWindowPos(im_vec2(630.0_c_float, 470.0_c_float), ImGuiCond_Always, im_vec2(1.0_c_float, 1.0_c_float))
   call ui_set_next_window_pos(ctx, 630.0_c_float, 470.0_c_float, ImGuiCond_Always, 1.0_c_float, 1.0_c_float)
   fl = ior(ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings), &
            ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoFocusOnAppearing))
   call both_begin('Gamma', fl, vg, vb)
   if (vb) then
      call both_text('Auto-resized')
      call both_button('Gamma button')
      if (f > 40_int32) call both_text('a wider line after frame 40')
   endif
   call both_end('Gamma')
   ! Delta: no title bar, fixed, explicit contents size, constraints, background alpha
   call igSetNextWindowPos(im_vec2(20.0_c_float, 300.0_c_float), ImGuiCond_Always, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 20.0_c_float, 300.0_c_float, ImGuiCond_Always)
   call igSetNextWindowSize(im_vec2(220.0_c_float, 140.0_c_float), ImGuiCond_Always)
   call ui_set_next_window_size(ctx, 220.0_c_float, 140.0_c_float, ImGuiCond_Always)
   call igSetNextWindowSizeConstraints(im_vec2(150.0_c_float, 0.0_c_float), im_vec2(200.0_c_float, 400.0_c_float), &
                                       c_null_funptr, c_null_ptr)
   call ui_set_next_window_size_constraints(ctx, 150.0_c_float, 0.0_c_float, 200.0_c_float, 400.0_c_float)
   call igSetNextWindowContentSize(im_vec2(400.0_c_float, 300.0_c_float))
   call ui_set_next_window_content_size(ctx, 400.0_c_float, 300.0_c_float)
   call igSetNextWindowBgAlpha(0.5_c_float)
   call ui_set_next_window_bg_alpha(ctx, 0.5_c_float)
   fl = ior(ior(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize), &
            ior(ior(ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoDocking), ImGuiWindowFlags_HorizontalScrollbar))
   call both_begin('Delta', fl, vg, vb)
   if (vb) then
      call both_text('Explicit contents')
      call both_button('Delta button')
      if (f == 20_int32) then
         call igSetScrollY_Float(25.0_c_float)
         call ui_set_scroll_y(ctx, 25.0_c_float)
      endif
      if (f == 104_int32) then
         call igSetScrollX_Float(0.0_c_float)
         call ui_set_scroll_x(ctx, 0.0_c_float)
         call igSetScrollFromPosY_Float(70.0_c_float, 0.5_c_float)
         call ui_set_scroll_from_pos_y(ctx, 70.0_c_float, 0.5_c_float)
      endif
      if (ctx%windows(ctx%current_window)%scroll(1) > 0.0_c_float) nscroll = nscroll + 1_int32
   endif
   call both_end('Delta')
   ! Epsilon: appears at frame 69, a close button
   if (f >= 69_int32 .and. eps_open_b) then
      call igSetNextWindowPos(im_vec2(150.0_c_float, 150.0_c_float), ImGuiCond_Appearing, im_vec2(0.0_c_float, 0.0_c_float))
      call ui_set_next_window_pos(ctx, 150.0_c_float, 150.0_c_float, ImGuiCond_Appearing)
      vg = igBegin('Epsilon' // c_null_char, c_loc(eps_open_g), int(ImGuiWindowFlags_NoDocking, c_int))
      vb = ui_begin(ctx, 'Epsilon', ImGuiWindowFlags_NoDocking, eps_open_b)
      call check_begin('Epsilon', vg, vb)
      call record('Epsilon#CLOSE', close_rect())
      if (vb) call both_button('Epsilon button')
      call both_end('Epsilon')
      call cmp_l('Epsilon open', logical(eps_open_g), eps_open_b)
   endif
   ! Zeta: its position and size from the ini settings, shown from frame 100; collapsed and expanded by the API,
   ! focused by the API
   if (f >= 100_int32) then
      if (f == 110_int32 .or. f == 113_int32) then
         call igSetNextWindowCollapsed(logical(f == 110_int32, c_bool), ImGuiCond_Always)
         call ui_set_next_window_collapsed(ctx, f == 110_int32, ImGuiCond_Always)
      endif
      if (f == 120_int32) then
         call igSetNextWindowFocus()
         call ui_set_next_window_focus(ctx)
      endif
      call both_begin('Zeta', ImGuiWindowFlags_NoDocking, vg, vb)
      if (vb) call both_text('From the settings')
      call both_end('Zeta')
   endif
   endsubroutine script

   function ui_window_rect_collapsed(name) result(c)
   !< B's window is collapsed.
   character(len=*), intent(in) :: name !< Name.
   logical                      :: c    !< Collapsed.

   c = ctx%windows(wnd(name))%collapsed
   endfunction ui_window_rect_collapsed

   function close_rect() result(r)
   !< The close button's rect of the current window (B), as `CloseButton` places it.
   real(c_float)  :: r(4) !< Rect.
   real(c_float)  :: x1   !< Title bar's right inside the border.
   integer(int32) :: w    !< Window.

   w = ctx%current_window
   x1 = ctx%windows(w)%pos(1) + ctx%windows(w)%size_full(1) - ctx%windows(w)%window_border_size
   r(1) = x1 - ctx%style%frame_padding(1) - ctx%font_size
   r(2) = ctx%windows(w)%pos(2) + ctx%style%frame_padding(2)
   r(3) = r(1) + ctx%font_size
   r(4) = r(2) + ctx%font_size
   endfunction close_rect

   subroutine record(label, r)
   !< Keep B's rect of an item by label (the script aims the mouse at it).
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

   subroutine both_begin(name, flags, vg, vb)
   !< Begin on both sides, the windows compared.
   character(len=*), intent(in)  :: name  !< Name.
   integer(int32),   intent(in)  :: flags !< Flags.
   logical(c_bool),  intent(out) :: vg    !< Dear ImGui's result.
   logical,          intent(out) :: vb    !< B's result.

   vg = igBegin(name // c_null_char, c_null_ptr, int(flags, c_int))
   vb = ui_begin(ctx, name, flags)
   call check_begin(name, vg, vb)
   endsubroutine both_begin

   subroutine check_begin(name, vg, vb)
   !< After a Begin: the result, the last item (the title bar) and the window.
   character(len=*), intent(in) :: name !< Name.
   logical(c_bool),  intent(in) :: vg   !< Dear ImGui's result.
   logical,          intent(in) :: vb   !< B's result.

   call cmp_l(name // ' Begin result', logical(vg), vb)
   call cmp_i(name // ' last item ID (title bar)', rd_i32(g_raw, OG_LAST_ID), ctx%last_item_id)
   call cmp_i(name // ' last item status', rd_i32(g_raw, OG_LAST_STATUS), ctx%last_item_status)
   call check_window(name // ' at Begin', ctx%current_window)
   endsubroutine check_begin

   subroutine both_end(name)
   !< End on both sides, the window compared before.
   character(len=*), intent(in) :: name !< Name.

   call check_window(name // ' at End', ctx%current_window)
   call igEnd()
   call ui_end(ctx)
   call cmp_i(name // ' last item ID after End', rd_i32(g_raw, OG_LAST_ID), ctx%last_item_id)
   endsubroutine both_end

   subroutine both_begin_child(str_id, sx, sy, child_flags, window_flags)
   !< BeginChild(str_id, ...) on both sides.
   character(len=*), intent(in) :: str_id       !< Identifier.
   real(c_float),    intent(in) :: sx           !< Width.
   real(c_float),    intent(in) :: sy           !< Height.
   integer(int32),   intent(in) :: child_flags  !< Child flags.
   integer(int32),   intent(in) :: window_flags !< Window flags.
   logical(c_bool)              :: vg           !< Dear ImGui's result.
   logical                      :: vb           !< B's result.

   vg = igBeginChild_Str(str_id // c_null_char, im_vec2(sx, sy), int(child_flags, c_int), int(window_flags, c_int))
   vb = ui_begin_child(ctx, str_id, sx, sy, child_flags, window_flags)
   call cmp_l(str_id // ' BeginChild result', logical(vg), vb)
   call check_window(str_id // ' at BeginChild', ctx%current_window)
   call record(str_id, ui_window_rect(ctx%windows(ctx%current_window)))
   endsubroutine both_begin_child

   subroutine both_begin_child_id(id, sx, sy, child_flags)
   !< BeginChild(ImGuiID, ...) on both sides.
   integer(int32), intent(in) :: id          !< ID.
   real(c_float),  intent(in) :: sx          !< Width.
   real(c_float),  intent(in) :: sy          !< Height.
   integer(int32), intent(in) :: child_flags !< Child flags.
   logical(c_bool)            :: vg          !< Dear ImGui's result.
   logical                    :: vb          !< B's result.

   vg = igBeginChild_ID(int(id, c_int), im_vec2(sx, sy), int(child_flags, c_int), 0_c_int)
   vb = ui_begin_child_id(ctx, id, sx, sy, child_flags)
   call cmp_l('child by ID BeginChild result', logical(vg), vb)
   call check_window('child by ID at BeginChild', ctx%current_window)
   endsubroutine both_begin_child_id

   subroutine both_end_child(name)
   !< EndChild on both sides, the child as an item.
   character(len=*), intent(in) :: name !< Label.

   call check_window(name // ' at EndChild', ctx%current_window)
   call igEndChild()
   call ui_end_child(ctx)
   call both_item(name // ' (child item)')
   endsubroutine both_end_child

   subroutine both_text(text)
   !< TextUnformatted on both sides (B: `ui_text_item`).
   character(len=*), intent(in) :: text !< Text.

   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text_item(ctx, text)
   call both_item(text)
   endsubroutine both_text

   subroutine both_button(label, sx, sy)
   !< Button on both sides (B: `ButtonEx`'s logic over B's primitives).
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: sx    !< Width.
   real(c_float),    intent(in), optional :: sy    !< Height.
   real(c_float)                          :: s(2)  !< Size asked.
   logical(c_bool)                        :: pg    !< Dear ImGui's result.
   logical                                :: pb    !< B's result.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   pg = igButton(label // c_null_char, im_vec2(s(1), s(2)))
   pb = b_button(label, s(1), s(2))
   call cmp_l(label // ' pressed', logical(pg), pb)
   if (pb) npressed = npressed + 1_int32
   call both_item(label)
   endsubroutine both_button

   function b_button(label, sx, sy) result(pressed)
   !< `ButtonEx(label, size, 0)` over B's primitives (nothing drawn).
   character(len=*), intent(in) :: label   !< Label.
   real(c_float),    intent(in) :: sx      !< Width asked.
   real(c_float),    intent(in) :: sy      !< Height asked.
   logical                      :: pressed !< Pressed.
   integer(int32)               :: w       !< Window.
   integer(int32)               :: id      !< ID.
   real(c_float)                :: ls(2)   !< Label size.
   real(c_float)                :: sz(2)   !< Size.
   real(c_float)                :: bb(4)   !< Rect.
   logical                      :: hovered !< Hovered.
   logical                      :: held    !< Held.

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   id = ui_get_id(ctx, label)
   ls = ui_calc_text_size(ctx, label, hide_after_double_hash=.true.)
   sz = ui_calc_item_size(ctx, sx, sy, ls(1) + ctx%style%frame_padding(1) * 2.0_c_float, &
                          ls(2) + ctx%style%frame_padding(2) * 2.0_c_float)
   bb = [ctx%windows(w)%cursor_pos(1), ctx%windows(w)%cursor_pos(2), &
         ctx%windows(w)%cursor_pos(1) + sz(1), ctx%windows(w)%cursor_pos(2) + sz(2)]
   call ui_item_size(ctx, sz(1), sz(2), ctx%style%frame_padding(2))
   if (.not. ui_item_add(ctx, bb, id)) return
   pressed = ui_button_behavior(ctx, bb, id, hovered, held)
   endfunction b_button

   subroutine both_invisible(label, sx, sy)
   !< InvisibleButton on both sides.
   character(len=*), intent(in) :: label !< Identifier.
   real(c_float),    intent(in) :: sx    !< Width.
   real(c_float),    intent(in) :: sy    !< Height.
   logical(c_bool)              :: pg    !< Dear ImGui's result.
   logical                      :: pb    !< B's result.

   pg = igInvisibleButton(label // c_null_char, im_vec2(sx, sy), 0_c_int)
   pb = ui_invisible_button(ctx, label, sx, sy)
   call cmp_l(label // ' pressed', logical(pg), pb)
   call both_item(label)
   endsubroutine both_invisible

   subroutine both_dummy(sx, sy)
   !< Dummy on both sides.
   real(c_float), intent(in) :: sx !< Width.
   real(c_float), intent(in) :: sy !< Height.

   call igDummy(im_vec2(sx, sy))
   call ui_dummy(ctx, sx, sy)
   call both_item('dummy')
   endsubroutine both_dummy

   subroutine both_same_line(offset, spacing)
   !< SameLine on both sides.
   real(c_float), intent(in) :: offset  !< Offset.
   real(c_float), intent(in) :: spacing !< Spacing.

   call igSameLine(offset, spacing)
   call ui_same_line(ctx, offset, spacing)
   call both_cursor('same line')
   endsubroutine both_same_line

   subroutine both_item(label)
   !< After an item: its rect, ID, status, hovered and active state, the hovered and active IDs, the cursor.
   character(len=*), intent(in) :: label !< Label.
   type(im_vec2)                :: a     !< Dear ImGui's corner.
   real(c_float)                :: b(2)  !< B's corner.
   logical                      :: hg    !< Dear ImGui's IsItemHovered.
   logical                      :: hb    !< B's.

   a = igGetItemRectMin()
   b = ui_get_item_rect_min(ctx)
   call cmp_r(label // ' rect min x', a%x, b(1))
   call cmp_r(label // ' rect min y', a%y, b(2))
   a = igGetItemRectMax()
   b = ui_get_item_rect_max(ctx)
   call cmp_r(label // ' rect max x', a%x, b(1))
   call cmp_r(label // ' rect max y', a%y, b(2))
   call cmp_i(label // ' item ID', rd_i32(g_raw, OG_LAST_ID), ctx%last_item_id)
   call cmp_i(label // ' item flags', rd_i32(g_raw, OG_LAST_FLAGS), ctx%last_item_flags)
   call cmp_i(label // ' item status', rd_i32(g_raw, OG_LAST_STATUS), ctx%last_item_status)
   hg = logical(igIsItemHovered(0_c_int))
   hb = ui_is_item_hovered(ctx)
   call cmp_l(label // ' IsItemHovered', hg, hb)
   if (hb) nhovered = nhovered + 1_int32
   call cmp_l(label // ' IsItemHovered(AllowWhenBlocked)', logical(igIsItemHovered(128_c_int)), ui_is_item_hovered(ctx, 128_int32))
   call cmp_l(label // ' IsItemActive', logical(igIsItemActive()), ui_is_item_active(ctx))
   if (ui_is_item_active(ctx)) nactive = nactive + 1_int32
   call cmp_l(label // ' IsWindowHovered', logical(igIsWindowHovered(0_c_int)), ui_is_window_hovered(ctx))
   call cmp_l(label // ' IsWindowHovered(ChildWindows)', logical(igIsWindowHovered(ImGuiHoveredFlags_ChildWindows)), &
              ui_is_window_hovered(ctx, ImGuiHoveredFlags_ChildWindows))
   call cmp_i(label // ' hovered ID', rd_i32(g_raw, OG_HOVERED_ID), ctx%hovered_id)
   call cmp_i(label // ' active ID', rd_i32(g_raw, OG_ACTIVE_ID), ctx%active_id)
   call record(label, ctx%last_item_rect)
   call both_cursor(label)
   endsubroutine both_item

   subroutine both_cursor(label)
   !< The current window's layout cursor.
   character(len=*), intent(in) :: label !< Label.
   type(c_ptr)                  :: p     !< Dear ImGui's window.
   integer(c_int8_t), pointer   :: wb(:) !< Its bytes.

   p = igGetCurrentWindow()
   call c_f_pointer(p, wb, [WIN_SIZE])
   associate(win => ctx%windows(ctx%current_window))
   call cmp_v(label // ' CursorPos', wb, OW_CURSOR, win%cursor_pos)
   call cmp_v(label // ' CursorPosPrevLine', wb, OW_CURSOR_PREV, win%cursor_pos_prev_line)
   call cmp_v(label // ' CursorMaxPos', wb, OW_CURSOR_MAX, win%cursor_max_pos)
   call cmp_v(label // ' CurrLineSize', wb, OW_CURR_LINE, win%curr_line_size)
   call cmp_v(label // ' PrevLineSize', wb, OW_PREV_LINE, win%prev_line_size)
   call cmp_r(label // ' CurrLineTextBaseOffset', rd_f32(wb, OW_CURR_BASE), win%curr_line_text_base_offset)
   call cmp_r(label // ' PrevLineTextBaseOffset', rd_f32(wb, OW_PREV_BASE), win%prev_line_text_base_offset)
   call cmp_l(label // ' IsSameLine', rd_bool(wb, OW_SAME_LINE), win%is_same_line)
   call cmp_r(label // ' Indent', rd_f32(wb, OW_INDENT), win%indent)
   call cmp_r(label // ' GroupOffset', rd_f32(wb, OW_GROUP_OFFSET), win%group_offset)
   call cmp_r(label // ' ItemWidth', rd_f32(wb, OW_ITEM_WIDTH), win%item_width)
   call cmp_r(label // ' TextWrapPos', rd_f32(wb, OW_WRAP), win%text_wrap_pos)
   endassociate
   endsubroutine both_cursor

   subroutine check_window(label, w)
   !< A window, all its compared fields.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: w     !< B's window.
   type(c_ptr)                  :: p     !< Dear ImGui's window.
   integer(c_int8_t), pointer   :: wb(:) !< Its bytes.

   p = igFindWindowByName(ctx%windows(w)%name // c_null_char)
   if (.not. c_associated(p)) then
      call cmp_l(label // ' exists in Dear ImGui', .false., .true.)
      return
   endif
   call cmp_l(label // ' is the current window', c_associated(p, igGetCurrentWindow()), .true.)
   call c_f_pointer(p, wb, [WIN_SIZE])
   associate(win => ctx%windows(w))
   call cmp_i(label // ' ID', rd_i32(wb, OW_ID), win%id)
   call cmp_i(label // ' Flags', rd_i32(wb, OW_FLAGS), win%flags)
   call cmp_i(label // ' ChildFlags', rd_i32(wb, OW_CHILD_FLAGS), win%child_flags)
   call cmp_i(label // ' MoveId', rd_i32(wb, OW_MOVE_ID), win%move_id)
   call cmp_i(label // ' ChildId', rd_i32(wb, OW_CHILD_ID), win%child_id)
   call cmp_v(label // ' Pos', wb, OW_POS, win%pos)
   call cmp_v(label // ' Size', wb, OW_SIZE, win%size)
   call cmp_v(label // ' SizeFull', wb, OW_SIZE_FULL, win%size_full)
   call cmp_v(label // ' ContentSize', wb, OW_CONTENT, win%content_size)
   call cmp_v(label // ' ContentSizeIdeal', wb, OW_CONTENT_IDEAL, win%content_size_ideal)
   call cmp_v(label // ' ContentSizeExplicit', wb, OW_CONTENT_EXPLICIT, win%content_size_explicit)
   call cmp_v(label // ' WindowPadding', wb, OW_PADDING, win%window_padding)
   call cmp_r(label // ' WindowRounding', rd_f32(wb, OW_ROUNDING), win%window_rounding)
   call cmp_r(label // ' WindowBorderSize', rd_f32(wb, OW_BORDER), win%window_border_size)
   call cmp_r(label // ' TitleBarHeight', rd_f32(wb, OW_TITLE_H), win%title_bar_height)
   call cmp_r(label // ' MenuBarHeight', rd_f32(wb, OW_MENU_H), win%menu_bar_height)
   call cmp_r(label // ' DecoOuterSizeX1', rd_f32(wb, OW_DECO_X1), win%deco_outer_x1)
   call cmp_r(label // ' DecoOuterSizeY1', rd_f32(wb, OW_DECO_Y1), win%deco_outer_y1)
   call cmp_r(label // ' DecoOuterSizeX2', rd_f32(wb, OW_DECO_X2), win%deco_outer_x2)
   call cmp_r(label // ' DecoOuterSizeY2', rd_f32(wb, OW_DECO_Y2), win%deco_outer_y2)
   call cmp_v(label // ' Scroll', wb, OW_SCROLL, win%scroll)
   call cmp_v(label // ' ScrollMax', wb, OW_SCROLL_MAX, win%scroll_max)
   call cmp_v(label // ' ScrollbarSizes', wb, OW_SB_SIZES, win%scrollbar_sizes)
   call cmp_l(label // ' ScrollbarX', rd_bool(wb, OW_SB_X), win%scrollbar_x)
   call cmp_l(label // ' ScrollbarY', rd_bool(wb, OW_SB_Y), win%scrollbar_y)
   call cmp_l(label // ' Active', rd_bool(wb, OW_ACTIVE), win%active)
   call cmp_l(label // ' WasActive', rd_bool(wb, OW_WAS_ACTIVE), win%was_active)
   call cmp_l(label // ' Collapsed', rd_bool(wb, OW_COLLAPSED), win%collapsed)
   call cmp_l(label // ' SkipItems', rd_bool(wb, OW_SKIP), win%skip_items)
   call cmp_l(label // ' Appearing', rd_bool(wb, OW_APPEARING), win%appearing)
   call cmp_l(label // ' Hidden', rd_bool(wb, OW_HIDDEN), win%hidden)
   call cmp_i(label // ' ResizeBorderHovered', rd_i8(wb, OW_BORDER_HOV), win%resize_border_hovered)
   call cmp_i(label // ' ResizeBorderHeld', rd_i8(wb, OW_BORDER_HELD), win%resize_border_held)
   call cmp_i(label // ' BeginCount', int(rd_i16(wb, OW_BEGIN_COUNT), int32), win%begin_count)
   call cmp_i(label // ' BeginOrderWithinParent', int(rd_i16(wb, OW_ORDER_PARENT), int32), win%begin_order_within_parent)
   if (win%focus_order > 0_int32) & ! a window outside the focus order: 0 or -1 in Dear ImGui, not compared
      call cmp_i(label // ' FocusOrder', int(rd_i16(wb, OW_FOCUS_ORDER), int32), win%focus_order - 1_int32)
   call cmp_i(label // ' AutoFitFramesX', rd_i8(wb, OW_FIT_X), win%auto_fit_frames_x)
   call cmp_i(label // ' AutoFitFramesY', rd_i8(wb, OW_FIT_Y), win%auto_fit_frames_y)
   call cmp_rect(label // ' OuterRectClipped', wb, OW_OUTER_CLIPPED, win%outer_rect_clipped)
   call cmp_rect(label // ' InnerRect', wb, OW_INNER, win%inner_rect)
   call cmp_rect(label // ' InnerClipRect', wb, OW_INNER_CLIP, win%inner_clip_rect)
   call cmp_rect(label // ' WorkRect', wb, OW_WORK, win%work_rect)
   call cmp_rect(label // ' ClipRect', wb, OW_CLIP, win%clip_rect)
   call cmp_rect(label // ' ContentRegionRect', wb, OW_CONTENT_REGION, win%content_region_rect)
   call cmp_r(label // ' FontRefSize', rd_f32(wb, OW_FONT_REF), win%font_ref_size)
   call cmp_i(label // ' NavLastIds[0]', rd_i32(wb, OW_NAV_LAST_IDS), win%nav_last_ids(0))
   call cmp_i(label // ' NavLastIds[1]', rd_i32(wb, OW_NAV_LAST_IDS + 4_int32), win%nav_last_ids(1))
   call cmp_i(label // ' NavLayersActiveMask', int(rd_i16(wb, OW_NAV_MASK), int32), win%nav_layers_active_mask)
   call cmp_v(label // ' CursorStartPos', wb, OW_CURSOR_START, win%cursor_start_pos)
   call cmp_r(label // ' ItemWidthDefault', rd_f32(wb, OW_ITEM_WIDTH_DEF), win%item_width_default)
   endassociate
   call both_cursor(label)
   endsubroutine check_window

   subroutine check_context(label)
   !< The context's state: windows (hovered, moving, wheeling, focused, active), IDs, owners, orders.
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: n     !< Windows.
   integer(int32)               :: i     !< Counter.
   integer(int32)               :: k     !< B's windows listed.
   character(len=128)           :: lab   !< Label.

   call cmp_s(label // ' HoveredWindow', window_name(ptr_at(g_raw, OG_HOVERED_W)), b_name(ctx%hovered_window))
   call cmp_s(label // ' HoveredWindowUnderMovingWindow', window_name(ptr_at(g_raw, OG_HOVERED_UNDER)), &
              b_name(ctx%hovered_window_under_moving))
   call cmp_s(label // ' MovingWindow', window_name(ptr_at(g_raw, OG_MOVING)), b_name(ctx%moving_window))
   call cmp_s(label // ' WheelingWindow', window_name(ptr_at(g_raw, OG_WHEELING)), b_name(ctx%wheeling_window))
   if (f > 1_int32) & ! frame 1: B's fallback window just created, focused until the end of the frame
      call cmp_s(label // ' NavWindow', window_name(ptr_at(g_raw, OG_NAV_WINDOW)), b_name(ctx%nav_window))
   call cmp_s(label // ' ActiveIdWindow', window_name(ptr_at(g_raw, OG_ACTIVE_WINDOW)), b_name(ctx%active_id_window))
   call cmp_i(label // ' ActiveId', rd_i32(g_raw, OG_ACTIVE_ID), ctx%active_id)
   call cmp_i(label // ' ActiveIdIsAlive', rd_i32(g_raw, OG_ACTIVE_ALIVE), ctx%active_id_is_alive)
   call cmp_i(label // ' ActiveIdPreviousFrame', rd_i32(g_raw, OG_ACTIVE_PREV), ctx%active_id_previous_frame)
   call cmp_l(label // ' ActiveIdIsJustActivated', rd_bool(g_raw, OG_ACTIVE_JUST), ctx%active_id_is_just_activated)
   call cmp_i(label // ' ActiveIdMouseButton', rd_i8(g_raw, OG_ACTIVE_BUTTON), ctx%active_id_mouse_button)
   if (ctx%active_id /= 0_int32) then
      call cmp_i(label // ' ActiveIdSource', rd_i32(g_raw, OG_ACTIVE_SOURCE), ctx%active_id_source)
      call cmp_r(label // ' ActiveIdClickOffset.x', rd_f32(g_raw, OG_CLICK_OFFSET), ctx%active_id_click_offset(1))
      call cmp_r(label // ' ActiveIdClickOffset.y', rd_f32(g_raw, OG_CLICK_OFFSET + 4_int32), ctx%active_id_click_offset(2))
   endif
   call cmp_i(label // ' HoveredId', rd_i32(g_raw, OG_HOVERED_ID), ctx%hovered_id)
   call cmp_i(label // ' HoveredIdPreviousFrame', rd_i32(g_raw, OG_HOVERED_PREV), ctx%hovered_id_previous_frame)
   call cmp_r(label // ' HoveredIdTimer', rd_f32(g_raw, OG_HOVERED_TIMER), ctx%hovered_id_timer)
   call cmp_l(label // ' HoveredIdIsDisabled', rd_bool(g_raw, OG_HOVERED_DISABLED), ctx%hovered_id_is_disabled)
   call cmp_i(label // ' NavId', rd_i32(g_raw, OG_NAV_ID), ctx%nav_id)
   call cmp_i(label // ' NavLayer', rd_i32(g_raw, OG_NAV_LAYER), ctx%nav_layer)
   call cmp_i(label // ' MouseLeft OwnerCurr', rd_i32(g_raw, OWN_MOUSE_LEFT), ctx%owner_curr(1))
   call cmp_i(label // ' MouseLeft OwnerNext', rd_i32(g_raw, OWN_MOUSE_LEFT + 4_int32), ctx%owner_next(1))
   call cmp_i(label // ' MouseCursor', rd_i32(g_raw, OG_MOUSE_CURSOR), ctx%mouse_cursor)
   call cmp_r(label // ' WheelingWindowReleaseTimer', rd_f32(g_raw, OG_WHEEL_TIMER), ctx%wheeling_release_timer)
   call cmp_r(label // ' WheelingAxisAvg.x', rd_f32(g_raw, OG_WHEEL_AVG), ctx%wheeling_axis_avg(1))
   call cmp_r(label // ' WheelingAxisAvg.y', rd_f32(g_raw, OG_WHEEL_AVG + 4_int32), ctx%wheeling_axis_avg(2))
   call cmp_i(label // ' ScrollbarSeekMode', int(rd_i16(g_raw, OG_SEEK_MODE), int32), ctx%scrollbar_seek_mode)
   call cmp_r(label // ' ScrollbarClickDeltaToGrabCenter', rd_f32(g_raw, OG_SEEK_DELTA), ctx%scrollbar_click_delta)
   call cmp_r(label // ' WindowsBorderHoverPadding', rd_f32(g_raw, OG_BORDER_PAD), ctx%windows_border_hover_padding)
   ! display order and focus order, Dear ImGui's filtered to B's windows
   n = rd_i32(g_raw, OG_WINDOWS)
   k = 0_int32
   do i = 1_int32, n
      lab = window_name(vec_ptr(OG_WINDOWS, i))
      if (ui_find_window_by_name(ctx, trim(lab)) == 0_int32) cycle
      k = k + 1_int32
      if (k > ctx%n_windows) exit
      call cmp_s(label // ' display order', trim(lab), b_name(ctx%order(k)))
   enddo
   call cmp_i(label // ' windows', k, ctx%n_windows)
   n = rd_i32(g_raw, OG_FOCUS)
   k = 0_int32
   do i = 1_int32, n
      lab = window_name(vec_ptr(OG_FOCUS, i))
      if (ui_find_window_by_name(ctx, trim(lab)) == 0_int32) cycle
      k = k + 1_int32
      if (k > ctx%n_focus) exit
      call cmp_s(label // ' focus order', trim(lab), b_name(ctx%focus(k)))
   enddo
   call cmp_i(label // ' windows in the focus order', k, ctx%n_focus)
   endsubroutine check_context

   subroutine check_settings()
   !< The saved settings of the windows with settings: Dear ImGui's `[Window]` entries against B's.
   type(c_ptr)                   :: p    !< Dear ImGui's text.
   character(kind=c_char), pointer :: cs(:) !< Its characters.
   character(len=:), allocatable :: gtxt !< Dear ImGui's text.
   character(len=:), allocatable :: btxt !< B's text.
   integer(c_size_t), target     :: n    !< Its length.
   integer(int32)                :: i    !< Counter.
   character(len=*), parameter   :: NAMES(3) = ['Alpha', 'Zeta ', 'Debug'] !< Windows compared (Debug: its prefix).

   p = igSaveIniSettingsToMemory(c_loc(n))
   call c_f_pointer(p, cs, [int(n, int32)])
   allocate(character(len=int(n, int32)) :: gtxt)
   do i = 1_int32, int(n, int32)
      gtxt(i:i) = cs(i)
   enddo
   call ui_settings_save(ctx, btxt)
   nset_bad = 0_int32
   do i = 1_int32, 2_int32
      call cmp_section(trim(NAMES(i)), gtxt, btxt)
   enddo
   write(output_unit, '(A)') 'figure_test_ui_window: B settings:'
   write(output_unit, '(A)') btxt
   endsubroutine check_settings

   subroutine cmp_section(name, gtxt, btxt)
   !< One window's settings section, Dear ImGui's against B's.
   character(len=*), intent(in)  :: name !< Window name.
   character(len=*), intent(in)  :: gtxt !< Dear ImGui's text.
   character(len=*), intent(in)  :: btxt !< B's text.
   character(len=:), allocatable :: sg   !< Dear ImGui's section.
   character(len=:), allocatable :: sb   !< B's section.
   integer                       :: k    !< Date line.

   sg = section(gtxt, '[Window][' // name // ']')
   sb = section(btxt, '[Window][' // name // ']')
   k = index(sg, 'LastUsed=') ! the session date line (io.ConfigIniSettingsSaveLastUsedDate) is not B's
   if (k > 0) sg = sg(1:k - 1)
   if (sg /= sb .or. len(sg) == 0) then
      nset_bad = nset_bad + 1_int32
      write(output_unit, '(5A)') 'settings of ', name, ' differ: Dear ImGui "', sg, '"'
      write(output_unit, '(3A)') '   B "', sb, '"'
   endif
   endsubroutine cmp_section

   function section(txt, head) result(s)
   !< The lines of an ini section after its header, up to the empty line.
   character(len=*), intent(in)  :: txt  !< Text.
   character(len=*), intent(in)  :: head !< Header.
   character(len=:), allocatable :: s    !< Section.
   integer(int32)                :: a    !< Start.
   integer(int32)                :: b    !< End.

   s = ''
   a = index(txt, head // new_line('a'), kind=int32)
   if (a == 0_int32) return
   a = a + len(head, kind=int32) + 1_int32
   b = index(txt(a:), new_line('a') // new_line('a'), kind=int32)
   if (b == 0_int32) b = len(txt(a:), kind=int32)
   s = txt(a:a + b - 1_int32)
   endfunction section

   ! comparison and memory helpers

   subroutine bad(label)
   !< Count and print a difference.
   character(len=*), intent(in) :: label !< What differs.

   nbad = nbad + 1_int32
   nprint = nprint + 1_int32
   if (nprint <= 60_int32) write(output_unit, '(A,I0,2A)') 'frame ', f, ': ', label
   endsubroutine bad

   subroutine cmp_r(label, a, b)
   !< A float, bit for bit.
   character(len=*), intent(in) :: label !< Value.
   real(c_float),    intent(in) :: a     !< Dear ImGui's.
   real(c_float),    intent(in) :: b     !< B's.
   character(len=48)            :: s     !< Values.

   ncmp = ncmp + 1_int64
   if (a == b) return
   write(s, '(2ES20.11)') a, b
   call bad(label // ' Dear ImGui/B' // s)
   endsubroutine cmp_r

   subroutine cmp_v(label, wb, off, b)
   !< An ImVec2 of Dear ImGui's window against B's.
   character(len=*),  intent(in) :: label  !< Value.
   integer(c_int8_t), intent(in) :: wb(:)  !< Window bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   real(c_float),     intent(in) :: b(2)   !< B's.

   call cmp_r(label // '.x', rd_f32(wb, off), b(1))
   call cmp_r(label // '.y', rd_f32(wb, off + 4_int32), b(2))
   endsubroutine cmp_v

   subroutine cmp_rect(label, wb, off, b)
   !< An ImRect of Dear ImGui's window against B's.
   character(len=*),  intent(in) :: label !< Value.
   integer(c_int8_t), intent(in) :: wb(:) !< Window bytes.
   integer(int32),    intent(in) :: off   !< Offset.
   real(c_float),     intent(in) :: b(4)  !< B's.

   call cmp_r(label // '.Min.x', rd_f32(wb, off), b(1))
   call cmp_r(label // '.Min.y', rd_f32(wb, off + 4_int32), b(2))
   call cmp_r(label // '.Max.x', rd_f32(wb, off + 8_int32), b(3))
   call cmp_r(label // '.Max.y', rd_f32(wb, off + 12_int32), b(4))
   endsubroutine cmp_rect

   subroutine cmp_i(label, a, b)
   !< An integer.
   character(len=*), intent(in) :: label !< Value.
   integer(int32),   intent(in) :: a     !< Dear ImGui's.
   integer(int32),   intent(in) :: b     !< B's.
   character(len=32)            :: s     !< Values.

   ncmp = ncmp + 1_int64
   if (a == b) return
   write(s, '(2I14)') a, b
   call bad(label // ' Dear ImGui/B' // s)
   endsubroutine cmp_i

   subroutine cmp_l(label, a, b)
   !< A logical.
   character(len=*), intent(in) :: label !< Value.
   logical,          intent(in) :: a     !< Dear ImGui's.
   logical,          intent(in) :: b     !< B's.

   ncmp = ncmp + 1_int64
   if (a .eqv. b) return
   call bad(label // ' Dear ImGui/B ' // merge('T', 'F', a) // ' ' // merge('T', 'F', b))
   endsubroutine cmp_l

   subroutine cmp_s(label, a, b)
   !< A window name.
   character(len=*), intent(in) :: label !< Value.
   character(len=*), intent(in) :: a     !< Dear ImGui's.
   character(len=*), intent(in) :: b     !< B's.

   ncmp = ncmp + 1_int64
   if (trim(a) == trim(b)) return
   call bad(label // ' Dear ImGui/B "' // trim(a) // '" "' // trim(b) // '"')
   endsubroutine cmp_s

   function b_name(w) result(s)
   !< B's window name ('' for none).
   integer(int32), intent(in) :: w !< Window.
   character(len=128)         :: s !< Name.

   s = ''
   if (w > 0_int32) s = ctx%windows(w)%name
   endfunction b_name

   function window_name(p) result(s)
   !< Dear ImGui's window name ('' for none).
   type(c_ptr), intent(in)         :: p     !< Window.
   character(len=128)              :: s     !< Name.
   integer(c_int8_t), pointer      :: wb(:) !< Window bytes.
   character(kind=c_char), pointer :: cs(:) !< Name's characters.
   type(c_ptr)                     :: np    !< Name.
   integer(int32)                  :: i     !< Counter.

   s = ''
   if (.not. c_associated(p)) return
   call c_f_pointer(p, wb, [WIN_SIZE])
   np = ptr_at(wb, OW_NAME)
   call c_f_pointer(np, cs, [128])
   do i = 1_int32, 128_int32
      if (cs(i) == c_null_char) exit
      s(i:i) = cs(i)
   enddo
   endfunction window_name

   function vec_ptr(off, i) result(p)
   !< Element i (1-based) of an `ImVector<ImGuiWindow*>` of Dear ImGui's context.
   integer(int32), intent(in) :: off !< Offset of the vector.
   integer(int32), intent(in) :: i   !< Element.
   type(c_ptr)                :: p   !< Window.
   type(c_ptr)                :: d   !< Data.
   type(c_ptr), pointer       :: a(:) !< Elements.

   d = ptr_at(g_raw, off + 8_int32)
   call c_f_pointer(d, a, [i])
   p = a(i)
   endfunction vec_ptr

   function ptr_at(raw, off) result(p)
   !< A pointer stored at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   type(c_ptr)                   :: p      !< Pointer.

   p = transfer(raw(off + 1:off + 8), p)
   endfunction ptr_at

   function rd_f32(raw, off) result(v)
   !< A float at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   real(c_float)                 :: v      !< Value.

   v = transfer(raw(off + 1:off + 4), v)
   endfunction rd_f32

   function rd_f64(raw, off) result(v)
   !< A double at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   real(real64)                  :: v      !< Value.

   v = transfer(raw(off + 1:off + 8), v)
   endfunction rd_f64

   function rd_i32(raw, off) result(v)
   !< An int at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   integer(int32)                :: v      !< Value.

   v = transfer(raw(off + 1:off + 4), v)
   endfunction rd_i32

   function rd_i16(raw, off) result(v)
   !< A short at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   integer(c_int16_t)            :: v      !< Value.

   v = transfer(raw(off + 1:off + 2), v)
   endfunction rd_i16

   function rd_i8(raw, off) result(v)
   !< A signed char at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   integer(int32)                :: v      !< Value.

   v = int(raw(off + 1), int32)
   endfunction rd_i8

   function rd_bool(raw, off) result(v)
   !< A bool at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   logical                       :: v      !< Value.

   v = raw(off + 1) /= 0_c_int8_t
   endfunction rd_bool
endprogram figure_test_ui_window
