!< figure_test_code_editor_draw, the Fortran code editor drawn: pictures and layout to the bit, as recorded.
program figure_test_code_editor_draw
!< figure_test_code_editor_draw, the Fortran code editor drawn: pictures and layout to the bit, as recorded.
!<
!< szaghi/figure#15 P16 step 11, P27 (K12): the Fortran code editor (`figure_editor`) checked against the values
!< recorded from it where it equalled the C++ one (ImGuiColorTextEdit and the native glue, drawn by the same calls of
!< FIGURE's public API; figure_test_expect: the state to the bit, the pictures at threshold 2 with no pixel failing).
!< Each case sets up the editor, then draws it for NF frames in a window. Checked, on every frame: `draw`'s result, the
!< cursor, the selection, every line's rectangle (`line_rect`, to the bit); on the last frame, the picture. No key and
!< no click; the pointer may rest on the editor (the marks' tooltips). The cases:
!<
!< 1. an input file (key = value), CR LF, the fallback font's symbols, marks of three severities (tinted lines and
!<    numbers, the icons), the editor focused (the caret, the current line), the pointer on a marked line (its tooltip);
!< 2. Fortran, nested brackets and a mismatched one (their colours, the error colour), the cursor inside a pair spanning
!<    lines (the active pair's background, the pairs' lines), a selection over three lines;
!< 3. 120 lines (three digits), white space shown, tab size 8, tabs, wide glyphs, the cursor sent to line 80, column 70
!<    (both scrolls), a mark there;
!< 4. a light theme (the fork's light palette), no line numbers, no current line, read-only, a language of the
!<    program's own (case-insensitive keywords, `#` comments), the pointer on a line number's mark.
!<
!< The pictures are `figure_test_code_editor_draw.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, output_unit, real64
use figure, only : app_object, ig_begin, ig_end, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_editor, only : code_editor_object, code_language, language_object
use figure_test_expect, only : expect, expect_done
use figure_test_expect_capture, only : expect_capture
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32),   parameter :: W = 640_int32                         !< Display width [pixels].
integer(int32),   parameter :: H = 360_int32                         !< Display height [pixels].
integer(int32),   parameter :: NCASE = 4_int32                       !< Cases.
integer(int32),   parameter :: NF = 8_int32                          !< Frames per case.
integer(int32),   parameter :: NL = 12_int32                         !< Lines whose rectangles are checked.
character(len=*), parameter :: LF = achar(10)                        !< Line feed.
character(len=*), parameter :: CR = achar(13)                        !< Carriage return.
character(len=*), parameter :: TAB = achar(9)                        !< Tab.
character(len=*), parameter :: RHO = char(207)//char(129)            !< U+03C1.
character(len=*), parameter :: HAN = char(228)//char(184)//char(173) !< U+4E2D, two columns wide.
type(app_object)            :: app             !< Application.
type(code_editor_object)    :: ed              !< The editor.
real(real64)                :: state(4 * NL + 8, NF) !< Per frame.
logical                     :: ok              !< The recorded checks passed.
integer(int32)              :: k, fr, i        !< Case, frame, counter.
character(len=8)            :: id              !< The editor's id.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
do k = 1_int32, NCASE
   call setup(k)
   write(id, '(A,I0)') 'code', k
   state = 0.0_real64
   if (k == 1_int32) call test_mouse_move(300.0_real64, 62.0_real64)
   if (k == 4_int32) call test_mouse_move(14.0_real64, 50.0_real64)
   do fr = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_code_editor_draw: next_frame returned false headless'
      call ig_set_next_window(10.0_real64, 10.0_real64, 620.0_real64, 340.0_real64, always=.true.)
      if (ig_begin('editor F', flags=ImGuiWindowFlags_NoDecoration)) call draw(state(:, fr))
      call ig_end()
      if (fr == NF) call test_capture(picture(k))
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_code_editor_draw: next_frame returned false headless'
   enddo
   do fr = 1_int32, NF
      call expect('f' // itoa(fr) // ' case ' // itoa(k) // ' state', state(:, fr))
   enddo
   call expect_capture('case ' // itoa(k) // ' picture', picture(k))
enddo
call ed%destroy()
call app%destroy()
call expect_done(ok)

write(output_unit, '(A,L2)') 'figure_test_code_editor_draw checks:', ok
write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
if (.not. ok) error stop 1

contains
   pure function itoa(n) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: n !< Number.
   character(len=:), allocatable :: s !< Text.
   character(len=12)             :: b !< Buffer.

   write(b, '(I0)') n
   s = trim(b)
   endfunction itoa

   function picture(kk) result(path)
   !< A case's picture.
   integer(int32), intent(in)    :: kk   !< Case.
   character(len=:), allocatable :: path !< File.

   path = 'figure_test_code_editor_draw.' // itoa(kk) // '.fortran.png.tmp'
   endfunction picture

   subroutine draw(v)
   !< One frame: the editor, then its state.
   real(real64), intent(inout) :: v(:) !< State.
   integer(int32)              :: j, l0, c0, l1, c1 !< Line, selection.
   logical                     :: ch, has, vis !< Changed, a selection, visible.

   ch = ed%draw(trim(id))
   call ed%cursor(l0, c0)
   v(1:2) = [real(l0, real64), real(c0, real64)]
   has = ed%selection(l0, c0, l1, c1)
   do j = 1_int32, NL
      vis = ed%line_rect(j, v(8 + 4 * j - 3), v(8 + 4 * j - 2), v(8 + 4 * j - 1), v(8 + 4 * j))
      if (.not. vis) v(8 + 4 * j - 3:8 + 4 * j) = -1.0_real64
   enddo
   v(3:7) = [real(l0, real64), real(c0, real64), real(l1, real64), real(c1, real64), merge(1.0_real64, 0.0_real64, has)]
   v(8) = merge(1.0_real64, 0.0_real64, ch)
   endsubroutine draw

   subroutine setup(kk)
   !< The editor set up for case kk.
   integer(int32), intent(in)    :: kk  !< Case.
   type(language_object)         :: lang !< A language of the program's own.
   character(len=:), allocatable :: t   !< Text.
   integer(int32)                :: j   !< Counter.

   call ed%destroy()
   select case (kk)
   case (1_int32)
      call app%set_style('dark')
      call ed%init(code_language('input'))
      t = '[fluid-properties]'//CR//LF//' reynolds number = -15'//LF//' mach number = 0.3 ! subsonic'//LF// &
          ' prandtl number = 0.71'//LF//' '//RHO//' = 1.225'//LF//''//LF//'[output-parameters]'//LF// &
          ' save frequency = 100 # every'
      call ed%set_text(t)
      call ed%mark(2_int32, 'error', 'reynolds number must be positive')
      call ed%mark(3_int32, 'warning', 'mach number below 0.5')
      call ed%mark(5_int32, 'info', 'density of air')
      call ed%goto(2_int32, 5_int32, focus=.true.)
   case (2_int32)
      call ed%init(code_language('fortran'))
      t = 'module heat'//LF//'implicit none'//LF//'contains'//LF//'   pure subroutine step(u, dt)'//LF// &
          '   real(8), intent(inout) :: u(:)  ! the field'//LF//'   u(2:size(u) - 1) = [(u(i) * (dt + 1.5d0), &'// &
          LF//'      i = 1, size(u))] + "a(b"'//LF//'   x = ((y) + z]'//LF//'   endsubroutine step'//LF// &
          '#ifdef DEBUG'//LF//'endmodule heat'
      call ed%set_text(t)
      call ed%select(2_int32, 3_int32, 7_int32, 9_int32)
   case (3_int32)
      call ed%init()
      t = ''
      do j = 1_int32, 120_int32
         if (mod(j, 7_int32) == 0_int32) then
            t = t//TAB//'tabbed'//TAB//HAN//HAN//' line'//LF
         else
            t = t//'line number '//repeat('x', mod(j * 13_int32, 90_int32))//' end'//LF
         endif
      enddo
      call ed%set_text(t)
      call ed%set_options(whitespace=.true., tab_size=8_int32)
      call ed%mark(80_int32, 'warning', 'far down')
      call ed%goto(80_int32, 70_int32, focus=.true.)
   case default
      call app%set_style('light')
      call lang%init('solver log', keywords=['converged', 'diverged '], types=['step'], comment='#', &
                     case_sensitive=.false.)
      call ed%init(lang)
      t = '# run 7'//LF//'STEP 100 residual 1.2e-3'//LF//'step 200 residual (3.4e-5)'//LF//'Converged after 200'
      call ed%set_text(t)
      call ed%set_options(line_numbers=.false., line_highlight=.false.)
      call ed%read_only(.true.)
      call ed%mark(3_int32, 'error', 'slow')
      call ed%goto(3_int32, 22_int32)
   endselect
   endsubroutine setup
endprogram figure_test_code_editor_draw
