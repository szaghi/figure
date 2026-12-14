!< figure_test_ui_figure_state, figure_test_ui_figure's state, UI, events and checks.
module figure_test_ui_figure_state
!< figure_test_ui_figure_state, figure_test_ui_figure's state, UI, events and checks.
!<
!< szaghi/figure#15 P19, P27 (K12): implementation B's last widgets of FIGURE's public API (figure_ui_widgets_figure),
!< checked against the values recorded from B where it equalled Dear ImGui's and the native layer's (figure_test_b_ui,
!< figure_test_expect: the frames' draw lists to the bit, the last picture at 0 pixels over threshold 2). A headless
!< application gives the fonts; B's context, set up as Dear ImGui's was, runs NF frames: before each frame scripted mouse
!< and key events are queued, then the UI is built in four windows: text links (`TextLink`, after a text, after a
!< button on a framed line, and `TextLinkOpenURL`) and tool buttons (`ui_fig_tool_button`: selected in the style's
!< accent, a given width, a given height and an accent, toggled by its clicks); splitters (`ui_fig_splitter` across and
!< down, the least size given and the frame height's) around range drags (`ui_fig_drag_range` of int32, int64, real32
!< with a format, real64, one whose lower end is fixed: read-only); list boxes (`ui_fig_list_box`, the default height
!< and a height in pixels, rows clipped and scrolled by the wheel); a canvas (`ui_fig_canvas`, its three buttons, a
!< double click, a drag with Ctrl held, the wheel it owns) in a window scrolled by the wheel elsewhere.
!<
!< Checked on each frame: every widget's result (`: pressed`) and the program variables it changes (the splitters'
!< sizes, the ranges' ends, the list boxes' current items, every field of the canvas's event, `SetItemKeyOwner`'s
!< results), after each widget the last item's queries and rect (`: item`), the style's alpha and the mouse cursor asked
!< for, the canvas window's scroll; each frame's draw data, the last frame's picture. The URL B's `TextLinkOpenURL`
!< gives the context's `open_in_shell` (G3, H7) is the link's, opened once. The link to a URL is hovered for three
!< frames at most: a tooltip of it (`SetItemTooltip`, P22) needs the mouse to rest on it longer.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real32, real64
use figure, only : app_object
use figure_icons, only : ICON_HOME, ICON_FOLDER, ICON_STAR
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiMod_Ctrl, &
                                ImGuiSliderFlags_AlwaysClamp, ImGuiSliderFlags_ClampZeroRange, &
                                ImGuiKey_MouseWheelY, ImGuiKey_MouseWheelX
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel, io_add_key
use figure_ui_layout, only : ui_same_line, ui_dummy, ui_get_scroll_y
use figure_ui_render, only : ui_render, ui_texture_of
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_widgets_figure
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 140_int32          !< Frames.
integer(int32), parameter :: MAXREC = 96_int32       !< Item rects recorded.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: NQ = 10_int32           !< Item queries checked.
integer(int32), parameter :: NROWS = 12_int32        !< The long list box's items.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters the UI uses, loaded before the frames.
character(len=*), parameter :: QNAME(NQ) = [character(len=20) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'deactivated-edit', 'edited', 'toggled-open', 'clicked', 'visible', &
                                            'focused'] !< The queries' names.
character(len=12), parameter :: ITEMS(NROWS) = [character(len=12) :: 'Amber', 'Bravo', 'Cobalt', 'Delta', 'Ember', &
                                                 'Foxtrot', 'Golf', 'Hotel', 'India', 'Juliett', 'Kilo', 'Lima'] !< Items.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< Failures of the test's own.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
character(len=:), allocatable :: url_b           !< The URL B's link opened (`ctx%open_in_shell`, G3).
integer(int32)             :: nopen_b = 0_int32  !< Opened by B.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were checked.
integer(int64)             :: nvalues = 0_int64 !< Values checked (sizes, ends, items, events' fields).
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true.
integer(int32)             :: npressed = 0_int32 !< Widgets returning true.
integer(int32)             :: ncursor = 0_int32 !< Items after which a cursor other than the arrow was asked.
integer(int32)             :: ntoggled = 0_int32 !< Items toggled open (none here).
integer(int32)             :: nkeyown = 0_int32 !< Frames the canvas's SetItemKeyOwner took the wheel.
integer(int32)             :: nev(8) = 0_int32  !< Canvas events seen: clicked l/r/m, double, released, drag, wheel, ctrl.
! the program's variables
logical                    :: tsel = .false.    !< The third tool button selected.
real(real64)               :: sv_b(2) = [60.0_real64, 80.0_real64]      !< The panes across: sizes.
real(real64)               :: sh_b(2) = [150.0_real64, 150.0_real64]    !< The panes side by side: sizes.
integer(int32)             :: ri_b(2) = [10_int32, 60_int32]           !< int32 range.
integer(int64)             :: rl_b(2) = [-5_int64, 5000000000_int64]   !< int64 range.
real(real32)               :: rf_b(2) = [0.25_real32, 0.75_real32]    !< real32 range.
real(real64)               :: rd_b(2) = [-1.5_real64, 2.5_real64]     !< real64 range.
integer(int32)             :: rx_b(2) = [0_int32, 0_int32]            !< A range fixed at its lower bound.
integer(int32)             :: cur_b(2) = [2_int32, -1_int32]          !< The list boxes' current items.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s  !< Frame, counter.
   logical        :: ok    !< Passed.
   logical        :: ok_e  !< The recorded checks passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_figure: next_frame returned false headless'
   enddo
   call b_ui_setup(ctx, W, H, GLYPHS)
   call expect('style: colours', reshape(ctx%style%colors, [size(ctx%style%colors)]))
   url_b = ''
   ctx%open_in_shell => open_in_shell_b
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) call end_frame()
      call new_frame(f)
      frame_now = f
      call script()
   enddo
   call end_frame()
   call b_ui_picture('last frame', bframe, W, H)
   call app%destroy()
   write(output_unit, '(3A,I0)') 'figure_test_ui_figure: URL opened by B "', url_b, '", ', nopen_b
   write(output_unit, '(A,I0)') 'figure_test_ui_figure: frames checked ', nframes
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
   write(output_unit, '(A,I0)') 'figure_test_ui_figure: frames the canvas took the wheel (SetItemKeyOwner) ', nkeyown
   call expect_done(ok_e)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. npressed >= 8_int32 .and. ncursor > 0_int32 .and. &
        all(nev > 0_int32) .and. all(qtrue([1, 2, 3, 4, 5, 6, 8, 9]) > 0_int32) .and. tsel .and. &
        any(sv_b /= [60.0_real64, 80.0_real64]) .and. any(sh_b /= [150.0_real64, 150.0_real64]) .and. &
        any(ri_b /= [10_int32, 60_int32]) .and. any(rl_b /= [-5_int64, 5000000000_int64]) .and. &
        any(rf_b /= [0.25_real32, 0.75_real32]) .and. any(rd_b /= [-1.5_real64, 2.5_real64]) .and. &
        all(rx_b == [0_int32, 0_int32]) .and. cur_b(1) /= 2_int32 .and. cur_b(2) >= 0_int32 .and. &
        url_b == 'https://example.org/figure' .and. nopen_b == 1_int32 .and. nkeyown > 0_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_figure: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine new_frame(f)
   !< B's `NewFrame` of frame `f`: its time step and the last frame's `WantTextInput` checked, then given.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: wt !< A text field wanted the keys last frame.

   wt = ctx%want_text_input
   call expect('f' // itoa(f) // ' new frame: want text, dt', [wt], [B_DT])
   call ui_new_frame(ctx, B_DT, wt)
   endsubroutine new_frame

   subroutine end_frame()
   !< B's frame ended and rendered; its draw data checked.

   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   endsubroutine end_frame

   function open_in_shell_b(url) result(opened)
   !< B's `Platform_OpenInShellFn` here: the URL recorded (as the native layer's in headless mode, which opens nothing).
   character(len=*), intent(in) :: url    !< URL.
   logical                      :: opened !< Opened.

   url_b = url
   nopen_b = nopen_b + 1_int32
   opened = .true.
   endfunction open_in_shell_b

   ! events

   subroutine e_pos(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_move(dx, dy)
   !< A mouse move by an offset.
   real(c_float), intent(in) :: dx !< Abscissa's change.
   real(c_float), intent(in) :: dy !< Ordinate's change.

   call e_pos(ctx%io%mouse_pos(1) + dx, ctx%io%mouse_pos(2) + dy)
   endsubroutine e_move

   subroutine e_btn(button, down)
   !< A mouse button event.
   integer(int32), intent(in) :: button !< Button (0 left, 1 right, 2 middle).
   logical,        intent(in) :: down   !< Pressed.

   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel event.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine e_wheel

   subroutine e_ctrl(down)
   !< The Ctrl modifier.
   logical, intent(in) :: down !< Pressed.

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

   subroutine script()
   !< The windows and items of a frame.
   logical :: vb !< Begin's result.

   call b_window('Texts', 10.0_c_float, 10.0_c_float, 380.0_c_float, 250.0_c_float, vb)
   if (vb) then
      call b_text('Read the')
      call b_same_line()
      call b_link('manual')
      call b_same_line()
      call b_text('now.')
      call b_link('Docs##second')
      call b_link('Website', 'https://example.org/figure')
      call b_button('Btn')
      call b_same_line()
      call b_link('After button')
      if (b_tool('Home', ICON_HOME, 0.0_real64, 0.0_real64, .true., &
                 [0.0_real64, 0.0_real64, 0.0_real64, -1.0_real64])) continue
      call b_same_line()
      if (b_tool('Files##t2', ICON_FOLDER, 90.0_real64, 0.0_real64, .false., &
                 [0.9_real64, 0.3_real64, 0.2_real64, 1.0_real64])) continue
      call b_same_line()
      if (b_tool('Star', ICON_STAR, 0.0_real64, 70.0_real64, tsel, [0.2_real64, 0.7_real64, 0.3_real64, 1.0_real64])) &
         tsel = .not. tsel
   endif
   call ui_end(ctx)
   call b_window('Panes', 400.0_c_float, 10.0_c_float, 390.0_c_float, 290.0_c_float, vb)
   if (vb) then
      call b_text('Top pane')
      call b_splitter('##hsplit', .true., sv_b, -1.0_real64)
      call b_text('Bottom pane')
      call b_range_i32('Int range', ri_b, 0_int32, 100_int32)
      call b_range_i64('Long range', rl_b, -100_int64, 9000000000_int64)
      call b_range_r32('Float range', rf_b, 0.0_real32, 1.0_real32, '%.2f')
      call b_range_r64('Double range', rd_b, -10.0_real64, 10.0_real64)
      call b_range_i32('Fixed', rx_b, 0_int32, 100_int32)
      call b_splitter('##vsplit', .false., sh_b, 30.0_real64)
   endif
   call ui_end(ctx)
   call b_window('Lists', 10.0_c_float, 270.0_c_float, 380.0_c_float, 320.0_c_float, vb)
   if (vb) then
      call b_list('Pick', 1_int32, ITEMS, 0.0_real64)
      call b_list('Short##l2', 2_int32, ITEMS(1:3), 60.0_real64)
      call b_text('After the lists')
   endif
   call ui_end(ctx)
   call b_window('Canvas', 400.0_c_float, 310.0_c_float, 390.0_c_float, 280.0_c_float, vb)
   if (vb) then
      call b_text('Above the canvas')
      call b_canvas('canvas', -10.0_real64, 120.0_real64)
      call b_text('After the canvas')
      call ui_dummy(ctx, 10.0_c_float, 300.0_c_float)
      call expect(fl() // 'Canvas: scroll', ui_get_scroll_y(ctx))
   endif
   call ui_end(ctx)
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

   subroutine b_text(text)
   !< `TextUnformatted`.
   character(len=*), intent(in) :: text !< Text.

   call ui_text(ctx, text)
   call status(text)
   endsubroutine b_text

   subroutine b_same_line()
   !< `SameLine()`.

   call ui_same_line(ctx)
   endsubroutine b_same_line

   subroutine b_button(label)
   !< `Button`.
   character(len=*), intent(in) :: label !< Label.

   call pressed(label, ui_button(ctx, label))
   call status(label)
   endsubroutine b_button

   subroutine b_link(label, url)
   !< `TextLink`, or `TextLinkOpenURL` with a URL.
   character(len=*), intent(in)           :: label !< Label.
   character(len=*), intent(in), optional :: url   !< URL.

   if (present(url)) then
      call pressed(label, ui_text_link_open_url(ctx, label, url))
   else
      call pressed(label, ui_text_link(ctx, label))
   endif
   call status(label)
   endsubroutine b_link

   function b_tool(label, icon, width, height, selected, accent) result(res)
   !< `ui_fig_tool_button`.
   character(len=*), intent(in) :: label     !< Label.
   character(len=*), intent(in) :: icon      !< Icon.
   real(real64),     intent(in) :: width     !< Width.
   real(real64),     intent(in) :: height    !< Height.
   logical,          intent(in) :: selected  !< Selected.
   real(real64),     intent(in) :: accent(4) !< Accent.
   logical                      :: res       !< Clicked.

   res = ui_fig_tool_button(ctx, label, icon, width, height, selected, accent)
   call pressed(label, res)
   call status(label)
   endfunction b_tool

   subroutine b_splitter(id, vertical, sb, min_size)
   !< `ui_fig_splitter`; the sizes checked to the bit.
   character(len=*), intent(in)    :: id       !< Identifier.
   logical,          intent(in)    :: vertical !< The panes one above the other.
   real(real64),     intent(inout) :: sb(2)    !< Sizes.
   real(real64),     intent(in)    :: min_size !< Least size.
   logical                         :: cb       !< Changed.

   cb = ui_fig_splitter(ctx, id, vertical, sb, min_size)
   call pressed(id, cb)
   nvalues = nvalues + 2_int64
   call expect(fl() // id // ': sizes', sb)
   call status(id)
   endsubroutine b_splitter

   subroutine b_range_i32(label, vb, vmin, vmax)
   !< `ui_fig_drag_range` of int32 ends.
   character(len=*), intent(in)    :: label      !< Label.
   integer(int32),   intent(inout) :: vb(2)      !< Ends.
   integer(int32),   intent(in)    :: vmin, vmax !< Bounds.

   call pressed(label, ui_fig_drag_range(ctx, label, vb(1), vb(2), 1.0_c_float, vmin, vmax, flags=range_flags()))
   nvalues = nvalues + 2_int64
   call expect(fl() // label // ': ends', vb)
   call status(label)
   endsubroutine b_range_i32

   subroutine b_range_i64(label, vb, vmin, vmax)
   !< `ui_fig_drag_range` of int64 ends.
   character(len=*), intent(in)    :: label      !< Label.
   integer(int64),   intent(inout) :: vb(2)      !< Ends.
   integer(int64),   intent(in)    :: vmin, vmax !< Bounds.

   call pressed(label, ui_fig_drag_range(ctx, label, vb(1), vb(2), 1.0_c_float, vmin, vmax, flags=range_flags()))
   nvalues = nvalues + 2_int64
   call expect(fl() // label // ': low end', vb(1))
   call expect(fl() // label // ': high end', vb(2))
   call status(label)
   endsubroutine b_range_i64

   subroutine b_range_r32(label, vb, vmin, vmax, format)
   !< `ui_fig_drag_range` of real32 ends, with a format.
   character(len=*), intent(in)    :: label      !< Label.
   real(real32),     intent(inout) :: vb(2)      !< Ends.
   real(real32),     intent(in)    :: vmin, vmax !< Bounds.
   character(len=*), intent(in)    :: format     !< Format.

   call pressed(label, ui_fig_drag_range(ctx, label, vb(1), vb(2), 0.01_c_float, vmin, vmax, format, range_flags()))
   nvalues = nvalues + 2_int64
   call expect(fl() // label // ': ends', vb)
   call status(label)
   endsubroutine b_range_r32

   subroutine b_range_r64(label, vb, vmin, vmax)
   !< `ui_fig_drag_range` of real64 ends, the default format.
   character(len=*), intent(in)    :: label      !< Label.
   real(real64),     intent(inout) :: vb(2)      !< Ends.
   real(real64),     intent(in)    :: vmin, vmax !< Bounds.

   call pressed(label, ui_fig_drag_range(ctx, label, vb(1), vb(2), 0.1_c_float, vmin, vmax, flags=range_flags()))
   nvalues = nvalues + 2_int64
   call expect(fl() // label // ': ends', vb)
   call status(label)
   endsubroutine b_range_r64

   pure function range_flags() result(f)
   !< The flags `ig_drag_range` gives (figure_numbers' `range_core`).
   integer(int32) :: f !< Flags.

   f = ior(int(ImGuiSliderFlags_AlwaysClamp, int32), int(ImGuiSliderFlags_ClampZeroRange, int32))
   endfunction range_flags

   subroutine b_list(label, k, items_in, height)
   !< `ui_fig_list_box` of the list box `k`'s current item.
   character(len=*), intent(in) :: label       !< Label.
   integer(int32),   intent(in) :: k           !< List box.
   character(len=*), intent(in) :: items_in(:) !< Items.
   real(real64),     intent(in) :: height      !< Height.

   call pressed(label, ui_fig_list_box(ctx, label, cur_b(k), items_in, height))
   nvalues = nvalues + 1_int64
   call expect(fl() // label // ': current', cur_b(k))
   call status(label)
   endsubroutine b_list

   subroutine b_canvas(id, width, height)
   !< `ui_fig_canvas`; every field of the event checked, then `SetItemKeyOwner` of the wheel.
   character(len=*), intent(in) :: id     !< Identifier.
   real(real64),     intent(in) :: width  !< Width.
   real(real64),     intent(in) :: height !< Height.
   type(ui_canvas_event)        :: eb     !< Event.
   logical                      :: kb     !< SetItemKeyOwner's result.

   call ui_fig_canvas(ctx, id, width, height, eb)
   nvalues = nvalues + 32_int64
   call expect(fl() // 'canvas: event', [eb%hovered, eb%active, eb%clicked, eb%double_clicked, eb%down, eb%released, &
                                         eb%ctrl, eb%shift, eb%alt, eb%super], &
               [eb%mouse, eb%drag, eb%delta, eb%wheel, eb%wheel_h, eb%origin, eb%size])
   if (eb%clicked(1)) nev(1) = nev(1) + 1_int32
   if (eb%clicked(2)) nev(2) = nev(2) + 1_int32
   if (eb%clicked(3)) nev(3) = nev(3) + 1_int32
   if (eb%double_clicked(1)) nev(4) = nev(4) + 1_int32
   if (any(eb%released)) nev(5) = nev(5) + 1_int32
   if (any(eb%drag /= 0.0_c_float)) nev(6) = nev(6) + 1_int32
   if (eb%wheel /= 0.0_c_float) nev(7) = nev(7) + 1_int32
   if (eb%ctrl .and. eb%active) nev(8) = nev(8) + 1_int32
   ! G3 H9: SetItemKeyOwner(key) on the canvas (the item drawn last), B's public ui_set_item_key_owner
   kb = ui_set_item_key_owner(ctx, int(ImGuiKey_MouseWheelY, int32))
   call expect(fl() // 'canvas: key owner (MouseWheelY)', kb)
   if (kb) nkeyown = nkeyown + 1_int32
   kb = ui_set_item_key_owner(ctx, int(ImGuiKey_MouseWheelX, int32))
   call expect(fl() // 'canvas: key owner (MouseWheelX)', kb)
   call status(id)
   endsubroutine b_canvas

   subroutine status(label)
   !< The last item's queries and rect, the style's alpha and the mouse cursor checked; the rect recorded for the script.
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
   if (qb(7)) ntoggled = ntoggled + 1_int32
   call expect(fl() // label // ': item', qb, ctx%last_item_rect)
   call record(label, ctx%last_item_rect)
   call expect(fl() // label // ': alpha', ctx%style%alpha)
   call expect(fl() // label // ': cursor', ctx%mouse_cursor)
   if (ctx%mouse_cursor /= 0_int32) ncursor = ncursor + 1_int32
   endsubroutine status

   subroutine pressed(label, pb)
   !< A widget's result checked; counted when true.
   character(len=*), intent(in) :: label !< The widget.
   logical,          intent(in) :: pb    !< Result.

   call expect(fl() // label // ': pressed', pb)
   if (pb) npressed = npressed + 1_int32
   endsubroutine pressed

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
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_figure: FAIL ', msg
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
endmodule figure_test_ui_figure_state

program figure_test_ui_figure
!< figure_test_ui_figure, the Fortran core's text links, splitter and FIGURE's own widgets: results, values, item
!< queries, draw data, the last picture, against the values recorded from B where it equalled Dear ImGui's.
!<
!< szaghi/figure#15 P19, P27 (K12): see figure_test_ui_figure_state.
use figure_test_ui_figure_state, only : run

implicit none

call run()
endprogram figure_test_ui_figure
