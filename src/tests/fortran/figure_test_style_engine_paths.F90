!< figure_test_style_engine_paths, the style engine on both paths: native/figure_native.cpp's against the Fortran path's
!< figure_style_engine, side by side on one Dear ImGui context.
program figure_test_style_engine_paths
!< figure_test_style_engine_paths, the style engine on both paths: native/figure_native.cpp's against the Fortran path's
!< figure_style_engine, side by side on one Dear ImGui context.
!<
!< szaghi/figure#15 G3, the hub map's H3 (src/paths/fortran/hub/figure_style_engine.F90). Each operation runs twice from
!< the same state: through the hub's C++ entry (`fig_set_style_parts`, `fig_load_style`, `fig_push_style_color`, ...),
!< then, the state put back, through the Fortran engine. After each, the whole of Dear ImGui's `ImGuiStyle` (every
!< field by its bits, read through figure_style_imgui's mirror, itself checked against the C++'s field table), the
!< plots' style stores (ImPlot's variables and colours as stored, ImPlot3D's), the derived state the hub's loop reads
!< (the window's background, the roles, the title bar: `fig_style_state`), the 12 roles in effect, the line colours and
!< whether their generation moved, the default font's name, the status and the message are compared; after each
!< successful operation the style is saved by both and the two files compared to the byte. The operations:
!<
!< - (a) the mirror: its size and every field of FIGURE's table and every colour against the C++'s readings;
!< - (b) every built-in theme x look x palette (and "auto") x line palette, each part given or kept, on a dark and on a
!<   light system, the auto pairs, and every error (unknown theme, look, palette, line palette, auto pair; no part);
!< - (c) every bundled theme, look and palette loaded as a theme file, then theme files written here (fonts, title
!<   bars, the plots' variables and colours, [palette] tables, every error), each saved file loaded back;
!< - (d) every Dear ImGui variable and colour by name read and set, ImPlot's and ImPlot3D's, and every refusal;
!< - (e) pushes and pops across the three libraries, one pop undoing whichever library pushed last, and the refusals;
!< - (f) a change of the system's light or dark setting handled at the next frame (the hub's loop calling each engine);
!< - (g) the initial style of a new context: "seal", FIGURE_STYLE naming a theme, a theme file, an unknown style;
!< - (h) save_style's numbers: a sweep of values written by both (C's `%.*g`/`strtof` against figure_hub_format's short_float).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_funptr, c_int, c_int32_t, c_null_char, &
                                        c_null_funptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real32, real64
use figure, only : app_object, FIG_OK
use figure_base, only : figure_last_error
use figure_c_native, only : fig_load_style, fig_palette_color, fig_pop_style, fig_push_style_color, &
                            fig_push_style_var, fig_save_style, fig_set_style_parts, fig_shutdown, fig_style_color, &
                            fig_style_lines, fig_style_var
use figure_hub_leaves, only : hub_theme_count, hub_theme_name
use figure_hub_types, only : ROLE_COUNT, ROLE_NAMES, THEME_KIND_LOOKS, THEME_KIND_PALETTES, THEME_KIND_THEMES
use figure_plot_style, only : ps_color_named, ps_field, ps_var_named
use figure_hub_c_ref, only : fig_init_headless
use figure_hub_loop_ref, only : ref_app_init_headless, ref_style_attach
use figure_style_engine, only : style_color, style_input_system_theme, style_lines, style_load, &
                                style_palette_color, style_pop, style_push_color, style_push_var, style_save, &
                                style_set_parts, style_var
use figure_style_imgui, only : imgui_style_get, imgui_style_put, imgui_style_size
use figure_ui_style, only : style_color_name, style_var_kind, style_var_name, ui_style, UI_COL_COUNT, UI_STYLE_BOOL, &
                            UI_STYLE_INT, UI_STYLE_VARS, UI_STYLE_VEC2

implicit none

interface
   subroutine fig_set_style_hooks(initial, system_changed) bind(C, name='fig_set_style_hooks')
   !< The hub's style hooks (NULL: its own engine).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: initial        !< Initial style.
   type(c_funptr), value :: system_changed !< System theme change.
   endsubroutine fig_set_style_hooks

   function fig_style_state(set, clear, roles, has_roles, title_bar) result(status) bind(C, name='fig_style_state')
   !< The hub's derived style state.
   import :: c_float, c_int
   implicit none
   integer(c_int), value         :: set       !< 1 set, 0 get.
   real(c_float),  intent(inout) :: clear(3)  !< Background.
   real(c_float),  intent(inout) :: roles(48) !< Roles.
   integer(c_int), intent(inout) :: has_roles !< A palette's.
   real(c_float),  intent(inout) :: title_bar !< Title bar.
   integer(c_int)                :: status    !< Status.
   endfunction fig_style_state

   function fig_style_font(op, name, name_len, out, cap, out_len) result(status) bind(C, name='fig_style_font')
   !< The hub's font registry for a theme.
   import :: c_char, c_int
   implicit none
   integer(c_int),         value       :: op       !< Operation.
   character(kind=c_char), intent(in)  :: name(*)  !< Name.
   integer(c_int),         value       :: name_len !< Its length.
   character(kind=c_char), intent(out) :: out(*)   !< Text.
   integer(c_int),         value       :: cap      !< Room.
   integer(c_int),         intent(out) :: out_len  !< Length.
   integer(c_int)                      :: status   !< Status.
   endfunction fig_style_font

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
   !< What a style shows, engine by engine where the reading goes through an engine.
   integer(int32), allocatable   :: style(:)        !< `ImGuiStyle` as a `ui_style`'s words.
   real(real64)                  :: pvars(2, 64) = 0.0_real64 !< ImPlot's variables.
   real(real64)                  :: pcols(4, 64) = 0.0_real64 !< ImPlot's colours as stored.
   integer(int32)                :: npv = 0, npc = 0 !< How many.
   real(c_float)                 :: p3(4, 32) = 0.0_c_float   !< ImPlot3D's colours as stored and variables.
   real(c_float)                 :: clear(3) = 0.0_c_float    !< The hub's window background.
   real(c_float)                 :: roles(48) = 0.0_c_float   !< The hub's roles.
   integer(c_int)                :: has_roles = 0_c_int       !< A palette's.
   real(c_float)                 :: title_bar = 0.0_c_float   !< The hub's title bar.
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
character(len=*), parameter :: SAVED_C = 'figure_test_style_engine_paths_c.toml' !< The C++'s saved style.
character(len=*), parameter :: SAVED_F = 'figure_test_style_engine_paths_f.toml' !< The Fortran's.
character(len=*), parameter :: FILE = 'figure_test_style_engine_paths.toml'      !< A theme file written here.
integer, parameter          :: SECTIONS = 8   !< Sections.
character(len=16), parameter :: SECTION_NAMES(SECTIONS) = [character(len=16) :: 'mirror', 'set_style parts', &
   'theme files', 'by name', 'push and pop', 'system theme', 'initial style', 'numbers'] !< Their names.
logical                     :: ok(SECTIONS)   !< Per section.
type(app_object)            :: app            !< Application (headless).
integer                     :: reported = 0   !< Mismatches printed.
integer(int64)              :: cases = 0      !< Operations compared.
integer(int64)              :: saves = 0      !< Saved files compared.
integer                     :: k              !< Section.
type(snapshot)              :: seq_snaps(400) !< A sequence's snapshots.
integer(c_int)              :: seq_stats(400) !< Its statuses.
type(msg_t)                 :: seq_msgs(400)  !< Its messages.
character(len=64)           :: seq_labels(400) !< Its steps.
integer                     :: seq_n = 0      !< Steps taken.

ok = .true.
! the hub's C++ loop: (f) needs the loop that hands a system theme change to either engine through the hub's hooks
if (ref_app_init_headless(640_c_int, 480_c_int) /= FIG_OK) error stop 'figure_test_style_engine_paths: no init'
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
call delete(SAVED_C)
call delete(SAVED_F)
call delete(FILE)
do k = 1, SECTIONS
   write(output_unit, '(A,A,L2)') 'figure_test_style_engine_paths: ', SECTION_NAMES(k), ok(k)
enddo
write(output_unit, '(A,I0,A,I0,A)') 'figure_test_style_engine_paths: ', cases, ' operations and ', saves, &
   ' saved files compared'
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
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
   !< A difference: the flag cleared, the first ones printed.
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

   ! ---- snapshots ----------------------------------------------------------------------------------------------------

   subroutine take(sn, engine)
   !< What the style shows now; the roles, lines and font read through `engine` (1 the C++, 2 the Fortran).
   type(snapshot), intent(inout) :: sn     !< Snapshot.
   integer,        intent(in)    :: engine !< Engine.
   type(ui_style)                :: s      !< The style.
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

   call imgui_style_get(s)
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
      st = fig_style_color(2_c_int, trim(COLS3(i)), len_trim(COLS3(i), c_int), 2_c_int, c)
      sn%p3(:, i) = c
   enddo
   do i = 1, size(VARS3)
      d = 0.0_c_double
      n = 0_c_int
      st = fig_style_var(2_c_int, trim(VARS3(i)), len_trim(VARS3(i), c_int), 0_c_int, d, n)
      sn%p3(1:2, 14 + i) = real(d, c_float)
   enddo
   st = fig_style_state(0_c_int, sn%clear, sn%roles, sn%has_roles, sn%title_bar)
   do i = 0, ROLE_COUNT - 1
      c = 0.0_c_float
      if (engine == 1) then
         st = fig_palette_color(trim(ROLE_NAMES(i)), len_trim(ROLE_NAMES(i), c_int), c)
      else
         st = style_palette_color(trim(ROLE_NAMES(i)), c)
      endif
      sn%proles(:, i) = c
   enddo
   sn%lines = 0_c_int
   if (engine == 1) then
      st = fig_style_lines(sn%lines, 64_c_int, sn%n_lines, sn%generation)
   else
      st = style_lines(sn%lines, 64_c_int, sn%n_lines, sn%generation)
   endif
   font = ''
   st = fig_style_font(2_c_int, ' ', 0_c_int, font, len(font, c_int), n)
   sn%font = font(1:min(int(n), len(font)))
   endsubroutine take

   subroutine restore(sn)
   !< The state of a snapshot put back: Dear ImGui's style, ImPlot's store, the hub's derived state.
   type(snapshot), intent(in) :: sn    !< Snapshot.
   type(ui_style)             :: s     !< The style.
   character(len=64)          :: name  !< A field's name.
   real(real64)               :: v(4)  !< Values.
   real(real32)               :: c(4)  !< A colour.
   integer(int32)             :: kind, i, n, st !< Kind, item, count, status.
   real(c_float)              :: clear(3), roles(48), tb !< Derived state.
   integer(c_int)             :: hr, cs !< Has roles, status.

   s = transfer(sn%style, s)
   call imgui_style_put(s)
   i = 0
   do while (ps_field(0_int32, .false., i, name, v, kind))
      i = i + 1
      v(1:2) = sn%pvars(:, i)
      n = merge(2_int32, 1_int32, kind == 1_int32)
      call ps_var_named(trim(name), 1_int32, v(1:2), n, st)
   enddo
   i = 0
   do while (ps_field(0_int32, .true., i, name, v, kind))
      i = i + 1
      c = real(sn%pcols(:, i), real32)
      call ps_color_named(trim(name), 1_int32, c, st)
   enddo
   clear = sn%clear
   roles = sn%roles
   hr = sn%has_roles
   tb = sn%title_bar
   cs = fig_style_state(1_c_int, clear, roles, hr, tb)
   endsubroutine restore

   subroutine compare(flag, what, a, b, gen_a, gen_b)
   !< Two snapshots compared, bit for bit; the line colours' generation moved alike.
   logical,          intent(inout) :: flag         !< Outcome.
   character(len=*), intent(in)    :: what         !< The operation.
   type(snapshot),   intent(in)    :: a, b         !< C++'s, Fortran's.
   integer(c_int),   intent(in)    :: gen_a, gen_b !< Their generations before.
   integer                         :: i            !< Word.

   if (size(a%style) /= size(b%style)) then
      call mismatch(flag, what//': style size')
      return
   endif
   do i = 1, size(a%style)
      if (a%style(i) /= b%style(i)) then
         call mismatch(flag, what//': ImGuiStyle word '//itoa(i - 1))
         exit
      endif
   enddo
   if (a%npv /= b%npv .or. any(transfer(a%pvars, 0_int64, size(a%pvars)) /= transfer(b%pvars, 0_int64, size(b%pvars)))) &
      call mismatch(flag, what//': ImPlot variables')
   if (a%npc /= b%npc .or. any(transfer(a%pcols, 0_int64, size(a%pcols)) /= transfer(b%pcols, 0_int64, size(b%pcols)))) &
      call mismatch(flag, what//': ImPlot colours')
   if (any(transfer(a%p3, 0_int32, size(a%p3)) /= transfer(b%p3, 0_int32, size(b%p3)))) &
      call mismatch(flag, what//': ImPlot3D style')
   if (any(transfer(a%clear, 0_int32, 3) /= transfer(b%clear, 0_int32, 3))) call mismatch(flag, what//': clear')
   if (any(transfer(a%roles, 0_int32, 48) /= transfer(b%roles, 0_int32, 48)) .or. a%has_roles /= b%has_roles) &
      call mismatch(flag, what//': the hub''s roles')
   if (transfer(a%title_bar, 0_int32) /= transfer(b%title_bar, 0_int32)) call mismatch(flag, what//': title bar')
   if (any(transfer(a%proles, 0_int32, size(a%proles)) /= transfer(b%proles, 0_int32, size(b%proles)))) &
      call mismatch(flag, what//': roles in effect')
   if (a%n_lines /= b%n_lines .or. any(a%lines /= b%lines)) call mismatch(flag, what//': lines')
   if ((a%generation /= gen_a) .neqv. (b%generation /= gen_b)) call mismatch(flag, what//': lines generation')
   if (a%font /= b%font .or. len(a%font) /= len(b%font)) call mismatch(flag, what//': font '//a%font//' '//b%font)
   endsubroutine compare

   subroutine sync(name)
   !< Both engines' state made the same: the style `name` set by each.
   character(len=*), intent(in) :: name !< Theme.
   integer(c_int)               :: st   !< Status.

   st = fig_set_style_parts(name, len(name, c_int), '', 0, '', 0, '', 0, '', 0, '', 0)
   st = style_set_parts(name, '', '', '', '', '')
   endsubroutine sync

   subroutine run_case(flag, what, op, s1, s2, s3, s4, s5, s6, lib, set, v, n)
   !< One operation through the C++ then, from the same state, through the Fortran; compared, and saved by both.
   logical,          intent(inout)        :: flag   !< Outcome.
   character(len=*), intent(in)           :: what   !< Its description.
   integer,          intent(in)           :: op     !< 1 set_style parts, 2 load, 3 style colour, 4 style variable,
                                                    !< 5 push colour, 6 push variable, 7 pop colours, 8 pop variables.
   character(len=*), intent(in), optional :: s1, s2, s3, s4, s5, s6 !< Texts.
   integer,          intent(in), optional :: lib, set, n !< Library, set, count.
   real(real64),     intent(in), optional :: v(4)   !< Values.
   type(snapshot)                         :: pre, pc, pf !< Before, after the C++, after the Fortran.
   integer(c_int)                         :: sc, sf !< Statuses.
   character(len=:), allocatable          :: mc, mf !< Messages.
   real(c_float)                          :: rc(4), rf(4) !< Colours read.
   real(c_double)                         :: dc(2), df(2) !< Variables read.
   integer(c_int)                         :: nc, nf !< Counts read.

   cases = cases + 1
   call take(pre, 1)
   call apply(1, sc, rc, dc, nc, op, s1, s2, s3, s4, s5, s6, lib, set, v, n)
   mc = ''
   if (sc /= FIG_OK) mc = figure_last_error()
   call take(pc, 1)
   call restore(pre)
   call apply(2, sf, rf, df, nf, op, s1, s2, s3, s4, s5, s6, lib, set, v, n)
   mf = ''
   if (sf /= FIG_OK) mf = figure_last_error()
   call take(pf, 2)
   if (sc /= sf) call mismatch(flag, what//': status '//itoa(int(sc))//' and '//itoa(int(sf)))
   if (mc /= mf .or. len(mc) /= len(mf)) call mismatch(flag, what//': messages'//LF//'  C++: '//mc//LF//'  F:   '//mf)
   if (any(transfer(rc, 0_int32, 4) /= transfer(rf, 0_int32, 4))) call mismatch(flag, what//': colour read')
   if (any(transfer(dc, 0_int64, 2) /= transfer(df, 0_int64, 2)) .or. nc /= nf) &
      call mismatch(flag, what//': variable read')
   call compare(flag, what, pc, pf, pre%generation, pre%generation)
   if (sc == FIG_OK .and. sf == FIG_OK .and. op <= 2) call compare_saves(flag, what)
   endsubroutine run_case

   subroutine apply(engine, st, rgba, values, count, op, s1, s2, s3, s4, s5, s6, lib, set, v, n)
   !< An operation through an engine (`run_case`'s).
   integer,        intent(in)  :: engine    !< 1 C++, 2 Fortran.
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
      if (engine == 1) then
         st = fig_set_style_parts(s1, len(s1, c_int), s2, len(s2, c_int), s3, len(s3, c_int), s4, len(s4, c_int), &
                                  s5, len(s5, c_int), s6, len(s6, c_int))
      else
         st = style_set_parts(s1, s2, s3, s4, s5, s6)
      endif
   case (2)
      if (engine == 1) then
         st = fig_load_style(s1, len(s1, c_int))
      else
         st = style_load(s1)
      endif
   case (3)
      rgba = real(w, c_float)
      if (engine == 1) then
         st = fig_style_color(int(lib, c_int), s1, len(s1, c_int), int(set, c_int), rgba)
      else
         st = style_color(int(lib, c_int), s1, int(set, c_int), rgba)
      endif
   case (4)
      values = w(1:2)
      if (engine == 1) then
         st = fig_style_var(int(lib, c_int), s1, len(s1, c_int), int(set, c_int), values, count)
      else
         st = style_var(int(lib, c_int), s1, int(set, c_int), values, count)
      endif
   case (5)
      rgba = real(w, c_float)
      if (engine == 1) then
         st = fig_push_style_color(int(lib, c_int), s1, len(s1, c_int), rgba)
      else
         st = style_push_color(int(lib, c_int), s1, rgba)
      endif
      rgba = 0.0_c_float
   case (6)
      values = w(1:2)
      if (engine == 1) then
         st = fig_push_style_var(int(lib, c_int), s1, len(s1, c_int), values, count)
      else
         st = style_push_var(int(lib, c_int), s1, values, count)
      endif
      values = 0.0_c_double
      count = 0_c_int
   case (7, 8)
      if (engine == 1) then
         st = fig_pop_style(merge(1_c_int, 0_c_int, op == 8), count)
      else
         st = style_pop(merge(1_c_int, 0_c_int, op == 8), count)
      endif
      count = 0_c_int
   endselect
   endsubroutine apply

   subroutine compare_saves(flag, what)
   !< The style in effect saved by both engines, the files compared to the byte.
   logical,          intent(inout) :: flag   !< Outcome.
   character(len=*), intent(in)    :: what   !< The operation.
   integer(c_int)                  :: sc, sf !< Statuses.
   character(len=:), allocatable   :: tc, tf !< The files.

   saves = saves + 1
   sc = fig_save_style(SAVED_C, len(SAVED_C, c_int))
   sf = style_save(SAVED_F)
   if (sc /= sf) call mismatch(flag, what//': save status')
   tc = file_text(SAVED_C)
   tf = file_text(SAVED_F)
   if (tc /= tf .or. len(tc) /= len(tf)) call mismatch(flag, what//': saved files differ'//LF//tc//LF//'----'//LF//tf)
   endsubroutine compare_saves

   ! ---- (a) the mirror -------------------------------------------------------------------------------------------------

   subroutine check_mirror(flag)
   !< The mirror's size (sizeof(ImGuiStyle), figure_test_ui_style's) and every field and colour against the C++.
   logical, intent(inout) :: flag !< Outcome.
   type(ui_style)         :: s    !< The style.
   real(c_double)         :: d(2) !< C++'s values.
   real(c_double)         :: e(2) !< The engine's.
   real(c_float)          :: c(4) !< C++'s colour.
   real(c_float)          :: w(2) !< Fortran's.
   integer(c_int)         :: n, m, st !< Counts, status.
   integer(int32)         :: i    !< Field.

   if (imgui_style_size() /= 1380_c_size_t) call mismatch(flag, 'mirror size '//itoa(int(imgui_style_size())))
   ! distinct values in every field, through the mirror, read back by the C++'s offsetof table
   call imgui_style_get(s)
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
      d = -1.0_c_double
      n = 0_c_int
      st = fig_style_var(0_c_int, trim(style_var_name(i)), len_trim(style_var_name(i), c_int), 0_c_int, d, n)
      w(1) = real(i, c_float) + 0.25_c_float
      w(2) = real(i, c_float) + 0.5_c_float
      if (style_var_kind(i) == UI_STYLE_BOOL) w(1) = real(mod(i, 2_int32), c_float)
      if (style_var_kind(i) == UI_STYLE_INT) w(1) = real(int(w(1)), c_float)
      if (st /= FIG_OK .or. real(d(1), c_float) /= w(1)) call mismatch(flag, 'mirror field '//trim(style_var_name(i)))
      if (style_var_kind(i) == UI_STYLE_VEC2 .and. real(d(2), c_float) /= w(2)) &
         call mismatch(flag, 'mirror field '//trim(style_var_name(i))//' y')
      e = -1.0_c_double ! the engine's read of the same field (one field copied from the live style), to the bit
      m = 0_c_int
      st = style_var(0_c_int, trim(style_var_name(i)), 0_c_int, e, m)
      if (st /= FIG_OK .or. m /= n .or. any(transfer(e, 0_int64, 2) /= transfer(d, 0_int64, 2))) &
         call mismatch(flag, 'engine read field '//trim(style_var_name(i)))
   enddo
   do i = 0_int32, UI_COL_COUNT - 1_int32
      c = -1.0_c_float
      st = fig_style_color(0_c_int, trim(style_color_name(i)), len_trim(style_color_name(i), c_int), 0_c_int, c)
      if (c(1) /= real(i, c_float) / 64.0_c_float .or. c(2) /= 0.5_c_float) &
         call mismatch(flag, 'mirror colour '//trim(style_color_name(i)))
   enddo
   call imgui_style_put(s)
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
         call run_case(flag, 'load back '//path, 2, SAVED_C)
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
      call run_case(flag, 'load back file '//itoa(i), 2, SAVED_C)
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
   !< Pushes of the three libraries interleaved, pops of several at once, the refusals: the whole sequence (balanced)
   !< run by the C++, then from the same state by the Fortran, compared step by step (the stores' own push stacks
   !< cannot be put back between two engines' steps).
   logical, intent(inout)        :: flag !< Outcome.
   type(snapshot), allocatable   :: sc(:) !< The C++'s snapshots.
   integer(c_int), allocatable   :: tc(:) !< Its statuses.
   type(msg_t), allocatable      :: mc(:) !< Its messages.
   integer(c_int)                :: g0    !< Generation before.
   type(snapshot)                :: pre   !< The start.
   integer                       :: k     !< Step.

   call take(pre, 1)
   g0 = pre%generation
   seq_n = 0
   call push_sequence(1)
   sc = seq_snaps(1:seq_n)
   tc = seq_stats(1:seq_n)
   mc = seq_msgs(1:seq_n)
   seq_n = 0
   call push_sequence(2)
   do k = 1, seq_n
      cases = cases + 1
      if (tc(k) /= seq_stats(k)) call mismatch(flag, trim(seq_labels(k))//': status '//itoa(int(tc(k)))//' and '// &
                                               itoa(int(seq_stats(k))))
      if (mc(k)%s /= seq_msgs(k)%s .or. len(mc(k)%s) /= len(seq_msgs(k)%s)) &
         call mismatch(flag, trim(seq_labels(k))//': messages'//LF//'  C++: '//mc(k)%s//LF//'  F:   '//seq_msgs(k)%s)
      call compare(flag, trim(seq_labels(k)), sc(k), seq_snaps(k), g0, g0)
   enddo
   call compare_saves(flag, 'after the pushes')
   endsubroutine check_pushes

   subroutine push_sequence(engine)
   !< The push and pop sequence through one engine, a snapshot after each step (`st`).
   integer, intent(in)     :: engine !< 1 C++, 2 Fortran.
   real(real64), parameter :: C1(4) = [0.1_real64, 0.2_real64, 0.3_real64, 0.4_real64] !< A colour.
   real(real64), parameter :: V2(4) = [7.0_real64, 9.0_real64, 0.0_real64, 0.0_real64]  !< Values.
   real(real64), parameter :: Z4(4) = 0.0_real64 !< Zeros.
   integer(int32)          :: i !< Field.

   call seq_step(engine, 'pop with none', 7, n=1)
   call seq_step(engine, 'pop vars with none', 8, n=1)
   call seq_step(engine, 'push Text', 5, 'Text', lib=0, v=C1)
   call seq_step(engine, 'push ImPlot PlotBg', 5, 'PlotBg', lib=1, v=C1)
   call seq_step(engine, 'push ImPlot3D AxisGrid', 5, 'AxisGrid', lib=2, v=C1)
   call seq_step(engine, 'push Text again', 5, 'Text', lib=0, v=[0.9_real64, 0.8_real64, 0.7_real64, 1.0_real64])
   call seq_step(engine, 'push WindowPadding', 6, 'WindowPadding', lib=0, v=V2, n=2)
   call seq_step(engine, 'push ImPlot MinorAlpha', 6, 'MinorAlpha', lib=1, v=V2, n=1)
   call seq_step(engine, 'push ImPlot3D MarkerSize', 6, 'MarkerSize', lib=2, v=V2, n=1)
   call seq_step(engine, 'push AntiAliasedLines', 6, 'AntiAliasedLines', lib=0, v=Z4, n=1)
   call seq_step(engine, 'push TreeLinesFlags', 6, 'TreeLinesFlags', lib=0, v=[262144.0_real64, 0.0_real64, 0.0_real64, &
           0.0_real64], n=1)
   call seq_step(engine, 'push refused count', 6, 'WindowPadding', lib=0, v=V2, n=1)
   call seq_step(engine, 'push refused name', 6, 'NoSuch', lib=0, v=V2, n=1)
   call seq_step(engine, 'push refused plot name', 6, 'NoSuch', lib=1, v=V2, n=1)
   call seq_step(engine, 'push refused plot count', 6, 'MinorAlpha', lib=1, v=V2, n=2)
   call seq_step(engine, 'push refused library', 6, 'Alpha', lib=3, v=V2, n=1)
   call seq_step(engine, 'push colour refused library', 5, 'Text', lib=-1, v=C1)
   call seq_step(engine, 'push colour refused name', 5, 'NoSuch', lib=0, v=C1)
   call seq_step(engine, 'push colour refused plot name', 5, 'NoSuch', lib=1, v=C1)
   call seq_step(engine, 'push colour out of range', 5, 'Text', lib=0, v=[0.0_real64, -0.5_real64, 0.0_real64, 1.0_real64])
   call seq_step(engine, 'pop too many vars', 8, n=6)
   call seq_step(engine, 'pop zero', 7, n=0)
   call seq_step(engine, 'pop 2 vars', 8, n=2)
   call seq_step(engine, 'pop 3 colours', 7, n=3)
   call seq_step(engine, 'pop 3 vars', 8, n=3)
   call seq_step(engine, 'pop last colour', 7, n=1)
   call seq_step(engine, 'pop one too many', 7, n=1)
   do i = 1_int32, UI_STYLE_VARS ! every field pushed, then all popped at once
      call seq_step(engine, 'push '//trim(style_var_name(i)), 6, trim(style_var_name(i)), lib=0, &
              v=[2.5_real64, 4.5_real64, 0.0_real64, 0.0_real64], n=merge(2, 1, style_var_kind(i) == UI_STYLE_VEC2))
   enddo
   do i = 0_int32, UI_COL_COUNT - 1_int32
      call seq_step(engine, 'push '//trim(style_color_name(i)), 5, trim(style_color_name(i)), lib=0, &
              v=[0.5_real64, 0.5_real64, 0.25_real64, 1.0_real64])
   enddo
   call seq_step(engine, 'pop every var', 8, n=int(UI_STYLE_VARS))
   call seq_step(engine, 'pop every colour', 7, n=int(UI_COL_COUNT))
   endsubroutine push_sequence

   subroutine seq_step(eng, label, op, s1, lib, v, n)
   !< One step: applied, its status, message and snapshot kept.
   integer,          intent(in)           :: eng   !< Engine.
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
   call apply(eng, status, rgba, values, count, op, s1=s1, lib=lib, v=v, n=n)
   seq_stats(seq_n) = status
   seq_msgs(seq_n)%s = ''
   if (status /= FIG_OK) seq_msgs(seq_n)%s = figure_last_error()
   call take(seq_snaps(seq_n), eng)
   endsubroutine seq_step

   ! ---- (f) the system's theme -----------------------------------------------------------------------------------------

   subroutine check_system(flag)
   !< A change of the system's setting handled at the next frame, by the hub's C++ (hooks NULL) then by the Fortran.
   logical, intent(inout) :: flag   !< Outcome.
   type(snapshot)         :: pre, pc, pf !< Snapshots.
   integer(c_int)         :: st     !< Status.
   integer                :: step   !< Step.
   integer, parameter     :: THEMES(5) = [1, 2, 0, 1, 2] !< Settings given.
   character(len=16), parameter :: START(3) = [character(len=16) :: 'auto', 'nord', 'auto'] !< Palettes before.

   do step = 1, size(THEMES)
      call sync('seal')
      st = fig_set_style_parts('', 0, '', 0, trim(START(1 + mod(step, 3))), len_trim(START(1 + mod(step, 3)), c_int), &
                               '', 0, '', 0, merge('okabe-ito', '         ', step == 4), merge(9, 0, step == 4))
      st = style_set_parts('', '', trim(START(1 + mod(step, 3))), '', '', trim(merge('okabe-ito', '         ', &
                           step == 4)))
      cases = cases + 1
      call take(pre, 1)
      call fig_set_style_hooks(c_null_funptr, c_null_funptr) ! the hub's own engine handles it
      st = style_input_system_theme(int(THEMES(step), c_int))
      call frames(1)
      call take(pc, 1)
      call restore(pre)
      call ref_style_attach() ! the Fortran engine handles it
      st = style_input_system_theme(int(THEMES(step), c_int))
      call frames(1)
      call take(pf, 2)
      call compare(flag, 'system theme '//itoa(THEMES(step))//' step '//itoa(step), pc, pf, pre%generation, &
                   pre%generation)
      call compare_saves(flag, 'system theme step '//itoa(step))
   enddo
   st = style_input_system_theme(-1_c_int)
   if (st == FIG_OK) call mismatch(flag, 'system theme -1 accepted')
   call sync('seal')
   endsubroutine check_system

   ! ---- (g) the initial style ----------------------------------------------------------------------------------------

   subroutine check_initial(flag)
   !< The initial style of a new context by the hub's C++ and by the Fortran engine, FIGURE_STYLE unset or naming a
   !< theme, a theme file, an unknown style (the app's contexts made directly, the plot hooks of the app above kept).
   logical, intent(inout)       :: flag  !< Outcome.
   type(snapshot)               :: pc, pf !< Snapshots.
   character(len=40), parameter :: VALUES(5) = [character(len=40) :: '', 'paper', 'nope', &
      'themes/high-contrast.toml', 'figure_test_style_engine_paths.toml'] !< FIGURE_STYLE.
   integer(c_int)               :: st, gc, gf !< Status, generations.
   integer                      :: i     !< Value.
   character(len=:), allocatable :: tc   !< The C++'s saved file.

   call write_file(FILE, 'palette = "auto"'//LF//'auto_dark = "nord"'//LF//'look = "fluent"')
   do i = 1, size(VALUES)
      cases = cases + 1
      if (len_trim(VALUES(i)) == 0) then
         st = c_unsetenv('FIGURE_STYLE'//c_null_char)
      else
         st = c_setenv('FIGURE_STYLE'//c_null_char, trim(VALUES(i))//c_null_char, 1_c_int)
      endif
      call fig_set_style_hooks(c_null_funptr, c_null_funptr)
      st = fig_init_headless(320_c_int, 200_c_int)
      call take(pc, 1)
      gc = pc%generation
      st = fig_save_style(SAVED_C, len(SAVED_C, c_int))
      tc = file_text(SAVED_C)
      call fig_shutdown()
      call ref_style_attach()
      st = fig_init_headless(320_c_int, 200_c_int)
      call take(pf, 2)
      gf = pf%generation
      st = style_save(SAVED_F)
      call fig_shutdown()
      call compare(flag, 'initial style '//trim(VALUES(i)), pc, pf, 0_c_int, 0_c_int)
      if (gc /= gf) call mismatch(flag, 'initial style '//trim(VALUES(i))//': generation')
      if (tc /= file_text(SAVED_F) .or. len(tc) == 0) call mismatch(flag, 'initial style '//trim(VALUES(i))// &
                                                                    ': saved files differ')
      saves = saves + 1
   enddo
   st = c_unsetenv('FIGURE_STYLE'//c_null_char)
   endsubroutine check_initial

   ! ---- (h) numbers ----------------------------------------------------------------------------------------------------

   subroutine check_numbers(flag)
   !< save_style's numbers: values swept through a size and an alpha, written by both engines.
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
      state = mod(state * 6364136223846793005_int64 + 1442695040888963407_int64, huge(state))
      select case (mod(i, 5))
      case (0) ! a float near a decimal of few digits
         x = real(mod(abs(state), 100000_int64), c_float) / 1000.0_c_float
      case (1) ! any bit pattern of a positive normal float below 1e6
         bits_ = int(mod(abs(state), 1233125376_int64) + 8388608_int64, int32)
         x = transfer(bits_, x)
      case (2) ! small
         x = real(mod(abs(state), 1000000_int64), c_float) * 1.0e-9_c_float
      case (3) ! negative
         x = -real(mod(abs(state), 1000000_int64), c_float) / 7.0_c_float
      case default ! large
         x = real(mod(abs(state), 1000000_int64), c_float) * 1.0e5_c_float
      endselect
      d = [real(x, c_double), real(x / 3.0_c_float, c_double)]
      n = 1_c_int
      st = fig_style_var(0_c_int, 'IndentSpacing', 13_c_int, 1_c_int, d, n)
      n = 2_c_int
      st = fig_style_var(0_c_int, 'ItemSpacing', 11_c_int, 1_c_int, d, n)
      c = [0.5_c_float, 0.5_c_float, 0.5_c_float, min(abs(x) / 1.0e6_c_float, 0.999_c_float)]
      st = fig_style_color(0_c_int, 'Border', 6_c_int, 1_c_int, c)
      call compare_saves(flag, 'number '//itoa(int(i)))
   enddo
   call sync('seal')
   endsubroutine check_numbers
endprogram figure_test_style_engine_paths
