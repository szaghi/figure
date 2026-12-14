!< figure_test_ui_frame_state, figure_test_ui_frame's state and checks.
module figure_test_ui_frame_state
!< figure_test_ui_frame_state, figure_test_ui_frame's state and checks.
!<
!< szaghi/figure#15 P17-P18, P27 (K12): implementation B draws its own frames, checked against the values recorded from
!< B where it equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs: each frame's draw lists to the bit, the
!< last frame's picture at 0 pixels over threshold 2). A headless application gives the fonts; B's context, set up as
!< Dear ImGui's was (figure_test_b_ui), runs NF frames; before each frame scripted mouse events are queued to it, then
!< the UI is built: a titled window with a menu bar (texts: plain, coloured, disabled, wrapped, label + value, bullet
!< text, bullets, separators and separator texts, one cut with an ellipsis, an aligned text cut with an ellipsis;
!< buttons, small and arrow buttons, an invisible button, a dummy; a child window with a border and a scrollbar), a
!< scrolled window with both scrollbars, a collapsed window, a window with a close button. The mouse hovers and holds
!< the buttons (their hovered and active colours), the collapse and close buttons, the resize grip and a resize border,
!< the scrollbars (dragged, wheeled), and finally closes a window. A fifth window calls the render helpers directly
!< (frames with and without borders and rounding, arrows, a bullet, a check mark, progress fills through the rounded
!< corners, alpha checkerboards, clipped, cut, hidden and wrapped texts, the navigation cursor of the focused item),
!< and the background and foreground lists are drawn on some frames.
!<
!< G3 (H7) adds NCUR frames after the script: the software mouse cursor (B's `ctx%mouse_draw_cursor`) of each shape in
!< turn (`SetMouseCursor`, `ImGuiMouseCursor_None` included) at mouse positions inside, on the edges of and outside
!< the display, and `RenderMouseCursor` called directly with each shape at scales 0.5 to 3, culled and out-of-range
!< shapes included (the wait and progress cursors' arc at the time `g.Time`, B's time at the start the headless
!< application's); and the samplers' callbacks FIGURE puts around a user image (`ui_fig_texture_sampling` with
!< `ctx%draw_callbacks` set) inside a scrolled window.
!<
!< Checked (labels `f<frame> ...`, recorded when they change): each window's `Begin` result, the close flag, each
!< button's result; each frame's draw data (`f<frame> frame`: commands with their kinds, a draw or a callback,
!< indices, vertices); the last frame's picture; at the start the time, the style's colours and the glyphs' text size.
!< The test's own conditions: buttons pressed, frames hovered and active, the window closed, callback commands in the
!< frames after the script.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiDir_Up, ImGuiDir_Down, ImDrawFlags_RoundTopLeft, ImGuiWindowFlags_MenuBar,        &
                                ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_NoDocking,                    &
                                ImGuiChildFlags_Borders, ImGuiCond_FirstUseEver, ImGuiDir_Left, ImGuiDir_Right
use figure_core_state, only : cs_ctx
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line, ui_dummy, ui_invisible_button, ui_push_text_wrap_pos, ui_pop_text_wrap_pos
use figure_ui_render, only : ui_render, ui_render_frame, ui_render_frame_border, ui_render_arrow,                     &
                             ui_render_bullet, ui_render_check_mark, ui_render_rect_filled_in_range_h,                  &
                             ui_render_color_rect_with_alpha_checkerboard, ui_render_nav_cursor, ui_render_text_clipped, &
                             ui_render_text_ellipsis, ui_render_text, ui_render_text_wrapped, ui_background_draw_list,  &
                             ui_foreground_draw_list, UI_NAV_CURSOR_COMPACT, UI_NAV_CURSOR_ALWAYS_DRAW,              &
                             ui_render_mouse_cursor, ui_fig_texture_sampling, UI_CURSOR_WHITE, UI_CURSOR_BLACK,      &
                             UI_CURSOR_SHADOW
use figure_ui_drawlist, only : ui_dl_add_rect_filled
use figure_ui_widgets
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF0 = 68_int32          !< The script's frames.
integer(int32), parameter :: NCUR = 24_int32         !< Frames after it: the software cursor, the samplers' callbacks.
integer(int32), parameter :: NF = NF0 + NCUR         !< Frames.
real(c_float),  parameter :: CUR_POS(2, NCUR) = reshape([ & !< The mouse in those frames.
   100.0_c_float, 100.0_c_float, 400.5_c_float, 300.25_c_float, 2.0_c_float, 2.0_c_float, &
   797.0_c_float, 597.0_c_float, -5.0_c_float, 300.0_c_float, 300.0_c_float, -8.0_c_float, &
   -100.0_c_float, -100.0_c_float, 650.75_c_float, 120.5_c_float, 20.0_c_float, 580.0_c_float, &
   790.0_c_float, 10.0_c_float, 500.0_c_float, 500.0_c_float, 123.4_c_float, 456.7_c_float, &
   60.0_c_float, 60.0_c_float, 700.0_c_float, 300.0_c_float, 30.0_c_float, 200.0_c_float, &
   250.0_c_float, 250.0_c_float, 799.5_c_float, 599.5_c_float, 0.0_c_float, 0.0_c_float, &
   410.0_c_float, 40.0_c_float, 380.0_c_float, 420.0_c_float, 555.0_c_float, 333.0_c_float, &
   90.0_c_float, 590.0_c_float, -13.0_c_float, 612.0_c_float, 812.0_c_float, 300.0_c_float], [2, NCUR])
real(c_float),  parameter :: CUR_SCALE(5) = [0.5_c_float, 1.0_c_float, 1.25_c_float, 2.0_c_float, 3.0_c_float] !< Scales
                                                     !< of the direct `RenderMouseCursor` calls.
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters the UI uses, loaded before the frames.

type(app_object)           :: app               !< Application (the fonts, the time).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< Failures of the test's own.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
integer(int64)             :: ncallbacks = 0_int64 !< Callback commands.
integer(int32)             :: ncursor_frames = 0_int32 !< Frames after the script with the foreground list used.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
logical                    :: open_b = .true.   !< The close flag.
integer(int32)             :: npressed = 0_int32 !< Buttons pressed.
integer(int32)             :: nhover_frames = 0_int32 !< Frames with an item hovered.
integer(int32)             :: nactive_frames = 0_int32 !< Frames with an item active.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f    !< Frame.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.
   logical        :: wt   !< Text input wanted last frame.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_frame: next_frame returned false headless'
   enddo
   call b_ui_setup(ctx, W, H, GLYPHS)
   ctx%io%time = cs_ctx%io%time ! G3: the time as the application's (the wait cursor's arc turns with it)
   ctx%draw_callbacks = .true. ! the samplers' callbacks
   call expect('io time at the start', ctx%io%time)
   call expect('style: colours', reshape(ctx%style%colors, [size(ctx%style%colors)]))
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         call check_frame()
      endif
      wt = ctx%want_text_input
      call ui_new_frame(ctx, B_DT, wt)
      frame_now = f
      call script(f)
      if (f > NF0) call cursors(f - NF0)
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   call check_frame()
   call b_ui_picture('last frame', bframe, W, H)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,L1)') 'figure_test_ui_frame: frames checked ', nframes, ', pressed ', &
      npressed, ', frames hovered ', nhover_frames, ', frames active ', nactive_frames, ', closed ', .not. open_b
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_frame: callback commands ', ncallbacks, &
      ', frames with the software cursor ', ncursor_frames
   call expect_done(ok_e)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. npressed >= 2_int32 .and. &
        nhover_frames >= 15_int32 .and. nactive_frames >= 8_int32 .and. .not. open_b .and. &
        ncallbacks >= int(2_int32 * (NCUR - 1_int32), int64)
   write(output_unit, '(A,I0)') 'figure_test_ui_frame: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine check_frame()
   !< A frame's draw data checked; its callback commands counted.
   integer(int32) :: l, c !< List, command.

   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   do l = 1_int32, bframe%nlists
      do c = 1_int32, bframe%lists(l)%ncmd
         if (bframe%lists(l)%kind(c) /= 0_int32) ncallbacks = ncallbacks + 1_int64
      enddo
   enddo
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
   if (w == 0_int32) error stop 'figure_test_ui_frame: a window of the script is missing'
   endfunction wnd

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: m(2) !< Mouse.
   integer(int32)             :: w    !< Window.

   m = ctx%io%mouse_pos
   select case (f)
   case (4) ! hover a button
      call aim('Hover me')
   case (7) ! press and hold another, release: pressed
      call aim('Press me')
   case (9)
      call e_btn(.true.)
   case (12)
      call e_btn(.false.)
   case (14) ! hover the close button, hold it, leave it, release
      call aim('#CLOSE')
   case (16)
      call e_btn(.true.)
   case (18)
      call e_pos(m(1) - 60.0_c_float, m(2) + 40.0_c_float)
   case (20)
      call e_btn(.false.)
   case (22) ! hover the collapse button
      call aim('#COLLAPSE')
   case (24) ! the resize grip: hover, hold, drag, release
      w = wnd('Titled')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 4.0_c_float, &
                 ctx%windows(w)%pos(2) + ctx%windows(w)%size(2) - 4.0_c_float)
   case (26)
      call e_btn(.true.)
   case (27, 28)
      call e_pos(m(1) + 6.0_c_float, m(2) + 5.0_c_float)
   case (30)
      call e_btn(.false.)
   case (32) ! the vertical scrollbar of Scrolled: hover its grab, drag it
      w = wnd('Scrolled')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 0.5_c_float * ctx%style%scrollbar_size, &
                 ctx%windows(w)%inner_rect(2) + 12.0_c_float)
   case (34)
      call e_btn(.true.)
   case (35, 36)
      call e_pos(m(1), m(2) + 9.0_c_float)
   case (38)
      call e_btn(.false.)
   case (40) ! wheel over Scrolled
      w = wnd('Scrolled')
      call e_pos(ctx%windows(w)%pos(1) + 40.0_c_float, ctx%windows(w)%pos(2) + 60.0_c_float)
   case (41)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (43) ! the horizontal scrollbar of Scrolled: a click in its track pages
      w = wnd('Scrolled')
      call e_pos(ctx%windows(w)%inner_rect(3) - 6.0_c_float, &
                 ctx%windows(w)%pos(2) + ctx%windows(w)%size(2) - 0.5_c_float * ctx%style%scrollbar_size)
   case (44)
      call e_btn(.true.)
   case (45)
      call e_btn(.false.)
   case (47) ! the right border of Closable, hovered long enough to light up
      w = wnd('Closable')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) + 1.0_c_float, &
                 ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%size(2))
   case (51) ! a wheel over the child
      call aim('child')
   case (52)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (54) ! close Closable
      call aim('#CLOSE')
   case (55)
      call e_btn(.true.)
   case (56)
      call e_btn(.false.)
   case (58) ! click an arrow button, hover the small one
      call aim('##right')
   case (60)
      call e_btn(.true.)
   case (61)
      call e_btn(.false.)
   case (63)
      call aim('Small')
   case (66)
      call e_pos(5.0_c_float, 590.0_c_float)
   case (NF0 + 1_int32:NF)
      call e_pos(CUR_POS(1, f - NF0), CUR_POS(2, f - NF0))
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.
   integer(int32)             :: i  !< Counter.

   ! Titled: a title bar, a menu bar, every text and button kind, a child
   call ui_set_next_window_pos(ctx, 20.0_c_float, 20.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 330.0_c_float, 430.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Titled', ior(ImGuiWindowFlags_MenuBar, ImGuiWindowFlags_NoDocking))
   call expect(fpre() // 'Titled Begin', vb)
   call record_collapse()
   if (vb) then
      call ui_text(ctx, 'Plain text')
      call ui_text_colored(ctx, [1.0_c_float, 0.5_c_float, 0.25_c_float, 1.0_c_float], 'Coloured text')
      call ui_text_disabled(ctx, 'Disabled text')
      call ui_text_wrapped(ctx, 'A wrapped text that goes on and on across the window, line after line, until it ends.')
      call ui_label_text(ctx, 'Label', 'Value')
      call ui_bullet_text(ctx, 'Bullet text')
      call ui_bullet(ctx)
      call ui_text(ctx, 'after a bullet')
      call ui_separator(ctx)
      call ui_separator_text(ctx, 'Section')
      call ui_separator_text(ctx, 'A separator text label far too long for the narrow window it is drawn in##long')
      call b_button('Normal')
      call b_same_line()
      call b_button('Hover me')
      call b_same_line()
      call b_button('Press me')
      call b_small('Small')
      call b_same_line()
      call b_arrow('##left', int(ImGuiDir_Left, int32))
      call b_same_line()
      call b_arrow('##right', int(ImGuiDir_Right, int32))
      call b_button('Wide##w', 120.0_c_float, 30.0_c_float)
      call b_invisible('inv', 60.0_c_float, 20.0_c_float)
      call b_same_line()
      call ui_dummy(ctx, 40.0_c_float, 20.0_c_float)
      call ui_text_aligned(ctx, 0.0_c_float, 120.0_c_float, 'An aligned text much longer than its width')
      call ui_text_aligned(ctx, 0.5_c_float, 200.0_c_float, 'Centred')
      ! a child with a border, scrolled by the wheel
      vb = ui_begin_child(ctx, 'child', 0.0_c_float, 80.0_c_float, ImGuiChildFlags_Borders)
      call expect(fpre() // 'child BeginChild', vb)
      call record('child', ui_window_rect(ctx%windows(ctx%current_window)))
      if (vb) then
         do i = 1_int32, 7_int32
            call ui_text(ctx, 'Child line ' // itoa(i))
         enddo
      endif
      call ui_end_child(ctx)
   endif
   call ui_end(ctx)
   ! Scrolled: both scrollbars
   call ui_set_next_window_pos(ctx, 370.0_c_float, 20.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 220.0_c_float, 170.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Scrolled', ior(ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_NoDocking))
   call expect(fpre() // 'Scrolled Begin', vb)
   if (vb) then
      do i = 1_int32, 16_int32
         if (f > NF0 .and. (i == 3_int32 .or. i == 7_int32)) call b_sampling(i == 3_int32)
         call ui_text(ctx, 'Line ' // itoa(i) // ' of a content wider than its window, to scroll')
      enddo
   endif
   call ui_end(ctx)
   ! Collapsed
   call ui_set_next_window_pos(ctx, 370.0_c_float, 210.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 200.0_c_float, 100.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_collapsed(ctx, .true., ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Collapsed', ImGuiWindowFlags_NoDocking)
   call expect(fpre() // 'Collapsed Begin', vb)
   if (vb) then
      call ui_text(ctx, 'Hidden')
   endif
   call ui_end(ctx)
   ! Helpers: the render helpers called directly, the background and foreground lists on some frames
   call ui_set_next_window_pos(ctx, 370.0_c_float, 400.0_c_float, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 420.0_c_float, 190.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Helpers', ImGuiWindowFlags_NoDocking)
   call expect(fpre() // 'Helpers Begin', vb)
   if (vb) call helpers(f)
   call ui_end(ctx)
   ! Closable: a close button, closed at last
   if (open_b) then
      call ui_set_next_window_pos(ctx, 370.0_c_float, 260.0_c_float, ImGuiCond_FirstUseEver)
      call ui_set_next_window_size(ctx, 230.0_c_float, 120.0_c_float, ImGuiCond_FirstUseEver)
      vb = ui_begin(ctx, 'Closable', ImGuiWindowFlags_NoDocking, open_b)
      call expect(fpre() // 'Closable Begin', vb)
      call record_close()
      if (vb) then
         call ui_text(ctx, 'A window with a close button')
         call b_button('Inside')
      endif
      call ui_end(ctx)
      call expect(fpre() // 'Closable open', open_b)
   endif
   endsubroutine script

   subroutine b_sampling(from_texture)
   !< FIGURE's sampler callback around a user image (`fig_texture_sampling(0, from_texture)`).
   logical, intent(in) :: from_texture !< The texture's own filter (else the reset).

   call ui_fig_texture_sampling(ctx, from_texture)
   endsubroutine b_sampling

   subroutine cursors(k)
   !< The k-th frame after the script: the software cursor, its shape the k-th (from
   !< `ImGuiMouseCursor_None`, -1, to `ImGuiMouseCursor_NotAllowed`, 10, then again); two direct `RenderMouseCursor`
   !< calls, at a scale of CUR_SCALE and another shape (k = 3 and 5: culled outside the display; 7: an out-of-range
   !< shape, drawn as the arrow; 9: other colours).
   integer(int32), intent(in) :: k     !< Frame after the script, from 1.
   integer(int32)             :: shape !< Shape.
   real(c_float)              :: p(2)  !< A direct call's hot spot.
   real(c_float)              :: s     !< Its scale.
   integer(c_int32_t)         :: cf, cb, cs !< Its colours.

   ctx%mouse_draw_cursor = .true.
   shape = mod(k - 1_int32, 12_int32) - 1_int32
   call ui_set_mouse_cursor(ctx, shape)
   s = CUR_SCALE(mod(k - 1_int32, 5_int32) + 1_int32)
   p = [30.0_c_float + 33.0_c_float * real(k, c_float), 470.5_c_float + 15.25_c_float * real(mod(k, 3_int32), c_float)]
   if (k == 3_int32) p = [-100.0_c_float, -100.0_c_float]
   if (k == 5_int32) p = [real(W, c_float) + 3.0_c_float, 10.0_c_float]
   shape = mod(k + 4_int32, 11_int32)
   if (k == 7_int32) shape = 42_int32
   cf = UI_CURSOR_WHITE
   cb = UI_CURSOR_BLACK
   cs = UI_CURSOR_SHADOW
   if (k == 9_int32) then
      cf = rgba(250_int32, 200_int32, 40_int32, 255_int32)
      cb = rgba(20_int32, 40_int32, 160_int32, 200_int32)
      cs = rgba(200_int32, 0_int32, 0_int32, 90_int32)
   endif
   call ui_render_mouse_cursor(ctx, p, s, shape, cf, cb, cs)
   shape = mod(k + 7_int32, 11_int32)
   p = [p(1) + 17.5_c_float, 150.25_c_float + 9.0_c_float * real(k, c_float)]
   call ui_render_mouse_cursor(ctx, p, 1.5_c_float, shape, UI_CURSOR_WHITE, UI_CURSOR_BLACK, UI_CURSOR_SHADOW)
   if (ctx%fg_frame == ctx%frame_count) ncursor_frames = ncursor_frames + 1_int32
   endsubroutine cursors

   subroutine helpers(f)
   !< The render helpers into the current window's list, at its cursor.
   integer(int32), intent(in) :: f       !< Frame.
   real(c_float)              :: p(2)    !< Origin.
   real(c_float)              :: cr(4)   !< A clip rect.
   integer(c_int32_t)         :: c1, c2, c3 !< Colours.
   integer(int32)             :: k       !< Counter.
   real(c_float)              :: x       !< Abscissa.

   p = ctx%windows(ctx%current_window)%cursor_pos
   c1 = rgba(220_int32, 90_int32, 40_int32, 255_int32)
   c2 = rgba(60_int32, 160_int32, 220_int32, 128_int32)
   c3 = rgba(240_int32, 240_int32, 200_int32, 200_int32)
   call ui_render_frame(ctx, p(1), p(2), p(1) + 40.0_c_float, p(2) + 20.0_c_float, c1, .true., 0.0_c_float)
   call ui_render_frame(ctx, p(1) + 50.0_c_float, p(2), p(1) + 90.0_c_float, p(2) + 20.0_c_float, c2, .false., 5.0_c_float)
   call ui_render_frame_border(ctx, p(1) + 100.0_c_float, p(2), p(1) + 140.0_c_float, p(2) + 20.0_c_float, 3.0_c_float)
   call ui_render_arrow(ctx, p(1) + 150.0_c_float, p(2), c3, int(ImGuiDir_Up, int32), 0.7_c_float)
   call ui_render_arrow(ctx, p(1) + 170.5_c_float, p(2) + 0.25_c_float, c1, int(ImGuiDir_Down, int32), 1.3_c_float)
   call ui_render_bullet(ctx, p(1) + 200.0_c_float, p(2) + 10.0_c_float, c3)
   call ui_render_check_mark(ctx, p(1) + 210.0_c_float, p(2) + 2.0_c_float, c1, 14.0_c_float)
   ! the progress bar's fill, square and rounded, at fills through the corners
   cr = [p(1) + 240.0_c_float, p(2), p(1) + 360.0_c_float, p(2) + 18.0_c_float]
   call ui_render_rect_filled_in_range_h(ctx, cr, c2, cr(1), cr(1) + 50.0_c_float, 0.0_c_float)
   cr = [p(1), p(2) + 26.0_c_float, p(1) + 120.0_c_float, p(2) + 44.0_c_float]
   do k = 0_int32, 3_int32
      x = real(k, c_float) * 37.5_c_float + 2.0_c_float
      call ui_render_rect_filled_in_range_h(ctx, cr, c1, cr(1) + x * 0.1_c_float, cr(1) + x, 6.0_c_float)
   enddo
   call ui_render_rect_filled_in_range_h(ctx, cr, c3, cr(1), cr(3), 6.0_c_float)
   call ui_render_rect_filled_in_range_h(ctx, cr, c2, cr(1) + 100.0_c_float, cr(3) - 1.0_c_float, 6.0_c_float)
   call ui_render_color_rect_with_alpha_checkerboard(ctx, [p(1) + 130.0_c_float, p(2) + 26.0_c_float], &
                                                     [p(1) + 190.0_c_float, p(2) + 50.0_c_float], c2, 1.0_c_float, &
                                                     6.0_c_float, [0.0_c_float, 0.0_c_float], 0.0_c_float, 0_c_int)
   call ui_render_color_rect_with_alpha_checkerboard(ctx, [p(1) + 200.0_c_float, p(2) + 26.0_c_float], &
                                                     [p(1) + 263.0_c_float, p(2) + 51.0_c_float], c2, 0.5_c_float, &
                                                     5.0_c_float, [1.5_c_float, 2.0_c_float], 3.0_c_float, &
                                                     int(ImDrawFlags_RoundTopLeft, c_int))
   call ui_render_color_rect_with_alpha_checkerboard(ctx, [p(1) + 270.0_c_float, p(2) + 26.0_c_float], &
                                                     [p(1) + 300.0_c_float, p(2) + 50.0_c_float], c1, 1.0_c_float, &
                                                     6.0_c_float, [0.0_c_float, 0.0_c_float], 0.0_c_float, 0_c_int)
   ! texts: clipped (fine clip), ellipsis, plain, hidden after ##, wrapped
   cr = [p(1) + 10.0_c_float, p(2) + 58.0_c_float, p(1) + 90.0_c_float, p(2) + 70.0_c_float]
   call ui_render_text_clipped(ctx, [p(1), p(2) + 56.0_c_float], [p(1) + 120.0_c_float, p(2) + 76.0_c_float], &
                               'Clipped text that overflows', align=[0.5_c_float, 0.5_c_float], clip=cr)
   call ui_render_text_ellipsis(ctx, [p(1) + 130.0_c_float, p(2) + 58.0_c_float], &
                                [p(1) + 230.0_c_float, p(2) + 76.0_c_float], p(1) + 250.0_c_float, &
                                'An ellipsis after a few words')
   call ui_render_text(ctx, p(1) + 260.0_c_float, p(2) + 58.0_c_float, 'Shown##hidden', .true.)
   call ui_render_text(ctx, p(1) + 320.0_c_float, p(2) + 58.0_c_float, 'All##of it', .false.)
   call ui_render_text_wrapped(ctx, p(1), p(2) + 80.0_c_float, &
                               'Wrapped by the helper at a hundred and fifty pixels, three lines or so.', 150.0_c_float)
   ! the navigation cursor (drawn for the focused ID only), around the last button clicked
   if (ctx%nav_id /= 0_int32) then
      cr = [p(1) + 170.0_c_float, p(2) + 84.0_c_float, p(1) + 230.0_c_float, p(2) + 104.0_c_float]
      call ui_render_nav_cursor(ctx, cr, ctx%nav_id, UI_NAV_CURSOR_ALWAYS_DRAW)
      cr = [p(1) + 250.0_c_float, p(2) + 84.0_c_float, p(1) + 300.0_c_float, p(2) + 104.0_c_float]
      call ui_render_nav_cursor(ctx, cr, ctx%nav_id, ior(UI_NAV_CURSOR_ALWAYS_DRAW, UI_NAV_CURSOR_COMPACT), 2.0_c_float)
      cr = [p(1) - 3.0_c_float, p(2) + 110.0_c_float, p(1) + 400.0_c_float, p(2) + 130.0_c_float]
      call ui_render_nav_cursor(ctx, cr, ctx%nav_id, UI_NAV_CURSOR_ALWAYS_DRAW, 0.0_c_float)
   endif
   ! the background list (frames 3 to 20) and the foreground one (frames 6 to 12)
   if (f >= 3_int32 .and. f <= 20_int32) then
      call ui_background_draw_list(ctx)
      call ui_dl_add_rect_filled(ctx%bg_list, 5.0_c_float, 470.0_c_float, 300.0_c_float, 590.0_c_float, c2, 0.0_c_float, 0_c_int)
   endif
   if (f >= 6_int32 .and. f <= 12_int32) then
      call ui_foreground_draw_list(ctx)
      call ui_dl_add_rect_filled(ctx%fg_list, 300.0_c_float, 300.0_c_float, 420.0_c_float, 340.0_c_float, c3, 4.0_c_float, &
                                 0_c_int)
   endif
   call ui_dummy(ctx, 400.0_c_float, 132.0_c_float)
   endsubroutine helpers

   pure function rgba(r, g, b, a) result(col)
   !< `IM_COL32(r, g, b, a)` as an `ImU32`'s bits.
   integer(int32), intent(in) :: r, g, b, a !< Components, 0 to 255.
   integer(c_int32_t)         :: col        !< Packed colour.
   integer(int64)             :: v          !< Unsigned value.

   v = int(r, int64) + 256_int64 * (int(g, int64) + 256_int64 * (int(b, int64) + 256_int64 * int(a, int64)))
   if (v > 2147483647_int64) v = v - 4294967296_int64
   col = int(v, c_int32_t)
   endfunction rgba

   subroutine record_collapse()
   !< The current window's collapse button recorded.
   real(c_float)  :: r(4) !< Rect.
   integer(int32) :: w    !< Window.

   w = ctx%current_window
   r(1) = ctx%windows(w)%pos(1) + ctx%windows(w)%window_border_size + ctx%style%frame_padding(1)
   r(2) = ctx%windows(w)%pos(2) + ctx%style%frame_padding(2)
   r(3) = r(1) + ctx%font_size
   r(4) = r(2) + ctx%font_size
   call record('#COLLAPSE', r)
   endsubroutine record_collapse

   subroutine record_close()
   !< The current window's close button recorded, as `CloseButton` places it.
   real(c_float)  :: r(4) !< Rect.
   real(c_float)  :: x1   !< Title bar's right inside the border.
   integer(int32) :: w    !< Window.

   w = ctx%current_window
   x1 = ctx%windows(w)%pos(1) + ctx%windows(w)%size_full(1) - ctx%windows(w)%window_border_size
   r(1) = x1 - ctx%style%frame_padding(1) - ctx%font_size
   r(2) = ctx%windows(w)%pos(2) + ctx%style%frame_padding(2)
   r(3) = r(1) + ctx%font_size
   r(4) = r(2) + ctx%font_size
   call record('#CLOSE', r)
   endsubroutine record_close

   subroutine record(label, r)
   !< Keep the rect of an item by label.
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

   subroutine b_button(label, sx, sy)
   !< Button.
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: sx    !< Width.
   real(c_float),    intent(in), optional :: sy    !< Height.
   real(c_float)                          :: s(2)  !< Size.
   logical                                :: pb    !< Result.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   pb = ui_button(ctx, label, s(1), s(2))
   call expect(fpre() // label // ': pressed', pb)
   if (pb) npressed = npressed + 1_int32
   call record(label, ctx%last_item_rect)
   endsubroutine b_button

   subroutine b_small(label)
   !< SmallButton.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pb    !< Result.

   pb = ui_small_button(ctx, label)
   call expect(fpre() // label // ': pressed', pb)
   call record(label, ctx%last_item_rect)
   endsubroutine b_small

   subroutine b_arrow(label, dir)
   !< ArrowButton.
   character(len=*), intent(in) :: label !< Identifier.
   integer(int32),   intent(in) :: dir   !< Direction.
   logical                      :: pb    !< Result.

   pb = ui_arrow_button(ctx, label, dir)
   call expect(fpre() // label // ': pressed', pb)
   if (pb) npressed = npressed + 1_int32
   call record(label, ctx%last_item_rect)
   endsubroutine b_arrow

   subroutine b_invisible(label, sx, sy)
   !< InvisibleButton.
   character(len=*), intent(in) :: label !< Identifier.
   real(c_float),    intent(in) :: sx    !< Width.
   real(c_float),    intent(in) :: sy    !< Height.
   logical                      :: pb    !< Result.

   pb = ui_invisible_button(ctx, label, sx, sy)
   call expect(fpre() // label // ': pressed', pb)
   call record(label, ctx%last_item_rect)
   endsubroutine b_invisible

   subroutine b_same_line()
   !< SameLine().

   call ui_same_line(ctx)
   endsubroutine b_same_line


   ! helpers

   subroutine fail(msg)
   !< A failure of the test's own (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_frame: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   function fpre() result(s)
   !< The labels' prefix: `f<frame> `.
   character(len=:), allocatable :: s !< Prefix.

   s = 'f' // itoa(frame_now) // ' '
   endfunction fpre

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa
endmodule figure_test_ui_frame_state

program figure_test_ui_frame
!< figure_test_ui_frame, the Fortran core's own frames (texts, buttons, scrollbars, render helpers, software cursor),
!< checked against the values recorded from B where it equalled Dear ImGui's.
!<
!< szaghi/figure#15 P17-P18, P27 (K12): see figure_test_ui_frame_state.
use figure_test_ui_frame_state, only : run

implicit none

call run()
endprogram figure_test_ui_frame
