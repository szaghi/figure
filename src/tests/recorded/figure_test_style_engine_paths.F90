!< figure_test_style_engine_paths, the Fortran path's style engine (figure_style_engine) against recorded values.
program figure_test_style_engine_paths
!< figure_test_style_engine_paths, the Fortran path's style engine (figure_style_engine) against recorded values.
!<
!< szaghi/figure#15 G3, the hub map's H3 (src/paths/fortran/hub/figure_style_engine.F90), and P27 (K12). Once a
!< side-by-side test of the Fortran engine against native/figure_native.cpp's (each operation run by both from the same
!< state, compared to the bit, their saved styles to the byte); since K12 the Fortran engine runs alone, on the Fortran
!< path's loop, and its values are checked against those recorded from it where it equalled the C++ (figure_test_expect,
!< src/tests/data/sbs). After each operation (label: the operation) the status and the message, and digests (64-bit
!< FNV-1a over their bits) of what the style shows: the core's whole `ui_style` (`ImGuiStyle` field by field), the
!< plots' style stores (ImPlot's variables and colours as stored, ImPlot3D's colours and variables), the derived state
!< the loop reads (the window's background, the roles, the title bar: figure_hub_state's `hub_style_get`), the 12 roles
!< in effect, the line colours and the colour or variable the operation read; whether the line colours' generation
!< moved and the default font's name; after each successful operation the style saved (`style_save`), its file's
!< length and digest. The operations:
!<
!< - (a) every field and colour of the style set and read back by name (the values given);
!< - (b) every built-in theme x look x palette (and "auto") x line palette, each part given or kept, on a dark and on a
!<   light system, the auto pairs, and every error (unknown theme, look, palette, line palette, auto pair; no part);
!< - (c) every bundled theme, look and palette loaded as a theme file, then theme files written here (fonts, title
!<   bars, the plots' variables and colours, [palette] tables, every error), each saved file loaded back;
!< - (d) every Dear ImGui variable and colour by name read and set, ImPlot's and ImPlot3D's, and every refusal;
!< - (e) pushes and pops across the three libraries, one pop undoing whichever library pushed last, and the refusals;
!< - (f) a change of the system's light or dark setting handled at the next frame (the loop calling the engine);
!< - (g) the initial style of a new context: "seal", FIGURE_STYLE naming a theme, a theme file, an unknown style;
!< - (h) save_style's numbers: a sweep of values written (figure_hub_format's short_float, once checked against C's
!<   `%.*g`/`strtof`).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real32, real64
use figure, only : app_object, FIG_OK
use figure_base, only : figure_last_error
use figure_core_style, only : core_style_get, core_style_put
use figure_font_registry, only : font_style
use figure_hub_leaves, only : hub_theme_count, hub_theme_name
use figure_hub_state, only : hub_style_get
use figure_hub_types, only : ROLE_COUNT, ROLE_NAMES, THEME_KIND_LOOKS, THEME_KIND_PALETTES, THEME_KIND_THEMES, &
                             theme_color
use figure_plot_style, only : ps_field
use figure_style_engine, only : style_color, style_input_system_theme, style_lines, style_load, &
                                style_palette_color, style_pop, style_push_color, style_push_var, style_save, &
                                style_set_parts, style_var
use figure_test_expect, only : expect, expect_done
use figure_ui_style, only : style_color_name, style_var_kind, style_var_name, ui_style, UI_COL_COUNT, UI_STYLE_BOOL, &
                            UI_STYLE_INT, UI_STYLE_VARS, UI_STYLE_VEC2

implicit none

interface
   function c_setenv(name, value, overwrite) result(r) bind(C, name='setenv')
   !< POSIX setenv.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)   !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*)  !< Value, NUL-terminated.
   integer(c_int),         value      :: overwrite !< Overwrite.
   integer(c_int)                     :: r         !< 0.
   endfunction c_setenv

   function c_unsetenv(name) result(r) bind(C, name='unsetenv')
   !< POSIX unsetenv.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   integer(c_int)                     :: r       !< 0.
   endfunction c_unsetenv
endinterface

type :: snapshot
   !< What a style shows.
   integer(int32), allocatable   :: style(:)        !< `ImGuiStyle` as a `ui_style`'s words.
   real(real64)                  :: pvars(2, 64) = 0.0_real64 !< ImPlot's variables.
   real(real64)                  :: pcols(4, 64) = 0.0_real64 !< ImPlot's colours as stored.
   integer(int32)                :: npv = 0, npc = 0 !< How many.
   real(c_float)                 :: p3(4, 32) = 0.0_c_float   !< ImPlot3D's colours as stored and variables.
   real(c_float)                 :: clear(3) = 0.0_c_float    !< The loop's window background.
   real(c_float)                 :: roles(48) = 0.0_c_float   !< The loop's roles.
   integer(c_int)                :: has_roles = 0_c_int       !< A palette's.
   real(c_float)                 :: title_bar = 0.0_c_float   !< The loop's title bar.
   real(c_float)                 :: proles(4, 0:ROLE_COUNT - 1) = 0.0_c_float !< Roles by the engine.
   integer(c_int)                :: lines(64) = 0_c_int       !< Line colours by the engine.
   integer(c_int)                :: n_lines = 0_c_int         !< How many.
   integer(c_int)                :: generation = 0_c_int      !< Their generation.
   character(len=:), allocatable :: font            !< The default font's name.
endtype snapshot

type :: msg_t
   !< A message.
   character(len=:), allocatable :: s !< Text.
endtype msg_t

character(len=1), parameter :: LF = achar(10) !< Line feed.
character(len=*), parameter :: SAVED_F = 'figure_test_style_engine_paths_f.toml' !< The style saved, loaded back.
character(len=*), parameter :: FILE = 'figure_test_style_engine_paths.toml'      !< A theme file written here.
integer, parameter          :: SECTIONS = 8   !< Sections.
character(len=16), parameter :: SECTION_NAMES(SECTIONS) = [character(len=16) :: 'mirror', 'set_style parts', &
   'theme files', 'by name', 'push and pop', 'system theme', 'initial style', 'numbers'] !< Their names.
logical                     :: ok(SECTIONS)   !< Per section (the direct checks).
type(app_object)            :: app            !< Application (headless).
integer                     :: reported = 0   !< Mismatches printed.
integer(int64)              :: cases = 0      !< Operations checked.
integer(int64)              :: saves = 0      !< Saved files checked.
integer                     :: k              !< Section.
type(snapshot)              :: seq_snaps(400) !< A sequence's snapshots.
integer(c_int)              :: seq_stats(400) !< Its statuses.
type(msg_t)                 :: seq_msgs(400)  !< Its messages.
character(len=64)           :: seq_labels(400) !< Its steps.
integer                     :: seq_n = 0      !< Steps taken.

ok = .true.
call app%init_headless(640_int32, 480_int32)
call check_mirror(ok(1))
call sync('seal')
call check_parts(ok(2))
call check_files(ok(3))
call check_names(ok(4))
call check_pushes(ok(5))
call check_system(ok(6))
call check_numbers(ok(8))
call app%destroy()
call check_initial(ok(7))
call delete(SAVED_F)
call delete(FILE)
do k = 1, SECTIONS
   write(output_unit, '(A,A,L2)') 'figure_test_style_engine_paths: ', SECTION_NAMES(k), ok(k)
enddo
write(output_unit, '(A,I0,A,I0,A)') 'figure_test_style_engine_paths: ', cases, ' operations and ', saves, &
   ' saved files checked'
if (.not. all(ok)) error stop 'figure_test_style_engine_paths: a direct check failed'
call expect_done()

contains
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

   ! ---- helpers ----------------------------------------------------------------------------------------------------

   function itoa(i) result(s)
   !< An integer as text.
   integer, intent(in)           :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   subroutine mismatch(flag, what)
   !< A failed direct check: the flag cleared, the first ones printed.
   logical,          intent(inout) :: flag !< Outcome.
   character(len=*), intent(in)    :: what !< What differs.

   flag = .false.
   reported = reported + 1
   if (reported <= 40) write(output_unit, '(A)') 'figure_test_style_engine_paths: '//what
   endsubroutine mismatch

   function file_text(path) result(text)
   !< A file's bytes ('' if missing).
   character(len=*), intent(in)  :: path !< File.
   character(len=:), allocatable :: text !< Bytes.
   integer                       :: u, n, ios !< Unit, size, status.

   text = ''
   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0) return
   inquire(unit=u, size=n)
   deallocate(text)
   allocate(character(len=max(n, 0)) :: text)
   if (n > 0) read(u) text
   close(u)
   endfunction file_text

   subroutine write_file(path, text)
   !< A file written.
   character(len=*), intent(in) :: path !< File.
   character(len=*), intent(in) :: text !< Bytes.
   integer                      :: u    !< Unit.

   open(newunit=u, file=path, access='stream', form='unformatted', status='replace', action='write')
   write(u) text
   close(u)
   endsubroutine write_file

   subroutine delete(path)
   !< A file deleted if present.
   character(len=*), intent(in) :: path !< File.
   integer                      :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0) close(u, status='delete')
   endsubroutine delete

   subroutine frames(n)
   !< n frames.
   integer, intent(in) :: n !< Frames.
   integer             :: i !< Frame.

   do i = 1, n
      if (.not. app%next_frame()) exit
   enddo
   endsubroutine frames

   ! ---- snapshots and their records ----------------------------------------------------------------------------------

   subroutine take(sn)
   !< What the style shows now.
   type(snapshot), intent(inout) :: sn     !< Snapshot.
   type(ui_style)                :: s      !< The style.
   type(theme_color)             :: roles(0:ROLE_COUNT - 1) !< The loop's roles.
   logical                       :: has_roles !< A palette's.
   character(len=64)             :: name   !< A plot field's name.
   character(len=256)            :: font   !< The font's name.
   real(real64)                  :: v(4)   !< Values.
   real(c_float)                 :: c(4)   !< A colour.
   real(c_double)                :: d(2)   !< A variable.
   integer(int32)                :: kind   !< Kind.
   integer(c_int)                :: st, n  !< Status, count.
   integer                       :: i      !< Item.
   character(len=13), parameter  :: COLS3(14) = [character(len=13) :: 'TitleText', 'InlayText', 'FrameBg', 'PlotBg', &
      'PlotBorder', 'LegendBg', 'LegendBorder', 'LegendText', 'AxisText', 'AxisGrid', 'AxisTick', 'AxisBg', &
      'AxisBgHovered', 'AxisBgActive'] !< ImPlot3D's colours.
   character(len=18), parameter  :: VARS3(11) = [character(len=18) :: 'LineWeight', 'MarkerSize', 'FillAlpha', &
      'PlotDefaultSize', 'PlotMinSize', 'PlotPadding', 'LabelPadding', 'ViewScaleFactor', 'LegendPadding', &
      'LegendInnerPadding', 'LegendSpacing'] !< ImPlot3D's variables.

   call core_style_get(s)
   sn%style = transfer(s, [0_int32])
   sn%npv = 0
   do while (ps_field(0_int32, .false., sn%npv, name, v, kind))
      sn%npv = sn%npv + 1
      sn%pvars(:, sn%npv) = v(1:2)
   enddo
   sn%npc = 0
   do while (ps_field(0_int32, .true., sn%npc, name, v, kind))
      sn%npc = sn%npc + 1
      sn%pcols(:, sn%npc) = v
   enddo
   do i = 1, size(COLS3)
      c = 0.0_c_float
      st = style_color(2_c_int, trim(COLS3(i)), 2_c_int, c)
      sn%p3(:, i) = c
   enddo
   do i = 1, size(VARS3)
      d = 0.0_c_double
      n = 0_c_int
      st = style_var(2_c_int, trim(VARS3(i)), 0_c_int, d, n)
      sn%p3(1:2, 14 + i) = real(d, c_float)
   enddo
   call hub_style_get(sn%clear, roles, has_roles, sn%title_bar)
   do i = 0, ROLE_COUNT - 1
      sn%roles(4 * i + 1:4 * i + 4) = [roles(i)%r, roles(i)%g, roles(i)%b, roles(i)%a]
   enddo
   sn%has_roles = merge(1_c_int, 0_c_int, has_roles)
   do i = 0, ROLE_COUNT - 1
      c = 0.0_c_float
      st = style_palette_color(trim(ROLE_NAMES(i)), c)
      sn%proles(:, i) = c
   enddo
   sn%lines = 0_c_int
   st = style_lines(sn%lines, 64_c_int, sn%n_lines, sn%generation)
   font = ''
   st = font_style(2_c_int, ' ', font, n)
   sn%font = font(1:min(int(n), len(font)))
   endsubroutine take

   ! ---- records: digests of what a style shows ----------------------------------------------------------------------

   pure subroutine fnv_word(h, w)
   !< FNV-1a's step over a 32-bit word: h = (h xor w) * 0x100000001B3 mod 2**64, in 32-bit halves (no overflow).
   integer(int64), intent(inout) :: h(2) !< State (high, low), each in [0, 2**32).
   integer(int32), intent(in)    :: w    !< Word.
   integer(int64), parameter     :: M32 = 4294967295_int64 !< 2**32 - 1.
   integer(int64), parameter     :: P = 435_int64          !< 0x1B3, the prime's low part (its high part: 2**40).
   integer(int64)                :: lo, hi, plo           !< Halves, a product.

   lo = ieor(h(2), iand(int(w, int64), M32))
   hi = h(1)
   plo = lo * P
   hi = iand(hi * P + ishft(plo, -32) + ishft(iand(lo, 16777215_int64), 8), M32)
   h = [hi, iand(plo, M32)]
   endsubroutine fnv_word

   function digest(w) result(s)
   !< 32-bit words' FNV-1a digest, 16 hexadecimal digits.
   integer(int32), intent(in) :: w(:) !< Words.
   character(len=16)          :: s    !< Digest.
   integer(int64)             :: h(2) !< State.
   integer                    :: i    !< Word.

   h = [3421674724_int64, 2216829733_int64]
   do i = 1, size(w)
      call fnv_word(h, w(i))
   enddo
   write(s, '(Z8.8,Z8.8)') h(1), h(2)
   endfunction digest

   function text_digest(t) result(s)
   !< A text's bytes' digest.
   character(len=*), intent(in) :: t !< Text.
   character(len=16)            :: s !< Digest.
   integer(int32)               :: w(len(t)) !< Its bytes.
   integer                      :: i !< Byte.

   do i = 1, len(t)
      w(i) = ichar(t(i:i), int32)
   enddo
   s = digest(w)
   endfunction text_digest

   subroutine record(what, st, msg, sn, gen_before, rgba, values, count)
   !< An operation's outcome checked: status, digests of what the style shows and of what the operation read, the
   !< lines' generation moved, the default font, the message.
   character(len=*), intent(in) :: what       !< The operation.
   integer(c_int),   intent(in) :: st         !< Status.
   character(len=*), intent(in) :: msg        !< Message.
   type(snapshot),   intent(in) :: sn         !< What the style shows after it.
   integer(c_int),   intent(in) :: gen_before !< The lines' generation before.
   real(c_float),    intent(in) :: rgba(4)    !< A colour read.
   real(c_double),   intent(in) :: values(2)  !< A variable read.
   integer(c_int),   intent(in) :: count      !< Its count.

   call expect(what, 'status ' // itoa(int(st)) // &
      ' style ' // digest(sn%style) // &
      ' plots ' // digest([sn%npv, sn%npc, transfer(sn%pvars, 0_int32, 256), transfer(sn%pcols, 0_int32, 512), &
                           transfer(sn%p3, 0_int32, 128)]) // &
      ' loop ' // digest([transfer(sn%clear, 0_int32, 3), transfer(sn%roles, 0_int32, 48), int(sn%has_roles, int32), &
                          transfer(sn%title_bar, 0_int32)]) // &
      ' engine ' // digest([transfer(sn%proles, 0_int32, size(sn%proles)), int(sn%n_lines, int32), &
                            int(sn%lines, int32)]) // &
      ' read ' // digest([transfer(rgba, 0_int32, 4), transfer(values, 0_int32, 4), int(count, int32)]) // &
      ' lines moved ' // merge('T', 'F', sn%generation /= gen_before) // ' font ' // sn%font // ' | ' // msg)
   endsubroutine record

   subroutine sync(name)
   !< The style `name` set.
   character(len=*), intent(in) :: name !< Theme.
   integer(c_int)               :: st   !< Status.

   st = style_set_parts(name, '', '', '', '', '')
   endsubroutine sync

   subroutine run_case(flag, what, op, s1, s2, s3, s4, s5, s6, lib, set, v, n)
   !< One operation, checked; saved after a success.
   logical,          intent(inout)        :: flag   !< Outcome.
   character(len=*), intent(in)           :: what   !< Its description.
   integer,          intent(in)           :: op     !< 1 set_style parts, 2 load, 3 style colour, 4 style variable,
                                                    !< 5 push colour, 6 push variable, 7 pop colours, 8 pop variables.
   character(len=*), intent(in), optional :: s1, s2, s3, s4, s5, s6 !< Texts.
   integer,          intent(in), optional :: lib, set, n !< Library, set, count.
   real(real64),     intent(in), optional :: v(4)   !< Values.
   type(snapshot)                         :: pre, pf !< Before, after.
   integer(c_int)                         :: sf     !< Status.
   character(len=:), allocatable          :: mf     !< Message.
   real(c_float)                          :: rf(4)  !< Colour read.
   real(c_double)                         :: df(2)  !< Variable read.
   integer(c_int)                         :: nf     !< Count read.

   cases = cases + 1
   call take(pre)
   call apply(sf, rf, df, nf, op, s1, s2, s3, s4, s5, s6, lib, set, v, n)
   mf = ''
   if (sf /= FIG_OK) mf = figure_last_error()
   call take(pf)
   call record(what, sf, mf, pf, pre%generation, rf, df, nf)
   if (sf == FIG_OK .and. op <= 2) call compare_saves(flag, what)
   endsubroutine run_case

   subroutine apply(st, rgba, values, count, op, s1, s2, s3, s4, s5, s6, lib, set, v, n)
   !< An operation (`run_case`'s).
   integer,          intent(in)           :: op   !< Operation.
   character(len=*), intent(in), optional :: s1, s2, s3, s4, s5, s6 !< Texts.
   integer,          intent(in), optional :: lib, set, n !< Library, set, count.
   real(real64),     intent(in), optional :: v(4) !< Values.
   integer(c_int), intent(out) :: st        !< Status.
   real(c_float),  intent(out) :: rgba(4)   !< A colour read.
   real(c_double), intent(out) :: values(2) !< A variable read.
   integer(c_int), intent(out) :: count     !< Its count.
   real(c_double)              :: w(4)      !< Values given.

   rgba = 0.0_c_float
   values = 0.0_c_double
   count = 0_c_int
   w = 0.0_c_double
   if (present(v)) w = real(v, c_double)
   if (present(n)) count = int(n, c_int)
   select case (op)
   case (1)
      st = style_set_parts(s1, s2, s3, s4, s5, s6)
   case (2)
      st = style_load(s1)
   case (3)
      rgba = real(w, c_float)
      st = style_color(int(lib, c_int), s1, int(set, c_int), rgba)
   case (4)
      values = w(1:2)
      st = style_var(int(lib, c_int), s1, int(set, c_int), values, count)
   case (5)
      rgba = real(w, c_float)
      st = style_push_color(int(lib, c_int), s1, rgba)
      rgba = 0.0_c_float
   case (6)
      values = w(1:2)
      st = style_push_var(int(lib, c_int), s1, values, count)
      values = 0.0_c_double
      count = 0_c_int
   case (7, 8)
      st = style_pop(merge(1_c_int, 0_c_int, op == 8), count)
      count = 0_c_int
   endselect
   endsubroutine apply

   subroutine compare_saves(flag, what)
   !< The style in effect saved, the file's status, length and digest checked.
   logical,          intent(inout) :: flag   !< Outcome.
   character(len=*), intent(in)    :: what   !< The operation.
   integer(c_int)                  :: sf     !< Status.
   character(len=:), allocatable   :: tf     !< The file.

   saves = saves + 1
   sf = style_save(SAVED_F)
   tf = file_text(SAVED_F)
   if (sf == FIG_OK .and. len(tf) == 0) call mismatch(flag, what//': saved file empty')
   call expect(what // ': saved', 'status ' // itoa(int(sf)) // ' bytes ' // itoa(len(tf)) // ' ' // text_digest(tf))
   endsubroutine compare_saves

   ! ---- (a) the style's fields by name -------------------------------------------------------------------------------

   subroutine check_mirror(flag)
   !< Every field and colour of the style set by name to distinct values, read back by name.
   logical, intent(inout) :: flag !< Outcome.
   type(ui_style)         :: s    !< The style.
   real(c_double)         :: d(2) !< Values given.
   real(c_double)         :: e(2) !< The engine's reading.
   real(c_float)          :: c(4) !< A colour.
   real(c_float)          :: w(2) !< Values expected.
   integer(c_int)         :: n, m, st !< Counts, status.
   integer(int32)         :: i    !< Field.

   call core_style_get(s)
   do i = 1_int32, UI_STYLE_VARS
      d = [real(i, c_double) + 0.25_c_double, real(i, c_double) + 0.5_c_double]
      if (style_var_kind(i) == UI_STYLE_BOOL) d(1) = real(mod(i, 2_int32), c_double)
      n = merge(2_c_int, 1_c_int, style_var_kind(i) == UI_STYLE_VEC2)
      st = style_var(0_c_int, trim(style_var_name(i)), 1_c_int, d, n)
   enddo
   do i = 0_int32, UI_COL_COUNT - 1_int32
      c = [real(i, c_float) / 64.0_c_float, 0.5_c_float, 0.25_c_float, 1.0_c_float]
      st = style_color(0_c_int, trim(style_color_name(i)), 1_c_int, c)
   enddo
   do i = 1_int32, UI_STYLE_VARS
      n = merge(2_c_int, 1_c_int, style_var_kind(i) == UI_STYLE_VEC2)
      w(1) = real(i, c_float) + 0.25_c_float
      w(2) = real(i, c_float) + 0.5_c_float
      if (style_var_kind(i) == UI_STYLE_BOOL) w(1) = real(mod(i, 2_int32), c_float)
      if (style_var_kind(i) == UI_STYLE_INT) w(1) = real(int(w(1)), c_float)
      e = -1.0_c_double
      m = 0_c_int
      st = style_var(0_c_int, trim(style_var_name(i)), 0_c_int, e, m)
      if (st /= FIG_OK .or. m /= n .or. real(e(1), c_float) /= w(1)) &
         call mismatch(flag, 'field '//trim(style_var_name(i)))
      if (style_var_kind(i) == UI_STYLE_VEC2 .and. real(e(2), c_float) /= w(2)) &
         call mismatch(flag, 'field '//trim(style_var_name(i))//' y')
      call expect('field ' // trim(style_var_name(i)), real(e, real64))
   enddo
   do i = 0_int32, UI_COL_COUNT - 1_int32
      c = -1.0_c_float
      st = style_color(0_c_int, trim(style_color_name(i)), 0_c_int, c)
      if (st /= FIG_OK .or. c(1) /= real(i, c_float) / 64.0_c_float .or. c(2) /= 0.5_c_float) &
         call mismatch(flag, 'colour '//trim(style_color_name(i)))
      call expect('colour ' // trim(style_color_name(i)), c)
   enddo
   call core_style_put(s)
   endsubroutine check_mirror

   ! ---- (b) set_style by parts ---------------------------------------------------------------------------------------

   subroutine check_parts(flag)
   !< Every theme x look x palette x line palette, each part given or kept, on a dark then a light system; the auto
   !< pairs and the errors.
   logical, intent(inout)        :: flag  !< Outcome.
   character(len=:), allocatable :: name, look, pal, lines !< Parts.
   integer(c_int)                :: st    !< Status.
   integer                       :: sys, i, j, p, l !< System, theme, look, palette, lines.

   do sys = 2, 1, -1
      st = style_input_system_theme(int(sys, c_int)) ! both engines' (the Fortran forwards it to the hub)
      do i = 0, hub_theme_count(THEME_KIND_THEMES)
         name = ''
         if (i > 0) name = hub_theme_name(THEME_KIND_THEMES, int(i - 1, c_int))
         do j = 0, hub_theme_count(THEME_KIND_LOOKS)
            look = ''
            if (j > 0) look = hub_theme_name(THEME_KIND_LOOKS, int(j - 1, c_int))
            do p = 0, hub_theme_count(THEME_KIND_PALETTES) + 1
               pal = ''
               if (p > 0 .and. p <= hub_theme_count(THEME_KIND_PALETTES)) &
                  pal = hub_theme_name(THEME_KIND_PALETTES, int(p - 1, c_int))
               if (p > hub_theme_count(THEME_KIND_PALETTES)) pal = 'auto'
               do l = 0, 1
                  lines = ''
                  if (l == 1) lines = 'okabe-ito'
                  call run_case(flag, 'set_style('//name//', '//look//', '//pal//', '//lines//') system '// &
                                itoa(sys), 1, name, look, pal, '', '', lines)
               enddo
            enddo
         enddo
      enddo
      call run_case(flag, 'auto pair', 1, '', '', 'auto', 'nord', 'paper', '')
      call run_case(flag, 'auto pair kept, new dark', 1, '', '', '', 'catppuccin-mocha', '', '')
      call run_case(flag, 'auto pair kept, new light', 1, '', 'fluent', '', '', 'catppuccin-latte', '')
      call run_case(flag, 'theme with auto pair', 1, 'paper', '', 'auto', 'seal', 'nord', 'okabe-ito')
   enddo
   call run_case(flag, 'no part', 1, '', '', '', '', '', '')
   call run_case(flag, 'unknown theme', 1, 'nope', '', '', '', '', '')
   call run_case(flag, 'unknown look', 1, '', 'nope', '', '', '', '')
   call run_case(flag, 'unknown palette', 1, '', '', 'nope', '', '', '')
   call run_case(flag, 'unknown lines', 1, 'dark', '', '', '', '', 'viridis')
   call run_case(flag, 'unknown auto_dark', 1, '', '', 'auto', 'nope', '', '')
   call run_case(flag, 'unknown auto_light', 1, 'seal', '', '', '', 'nope', '')
   call run_case(flag, 'trailing blank', 1, 'seal ', '', '', '', '', '')
   call sync('seal')
   endsubroutine check_parts

   ! ---- (c) theme files ------------------------------------------------------------------------------------------------

   subroutine check_files(flag)
   !< Every bundled source loaded as a theme file, files written here, each successful one saved and read back.
   logical, intent(inout)        :: flag  !< Outcome.
   character(len=16), parameter  :: DIRS(0:2) = [character(len=16) :: 'themes/', 'themes/looks/', 'themes/palettes/']
   character(len=:), allocatable :: path  !< A file.
   character(len=400), allocatable :: texts(:) !< Theme files.
   integer                       :: kind, i !< Kind, source.

   do kind = 0, 2
      do i = 0, hub_theme_count(int(kind, c_int)) - 1
         path = trim(DIRS(kind))//hub_theme_name(int(kind, c_int), int(i, c_int))//'.toml'
         if (len(file_text(path)) == 0) write(output_unit, '(A)') 'figure_test_style_engine_paths: no '//path// &
                                                                  ' here (run from the repository root)'
         call run_case(flag, 'load '//path, 2, path)
         call run_case(flag, 'load back '//path, 2, SAVED_F)
      enddo
   enddo
   texts = [character(len=400) :: &
      'font = "plex-mono"'//LF//'font_size = 17', &
      'font = "proggy"'//LF//'base = "light"', &
      'font = "no/such/font.ttf"', &
      'base = "classic"'//LF//'[figure.vars]'//LF//'TitleBarHeight = 33', &
      'look = "fluent"'//LF//'palette = "nord"'//LF//'[implot.vars]'//LF//'LineWeight = 2.5'//LF// &
      'PlotPadding = [3, 4]'//LF//'[implot.colors]'//LF//'PlotBg = "#102030"'//LF//'Line = ["#405060", 0.5]', &
      '[implot.vars]'//LF//'LineWeight = [1, 2]', &
      '[implot.vars]'//LF//'NoSuch = 1', &
      '[implot.colors]'//LF//'NoSuch = "#000000"', &
      '[imgui.vars]'//LF//'WindowRounding = [1, 2]', &
      '[imgui.vars]'//LF//'NoSuch = 1', &
      '[imgui.vars]'//LF//'AntiAliasedLines = false'//LF//'WindowMenuButtonPosition = 1'//LF// &
      'WindowPadding = [3.5, 7.25]'//LF//'Alpha = 0.97', &
      '[imgui.colors]'//LF//'NoSuch = "#000000"', &
      '[imgui.colors]'//LF//'Text = ["#ff8000", 0.75]'//LF//'WindowBg = "#123456"', &
      'palette = "nord"'//LF//'[palette]'//LF//'accent = "#ff0000"', &
      '[palette]'//LF//'accent = "#ff0000"', &
      'palette = "auto"'//LF//'auto_dark = "nope"', &
      'palette = "auto"'//LF//'auto_light = "nope"', &
      'palette = "auto"'//LF//'auto_dark = "nord"'//LF//'auto_light = "paper"', &
      'background = "#202122"'//LF//'lines = ["#ff0000", "#00ff00"]', &
      'palette = "nord"'//LF//'[palette]'//LF//'text = "#2e3440"', &
      'look = "nope"', &
      'palette = "nope"', &
      '']
   do i = 1, size(texts)
      call write_file(FILE, trim(texts(i)))
      call run_case(flag, 'load file '//itoa(i), 2, FILE)
      call run_case(flag, 'load back file '//itoa(i), 2, SAVED_F)
   enddo
   call run_case(flag, 'load a missing file', 2, 'figure_test_style_engine_paths_missing.toml')
   call run_case(flag, 'load nothing', 2, '')
   call sync('seal')
   endsubroutine check_files

   ! ---- (d) by name ----------------------------------------------------------------------------------------------------

   subroutine check_names(flag)
   !< Every variable and colour of Dear ImGui by name read and set, ImPlot's and ImPlot3D's, and the refusals.
   logical, intent(inout)        :: flag !< Outcome.
   character(len=64)             :: name !< A plot field's name.
   real(real64)                  :: v(4) !< Values.
   integer(int32)                :: kind, i !< Kind, item.
   integer                       :: n    !< Count.

   do i = 1_int32, UI_STYLE_VARS
      n = merge(2, 1, style_var_kind(i) == UI_STYLE_VEC2)
      call run_case(flag, 'get '//trim(style_var_name(i)), 4, trim(style_var_name(i)), lib=0, set=0, n=0)
      v = [1.75_real64, 3.5_real64, 0.0_real64, 0.0_real64]
      if (style_var_kind(i) == UI_STYLE_INT) v(1) = 3.0_real64
      call run_case(flag, 'set '//trim(style_var_name(i)), 4, trim(style_var_name(i)), lib=0, set=1, v=v, n=n)
      call run_case(flag, 'set '//trim(style_var_name(i))//' wrong count', 4, trim(style_var_name(i)), lib=0, set=1, &
                    v=v, n=3 - n)
   enddo
   call run_case(flag, 'set bool tiny', 4, 'AntiAliasedFill', lib=0, set=1, v=[1.0e-50_real64, 0.0_real64, 0.0_real64, &
                 0.0_real64], n=1)
   call run_case(flag, 'set int large', 4, 'HoverFlagsForTooltipNav', lib=0, set=1, v=[16777217.0_real64, 0.0_real64, &
                 0.0_real64, 0.0_real64], n=1)
   call run_case(flag, 'get int large', 4, 'HoverFlagsForTooltipNav', lib=0, set=0, n=0)
   call run_case(flag, 'unknown variable', 4, 'NoSuch', lib=0, set=0, n=0)
   call run_case(flag, 'variable trailing blank', 4, 'Alpha ', lib=0, set=0, n=0)
   call run_case(flag, 'unknown library', 4, 'Alpha', lib=3, set=0, n=0)
   call run_case(flag, 'ImPlot3D set refused', 4, 'LineWeight', lib=2, set=1, v=[1.0_real64, 0.0_real64, 0.0_real64, &
                 0.0_real64], n=1)
   call run_case(flag, 'ImPlot3D get', 4, 'PlotPadding', lib=2, set=0, n=0)
   do i = 0_int32, UI_COL_COUNT - 1_int32
      call run_case(flag, 'get '//trim(style_color_name(i)), 3, trim(style_color_name(i)), lib=0, set=0)
      call run_case(flag, 'set '//trim(style_color_name(i)), 3, trim(style_color_name(i)), lib=0, set=1, &
                    v=[0.125_real64, 0.25_real64, 0.5_real64, 0.75_real64])
   enddo
   call run_case(flag, 'colour out of range', 3, 'Text', lib=0, set=1, v=[1.5_real64, 0.0_real64, 0.0_real64, 1.0_real64])
   call run_case(flag, 'unknown colour', 3, 'NoSuch', lib=0, set=0)
   call run_case(flag, 'unknown ImPlot colour', 3, 'NoSuch', lib=1, set=0)
   call run_case(flag, 'colour unknown library', 3, 'Text', lib=2, set=0)
   call run_case(flag, 'ImPlot3D colour as stored', 3, 'AxisGrid', lib=2, set=2)
   i = 0
   do while (ps_field(0_int32, .false., i, name, v, kind))
      i = i + 1
      n = merge(2, 1, kind == 1_int32)
      call run_case(flag, 'get ImPlot '//trim(name), 4, trim(name), lib=1, set=0, n=0)
      call run_case(flag, 'set ImPlot '//trim(name), 4, trim(name), lib=1, set=1, v=[2.0_real64, 5.0_real64, &
                    0.0_real64, 0.0_real64], n=n)
      call run_case(flag, 'set ImPlot '//trim(name)//' wrong count', 4, trim(name), lib=1, set=1, v=v, n=3 - n)
   enddo
   i = 0
   do while (ps_field(0_int32, .true., i, name, v, kind))
      i = i + 1
      call run_case(flag, 'get ImPlot '//trim(name), 3, trim(name), lib=1, set=0)
      call run_case(flag, 'get ImPlot stored '//trim(name), 3, trim(name), lib=1, set=2)
      call run_case(flag, 'set ImPlot '//trim(name), 3, trim(name), lib=1, set=1, v=[0.5_real64, 0.25_real64, &
                    0.125_real64, 1.0_real64])
      call compare_saves(flag, 'after ImPlot '//trim(name))
   enddo
   call compare_saves(flag, 'after the names')
   call sync('seal')
   endsubroutine check_names

   ! ---- (e) pushes and pops ----------------------------------------------------------------------------------------------

   subroutine check_pushes(flag)
   !< Pushes of the three libraries interleaved, pops of several at once, the refusals: the whole sequence (balanced),
   !< each step checked.
   logical, intent(inout)        :: flag !< Outcome.
   integer(c_int)                :: g0   !< Generation before.
   type(snapshot)                :: pre  !< The start.
   integer                       :: k    !< Step.
   real(c_float)                 :: z4(4) !< No colour read.
   real(c_double)                :: z2(2) !< No variable read.

   z4 = 0.0_c_float
   z2 = 0.0_c_double
   call take(pre)
   g0 = pre%generation
   seq_n = 0
   call push_sequence()
   do k = 1, seq_n
      cases = cases + 1
      call record(trim(seq_labels(k)), seq_stats(k), seq_msgs(k)%s, seq_snaps(k), g0, z4, z2, 0_c_int)
   enddo
   call compare_saves(flag, 'after the pushes')
   endsubroutine check_pushes

   subroutine push_sequence()
   !< The push and pop sequence, a snapshot after each step (`st`).
   real(real64), parameter :: C1(4) = [0.1_real64, 0.2_real64, 0.3_real64, 0.4_real64] !< A colour.
   real(real64), parameter :: V2(4) = [7.0_real64, 9.0_real64, 0.0_real64, 0.0_real64]  !< Values.
   real(real64), parameter :: Z4(4) = 0.0_real64 !< Zeros.
   integer(int32)          :: i !< Field.

   call seq_step('pop with none', 7, n=1)
   call seq_step('pop vars with none', 8, n=1)
   call seq_step('push Text', 5, 'Text', lib=0, v=C1)
   call seq_step('push ImPlot PlotBg', 5, 'PlotBg', lib=1, v=C1)
   call seq_step('push ImPlot3D AxisGrid', 5, 'AxisGrid', lib=2, v=C1)
   call seq_step('push Text again', 5, 'Text', lib=0, v=[0.9_real64, 0.8_real64, 0.7_real64, 1.0_real64])
   call seq_step('push WindowPadding', 6, 'WindowPadding', lib=0, v=V2, n=2)
   call seq_step('push ImPlot MinorAlpha', 6, 'MinorAlpha', lib=1, v=V2, n=1)
   call seq_step('push ImPlot3D MarkerSize', 6, 'MarkerSize', lib=2, v=V2, n=1)
   call seq_step('push AntiAliasedLines', 6, 'AntiAliasedLines', lib=0, v=Z4, n=1)
   call seq_step('push TreeLinesFlags', 6, 'TreeLinesFlags', lib=0, v=[262144.0_real64, 0.0_real64, 0.0_real64, &
           0.0_real64], n=1)
   call seq_step('push refused count', 6, 'WindowPadding', lib=0, v=V2, n=1)
   call seq_step('push refused name', 6, 'NoSuch', lib=0, v=V2, n=1)
   call seq_step('push refused plot name', 6, 'NoSuch', lib=1, v=V2, n=1)
   call seq_step('push refused plot count', 6, 'MinorAlpha', lib=1, v=V2, n=2)
   call seq_step('push refused library', 6, 'Alpha', lib=3, v=V2, n=1)
   call seq_step('push colour refused library', 5, 'Text', lib=-1, v=C1)
   call seq_step('push colour refused name', 5, 'NoSuch', lib=0, v=C1)
   call seq_step('push colour refused plot name', 5, 'NoSuch', lib=1, v=C1)
   call seq_step('push colour out of range', 5, 'Text', lib=0, v=[0.0_real64, -0.5_real64, 0.0_real64, 1.0_real64])
   call seq_step('pop too many vars', 8, n=6)
   call seq_step('pop zero', 7, n=0)
   call seq_step('pop 2 vars', 8, n=2)
   call seq_step('pop 3 colours', 7, n=3)
   call seq_step('pop 3 vars', 8, n=3)
   call seq_step('pop last colour', 7, n=1)
   call seq_step('pop one too many', 7, n=1)
   do i = 1_int32, UI_STYLE_VARS ! every field pushed, then all popped at once
      call seq_step('push '//trim(style_var_name(i)), 6, trim(style_var_name(i)), lib=0, &
              v=[2.5_real64, 4.5_real64, 0.0_real64, 0.0_real64], n=merge(2, 1, style_var_kind(i) == UI_STYLE_VEC2))
   enddo
   do i = 0_int32, UI_COL_COUNT - 1_int32
      call seq_step('push '//trim(style_color_name(i)), 5, trim(style_color_name(i)), lib=0, &
              v=[0.5_real64, 0.5_real64, 0.25_real64, 1.0_real64])
   enddo
   call seq_step('pop every var', 8, n=int(UI_STYLE_VARS))
   call seq_step('pop every colour', 7, n=int(UI_COL_COUNT))
   endsubroutine push_sequence

   subroutine seq_step(label, op, s1, lib, v, n)
   !< One step: applied, its status, message and snapshot kept.
   character(len=*), intent(in)           :: label !< Step.
   integer,          intent(in)           :: op    !< Operation.
   character(len=*), intent(in), optional :: s1    !< Name.
   integer,          intent(in), optional :: lib, n !< Library, count.
   real(real64),     intent(in), optional :: v(4)  !< Values.
   real(c_float)                          :: rgba(4) !< Scratch.
   real(c_double)                         :: values(2) !< Scratch.
   integer(c_int)                         :: count, status !< Scratch, status.

   seq_n = seq_n + 1
   seq_labels(seq_n) = label
   call apply(status, rgba, values, count, op, s1=s1, lib=lib, v=v, n=n)
   seq_stats(seq_n) = status
   seq_msgs(seq_n)%s = ''
   if (status /= FIG_OK) seq_msgs(seq_n)%s = figure_last_error()
   call take(seq_snaps(seq_n))
   endsubroutine seq_step

   ! ---- (f) the system's theme -----------------------------------------------------------------------------------------

   subroutine check_system(flag)
   !< A change of the system's setting handled at the next frame by the loop's engine.
   logical, intent(inout) :: flag   !< Outcome.
   type(snapshot)         :: pre, pf !< Snapshots.
   integer(c_int)         :: st     !< Status.
   integer                :: step   !< Step.
   integer, parameter     :: THEMES(5) = [1, 2, 0, 1, 2] !< Settings given.
   character(len=16), parameter :: START(3) = [character(len=16) :: 'auto', 'nord', 'auto'] !< Palettes before.
   real(c_float)          :: z4(4)  !< No colour read.
   real(c_double)         :: z2(2)  !< No variable read.

   z4 = 0.0_c_float
   z2 = 0.0_c_double
   do step = 1, size(THEMES)
      call sync('seal')
      st = style_set_parts('', '', trim(START(1 + mod(step, 3))), '', '', trim(merge('okabe-ito', '         ', &
                           step == 4)))
      cases = cases + 1
      call take(pre)
      st = style_input_system_theme(int(THEMES(step), c_int))
      call frames(1)
      call take(pf)
      call record('system theme '//itoa(THEMES(step))//' step '//itoa(step), 0_c_int, '', pf, pre%generation, z4, z2, &
                  0_c_int)
      call compare_saves(flag, 'system theme step '//itoa(step))
   enddo
   st = style_input_system_theme(-1_c_int)
   if (st == FIG_OK) call mismatch(flag, 'system theme -1 accepted')
   call sync('seal')
   endsubroutine check_system

   ! ---- (g) the initial style ----------------------------------------------------------------------------------------

   subroutine check_initial(flag)
   !< The initial style of a new application, FIGURE_STYLE unset or naming a theme, a theme file, an unknown style.
   logical, intent(inout)       :: flag  !< Outcome.
   type(snapshot)               :: pf    !< Snapshot.
   character(len=40), parameter :: VALUES(5) = [character(len=40) :: '', 'paper', 'nope', &
      'themes/high-contrast.toml', 'figure_test_style_engine_paths.toml'] !< FIGURE_STYLE.
   integer(c_int)               :: st    !< Status.
   integer                      :: i     !< Value.
   character(len=:), allocatable :: tf   !< The saved file.
   real(c_float)                :: z4(4) !< No colour read.
   real(c_double)               :: z2(2) !< No variable read.

   z4 = 0.0_c_float
   z2 = 0.0_c_double
   call write_file(FILE, 'palette = "auto"'//LF//'auto_dark = "nord"'//LF//'look = "fluent"')
   do i = 1, size(VALUES)
      cases = cases + 1
      if (len_trim(VALUES(i)) == 0) then
         st = c_unsetenv('FIGURE_STYLE'//c_null_char)
      else
         st = c_setenv('FIGURE_STYLE'//c_null_char, trim(VALUES(i))//c_null_char, 1_c_int)
      endif
      call app%init_headless(320_int32, 200_int32)
      call take(pf)
      st = style_save(SAVED_F)
      tf = file_text(SAVED_F)
      call app%destroy()
      call record('initial style '//trim(VALUES(i)), 0_c_int, '', pf, 0_c_int, z4, z2, 0_c_int)
      call expect('initial style '//trim(VALUES(i))//': generation', int(pf%generation, int32))
      if (len(tf) == 0) call mismatch(flag, 'initial style '//trim(VALUES(i))//': no saved file')
      call expect('initial style '//trim(VALUES(i))//': saved', 'status ' // itoa(int(st)) // ' bytes ' // &
                  itoa(len(tf)) // ' ' // text_digest(tf))
      saves = saves + 1
   enddo
   st = c_unsetenv('FIGURE_STYLE'//c_null_char)
   endsubroutine check_initial

   ! ---- (h) numbers ----------------------------------------------------------------------------------------------------

   subroutine check_numbers(flag)
   !< save_style's numbers: values swept through a size and an alpha, saved.
   logical, intent(inout) :: flag  !< Outcome.
   real(c_double)         :: d(2)  !< Values.
   real(c_float)          :: c(4)  !< A colour.
   real(c_float)          :: x     !< A value.
   integer(c_int)         :: n, st !< Count, status.
   integer(int32)         :: i, bits_ !< Value, its bits.
   integer(int64)         :: state !< Generator.

   call sync('seal')
   state = 12345_int64
   do i = 1, 1500
      state = mod(lcg_step(state), huge(state))
      select case (mod(i, 5))
      case (0) ! a float near a decimal of few digits
         x = real(mod(abs(state), 100000_int64), c_float) / 1000.0_c_float
      case (1) ! any bit pattern of a positive normal float below 1e6, at least 3e6 times the least normal one: the
               ! values set (x / 3, the alpha x / 1e6) stay normal, since nvfortran's run-time flushes subnormal
               ! results to zero (FTZ) and the recording's run did not (gfortran)
         bits_ = int(mod(abs(state), 1233125376_int64) + 8388608_int64, int32)
         x = max(transfer(bits_, x), 3.0e6_c_float * tiny(x))
      case (2) ! small
         x = real(mod(abs(state), 1000000_int64), c_float) * 1.0e-9_c_float
      case (3) ! negative
         x = -real(mod(abs(state), 1000000_int64), c_float) / 7.0_c_float
      case default ! large
         x = real(mod(abs(state), 1000000_int64), c_float) * 1.0e5_c_float
      endselect
      d = [real(x, c_double), real(x / 3.0_c_float, c_double)]
      n = 1_c_int
      st = style_var(0_c_int, 'IndentSpacing', 1_c_int, d, n)
      n = 2_c_int
      st = style_var(0_c_int, 'ItemSpacing', 1_c_int, d, n)
      c = [0.5_c_float, 0.5_c_float, 0.5_c_float, min(abs(x) / 1.0e6_c_float, 0.999_c_float)]
      st = style_color(0_c_int, 'Border', 1_c_int, c)
      call compare_saves(flag, 'number '//itoa(int(i)))
   enddo
   call sync('seal')
   endsubroutine check_numbers
endprogram figure_test_style_engine_paths
