!< figure_test_hub_leaves_paths_work, the tasks' work of figure_test_hub_leaves_paths (module procedures: they run on
!< tasks' threads).
module figure_test_hub_leaves_paths_work
!< figure_test_hub_leaves_paths_work, the tasks' work of figure_test_hub_leaves_paths (module procedures: they run on
!< tasks' threads).
use, intrinsic :: iso_c_binding, only : c_int
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : task_handle_object
use figure_hub_leaves, only : hub_error_get, hub_error_set, hub_parse_chord, hub_time

implicit none
private
public :: error_job, error_work

type :: error_job
   !< A task's view of the last error (figure_hub_error's store, through figure_hub_leaves).
   integer(int32)                :: k = 0_int32          !< The task's number.
   character(len=:), allocatable :: initial              !< The message a new thread reads.
   logical                       :: kept = .false.       !< Each of 2000 messages read back as set.
   character(len=:), allocatable :: bad                  !< The first not read back: set, then read.
   character(len=:), allocatable :: failure_fortran      !< After a failure of the chord parser.
   character(len=:), allocatable :: final                !< The last message set.
   real(real64)                  :: first = 0.0_real64   !< The clock at the start [s].
   real(real64)                  :: last = 0.0_real64    !< At the end [s].
   logical                       :: monotonic = .true.   !< 10^4 readings never decreasing.
endtype error_job

contains
   recursive subroutine error_work(h, data)
   !< A task's messages: the first read (none yet), 2000 set and read back, a failure of the chord parser, the clock
   !< read 10^4 times.
   type(task_handle_object), intent(inout) :: h     !< Handle.
   class(*),                 intent(inout) :: data  !< An error_job.
   character(len=40)                       :: msg   !< A message.
   character(len=:), allocatable           :: got   !< It read back.
   integer(c_int)                          :: chord !< A chord.
   integer(c_int)                          :: s     !< A status.
   integer                                 :: i     !< Message.
   real(real64)                            :: t     !< A reading.
   real(real64)                            :: prev  !< The one before.

   if (h%cancelled()) return
   select type (data)
   type is (error_job)
      call hub_error_get(data%initial)
      data%kept = .true.
      data%bad = ''
      do i = 1, 2000
         write(msg, '(A,I0,A,I0)') 'task ', data%k, ' message ', i
         call hub_error_set(trim(msg))
         call hub_error_get(got)
         if (len(got) /= len_trim(msg)) then
            if (data%kept) data%bad = trim(msg)//' / '//got//' (length)'
            data%kept = .false.
         elseif (got /= trim(msg)) then
            if (data%kept) data%bad = trim(msg)//' / '//got
            data%kept = .false.
         endif
      enddo
      call hub_error_set('reset')
      s = hub_parse_chord('ctrl+nope', 'task_chord', chord)
      call hub_error_get(data%failure_fortran)
      data%first = hub_time()
      prev = data%first
      do i = 1, 10000
         t = hub_time()
         if (t < prev) data%monotonic = .false.
         prev = t
      enddo
      data%last = prev
      write(msg, '(A,I0,A)') 'task ', data%k, ' done'
      call hub_error_set(trim(msg))
      call hub_error_get(data%final)
   endselect
   endsubroutine error_work
endmodule figure_test_hub_leaves_paths_work

program figure_test_hub_leaves_paths
!< figure_test_hub_leaves_paths, the hub's leaves: figure_hub_leaves' themes, keys, frame hit test, clock, last error.
!<
!< szaghi/figure#15 G3, the hub map's H1 (src/paths/fortran/hub/), P27 (K12). Once a side-by-side test (the same
!< inputs through native/figure_theme.cpp's and native/figure_native.cpp's leaves and through figure_hub_leaves, the
!< results compared to the byte); since K12 the Fortran path's leaves run alone and their results are checked against
!< those recorded where they equalled the C++'s (figure_test_expect, src/tests/data/sbs; a text of over 200 bytes and
!< the large sweeps as their lengths and digests, every number by its bits):
!<
!< - the bundled sources: counts, names, texts, names joined, lookups by name (unknown names, a trailing blank);
!< - every bundled theme, look and palette parsed (the whole theme dumped), and malformed inputs reaching every message
!<   of the parser (sections, keys, values, colours, numbers by strtod: hex, inf, nan, a NUL, ...);
!< - the role names and indices, the line palettes, WCAG luminance over a colour grid and contrast over colour pairs,
!<   the palettes' contrast check over role sets swept across each pair's threshold (pass or the message, `%.2f`);
!< - the key names (every short name, `f` and what C's atoi reads) and the chords (statuses, chords, messages);
!< - the window frame's hit test over a pixel grid (half pixels) for window sizes, borders, maximized or not, the
!<   buttons left or right, a frame or none;
!< - the clock never decreasing; the last error set and read back;
!< - the last error across threads (tasks): a new thread's none, each thread's own, a failure's message, the main
!<   thread's kept; the clock in a task between the main thread's readings;
!< - a headless app with the frame (decorations='figure'): the frame's geometry and its hit test (figure_hub_frame's
!<   `frame_hit` equal to figure_hub_leaves' on that geometry), restored and maximized; every bundled style, look and
!<   palette applied, the line palettes, theme files loaded (good and malformed: the statuses and messages), the style
!<   saved: the roles, Dear ImGui colours and variables, messages and saved file, line by line.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int
use, intrinsic :: iso_fortran_env, only : error_unit, int32, int64, output_unit, real64
use figure, only : app_object, FIG_OK, task_object
use figure_hub_frame, only : frame_hit, frame_rect, frame_state
use figure_hub_leaves, only : hub_error_get, hub_error_set, hub_frame_hit, hub_key_by_name, &
                              hub_parse_chord, hub_theme_check_contrast, hub_theme_contrast, hub_theme_count, &
                              hub_theme_find, hub_theme_line_palette, hub_theme_luminance, hub_theme_name,    &
                              hub_theme_names, hub_theme_parse, hub_theme_role_index, hub_theme_role_name,     &
                              hub_theme_text, hub_time
use figure_hub_types, only : theme_color, theme_def, theme_dump, hex32, FRAME_GEOM_FLOATS, FRAME_PARTS, ROLE_COUNT, &
                             ROLE_NAMES
use figure_hub_loop, only : loop_content_scale
use figure_style_engine, only : style_color, style_var
use figure_test_expect, only : expect, expect_done, expect_skip, LIBM_RECORDED
use figure_test_hub_leaves_paths_work, only : error_job, error_work
use figure_testing, only : test_click

implicit none
character(len=1), parameter :: LF = achar(10)     !< Line feed.
character(len=1), parameter :: TAB = achar(9)     !< Tab.
character(len=1), parameter :: CR = achar(13)     !< Carriage return.
character(len=1), parameter :: NUL = achar(0)     !< NUL.
character(len=8), parameter :: KIND_DIRS(0:2) = [character(len=8) :: '', 'looks/', 'palettes/'] !< Kinds' folders.
integer, parameter          :: SECTIONS = 14      !< Checked sections.
character(len=20), parameter :: SECTION_NAMES(SECTIONS) = [character(len=20) :: 'sources', 'bundled parse', &
   'malformed parse', 'roles and lines', 'luminance', 'contrast check', 'keys and chords', 'frame hit', 'clock', &
   'last error', 'threads', 'app frame', 'app styles', 'recorded'] !< Their names.
logical                     :: ok(SECTIONS)        !< Per section.
integer                     :: reported            !< Failures printed so far.
integer(int64)              :: compared = 0        !< Values checked.
integer                     :: parse_failed = 0    !< Inputs the parser refused (their messages checked).
integer                     :: parse_passed = 0    !< Inputs it parsed (their themes checked).
integer                     :: style_bytes = 0     !< The style sequence's record [bytes].
type(app_object)            :: app                 !< Application (headless).
integer                     :: k                   !< Section.
integer(int64)              :: dg_n = 0_int64      !< The digest's values.
integer(int64)              :: dg_h1 = 0_int64     !< ... first digest.
integer(int64)              :: dg_h2 = 0_int64     !< ... second digest.
integer(int64), parameter   :: P1 = 2147483647_int64, P2 = 2147483629_int64 !< The digests' moduli.

ok = .true.
reported = 0

call check_sources(ok(1))
call check_bundled(ok(2))
call check_malformed(ok(3))
call check_roles_lines(ok(4))
call check_luminance(ok(5))
call check_contrast_sets(ok(6))
call check_keys(ok(7))
call check_frame_hit(ok(8))
call check_clock(ok(9))
call check_last_error(ok(10))
call check_threads(ok(11))
call check_app(ok(12), ok(13))
call expect_done(ok(14))

do k = 1, SECTIONS
   write(output_unit, '(A,A,L2)') 'figure_test_hub_leaves_paths: ', SECTION_NAMES(k), ok(k)
enddo
write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A)') 'figure_test_hub_leaves_paths: ', compared, ' values; ', &
   parse_passed, ' texts parsed and ', parse_failed, ' refused; style sequence ', style_bytes, ' bytes'

write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine fail(what, got, flag)
   !< A failed check of the program's own: printed (the first 40), `flag` false.
   character(len=*), intent(in)    :: what !< What.
   character(len=*), intent(in)    :: got  !< The value.
   logical,          intent(inout) :: flag !< Section's outcome.

   flag = .false.
   reported = reported + 1
   if (reported > 40) return
   write(error_unit, '(A)') 'FAILED '//what//': ['//visible(got)//']'
   endsubroutine fail

   subroutine rec_text(what, t)
   !< A text checked against the recording: as printable text (control characters as \xx) up to 200 bytes, longer as
   !< its length and two digests.
   character(len=*), intent(in)  :: what !< Label.
   character(len=*), intent(in)  :: t    !< Text.
   character(len=:), allocatable :: v    !< Printable.

   compared = compared + 1_int64
   v = visible(t)
   if (len(t) <= 200 .and. len(v) <= 600) then
      call expect(visible(what), '['//v//']')
   else
      call dg_start()
      call dg_add(t)
      call dg_check(visible(what)//' (length, digests)')
   endif
   endsubroutine rec_text

   subroutine dg_start()
   !< A digest begun.

   dg_n = 0_int64
   dg_h1 = 0_int64
   dg_h2 = 0_int64
   endsubroutine dg_start

   subroutine dg_add(t)
   !< A text into the digest (its bytes, then a separator): polynomial digests modulo primes below 2**31.
   character(len=*), intent(in) :: t !< Text.
   integer                      :: i !< Byte.

   do i = 1, len(t)
      dg_h1 = mod(dg_h1 * 257_int64 + int(iachar(t(i:i)), int64) + 1_int64, P1)
      dg_h2 = mod(dg_h2 * 65599_int64 + int(iachar(t(i:i)), int64) + 7_int64, P2)
   enddo
   dg_h1 = mod(dg_h1 * 257_int64 + 300_int64, P1)
   dg_h2 = mod(dg_h2 * 65599_int64 + 307_int64, P2)
   dg_n = dg_n + 1_int64
   compared = compared + 1_int64
   endsubroutine dg_add

   subroutine dg_check(what)
   !< The digest checked against the recording: its values' count and the two digests.
   character(len=*), intent(in) :: what !< Label.

   call expect(what, [int(dg_n, int32), int(dg_h1, int32), int(dg_h2, int32)])
   endsubroutine dg_check

   function visible(s) result(v)
   !< `s` with control characters as \xx.
   character(len=*), intent(in)  :: s !< Text.
   character(len=:), allocatable :: v !< Printable.
   character(len=4)              :: esc !< An escape.
   integer                       :: i !< Character.

   v = ''
   do i = 1, len(s)
      if (iachar(s(i:i)) < 32 .or. iachar(s(i:i)) > 126) then
         write(esc, '(A,Z2.2)') achar(92), iachar(s(i:i))
         v = v//esc(1:3)
      else
         v = v//s(i:i)
      endif
   enddo
   endfunction visible

   function itoa(i) result(s)
   !< An integer as text.
   integer, intent(in)           :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Room.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   function bits(x) result(s)
   !< A double's bits (little-endian halves: high, then low).
   real(c_double), intent(in) :: x    !< Value.
   character(len=16)          :: s    !< Hex.
   integer(int32)             :: w(2) !< Its halves.

   w = transfer(x, w)
   s = hex32(w(2))//hex32(w(1))
   endfunction bits

   function f_parse(text, where, dump, err) result(parsed)
   !< The Fortran's parse, dumped.
   character(len=*),              intent(in)  :: text   !< Text.
   character(len=*),              intent(in)  :: where  !< Prefix.
   character(len=:), allocatable, intent(out) :: dump   !< The theme's dump ('' on failure).
   character(len=:), allocatable, intent(out) :: err    !< Message.
   logical                                    :: parsed !< Parsed.
   type(theme_def)                            :: theme  !< Theme.

   parsed = hub_theme_parse(text, where, theme, err)
   dump = ''
   if (parsed) dump = theme_dump(theme)
   endfunction f_parse

   subroutine check_parse(what, text, where, nan_dump)
   !< One text parsed: parsed, message, dump checked. `nan_dump` false: the dump holds a NaN parsed by a C library whose
   !< strtod gives other bits than glibc's (the recordings'): not compared (`strtod_nan_recorded`).
   character(len=*), intent(in)           :: what     !< What.
   character(len=*), intent(in)           :: text     !< Text.
   character(len=*), intent(in)           :: where    !< Prefix.
   logical,          intent(in), optional :: nan_dump !< The dump compared (default true).
   character(len=:), allocatable          :: df       !< Dump.
   character(len=:), allocatable          :: ef       !< Message.
   logical                                :: pf       !< Parsed.

   pf = f_parse(text, where, df, ef)
   if (pf) parse_passed = parse_passed + 1
   if (.not. pf) parse_failed = parse_failed + 1
   call expect(visible(what)//': parsed', pf)
   call rec_text(what//': message', ef)
   if (present(nan_dump)) then
      if (.not. nan_dump) then
         call expect_skip(visible(what//': theme'))
         return
      endif
   endif
   call rec_text(what//': theme', df)
   endsubroutine check_parse

   function strtod_nan_recorded() result(same)
   !< The C library's strtod gives glibc's bits (the recordings') for "nan", "-nan" and "nan(123)": a quiet NaN, its
   !< sign, its payload. UCRT's (Windows) gives others (all the significand's bits set, no payload).
   use, intrinsic :: iso_c_binding, only : c_char, c_double, c_null_char, c_null_ptr, c_ptr
   interface
      function c_strtod(nptr, endptr) result(v) bind(C, name='strtod')
      !< C's strtod.
      import :: c_char, c_double, c_ptr
      implicit none
      character(kind=c_char), intent(in) :: nptr(*) !< Text.
      type(c_ptr), value                 :: endptr  !< NULL.
      real(c_double)                     :: v       !< Value.
      endfunction c_strtod
   endinterface
   logical :: same !< glibc's bits.

   same = bits(c_strtod('nan'//c_null_char, c_null_ptr)) == '7ff8000000000000' .and. &
          bits(c_strtod('-nan'//c_null_char, c_null_ptr)) == 'fff8000000000000' .and. &
          bits(c_strtod('nan(123)'//c_null_char, c_null_ptr)) == '7ff800000000007b'
   endfunction strtod_nan_recorded

   subroutine check_contrast(what, roles, passes, digest)
   !< One role set checked: passed and the message, into the digest or checked alone.
   character(len=*),  intent(in)    :: what                    !< What.
   type(theme_color), intent(in)    :: roles(0:ROLE_COUNT - 1) !< Roles.
   integer,           intent(inout) :: passes                  !< Sets passed, counted.
   logical,           intent(in)    :: digest                  !< Into the digest.
   character(len=:), allocatable    :: ef                      !< Message.
   logical                          :: pf                      !< Passed.

   pf = hub_theme_check_contrast(roles, ef)
   if (digest) then
      call dg_add(merge('T', 'F', pf)//ef)
   else
      call expect(visible(what)//': passed', pf)
      call rec_text(what//': message', ef)
   endif
   if (pf) passes = passes + 1
   endsubroutine check_contrast

   ! ---- the sections -------------------------------------------------------------------------------------------------

   subroutine check_sources(flag)
   !< The bundled sources' tables.
   logical, intent(inout)        :: flag  !< Outcome.
   integer(c_int)                :: kind  !< Kind.
   integer(c_int)                :: i     !< Source.
   logical                       :: found !< Found.
   character(len=:), allocatable :: tf    !< A text.
   character(len=:), allocatable :: tc    !< A name.
   character(len=13), parameter  :: PROBES(6) = [character(len=13) :: 'nope', 'Seal', 'seal ', 'fusion', 'nord', &
                                                 ''] !< Names looked up (trimmed but 'seal ').
   integer                       :: q     !< Probe.

   do kind = -1_c_int, 3_c_int
      call expect('count of kind '//itoa(kind), int(hub_theme_count(kind), int32))
      call rec_text('names of kind '//itoa(kind), hub_theme_names(kind))
      do i = -1_c_int, hub_theme_count(kind)
         call rec_text('name '//itoa(kind)//'/'//itoa(i), hub_theme_name(kind, i))
         call rec_text('text '//itoa(kind)//'/'//itoa(i), hub_theme_text(kind, i))
      enddo
      do q = 1, size(PROBES) + hub_theme_count(kind)
         if (q <= size(PROBES)) then
            tc = trim(PROBES(q))
            if (q == 3) tc = 'seal '
         else
            tc = hub_theme_name(kind, int(q - size(PROBES) - 1, c_int))
         endif
         tf = hub_theme_find(kind, tc, found)
         call expect('found '//itoa(kind)//' "'//tc//'"', found)
         call rec_text('find '//itoa(kind)//' "'//tc//'"', tf)
      enddo
   enddo
   if (.false.) flag = .false.
   endsubroutine check_sources

   subroutine check_bundled(flag)
   !< Every bundled source parsed, as the hub names it.
   logical, intent(inout)        :: flag  !< Outcome.
   integer(c_int)                :: kind  !< Kind.
   integer(c_int)                :: i     !< Source.
   character(len=:), allocatable :: name  !< Its name.

   do kind = 0_c_int, 2_c_int
      do i = 0_c_int, hub_theme_count(kind) - 1_c_int
         name = hub_theme_name(kind, i)
         call check_parse('bundled '//name, hub_theme_text(kind, i), 'themes/'//trim(KIND_DIRS(kind))//name//'.toml')
      enddo
   enddo
   if (.false.) flag = .false.
   endsubroutine check_bundled

   function malformed() result(texts)
   !< The inputs: every message of the parser, and the corners of its reading.
   character(len=200), allocatable :: texts(:) !< Texts (trimmed; '|' stands for a line feed, '~' for a tab, '^' a CR,
                                               !< '@' a NUL).
   texts = [character(len=200) :: &
      '', '|', '||', '# only a comment', 'base = "dark"', 'base = "light"|', 'base = "classic" # comment', &
      'base = "light"|base = "dark"', '[nope]', '[]', '[ palette ]', '[palette', 'just words', ' = 5', '=', &
      'base = ', 'base = "dark', 'base = "da"rk"', 'base = 5', 'base = "darker"', 'base = "dark "', 'base = true', &
      'base = ["dark"]', 'a = = b', 'x = [1, 2', '[imgui.colors] = 3', '[a]b', '[', &
      'background = "#12345"', 'background = "#102030"', 'background = [0.1, 0.2, 0.3, 1.5]', &
      'background = [0.1, 0.2, 0.3, 1]', 'background = ["#102030", 0.5]', 'background = ["#102030", 2]', &
      'background = ["#102030"]', 'background = [1, 2]', 'background = "102030"', 'background = "##102030"', &
      'background = "#10203g"', 'background = "#ABCDEF"', 'background = "#abcdef80"', 'background = [0, 0, 0, nan]', &
      'background = [0.5, "a", 0, 1]', 'background = ["#102030", -0]', 'font = ""', 'font = 3', 'font = "x.ttf"', &
      'font = "a#b"', 'font = "a@b"', 'font_size = 0', 'font_size = 200', 'font_size = 200.0000001', &
      'font_size = true', 'font_size = nan', 'font_size = inf', 'font_size = 1e1', 'font_size = 0x10', &
      'font_size = 15 # c', 'font_size = +15', 'font_size = .5', 'font_size = 5.', 'font_size = 1e', &
      'font_size = 5@abc', 'font_size = 1_000', 'font_size = 0x1p3', 'font_size = -1', 'font_size = "15"', &
      'font_size = ~ 15 ~', 'font_size = 15^', 'lines = "okabe-ito"', 'lines = "viridis"', 'lines = []', &
      'lines = 5', 'lines = ["#ff0000", 3]', 'lines = ["#ff0000", "red"]', 'lines = ["#ff0000", true]', &
      'lines = ["#ff0000"]|lines = ["#00ff00", "#0000ff80"]', 'lines = ["#ff0000"]|lines = "okabe-ito"', &
      'lines = "okabe-ito"|lines = ["#ff0000"]', 'lines = ["#ff0000,", "#00ff00"]', 'lines = ["a, "b"]', &
      'lines = "Okabe-Ito"', 'look = ""', 'look = "fusion"', 'palette = 3', 'palette = "nord"', 'auto_dark = "x"', &
      'auto_light = "y"', 'auto_dark = ""', 'colour = 1', 'TitleBarHeight = 3', '[palette]|nope = "#000000"', &
      '[palette]|text = "#00000080"', '[palette]|text = ["#000000", 1]', '[palette]|text = ["#000000", 0.5]', &
      '[palette]|text = [0, 0, 0, 1]', '[palette]|text = [0, 0, 0, 0.9]', '[palette]|Text = "#000000"', &
      '[palette]|text = 5', '[figure.vars]|TitleBarHeight = 30', '[figure.vars]|TitleBarHeight = 201', &
      '[figure.vars]|TitleBarHeight = -1', '[figure.vars]|TitleBarHeight = true', '[figure.vars]|Other = 1', &
      '[figure.vars]|TitleBarHeight = 0', '[imgui.colors]|Text = "#ffffff"', '[imgui.colors]|Text = 5', &
      '[imgui.colors]|Text = ["#ffffff", 0.5]', '[imgui.colors]|Bogus = "#ffffff"', '[imgui.colors]|Text = [1, 1, 1]', &
      '[imgui.vars]|WindowRounding = 4', '[imgui.vars]|WindowPadding = [8, 4]', '[imgui.vars]|X = true', &
      '[imgui.vars]|X = [1, 2, 3]', '[imgui.vars]|X = "a"', '[imgui.vars]|X = [1, "a"]', '[imgui.vars]|X = []', &
      '[imgui.vars]|X = -0', '[imgui.vars]|X = nan', '[imgui.vars]|X = -nan', '[imgui.vars]|X = nan(123)', &
      '[imgui.vars]|X = 1e400', '[imgui.vars]|X = 1e-400', '[imgui.vars]|X = -inf', '[imgui.vars]|X = infinity', &
      '[imgui.vars]|X = 0.1', '[imgui.vars]|X = [0.1, 1e-310]', '[imgui.vars]|Window Rounding = 3', &
      '[implot.colors]|Line = "#ff000080"', '[implot.colors]|Line = 1', '[implot.vars]|LineWeight = 2', &
      '[implot.vars]|LineWeight = [1]', '[imgui.vars]|X = 1|[imgui.colors]|Y = "#000000"|[imgui.vars]|Z = 2', &
      'base = "dark"^|font_size = 14^|', '~base~=~"dark"~', 'base = "dark"' // achar(11) // '|' // achar(12) // &
      'font = "f"', '[palette]|background = "#000000"|surface = "#111111"|raised_surface = "#222222"|' // &
      'border = "#333333"|text = "#ffffff"|dimmed_text = "#aaaaaa"|accent = "#ff0000"|text_on_accent = "#000000"|' // &
      'selection = "#444444"', '[palette]|success = "#00ff00"|warning = "#ffff00"|error = "#ff0000"', &
      'palette = "auto"|auto_dark = "nord"|auto_light = "paper"|[palette]|accent = "#123456"']
   endfunction malformed

   function decode(s) result(t)
   !< A malformed() text with its stand-ins replaced.
   character(len=*), intent(in)  :: s !< Coded.
   character(len=:), allocatable :: t !< Text.
   character(len=len(s))         :: buf !< Room.
   integer                       :: i !< Character.

   buf = s
   do i = 1, len(s)
      select case (s(i:i))
      case ('|') ; buf(i:i) = LF
      case ('~') ; buf(i:i) = TAB
      case ('^') ; buf(i:i) = CR
      case ('@') ; buf(i:i) = NUL
      endselect
   enddo
   t = buf
   endfunction decode

   subroutine check_malformed(flag)
   !< The malformed inputs (and a long line), with two prefixes.
   logical, intent(inout)          :: flag     !< Outcome.
   character(len=200), allocatable :: texts(:) !< Inputs.
   character(len=:), allocatable   :: t        !< One.
   integer                         :: i        !< Input.
   logical                         :: nan_same !< strtod's NaNs are glibc's.
   logical                         :: nan_dump !< This input's dump compared.

   texts = malformed()
   nan_same = strtod_nan_recorded()
   if (.not. nan_same) write(output_unit, '(A)') 'strtod: a NaN''s bits are not glibc''s here: the themes parsed from' &
      //' a NaN not compared'
   do i = 1, size(texts)
      t = decode(trim(texts(i)))
      nan_dump = nan_same .or. index(texts(i), 'nan') == 0
      call check_parse('input '//itoa(i)//' "'//trim(texts(i))//'"', t, 'test.toml', nan_dump)
      call check_parse('input '//itoa(i)//' (no prefix)', t, '', nan_dump)
   enddo
   t = 'lines = ['//repeat('"#a0b0c0", ', 60)//'"#010203"]'//LF//'[imgui.vars]'//LF//repeat('Y', 300)//' = 1'
   call check_parse('long lines', t, 'long.toml')
   if (.false.) flag = .false.
   endsubroutine check_malformed

   subroutine check_roles_lines(flag)
   !< Role names and indices, line palettes.
   logical, intent(inout)        :: flag    !< Outcome.
   character(len=15), parameter  :: NAMES(8) = [character(len=15) :: 'okabe-ito', 'Okabe-Ito', '', 'okabe-ito ', &
                                                'viridis', 'okabe', 'text', 'accent'] !< Probes.
   type(theme_color), allocatable :: lines(:) !< A palette's.
   integer(c_int)                :: r       !< Role.
   character(len=:), allocatable :: probe   !< A name.
   character(len=:), allocatable :: b       !< Result.
   integer                       :: i, j    !< Items.
   logical                       :: known   !< Known.

   do r = -2_c_int, ROLE_COUNT + 1_c_int
      call rec_text('role name '//itoa(r), hub_theme_role_name(r))
   enddo
   do i = 0, ROLE_COUNT + size(NAMES) - 1
      if (i < ROLE_COUNT) then
         probe = trim(ROLE_NAMES(i))
      else
         probe = trim(NAMES(i - ROLE_COUNT + 1))
         if (i - ROLE_COUNT + 1 == 4) probe = 'okabe-ito '
      endif
      call expect('role index "'//probe//'"', int(hub_theme_role_index(probe), int32))
      if (len(probe) > 0) call expect('role index "'//probe//' "', int(hub_theme_role_index(probe//' '), int32))
      known = hub_theme_line_palette(probe, lines)
      call expect('line palette "'//probe//'" known', known)
      if (.not. known) cycle
      b = ''
      do j = 1, size(lines)
         b = b//hex32(transfer(lines(j)%r, 0_int32))//hex32(transfer(lines(j)%g, 0_int32))// &
             hex32(transfer(lines(j)%b, 0_int32))//hex32(transfer(lines(j)%a, 0_int32))//' '
      enddo
      call rec_text('line palette "'//probe//'"', b)
   enddo
   if (.false.) flag = .false.
   endsubroutine check_roles_lines

   function lcg(state) result(x)
   !< A deterministic uniform number in [0, 1).
   integer(int64), intent(inout) :: state !< Generator's state.
   real(c_float)                 :: x     !< Number.

   state = iand(lcg_step(state), huge(state))
   x = real(real(shiftr(state, 31), real64) / 4294967296.0_real64, c_float)
   x = min(x, 0.99999994_c_float)
   endfunction lcg

   pure function lcg_step(state) result(next)
   !< state * 6364136223846793005 + 1442695040888963407 wrapped to 64 bits, two's complement, as gfortran computes it
   !< (the recorded values' generator), without an integer overflow (undefined in Fortran: ifx and nvfortran need not
   !< wrap): the product mod 2**64 in 16-bit limbs.
   integer(int64), intent(in) :: state !< State.
   integer(int64)             :: next  !< Next state.
   integer(int64), parameter  :: MASK = 65535_int64 !< A limb.
   integer(int64), parameter  :: A(0:3) = [int(z'7F2D', int64), int(z'4C95', int64), int(z'F42D', int64), &
                                           int(z'5851', int64)] !< 6364136223846793005, limbs from the lowest.
   integer(int64), parameter  :: C(0:3) = [int(z'814F', int64), int(z'F767', int64), int(z'7B7E', int64), &
                                           int(z'1405', int64)] !< 1442695040888963407, limbs from the lowest.
   integer(int64)             :: s(0:3), r(0:3), t !< The state's limbs (its bits), the result's, a sum.
   integer                    :: i, j               !< Limbs.

   do i = 0, 3
      s(i) = iand(shiftr(state, 16 * i), MASK)
   enddo
   r = C
   do i = 0, 3
      do j = 0, 3 - i
         r(i + j) = r(i + j) + s(i) * A(j) ! below 2**35: no overflow
      enddo
   enddo
   t = 0_int64
   do i = 0, 3
      t = t + r(i)
      r(i) = iand(t, MASK)
      t = shiftr(t, 16)
   enddo
   next = ior(ior(r(0), shiftl(r(1), 16)), shiftl(r(2), 32))
   if (r(3) >= 32768_int64) then ! the sign bit: the value minus 2**64
      next = ior(next, shiftl(r(3) - 32768_int64, 48)) - huge(next) - 1_int64
   else
      next = ior(next, shiftl(r(3), 48))
   endif
   endfunction lcg_step

   function lcg_color(state) result(c)
   !< An opaque colour of three `lcg` numbers drawn red first, in sequence (the side-by-side test's
   !< `theme_color(lcg(state), lcg(state), lcg(state), 1)` left the order to the compiler, and its multiplication
   !< overflowed: inside the random sets' loop gfortran's code drew colours no well-defined generator reproduces, so
   !< those sets' digest and count were recorded again from B with these, P27 K12).
   integer(int64), intent(inout) :: state   !< Generator's state.
   type(theme_color)             :: c       !< Colour.
   real(c_float)                 :: r, g, b !< Channels.

   r = lcg(state)
   g = lcg(state)
   b = lcg(state)
   c = theme_color(r, g, b, 1.0_c_float)
   endfunction lcg_color

   subroutine check_luminance(flag)
   !< Luminance over a grid (17 levels per channel, 1/255 steps around the sRGB knee, random floats) and contrast over
   !< colour pairs: the bits, digested.
   logical, intent(inout) :: flag  !< Outcome.
   type(theme_color)      :: a, b  !< Colours.
   integer                :: i, j, l !< Levels.
   integer(int64)         :: state !< Generator.
   real(c_float), allocatable :: levels(:) !< Channel levels.

   allocate(levels(0))
   do i = 0, 16
      levels = [levels, real(i, c_float) / 16.0_c_float]
   enddo
   do i = 0, 20
      levels = [levels, real(i, c_float) / 255.0_c_float, 0.04045_c_float + real(i - 10, c_float) * 1.0e-6_c_float]
   enddo
   call dg_start()
   do i = 1, size(levels)
      do j = 1, size(levels), 3
         do l = 1, size(levels), 5
            a = theme_color(levels(i), levels(j), levels(l), 1.0_c_float)
            call dg_add(bits(hub_theme_luminance(a)))
         enddo
      enddo
   enddo
   call dg_check('luminance grid')
   state = 12345_int64
   call dg_start()
   do i = 1, 20000
      a = lcg_color(state)
      b = lcg_color(state)
      call dg_add(bits(hub_theme_contrast(a, b)))
      call dg_add(bits(hub_theme_luminance(a)))
   enddo
   ! made where the math library is the recordings' (LIBM_RECORDED): `lin` calls C's `pow`, whose last bit in Intel's
   ! libimf.so (an ifx program links it before libm), Apple's and MinGW's math libraries differs from glibc's for some of
   ! these random colours (the grid's values round alike); the recording holds glibc's results, as bits (a digest: no
   ! tolerance applies)
   if (LIBM_RECORDED) then
      call dg_check('contrast and luminance (random)')
   else
      call expect_skip('contrast and luminance (random)')
   endif
   if (.false.) flag = .false.
   endsubroutine check_luminance

   function grey(g) result(c)
   !< A grey of level g / 255.
   integer, intent(in) :: g !< Level.
   type(theme_color)   :: c !< Colour.

   c = theme_color(real(g, c_float) / 255.0_c_float, real(g, c_float) / 255.0_c_float, &
                   real(g, c_float) / 255.0_c_float, 1.0_c_float)
   endfunction grey

   function passing_roles() result(roles)
   !< Roles that pass every pair.
   type(theme_color) :: roles(0:ROLE_COUNT - 1) !< Roles.

   roles = grey(0)
   roles(4) = grey(255)                                         ! text
   roles(5) = grey(170)                                         ! dimmed text
   roles(6) = theme_color(0.0_c_float, 0.0_c_float, 0.5_c_float, 1.0_c_float) ! accent
   roles(7) = grey(255)                                         ! text on accent
   roles(1) = grey(20)
   roles(2) = grey(40)
   roles(8) = grey(60)
   endfunction passing_roles

   subroutine check_contrast_sets(flag)
   !< check_contrast over role sets: each pair's foreground and background swept through the greys (and thousandths)
   !< across its threshold, random sets (digested), and every bundled palette's roles.
   logical, intent(inout)        :: flag   !< Outcome.
   integer, parameter            :: FG(6) = [4, 4, 4, 4, 5, 7] !< Pairs' foregrounds.
   integer, parameter            :: BG(6) = [0, 1, 2, 8, 0, 6] !< Pairs' backgrounds.
   type(theme_color)             :: roles(0:ROLE_COUNT - 1) !< A set.
   type(theme_def)               :: pal    !< A bundled palette.
   character(len=:), allocatable :: err    !< Its message.
   integer                       :: p, g, r, side !< Pair, level, role, which side.
   integer                       :: passes !< Sets passed.
   integer(int64)                :: state  !< Generator.
   integer(c_int)                :: i      !< Palette.

   passes = 0
   do p = 1, 6
      do side = 1, 2
         call dg_start()
         do g = 0, 1000
            roles = passing_roles()
            r = merge(FG(p), BG(p), side == 1)
            if (g <= 255) then
               roles(r) = grey(g)
            else
               roles(r) = theme_color(real(g - 256, c_float) / 745.0_c_float, real(g - 256, c_float) / 745.0_c_float, &
                                      real(g - 256, c_float) / 745.0_c_float, 1.0_c_float)
            endif
            call check_contrast('', roles, passes, .true.)
         enddo
         call dg_check('pair '//itoa(p)//' side '//itoa(side)//' levels 0-1000')
      enddo
   enddo
   state = 777_int64
   call dg_start()
   do g = 1, 5000
      do r = 0, ROLE_COUNT - 1
         roles(r) = lcg_color(state)
      enddo
      if (g > 2500) roles(4) = grey(255) ! text white: the later pairs reached
      if (g > 3750) roles(0:3) = grey(0)
      call check_contrast('', roles, passes, .true.)
   enddo
   call dg_check('random sets 1-5000')
   do i = 0_c_int, hub_theme_count(2_c_int) - 1_c_int
      if (.not. hub_theme_parse(hub_theme_text(2_c_int, i), 'p', pal, err)) then
         call fail('palette '//hub_theme_name(2_c_int, i)//' parses', err, flag)
         cycle
      endif
      call check_contrast('palette '//hub_theme_name(2_c_int, i), pal%roles, passes, .false.)
   enddo
   call expect('contrast sets passed', int(passes, int32))
   if (passes < 100) call fail('sets passed (>= 100)', itoa(passes), flag)
   endsubroutine check_contrast_sets

   subroutine check_keys(flag)
   !< Key names (every name of 1 to 3 characters over a set, the named keys and variants: digested) and chords.
   logical, intent(inout)        :: flag  !< Outcome.
   character(len=*), parameter   :: CHARS = 'af019 +-x'//achar(9)//'Z' !< Characters of the generated names.
   character(len=10), parameter  :: NAMED(22) = [character(len=10) :: 'enter', 'tab', 'backspace', 'delete', &
      'escape', 'space', 'left', 'right', 'up', 'down', 'home', 'end', 'pageup', 'pagedown', 'ctrl', 'shift', 'alt', &
      'super', 'Enter', 'CTRL', 'shortcut', 'f'] !< Named keys and variants.
   character(len=24), parameter  :: CHORDS(20) = [character(len=24) :: 'ctrl+s', 'ctrl+shift+f5', 'escape', 'ctrl+', &
      '+s', 'ctrl+shift', 's+t', 'ctrl+nope', 'ctrl++s', 'super+alt+z', 'f12', 'f13', 'ctrl+f1x', 'shift+f 1', &
      'ctrl+ s', 'ctrl +s', 'alt+ctrl+0', 'a+ctrl+b', 'ctrl+ctrl+q', 'pagedown'] !< Chords.
   character(len=:), allocatable :: name  !< A name.
   integer                       :: i, j, l !< Characters.
   integer(c_int)                :: cf     !< Chord.
   integer(c_int)                :: sf     !< Status.
   character(len=1)              :: ch     !< A one-character name.

   call dg_start()
   do i = 0, 127
      ch = achar(i) ! a character(len=1) first (nvfortran: achar(i) into a deferred-length variable)
      call key(ch)
   enddo
   do i = 1, len(CHARS)
      do j = 1, len(CHARS)
         name = 'f'//CHARS(i:i)//CHARS(j:j)
         call key(name)
         name = 'f'//CHARS(i:i)
         call key(name)
         do l = 1, len(CHARS)
            name = CHARS(l:l)//CHARS(i:i)//CHARS(j:j)
            call key(name)
         enddo
      enddo
   enddo
   call key('')
   call key('f1'//NUL)
   do i = 1, size(NAMED)
      call key(trim(NAMED(i)))
      call key(trim(NAMED(i))//' ')
      call key(' '//trim(NAMED(i)))
   enddo
   call dg_check('key names')
   do i = 1, size(CHORDS) + 1
      if (i <= size(CHORDS)) then
         name = trim(CHORDS(i))
      else
         name = ''
      endif
      call hub_error_set('none')
      sf = hub_parse_chord(name, 'ig_shortcut', cf)
      call rec_text('chord "'//name//'"', itoa(sf)//' '//itoa(cf))
      call rec_text('chord "'//name//'" message', f_error())
   enddo
   if (.false.) flag = .false.
   endsubroutine check_keys

   subroutine key(name)
   !< One key name into the digest.
   character(len=*), intent(in) :: name !< Name.

   call dg_add(itoa(hub_key_by_name(name)))
   endsubroutine key

   subroutine frame_geometry(w, h, border, maximized, valid, left, bar_h, geom)
   !< A synthetic frame geometry as the hub draws it (packed): the bar on top, the icon, the menus, the title and the
   !< three buttons (right or left).
   real(c_float), intent(in)  :: w, h                     !< Window [pixels].
   real(c_float), intent(in)  :: border                   !< Resize edges.
   logical,       intent(in)  :: maximized                !< Maximized.
   logical,       intent(in)  :: valid                    !< A bar drawn.
   logical,       intent(in)  :: left                     !< Buttons on the left.
   real(c_float), intent(in)  :: bar_h                    !< The bar's height.
   real(c_float), intent(out) :: geom(FRAME_GEOM_FLOATS)  !< Packed.
   real(c_float)              :: bw, b0                   !< A button's width, the buttons' left.
   integer                    :: kk, part                 !< Button, part.
   integer, parameter         :: RIGHT_ORDER(3) = [4, 5, 6] !< Minimize, maximize, close.
   integer, parameter         :: LEFT_ORDER(3) = [6, 4, 5]  !< Close first.

   geom = 0.0_c_float
   geom(1) = merge(1.0_c_float, 0.0_c_float, valid)
   geom(2) = w
   geom(3) = h
   geom(4) = border
   geom(5) = merge(1.0_c_float, 0.0_c_float, maximized)
   call set_part(geom, 0, 0.0_c_float, 0.0_c_float, w, bar_h)                       ! bar
   call set_part(geom, 1, 4.0_c_float, 2.5_c_float, 4.0_c_float + bar_h - 5.0_c_float, bar_h - 2.5_c_float) ! icon
   bw = 1.6_c_float * bar_h
   b0 = merge(0.0_c_float, w - 3.0_c_float * bw, left)
   do kk = 1, 3
      part = merge(LEFT_ORDER(kk), RIGHT_ORDER(kk), left)
      call set_part(geom, part, b0 + real(kk - 1, c_float) * bw, 0.0_c_float, b0 + real(kk, c_float) * bw, bar_h)
   enddo
   call set_part(geom, 2, merge(b0 + 3.0_c_float * bw, bar_h, left), 0.0_c_float, &
                 merge(b0 + 3.0_c_float * bw, bar_h, left) + 0.3_c_float * w, bar_h)  ! menus
   call set_part(geom, 3, 0.45_c_float * w, 0.0_c_float, 0.6_c_float * w, bar_h)      ! title
   endsubroutine frame_geometry

   subroutine set_part(geom, part, x0, y0, x1, y1)
   !< A part's rectangle in a packed geometry.
   real(c_float), intent(inout) :: geom(FRAME_GEOM_FLOATS) !< Geometry.
   integer,       intent(in)    :: part                    !< Part.
   real(c_float), intent(in)    :: x0, y0, x1, y1          !< Rectangle.

   geom(6 + 4 * part) = x0
   geom(7 + 4 * part) = y0
   geom(8 + 4 * part) = x1
   geom(9 + 4 * part) = y1
   endsubroutine set_part

   subroutine check_hits(what, geom, step, counts)
   !< The hit test of a geometry over its pixel grid (`step` apart, 3 pixels around it), digested.
   character(len=*), intent(in)    :: what                    !< What.
   real(c_float),    intent(in)    :: geom(FRAME_GEOM_FLOATS) !< Geometry.
   real(c_float),    intent(in)    :: step                    !< Grid step.
   integer,          intent(inout) :: counts(0:9)             !< Classes met.
   real(c_float)                   :: x, y                    !< A point.
   integer(c_int)                  :: hf                      !< Class.
   integer                         :: i, j                    !< Grid.

   call dg_start()
   do j = 0, int((geom(3) + 6.0_c_float) / step)
      y = -3.0_c_float + real(j, c_float) * step
      do i = 0, int((geom(2) + 6.0_c_float) / step)
         x = -3.0_c_float + real(i, c_float) * step
         hf = hub_frame_hit(geom, x, y)
         call dg_add(itoa(hf))
         if (hf >= 0_c_int .and. hf <= 9_c_int) counts(hf) = counts(hf) + 1
      enddo
   enddo
   call dg_check(what//': hits')
   endsubroutine check_hits

   subroutine check_frame_hit(flag)
   !< The hit test over synthetic geometries.
   logical, intent(inout) :: flag   !< Outcome.
   real(c_float)          :: geom(FRAME_GEOM_FLOATS) !< A geometry.
   real(c_float), parameter :: SIZES(2, 4) = reshape([320.0_c_float, 200.0_c_float, 97.0_c_float, 41.0_c_float, &
                                                       640.0_c_float, 480.0_c_float, 30.5_c_float, 20.25_c_float], &
                                                      [2, 4]) !< Window sizes.
   integer                :: s, m, v, lr, b !< Size, maximized, valid, side, border.
   integer                :: counts(0:9) !< Classes met.
   character(len=:), allocatable :: what !< The case.

   counts = 0
   do s = 1, 4
      do b = 1, 2
         do m = 0, 1
            do v = 0, 1
               do lr = 0, 1
                  call frame_geometry(SIZES(1, s), SIZES(2, s), 6.0_c_float * real(b, c_float), m == 1, v == 1, &
                                      lr == 1, 22.0_c_float, geom)
                  what = 'frame '//itoa(s)//' border '//itoa(b)//' max '//itoa(m)//' valid '//itoa(v)//' left '// &
                         itoa(lr)
                  call check_hits(what, geom, merge(1.0_c_float, 0.5_c_float, s == 3), counts)
               enddo
            enddo
         enddo
      enddo
   enddo
   geom = 0.0_c_float ! degenerate: no parts, a zero-size window
   geom(1) = 1.0_c_float
   call check_hits('degenerate', geom, 0.5_c_float, counts)
   if (any(counts == 0)) call fail('every class met (the least met)', itoa(minval(counts)), flag)
   endsubroutine check_frame_hit

   subroutine check_clock(flag)
   !< The clock never decreasing and advancing.
   logical, intent(inout) :: flag      !< Outcome.
   real(c_double)         :: f(2000)   !< Readings.
   integer                :: i, j      !< Reading.
   real(c_double)         :: sink      !< Busy work.

   sink = 0.0_c_double
   do i = 1, size(f)
      f(i) = hub_time()
      do j = 1, 200
         sink = sink + sqrt(real(j, c_double))
      enddo
   enddo
   if (any(f(2:) < f(:size(f) - 1))) call fail('clock never decreasing', 'F', flag)
   if (f(size(f)) - f(1) <= 0.0_c_double) call fail('clock advances', 'F', flag)
   if (sink < 0.0_c_double) write(output_unit, '(A)') 'never'
   endsubroutine check_clock

   subroutine check_last_error(flag)
   !< The chords' messages (`who` given), the last error set and read back.
   logical, intent(inout)          :: flag     !< Outcome.
   integer(c_int)                  :: cf, sf   !< Chord, status.
   character(len=:), allocatable   :: name     !< A name.
   integer                         :: j        !< Chord.
   character(len=12), parameter    :: HOOKED_CHORDS(4) = [character(len=12) :: 'ctrl+s', 'ctrl+nope', 'shift+ctrl', &
                                                          'f1x+alt'] !< Chords.

   do j = 1, 4
      name = trim(HOOKED_CHORDS(j))
      call hub_error_set('none')
      sf = hub_parse_chord(name, 'who', cf)
      call rec_text('hooked chord "'//name//'"', itoa(sf)//' '//itoa(cf))
      call rec_text('hooked chord "'//name//'" message', f_error())
   enddo
   call hub_error_set('set by the Fortran')
   if (f_error() /= 'set by the Fortran') call fail('set, read', f_error(), flag)
   call hub_error_set('')
   if (len(f_error()) /= 0) call fail('empty message', f_error(), flag)
   endsubroutine check_last_error

   subroutine run_tasks(jobs, main_before, main_after, t0, t1)
   !< Four tasks of error_work; the main thread's message before and after.
   type(error_job),               intent(out) :: jobs(4)     !< Their results.
   character(len=:), allocatable, intent(out) :: main_before !< Main's message, set before.
   character(len=:), allocatable, intent(out) :: main_after  !< ... read after.
   real(real64),                  intent(out) :: t0, t1      !< The clock before the starts, after the ends.
   type(task_object)                          :: t(4)        !< Tasks.
   class(*), allocatable                      :: data        !< A result.
   integer(int32)                             :: stat        !< Status.
   integer                                    :: i           !< Task.
   integer                                    :: waits       !< Polls.

   main_before = 'main message 2'
   call hub_error_set(main_before)
   t0 = hub_time()
   do i = 1, 4
      call t(i)%start(error_work, error_job(k=int(i, int32)))
   enddo
   do i = 1, 4
      waits = 0
      do while (.not. t(i)%done() .and. waits < 100000)
         call short_wait()
         waits = waits + 1
      enddo
      call t(i)%result(data, stat)
      if (allocated(data)) then
         select type (data)
         type is (error_job)
            jobs(i) = data
         endselect
         deallocate(data)
      endif
   enddo
   t1 = hub_time()
   main_after = f_error()
   endsubroutine run_tasks

   subroutine short_wait()
   !< A short busy wait.
   real(real64) :: t0 !< Start.

   t0 = hub_time()
   do while (hub_time() - t0 < 1.0e-4_real64)
   enddo
   endsubroutine short_wait

   subroutine check_threads(flag)
   !< The last error across threads.
   logical, intent(inout)        :: flag     !< Outcome.
   type(error_job)               :: jf(4)    !< Records.
   character(len=:), allocatable :: bf, af   !< Main's messages.
   real(real64)                  :: t0, t1   !< The main thread's readings.
   integer                       :: i        !< Task.

   call run_tasks(jf, bf, af, t0, t1)
   call rec_text('main kept', af)
   if (bf /= af) call fail('main kept', af, flag)
   do i = 1, 4
      if (.not. allocated(jf(i)%initial)) then
         call fail('task '//itoa(i)//' ran', 'F', flag)
         cycle
      endif
      call rec_text('task '//itoa(i)//' initial', jf(i)%initial)
      if (len(jf(i)%initial) /= 0) call fail('task '//itoa(i)//' initial empty', jf(i)%initial, flag)
      if (.not. jf(i)%kept) call fail('task '//itoa(i)//' kept', jf(i)%bad, flag)
      call rec_text('task '//itoa(i)//' failure (Fortran parser)', jf(i)%failure_fortran)
      call rec_text('task '//itoa(i)//' final', jf(i)%final)
      if (.not. (jf(i)%monotonic .and. jf(i)%first >= t0 .and. jf(i)%last <= t1 .and. jf(i)%last >= jf(i)%first)) &
         call fail('task '//itoa(i)//' clock between the main thread''s readings', 'F', flag)
   enddo
   endsubroutine check_threads

   ! ---- the app ---------------------------------------------------------------------------------------------------

   function f_error() result(msg)
   !< The Fortran store's last error (main thread).
   character(len=:), allocatable :: msg !< Message.

   call hub_error_get(msg)
   endfunction f_error

   function app_error() result(msg)
   !< The last error as the program reads it.
   character(len=:), allocatable :: msg !< Message.

   msg = f_error()
   endfunction app_error

   subroutine frames(n)
   !< n frames.
   integer, intent(in) :: n !< Frames.
   integer             :: i !< Frame.

   do i = 1, n
      if (.not. app%next_frame()) exit
   enddo
   endsubroutine frames

   subroutine app_geometry(w, h, geom, valid)
   !< The frame's geometry of the last frame, as figure_hub_frame's `frame_rect` and the state give it.
   real(c_float), intent(in)  :: w, h                    !< Window.
   real(c_float), intent(out) :: geom(FRAME_GEOM_FLOATS) !< Packed.
   logical,       intent(out) :: valid                   !< The bar was drawn.
   real(c_float)              :: r(4)                    !< A rectangle.
   integer(c_int)             :: found, mn, mx, s        !< Flags, status.
   integer                    :: part                    !< Part.

   geom = 0.0_c_float
   valid = .false.
   do part = 0, FRAME_PARTS - 1
      s = frame_rect(int(part, c_int), r, found)
      if (part == 0) valid = found /= 0_c_int
      call set_part(geom, part, r(1), r(2), r(3), r(4))
   enddo
   s = frame_state(mn, mx)
   geom(1) = merge(1.0_c_float, 0.0_c_float, valid)
   geom(2) = w
   geom(3) = h
   geom(4) = 6.0_c_float * real(loop_content_scale(), c_float)
   geom(5) = merge(1.0_c_float, 0.0_c_float, mx /= 0_c_int)
   endsubroutine app_geometry

   subroutine app_hits(what, w, h, flag)
   !< The frame's geometry checked, its hit test over a grid digested, figure_hub_frame's `frame_hit` the same as
   !< figure_hub_leaves' `hub_frame_hit` on it.
   character(len=*), intent(in)    :: what   !< What.
   real(c_float),    intent(in)    :: w, h   !< Window.
   logical,          intent(inout) :: flag   !< Outcome.
   real(c_float)                   :: geom(FRAME_GEOM_FLOATS) !< Geometry.
   logical                         :: valid  !< Drawn.
   integer(c_int)                  :: hub, other, s !< Classes, status.
   real(c_float)                   :: x, y   !< A point.
   integer                         :: i, j   !< Grid.

   call app_geometry(w, h, geom, valid)
   if (.not. valid) call fail(what//': bar drawn', 'F', flag)
   call expect(what//': geometry', geom)
   call dg_start()
   do j = 0, int(h + 6.0_c_float)
      y = -3.0_c_float + real(j, c_float)
      do i = 0, int(w + 6.0_c_float), 2
         x = -3.0_c_float + real(i, c_float) + 0.5_c_float * real(mod(j, 2), c_float)
         s = frame_hit(x, y, hub)
         other = hub_frame_hit(geom, x, y)
         call dg_add(itoa(other))
         if (hub /= other) call fail(what//' at '//itoa(i)//', '//itoa(j)//': frame_hit '//itoa(hub)// &
                                     ', hub_frame_hit', itoa(other), flag)
      enddo
   enddo
   call dg_check(what//': hits')
   endsubroutine app_hits

   function style_record() result(rec)
   !< What the style in effect shows: the 12 roles, Dear ImGui colours and variables, by their bits.
   character(len=:), allocatable :: rec    !< Record.
   character(len=14), parameter  :: COLORS(14) = [character(len=14) :: 'Text', 'TextDisabled', 'WindowBg', &
      'FrameBg', 'Button', 'ButtonHovered', 'Header', 'CheckMark', 'Border', 'TitleBgActive', 'MenuBarBg', &
      'PlotLines', 'SliderGrab', 'Separator'] !< Colours read.
   character(len=17), parameter  :: VARS(8) = [character(len=17) :: 'WindowRounding', 'FrameRounding', &
      'WindowPadding', 'FramePadding', 'ItemSpacing', 'ScrollbarSize', 'FrameBorderSize', 'TabRounding'] !< Variables.
   real(real64)                  :: rgba(4) !< A role.
   real(c_float)                 :: c(4)    !< A colour.
   real(c_double)                :: v(2)    !< A variable.
   integer(c_int)                :: n, s    !< Values, status.
   integer(int32)                :: stat    !< Status.
   integer                       :: i       !< Item.

   rec = ''
   do i = 0, ROLE_COUNT - 1
      call app%palette_color(trim(ROLE_NAMES(i)), rgba, stat=stat)
      rec = rec//trim(ROLE_NAMES(i))//' '//itoa(stat)//' '//bits(rgba(1))//bits(rgba(2))//bits(rgba(3))// &
            bits(rgba(4))//LF
   enddo
   do i = 1, size(COLORS)
      c = 0.0_c_float
      s = style_color(0_c_int, trim(COLORS(i)), 0_c_int, c)
      rec = rec//trim(COLORS(i))//' '//itoa(s)//' '//hex32(transfer(c(1), 0_int32))//hex32(transfer(c(2), 0_int32))// &
            hex32(transfer(c(3), 0_int32))//hex32(transfer(c(4), 0_int32))//LF
   enddo
   do i = 1, size(VARS)
      v = 0.0_c_double
      n = 2_c_int
      s = style_var(0_c_int, trim(VARS(i)), 0_c_int, v, n)
      rec = rec//trim(VARS(i))//' '//itoa(s)//' '//itoa(n)//' '//bits(v(1))//bits(v(2))//LF
   enddo
   endfunction style_record

   function style_sequence() result(rec)
   !< The styles applied in one order (every theme, look, palette, the line palettes, theme files good and
   !< malformed, saved and read back), each one's statuses, messages and what the style shows.
   character(len=:), allocatable   :: rec      !< Record.
   character(len=200), allocatable :: texts(:) !< Malformed inputs.
   character(len=*), parameter     :: FILE = 'figure_test_hub_leaves_paths.toml' !< A theme file.
   character(len=*), parameter     :: SAVED = 'figure_test_hub_leaves_paths_saved.toml' !< The saved style.
   integer(int32)                  :: stat     !< Status.
   integer(c_int)                  :: kind, i  !< Source.
   integer                         :: j, u     !< Input, unit.
   character(len=:), allocatable   :: name     !< A name.

   rec = ''
   call app%set_style('seal', stat=stat)
   rec = rec//'reset '//itoa(stat)//LF
   do kind = 0_c_int, 2_c_int
      do i = 0_c_int, hub_theme_count(kind) - 1_c_int
         name = hub_theme_name(kind, i)
         select case (kind)
         case (0_c_int) ; call app%set_style(name, stat=stat)
         case (1_c_int) ; call app%set_style(look=name, stat=stat)
         case default ; call app%set_style(palette=name, stat=stat)
         endselect
         rec = rec//'style '//itoa(kind)//' '//name//' '//itoa(stat)//LF
         if (stat /= FIG_OK) rec = rec//app_error()//LF
         call frames(1)
         rec = rec//style_record()
      enddo
   enddo
   call app%set_style('dark', lines='okabe-ito', stat=stat)
   rec = rec//'lines okabe-ito '//itoa(stat)//LF//style_record()
   call app%set_style('dark', lines='viridis', stat=stat)
   rec = rec//'lines viridis '//itoa(stat)//' '//app_error()//LF
   call app%set_style('nope', stat=stat)
   rec = rec//'style nope '//itoa(stat)//' '//app_error()//LF
   call app%set_style(palette='nope', stat=stat)
   rec = rec//'palette nope '//itoa(stat)//' '//app_error()//LF
   call app%set_style(look='nope', stat=stat)
   rec = rec//'look nope '//itoa(stat)//' '//app_error()//LF
   call app%set_style(palette='auto', auto_dark='nord', auto_light='paper', stat=stat)
   rec = rec//'auto '//itoa(stat)//LF//style_record()
   texts = malformed()
   do j = 1, size(texts)
      open(newunit=u, file=FILE, access='stream', form='unformatted', status='replace', action='write')
      write(u) decode(trim(texts(j)))
      close(u)
      call app%load_style(FILE, stat=stat)
      rec = rec//'file '//itoa(j)//' '//itoa(stat)//LF
      if (stat /= FIG_OK) then
         rec = rec//app_error()//LF
      else
         call frames(1)
         rec = rec//style_record()
      endif
   enddo
   call app%set_style('paper', look='fluent', stat=stat)
   call app%save_style(SAVED, stat=stat)
   rec = rec//'saved '//itoa(stat)//LF//file_text(SAVED)
   call app%load_style(SAVED, stat=stat)
   rec = rec//'saved loaded '//itoa(stat)//LF//style_record()
   open(newunit=u, file=FILE, status='old')
   close(u, status='delete')
   open(newunit=u, file=SAVED, status='old')
   close(u, status='delete')
   endfunction style_sequence

   function file_text(path) result(text)
   !< A file's bytes.
   character(len=*), intent(in)  :: path !< File.
   character(len=:), allocatable :: text !< Bytes.
   integer                       :: u, n !< Unit, size.

   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read')
   inquire(unit=u, size=n)
   allocate(character(len=max(n, 0)) :: text)
   if (n > 0) read(u) text
   close(u)
   endfunction file_text

   subroutine check_app(flag_frame, flag_styles)
   !< A headless app with the frame: its geometry and hit test (restored, maximized); the style sequence, line by
   !< line.
   logical, intent(inout)        :: flag_frame  !< Outcome: the frame.
   logical, intent(inout)        :: flag_styles !< Outcome: the styles.
   real(c_float), parameter      :: W = 400.0_c_float, H = 240.0_c_float !< Display.
   real(c_float)                 :: geom(FRAME_GEOM_FLOATS) !< Geometry.
   logical                       :: valid    !< Drawn.
   integer(c_int)                :: mn, mx, s !< State.
   integer(int32)                :: st       !< Status.
   character(len=:), allocatable :: rf       !< Record.
   integer                       :: a        !< A line's start.

   ! the Fortran loop and its bar ('figure', buttons on the right)
   call app%init_headless(int(W, int32), int(H, int32), stat=st, decorations='figure', buttons='right')
   if (st /= FIG_OK) call fail('init', itoa(st), flag_frame)
   call frames(3)
   call app_hits('restored', W, H, flag_frame)
   call app_geometry(W, H, geom, valid)
   call test_click(real(0.5_c_float * (geom(6 + 4 * 5) + geom(8 + 4 * 5)), real64), &
                   real(0.5_c_float * (geom(7 + 4 * 5) + geom(9 + 4 * 5)), real64))
   call frames(6)
   s = frame_state(mn, mx)
   if (mx == 0_c_int) call fail('maximized by its button', '0', flag_frame)
   call app_hits('maximized', W, H, flag_frame)

   rf = style_sequence()
   style_bytes = len(rf)
   a = 1
   do while (a <= len(rf))
      call expect('style sequence', '['//visible(line_of(rf, a))//']')
      compared = compared + 1_int64
      a = a + len(line_of(rf, a)) + 1
   enddo
   if (index(rf, 'file ') == 0 .or. len(rf) < 10000) call fail('style sequence ran (> 10000 bytes)', itoa(len(rf)), &
                                                               flag_styles)
   call app%destroy()
   endsubroutine check_app

   function line_of(s, a) result(l)
   !< The line of `s` starting at `a`.
   character(len=*), intent(in)  :: s !< Text.
   integer,          intent(in)  :: a !< Start.
   character(len=:), allocatable :: l !< Line.
   integer                       :: e !< Its end.

   e = index(s(a:), LF)
   if (e == 0) then
      l = s(a:)
   else
      l = s(a:a + e - 2)
   endif
   endfunction line_of
endprogram figure_test_hub_leaves_paths
