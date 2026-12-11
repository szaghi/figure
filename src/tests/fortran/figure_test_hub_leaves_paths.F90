!< figure_test_hub_leaves_paths_work, the tasks' work of figure_test_hub_leaves_paths (module procedures: they run on
!< tasks' threads).
module figure_test_hub_leaves_paths_work
!< figure_test_hub_leaves_paths_work, the tasks' work of figure_test_hub_leaves_paths (module procedures: they run on
!< tasks' threads).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_f_pointer, c_int, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : task_handle_object
use figure_c_native, only : fig_last_error, fig_set_last_error
use figure_hub_leaves, only : hub_error_get, hub_error_set, hub_parse_chord, hub_time
use figure_hub_native_ref, only : fig_key_chord

implicit none
private
public :: error_job, error_work, c_last_error, c_error_copy

type :: error_job
   !< A task's view of the last error: through the C++ (impl 1, the hooks NULL) or the Fortran store (impl 2, hooked).
   integer(int32)                :: impl = 1_int32       !< Implementation.
   integer(int32)                :: k = 0_int32          !< The task's number.
   character(len=:), allocatable :: initial              !< The message a new thread reads.
   logical                       :: kept = .false.       !< Each of 2000 messages read back as set.
   character(len=:), allocatable :: bad                  !< The first not read back: set, then read.
   character(len=:), allocatable :: failure              !< After a failure of the C++ hub (fig_key_chord).
   character(len=:), allocatable :: failure_fortran      !< After the same failure in Fortran (impl 2).
   character(len=:), allocatable :: failure_through_c    !< impl 2: the same read by the C++'s fig_last_error.
   character(len=:), allocatable :: final                !< The last message set.
   real(real64)                  :: first = 0.0_real64   !< impl 2: the clock at the start [s].
   real(real64)                  :: last = 0.0_real64    !< impl 2: at the end [s].
   logical                       :: monotonic = .true.   !< impl 2: 10^4 readings never decreasing.
endtype error_job

contains
   function c_last_error() result(msg)
   !< The C++'s fig_last_error (the Fortran store's when hooked); the main thread's (a function: see c_error_copy).
   character(len=:), allocatable :: msg !< Message.

   call c_error_copy(msg)
   endfunction c_last_error

   recursive subroutine c_error_copy(msg)
   !< The C++'s fig_last_error, any thread (a subroutine: gfortran keeps a deferred-length function result's length in
   !< static storage, shared by the threads).
   character(len=:), allocatable, intent(out) :: msg  !< Message.
   type(c_ptr)                                :: p    !< Its bytes.
   integer(c_int)                             :: n    !< Its length.
   character(kind=c_char), pointer            :: a(:) !< The bytes.
   integer                                    :: i    !< Byte.

   p = fig_last_error(n)
   allocate(character(len=max(n, 0_c_int)) :: msg)
   if (n <= 0_c_int .or. .not. c_associated(p)) return
   call c_f_pointer(p, a, [n])
   do i = 1, n
      msg(i:i) = a(i)
   enddo
   endsubroutine c_error_copy

   recursive subroutine get_error(impl, msg)
   !< The calling thread's last error by an implementation.
   integer(int32),                intent(in)  :: impl !< 1 C++, 2 Fortran.
   character(len=:), allocatable, intent(out) :: msg  !< Message.

   if (impl == 1_int32) then
      call c_error_copy(msg)
   else
      call hub_error_get(msg)
   endif
   endsubroutine get_error

   recursive subroutine set_error(impl, msg)
   !< The calling thread's last error by an implementation.
   integer(int32),   intent(in) :: impl !< 1 C++, 2 Fortran.
   character(len=*), intent(in) :: msg  !< Message.

   if (impl == 1_int32) then
      call fig_set_last_error(msg, len(msg, c_int))
   else
      call hub_error_set(msg)
   endif
   endsubroutine set_error

   recursive subroutine error_work(h, data)
   !< A task's messages: the first read (none yet), 2000 set and read back, a failure of the C++ hub's chord parser
   !< (and, impl 2, of the Fortran one, and the message read through the C++), the clock read 10^4 times (impl 2).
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
      call get_error(data%impl, data%initial)
      data%kept = .true.
      data%bad = ''
      do i = 1, 2000
         write(msg, '(A,I0,A,I0)') 'task ', data%k, ' message ', i
         call set_error(data%impl, trim(msg))
         call get_error(data%impl, got)
         if (len(got) /= len_trim(msg)) then
            if (data%kept) data%bad = trim(msg)//' / '//got//' (length)'
            data%kept = .false.
         elseif (got /= trim(msg)) then
            if (data%kept) data%bad = trim(msg)//' / '//got
            data%kept = .false.
         endif
      enddo
      s = fig_key_chord('ctrl+nope', 9_c_int, 'task_chord', 10_c_int, chord)
      call get_error(data%impl, data%failure)
      data%failure_fortran = ''
      data%failure_through_c = ''
      if (data%impl == 2_int32) then
         call set_error(data%impl, 'reset')
         s = hub_parse_chord('ctrl+nope', 'task_chord', chord)
         call get_error(data%impl, data%failure_fortran)
         call c_error_copy(data%failure_through_c)
         data%first = hub_time()
         prev = data%first
         do i = 1, 10000
            t = hub_time()
            if (t < prev) data%monotonic = .false.
            prev = t
         enddo
         data%last = prev
      endif
      write(msg, '(A,I0,A)') 'task ', data%k, ' done'
      call set_error(data%impl, trim(msg))
      call get_error(data%impl, data%final)
   endselect
   endsubroutine error_work
endmodule figure_test_hub_leaves_paths_work

program figure_test_hub_leaves_paths
!< figure_test_hub_leaves_paths, the hub's leaves on both paths: native/figure_theme.cpp and native/figure_native.cpp's
!< leaves against the Fortran path's figure_hub_leaves, side by side.
!<
!< szaghi/figure#15 G3, the hub map's H1 (src/paths/fortran/hub/). One program runs the same inputs through the C++
!< (the entry points of figure_hub_native_ref; the hub's hooks set to NULL) and through the Fortran path's seam, and
!< compares the results to the byte (every number by its bits):
!<
!< - the bundled sources: counts, names, texts, names joined, lookups by name (unknown names, a trailing blank);
!< - every bundled theme, look and palette parsed by both (the whole theme dumped), and malformed inputs reaching
!<   every message of the parser (sections, keys, values, colours, numbers by strtod: hex, inf, nan, a NUL, ...);
!< - the role names and indices, the line palettes, WCAG luminance over a colour grid and contrast over colour pairs,
!<   the palettes' contrast check over role sets swept across each pair's threshold (pass or the message, `%.2f`);
!< - the key names (every short name, `f` and what C's atoi reads) and the chords (statuses, chords, messages);
!< - the window frame's hit test over a pixel grid (half pixels) for window sizes, borders, maximized or not, the
!<   buttons left or right, a frame or none;
!< - the clock: the C++'s and the Fortran's agree in rate, each never decreasing; hooked, one clock;
!< - through the hooks: the C++'s parse and check_contrast running the Fortran (the theme back through the C++'s
!<   theme_t), the key table, the last error set on one side and read on the other;
!< - the last error across threads (tasks): a new thread's none, each thread's own, a C++ failure's message, the main
!<   thread's kept; the clock in a task between the main thread's readings;
!< - a headless app with the frame (decorations='figure'): the hub's own hit test against the Fortran over the
!<   frame's geometry, restored and maximized; every bundled style, look and palette applied, the line palettes, theme
!<   files loaded (good and malformed: the statuses and messages), the style saved: the same roles, Dear ImGui colours
!<   and variables, messages and saved file with the hooks NULL (the hub's C++) and set (the Fortran).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_float, c_funloc, c_int, &
                                        c_loc, c_null_funptr, c_ptr
use, intrinsic :: iso_fortran_env, only : error_unit, int32, int64, output_unit, real64
use figure, only : app_object, FIG_OK, task_object
use figure_c_native, only : fig_set_last_error, fig_style_color, fig_style_var, fig_time
use figure_hub_frame, only : frame_hit, frame_rect, frame_state
use figure_hub_leaves, only : hub_attach, hub_error_get, hub_error_set, hub_frame_hit, hub_key_by_name, &
                              hub_parse_chord, hub_theme_check_contrast, hub_theme_contrast, hub_theme_count, &
                              hub_theme_find, hub_theme_line_palette, hub_theme_luminance, hub_theme_name,    &
                              hub_theme_names, hub_theme_parse, hub_theme_role_index, hub_theme_role_name,     &
                              hub_theme_text, hub_time
use figure_hub_native_ref, only : fig_frame_hit_at, fig_key_by_name, fig_key_chord, fig_set_hub_hooks,           &
                                  fig_set_theme_hooks, fig_theme_check_contrast, fig_theme_contrast,             &
                                  fig_theme_count, fig_theme_find, fig_theme_line_palette, fig_theme_luminance,  &
                                  fig_theme_name, fig_theme_names, fig_theme_parse, fig_theme_role_index,        &
                                  fig_theme_role_name, fig_theme_text
use figure_hub_types, only : theme_color, theme_def, theme_dump, theme_put, theme_reset, theme_sink, hex32,     &
                             FRAME_GEOM_FLOATS, FRAME_PARTS, ROLE_COUNT, ROLE_NAMES
use figure_hub_loop, only : loop_content_scale
use figure_hub_loop_ref, only : ref_app_init_headless
use figure_test_hub_leaves_paths_work, only : c_last_error, error_job, error_work
use figure_testing, only : test_click

implicit none
character(len=1), parameter :: LF = achar(10)     !< Line feed.
character(len=1), parameter :: TAB = achar(9)     !< Tab.
character(len=1), parameter :: CR = achar(13)     !< Carriage return.
character(len=1), parameter :: NUL = achar(0)     !< NUL.
character(len=8), parameter :: KIND_DIRS(0:2) = [character(len=8) :: '', 'looks/', 'palettes/'] !< Kinds' folders.
integer, parameter          :: SECTIONS = 13      !< Checked sections.
character(len=20), parameter :: SECTION_NAMES(SECTIONS) = [character(len=20) :: 'sources', 'bundled parse', &
   'malformed parse', 'roles and lines', 'luminance', 'contrast check', 'keys and chords', 'frame hit', 'clock', &
   'through the hooks', 'threads', 'app frame', 'app styles'] !< Their names.
logical                     :: ok(SECTIONS)        !< Per section.
integer                     :: reported            !< Mismatches printed so far.
integer(int64)              :: compared = 0        !< Comparisons made.
integer                     :: parse_failed = 0    !< Inputs both parsers refused (their messages compared).
integer                     :: parse_passed = 0    !< Inputs both parsed (their themes compared).
integer                     :: style_bytes = 0     !< The style sequence's record [bytes].
type(app_object)            :: app                 !< Application (headless).
integer                     :: k                   !< Section.

ok = .true.
reported = 0
call hub_attach()   ! the hooks registered once (as app%init* does) ...
call detach()       ! ... and set to NULL: the hub's own C++ is the oracle until `attach` below

call check_sources(ok(1))
call check_bundled(ok(2))
call check_malformed(ok(3))
call check_roles_lines(ok(4))
call check_luminance(ok(5))
call check_contrast_sets(ok(6))
call check_keys(ok(7))
call check_frame_hit(ok(8))
call check_clock(ok(9))
call check_hooks(ok(10))
call check_threads(ok(11))
call check_app(ok(12), ok(13))

do k = 1, SECTIONS
   write(output_unit, '(A,A,L2)') 'figure_test_hub_leaves_paths: ', SECTION_NAMES(k), ok(k)
enddo
write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A)') 'figure_test_hub_leaves_paths: ', compared, ' comparisons; ', &
   parse_passed, ' texts parsed and ', parse_failed, ' refused by both; style sequence ', style_bytes, ' bytes'

write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine detach()
   !< The hub's hooks NULL: its own C++.

   call fig_set_hub_hooks(c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr)
   call fig_set_theme_hooks(c_null_funptr, c_null_funptr)
   endsubroutine detach

   subroutine attach()
   !< The hub's hooks the Fortran path's.

   call hub_attach(force=.true.)
   endsubroutine attach

   subroutine differ(what, a, b, flag)
   !< A mismatch: printed (the first 40), `flag` false.
   character(len=*), intent(in)    :: what !< What.
   character(len=*), intent(in)    :: a    !< The C++'s.
   character(len=*), intent(in)    :: b    !< The Fortran's.
   logical,          intent(inout) :: flag !< Section's outcome.

   flag = .false.
   reported = reported + 1
   if (reported > 40) return
   write(error_unit, '(A)') 'MISMATCH '//what
   write(error_unit, '(A)') '  C++:     ['//visible(a)//']'
   write(error_unit, '(A)') '  Fortran: ['//visible(b)//']'
   endsubroutine differ

   subroutine expect(what, a, b, flag)
   !< Two texts equal to the byte (lengths too), else a mismatch.
   character(len=*), intent(in)    :: what !< What.
   character(len=*), intent(in)    :: a    !< The C++'s.
   character(len=*), intent(in)    :: b    !< The Fortran's.
   logical,          intent(inout) :: flag !< Section's outcome.

   compared = compared + 1_int64
   if (len(a) /= len(b)) then
      call differ(what, a, b, flag)
   elseif (a /= b) then
      call differ(what, a, b, flag)
   endif
   endsubroutine expect

   function visible(s) result(v)
   !< `s` with control characters as \xx (the first 600 characters).
   character(len=*), intent(in)  :: s !< Text.
   character(len=:), allocatable :: v !< Printable.
   character(len=4)              :: esc !< An escape.
   integer                       :: i !< Character.

   v = ''
   do i = 1, min(len(s), 600)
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

   function c_text(p, n) result(s)
   !< `n` bytes at `p`.
   type(c_ptr),    intent(in)      :: p    !< Bytes.
   integer(c_int), intent(in)      :: n    !< Count.
   character(len=:), allocatable   :: s    !< Text.
   character(kind=c_char), pointer :: a(:) !< Bytes.
   integer                         :: i    !< Byte.

   if (n <= 0_c_int .or. .not. c_associated(p)) then
      s = ''
      return
   endif
   call c_f_pointer(p, a, [n])
   allocate(character(len=n) :: s)
   do i = 1, n
      s(i:i) = a(i)
   enddo
   endfunction c_text

   ! ---- C++ calls ----------------------------------------------------------------------------------------------------

   function cpp_parse(text, where, hooked, dump, err) result(parsed)
   !< The C++'s parse (hooked 0) or the hub's (hooked 1: the Fortran through the hook when attached), dumped.
   character(len=*),              intent(in)  :: text   !< Text.
   character(len=*),              intent(in)  :: where  !< Prefix.
   integer(c_int),                intent(in)  :: hooked !< 0 C++, 1 as the hub does.
   character(len=:), allocatable, intent(out) :: dump   !< The theme's dump ('' on failure).
   character(len=:), allocatable, intent(out) :: err    !< Message.
   logical                                    :: parsed !< Parsed.
   type(theme_sink), target                   :: sink   !< What the C++ emits into.

   call theme_reset(sink%theme)
   sink%err = ''
   parsed = fig_theme_parse(text, len(text, c_int), where, len(where, c_int), hooked, c_funloc(theme_put), &
                            c_loc(sink)) /= 0_c_int
   dump = ''
   if (parsed) dump = theme_dump(sink%theme)
   err = sink%err
   endfunction cpp_parse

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

   subroutine compare_parse(what, text, where, hooked, flag)
   !< One text parsed by both, compared: parsed, message, dump.
   character(len=*), intent(in)    :: what   !< What.
   character(len=*), intent(in)    :: text   !< Text.
   character(len=*), intent(in)    :: where  !< Prefix.
   integer(c_int),   intent(in)    :: hooked !< The C++ side: 0 its parser, 1 the hub's (the hook).
   logical,          intent(inout) :: flag   !< Section's outcome.
   character(len=:), allocatable   :: dc, df !< Dumps.
   character(len=:), allocatable   :: ec, ef !< Messages.
   logical                         :: pc, pf !< Parsed.

   pc = cpp_parse(text, where, hooked, dc, ec)
   pf = f_parse(text, where, df, ef)
   if (pc .and. pf) parse_passed = parse_passed + 1
   if (.not. (pc .or. pf)) parse_failed = parse_failed + 1
   if (pc .neqv. pf) call differ(what//': parsed', merge('T', 'F', pc), merge('T', 'F', pf), flag)
   call expect(what//': message', ec, ef, flag)
   call expect(what//': theme', dc, df, flag)
   endsubroutine compare_parse

   function cpp_contrast(roles, hooked, err) result(passed)
   !< The C++'s check_contrast (hooked 1: as the hub does).
   type(theme_color),             intent(in)  :: roles(0:ROLE_COUNT - 1) !< Roles.
   integer(c_int),                intent(in)  :: hooked                  !< 0 C++, 1 as the hub does.
   character(len=:), allocatable, intent(out) :: err                     !< Message.
   logical                                    :: passed                  !< Passed.
   type(theme_sink), target                   :: sink                    !< The message.
   real(c_float)                              :: rgba(4 * ROLE_COUNT)    !< RGBA.
   integer                                    :: r                       !< Role.

   do r = 0, ROLE_COUNT - 1
      rgba(4 * r + 1) = roles(r)%r
      rgba(4 * r + 2) = roles(r)%g
      rgba(4 * r + 3) = roles(r)%b
      rgba(4 * r + 4) = roles(r)%a
   enddo
   sink%err = ''
   passed = fig_theme_check_contrast(rgba, hooked, c_funloc(theme_put), c_loc(sink)) /= 0_c_int
   err = sink%err
   endfunction cpp_contrast

   subroutine compare_contrast(what, roles, hooked, flag, passes)
   !< One role set checked by both.
   character(len=*),  intent(in)              :: what                    !< What.
   type(theme_color), intent(in)              :: roles(0:ROLE_COUNT - 1) !< Roles.
   integer(c_int),    intent(in)              :: hooked                  !< The C++ side: 0 own, 1 the hub's.
   logical,           intent(inout)           :: flag                    !< Section's outcome.
   integer,           intent(inout), optional :: passes                  !< Sets passed, counted.
   character(len=:), allocatable              :: ec, ef                  !< Messages.
   logical                                    :: pc, pf                  !< Passed.

   pc = cpp_contrast(roles, hooked, ec)
   pf = hub_theme_check_contrast(roles, ef)
   if (pc .neqv. pf) call differ(what//': passed', merge('T', 'F', pc), merge('T', 'F', pf), flag)
   call expect(what//': message', ec, ef, flag)
   if (present(passes) .and. pc) passes = passes + 1
   endsubroutine compare_contrast

   ! ---- the sections -------------------------------------------------------------------------------------------------

   subroutine check_sources(flag)
   !< The bundled sources' tables.
   logical, intent(inout)        :: flag  !< Outcome.
   integer(c_int)                :: kind  !< Kind.
   integer(c_int)                :: i     !< Source.
   integer(c_int)                :: n     !< A length.
   type(c_ptr)                   :: p     !< A C text.
   logical                       :: found !< Found.
   character(len=:), allocatable :: tf    !< The Fortran's text.
   character(len=:), allocatable :: tc    !< The C++'s.
   character(len=13), parameter  :: PROBES(6) = [character(len=13) :: 'nope', 'Seal', 'seal ', 'fusion', 'nord', &
                                                 ''] !< Names looked up (trimmed but 'seal ').
   integer                       :: q     !< Probe.

   do kind = -1_c_int, 3_c_int
      if (fig_theme_count(kind) /= hub_theme_count(kind)) &
         call differ('count of kind '//itoa(kind), itoa(fig_theme_count(kind)), itoa(hub_theme_count(kind)), flag)
      p = fig_theme_names(kind, n)
      call expect('names of kind '//itoa(kind), c_text(p, n), hub_theme_names(kind), flag)
      do i = -1_c_int, fig_theme_count(kind)
         p = fig_theme_name(kind, i, n)
         call expect('name '//itoa(kind)//'/'//itoa(i), c_text(p, n), hub_theme_name(kind, i), flag)
         p = fig_theme_text(kind, i, n)
         call expect('text '//itoa(kind)//'/'//itoa(i), c_text(p, n), hub_theme_text(kind, i), flag)
      enddo
      do q = 1, size(PROBES) + fig_theme_count(kind)
         if (q <= size(PROBES)) then
            tc = trim(PROBES(q))
            if (q == 3) tc = 'seal '
         else
            p = fig_theme_name(kind, int(q - size(PROBES) - 1, c_int), n)
            tc = c_text(p, n)
         endif
         tf = hub_theme_find(kind, tc, found)
         p = fig_theme_find(kind, tc, len(tc, c_int), n)
         if (found .neqv. c_associated(p)) call differ('found '//itoa(kind)//' "'//tc//'"', &
                                                       merge('T', 'F', c_associated(p)), merge('T', 'F', found), flag)
         call expect('find '//itoa(kind)//' "'//tc//'"', c_text(p, n), tf, flag)
      enddo
   enddo
   endsubroutine check_sources

   subroutine check_bundled(flag)
   !< Every bundled source parsed by both, as the hub names it.
   logical, intent(inout)        :: flag  !< Outcome.
   integer(c_int)                :: kind  !< Kind.
   integer(c_int)                :: i     !< Source.
   character(len=:), allocatable :: name  !< Its name.

   do kind = 0_c_int, 2_c_int
      do i = 0_c_int, hub_theme_count(kind) - 1_c_int
         name = hub_theme_name(kind, i)
         call compare_parse('bundled '//name, hub_theme_text(kind, i), &
                            'themes/'//trim(KIND_DIRS(kind))//name//'.toml', 0_c_int, flag)
      enddo
   enddo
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

   texts = malformed()
   do i = 1, size(texts)
      t = decode(trim(texts(i)))
      call compare_parse('input '//itoa(i)//' "'//trim(texts(i))//'"', t, 'test.toml', 0_c_int, flag)
      call compare_parse('input '//itoa(i)//' (no prefix)', t, '', 0_c_int, flag)
   enddo
   t = 'lines = ['//repeat('"#a0b0c0", ', 60)//'"#010203"]'//LF//'[imgui.vars]'//LF//repeat('Y', 300)//' = 1'
   call compare_parse('long lines', t, 'long.toml', 0_c_int, flag)
   endsubroutine check_malformed

   subroutine check_roles_lines(flag)
   !< Role names and indices, line palettes.
   logical, intent(inout)        :: flag    !< Outcome.
   character(len=15), parameter  :: NAMES(8) = [character(len=15) :: 'okabe-ito', 'Okabe-Ito', '', 'okabe-ito ', &
                                                'viridis', 'okabe', 'text', 'accent'] !< Probes.
   type(theme_color), allocatable :: lines(:) !< The Fortran's.
   real(c_float)                 :: rgba(4 * 64) !< The C++'s.
   integer(c_int)                :: n       !< Its count.
   integer(c_int)                :: r       !< Role.
   type(c_ptr)                   :: p       !< A C text.
   character(len=:), allocatable :: probe   !< A name.
   character(len=:), allocatable :: a, b    !< Results.
   integer                       :: i, j    !< Items.
   logical                       :: known   !< The Fortran knows it.

   do r = -2_c_int, ROLE_COUNT + 1_c_int
      p = fig_theme_role_name(r, n)
      call expect('role name '//itoa(r), c_text(p, n), hub_theme_role_name(r), flag)
   enddo
   do i = 0, ROLE_COUNT + size(NAMES) - 1
      if (i < ROLE_COUNT) then
         probe = trim(ROLE_NAMES(i))
      else
         probe = trim(NAMES(i - ROLE_COUNT + 1))
         if (i - ROLE_COUNT + 1 == 4) probe = 'okabe-ito '
      endif
      if (fig_theme_role_index(probe, len(probe, c_int)) /= hub_theme_role_index(probe)) &
         call differ('role index "'//probe//'"', itoa(fig_theme_role_index(probe, len(probe, c_int))), &
                     itoa(hub_theme_role_index(probe)), flag)
      if (len(probe) > 0) then
         if (fig_theme_role_index(probe//' ', len(probe, c_int) + 1_c_int) /= hub_theme_role_index(probe//' ')) &
            call differ('role index "'//probe//' "', 'C++', 'Fortran', flag)
      endif
      rgba = -1.0_c_float
      n = fig_theme_line_palette(probe, len(probe, c_int), rgba, 64_c_int)
      known = hub_theme_line_palette(probe, lines)
      if ((n >= 0_c_int) .neqv. known) then
         call differ('line palette "'//probe//'" known', itoa(n), merge('T', 'F', known), flag)
         cycle
      endif
      if (.not. known) cycle
      a = ''
      b = ''
      do j = 1, n
         a = a//hex32(transfer(rgba(4 * j - 3), 0_int32))//hex32(transfer(rgba(4 * j - 2), 0_int32))// &
             hex32(transfer(rgba(4 * j - 1), 0_int32))//hex32(transfer(rgba(4 * j), 0_int32))//' '
      enddo
      do j = 1, size(lines)
         b = b//hex32(transfer(lines(j)%r, 0_int32))//hex32(transfer(lines(j)%g, 0_int32))// &
             hex32(transfer(lines(j)%b, 0_int32))//hex32(transfer(lines(j)%a, 0_int32))//' '
      enddo
      call expect('line palette "'//probe//'"', a, b, flag)
   enddo
   endsubroutine check_roles_lines

   function lcg(state) result(x)
   !< A deterministic uniform number in [0, 1).
   integer(int64), intent(inout) :: state !< Generator's state.
   real(c_float)                 :: x     !< Number.

   state = iand(state * 6364136223846793005_int64 + 1442695040888963407_int64, huge(state))
   x = real(real(shiftr(state, 31), real64) / 4294967296.0_real64, c_float)
   x = min(x, 0.99999994_c_float)
   endfunction lcg

   subroutine check_luminance(flag)
   !< Luminance over a grid (17 levels per channel, 1/255 steps around the sRGB knee, random floats) and contrast over
   !< colour pairs: the bits.
   logical, intent(inout) :: flag  !< Outcome.
   type(theme_color)      :: a, b  !< Colours.
   real(c_float)          :: va(4), vb(4) !< Their RGBA.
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
   do i = 1, size(levels)
      do j = 1, size(levels), 3
         do l = 1, size(levels), 5
            a = theme_color(levels(i), levels(j), levels(l), 1.0_c_float)
            va = [a%r, a%g, a%b, a%a]
            if (bits(fig_theme_luminance(va)) /= bits(hub_theme_luminance(a))) &
               call differ('luminance', bits(fig_theme_luminance(va)), bits(hub_theme_luminance(a)), flag)
         enddo
      enddo
   enddo
   state = 12345_int64
   do i = 1, 20000
      a = theme_color(lcg(state), lcg(state), lcg(state), 1.0_c_float)
      b = theme_color(lcg(state), lcg(state), lcg(state), 1.0_c_float)
      va = [a%r, a%g, a%b, a%a]
      vb = [b%r, b%g, b%b, b%a]
      if (bits(fig_theme_contrast(va, vb)) /= bits(hub_theme_contrast(a, b))) &
         call differ('contrast', bits(fig_theme_contrast(va, vb)), bits(hub_theme_contrast(a, b)), flag)
      if (bits(fig_theme_luminance(va)) /= bits(hub_theme_luminance(a))) &
         call differ('luminance (random)', bits(fig_theme_luminance(va)), bits(hub_theme_luminance(a)), flag)
   enddo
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
   !< across its threshold, random sets, and every bundled palette's roles.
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
         do g = 0, 1000
            roles = passing_roles()
            r = merge(FG(p), BG(p), side == 1)
            if (g <= 255) then
               roles(r) = grey(g)
            else
               roles(r) = theme_color(real(g - 256, c_float) / 745.0_c_float, real(g - 256, c_float) / 745.0_c_float, &
                                      real(g - 256, c_float) / 745.0_c_float, 1.0_c_float)
            endif
            call compare_contrast('pair '//itoa(p)//' side '//itoa(side)//' level '//itoa(g), roles, 0_c_int, flag, &
                                  passes)
         enddo
      enddo
   enddo
   state = 777_int64
   do g = 1, 5000
      do r = 0, ROLE_COUNT - 1
         roles(r) = theme_color(lcg(state), lcg(state), lcg(state), 1.0_c_float)
      enddo
      if (g > 2500) roles(4) = grey(255) ! text white: the later pairs reached
      if (g > 3750) roles(0:3) = grey(0)
      call compare_contrast('random set '//itoa(g), roles, 0_c_int, flag, passes)
   enddo
   do i = 0_c_int, hub_theme_count(2_c_int) - 1_c_int
      if (.not. hub_theme_parse(hub_theme_text(2_c_int, i), 'p', pal, err)) then
         call differ('palette '//hub_theme_name(2_c_int, i)//' parses', '', err, flag)
         cycle
      endif
      call compare_contrast('palette '//hub_theme_name(2_c_int, i), pal%roles, 0_c_int, flag, passes)
   enddo
   if (passes < 100) call differ('sets passed', '>= 100', itoa(passes), flag)
   endsubroutine check_contrast_sets

   subroutine check_keys(flag)
   !< Key names (every name of 1 to 3 characters over a set, the named keys and variants) and chords.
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
   integer(c_int)                :: cc, cf !< Chords.
   integer(c_int)                :: sc, sf !< Statuses.
   character(len=1)              :: ch     !< A one-character name.

   do i = 0, 127
      ch = achar(i) ! a character(len=1) first (nvfortran: achar(i) into a deferred-length variable)
      call compare_key(ch, flag)
   enddo
   do i = 1, len(CHARS)
      do j = 1, len(CHARS)
         name = 'f'//CHARS(i:i)//CHARS(j:j)
         call compare_key(name, flag)
         name = 'f'//CHARS(i:i)
         call compare_key(name, flag)
         do l = 1, len(CHARS)
            name = CHARS(l:l)//CHARS(i:i)//CHARS(j:j)
            call compare_key(name, flag)
         enddo
      enddo
   enddo
   call compare_key('', flag)
   call compare_key('f1'//NUL, flag)
   do i = 1, size(NAMED)
      call compare_key(trim(NAMED(i)), flag)
      call compare_key(trim(NAMED(i))//' ', flag)
      call compare_key(' '//trim(NAMED(i)), flag)
   enddo
   do i = 1, size(CHORDS) + 1
      if (i <= size(CHORDS)) then
         name = trim(CHORDS(i))
      else
         name = ''
      endif
      call fig_set_last_error('none', 4_c_int)
      call hub_error_set('none')
      sc = fig_key_chord(name, len(name, c_int), 'ig_shortcut', 11_c_int, cc)
      sf = hub_parse_chord(name, 'ig_shortcut', cf)
      if (sc /= sf .or. cc /= cf) call differ('chord "'//name//'"', itoa(sc)//' '//itoa(cc), itoa(sf)//' '//itoa(cf), &
                                              flag)
      call expect('chord "'//name//'" message', c_last_error(), f_error(), flag)
   enddo
   endsubroutine check_keys

   subroutine compare_key(name, flag)
   !< One key name by both.
   character(len=*), intent(in)    :: name !< Name.
   logical,          intent(inout) :: flag !< Outcome.

   compared = compared + 1_int64
   if (fig_key_by_name(name, len(name, c_int)) /= hub_key_by_name(name)) &
      call differ('key "'//name//'"', itoa(fig_key_by_name(name, len(name, c_int))), itoa(hub_key_by_name(name)), flag)
   endsubroutine compare_key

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

   subroutine compare_hits(what, geom, step, flag, counts)
   !< The hit test of a geometry over its pixel grid (`step` apart, 3 pixels around it) by both.
   character(len=*), intent(in)    :: what                    !< What.
   real(c_float),    intent(in)    :: geom(FRAME_GEOM_FLOATS) !< Geometry.
   real(c_float),    intent(in)    :: step                    !< Grid step.
   logical,          intent(inout) :: flag                    !< Outcome.
   integer,          intent(inout) :: counts(0:9)             !< Classes met.
   real(c_float)                   :: x, y                    !< A point.
   integer(c_int)                  :: hc, hf                  !< Classes.
   integer                         :: i, j                    !< Grid.

   do j = 0, int((geom(3) + 6.0_c_float) / step)
      y = -3.0_c_float + real(j, c_float) * step
      do i = 0, int((geom(2) + 6.0_c_float) / step)
         x = -3.0_c_float + real(i, c_float) * step
         hc = fig_frame_hit_at(geom, x, y)
         hf = hub_frame_hit(geom, x, y)
         compared = compared + 1_int64
         if (hc /= hf) then
            call differ(what//' at '//itoa(int(x * 2.0_c_float))//'/2, '//itoa(int(y * 2.0_c_float))//'/2', &
                        itoa(hc), itoa(hf), flag)
         elseif (hc >= 0_c_int .and. hc <= 9_c_int) then
            counts(hc) = counts(hc) + 1
         endif
      enddo
   enddo
   endsubroutine compare_hits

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
                  call compare_hits(what, geom, merge(1.0_c_float, 0.5_c_float, s == 3), flag, counts)
               enddo
            enddo
         enddo
      enddo
   enddo
   geom = 0.0_c_float ! degenerate: no parts, a zero-size window
   geom(1) = 1.0_c_float
   call compare_hits('degenerate', geom, 0.5_c_float, flag, counts)
   if (any(counts == 0)) call differ('every class met', 'all > 0', itoa(minval(counts)), flag)
   endsubroutine check_frame_hit

   subroutine check_clock(flag)
   !< The clocks: the C++'s and the Fortran's (the hooks NULL) each never decreasing and in step (one origin apart);
   !< hooked, the C++'s is the Fortran's: one never decreasing sequence.
   logical, intent(inout) :: flag      !< Outcome.
   real(c_double)         :: c(2000), f(2000) !< Readings.
   real(c_double)         :: offset   !< The origins' distance.
   real(c_double)         :: spread   !< Its largest change.
   integer                :: i, j     !< Reading.
   real(c_double)         :: sink     !< Busy work.

   sink = 0.0_c_double
   do i = 1, size(c)
      c(i) = fig_time()
      f(i) = hub_time()
      do j = 1, 200
         sink = sink + sqrt(real(j, c_double))
      enddo
   enddo
   if (any(c(2:) < c(:size(c) - 1))) call differ('C++ clock never decreasing', 'T', 'F', flag)
   if (any(f(2:) < f(:size(f) - 1))) call differ('Fortran clock never decreasing', 'T', 'F', flag)
   offset = c(1) - f(1)
   spread = maxval(abs((c - f) - offset))
   if (spread > 1.0e-3_c_double) call differ('clocks in step (largest drift [s])', '<= 1e-3', bits(spread), flag)
   if (c(size(c)) - c(1) <= 0.0_c_double .or. f(size(f)) - f(1) <= 0.0_c_double) &
      call differ('clocks advance', 'T', 'F', flag)
   if (sink < 0.0_c_double) write(output_unit, '(A)') 'never'
   call attach()
   do i = 1, size(c)
      c(i) = fig_time()
      f(i) = hub_time()
   enddo
   do i = 1, size(c)
      if (f(i) < c(i)) call differ('hooked: C++ then Fortran reading', bits(c(i)), bits(f(i)), flag)
      if (i > 1) then
         if (c(i) < f(i - 1)) call differ('hooked: Fortran then C++ reading', bits(f(i - 1)), bits(c(i)), flag)
      endif
   enddo
   call detach()
   endsubroutine check_clock

   subroutine check_hooks(flag)
   !< Through the hooks: the C++'s parse and check_contrast running the Fortran (each bundled source and malformed
   !< input, the theme back through theme_t), the chords through the hooked key table, the last error both ways.
   logical, intent(inout)          :: flag     !< Outcome.
   character(len=200), allocatable :: texts(:) !< Inputs.
   type(theme_color)               :: roles(0:ROLE_COUNT - 1) !< A set.
   integer(c_int)                  :: kind, i  !< Source.
   integer                         :: j, g     !< Input, level.
   integer(c_int)                  :: cc, cf, sc, sf !< Chords, statuses.
   character(len=:), allocatable   :: name     !< A name.
   character(len=12), parameter    :: HOOKED_CHORDS(4) = [character(len=12) :: 'ctrl+s', 'ctrl+nope', 'shift+ctrl', &
                                                          'f1x+alt'] !< Chords through the hooked key table.

   call attach()
   do kind = 0_c_int, 2_c_int
      do i = 0_c_int, hub_theme_count(kind) - 1_c_int
         name = hub_theme_name(kind, i)
         call compare_parse('hooked bundled '//name, hub_theme_text(kind, i), name, 1_c_int, flag)
      enddo
   enddo
   texts = malformed()
   do j = 1, size(texts)
      call compare_parse('hooked input '//itoa(j), decode(trim(texts(j))), 'h.toml', 1_c_int, flag)
   enddo
   do g = 0, 255, 5
      roles = passing_roles()
      roles(4) = grey(g)
      call compare_contrast('hooked level '//itoa(g), roles, 1_c_int, flag)
   enddo
   do j = 1, 4
      name = trim(HOOKED_CHORDS(j))
      call hub_error_set('none')
      sc = fig_key_chord(name, len(name, c_int), 'who', 3_c_int, cc)
      call expect('hooked chord "'//name//'": the C++ message read by both', c_last_error(), f_error(), flag)
      sf = hub_parse_chord(name, 'who', cf)
      if (sc /= sf .or. cc /= cf) call differ('hooked chord "'//name//'"', itoa(sc)//' '//itoa(cc), &
                                              itoa(sf)//' '//itoa(cf), flag)
   enddo
   call fig_set_last_error('set by the C++ entry', 20_c_int)
   call expect('C++ set, Fortran read', 'set by the C++ entry', f_error(), flag)
   call hub_error_set('set by the Fortran')
   call expect('Fortran set, C++ read', 'set by the Fortran', c_last_error(), flag)
   call hub_error_set('')
   call expect('empty message', '', c_last_error(), flag)
   call detach()
   endsubroutine check_hooks

   subroutine run_tasks(impl, jobs, main_before, main_after, t0, t1)
   !< Four tasks of error_work through an implementation; the main thread's message before and after.
   integer(int32),                intent(in)  :: impl        !< 1 C++ (hooks NULL), 2 Fortran (hooked).
   type(error_job),               intent(out) :: jobs(4)     !< Their results.
   character(len=:), allocatable, intent(out) :: main_before !< Main's message, set before.
   character(len=:), allocatable, intent(out) :: main_after  !< ... read after.
   real(real64),                  intent(out) :: t0, t1      !< The clock before the starts, after the ends.
   type(task_object)                          :: t(4)        !< Tasks.
   class(*), allocatable                      :: data        !< A result.
   integer(int32)                             :: stat        !< Status.
   integer                                    :: i           !< Task.
   integer                                    :: waits       !< Polls.

   main_before = 'main message '//itoa(impl)
   if (impl == 1_int32) then
      call fig_set_last_error(main_before, len(main_before, c_int))
   else
      call hub_error_set(main_before)
   endif
   t0 = hub_time()
   do i = 1, 4
      call t(i)%start(error_work, error_job(impl=impl, k=int(i, int32)))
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
   if (impl == 1_int32) then
      main_after = c_last_error()
   else
      main_after = f_error()
   endif
   endsubroutine run_tasks

   subroutine short_wait()
   !< A short busy wait.
   real(real64) :: t0 !< Start.

   t0 = hub_time()
   do while (hub_time() - t0 < 1.0e-4_real64)
   enddo
   endsubroutine short_wait

   subroutine check_threads(flag)
   !< The last error across threads: the same records through the C++ (hooks NULL) and the Fortran (hooked).
   logical, intent(inout)        :: flag     !< Outcome.
   type(error_job)               :: jc(4), jf(4) !< Records.
   character(len=:), allocatable :: bc, ac, bf, af !< Main's messages.
   real(real64)                  :: t0, t1   !< The main thread's readings.
   integer                       :: i        !< Task.

   call detach()
   call run_tasks(1_int32, jc, bc, ac, t0, t1)
   call attach()
   call run_tasks(2_int32, jf, bf, af, t0, t1)
   call detach()
   call expect('main kept (C++)', bc, ac, flag)
   call expect('main kept (Fortran)', bf, af, flag)
   do i = 1, 4
      if (.not. allocated(jc(i)%initial) .or. .not. allocated(jf(i)%initial)) then
         call differ('task '//itoa(i)//' ran', 'T', 'F', flag)
         cycle
      endif
      call expect('task '//itoa(i)//' initial', jc(i)%initial, jf(i)%initial, flag)
      call expect('task '//itoa(i)//' initial empty', '', jf(i)%initial, flag)
      if (.not. (jc(i)%kept .and. jf(i)%kept)) call differ('task '//itoa(i)//' kept', jc(i)%bad, jf(i)%bad, flag)
      call expect('task '//itoa(i)//' failure', jc(i)%failure, jf(i)%failure, flag)
      call expect('task '//itoa(i)//' failure (Fortran parser)', jc(i)%failure, jf(i)%failure_fortran, flag)
      call expect('task '//itoa(i)//' failure (through the C++)', jc(i)%failure, jf(i)%failure_through_c, flag)
      call expect('task '//itoa(i)//' final', jc(i)%final, jf(i)%final, flag)
      if (.not. (jf(i)%monotonic .and. jf(i)%first >= t0 .and. jf(i)%last <= t1 .and. jf(i)%last >= jf(i)%first)) &
         call differ('task '//itoa(i)//' clock between the main thread''s readings', 'T', 'F', flag)
   enddo
   endsubroutine check_threads

   ! ---- the app ---------------------------------------------------------------------------------------------------

   function f_error() result(msg)
   !< The Fortran store's last error (main thread).
   character(len=:), allocatable :: msg !< Message.

   call hub_error_get(msg)
   endfunction f_error

   function app_error(hooked) result(msg)
   !< The last error as the program reads it: the hub's C++ store (hooks NULL) or the Fortran's.
   logical, intent(in)           :: hooked !< The hooks set.
   character(len=:), allocatable :: msg    !< Message.

   if (hooked) then
      msg = f_error()
   else
      msg = c_last_error()
   endif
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
   !< The hub's frame geometry of the last frame, as fig_frame_rect and the state give it.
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
   !< The hub's fig_frame_hit (its own: hooks NULL) against the Fortran's on the hub's geometry, then hooked (the
   !< Fortran's) against the C++'s.
   character(len=*), intent(in)    :: what   !< What.
   real(c_float),    intent(in)    :: w, h   !< Window.
   logical,          intent(inout) :: flag   !< Outcome.
   real(c_float)                   :: geom(FRAME_GEOM_FLOATS) !< Geometry.
   logical                         :: valid  !< Drawn.
   integer(c_int)                  :: hub, other, s !< Classes, status.
   real(c_float)                   :: x, y   !< A point.
   integer                         :: i, j, hooked !< Grid, pass.

   call app_geometry(w, h, geom, valid)
   if (.not. valid) call differ(what//': bar drawn', 'T', 'F', flag)
   do hooked = 0, 1
      if (hooked == 1) call attach()
      do j = 0, int(h + 6.0_c_float)
         y = -3.0_c_float + real(j, c_float)
         do i = 0, int(w + 6.0_c_float), 2
            x = -3.0_c_float + real(i, c_float) + 0.5_c_float * real(mod(j, 2), c_float)
            s = frame_hit(x, y, hub)
            if (hooked == 0) then
               other = hub_frame_hit(geom, x, y)
            else
               other = fig_frame_hit_at(geom, x, y)
            endif
            if (hub /= other) call differ(what//' hooked '//itoa(hooked)//' at '//itoa(i)//', '//itoa(j), &
                                          itoa(merge(hub, other, hooked == 0)), itoa(merge(other, hub, hooked == 0)), &
                                          flag)
         enddo
      enddo
      if (hooked == 1) call detach()
   enddo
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
      s = fig_style_color(0_c_int, trim(COLORS(i)), len_trim(COLORS(i), c_int), 0_c_int, c)
      rec = rec//trim(COLORS(i))//' '//itoa(s)//' '//hex32(transfer(c(1), 0_int32))//hex32(transfer(c(2), 0_int32))// &
            hex32(transfer(c(3), 0_int32))//hex32(transfer(c(4), 0_int32))//LF
   enddo
   do i = 1, size(VARS)
      v = 0.0_c_double
      n = 2_c_int
      s = fig_style_var(0_c_int, trim(VARS(i)), len_trim(VARS(i), c_int), 0_c_int, v, n)
      rec = rec//trim(VARS(i))//' '//itoa(s)//' '//itoa(n)//' '//bits(v(1))//bits(v(2))//LF
   enddo
   endfunction style_record

   function style_sequence(hooked) result(rec)
   !< The styles applied in one order (every theme, look, palette, the line palettes, theme files good and
   !< malformed, saved and read back), each one's statuses, messages and what the style shows.
   logical, intent(in)             :: hooked   !< The hooks set.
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
         if (stat /= FIG_OK) rec = rec//app_error(hooked)//LF
         call frames(1)
         rec = rec//style_record()
      enddo
   enddo
   call app%set_style('dark', lines='okabe-ito', stat=stat)
   rec = rec//'lines okabe-ito '//itoa(stat)//LF//style_record()
   call app%set_style('dark', lines='viridis', stat=stat)
   rec = rec//'lines viridis '//itoa(stat)//' '//app_error(hooked)//LF
   call app%set_style('nope', stat=stat)
   rec = rec//'style nope '//itoa(stat)//' '//app_error(hooked)//LF
   call app%set_style(palette='nope', stat=stat)
   rec = rec//'palette nope '//itoa(stat)//' '//app_error(hooked)//LF
   call app%set_style(look='nope', stat=stat)
   rec = rec//'look nope '//itoa(stat)//' '//app_error(hooked)//LF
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
         rec = rec//app_error(hooked)//LF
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
   !< A headless app with the frame: the hit test on the hub's geometry (restored, maximized); the style sequence with
   !< the hooks NULL and set, compared.
   logical, intent(inout)        :: flag_frame  !< Outcome: the frame.
   logical, intent(inout)        :: flag_styles !< Outcome: the styles.
   real(c_float), parameter      :: W = 400.0_c_float, H = 240.0_c_float !< Display.
   real(c_float)                 :: geom(FRAME_GEOM_FLOATS) !< Geometry.
   logical                       :: valid    !< Drawn.
   integer(c_int)                :: mn, mx, s !< State.
   character(len=:), allocatable :: rc, rf   !< Records.
   integer                       :: i        !< Line.
   integer                       :: a, b     !< Lines' starts.

   ! the hub's C++ loop and its bar ('figure', buttons on the right): its hit test, hooked or not, is the one checked
   if (ref_app_init_headless(int(W, c_int), int(H, c_int), 1_c_int, 1_c_int) /= FIG_OK) &
      call differ('init', 'FIG_OK', 'a failure', flag_frame)
   call detach()
   call frames(3)
   call app_hits('restored', W, H, flag_frame)
   call app_geometry(W, H, geom, valid)
   call test_click(real(0.5_c_float * (geom(6 + 4 * 5) + geom(8 + 4 * 5)), real64), &
                   real(0.5_c_float * (geom(7 + 4 * 5) + geom(9 + 4 * 5)), real64))
   call frames(6)
   s = frame_state(mn, mx)
   if (mx == 0_c_int) call differ('maximized by its button', '1', '0', flag_frame)
   call app_hits('maximized', W, H, flag_frame)

   call detach()
   rc = style_sequence(.false.)
   call attach()
   call fig_set_last_error('hooks in effect', 15_c_int) ! the C++ entry writes the Fortran store
   if (f_error() /= 'hooks in effect') call differ('hooks in effect', 'hooks in effect', f_error(), flag_styles)
   rf = style_sequence(.true.)
   call detach()
   style_bytes = len(rc)
   if (rc /= rf .or. len(rc) /= len(rf)) then
      a = 1
      b = 1
      do i = 1, 100000 ! the first differing line
         if (a > len(rc) .or. b > len(rf)) exit
         if (line_of(rc, a) /= line_of(rf, b)) then
            call differ('style sequence, line '//itoa(i), line_of(rc, a), line_of(rf, b), flag_styles)
            exit
         endif
         a = a + len(line_of(rc, a)) + 1
         b = b + len(line_of(rf, b)) + 1
      enddo
      if (flag_styles) call differ('style sequence (lengths)', itoa(len(rc)), itoa(len(rf)), flag_styles)
   endif
   if (index(rc, 'file ') == 0 .or. len(rc) < 10000) call differ('style sequence ran', '> 10000', itoa(len(rc)), &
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
