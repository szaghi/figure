!< figure_test_markdown_frame_docs, the Fortran path's Markdown documents (`md_view_*`), recorded where they equalled
!< imgui_rich_md's.
program figure_test_markdown_frame_docs
!< figure_test_markdown_frame_docs, the Fortran path's Markdown documents (`md_view_*`), recorded where they equalled
!< imgui_rich_md's.
!<
!< szaghi/figure#15 P15, P27 (K12). Each case draws one document on a few frames with the Fortran documents
!< (figure_markdown_document's views) in a window `Help###fortran`, 40 frames apart, checked against the values
!< recorded from B where it equalled imgui_rich_md (FIGURE's `markdown_view_object` on the C++ path, drawn by the same
!< calls in a window of its own; figure_test_expect). Checked on every frame: the cursor before and after the
!< document, a link clicked, the matches of the search and the current one, to the bit; per case the URL reported and
!< the last frame's picture (|d| <= 2, no pixel failing). The program's calls and the scripted input happen on the same
!< frames after each case's start. The cases:
!<
!< 1. a page of four sections in a wide window: the table of contents beside it;
!< 2. the same page narrow: the line above the content (the current section as a menu, the magnifier);
!< 3. `find('pressure')`: three matches highlighted, the first current, the ticks on the scrollbar; then `find('')`;
!< 4. `scroll_to('Last section')` (eased over 0.3 s), then `scroll_to('#help')`, then a heading the text lacks: no
!<    link reported;
!< 5. a click on an entry of the table of contents (the view scrolls there);
!< 6. ctrl+f, `pressure` typed, enter twice (the next matches), escape (the bar closes, the match selected);
!< 7. links: one to a heading of the page (scrolled to, not reported), one to a site (reported);
!< 8. a page with a collapsed section and a code block, searched: their matches at the section's header and in the
!<    code, the section opened by a step to its match;
!< 9. the mouse on a tick of the scrollbar (the matches' tooltip), and a click on it (their list).
!<
!< The pictures are `figure_test_markdown_frame_docs.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_cursor_screen_pos, ig_end, ig_set_next_window
use figure_markdown_document, only : md_view_create, md_view_destroy, md_view_draw, md_view_find, md_view_info, &
                                     md_view_scroll_to, md_view_set_text
use figure_markdown_render, only : md_last_link
use figure_testing, only : test_capture, test_click, test_key, test_mouse_move, test_type
use figure_core_state, only : cs_ctx
use figure_test_b_ui, only : b_ui_linux_keys
use figure_test_expect, only : expect, expect_done
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32),   parameter :: W = 800_int32        !< Display width [pixels].
integer(int32),   parameter :: H = 480_int32        !< Display height [pixels].
integer(int32),   parameter :: NCASE = 9_int32      !< Cases.
integer(int32),   parameter :: NFMAX = 120_int32    !< Frames of a case at most.
integer(int32),   parameter :: NSTATE = 7_int32     !< Values checked per frame.
character(len=*), parameter :: LF = achar(10)       !< Line feed.
type(app_object)              :: app                 !< Application.
integer(c_int)                :: handle              !< The view.
real(real64)                  :: state(NSTATE, NFMAX) !< Per frame.
character(len=256)            :: url_reported        !< The URL reported.
real(real64)                  :: x0, y0              !< Where the document starts (the first frame's).
integer(int32)                :: c, f, s, i          !< Case, frame, status, counter.

call app%init_headless(W, H)
if (.not. allocated(cs_ctx)) error stop 'figure_test_markdown_frame_docs: the application has no context'
call b_ui_linux_keys(cs_ctx) ! the recordings' (Linux) keyboard, on every platform: figure_test_b_ui
call test_mouse_move(-100.0_real64, -100.0_real64)
do c = 1_int32, NCASE
   state = 0.0_real64
   url_reported = ''
   call md_view_create(.true., .true., handle)
   call md_view_set_text(handle, case_text(c))
   do f = 1_int32, nframes(c)
      call program_calls(c, f)
      if (.not. app%next_frame()) error stop 'figure_test_markdown_frame_docs: next_frame returned false headless'
      call draw_case(c, f)
      if (f == nframes(c)) call test_capture(picture(c), s)
      if (f == 1_int32) then
         x0 = state(1, 1)
         y0 = state(2, 1)
      endif
      call act(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! the cases apart
      if (.not. app%next_frame()) error stop 'figure_test_markdown_frame_docs: next_frame returned false headless'
   enddo
   call md_view_destroy(handle)
   do f = 1_int32, nframes(c)
      call expect('f' // itoa(f) // ' case ' // itoa(c) // ' state', state(:, f))
   enddo
   call expect('case ' // itoa(c) // ' url', trim(url_reported))
   call expect_capture('case ' // itoa(c) // ' picture', picture(c))
enddo
call app%destroy()
call expect_done()

write(output_unit, '(A)') 'figure_test_markdown_frame_docs: every recorded check passed'

contains
   pure function nframes(k) result(n)
   !< A case's frames.
   integer(int32), intent(in) :: k !< Case.
   integer(int32)             :: n !< Frames.

   select case (k)
   case (1_int32, 2_int32)
      n = 6_int32
   case (4_int32)
      n = NFMAX
   case default
      n = 70_int32
   case (9_int32)
      n = 58_int32
   endselect
   endfunction nframes

   function wide(k) result(yes)
   !< A case drawn in the wide window (else the narrow one).
   integer(int32), intent(in) :: k   !< Case.
   logical                    :: yes !< Wide.

   yes = k /= 2_int32
   endfunction wide

   subroutine program_calls(k, fr)
   !< The program's calls on the view, before a frame.
   integer(int32), intent(in) :: k, fr !< Case, frame.

   select case (k)
   case (3_int32)
      if (fr == 4_int32) call md_view_find(handle, 'pressure')
      if (fr == 50_int32) call md_view_find(handle, '')
   case (4_int32)
      if (fr == 4_int32) call md_view_scroll_to(handle, 'Last section')
      if (fr == 50_int32) call md_view_scroll_to(handle, '#help')
      if (fr == 90_int32) call md_view_scroll_to(handle, 'No such heading')
   case (8_int32)
      if (fr == 4_int32) call md_view_find(handle, 'secret')
   case (9_int32)
      if (fr == 4_int32) call md_view_find(handle, 'pressure')
   endselect
   endsubroutine program_calls

   subroutine draw_case(k, fr)
   !< A case's document on a frame; the state recorded.
   integer(int32), intent(in)    :: k, fr       !< Case, frame.
   character(len=:), allocatable :: url         !< A link clicked.
   logical                       :: clicked     !< ... this frame.
   real(real64)                  :: x, y, ww    !< Cursor, width.
   integer(c_int)                :: m, cur, st  !< Matches, current, status.

   ww = merge(760.0_real64, 340.0_real64, wide(k))
   call ig_set_next_window(10.0_real64, 10.0_real64, ww, 460.0_real64, always=.true.)
   if (ig_begin('Help###fortran')) then
      call ig_cursor_screen_pos(x, y)
      state(1:2, fr) = [x, y]
      st = md_view_draw(handle, 'doc', 0.0_c_float, -30.0_c_float, clicked)
      if (clicked) url = md_last_link()
      call md_view_info(handle, m, cur)
      state(6:7, fr) = [real(m, real64), real(cur + 1_c_int, real64)]
      call ig_cursor_screen_pos(x, y)
      state(3:4, fr) = [x, y]
      if (clicked) then
         state(5, fr) = state(5, fr) + 1.0_real64
         url_reported = url
      endif
   endif
   call ig_end()
   if (fr < 0_int32) continue
   endsubroutine draw_case

   subroutine act(k, fr)
   !< The scripted input of a case, queued at the end of a frame (applied over the next ones).
   integer(int32), intent(in) :: k, fr !< Case, frame.

   select case (k)
   case (5_int32)
      if (fr == 4_int32) call test_click(x0 + 60.0_real64, y0 + 82.0_real64) ! an entry of the table of contents
   case (6_int32)
      if (fr == 4_int32) call test_mouse_move(x0 + 500.0_real64, y0 + 200.0_real64)
      if (fr == 8_int32) then
         call test_click(x0 + 500.0_real64, y0 + 200.0_real64) ! the content focused
      endif
      if (fr == 16_int32) then
         call test_key('ctrl', .true.)
         call test_key('f')
         call test_key('ctrl', .false.)
      endif
      if (fr == 24_int32) call test_type('pressure')
      if (fr == 32_int32) call test_key('enter')
      if (fr == 40_int32) call test_key('enter')
      if (fr == 52_int32) call test_key('escape')
   case (7_int32)
      if (fr == 4_int32) call test_click(x0 + 270.0_real64, y0 + 52.0_real64)  ! [the units](#units)
      if (fr == 40_int32) call test_click(x0 + 270.0_real64, y0 + 74.0_real64) ! [the site](https://example.org)
   case (8_int32)
      if (fr == 30_int32) then
         call test_key('enter')
      endif
   case (9_int32)
      if (fr == 20_int32) call test_mouse_move(x0 + 735.0_real64, y0 + 41.0_real64)
      if (fr == 50_int32) call test_click(x0 + 735.0_real64, y0 + 41.0_real64)
   endselect
   endsubroutine act

   function case_text(k) result(t)
   !< A case's Markdown.
   integer(int32), intent(in)    :: k !< Case.
   character(len=:), allocatable :: t !< Markdown.
   integer(int32)                :: j !< Counter.

   select case (k)
   case (7_int32)
      t = '# Help'//LF//LF//'Read [the units](#units) first; see [the site](https://example.org) for more.'//LF//LF
      do j = 1_int32, 14_int32
         t = t//'A paragraph about the solver, long enough to fill the view of the page.'//LF//LF
      enddo
      t = t//'## Units'//LF//LF//'SI units throughout.'//LF
   case (8_int32)
      t = '# Notes'//LF//LF//'<details>'//LF//'<summary>Hidden part</summary>'//LF//LF// &
          'A secret paragraph.'//LF//LF//'</details>'//LF//LF//'```'//LF//'secret = 1'//LF//'```'//LF//LF// &
          '## More'//LF//LF//'The last secret.'//LF
   case default
      t = '# Help'//LF//LF//'## Introduction'//LF//LF//'The pressure is in pascal.'//LF//LF
      do j = 1_int32, 12_int32
         t = t//'A paragraph of the introduction, long enough to fill the view.'//LF//LF
      enddo
      t = t//'## Boundary conditions'//LF//LF//'An outlet has a pressure, an inlet a velocity.'//LF//LF
      do j = 1_int32, 12_int32
         t = t//'A paragraph about boundaries, long enough to fill the view.'//LF//LF
      enddo
      t = t//'## Last section'//LF//LF//'The reference pressure is 101325 Pa.'//LF
   endselect
   endfunction case_text

   function picture(k) result(name)
   !< A case's picture (its last frame).
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.

   name = 'figure_test_markdown_frame_docs.' // itoa(k) // '.1.fortran.png.tmp'
   endfunction picture

   pure function itoa(n) result(t)
   !< An integer as text.
   integer(int32), intent(in)    :: n   !< Integer.
   character(len=:), allocatable :: t   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') n
   t = trim(buf)
   endfunction itoa
endprogram figure_test_markdown_frame_docs
