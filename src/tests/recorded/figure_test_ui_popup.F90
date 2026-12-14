!< figure_test_ui_popup_state, figure_test_ui_popup's state and checks.
module figure_test_ui_popup_state
!< figure_test_ui_popup_state, figure_test_ui_popup's state and checks.
!<
!< szaghi/figure#15 P19 (combos, list boxes), P22's base (popups), P27 (K12): implementation B, checked against the
!< values recorded from B where it equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs: the frames' draw lists
!< to the bit, the last picture at 0 pixels over threshold 2). A headless application gives the fonts; B's context,
!< set up as Dear ImGui's was (figure_test_b_ui), runs NF frames: before each frame scripted mouse events (moves, left
!< and right clicks, wheel steps) are queued to it, then the UI is built in two windows: combo boxes as FIGURE builds
!< them (`BeginCombo` + `PushID` + `Selectable` + `SetItemDefaultFocus`) with the flags 0, `NoArrowButton`,
!< `HeightLarge` (a long list scrolled to its current item on opening, then by the wheel), `HeightSmall`,
!< `PopupAlignLeft` (a narrow combo of wide items), `NoPreview`, `WidthFitPreview`, one at the window's bottom (its
!< popup above it); `Combo` of an array (through a list clipper, the popup 5 items high) and of a zero-separated
!< string; a popup opened by a button (`OpenPopup`, `BeginPopup`) holding a second one (stacked popups, the second
!< closed by a click in the first); a context popup of an item (`BeginPopupContextItem`), of a window
!< (`BeginPopupContextWindow`, reopened elsewhere by a second right click) and of the void (`BeginPopupContextVoid`);
!< list boxes: `ListBox`, FIGURE's (`BeginListBox` + a list clipper of a known height + `IncludeItemByIndex` +
!< `Selectable` + `SetItemDefaultFocus`), a plain one. The mouse opens combos, hovers and picks items, clicks outside
!< to close, clicks another combo while one is open, scrolls the popups and the list boxes.
!<
!< The script's scenario is checked as it ran (B's own checks): the picks (frame, which, item) and the frames each
!< popup was begun. A right release over a window whose popup was closed by the right press reopens the window's
!< context popup, which takes the focus at its Begin, so the void's context popup asked next in the same frame finds
!< no window hovered and replaces it at the same level (Dear ImGui's ordering, reproduced).
!<
!< Checked on each frame (labels `f<frame> ...`, recorded when they change): every widget's result (`: pressed`) and
!< the item picked (`: current`), `BeginCombo`, `BeginListBox`, `BeginPopup*`, `IsPopupOpen` (named and any), the
!< clipper's steps and ranges and the rows' height, each popup window's position, size, scroll and `Appearing`
!< (`: window`), the last item's queries and rect after each widget (`: item`) and the style's alpha; after each
!< frame's `Render` the draw data (`f<n> frame`); the last frame's picture.
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking,                                    &
                                ImGuiComboFlags_NoArrowButton, ImGuiComboFlags_HeightLarge, ImGuiComboFlags_HeightSmall, &
                                ImGuiComboFlags_PopupAlignLeft, ImGuiComboFlags_NoPreview, ImGuiComboFlags_WidthFitPreview, &
                                ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_clipper
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line, ui_get_window_pos, ui_get_window_size, ui_get_scroll_y, ui_set_next_item_width, &
                             ui_set_cursor_pos_y, ui_get_text_line_height_with_spacing
use figure_ui_popup
use figure_ui_render, only : ui_render
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_widgets_combo
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 192_int32          !< Frames.
integer(int32), parameter :: MAXREC = 256_int32      !< Item rects recorded.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: NCUR = 13_int32         !< Combos and list boxes.
integer(int32), parameter :: NQ = 10_int32           !< Item queries checked.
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

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< The test's own failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were checked.
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true.
integer(int32)             :: npressed = 0_int32 !< Widgets returning true.
integer(int32)             :: npopup_cmp = 0_int32 !< Popup windows checked (position, size, scroll).
integer(int32)             :: nappearing = 0_int32 !< Popup windows appearing.
integer(int32)             :: nopen_frames = 0_int32 !< Frames with a popup open.
integer(int32)             :: nclip_steps = 0_int32 !< Clipper steps checked.
integer(int32)             :: npicks(NCUR) = 0_int32 !< Items picked per combo or list box.
integer(int32)             :: npopup_open(5) = 0_int32 !< Frames each popup was begun: menu, sub, item, window, void.
integer(int32)             :: npick_log = 0_int32 !< Picks logged.
integer(int32)             :: pick_log(3, 64) = 0_int32 !< Picks: frame, which, item.
! the program's variables: the current items, 0-based
integer(int32)             :: cur_b(NCUR) = [1, 0, 29, 7, 0, 2, 3, 0, 9, 1, 3, 12, 0] !< Current items.
character(len=8)           :: items_long(40)    !< Long list.
character(len=10)          :: items_helper(12)  !< The `Combo` helper's items.
character(len=8)           :: items_rows(20)    !< `ListBox`'s rows.
character(len=8)           :: items_fig(30)     !< FIGURE's list box's items.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, counter.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_popup: next_frame returned false headless'
   enddo
   call b_ui_setup(ctx, W, H, GLYPHS)
   call expect('style: colours', reshape(ctx%style%colors, [size(ctx%style%colors)]))
   call make_items()
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         call check_frame(.false.)
      endif
      call ui_new_frame(ctx, B_DT)
      frame_now = f
      call script(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   call check_frame(.true.)
   call app%destroy()
   call expect_done(ok_e)
   write(output_unit, '(A,I0)') 'figure_test_ui_popup: frames checked ', nframes
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_popup: items queried ', nitems, ', pressed ', &
      npressed, ', popup windows checked ', npopup_cmp, ' (appearing ', nappearing, '), frames with a popup open ', &
      nopen_frames, ', clipper steps ', nclip_steps
   do s = 1_int32, NQ
      write(output_unit, '(3A,I0)') 'figure_test_ui_popup: query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   write(output_unit, '(A,13(1X,I0))') 'figure_test_ui_popup: picks', npicks
   write(output_unit, '(A,64(1X,I0,":",I0,"=",I0))') 'figure_test_ui_popup: picks (frame:which=item)', &
      pick_log(:, 1:npick_log)
   write(output_unit, '(A,13(1X,I0))') 'figure_test_ui_popup: final items', cur_b
   write(output_unit, '(A,5(1X,I0))') 'figure_test_ui_popup: frames begun (menu, sub, item, window, void)', npopup_open
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. &
        npopup_cmp > 80_int32 .and. nappearing >= 8_int32 .and. nclip_steps > 20_int32 .and. &
        npick_log == 11_int32 .and. all(npopup_open == [15, 6, 5, 5, 10])
   if (ok) ok = all(reshape(pick_log(:, 1:11), [33]) == [12, 1, 4, 35, 3, 14, 48, 9, 3, 56, 10, 2, 72, 8, 1, 122, 11, 1, &
                                                        130, 11, 13, 134, 12, 2, 141, 12, 16, 145, 13, 1, 185, 6, 3])
   write(output_unit, '(A,I0)') 'figure_test_ui_popup: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine make_items()
   !< The lists' items.
   integer(int32) :: i !< Counter.

   do i = 1_int32, 40_int32
      write(items_long(i), '(A,I2.2)') 'Item ', i
   enddo
   do i = 1_int32, 12_int32
      write(items_helper(i), '(A,I0)') 'Helper ', i
   enddo
   do i = 1_int32, 20_int32
      write(items_rows(i), '(A,I2.2)') 'Row ', i
   enddo
   do i = 1_int32, 30_int32
      write(items_fig(i), '(A,I2.2)') 'Entry ', i
   enddo
   endsubroutine make_items

   subroutine check_frame(last)
   !< A frame's draw data checked; the last one's picture too.
   logical, intent(in) :: last !< The last frame.

   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   if (last) call b_ui_picture('last frame', bframe, W, H)
   endsubroutine check_frame

   ! events

   subroutine e_pos(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_btn(down)
   !< A left button event.
   logical, intent(in) :: down !< Pressed.

   call io_add_mouse_button(ctx%io, 0_int32, down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel event.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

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
   !< A button event (0 left, 1 right).
   integer(int32), intent(in) :: button !< Button.
   logical,        intent(in) :: down   !< Pressed.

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
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.

   call b_window('Popups', 10.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vb)
   call check_any_popup('Popups', .true.)
   if (vb) then
      call b_combo_lib(1_int32, 'Combo A', ITEMS_A, 0_int32)
      call b_combo_lib(2_int32, 'Time##na', items_long(1:12), ImGuiComboFlags_NoArrowButton)
      call b_combo_lib(3_int32, 'Long', items_long, ImGuiComboFlags_HeightLarge)
      call b_combo_lib(4_int32, 'Small', items_long(1:10), ImGuiComboFlags_HeightSmall)
      call b_combo_lib(5_int32, 'Left##al', ITEMS_WIDE, ImGuiComboFlags_PopupAlignLeft, 60.0_c_float)
      call b_combo_lib(6_int32, 'NoPrev##np', ITEMS_A, ImGuiComboFlags_NoPreview)
      call b_combo_lib(7_int32, 'Fit##wf', ITEMS_A, ImGuiComboFlags_WidthFitPreview)
      call b_combo_helper(9_int32, 'Helper')
      call b_combo_zeros(10_int32, 'Zeros')
      call b_menu()
      call b_button('Ctx target')
      call b_ctx_item()
      call ui_set_cursor_pos_y(ctx, 530.0_c_float)
      call b_combo_lib(8_int32, 'Bottom', ITEMS_A, 0_int32)
   endif
   call b_end()
   call b_window('Lists', 400.0_c_float, 10.0_c_float, 390.0_c_float, 580.0_c_float, vb)
   call check_any_popup('Lists', .false.)
   if (vb) then
      call b_list_dear(11_int32, 'List A')
      call b_list_fig(12_int32, '##FigList', 100.0_c_float)
      call b_list_plain(13_int32, 'Plain')
      call b_ctx_window()
      call b_ctx_void()
   endif
   call b_end()
   if (f == NF) call check_any_popup('end', .false.)
   endsubroutine script

   ! the calls, checked

   subroutine b_window(name, x, y, sx, sy, vb)
   !< `Begin` of a window placed and sized once.
   character(len=*), intent(in)  :: name   !< Name.
   real(c_float),    intent(in)  :: x, y   !< Position.
   real(c_float),    intent(in)  :: sx, sy !< Size.
   logical,          intent(out) :: vb     !< Result.

   call ui_set_next_window_pos(ctx, x, y, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, sx, sy, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, name, ImGuiWindowFlags_NoDocking)
   call expect(fl() // name // ' Begin', vb)
   endsubroutine b_window

   subroutine b_end()
   !< `End`.

   call ui_end(ctx)
   endsubroutine b_end

   subroutine check_any_popup(where, count)
   !< `IsPopupOpen("", AnyPopupId | AnyPopupLevel)` checked.
   character(len=*), intent(in) :: where !< Where.
   logical,          intent(in) :: count !< Count the frame when open.
   logical                      :: pb    !< Result.

   pb = ui_is_popup_open(ctx, '', ANY_POPUP)
   call expect(fl() // where // ': any popup', pb)
   if (pb .and. count) nopen_frames = nopen_frames + 1_int32
   endsubroutine check_any_popup

   subroutine popup_window(label)
   !< The current (popup) window's `Appearing`, position, size and scroll checked; its rect recorded.
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: bp(2), bs(2) !< Position, size.
   logical                      :: ab    !< Appearing.

   bp = ui_get_window_pos(ctx)
   bs = ui_get_window_size(ctx)
   npopup_cmp = npopup_cmp + 1_int32
   ab = ctx%windows(ctx%current_window)%appearing
   if (ab) nappearing = nappearing + 1_int32
   call expect(fl() // label // ': window', [ab], [bp, bs, ui_get_scroll_y(ctx)])
   call record(label, ui_window_rect(ctx%windows(ctx%current_window)))
   endsubroutine popup_window

   subroutine picked(k, label, pb)
   !< A combo's or list box's result and current item checked; a pick counted.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: pb    !< Result.

   call pressed(label, pb)
   if (pb) then
      npicks(k) = npicks(k) + 1_int32
      if (npick_log < size(pick_log, 2)) then
         npick_log = npick_log + 1_int32
         pick_log(:, npick_log) = [frame_now, k, cur_b(k)]
      endif
   endif
   call expect(fl() // label // ': current', cur_b(k))
   endsubroutine picked

   subroutine b_combo_lib(k, label, items, flags, width)
   !< A combo as FIGURE builds it: `BeginCombo` + `PushID(i)` + `Selectable` + `SetItemDefaultFocus` + `EndCombo`.
   integer(int32),   intent(in)           :: k        !< Which.
   character(len=*), intent(in)           :: label    !< Label.
   character(len=*), intent(in)           :: items(:) !< Items.
   integer(int32),   intent(in)           :: flags    !< `ImGuiComboFlags`.
   real(c_float),    intent(in), optional :: width    !< Item width.
   logical                                :: ob       !< Open.
   logical                                :: pb       !< A selectable's result.
   logical                                :: changed_b !< Picked.
   integer(int32)                         :: i, n     !< Item, items.

   n = size(items, kind=int32)
   if (present(width)) call ui_set_next_item_width(ctx, width)
   if (cur_b(k) >= 0_int32 .and. cur_b(k) < n) then
      ob = ui_begin_combo(ctx, label, trim(items(cur_b(k) + 1_int32)), flags)
   else
      ob = ui_begin_combo(ctx, label, '', flags)
   endif
   call expect(fl() // label // ': BeginCombo', ob)
   changed_b = .false.
   if (ob) then
      call popup_window(label // ' popup')
      do i = 1_int32, n
         call ui_push_id_int(ctx, i)
         pb = ui_selectable(ctx, trim(items(i)), i - 1_int32 == cur_b(k))
         call status(label // ':' // trim(items(i)))
         if (i - 1_int32 == cur_b(k)) call ui_set_item_default_focus(ctx)
         if (pb) then
            cur_b(k) = i - 1_int32
            changed_b = .true.
         endif
         call ui_pop_id(ctx)
      enddo
      call ui_end_combo(ctx)
   endif
   call status(label)
   call picked(k, label, changed_b)
   endsubroutine b_combo_lib

   subroutine record_combo_popup()
   !< The rect of the combo popup at depth 0 recorded when shown.
   integer(int32) :: w !< Window.

   w = ui_find_window_by_name(ctx, '##Combo_00')
   if (w == 0_int32) return
   if (ctx%windows(w)%active .and. .not. ctx%windows(w)%hidden) call record('combo popup', ui_window_rect(ctx%windows(w)))
   endsubroutine record_combo_popup

   subroutine b_combo_helper(k, label)
   !< `Combo` of an array, 5 items high.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pb    !< Result.

   pb = ui_combo(ctx, label, cur_b(k), items_helper, 5_int32)
   call record_combo_popup()
   call status(label)
   call picked(k, label, pb)
   endsubroutine b_combo_helper

   subroutine b_combo_zeros(k, label)
   !< `Combo` of a zero-separated string.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pb    !< Result.

   pb = ui_combo_zeros(ctx, label, cur_b(k), ZEROS)
   call record_combo_popup()
   call status(label)
   call picked(k, label, pb)
   endsubroutine b_combo_zeros

   function b_sel(label, selected) result(res)
   !< `Selectable(label, selected)`.
   character(len=*), intent(in)           :: label    !< Label.
   logical,          intent(in), optional :: selected !< Selected.
   logical                                :: res      !< Pressed.
   logical                                :: sel      !< Selected.

   sel = .false.
   if (present(selected)) sel = selected
   res = ui_selectable(ctx, label, sel)
   call pressed(label, res)
   call status(label)
   endfunction b_sel

   function b_button_r(label) result(res)
   !< `Button(label)`, its result.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: res   !< Pressed.

   res = ui_button(ctx, label)
   call pressed(label, res)
   call status(label)
   endfunction b_button_r

   subroutine b_open_popup(str_id)
   !< `OpenPopup(str_id)`.
   character(len=*), intent(in) :: str_id !< Identifier.

   call ui_open_popup(ctx, str_id)
   endsubroutine b_open_popup

   function b_begin_popup(str_id) result(res)
   !< `BeginPopup(str_id)`, `IsPopupOpen(str_id)` before it checked.
   character(len=*), intent(in) :: str_id !< Identifier.
   logical                      :: res    !< Begun.

   call expect(fl() // 'IsPopupOpen(' // str_id // ')', ui_is_popup_open(ctx, str_id))
   res = ui_begin_popup(ctx, str_id)
   call expect(fl() // 'BeginPopup(' // str_id // ')', res)
   endfunction b_begin_popup

   subroutine b_end_popup()
   !< `EndPopup`.

   call ui_end_popup(ctx)
   endsubroutine b_end_popup

   subroutine b_menu()
   !< A button opening a popup that holds a button opening a second popup.
   integer(int32) :: i !< Counter.

   if (b_button_r('Open menu')) call b_open_popup('menu')
   if (b_begin_popup('menu')) then
      npopup_open(1) = npopup_open(1) + 1_int32
      call popup_window('menu popup')
      call b_text('Menu title')
      do i = 1_int32, 3_int32
         if (b_sel('Menu ' // itoa(i))) continue
      enddo
      if (b_button_r('Sub')) call b_open_popup('sub')
      if (b_begin_popup('sub')) then
         npopup_open(2) = npopup_open(2) + 1_int32
         call popup_window('sub popup')
         if (b_sel('Sub 1')) continue
         if (b_sel('Sub 2')) continue
         call b_end_popup()
      endif
      call b_end_popup()
   endif
   endsubroutine b_menu

   subroutine b_ctx_item()
   !< `BeginPopupContextItem("ctx item")` over the last item.
   logical :: ob !< Result.

   ob = ui_begin_popup_context_item(ctx, 'ctx item')
   call expect(fl() // 'BeginPopupContextItem', ob)
   if (.not. ob) return
   npopup_open(3) = npopup_open(3) + 1_int32
   call popup_window('ctx item popup')
   if (b_sel('Ctx A')) continue
   if (b_sel('Ctx B')) continue
   call b_end_popup()
   endsubroutine b_ctx_item

   subroutine b_ctx_window()
   !< `BeginPopupContextWindow()` of the current window.
   logical :: ob !< Result.

   ob = ui_begin_popup_context_window(ctx)
   call expect(fl() // 'BeginPopupContextWindow', ob)
   if (.not. ob) return
   npopup_open(4) = npopup_open(4) + 1_int32
   call popup_window('window ctx popup')
   if (b_sel('Win ctx 1')) continue
   if (b_sel('Win ctx 2')) continue
   call b_end_popup()
   endsubroutine b_ctx_window

   subroutine b_ctx_void()
   !< `BeginPopupContextVoid()`.
   logical :: ob !< Result.

   ob = ui_begin_popup_context_void(ctx)
   call expect(fl() // 'BeginPopupContextVoid', ob)
   if (.not. ob) return
   npopup_open(5) = npopup_open(5) + 1_int32
   call popup_window('void ctx popup')
   if (b_sel('Void 1')) continue
   if (b_sel('Void 2')) continue
   call b_end_popup()
   endsubroutine b_ctx_void

   subroutine b_list_dear(k, label)
   !< `ListBox` of 20 rows, 5 high.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pb    !< Result.

   pb = ui_list_box(ctx, label, cur_b(k), items_rows, 5_int32)
   call status(label)
   call picked(k, label, pb)
   endsubroutine b_list_dear

   subroutine b_list_fig(k, label, height)
   !< FIGURE's list box: `BeginListBox((0, h))`, a list clipper of the rows' height, the current item included,
   !< selectables, the current one the default focus.
   integer(int32),   intent(in) :: k      !< Which.
   character(len=*), intent(in) :: label  !< Label.
   real(c_float),    intent(in) :: height !< Height.
   type(ui_list_clipper)        :: clip   !< Clipper.
   logical                      :: ob     !< Open.
   logical                      :: sb     !< Step.
   logical                      :: pb     !< A selectable.
   logical                      :: changed_b !< Picked.
   real(c_float)                :: rb     !< Rows' height.
   integer(int32)               :: i, n   !< Item, items.

   n = size(items_fig, kind=int32)
   ob = ui_begin_list_box(ctx, label, 0.0_c_float, height)
   call expect(fl() // label // ': BeginListBox', ob)
   changed_b = .false.
   if (ob) then
      rb = ui_get_text_line_height_with_spacing(ctx)
      call expect(fl() // label // ': rows height', rb)
      call ui_clipper_begin(clip, ctx, n, rb)
      if (cur_b(k) >= 0_int32 .and. cur_b(k) < n) call ui_clipper_include_item(clip, cur_b(k))
      do
         sb = ui_clipper_step(clip, ctx)
         call expect(fl() // label // ': clipper step', sb)
         if (.not. sb) exit
         call expect(fl() // label // ': clipper range', [clip%display_start, clip%display_end])
         nclip_steps = nclip_steps + 1_int32
         do i = clip%display_start, clip%display_end - 1_int32
            call ui_push_id_int(ctx, i)
            pb = ui_selectable(ctx, trim(items_fig(i + 1_int32)), i == cur_b(k))
            call status(label // ':' // trim(items_fig(i + 1_int32)))
            if (i == cur_b(k)) call ui_set_item_default_focus(ctx)
            if (pb) then
               cur_b(k) = i
               changed_b = .true.
            endif
            call ui_pop_id(ctx)
         enddo
      enddo
      call ui_end_list_box(ctx)
   endif
   call status(label)
   call picked(k, label, changed_b)
   endsubroutine b_list_fig

   subroutine b_list_plain(k, label)
   !< A list box of 200 pixels' width and the default height, of four selectables.
   integer(int32),   intent(in) :: k     !< Which.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: ob    !< Open.
   logical                      :: pb    !< A selectable.
   logical                      :: changed_b !< Picked.
   integer(int32)               :: i     !< Item.

   ob = ui_begin_list_box(ctx, label, 200.0_c_float, 0.0_c_float)
   call expect(fl() // label // ': BeginListBox', ob)
   changed_b = .false.
   if (ob) then
      do i = 1_int32, 4_int32
         pb = ui_selectable(ctx, trim(ITEMS_PLAIN(i)), i - 1_int32 == cur_b(k))
         call status(label // ':' // trim(ITEMS_PLAIN(i)))
         if (pb) then
            cur_b(k) = i - 1_int32
            changed_b = .true.
         endif
      enddo
      call ui_end_list_box(ctx)
   endif
   call status(label)
   call picked(k, label, changed_b)
   endsubroutine b_list_plain

   subroutine status(label)
   !< The last item's queries and rect checked; the rect recorded for the script.
   character(len=*), intent(in) :: label  !< The item.
   logical                      :: qb(NQ) !< Answers.
   integer(int32)               :: k      !< Query.

   qb(1) = ui_is_item_hovered(ctx)
   qb(2) = ui_is_item_active(ctx)
   qb(3) = ui_is_item_activated(ctx)
   qb(4) = ui_is_item_deactivated(ctx)
   qb(5) = ui_is_item_deactivated_after_edit(ctx)
   qb(6) = ui_is_item_edited(ctx)
   qb(7) = ui_is_item_toggled_open(ctx)
   qb(8) = ui_is_item_clicked(ctx, 0_int32)
   qb(9) = ui_is_item_visible(ctx)
   qb(10) = ui_is_item_focused(ctx)
   nitems = nitems + 1_int64
   do k = 1_int32, NQ
      if (qb(k)) qtrue(k) = qtrue(k) + 1_int32
   enddo
   call expect(fl() // label // ': item', qb, ctx%last_item_rect)
   call record(label, ctx%last_item_rect)
   call check_alpha(label)
   endsubroutine status

   subroutine check_alpha(label)
   !< The style's alpha checked.
   character(len=*), intent(in) :: label !< Where.

   call expect(fl() // label // ': alpha', ctx%style%alpha)
   endsubroutine check_alpha

   subroutine pressed(label, pb)
   !< A widget's result checked; counted when true.
   character(len=*), intent(in) :: label !< The widget.
   logical,          intent(in) :: pb    !< Result.

   call expect(fl() // label // ': pressed', pb)
   if (pb) npressed = npressed + 1_int32
   endsubroutine pressed

   subroutine b_button(label)
   !< `Button(label)`.
   character(len=*), intent(in) :: label !< Label.

   call pressed(label, ui_button(ctx, label))
   call status(label)
   endsubroutine b_button

   subroutine b_text(text)
   !< `TextUnformatted(text)`.
   character(len=*), intent(in) :: text !< Text.

   call ui_text(ctx, text)
   endsubroutine b_text

   subroutine record(label, r)
   !< Keep an item's rect by label.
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

   subroutine fail(msg)
   !< A failure of the test's own (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_popup: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   function fl() result(s)
   !< The labels' prefix: `f<frame> `.
   character(len=:), allocatable :: s !< Prefix.

   s = 'f' // itoa(frame_now) // ' '
   endfunction fl

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa
endmodule figure_test_ui_popup_state

program figure_test_ui_popup
!< figure_test_ui_popup, the Fortran core's combos, list boxes and popups against recorded values.
!<
!< szaghi/figure#15 P19, P22, P27 (K12): see figure_test_ui_popup_state.
use figure_test_ui_popup_state, only : run

implicit none

call run()
endprogram figure_test_ui_popup
