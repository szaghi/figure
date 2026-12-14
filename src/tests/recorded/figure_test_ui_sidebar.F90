!< figure_test_ui_sidebar_state, figure_test_ui_sidebar's state and checks.
module figure_test_ui_sidebar_state
!< figure_test_ui_sidebar_state, figure_test_ui_sidebar's state and checks.
!<
!< szaghi/figure#15 P18, P27 (K12): implementation B's main viewport work area and FIGURE's side bars, and `TextEx`'s
!< long-text path, checked against the values recorded from B where it equalled Dear ImGui's (figure_test_expect,
!< src/tests/data/sbs: each frame's draw lists to the bit, the last frame's picture at 0 pixels over threshold 2). A
!< headless application gives the fonts; B's context, set up as Dear ImGui's was (figure_test_b_ui), runs NF frames;
!< before each frame scripted mouse events are queued to it, then the UI is built:
!< - the main menu bar as FIGURE makes it: `BeginMainMenuBar` at the start of the frame (a text and two buttons) and
!<   again at its end, appended to (a button), as the native layer's frame bar opens and closes it; from frame
!<   TALL_FROM on the taller bar of `frame_bar_begin` (`BeginViewportSideBar("##MainMenuBar")` with the menu bar
!<   offset and the frame padding that centre the menus in it);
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
!< Checked, to the bit (labels `f<frame> ...`, recorded when they change): after each NewFrame the main viewport's work
!< position and size; after each Begin its result and the window's position and size; after each item its rect and
!< hovered state, a button's result; the scrolled window's scroll and largest scroll; each frame's draw data
!< (`f<frame> frame`); the last frame's picture; at the start the style's colours and the glyphs' text size. The
!< test's own conditions: the work rect changed, buttons pressed, the dragged window clamped at both corners, the
!< auto-fit bounded, lines skipped above the clip rect, items hovered. The characters are loaded in an order
!< (`GLYPHS`: a `@` between the `q` and the `h`) that kept the shown glyphs off the left border of both atlas textures.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiCond_Always, ImGuiCond_FirstUseEver, ImGuiDir_Down, ImGuiDir_Left,                 &
                                ImGuiDir_Right, ImGuiDir_Up, ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_MenuBar,  &
                                ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_NoDocking,    &
                                ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoNav,    &
                                ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoScrollbar,                         &
                                ImGuiWindowFlags_NoScrollWithMouse
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line, ui_dummy, ui_push_text_wrap_pos, ui_pop_text_wrap_pos, ui_text_item,      &
                             ui_get_scroll_y, ui_get_scroll_max_y, ui_set_scroll_y, ui_get_frame_height
use figure_ui_render, only : ui_render
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 76_int32           !< Frames.
integer(int32), parameter :: TALL_FROM = 42_int32    !< First frame of the taller main menu bar.
real(c_float),  parameter :: TALL_H = 31.0_c_float   !< The taller bar's height [pixels].
integer(int32), parameter :: N_LONG1 = 3000_int32    !< Lines of the first long text.
integer(int32), parameter :: N_LONG2 = 700_int32     !< Lines of the wrapped long text.
integer(int32), parameter :: N_LONG3 = 1200_int32    !< Lines of the long text measured whole.
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
character(len=*), parameter :: GLYPHS = 'abcdefgq@hijklmnopqrstuvwxyzABCDEFGHIJKLMNWOPQRSTUVXYZ01234567~89 .,;:!?''"#%&()' &
                                        //'*+-/<=>[]_{|}@$^' !< The characters the UI uses, loaded first (see the header).
character(len=*), parameter :: WORDS = 'alpha beta gamma delta epsilon zeta eta theta iota kappa lambda mu nu xi omicron ' &
                                       //'pi rho sigma tau upsilon phi chi psi omega ' !< Words of the long texts.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< Failures of the test's own.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npressed = 0_int32 !< Buttons pressed.
integer(int32)             :: nhover_frames = 0_int32 !< Frames with an item hovered.
integer(int32)             :: nactive_frames = 0_int32 !< Frames with an item active.
integer(int32)             :: nwork = 0_int32   !< Work rects checked.
integer(int32)             :: nwin = 0_int32    !< Window rects checked.
integer(int32)             :: nitem = 0_int32   !< Item rects checked.
integer(int32)             :: nclamp_min = 0_int32 !< Frames the dragged window is clamped at the work area's top-left.
integer(int32)             :: nclamp_max = 0_int32 !< ... at its bottom-right.
integer(int32)             :: nbig = 0_int32    !< Frames the large auto-resized window is bounded by the work size.
integer(int32)             :: nwork_changes = 0_int32 !< Frames the work rect changed.
integer(int32)             :: nskip_above = 0_int32 !< Frames the long texts had lines above the clip rect.
real(c_float)              :: last_work(4) = 0.0_c_float !< Last frame's work rect.
real(c_float)              :: max_scroll = 0.0_c_float !< Largest scroll of the long texts' window.
character(len=:), allocatable :: long1, long2, long3 !< Long texts, null-terminated.
integer(int32)             :: n1, n2, n3        !< Their lengths (without the null).

contains
   subroutine run()
   !< The test.
   integer(int32) :: f    !< Frame.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.
   logical        :: wt   !< Text input wanted last frame.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_sidebar: next_frame returned false headless'
   enddo
   call b_ui_setup(ctx, W, H, GLYPHS)
   call expect('style: colours', reshape(ctx%style%colors, [size(ctx%style%colors)]))
   call make_long_texts()
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         nframes = nframes + 1_int32
         call b_ui_drawdata(nframes, bframe)
      endif
      wt = ctx%want_text_input
      call ui_new_frame(ctx, B_DT, wt)
      frame_now = f
      call script(f)
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   call b_ui_picture('last frame', bframe, W, H)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_sidebar: frames checked ', nframes, &
      ', work rects checked ', nwork, ' (changed ', nwork_changes, '), window rects ', nwin, ', item rects ', nitem, &
      ', pressed ', npressed
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,F9.1)') 'figure_test_ui_sidebar: frames clamped top-left ', nclamp_min, &
      ', bottom-right ', nclamp_max, ', auto-fit bounded ', nbig, ', lines skipped above ', nskip_above, &
      ', largest scroll ', max_scroll
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_sidebar: frames hovered ', nhover_frames, ', frames active ', &
      nactive_frames
   call expect_done(ok_e)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= NF - 1_int32 .and. &
        nwork >= NF .and. nwork_changes >= 4_int32 .and. npressed >= 4_int32 .and. nclamp_min > 0_int32 .and. &
        nclamp_max > 0_int32 .and. nbig > 0_int32 .and. nskip_above >= 10_int32 .and. nhover_frames >= 10_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_sidebar: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! setup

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
   !< The side bars and windows of frame `f`.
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
   !< The main viewport's work position and size after NewFrame, checked.
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: r(4) !< The work rect.

   nwork = nwork + 1_int32
   if (any(ctx%display_size /= [real(W, c_float), real(H, c_float)])) call fail('frame ' // itoa(f) // &
      ': the main viewport''s size is not the display''s')
   call expect(fpre() // 'work rect', [ctx%work_pos, ctx%work_size])
   r = ui_viewport_work_rect(ctx)
   if (any(r /= last_work)) nwork_changes = nwork_changes + 1_int32
   last_work = r
   endsubroutine cmp_viewport

   subroutine main_bar_open(f)
   !< The main menu bar opened first in the frame: `BeginMainMenuBar`, or from frame TALL_FROM the taller bar of the
   !< native layer's `frame_bar_begin`; a text and two buttons.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Result.

   if (f < TALL_FROM) then
      vb = ui_begin_main_menu_bar(ctx)
   else
      call tall_bar_begin(vb)
   endif
   call expect(fpre() // 'main menu bar begun', vb)
   if (.not. vb) return
   call cmp_window('##MainMenuBar')
   call b_text('FIGURE')
   call b_button('File')
   call b_button('Edit')
   call b_text('|')
   call ui_end_main_menu_bar(ctx)
   endsubroutine main_bar_open

   subroutine tall_bar_begin(vb)
   !< The native layer's `frame_bar_begin` with a bar taller than a frame: the menu bar offset down by half the extra
   !< height, the frame padding that makes the menu bar the whole bar, `BeginViewportSideBar("##MainMenuBar")`, the
   !< settings flag cleared and the menu bar begun.
   logical, intent(out) :: vb      !< Result.
   integer(int32)       :: fl      !< Flags.
   real(c_float)        :: menu, extra, pad, fp(2) !< Frame height, extra, padding, style.
   logical              :: bb      !< BeginMenuBar's result.

   fl = ior(ior(ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoSavedSettings), ImGuiWindowFlags_MenuBar)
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
      call expect(fpre() // 'tall bar BeginMenuBar', bb)
   endif
   endsubroutine tall_bar_begin

   subroutine main_bar_close()
   !< The main menu bar appended to at the end of the frame (the native layer's `frame_bar_close`): a button.
   logical :: vb !< Result.

   vb = ui_begin_main_menu_bar(ctx)
   call expect(fpre() // 'main menu bar appended', vb)
   call cmp_window('##MainMenuBar (appended)')
   call b_button('Help')
   call ui_end_main_menu_bar(ctx)
   endsubroutine main_bar_close

   subroutine side_bar(name, dir, sz, f)
   !< A side bar as `fig_begin_side_bar` begins it, with a few items.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int),   intent(in) :: dir  !< Edge.
   real(c_float),    intent(in) :: sz   !< Thickness.
   integer(int32),   intent(in) :: f    !< Frame.
   integer(int32)               :: fl   !< Flags.
   logical                      :: vb   !< Result.

   fl = ior(ior(ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoScrollWithMouse), ImGuiWindowFlags_NoSavedSettings)
   vb = ui_begin_viewport_side_bar(ctx, name, int(dir, int32), sz, fl)
   call expect(fpre() // name // ' begun', vb)
   call cmp_window(name)
   if (vb) then
      select case (name)
      case ('##toolbar')
         call b_button('Select')
         call ui_same_line(ctx)
         call b_button('Move')
         call ui_same_line(ctx)
         call b_button('Zoom')
      case ('##left')
         call b_text('Tools')
         call b_button('Tool A')
         call b_button('Tool B')
      case ('##right')
         call b_text('Props')
         call b_button('Right 1')
      case default
         call b_text('Ready')
         call ui_same_line(ctx)
         call b_text('frame ' // itoa(f))
      endselect
   endif
   call ui_end(ctx)
   endsubroutine side_bar

   subroutine win_long(f)
   !< The long texts' window, at the work area's corner: TextUnformatted and TextEx of thousands of lines, wrapped
   !< texts over 2000 bytes; scrolled by the script.
   integer(int32), intent(in) :: f        !< Frame.
   logical                    :: vb       !< Begin's result.
   real(c_float)              :: target   !< Scroll set.
   real(c_float)              :: clip_top !< The window's clip rect top.

   call ui_set_next_window_pos(ctx, ctx%work_pos(1) + 8.0_c_float, ctx%work_pos(2) + 8.0_c_float, ImGuiCond_Always)
   call ui_set_next_window_size(ctx, 360.0_c_float, 330.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Long', ImGuiWindowFlags_NoSavedSettings)
   call expect(fpre() // 'Long begun', vb)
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
      if (target >= 0.0_c_float) call ui_set_scroll_y(ctx, target)
      call cmp_r('Long scroll', ui_get_scroll_y(ctx))
      call cmp_r('Long scroll max', ui_get_scroll_max_y(ctx))
      max_scroll = max(max_scroll, ui_get_scroll_y(ctx))
      clip_top = ctx%windows(ctx%current_window)%clip_rect(2)
      call b_text('Long texts')
      if (clip_top - ctx%windows(ctx%current_window)%cursor_pos(2) > ctx%font_size) nskip_above = nskip_above + 1_int32
      call ui_text(ctx, long1(1:n1)) ! the long-text path, the clipped lines not measured
      call cmp_item('long1')
      call ui_text_item(ctx, long3(1:n3)) ! the long-text path, every line measured
      call cmp_item('long3')
      call ui_push_text_wrap_pos(ctx, 0.0_c_float) ! wrapped at the window's edge: the common path
      call ui_text(ctx, long2(1:n2))
      call cmp_item('long2')
      call ui_pop_text_wrap_pos(ctx)
      call ui_push_text_wrap_pos(ctx, 230.0_c_float) ! wrapped at a position
      call ui_text(ctx, long2(1:5000))
      call cmp_item('long2 at 230')
      call ui_pop_text_wrap_pos(ctx)
      call b_text('The end')
   endif
   call ui_end(ctx)
   endsubroutine win_long

   subroutine win_free()
   !< A titled window placed in the work area once, then dragged by the script (clamped to the work rect).
   logical       :: vb     !< Begin's result.
   real(c_float) :: vis(4) !< The visibility rect.
   real(c_float) :: pad(2) !< Visibility padding.

   call ui_set_next_window_pos(ctx, ctx%work_pos(1) + 0.45_c_float * ctx%work_size(1), ctx%work_pos(2) + 20.0_c_float, &
                               ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 200.0_c_float, 140.0_c_float, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, 'Free', ImGuiWindowFlags_NoSavedSettings)
   call expect(fpre() // 'Free begun', vb)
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
      call b_text('Drag me')
      call b_button('Free button')
   endif
   call ui_end(ctx)
   endsubroutine win_free

   subroutine win_browser()
   !< A window centred at a fraction of the work area, its size from the work size (as the file browser's).
   logical       :: vb   !< Begin's result.
   real(c_float) :: fs   !< Font size.
   real(c_float) :: s(2) !< Size.

   fs = ctx%font_size
   s = [min(ctx%work_size(1) - 2.0_c_float * fs, max(0.3_c_float * ctx%work_size(1), 14.0_c_float * fs)), &
        min(ctx%work_size(2) - 2.0_c_float * fs, max(0.3_c_float * ctx%work_size(2), 8.0_c_float * fs))]
   call ui_set_next_window_size(ctx, s(1), s(2), ImGuiCond_Always)
   call ui_set_next_window_pos(ctx, ctx%work_pos(1) + 0.72_c_float * ctx%work_size(1), &
                               ctx%work_pos(2) + 0.32_c_float * ctx%work_size(2), ImGuiCond_Always, 0.5_c_float, 0.5_c_float)
   vb = ui_begin(ctx, 'Browser', ior(ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoCollapse))
   call expect(fpre() // 'Browser begun', vb)
   call cmp_window('Browser')
   if (vb) then
      call b_text('Centred in the work area')
      call b_button('OK')
   endif
   call ui_end(ctx)
   endsubroutine win_browser

   subroutine win_note()
   !< A notification at the work area's bottom-right corner, as the native layer's `draw_notifications` places it.
   logical                     :: vb     !< Begin's result.
   real(c_float)               :: fs, width, margin !< Font size, width, margin.
   real(c_float)               :: border !< The border size kept.
   integer(int32)              :: fl     !< Flags.
   character(len=*), parameter :: MSG = 'The work area ends where the side bars begin: this note sits in its corner.' !< Text.

   fl = ior(ior(ior(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize), ImGuiWindowFlags_NoNav), &
            ior(ior(ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoSavedSettings), &
                ior(ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoMove)))
   fs = ctx%font_size
   width = 16.0_c_float * fs
   margin = 0.75_c_float * fs
   call ui_set_next_window_pos(ctx, ctx%work_pos(1) + ctx%work_size(1) - margin, ctx%work_pos(2) + ctx%work_size(2) - margin, &
                               ImGuiCond_Always, 1.0_c_float, 1.0_c_float)
   call ui_set_next_window_size_constraints(ctx, width, 0.0_c_float, width, ctx%work_size(2))
   border = ctx%style%window_border_size
   ctx%style%window_border_size = 1.0_c_float
   vb = ui_begin(ctx, '##figure notification 1', fl)
   call expect(fpre() // 'note begun', vb)
   call ui_bring_window_to_display_front(ctx, ctx%current_window)
   call cmp_window('note')
   if (vb) then
      call b_text('(i)')
      call ui_same_line(ctx)
      call ui_push_text_wrap_pos(ctx, width - ctx%style%window_padding(1))
      call b_text(MSG)
      call ui_pop_text_wrap_pos(ctx)
   endif
   call ui_end(ctx)
   ctx%style%window_border_size = border
   endsubroutine win_note

   subroutine win_big()
   !< An auto-resized window whose contents are larger than the work area: its size bounded by the work size less
   !< twice the display's safe area.
   logical        :: vb !< Begin's result.
   integer(int32) :: fl !< Flags.

   fl = ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings)
   call ui_set_next_window_pos(ctx, ctx%work_pos(1), ctx%work_pos(2), ImGuiCond_Always)
   vb = ui_begin(ctx, 'Big', fl)
   call expect(fpre() // 'Big begun', vb)
   call cmp_window('Big')
   associate(win => ctx%windows(ctx%current_window))
   if (win%size_full(2) == ctx%work_size(2) - 2.0_c_float * ctx%style%display_safe_area_padding(2)) nbig = nbig + 1_int32
   endassociate
   if (vb) then
      call b_text('Larger than the work area')
      call ui_dummy(ctx, 1500.0_c_float, 1200.0_c_float)
      call cmp_item('Big dummy')
   endif
   call ui_end(ctx)
   endsubroutine win_big

   ! checks

   subroutine cmp_window(label)
   !< The current window's position and size, after Begin, checked.
   character(len=*), intent(in) :: label !< What.

   nwin = nwin + 1_int32
   associate(win => ctx%windows(ctx%current_window))
   call expect(fpre() // label // ': window', [win%pos, win%size])
   endassociate
   endsubroutine cmp_window

   subroutine cmp_item(label)
   !< The last item's rect and hovered state checked; its rect recorded.
   character(len=*), intent(in) :: label  !< What.
   logical                      :: hb     !< Hovered.

   hb = ui_is_item_hovered(ctx)
   nitem = nitem + 1_int32
   call expect(fpre() // label // ': item', [hb], ctx%last_item_rect)
   call record(label, ctx%last_item_rect)
   endsubroutine cmp_item

   subroutine cmp_r(label, b)
   !< A real checked, to the bit.
   character(len=*), intent(in) :: label !< What.
   real(c_float),    intent(in) :: b     !< Value.

   call expect(fpre() // label, b)
   endsubroutine cmp_r

   subroutine b_text(text)
   !< TextUnformatted, checked.
   character(len=*), intent(in) :: text !< Text.

   call ui_text(ctx, text)
   call cmp_item(text)
   endsubroutine b_text

   subroutine b_button(label)
   !< Button, checked.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pb    !< Result.

   pb = ui_button(ctx, label, 0.0_c_float, 0.0_c_float)
   call expect(fpre() // label // ': pressed', pb)
   if (pb) npressed = npressed + 1_int32
   call cmp_item(label)
   endsubroutine b_button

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
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_sidebar: FAIL ', msg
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
endmodule figure_test_ui_sidebar_state

program figure_test_ui_sidebar
!< figure_test_ui_sidebar, the Fortran core's work area and side bars, and its long texts, checked against the values
!< recorded from B where it equalled Dear ImGui's.
!<
!< szaghi/figure#15 P18, P27 (K12): see figure_test_ui_sidebar_state.
use figure_test_ui_sidebar_state, only : run

implicit none

call run()
endprogram figure_test_ui_sidebar
