!< figure_test_code_editor_diff, the Fortran text diff drawn as recorded: pictures, keys, scrolling.
program figure_test_code_editor_diff
!< figure_test_code_editor_diff, the Fortran text diff drawn as recorded: pictures, keys, scrolling.
!<
!< szaghi/figure#15 P16 step 14, P27 (K12): the Fortran text diff (`figure_editor`'s `code_diff`) checked against the
!< values recorded from it where it equalled the C++ one (TextDiff, dtl and the native glue, drawn by the same calls of
!< FIGURE's public API; figure_test_expect: the statuses, the pictures at threshold 2 with no pixel failing). Each case
!< draws its `code_diff` calls for NF frames in a window, with scripted input; checked: every call's status, and two
!< pictures per case. The cases:
!<
!< 1. one column (removed lines before the added ones, both line numbers, `+` and `-`), an input file coloured, a
!<    second diff of the same texts side by side below it;
!< 2. Fortran code side by side and in one column: lines changed, added, removed, tabs, a wide glyph, CR LF;
!< 3. long texts (60 lines, lines wider than the columns): the scroll bars (vertical, with the changes marked on it,
!<    and the horizontal ones under the text), the keys (a click to focus, then the arrows, page down, end, home) and
!<    the horizontal wheel, one column then side by side;
!< 4. the light theme, a byte order mark, an empty text against a text, two equal texts.
!<
!< Each case starts with the navigation cursor hidden (the keys of case 3 show it). The pictures are
!< `figure_test_code_editor_diff.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, output_unit, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_core_state, only : cs_ctx
use figure_editor, only : code_diff, code_language
use figure_test_expect, only : expect, expect_done
use figure_test_expect_capture, only : expect_capture
use figure_testing, only : test_capture, test_click, test_key, test_mouse_move, test_wheel
use figure_ui_context, only : ui_set_nav_cursor_visible

implicit none
integer(int32),   parameter :: W = 640_int32  !< Display width [pixels].
integer(int32),   parameter :: H = 360_int32  !< Display height [pixels].
integer(int32),   parameter :: NCASE = 4_int32 !< Cases.
integer(int32),   parameter :: NF = 60_int32  !< Frames per case.
integer(int32),   parameter :: MID = 30_int32 !< The frame of the first picture.
character(len=*), parameter :: LF = achar(10) !< Line feed.
character(len=*), parameter :: CR = achar(13) !< Carriage return.
character(len=*), parameter :: TAB = achar(9) !< Tab.
character(len=*), parameter :: HAN = char(228)//char(184)//char(173) !< U+4E2D, two columns wide.
character(len=*), parameter :: BOM = char(239)//char(187)//char(191) !< UTF-8 byte order mark.
type(app_object)            :: app             !< Application.
logical                     :: ok              !< The recorded checks passed.
integer(int32)              :: k, fr, i        !< Case, frame, counter.
integer(int32)              :: st(NF, 2)       !< Statuses of the calls.
character(len=:), allocatable :: a, b          !< Texts.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do k = 1_int32, NCASE
   st = 0_int32
   call texts(k, a, b)
   if (k == 4_int32) call app%set_style('light')
   do fr = 1_int32, NF
      call inject(k, fr)
      if (.not. app%next_frame()) error stop 'figure_test_code_editor_diff: next_frame returned false headless'
      if (fr == 1_int32 .and. allocated(cs_ctx)) call ui_set_nav_cursor_visible(cs_ctx, .false.)
      call ig_set_next_window(10.0_real64, 10.0_real64, 620.0_real64, 340.0_real64, always=.true.)
      if (ig_begin('diff F', flags=ImGuiWindowFlags_NoDecoration)) call draw(k, fr, st(fr, :))
      call ig_end()
      if (fr == MID) call test_capture(picture(10_int32 * k))
      if (fr == NF) call test_capture(picture(k))
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_code_editor_diff: next_frame returned false headless'
   enddo
   do fr = 1_int32, NF
      call expect('f' // int_text(fr) // ' case ' // int_text(k) // ' statuses', st(fr, :))
   enddo
   call expect_capture('case ' // int_text(k) // ' picture', picture(k))
   call expect_capture('case ' // int_text(k) // ' picture at frame 30', picture(10_int32 * k))
enddo
call app%destroy()
call expect_done(ok)

write(output_unit, '(A,L2)') 'figure_test_code_editor_diff checks:', ok
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
if (.not. ok) error stop 1

contains
   function picture(kk) result(path)
   !< A case's picture.
   integer(int32), intent(in)    :: kk   !< Case (ten times it: the picture at frame MID).
   character(len=:), allocatable :: path !< File.

   path = 'figure_test_code_editor_diff.' // int_text(kk) // '.fortran.png.tmp'
   endfunction picture

   subroutine texts(kk, x, y)
   !< The texts of case kk.
   integer(int32),                intent(in)  :: kk   !< Case.
   character(len=:), allocatable, intent(out) :: x, y !< Old, new.
   integer(int32)                             :: j    !< Counter.

   select case (kk)
   case (1_int32)
      x = '[fluid]'//LF//' a = 1'//LF//' b = 2 ! two'//LF//' c = 3'
      y = '[fluid]'//LF//' a = 1'//LF//' b = 3 ! three'//LF//' c = 3'//LF//' d = 4'
   case (2_int32)
      x = 'module m'//LF//'implicit none'//LF//'contains'//LF//TAB//'subroutine s(x)'//LF//TAB//'x = x + 1'//LF// &
          TAB//'endsubroutine s'//LF//'endmodule m'
      y = 'module m'//CR//LF//'use iso_fortran_env'//LF//'implicit none'//LF//'contains'//LF//TAB// &
          'subroutine s(x) ! '//HAN//LF//TAB//'x = 2 * x + 1'//LF//'endmodule m'//LF
   case (3_int32)
      x = ''
      y = ''
      do j = 1_int32, 60_int32
         x = x//'line '//int_text(j)//' '//repeat('a', 2_int32 * j)//LF
         if (mod(j, 7_int32) == 0_int32) then
            y = y//'LINE '//int_text(j)//' '//repeat('b', 3_int32 * j)//LF
         elseif (mod(j, 11_int32) /= 0_int32) then
            y = y//'line '//int_text(j)//' '//repeat('a', 2_int32 * j)//LF
         endif
      enddo
   case default
      x = BOM//'same'//LF//'text'
      y = 'same'//LF//'text'//LF//'more'
   endselect
   endsubroutine texts

   pure function int_text(n) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: n !< Number.
   character(len=:), allocatable :: s !< Text.
   character(len=12)             :: b !< Buffer.

   write(b, '(I0)') n
   s = trim(b)
   endfunction int_text

   subroutine draw(kk, fr, s)
   !< One frame: the case's diffs, their statuses.
   integer(int32), intent(in)  :: kk, fr       !< Case, frame.
   integer(int32), intent(out) :: s(2)         !< Statuses.
   logical                     :: side_by_side !< Two columns.

   s = 0_int32
   select case (kk)
   case (1_int32)
      call code_diff('one', a, b, language=code_language('input'), height=150.0_real64, stat=s(1))
      call code_diff('two', a, b, side_by_side=.true., language=code_language('input'), stat=s(2))
   case (2_int32, 3_int32)
      side_by_side = fr <= MID .eqv. kk == 2_int32
      call code_diff('code', a, b, side_by_side=side_by_side, language=code_language('fortran'), stat=s(1))
   case default
      call code_diff('bom', a, b, height=100.0_real64, stat=s(1))
      call code_diff('empty', '', b, height=100.0_real64, stat=s(2))
      call code_diff('equal', b, b, side_by_side=.true., stat=s(2))
   endselect
   endsubroutine draw

   subroutine inject(kk, fr)
   !< The input of case kk at frame fr.
   integer(int32), intent(in) :: kk, fr !< Case, frame.

   if (kk /= 3_int32) return
   select case (fr)
   case (4, 34)
      call test_click(300.0_real64, 150.0_real64)
   case (10, 40)
      call test_key('right')
   case (12, 42)
      call test_key('right')
   case (14, 44)
      call test_key('pagedown')
   case (17, 47)
      call test_key('down')
   case (20, 50)
      call test_key('end')
   case (23, 53)
      call test_mouse_move(300.0_real64, 150.0_real64)
      call test_wheel(0.0_real64, 2.0_real64)
   case (26)
      call test_key('home')
   endselect
   endsubroutine inject
endprogram figure_test_code_editor_diff
