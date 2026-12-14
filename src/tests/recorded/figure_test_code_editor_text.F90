!< figure_test_code_editor_text, the Fortran code editor's text, cursors, marks, find, replace and undo, as recorded.
program figure_test_code_editor_text
!< figure_test_code_editor_text, the Fortran code editor's text, cursors, marks, find, replace and undo, as recorded.
!<
!< szaghi/figure#15 P16 step 10, P27 (K12): the Fortran code editor (`code_editor_object` of `figure_editor`, generated
!< up to P27, FIGURE's own source since) driven by calls of FIGURE's public API and checked after every call against
!< the values
!< recorded from it where it equalled the C++ one (ImGuiColorTextEdit and the native glue, driven by the same calls;
!< figure_test_expect). Checked after every call (one line, `expect_state`): the status; the text's length; the line
!< count; the cursor; the selection (its four positions, whether it is one); whether completion is open; whether it is
!< read-only; and a checksum of the text, the selection's text, the word at the cursor and every line's mark (severity,
!< message); after a failure, the last error's message; the results of find, replace, undo and redo. Nothing is drawn
!< (step 10: the text model), so the marks' list is never compressed and `draw` is not called. The cases:
!<
!< 1. the scripted calls of figure_test_editor without its frames: an input file with CR LF and the fallback font's
!<    symbols, marks of three severities and a second one joined, find by case or not and wrapping, replace in one
!<    undo, undo and redo, insert (replacing a selection, several lines, tabs), read-only refusals, the statuses;
!< 2. 1500 random calls (a fixed seed): goto, select, insert, find, replace, undo, redo, mark, clear_marks, set_text,
!<    read-only, tab size; texts of ASCII words, blanks, tabs, LF, CR LF, two- and three-byte UTF-8 (a wide glyph
!<    among them), and bytes cut out of the text (a UTF-8 sequence cut short); each kind of call seen more than ten
!<    times with an effect (finds found, occurrences replaced, undos done, marks made);
!< 3. `code_diff_lines` of 400 random pairs of texts (a text and its edit): the status, the lines added and removed.
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure, only : app_object, figure_last_error
use figure_editor, only : code_diff_lines, code_editor_object, code_language, language_object
use figure_test_expect, only : expect, expect_done

implicit none
character(len=*), parameter :: LF = achar(10)                             !< Line feed.
character(len=*), parameter :: CR = achar(13)                             !< Carriage return.
character(len=*), parameter :: TAB = achar(9)                             !< Tab.
character(len=*), parameter :: RHO = char(207)//char(129)                 !< U+03C1.
character(len=*), parameter :: INF = char(226)//char(136)//char(158)      !< U+221E.
character(len=*), parameter :: HAN = char(228)//char(184)//char(173)      !< U+4E2D, two columns wide.
character(len=*), parameter :: EACUTE = char(195)//char(169)              !< U+00E9.
character(len=*), parameter :: UPPER_E = char(195)//char(137)             !< U+00C9.
integer(int32),   parameter :: NWORD = 20_int32                           !< Pieces of a random text.
character(len=8), parameter :: WORDS(NWORD) = [character(len=8) :: 'number', 'NUMBER', 'mach', 'a', 'b', ' ', '  ', &
                                               '=', '(', ')', '[x]', 'x_1', '!', '#', '1.5e3', '{', '}', '"s"', 'ab', &
                                               '.'] !< ASCII pieces.
type(app_object)           :: app             !< Application.
type(code_editor_object)   :: ed              !< The editor.
logical                    :: test_passed(2)  !< The random calls' coverage, the recorded checks.
integer(int64)             :: seed            !< The random generator's state.
character(len=64)          :: where           !< The call being checked.

test_passed = .false.
seed = 20261124_int64
call app%init_headless(320_int32, 200_int32)
call ed%init(code_language('input'))
call scripted()
call random_calls(test_passed(1))
call diffs()
call ed%destroy()
call app%destroy()
call expect_done(test_passed(2))

write(output_unit, '(A,*(L2))') 'figure_test_code_editor_text checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   function random(n) result(k)
   !< A pseudo-random integer in [1, n] (a 64-bit LCG, the same on every compiler).
   integer(int32), intent(in) :: n !< Range.
   integer(int32)             :: k !< Value.

   seed = seed * 6364136223846793005_int64 + 1442695040888963407_int64
   k = int(modulo(ishft(seed, -33), int(n, int64)), int32) + 1_int32
   endfunction random

   function random_text(pieces) result(t)
   !< A random text of `pieces` pieces.
   integer(int32), intent(in)    :: pieces !< Pieces.
   character(len=:), allocatable :: t      !< Text.
   integer(int32)                :: k      !< Counter.

   t = ''
   do k = 1_int32, pieces
      select case (random(14_int32))
      case (1_int32)
         t = t//LF
      case (2_int32)
         t = t//CR//LF
      case (3_int32)
         t = t//TAB
      case (4_int32)
         t = t//RHO
      case (5_int32)
         t = t//HAN
      case (6_int32)
         t = t//EACUTE//UPPER_E
      case (7_int32)
         t = t//INF
      case default
         t = t//trim(WORDS(random(NWORD)))
      endselect
   enddo
   endfunction random_text

   pure function input_file(a, b) result(t)
   !< figure_test_editor's input file, with `a` and `b` as the symbols of lines 5 and 6, CR LF on line 1.
   character(len=*), intent(in)  :: a, b !< Symbols.
   character(len=:), allocatable :: t    !< Text.

   t = '[fluid-properties]'//CR//LF//' reynolds number = -15'//LF//' mach number = 0.3 ! subsonic'//LF// &
       ' prandtl number = 0.71'//LF//' '//a//' = 1.225'//LF//' '//b//' = 0'//LF//''//LF// &
       '[output-parameters]'//LF//' save frequency = 100 '//EACUTE
   endfunction input_file

   function random_lines(n) result(t)
   !< `n` random short lines (a small alphabet, so that lines repeat), LF or CR LF between them.
   integer(int32), intent(in)    :: n !< Lines.
   character(len=:), allocatable :: t !< Text.
   integer(int32)                :: k !< Counter.
   character(len=6), parameter   :: L(6) = [character(len=6) :: 'a', 'b = 1', 'c', '', '  x', 'end'] !< Lines.

   t = ''
   do k = 1_int32, n
      t = t//trim(L(random(6_int32)))
      if (k < n) then
         if (random(8_int32) == 1_int32) then
            t = t//CR//LF
         else
            t = t//LF
         endif
      endif
   enddo
   endfunction random_lines

   pure function checksum(t) result(h)
   !< A checksum of a text.
   character(len=*), intent(in) :: t !< Text.
   integer(int64)               :: h !< Checksum.
   integer(int64)               :: j !< Counter.

   h = 0_int64
   do j = 1_int64, len(t, int64)
      h = modulo(h * 131_int64 + int(iachar(t(j:j)), int64), 2147483647_int64)
   enddo
   endfunction checksum

   subroutine expect_state(s)
   !< The editor's state after a call of status (or result) `s`, checked as one line labelled `where`: the status, the
   !< text's length, the line count, the cursor, the selection's positions, whether it is one, completion open,
   !< read-only, and a checksum of the text, the selection's text, the word at the cursor and every line's mark.
   integer(int32), intent(in)    :: s     !< Status.
   character(len=:), allocatable :: t     !< Text.
   character(len=:), allocatable :: sel   !< The selection's text.
   character(len=:), allocatable :: sev   !< A mark's severity.
   character(len=:), allocatable :: msg   !< ... its message.
   character(len=:), allocatable :: blob  !< The texts checked by the checksum.
   character(len=200)            :: line  !< The value.
   integer(int32)                :: p(4), l, c, k !< Selection, cursor, line.
   logical                       :: has, co, ro !< A selection, completion open, read-only.
   integer(int32)                :: n     !< Lines.

   t = ed%text()
   call ed%cursor(l, c)
   has = ed%selection(p(1), p(2), p(3), p(4), sel)
   blob = t // achar(0) // sel // achar(0) // ed%word_at_cursor()
   n = ed%line_count()
   do k = 0_int32, n + 1_int32
      sev = ed%mark_of(k, msg)
      blob = blob // achar(0) // sev // achar(1) // msg
   enddo
   co = ed%completing()
   ro = ed%is_read_only()
   write(line, '(9(I0,1X),3L1,1X,I0)') s, len(t, int32), n, l, c, p, has, co, ro, checksum(blob)
   call expect(trim(where), trim(line))
   endsubroutine expect_state

   subroutine check(s)
   !< The editor checked after a call of status (or result) `s`.
   integer(int32), intent(in) :: s !< Status.

   call expect_state(s)
   endsubroutine check

   subroutine scripted()
   !< Case 1: figure_test_editor's calls, without frames, the editor checked after each.
   integer(int32)                :: sf        !< Status.
   logical                       :: bf        !< Result.
   integer(int32)                :: nf        !< Count.
   type(language_object)         :: lang      !< A language of the program's own.
   type(code_editor_object)      :: none      !< Not initialized.

   where = 'set_text'
   call ed%set_text(input_file(RHO, INF), stat=sf)
   call check(sf)
   where = 'marks'
   call ed%mark(2_int32, 'error', 'reynolds number must be positive', stat=sf)
   call check(sf)
   call ed%mark(3_int32, 'warning', 'mach number below 0.5: incompressible?', stat=sf)
   call check(sf)
   call ed%mark(4_int32, 'info', 'prandtl number of air', stat=sf)
   call check(sf)
   call ed%mark(3_int32, 'error', 'mach number: no compressible solver', stat=sf)
   call check(sf)
   where = 'mark past the end'
   call ed%mark(99_int32, 'error', 'past the end', stat=sf)
   call check(sf)
   call expect(trim(where) // ' message', figure_last_error())
   where = 'mark unknown severity'
   call ed%mark(1_int32, 'fatal', 'x', stat=sf)
   call check(sf)
   call expect(trim(where) // ' message', figure_last_error())
   where = 'goto, insert'
   call ed%goto(2_int32, 2_int32, focus=.true., stat=sf)
   call check(sf)
   call ed%insert('x', stat=sf)
   call check(sf)
   bf = ed%undo()
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%redo()
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%undo()
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%undo()
   call check(merge(1_int32, 0_int32, bf))
   where = 'find'
   call ed%goto(1_int32)
   bf = ed%find('number')
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%find('number')
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%find('NUMBER', case_sensitive=.false.)
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%find('NUMBER')
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%find('reynolds')
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%find('number', whole_word=.true.)
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%find(EACUTE, case_sensitive=.false.)
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%find('viscosity')
   call check(merge(1_int32, 0_int32, bf))
   bf = ed%find('', stat=sf)
   call check(sf)
   call expect(trim(where) // ' message', figure_last_error())
   where = 'replace'
   nf = ed%replace('number', 'value')
   call check(nf)
   bf = ed%undo()
   call check(merge(1_int32, 0_int32, bf))
   nf = ed%replace('NUMBER', 'Zahl', case_sensitive=.false., whole_word=.true.)
   call check(nf)
   nf = ed%replace('absent', 'x')
   call check(nf)
   bf = ed%redo()
   call check(merge(1_int32, 0_int32, bf))
   where = 'select, insert'
   call ed%select(2_int32, 2_int32, 3_int32, 5_int32)
   call check(0_int32)
   call ed%insert('one'//LF//TAB//'two'//CR//LF//'three '//HAN)
   call check(0_int32)
   call ed%select(9_int32, 40_int32, 1_int32, 3_int32)
   call check(0_int32)
   call ed%select(0_int32, 1_int32, 1_int32, 1_int32, stat=sf)
   call check(sf)
   call expect(trim(where) // ' message', figure_last_error())
   call ed%insert('')
   call check(0_int32)
   where = 'read only'
   call ed%read_only(.true.)
   call ed%insert('q', stat=sf)
   call check(sf)
   call expect(trim(where) // ' message', figure_last_error())
   nf = ed%replace('one', 'x', stat=sf)
   call check(sf)
   call expect(trim(where) // ' message', figure_last_error())
   bf = ed%undo()
   call check(merge(1_int32, 0_int32, bf))
   call ed%read_only(.false.)
   call check(0_int32)
   where = 'options, completions, languages'
   call ed%set_options(tab_size=0_int32, stat=sf)
   call check(sf)
   call expect(trim(where) // ' message', figure_last_error())
   call ed%set_options(tab_size=8_int32, line_numbers=.false., whitespace=.true., line_highlight=.false., stat=sf)
   call check(sf)
   call ed%set_completions(['reynolds number ', 'mach number     '], stat=sf)
   call check(sf)
   call ed%set_language(code_language('fortran'), stat=sf)
   call check(sf)
   call ed%set_language(code_language('python'), stat=sf)
   call check(sf)
   call lang%init('solver log', keywords=['converged', 'diverged '], comment='#', case_sensitive=.false.)
   call ed%set_language(lang, stat=sf)
   call check(sf)
   call ed%set_language(code_language('input'), stat=sf)
   call check(sf)
   call ed%set_completions([character(len=1) :: ])
   call check(0_int32)
   where = 'not initialized'
   call none%set_text('x', stat=sf)
   call check(sf)
   call expect(trim(where) // ' message', figure_last_error())
   nf = len(none%text(), int32) ! a local first: ifx 2026.2 refuses LEN of a function result in an array constructor
   call expect('not initialized: text length, lines', [nf, none%line_count()])
   endsubroutine scripted

   subroutine random_calls(ok)
   !< Case 2: random calls, the editor checked after each; `ok`: each kind of call had an effect more than ten times.
   logical, intent(out)          :: ok          !< Outcome.
   integer(int32)                :: k, op, s, l0, c0, l1, c1, nl, a, b !< Counters, call, status, positions.
   character(len=:), allocatable :: t, w        !< Texts.
   logical                       :: bf, cs, ww  !< Result, flags.
   integer(int32)                :: seen(4)     !< Finds found, occurrences replaced, undos done, marks made.
   character(len=7), parameter   :: SEV(4) = [character(len=7) :: 'error', 'warning', 'info', 'bad'] !< Severities.

   seen = 0_int32
   t = random_text(40_int32)
   call ed%set_text(t)
   where = 'random calls: the first text'
   call check(0_int32)
   do k = 1_int32, 1500_int32
      nl = ed%line_count()
      op = random(16_int32)
      write(where, '(A,I0,A,I0)') 'random call ', k, ', kind ', op
      s = 0_int32
      select case (op)
      case (1_int32)
         l0 = random(nl + 2_int32)
         c0 = random(30_int32)
         call ed%goto(l0, c0, stat=s)
      case (2_int32, 3_int32)
         l0 = random(nl + 1_int32)
         c0 = random(25_int32)
         l1 = random(nl + 1_int32)
         c1 = random(25_int32)
         call ed%select(l0, c0, l1, c1, stat=s)
      case (4_int32, 5_int32, 6_int32)
         t = random_text(random(6_int32))
         call ed%insert(t, stat=s)
         if (s /= 0_int32) call expect(trim(where) // ' message', figure_last_error())
      case (7_int32, 8_int32)
         t = ed%text()
         if (len(t) > 0 .and. random(4_int32) > 1_int32) then
            a = random(len(t, int32))
            b = min(len(t, int32), a + random(8_int32) - 1_int32)
            w = t(a:b)
         else
            w = trim(WORDS(random(NWORD)))
         endif
         cs = random(2_int32) == 1_int32
         ww = random(3_int32) == 1_int32
         bf = ed%find(w, case_sensitive=cs, whole_word=ww, stat=s)
         call expect(trim(where) // ' found', bf)
         if (bf) seen(1) = seen(1) + 1_int32
      case (9_int32)
         w = trim(WORDS(random(NWORD)))
         t = random_text(random(3_int32) - 1_int32)
         cs = random(2_int32) == 1_int32
         ww = random(3_int32) == 1_int32
         b = ed%replace(w, t, case_sensitive=cs, whole_word=ww, stat=s)
         call expect(trim(where) // ' replaced', b)
         seen(2) = seen(2) + b
         if (s /= 0_int32) call expect(trim(where) // ' message', figure_last_error())
      case (10_int32, 11_int32)
         bf = ed%undo()
         call expect(trim(where) // ' undone', bf)
         if (bf) seen(3) = seen(3) + 1_int32
      case (12_int32)
         bf = ed%redo()
         call expect(trim(where) // ' redone', bf)
      case (13_int32)
         l0 = random(nl + 1_int32)
         a = random(4_int32)
         t = random_text(random(3_int32))
         call ed%mark(l0, trim(SEV(a)), t, stat=s)
         if (s /= 0_int32) call expect(trim(where) // ' message', figure_last_error())
         if (s == 0_int32) seen(4) = seen(4) + 1_int32
      case (14_int32)
         if (random(4_int32) == 1_int32) then
            call ed%clear_marks()
         else
            bf = random(5_int32) == 1_int32
            call ed%read_only(bf)
         endif
      case (15_int32)
         if (random(10_int32) == 1_int32) then
            t = random_text(random(30_int32))
            call ed%set_text(t)
         else
            a = random(8_int32)
            call ed%set_options(tab_size=a)
         endif
      case default
         ! a text cut out of the editor's, inserted at the start: bytes of a UTF-8 sequence may be lost
         t = ed%text()
         if (len(t) > 2) then
            a = random(len(t, int32))
            b = min(len(t, int32), a + random(5_int32))
            call ed%goto(1_int32, 1_int32)
            call ed%insert(t(a:b), stat=s)
         endif
      endselect
      call check(s)
   enddo
   ok = all(seen > 10_int32)
   write(output_unit, '(A,4(1X,I0),A,I0,A)') 'random calls: finds found, occurrences replaced, undos, marks:', seen, &
                                             ' (', ed%line_count(), ' lines at the end)'
   if (.not. ok) write(output_unit, '(A)') 'random calls: a kind of call had an effect ten times or fewer'
   endsubroutine random_calls

   subroutine diffs()
   !< Case 3: `code_diff_lines` of random pairs: per pair, the status and the lines added and removed.
   integer(int32), allocatable   :: ad(:), rm(:) !< Lines added and removed.
   character(len=:), allocatable :: x, y         !< Texts.
   integer(int32)                :: k, j, s      !< Counters, status.

   do k = 1_int32, 400_int32
      x = random_lines(random(30_int32))
      y = ''
      do j = 1_int32, random(6_int32)
         call ed%set_text(x)
         call ed%goto(random(ed%line_count()), random(6_int32))
         call ed%insert(random_lines(random(3_int32) - 1_int32))
         if (random(2_int32) == 1_int32) then
            call ed%select(random(ed%line_count()), 1_int32, random(ed%line_count()), 1_int32)
            call ed%insert('')
         endif
         y = ed%text()
      enddo
      if (random(5_int32) == 1_int32) y = random_lines(random(30_int32))
      call code_diff_lines(x, y, ad, rm, stat=s)
      call expect('diff pair: status, added, removed', [s, size(ad, kind=int32), ad, size(rm, kind=int32), rm])
   enddo
   endsubroutine diffs
endprogram figure_test_code_editor_text
