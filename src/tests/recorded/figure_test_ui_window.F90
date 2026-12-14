!< figure_test_ui_window, the Fortran core's windows and layout (figure_ui_window, figure_ui_layout), recorded.
program figure_test_ui_window
!< figure_test_ui_window, the Fortran core's windows and layout (figure_ui_window, figure_ui_layout), recorded.
!<
!< szaghi/figure#15 P17-P18, P27 (K12): implementation B's windows and layout, checked against the values recorded from
!< B where it equalled Dear ImGui's (figure_test_expect; Dear ImGui's internals were read at the offsets of its
!< `ImGuiWindow`/`ImGuiContext`, 1.93). A headless application gives the font; B's context (figure_test_b_ui's setup,
!< a 640 x 480 display, the application's frame count and time) runs NF frames: before each frame scripted mouse
!< events are queued, then the same sequence of calls is made: windows (`Begin` with the flags FIGURE uses: title bar,
!< MenuBar, NoTitleBar, NoResize, NoMove, AlwaysAutoResize, NoSavedSettings, HorizontalScrollbar, a close button),
!< `SetNextWindowPos` (conditions, pivot), `SetNextWindowSize`, `SetNextWindowSizeConstraints`,
!< `SetNextWindowContentSize`, `SetNextWindowBgAlpha`, child windows (Borders, AutoResizeY + AlwaysUseWindowPadding,
!< FrameStyle by ID, HorizontalScrollbar), and the layout calls (text, buttons, `SameLine`, `NewLine`, `Spacing`,
!< `Dummy`, `Indent`/`Unindent`, groups, `PushItemWidth`, `SetNextItemWidth`, `CalcItemWidth`,
!< `PushMultiItemsWidths`, `PushTextWrapPos`, `AlignTextToFramePadding`, `InvisibleButton`, `SetScrollHereY`,
!< `SetScrollX/Y`). Nothing is drawn: the text sizes are the font's (`CalcTextSize`).
!<
!< Checked, bit for bit, each value under a label that starts with the frame (`f<frame> `): after each Begin and
!< before each End every window's position, sizes, contents sizes, decorations, scroll and largest scroll,
!< scrollbars, the outer-clipped, inner, inner-clip, work, clip and content rects, the layout cursor (`DC.CursorPos`,
!< `CursorPosPrevLine`, `CursorStartPos`, `CursorMaxPos`, line sizes, text base offsets, indent, item width, wrap
!< position), flags, IDs, its state (active, appearing, hidden, collapsed, skip items, auto-fit frames, resize border
!< hovered/held, focus order); after each item its rect, ID, status flags, the button's result, IsItemHovered,
!< IsItemActive, the hovered and active IDs; after each NewFrame the hovered window, the window under the moving one,
!< the moving and the wheeling windows, the focused window and ID, the active ID (its window, click offset, button,
!< source), the hovered IDs and timer, the mouse button's owner, the display order and the focus order of the windows;
!< the style's layout fields.
!<
!< The mouse script: hover and click a button, drag a title bar, resize by the bottom-right grip and by the right
!< border, wheel over a window and over a child window, click to focus and bring to front, drag a scrollbar, double
!< clicks on a title bar (collapse, expand), a window appearing (focus, focused ID) and closed by its close button, a
!< click in the void, a horizontal wheel, the collapse button. Settings: an ini entry loaded before a window is
!< created, the saved entries checked.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object
use figure_core_state, only : cs_ctx
use figure_cimgui_enums, only : ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove,    &
                                ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings,                &
                                ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_MenuBar,                     &
                                ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoFocusOnAppearing,                    &
                                ImGuiChildFlags_Borders, ImGuiChildFlags_AutoResizeY,                               &
                                ImGuiChildFlags_AlwaysUseWindowPadding, ImGuiChildFlags_FrameStyle, ImGuiCond_Always, &
                                ImGuiCond_FirstUseEver, ImGuiCond_Appearing, ImGuiHoveredFlags_ChildWindows
use figure_test_b_ui, only : B_DT, b_ui_setup
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_layout
use figure_ui_window
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel

implicit none

integer(int32), parameter :: W = 640_int32   !< Display width [pixels].
integer(int32), parameter :: H = 480_int32   !< Display height [pixels].
integer(int32), parameter :: NF = 124_int32  !< Frames.
integer(int32), parameter :: MAXREC = 256_int32 !< Item rects recorded.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters loaded before the frames.

type(app_object)           :: app           !< Application (the font).
type(ui_context), target   :: ctx           !< B's context.
integer(int32)             :: f             !< Frame.
integer(int64)             :: ncmp          !< Values checked.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec          !< Items recorded.
logical                    :: eps_open_b    !< The close flag of Epsilon.
integer(int32)             :: npressed      !< Buttons pressed.
integer(int32)             :: nhovered      !< Items hovered.
integer(int32)             :: nactive       !< Items active.
integer(int32)             :: nmoves        !< Frames with a moving window.
integer(int32)             :: nscroll       !< Frames with a window scrolled.
integer(int32)             :: ncollapsed    !< Frames with Alpha collapsed.
integer(int32)             :: nfocus_changes !< Focus changes seen.
integer(int32)             :: last_nav      !< Last focused window seen.
integer(int32)             :: nset_bad      !< Settings sections missing.
logical                    :: test_passed(3) !< The recorded checks, the script's reach, settings.
logical                    :: want_text     !< WantTextInput.

call app%init_headless(W, H)
do f = 1_int32, 3_int32
   if (.not. app%next_frame()) error stop 'figure_test_ui_window: next_frame returned false headless'
enddo
ncmp = 0_int64
nrec = 0_int32
npressed = 0_int32
nhovered = 0_int32
nactive = 0_int32
nmoves = 0_int32
nscroll = 0_int32
ncollapsed = 0_int32
nfocus_changes = 0_int32
last_nav = 0_int32
eps_open_b = .true.
call setup()
do f = 1_int32, NF
   call inject(f)
   if (f > 1_int32) call ui_end_frame(ctx)
   want_text = ctx%want_text_input
   call expect('f' // itoa(f) // ' new frame: want text, dt', [want_text], [B_DT])
   call ui_new_frame(ctx, B_DT, want_text)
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
call expect_done(test_passed(1))
test_passed(2) = npressed >= 2_int32 .and. nhovered >= 10_int32 .and. nactive >= 5_int32 .and. nmoves >= 3_int32 .and. &
                 nscroll >= 10_int32 .and. ncollapsed >= 3_int32 .and. nfocus_changes >= 3_int32
test_passed(3) = nset_bad == 0_int32
write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_window: frames ', NF, ', values checked ', ncmp
write(output_unit, '(A,7(I0,A))') 'figure_test_ui_window: pressed ', npressed, ', hovered ', nhovered, ', active ', &
   nactive, ', frames moving ', nmoves, ', frames scrolled ', nscroll, ', frames collapsed ', ncollapsed, &
   ', focus changes ', nfocus_changes, ''
write(output_unit, '(A,I0)') 'figure_test_ui_window: settings sections missing ', nset_bad
write(output_unit, '(A,*(L2))') 'figure_test_ui_window checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! setup

   subroutine setup()
   !< B's context set as Dear ImGui's was: style, font, display, configuration (figure_test_b_ui), the application's
   !< time and frame count; the style's layout fields checked; an ini entry loaded.
   character(len=*), parameter :: INI = '[Window][Zeta]' // new_line('a') // 'Pos=210,260' // new_line('a') // &
                                        'Size=180,120' // new_line('a') // 'Collapsed=0' // new_line('a') // & !< Ini text.
                                        new_line('a')

   call b_ui_setup(ctx, W, H, GLYPHS)
   call sty('Alpha', ctx%style%alpha)
   call sty('WindowPadding', ctx%style%window_padding(1), ctx%style%window_padding(2))
   call sty('WindowRounding', ctx%style%window_rounding)
   call sty('WindowBorderSize', ctx%style%window_border_size)
   call sty('WindowBorderHoverPadding', ctx%style%window_border_hover_padding)
   call sty('WindowMinSize', ctx%style%window_min_size(1), ctx%style%window_min_size(2))
   call sty('ChildRounding', ctx%style%child_rounding)
   call sty('ChildBorderSize', ctx%style%child_border_size)
   call sty('PopupBorderSize', ctx%style%popup_border_size)
   call sty('FramePadding', ctx%style%frame_padding(1), ctx%style%frame_padding(2))
   call sty('FrameRounding', ctx%style%frame_rounding)
   call sty('FrameBorderSize', ctx%style%frame_border_size)
   call sty('ItemSpacing', ctx%style%item_spacing(1), ctx%style%item_spacing(2))
   call sty('ItemInnerSpacing', ctx%style%item_inner_spacing(1), ctx%style%item_inner_spacing(2))
   call sty('TouchExtraPadding', ctx%style%touch_extra_padding(1), ctx%style%touch_extra_padding(2))
   call sty('IndentSpacing', ctx%style%indent_spacing)
   call sty('ScrollbarSize', ctx%style%scrollbar_size)
   call sty('ScrollbarPadding', ctx%style%scrollbar_padding)
   call sty('GrabMinSize', ctx%style%grab_min_size)
   call sty('DisplayWindowPadding', ctx%style%display_window_padding(1), ctx%style%display_window_padding(2))
   call sty('DisplaySafeAreaPadding', ctx%style%display_safe_area_padding(1), ctx%style%display_safe_area_padding(2))
   call expect('style: WindowMenuButtonPosition', ctx%style%window_menu_button_position)
   ctx%io%time = cs_ctx%io%time
   ctx%frame_count = cs_ctx%frame_count
   call expect('start: font size', ctx%font_size)
   call expect('start: frame count', ctx%frame_count)
   call expect('start: time', ctx%io%time)
   call expect('start: display size', ctx%display_size)
   call ui_settings_load(ctx, INI)
   endsubroutine setup

   subroutine sty(name, b, b2)
   !< A style field checked.
   character(len=*), intent(in)           :: name !< Field.
   real(c_float),    intent(in)           :: b    !< Value.
   real(c_float),    intent(in), optional :: b2   !< Value, y.

   call expect('style: ' // name, b)
   if (present(b2)) call expect('style: ' // name // '.y', b2)
   endsubroutine sty

   ! events

   subroutine e_pos(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_btn(b, down)
   !< A button event.
   integer(int32), intent(in) :: b    !< Button.
   logical,        intent(in) :: down !< Pressed.

   call io_add_mouse_button(ctx%io, b, down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel event.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine e_wheel

   function rect_of(label) result(r)
   !< The rect of a recorded item (zeros if never recorded).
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

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f       !< Frame.
   logical                    :: vb      !< B's Begin result.
   integer(int32)             :: i       !< Counter.
   integer(int32)             :: fl      !< Flags.
   character(len=16)          :: lab     !< Label.

   ! Alpha: title bar, close-less, resizable, saved settings
   call ui_set_next_window_pos(ctx, 30.0_c_float, 30.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 250.0_c_float, 220.0_c_float, ImGuiCond_FirstUseEver)
   call win_begin('Alpha', ImGuiWindowFlags_NoDocking, vb)
   if (ui_window_rect_collapsed('Alpha')) ncollapsed = ncollapsed + 1_int32
   if (vb) then
      call it_text('Hello, layout')
      call it_button('OK##a')
      call it_same_line(0.0_c_float, -1.0_c_float)
      call it_button('Cancel')
      call ui_push_text_wrap_pos(ctx, 0.0_c_float)
      call it_text('A longer text that wraps at the right edge of the window, line after line.')
      call ui_pop_text_wrap_pos(ctx)
      call ui_indent(ctx)
      call it_button('Indented')
      call ui_unindent(ctx)
      call ui_begin_group(ctx)
      call it_button('G1')
      call it_button('G2', 60.0_c_float, 0.0_c_float)
      call ui_end_group(ctx)
      call check_item('group')
      call it_same_line(0.0_c_float, 12.0_c_float)
      call it_button('after group')
      call it_dummy(100.0_c_float, 20.0_c_float)
      call ui_spacing(ctx)
      call ui_new_line(ctx)
      call check_cursor('new line')
      call ui_push_item_width(ctx, -50.0_c_float)
      call cmp_r('CalcItemWidth (push -50)', ui_calc_item_width(ctx))
      call ui_set_next_item_width(ctx, 80.0_c_float)
      call cmp_r('CalcItemWidth (next 80)', ui_calc_item_width(ctx))
      call ui_push_multi_items_widths(ctx, 3_int32, 200.0_c_float)
      do i = 1_int32, 3_int32
         call cmp_r('CalcItemWidth (multi)', ui_calc_item_width(ctx))
         call ui_pop_item_width(ctx)
      enddo
      call ui_pop_item_width(ctx)
      call ui_align_text_to_frame_padding(ctx)
      call it_text('Aligned:')
      call it_same_line(0.0_c_float, -1.0_c_float)
      call it_invisible('inv', 120.0_c_float, 30.0_c_float)
      do i = 1_int32, 12_int32
         write(lab, '(A,I0)') 'Row ', i
         call it_button(trim(lab), -1.0_c_float, 0.0_c_float)
         if (i == 6_int32 .and. (f == 47_int32 .or. f == 108_int32)) then
            call ui_set_scroll_here_y(ctx, 0.5_c_float)
         endif
      enddo
      call it_same_line(150.0_c_float, -1.0_c_float)
      call it_text('right')
      call check_cursor('end of Alpha')
      if (ctx%windows(ctx%current_window)%scroll(2) > 0.0_c_float) nscroll = nscroll + 1_int32
   endif
   call win_end('Alpha')
   ! Beta: horizontal scrollbar, no settings, children
   call ui_set_next_window_pos(ctx, 300.0_c_float, 40.0_c_float, ImGuiCond_Appearing)
   call ui_set_next_window_size(ctx, 300.0_c_float, 210.0_c_float, ImGuiCond_Appearing)
   fl = ior(ior(ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_NoSavedSettings), &
            ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_MenuBar))
   call win_begin('Beta', fl, vb)
   if (vb) then
      call it_text('Children:')
      call child_begin('kid1', 0.0_c_float, 80.0_c_float, ImGuiChildFlags_Borders, 0_int32)
      if (ctx%windows(ctx%current_window)%scroll(2) > 0.0_c_float) nscroll = nscroll + 1_int32
      do i = 1_int32, 8_int32
         write(lab, '(A,I0)') 'Item ', i
         call it_button(trim(lab))
      enddo
      call child_end('kid1')
      call child_begin('kid2', 200.0_c_float, 0.0_c_float, &
                       ior(ImGuiChildFlags_AutoResizeY, ImGuiChildFlags_AlwaysUseWindowPadding), 0_int32)
      call it_button('k2 a')
      call it_same_line(0.0_c_float, -1.0_c_float)
      call it_button('k2 b')
      if (f > 30_int32) call it_text('k2 later')
      call child_end('kid2')
      call it_dummy(520.0_c_float, 10.0_c_float)
      call child_begin_id(12345_int32, 120.0_c_float, 40.0_c_float, ImGuiChildFlags_FrameStyle)
      call it_text('framed')
      call child_end('framed')
      call child_begin('log', 0.0_c_float, 60.0_c_float, ImGuiChildFlags_Borders, ImGuiWindowFlags_HorizontalScrollbar)
      call it_dummy(400.0_c_float, 90.0_c_float)
      call child_end('log')
   endif
   call win_end('Beta')
   ! Gamma: auto-resized, placed by a pivot
   call ui_set_next_window_pos(ctx, 630.0_c_float, 470.0_c_float, ImGuiCond_Always, 1.0_c_float, 1.0_c_float)
   fl = ior(ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings), &
            ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoFocusOnAppearing))
   call win_begin('Gamma', fl, vb)
   if (vb) then
      call it_text('Auto-resized')
      call it_button('Gamma button')
      if (f > 40_int32) call it_text('a wider line after frame 40')
   endif
   call win_end('Gamma')
   ! Delta: no title bar, fixed, explicit contents size, constraints, background alpha
   call ui_set_next_window_pos(ctx, 20.0_c_float, 300.0_c_float, ImGuiCond_Always)
   call ui_set_next_window_size(ctx, 220.0_c_float, 140.0_c_float, ImGuiCond_Always)
   call ui_set_next_window_size_constraints(ctx, 150.0_c_float, 0.0_c_float, 200.0_c_float, 400.0_c_float)
   call ui_set_next_window_content_size(ctx, 400.0_c_float, 300.0_c_float)
   call ui_set_next_window_bg_alpha(ctx, 0.5_c_float)
   fl = ior(ior(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize), &
            ior(ior(ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoDocking), ImGuiWindowFlags_HorizontalScrollbar))
   call win_begin('Delta', fl, vb)
   if (vb) then
      call it_text('Explicit contents')
      call it_button('Delta button')
      if (f == 20_int32) then
         call ui_set_scroll_y(ctx, 25.0_c_float)
      endif
      if (f == 104_int32) then
         call ui_set_scroll_x(ctx, 0.0_c_float)
         call ui_set_scroll_from_pos_y(ctx, 70.0_c_float, 0.5_c_float)
      endif
      if (ctx%windows(ctx%current_window)%scroll(1) > 0.0_c_float) nscroll = nscroll + 1_int32
   endif
   call win_end('Delta')
   ! Epsilon: appears at frame 69, a close button
   if (f >= 69_int32 .and. eps_open_b) then
      call ui_set_next_window_pos(ctx, 150.0_c_float, 150.0_c_float, ImGuiCond_Appearing)
      vb = ui_begin(ctx, 'Epsilon', ImGuiWindowFlags_NoDocking, eps_open_b)
      call check_begin('Epsilon', vb)
      call record('Epsilon#CLOSE', close_rect())
      if (vb) call it_button('Epsilon button')
      call win_end('Epsilon')
      call cmp_l('Epsilon open', eps_open_b)
   endif
   ! Zeta: its position and size from the ini settings, shown from frame 100; collapsed and expanded by the API,
   ! focused by the API
   if (f >= 100_int32) then
      if (f == 110_int32 .or. f == 113_int32) then
         call ui_set_next_window_collapsed(ctx, f == 110_int32, ImGuiCond_Always)
      endif
      if (f == 120_int32) then
         call ui_set_next_window_focus(ctx)
      endif
      call win_begin('Zeta', ImGuiWindowFlags_NoDocking, vb)
      if (vb) call it_text('From the settings')
      call win_end('Zeta')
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

   subroutine win_begin(name, flags, vb)
   !< Begin, the window checked.
   character(len=*), intent(in)  :: name  !< Name.
   integer(int32),   intent(in)  :: flags !< Flags.
   logical,          intent(out) :: vb    !< Result.

   vb = ui_begin(ctx, name, flags)
   call check_begin(name, vb)
   endsubroutine win_begin

   subroutine check_begin(name, vb)
   !< After a Begin: the result, the last item (the title bar) and the window.
   character(len=*), intent(in) :: name !< Name.
   logical,          intent(in) :: vb   !< Result.

   call cmp_l(name // ' Begin result', vb)
   call cmp_i(name // ' last item ID (title bar)', ctx%last_item_id)
   call cmp_i(name // ' last item status', ctx%last_item_status)
   call check_window(name // ' at Begin', ctx%current_window)
   endsubroutine check_begin

   subroutine win_end(name)
   !< End, the window checked before.
   character(len=*), intent(in) :: name !< Name.

   call check_window(name // ' at End', ctx%current_window)
   call ui_end(ctx)
   call cmp_i(name // ' last item ID after End', ctx%last_item_id)
   endsubroutine win_end

   subroutine child_begin(str_id, sx, sy, child_flags, window_flags)
   !< BeginChild(str_id, ...).
   character(len=*), intent(in) :: str_id       !< Identifier.
   real(c_float),    intent(in) :: sx           !< Width.
   real(c_float),    intent(in) :: sy           !< Height.
   integer(int32),   intent(in) :: child_flags  !< Child flags.
   integer(int32),   intent(in) :: window_flags !< Window flags.
   logical                      :: vb           !< Result.

   vb = ui_begin_child(ctx, str_id, sx, sy, child_flags, window_flags)
   call cmp_l(str_id // ' BeginChild result', vb)
   call check_window(str_id // ' at BeginChild', ctx%current_window)
   call record(str_id, ui_window_rect(ctx%windows(ctx%current_window)))
   endsubroutine child_begin

   subroutine child_begin_id(id, sx, sy, child_flags)
   !< BeginChild(ImGuiID, ...).
   integer(int32), intent(in) :: id          !< ID.
   real(c_float),  intent(in) :: sx          !< Width.
   real(c_float),  intent(in) :: sy          !< Height.
   integer(int32), intent(in) :: child_flags !< Child flags.
   logical                    :: vb          !< Result.

   vb = ui_begin_child_id(ctx, id, sx, sy, child_flags)
   call cmp_l('child by ID BeginChild result', vb)
   call check_window('child by ID at BeginChild', ctx%current_window)
   endsubroutine child_begin_id

   subroutine child_end(name)
   !< EndChild, the child as an item.
   character(len=*), intent(in) :: name !< Label.

   call check_window(name // ' at EndChild', ctx%current_window)
   call ui_end_child(ctx)
   call check_item(name // ' (child item)')
   endsubroutine child_end

   subroutine it_text(text)
   !< TextUnformatted (`ui_text_item`).
   character(len=*), intent(in) :: text !< Text.

   call ui_text_item(ctx, text)
   call check_item(text)
   endsubroutine it_text

   subroutine it_button(label, sx, sy)
   !< Button (`ButtonEx`'s logic over B's primitives).
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: sx    !< Width.
   real(c_float),    intent(in), optional :: sy    !< Height.
   real(c_float)                          :: s(2)  !< Size asked.
   logical                                :: pb    !< Result.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   pb = b_button(label, s(1), s(2))
   call cmp_l(label // ' pressed', pb)
   if (pb) npressed = npressed + 1_int32
   call check_item(label)
   endsubroutine it_button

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

   subroutine it_invisible(label, sx, sy)
   !< InvisibleButton.
   character(len=*), intent(in) :: label !< Identifier.
   real(c_float),    intent(in) :: sx    !< Width.
   real(c_float),    intent(in) :: sy    !< Height.
   logical                      :: pb    !< Result.

   pb = ui_invisible_button(ctx, label, sx, sy)
   call cmp_l(label // ' pressed', pb)
   call check_item(label)
   endsubroutine it_invisible

   subroutine it_dummy(sx, sy)
   !< Dummy.
   real(c_float), intent(in) :: sx !< Width.
   real(c_float), intent(in) :: sy !< Height.

   call ui_dummy(ctx, sx, sy)
   call check_item('dummy')
   endsubroutine it_dummy

   subroutine it_same_line(offset, spacing)
   !< SameLine.
   real(c_float), intent(in) :: offset  !< Offset.
   real(c_float), intent(in) :: spacing !< Spacing.

   call ui_same_line(ctx, offset, spacing)
   call check_cursor('same line')
   endsubroutine it_same_line

   subroutine check_item(label)
   !< After an item: its rect, ID, status, hovered and active state, the hovered and active IDs, the cursor.
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: b(2)  !< Corner.
   logical                      :: hb    !< IsItemHovered.

   b = ui_get_item_rect_min(ctx)
   call cmp_r(label // ' rect min x', b(1))
   call cmp_r(label // ' rect min y', b(2))
   b = ui_get_item_rect_max(ctx)
   call cmp_r(label // ' rect max x', b(1))
   call cmp_r(label // ' rect max y', b(2))
   call cmp_i(label // ' item ID', ctx%last_item_id)
   call cmp_i(label // ' item flags', ctx%last_item_flags)
   call cmp_i(label // ' item status', ctx%last_item_status)
   hb = ui_is_item_hovered(ctx)
   call cmp_l(label // ' IsItemHovered', hb)
   if (hb) nhovered = nhovered + 1_int32
   call cmp_l(label // ' IsItemHovered(AllowWhenBlocked)', ui_is_item_hovered(ctx, 128_int32))
   call cmp_l(label // ' IsItemActive', ui_is_item_active(ctx))
   if (ui_is_item_active(ctx)) nactive = nactive + 1_int32
   call cmp_l(label // ' IsWindowHovered', ui_is_window_hovered(ctx))
   call cmp_l(label // ' IsWindowHovered(ChildWindows)', ui_is_window_hovered(ctx, ImGuiHoveredFlags_ChildWindows))
   call cmp_i(label // ' hovered ID', ctx%hovered_id)
   call cmp_i(label // ' active ID', ctx%active_id)
   call record(label, ctx%last_item_rect)
   call check_cursor(label)
   endsubroutine check_item

   subroutine check_cursor(label)
   !< The current window's layout cursor.
   character(len=*), intent(in) :: label !< Label.

   associate(win => ctx%windows(ctx%current_window))
   call cmp_v(label // ' CursorPos', win%cursor_pos)
   call cmp_v(label // ' CursorPosPrevLine', win%cursor_pos_prev_line)
   call cmp_v(label // ' CursorMaxPos', win%cursor_max_pos)
   call cmp_v(label // ' CurrLineSize', win%curr_line_size)
   call cmp_v(label // ' PrevLineSize', win%prev_line_size)
   call cmp_r(label // ' CurrLineTextBaseOffset', win%curr_line_text_base_offset)
   call cmp_r(label // ' PrevLineTextBaseOffset', win%prev_line_text_base_offset)
   call cmp_l(label // ' IsSameLine', win%is_same_line)
   call cmp_r(label // ' Indent', win%indent)
   call cmp_r(label // ' GroupOffset', win%group_offset)
   call cmp_r(label // ' ItemWidth', win%item_width)
   call cmp_r(label // ' TextWrapPos', win%text_wrap_pos)
   endassociate
   endsubroutine check_cursor

   subroutine check_window(label, w)
   !< A window, all its checked fields.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: w     !< Window.

   call cmp_l(label // ' is the current window', w == ctx%current_window)
   associate(win => ctx%windows(w))
   call cmp_i(label // ' ID', win%id)
   call cmp_i(label // ' Flags', win%flags)
   call cmp_i(label // ' ChildFlags', win%child_flags)
   call cmp_i(label // ' MoveId', win%move_id)
   call cmp_i(label // ' ChildId', win%child_id)
   call cmp_v(label // ' Pos', win%pos)
   call cmp_v(label // ' Size', win%size)
   call cmp_v(label // ' SizeFull', win%size_full)
   call cmp_v(label // ' ContentSize', win%content_size)
   call cmp_v(label // ' ContentSizeIdeal', win%content_size_ideal)
   call cmp_v(label // ' ContentSizeExplicit', win%content_size_explicit)
   call cmp_v(label // ' WindowPadding', win%window_padding)
   call cmp_r(label // ' WindowRounding', win%window_rounding)
   call cmp_r(label // ' WindowBorderSize', win%window_border_size)
   call cmp_r(label // ' TitleBarHeight', win%title_bar_height)
   call cmp_r(label // ' MenuBarHeight', win%menu_bar_height)
   call cmp_r(label // ' DecoOuterSizeX1', win%deco_outer_x1)
   call cmp_r(label // ' DecoOuterSizeY1', win%deco_outer_y1)
   call cmp_r(label // ' DecoOuterSizeX2', win%deco_outer_x2)
   call cmp_r(label // ' DecoOuterSizeY2', win%deco_outer_y2)
   call cmp_v(label // ' Scroll', win%scroll)
   call cmp_v(label // ' ScrollMax', win%scroll_max)
   call cmp_v(label // ' ScrollbarSizes', win%scrollbar_sizes)
   call cmp_l(label // ' ScrollbarX', win%scrollbar_x)
   call cmp_l(label // ' ScrollbarY', win%scrollbar_y)
   call cmp_l(label // ' Active', win%active)
   call cmp_l(label // ' WasActive', win%was_active)
   call cmp_l(label // ' Collapsed', win%collapsed)
   call cmp_l(label // ' SkipItems', win%skip_items)
   call cmp_l(label // ' Appearing', win%appearing)
   call cmp_l(label // ' Hidden', win%hidden)
   call cmp_i(label // ' ResizeBorderHovered', win%resize_border_hovered)
   call cmp_i(label // ' ResizeBorderHeld', win%resize_border_held)
   call cmp_i(label // ' BeginCount', win%begin_count)
   call cmp_i(label // ' BeginOrderWithinParent', win%begin_order_within_parent)
   if (win%focus_order > 0_int32) & ! a window outside the focus order: 0 or -1 in Dear ImGui, not checked
      call cmp_i(label // ' FocusOrder', win%focus_order - 1_int32)
   call cmp_i(label // ' AutoFitFramesX', win%auto_fit_frames_x)
   call cmp_i(label // ' AutoFitFramesY', win%auto_fit_frames_y)
   call cmp_rect(label // ' OuterRectClipped', win%outer_rect_clipped)
   call cmp_rect(label // ' InnerRect', win%inner_rect)
   call cmp_rect(label // ' InnerClipRect', win%inner_clip_rect)
   call cmp_rect(label // ' WorkRect', win%work_rect)
   call cmp_rect(label // ' ClipRect', win%clip_rect)
   call cmp_rect(label // ' ContentRegionRect', win%content_region_rect)
   call cmp_r(label // ' FontRefSize', win%font_ref_size)
   call cmp_i(label // ' NavLastIds[0]', win%nav_last_ids(0))
   call cmp_i(label // ' NavLastIds[1]', win%nav_last_ids(1))
   call cmp_i(label // ' NavLayersActiveMask', win%nav_layers_active_mask)
   call cmp_v(label // ' CursorStartPos', win%cursor_start_pos)
   call cmp_r(label // ' ItemWidthDefault', win%item_width_default)
   endassociate
   call check_cursor(label)
   endsubroutine check_window

   subroutine check_context(label)
   !< The context's state: windows (hovered, moving, wheeling, focused, active), IDs, owners, orders.
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: k     !< Counter.

   call cmp_s(label // ' HoveredWindow', b_name(ctx%hovered_window))
   call cmp_s(label // ' HoveredWindowUnderMovingWindow', b_name(ctx%hovered_window_under_moving))
   call cmp_s(label // ' MovingWindow', b_name(ctx%moving_window))
   call cmp_s(label // ' WheelingWindow', b_name(ctx%wheeling_window))
   if (f > 1_int32) & ! frame 1: B's fallback window just created, focused until the end of the frame
      call cmp_s(label // ' NavWindow', b_name(ctx%nav_window))
   call cmp_s(label // ' ActiveIdWindow', b_name(ctx%active_id_window))
   call cmp_i(label // ' ActiveId', ctx%active_id)
   call cmp_i(label // ' ActiveIdIsAlive', ctx%active_id_is_alive)
   call cmp_i(label // ' ActiveIdPreviousFrame', ctx%active_id_previous_frame)
   call cmp_l(label // ' ActiveIdIsJustActivated', ctx%active_id_is_just_activated)
   call cmp_i(label // ' ActiveIdMouseButton', ctx%active_id_mouse_button)
   if (ctx%active_id /= 0_int32) then
      call cmp_i(label // ' ActiveIdSource', ctx%active_id_source)
      call cmp_r(label // ' ActiveIdClickOffset.x', ctx%active_id_click_offset(1))
      call cmp_r(label // ' ActiveIdClickOffset.y', ctx%active_id_click_offset(2))
   endif
   call cmp_i(label // ' HoveredId', ctx%hovered_id)
   call cmp_i(label // ' HoveredIdPreviousFrame', ctx%hovered_id_previous_frame)
   call cmp_r(label // ' HoveredIdTimer', ctx%hovered_id_timer)
   call cmp_l(label // ' HoveredIdIsDisabled', ctx%hovered_id_is_disabled)
   call cmp_i(label // ' NavId', ctx%nav_id)
   call cmp_i(label // ' NavLayer', ctx%nav_layer)
   call cmp_i(label // ' MouseLeft OwnerCurr', ctx%owner_curr(1))
   call cmp_i(label // ' MouseLeft OwnerNext', ctx%owner_next(1))
   call cmp_i(label // ' MouseCursor', ctx%mouse_cursor)
   call cmp_r(label // ' WheelingWindowReleaseTimer', ctx%wheeling_release_timer)
   call cmp_r(label // ' WheelingAxisAvg.x', ctx%wheeling_axis_avg(1))
   call cmp_r(label // ' WheelingAxisAvg.y', ctx%wheeling_axis_avg(2))
   call cmp_i(label // ' ScrollbarSeekMode', ctx%scrollbar_seek_mode)
   call cmp_r(label // ' ScrollbarClickDeltaToGrabCenter', ctx%scrollbar_click_delta)
   call cmp_r(label // ' WindowsBorderHoverPadding', ctx%windows_border_hover_padding)
   ! display order and focus order
   do k = 1_int32, ctx%n_windows
      call cmp_s(label // ' display order', b_name(ctx%order(k)))
   enddo
   call cmp_i(label // ' windows', ctx%n_windows)
   do k = 1_int32, ctx%n_focus
      call cmp_s(label // ' focus order', b_name(ctx%focus(k)))
   enddo
   call cmp_i(label // ' windows in the focus order', ctx%n_focus)
   endsubroutine check_context

   subroutine check_settings()
   !< The saved settings of the windows with settings: their `[Window]` entries.
   character(len=:), allocatable :: btxt !< The settings.
   integer(int32)                :: i    !< Counter.
   character(len=*), parameter   :: NAMES(2) = ['Alpha', 'Zeta '] !< Windows checked.

   call ui_settings_save(ctx, btxt)
   nset_bad = 0_int32
   do i = 1_int32, 2_int32
      call cmp_section(trim(NAMES(i)), btxt)
   enddo
   write(output_unit, '(A)') 'figure_test_ui_window: B settings:'
   write(output_unit, '(A)') btxt
   endsubroutine check_settings

   subroutine cmp_section(name, btxt)
   !< One window's settings section checked (and not empty).
   character(len=*), intent(in)  :: name !< Window name.
   character(len=*), intent(in)  :: btxt !< The settings.
   character(len=:), allocatable :: sb   !< The section.

   sb = section(btxt, '[Window][' // name // ']')
   call expect('settings: ' // name, sb)
   if (len(sb) == 0) then
      nset_bad = nset_bad + 1_int32
      write(output_unit, '(3A)') 'settings of ', name, ' missing'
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

   ! checks

   subroutine cmp_r(label, b)
   !< A float, to the bit.
   character(len=*), intent(in) :: label !< Value.
   real(c_float),    intent(in) :: b     !< Value.

   ncmp = ncmp + 1_int64
   call expect(fl() // label, b)
   endsubroutine cmp_r

   subroutine cmp_v(label, b)
   !< An ImVec2.
   character(len=*), intent(in) :: label !< Value.
   real(c_float),    intent(in) :: b(2)  !< Value.

   call cmp_r(label // '.x', b(1))
   call cmp_r(label // '.y', b(2))
   endsubroutine cmp_v

   subroutine cmp_rect(label, b)
   !< An ImRect.
   character(len=*), intent(in) :: label !< Value.
   real(c_float),    intent(in) :: b(4)  !< Value.

   call cmp_r(label // '.Min.x', b(1))
   call cmp_r(label // '.Min.y', b(2))
   call cmp_r(label // '.Max.x', b(3))
   call cmp_r(label // '.Max.y', b(4))
   endsubroutine cmp_rect

   subroutine cmp_i(label, b)
   !< An integer.
   character(len=*), intent(in) :: label !< Value.
   integer(int32),   intent(in) :: b     !< Value.

   ncmp = ncmp + 1_int64
   call expect(fl() // label, b)
   endsubroutine cmp_i

   subroutine cmp_l(label, b)
   !< A logical.
   character(len=*), intent(in) :: label !< Value.
   logical,          intent(in) :: b     !< Value.

   ncmp = ncmp + 1_int64
   call expect(fl() // label, b)
   endsubroutine cmp_l

   subroutine cmp_s(label, b)
   !< A window name.
   character(len=*), intent(in) :: label !< Value.
   character(len=*), intent(in) :: b     !< Value.

   ncmp = ncmp + 1_int64
   call expect(fl() // label, trim(b))
   endsubroutine cmp_s

   function b_name(w) result(s)
   !< B's window name ('' for none).
   integer(int32), intent(in) :: w !< Window.
   character(len=128)         :: s !< Name.

   s = ''
   if (w > 0_int32) s = ctx%windows(w)%name
   endfunction b_name

   function fl() result(s)
   !< The labels' prefix: `f<frame> `.
   character(len=:), allocatable :: s !< Prefix.

   s = 'f' // itoa(f) // ' '
   endfunction fl

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa
endprogram figure_test_ui_window
