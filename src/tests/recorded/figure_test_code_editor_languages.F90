!< figure_test_code_editor_languages, the Fortran code editor's languages coloured as recorded: every language.
program figure_test_code_editor_languages
!< figure_test_code_editor_languages, the Fortran code editor's languages coloured as recorded: every language.
!<
!< szaghi/figure#15 P16 step 15, P27 (K12): the Fortran code editor's colouring (`figure_editor`) checked against the
!< pictures recorded from it where they equalled the C++ editor's (figure_test_expect: threshold 2, no pixel failing; a
!< glyph of another colour fails). The fork's 13 languages (their re2c tokenizers translated by a generator into
!< figure_code_languages_fork, C's and Julia's ported by hand) and FIGURE's (Fortran, input files, a program's own), each
!< with a text that goes through its tokens (numbers of every form, strings, comments of every kind, Lua's long brackets
!< over lines, Julia's nested comments, macros, symbols and characters, JSON's and Markdown's tokens, a
!< preprocessor line, keywords, declarations, known identifiers, brackets), in four editors per picture.
!<
!< The pictures are `figure_test_code_editor_languages.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_fortran_env, only : int32, output_unit, real64
use figure, only : app_object, ig_begin, ig_end, ig_same_line, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_editor, only : code_editor_object, code_language, language_object
use figure_test_expect, only : expect_done
use figure_test_expect_capture, only : expect_capture
use figure_testing, only : test_capture

implicit none
integer(int32),   parameter :: W = 800_int32   !< Display width [pixels].
integer(int32),   parameter :: H = 560_int32   !< Display height [pixels].
integer(int32),   parameter :: NCASE = 4_int32 !< Pictures.
integer(int32),   parameter :: NF = 6_int32    !< Frames per picture.
character(len=*), parameter :: LF = achar(10)  !< Line feed.
character(len=*), parameter :: TAB = achar(9)  !< Tab.
character(len=*), parameter :: PI = char(207)//char(128) !< U+03C0.
character(len=12), parameter :: NAMES(16) = [character(len=12) :: 'c', 'c++', 'c#', 'angelscript', 'glsl', 'hlsl', &
                                            'wgsl', 'sql', 'python', 'lua', 'julia', 'json', 'markdown', 'fortran', &
                                            'input', 'own'] !< The languages.
type(app_object)            :: app             !< Application.
type(code_editor_object)    :: ed(4)           !< The editors.
logical                     :: ok              !< The recorded checks passed.
integer(int32)              :: k, fr, i, j     !< Picture, frame, counters.

call app%init_headless(W, H)
do k = 1_int32, NCASE
   do j = 1_int32, 4_int32
      call setup(j, trim(NAMES(4 * (k - 1) + j)))
   enddo
   do fr = 1_int32, NF
      if (.not. app%next_frame()) error stop 'figure_test_code_editor_languages: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('languages F', flags=ImGuiWindowFlags_NoDecoration)) then
         do j = 1_int32, 4_int32
            if (ed(j)%draw(achar(96 + j), 390.0_real64, 270.0_real64)) continue
            if (mod(j, 2_int32) == 1_int32) call ig_same_line()
         enddo
      endif
      call ig_end()
      if (fr == NF) call test_capture(picture(k))
   enddo
   do i = 1_int32, 40_int32
      if (.not. app%next_frame()) error stop 'figure_test_code_editor_languages: next_frame returned false headless'
   enddo
   call expect_capture('picture ' // itoa(k), picture(k))
enddo
do j = 1_int32, 4_int32
   call ed(j)%destroy()
enddo
call app%destroy()
call expect_done(ok)

write(output_unit, '(A,L2)') 'figure_test_code_editor_languages checks:', ok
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
   !< A picture's file.
   integer(int32), intent(in)    :: kk   !< Picture.
   character(len=:), allocatable :: path !< File.

   path = 'figure_test_code_editor_languages.' // itoa(kk) // '.fortran.png.tmp'
   endfunction picture

   subroutine setup(j, name)
   !< Editor j: a language and its text.
   integer(int32),   intent(in)  :: j    !< Editor.
   character(len=*), intent(in)  :: name !< Language.
   type(language_object)         :: lang !< The program's own language.

   call ed(j)%destroy()
   if (name == 'own') then
      call lang%init('solver log', keywords=['converged', 'diverged '], types=['step', 'time'], comment='#', &
                     block_comment=['/*', '*/'], preprocessor='%', case_sensitive=.false.)
      call ed(j)%init(lang)
   else
      call ed(j)%init(code_language(name))
   endif
   call ed(j)%set_text(sample(name))
   call ed(j)%read_only(.true.)
   endsubroutine setup

   function sample(name) result(t)
   !< A language's text.
   character(len=*), intent(in)  :: name !< Language.
   character(len=:), allocatable :: t    !< Text.

   select case (name)
   case ('c', 'c++', 'angelscript', 'glsl', 'hlsl')
      t = '#include <stdio.h> // pre'//LF//'/* block'//LF//'   comment */ int main(void) {'//LF// &
          '   unsigned x = 0x1Fu + 0b101 + 017 + 1e-3f + .5 + 2.L + 1'//"'"//'000;'//LF// &
          '   const char *s = "a\"b"; char q = '//"'\\''"//';'//LF//'   return x > 1 ? (s[0]) : sizeof(float);'// &
          LF//'}  ] ) // mismatched'//LF//'class A : public B { virtual ~A(); nullptr; };'
   case ('c#')
      t = '#region numbers'//LF//'var x = 0x1F + 0b1010_0101 + 1_000m + 2.5e3d + 3.0f + 4UL;'//LF// &
          '/* block */ string s = "a\"b" + @"c"; // line'//LF//'public class C { int this[int i] => i; }'
   case ('wgsl')
      t = '// wgsl'//LF//'@vertex fn main(@builtin(vertex_index) i : u32) -> @builtin(position) vec4<f32> {'// &
          LF//'   let x = 1.5h + 0x1p3f + 2i + 3u;'//LF//'   return vec4<f32>(0.0, 1.0, 0.5, 1.0);'//LF//'}'
   case ('sql')
      t = '-- query'//LF//'SELECT name, COUNT(*) FROM users /* all */'//LF//"WHERE id > 10 AND name = 'x\'y'"// &
          LF//'GROUP BY name ORDER BY 2 DESC;'
   case ('python')
      t = 'import numpy as np  # comment'//LF//'def f(x: float) -> float:'//LF// &
          '    """Doc'//LF//'    string"""'//LF//"    y = 0x1F + 0o17 + 0b1_01 + 1_000.5e-3 + 2j + .5 + 3."//LF// &
          "    s = 'a\'b' + "//'"c" + '//"'''tri'''"//LF//'    return [y, s, None, True, print(len(s))]'// &
          LF//'class C:'//LF//'    pass'
   case ('lua')
      t = '-- line comment'//LF//'--[==[ long'//LF//'comment ]==] local x = 0x1F + 1e3 + 0x1p4 + .5'//LF// &
          's = [[long'//LF//'string]] .. [=[ x ]=] .. "a\"b" .. '//"'c'"//LF// &
          'function f(t) return #t, nil, true end'
   case ('julia')
      t = '#= nested #= comment =# =# using LinearAlgebra'//LF//'@inline function f(x::Real)::Float64'//LF// &
          '    y = 0x1f + 0b101 + 0o17 + 1_000.5e-3 + 2im + 0x1.8p3 + 1..2'//LF// &
          "    c = 'a' * '\n' * x' * :sym * `ls -l` * "//'"str\"" * '//PI//LF// &
          '    T <: Real && a!=b && abstract type A end'//LF//'    mutable struct S end; return nothing'// &
          LF//'end # done'
   case ('json')
      t = '{'//LF//'   "case": "cavity\"x",'//LF//'   "re": -1.5e+3, "n": 0, "ok": true,'//LF// &
          '   "lid": [1.0, null, false],'//LF//'   bad: 01'//LF//'}'
   case ('markdown')
      t = '# Title'//LF//'Some *emphasis*, **strong**, `code` and a [link](http://x.y).'//LF// &
          '- item one'//LF//'1. first'//LF//'> quote'//LF//'<!-- comment -->'//LF//'```'//LF//'fenced'// &
          LF//'```'
   case ('fortran')
      t = '#ifdef DEBUG'//LF//'module m ! comment'//LF//'   real(real64), parameter :: x = 1.5d-3, y = 2.0_real64'// &
          LF//"   character(*), parameter :: s = 'a''b' // " //'"c"'//LF//'   if (x .and. 1.e5 > 7_int8) then'//LF// &
          'endmodule m'
   case ('input')
      t = '[section] ! comment'//LF//' key one = 1.5e6'//LF//' key-two.x = yes # c'//LF//'[bad = 1'//LF// &
          ' flag = true'
   case default
      t = '% preprocessor line'//LF//'STEP 100 residual 1.2e-3 /* block'//LF//'comment */ converged'//LF// &
          "time 'q' "//'"s" # line'
   endselect
   endfunction sample
endprogram figure_test_code_editor_languages
