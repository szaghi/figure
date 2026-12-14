!< figure_test_ui_settings, the windows' settings in FIGURE's own INI through FiNeR (figure_ui_settings), recorded.
program figure_test_ui_settings
!< figure_test_ui_settings, the windows' settings in FIGURE's own INI through FiNeR (figure_ui_settings), recorded.
!<
!< szaghi/figure#15 P18 (K8), P27 (K12): implementation B's window settings, checked against the values recorded from B
!< where it equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs). A headless application gives the fonts (a
!< measuring context, `mctx`, set up as Dear ImGui's was by figure_test_b_ui: B's contexts measure text with it, as
!< they measured with Dear ImGui's `CalcTextSize`), the time and the frame count. Before each frame scripted mouse
!< events are queued to B's context; `ui_new_frame` runs with the headless time step and the windows are begun: Alpha
!< (moved by its title bar, a child window resizable in Y inside), Beta (resized by its grip), Gamma (collapsed by its
!< collapse button), `Delta###stable` (moved; its settings named by the part after `###`), `Semi;colon 50%` (a name
!< FIGURE's INI escapes), Volatile (NoSavedSettings, moved). Checked: each window's Begin result, position, size and
!< collapsed state at each Begin, to the bit (`f<frame> <name>: window`); `io.IniSavingRate` set to `RATE` and B's
!< `want_save_ini` after each NewFrame (`f<frame> want save ini`); at the start the time, the frame count, the font size
!< and the window titles' text size.
!<
!< At frame `F_CHECK`: the ini text of each saved window (`ui_settings_save`, Dear ImGui's in-memory form; `ini
!< section: <name>`); the settings are saved through FiNeR as FIGURE's INI to a file in the system's temporary
!< directory (never in the repository) and to a string, the file's bytes equal to the string; a fresh context loaded
!< from the file, and another from the string, then running a frame with the same windows, gives every saved window
!< the position, the full size and the collapsed state of the session to the bit (Volatile, not saved, where it
!< starts). At frame `F_HOOK` a settings file is set (`ui_settings_set_file`) and Alpha is moved again: the frame saves
!< the file when the timer runs out (B's flag kept down; the frame recorded, `hook: saved at frame`, Dear ImGui's
!< `WantSaveIniSettings` rose there), and a fresh context loaded from it matches the session.
!<
!< Without an oracle: entries of arbitrary `real(c_float)` values (fractions, negative zero, the smallest normal and
!< subnormal, the largest) read back to the bit through a string, the second save equal to the first (a processor that
!< writes -0.0 without its sign, ifx without `-assume minus0`, reads it back as +0.0: accepted there and counted;
!< likewise a subnormal read back as zero where the processor flushes subnormals to zero, nvfortran's default; a value
!< truncated as `ImTrunc`, `(float)(int)`, as the windows' positions are, is never -0.0 nor subnormal); the sections
!< and keys FIGURE does not read (an unnamed section, a key of `[figure]`, a key of a window section, another section)
!< are kept and saved back, the text a fixed point of load and save; Dear ImGui's ini text, a text of another format
!< version and a missing file are refused with the context unchanged.
!<
!< Last (G3, H7), `ClearIniSettings`: an entry of a window that does not exist (`Ghost`) loaded (`ui_settings_load`) is
!< in the save; cleared (`ui_settings_clear`), the next save has no `Ghost`, the live windows' sections (made anew from
!< the windows) are checked again (`ini section: <name>`, their second check), and B's entries are only the live saved
!< windows'.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : compiler_options, compiler_version, int32, int64, output_unit
use, intrinsic :: ieee_exceptions, only : ieee_all, ieee_get_status, ieee_overflow, ieee_set_flag, &
                                          ieee_set_halting_mode, ieee_set_status, ieee_status_type, ieee_support_halting
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoSavedSettings, ImGuiChildFlags_Borders, &
                                ImGuiChildFlags_ResizeY, ImGuiCond_FirstUseEver
use figure_ui_context
use figure_ui_hash, only : ui_hash_str
use figure_ui_settings
use figure_core_state, only : cs_ctx
use figure_test_b_ui, only : B_DT, b_ui_setup
use figure_test_expect, only : expect, expect_done
use figure_ui_style, only : style_default_theme
use figure_ui_window
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos

implicit none

integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 480_int32      !< Display height [pixels].
character(len=*), parameter :: GLYPHS = 'Alpha Beta Gamma Delta###stable Semi;colon 50% Volatile kid' !< The titles' characters.
integer(int32), parameter :: NF = 80_int32       !< Frames.
integer(int32), parameter :: F_CHECK = 40_int32  !< The frame of the saves and the fresh contexts.
integer(int32), parameter :: F_HOOK = 42_int32   !< The frame the settings file is set.
real(c_float),  parameter :: RATE = 0.25_c_float !< io.IniSavingRate of the test [s].
integer(int32), parameter :: NW = 6_int32        !< Windows.
character(len=*), parameter :: NAMES(NW) = [character(len=16) :: 'Alpha', 'Beta', 'Gamma', 'Delta###stable', & !< Windows.
                                            'Semi;colon 50%', 'Volatile']
real(c_float), parameter :: POS0(2, NW) = reshape([30.0_c_float, 30.0_c_float, 300.0_c_float, 40.0_c_float, & !< First pos.
                                                   40.0_c_float, 250.0_c_float, 330.0_c_float, 260.0_c_float, &
                                                   30.0_c_float, 400.0_c_float, 560.0_c_float, 420.0_c_float], [2, NW])
real(c_float), parameter :: SIZE0(2, NW) = reshape([220.0_c_float, 160.0_c_float, 240.0_c_float, 180.0_c_float, & !< Sizes.
                                                    200.0_c_float, 120.0_c_float, 200.0_c_float, 150.0_c_float, &
                                                    150.0_c_float, 60.0_c_float, 70.0_c_float, 50.0_c_float], [2, NW])

type(app_object)           :: app            !< Application.
type(ui_context), target   :: ctx            !< B's context.
type(ui_context), target   :: mctx           !< The measuring context (the fonts).
integer(int32)             :: f              !< Frame.
real(c_float)              :: dt             !< Frame time.
logical                    :: want_text      !< WantTextInput.
integer(int64)             :: ncmp           !< Windows checked.
integer(int32)             :: nwant_set      !< Frames with want_save_ini set (before F_HOOK).
integer(int32)             :: nmoved         !< Saved windows whose state the script changed.
integer(int32)             :: nset_bad       !< Ini sections missing.
integer(int32)             :: nfresh_bad     !< Fresh contexts' values differing from the session's.
integer(int32)             :: nfresh_cmp     !< Fresh contexts' values compared.
integer(int32)             :: hook_rise      !< Frame the hook's file appeared after F_HOOK (0: never).
logical                    :: hook_ok        !< The file appeared, B's flag kept down.
logical                    :: io_ok          !< The file's bytes equal the string, the names escaped and read back.
character(len=:), allocatable :: tmpdir      !< The system's temporary directory.
character(len=:), allocatable :: path_save   !< FIGURE's INI saved explicitly.
character(len=:), allocatable :: path_hook   !< The settings file of the frame's saves.
character(len=:), allocatable :: child_name  !< Alpha's child window's name.
real(c_float)              :: snap_pos(2, NW + 1) !< The session's windows (Alpha's child last) at F_CHECK.
real(c_float)              :: snap_size(2, NW + 1) !< Their full sizes.
logical                    :: snap_coll(NW + 1)  !< Collapsed.
logical                    :: test_passed(10) !< Windows, want flag, ini text, file and string, fresh contexts,
                                              !< hook, store exactness, kept and refused texts, ClearIniSettings,
                                              !< the recorded checks.
character(len=16)          :: keep           !< FIGURE_TEST_KEEP.
logical                    :: minus0         !< The processor writes -0.0 with its sign (ifx: -assume minus0).
integer(int32)             :: nminus0        !< Negative zeros read back as positive ones (minus0 false).
logical                    :: denormals      !< The processor keeps subnormals (nvfortran: -Mnoflushz -Mnodaz).
integer(int32)             :: nsubnormal     !< Subnormals read back as zeros (denormals false).

ncmp = 0_int64
nwant_set = 0_int32
nmoved = 0_int32
nset_bad = 0_int32
nfresh_bad = 0_int32
nfresh_cmp = 0_int32
hook_rise = 0_int32
hook_ok = .true.
io_ok = .false.
test_passed = .false.
call temp_paths()
call app%init_headless(W, H)
ctx%ini_saving_rate = RATE
do f = 1_int32, 30_int32 ! the application's frames as the side-by-side test's (its time and frame count)
   if (.not. app%next_frame()) error stop 'figure_test_ui_settings: next_frame returned false headless'
enddo
call setup_b()
dt = B_DT
do f = 1_int32, NF
   call inject(f)
   if (f > 1_int32) call ui_end_frame(ctx)
   want_text = ctx%want_text_input
   call ui_new_frame(ctx, dt, want_text)
   call expect('f' // itoa(f) // ' want save ini', ctx%want_save_ini)
   call check_want()
   call script()
   if (f == F_CHECK) call check_saves()
   if (f == F_HOOK) call start_hook()
enddo
call ui_end_frame(ctx)
call check_hook_file()
test_passed(9) = clear_checked()
call app%destroy()
call expect('hook: saved at frame', hook_rise)
call expect_done(test_passed(10))
test_passed(1) = ncmp > 0_int64 .and. nmoved == 4_int32
test_passed(2) = nwant_set > 0_int32
test_passed(3) = nset_bad == 0_int32
test_passed(4) = io_ok
test_passed(5) = nfresh_bad == 0_int32 .and. nfresh_cmp > 0_int32
test_passed(6) = hook_ok .and. hook_rise > F_HOOK
test_passed(7) = store_exact()
test_passed(8) = kept_and_refused()
call get_environment_variable('FIGURE_TEST_KEEP', keep)
if (len_trim(keep) == 0) then
   call remove_file(path_save)
   call remove_file(path_hook)
else
   write(output_unit, '(4A)') 'figure_test_ui_settings: files kept: ', path_save, ' ', path_hook
endif
write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_settings: frames ', NF, ', windows checked ', ncmp, &
                                      ', saved windows changed by the script ', nmoved
write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_settings: want_save_ini frames set ', nwant_set, &
                                 ', ini sections missing ', nset_bad
write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_settings: fresh-context values compared ', nfresh_cmp, &
                                      ', differing ', nfresh_bad, ', hook save at frame ', hook_rise
write(output_unit, '(A,*(L2))') 'figure_test_ui_settings checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! setup

   subroutine temp_paths()
   !< The files of the test in the system's temporary directory (TMPDIR, TEMP, TMP; /tmp otherwise), named per run.
   character(len=512) :: buf   !< A variable's value.
   integer(int32)     :: n     !< Its length.
   integer(int32)     :: st    !< Its status.
   integer(int32)     :: dt(8) !< Date and time.
   character(len=40)  :: tag   !< The run's tag: the time and the compiler and its options (the gates of the
                                  !< compilers may run at once; nvfortran 26.9 has no `random_init`).

   tmpdir = ''
   call get_environment_variable('TMPDIR', buf, n, st)
   if (st /= 0_int32 .or. n == 0_int32) call get_environment_variable('TEMP', buf, n, st)
   if (st /= 0_int32 .or. n == 0_int32) call get_environment_variable('TMP', buf, n, st)
   if (st == 0_int32 .and. n > 0_int32) then
      tmpdir = trim(buf)
   else
      tmpdir = '/tmp'
   endif
   call date_and_time(values=dt)
   write(tag, '(I0,A,I0)') ((dt(5) * 60_int32 + dt(6)) * 60_int32 + dt(7)) * 1000_int32 + dt(8), '_', &
                           iand(int(ui_hash_str(compiler_version() // compiler_options(), 0_int32), int64), 4294967295_int64)
   path_save = tmpdir // '/figure_test_ui_settings_' // trim(tag) // '.ini'
   path_hook = tmpdir // '/figure_test_ui_settings_' // trim(tag) // '_hook.ini'
   endsubroutine temp_paths

   subroutine setup_b()
   !< The measuring context set up as Dear ImGui's was (its fonts; the titles' text size checked); B's context set as
   !< Dear ImGui's was: style, font size, display, configuration (Dear ImGui's defaults), the application's time and
   !< frame count.
   call b_ui_setup(mctx, W, H, GLYPHS)
   call setup_context(ctx)
   ctx%font_size = mctx%font_size
   ctx%display_size = [real(W, c_float), real(H, c_float)]
   ctx%config_windows_resize_from_edges = .true.
   ctx%config_windows_move_from_title_bar_only = .false.
   ctx%config_scrollbar_scroll_by_page = .true.
   ctx%io%time = cs_ctx%io%time
   ctx%frame_count = cs_ctx%frame_count
   call expect('start: time', ctx%io%time)
   call expect('start: frame count', ctx%frame_count)
   call expect('font size', ctx%font_size)
   endsubroutine setup_b

   subroutine setup_context(c)
   !< A context's style and text measurement (the measuring context's fonts).
   type(ui_context), intent(inout) :: c !< Context.

   call style_default_theme(c%style, 1.0_c_float)
   c%calc_text_size => b_text_size
   endsubroutine setup_context

   subroutine fresh_context(c)
   !< A fresh context set as the session's (style, font size, display, configuration).
   type(ui_context), intent(inout) :: c !< Context.

   call setup_context(c)
   c%font_size = ctx%font_size
   c%display_size = ctx%display_size
   c%config_windows_resize_from_edges = ctx%config_windows_resize_from_edges
   c%config_windows_move_from_title_bar_only = ctx%config_windows_move_from_title_bar_only
   c%config_scrollbar_scroll_by_page = ctx%config_scrollbar_scroll_by_page
   c%ini_saving_rate = RATE
   endsubroutine fresh_context

   function b_text_size(text, wrap_width) result(text_size)
   !< B's text measurement in this test: the measuring context's `CalcTextSize(text, NULL, false, wrap_width)` (the
   !< side-by-side test measured with Dear ImGui's).
   character(len=*), intent(in) :: text         !< Text.
   real(c_float),    intent(in) :: wrap_width   !< Wrap width.
   real(c_float)                :: text_size(2) !< Size.

   text_size = ui_calc_text_size(mctx, text, wrap_width=wrap_width)
   endfunction b_text_size

   ! events and frames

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

   function wnd(name) result(w)
   !< B's window of a name.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   if (w == 0_int32) error stop 'figure_test_ui_settings: a window of the script is missing'
   endfunction wnd

   subroutine inject(f)
   !< The events queued before frame `f`: Alpha dragged by its title bar, Beta resized by its grip, Gamma's collapse
   !< button clicked, Delta dragged, Volatile dragged; after F_HOOK, Alpha dragged again.
   integer(int32), intent(in) :: f    !< Frame.
   integer(int32)             :: w    !< Window.
   real(c_float)              :: m(2) !< Mouse.

   m = ctx%io%mouse_pos
   select case (f)
   case (3, 44) ! Alpha's title bar
      w = wnd('Alpha')
      call e_pos(ctx%windows(w)%pos(1) + 60.0_c_float, ctx%windows(w)%pos(2) + 8.0_c_float)
   case (9) ! Beta's resize grip
      w = wnd('Beta')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 3.0_c_float, &
                 ctx%windows(w)%pos(2) + ctx%windows(w)%size(2) - 3.0_c_float)
   case (14) ! Gamma's collapse button
      w = wnd('Gamma')
      call e_pos(ctx%windows(w)%pos(1) + ctx%style%frame_padding(1) + 0.5_c_float * ctx%font_size + &
                 ctx%windows(w)%window_border_size, ctx%windows(w)%pos(2) + ctx%style%frame_padding(2) + &
                 0.5_c_float * ctx%font_size)
   case (18) ! Delta's title bar
      w = wnd('Delta###stable')
      call e_pos(ctx%windows(w)%pos(1) + 50.0_c_float, ctx%windows(w)%pos(2) + 8.0_c_float)
   case (23) ! Volatile's title bar
      w = wnd('Volatile')
      call e_pos(ctx%windows(w)%pos(1) + 30.0_c_float, ctx%windows(w)%pos(2) + 8.0_c_float)
   case (4, 10, 15, 19, 24, 45)
      call e_btn(.true.)
   case (5)
      call e_pos(m(1) + 25.0_c_float, m(2) + 15.0_c_float)
   case (6)
      call e_pos(m(1) + 15.0_c_float, m(2) + 11.0_c_float)
   case (11)
      call e_pos(m(1) + 30.0_c_float, m(2) + 20.0_c_float)
   case (20)
      call e_pos(m(1) + 21.0_c_float, m(2) + 9.0_c_float)
   case (25)
      call e_pos(m(1) - 20.0_c_float, m(2) - 150.0_c_float)
   case (46)
      call e_pos(m(1) + 13.0_c_float, m(2) + 7.0_c_float)
   case (7, 12, 16, 21, 26, 47)
      call e_btn(.false.)
   case (28, 49) ! away from the windows
      call e_pos(620.0_c_float, 8.0_c_float)
   endselect
   endsubroutine inject

   subroutine script()
   !< The windows of a frame, checked at each Begin.
   integer(int32)  :: i  !< Window.
   integer(int32)  :: fl !< Flags.
   logical         :: vb !< Begin's result.

   do i = 1_int32, NW
      fl = ImGuiWindowFlags_NoDocking
      if (NAMES(i) == 'Volatile') fl = ior(fl, ImGuiWindowFlags_NoSavedSettings)
      call ui_set_next_window_pos(ctx, POS0(1, i), POS0(2, i), ImGuiCond_FirstUseEver)
      call ui_set_next_window_size(ctx, SIZE0(1, i), SIZE0(2, i), ImGuiCond_FirstUseEver)
      vb = ui_begin(ctx, trim(NAMES(i)), fl)
      call cmp_window(trim(NAMES(i)), vb)
      if (i == 1_int32 .and. vb) then
         vb = ui_begin_child(ctx, 'kid', 0.0_c_float, 60.0_c_float, ior(ImGuiChildFlags_Borders, ImGuiChildFlags_ResizeY), &
                             0_int32)
         child_name = trim(ctx%windows(ctx%current_window)%name)
         call cmp_window('kid', vb)
         call ui_end_child(ctx)
      endif
      call ui_end(ctx)
   enddo
   if (f == F_CHECK) then
      call take_snapshot()
      do i = 1_int32, NW - 1_int32
         if (any(snap_pos(:, i) /= POS0(:, i)) .or. any(snap_size(:, i) /= SIZE0(:, i)) .or. snap_coll(i)) &
            nmoved = nmoved + 1_int32
      enddo
   endif
   endsubroutine script

   subroutine take_snapshot()
   !< The session's windows (Alpha's child last): position, full size, collapsed.
   integer(int32) :: i !< Window.
   integer(int32) :: w !< Its handle.

   do i = 1_int32, NW + 1_int32
      if (i <= NW) then
         w = wnd(trim(NAMES(i)))
      else
         w = wnd(child_name)
      endif
      snap_pos(:, i) = ctx%windows(w)%pos
      snap_size(:, i) = ctx%windows(w)%size_full
      snap_coll(i) = ctx%windows(w)%collapsed
   enddo
   endsubroutine take_snapshot

   subroutine cmp_window(name, vb)
   !< The current window checked: Begin's result, collapsed, position, size.
   character(len=*), intent(in) :: name !< Window.
   logical,          intent(in) :: vb   !< Begin's result.

   ncmp = ncmp + 1_int64
   associate(win => ctx%windows(ctx%current_window))
   call expect('f' // itoa(f) // ' ' // name // ': window', [vb, win%collapsed], [win%pos, win%size])
   endassociate
   endsubroutine cmp_window

   subroutine check_want()
   !< After NewFrame: B's `want_save_ini` counted (checked by the caller); from F_HOOK on B saves to its file instead:
   !< its flag stays down, the frame the file appears kept (recorded: Dear ImGui's flag rose there).
   logical :: found !< The hook's file exists.

   if (f <= F_HOOK) then
      if (ctx%want_save_ini) nwant_set = nwant_set + 1_int32
   else
      inquire(file=path_hook, exist=found)
      if (found .and. hook_rise == 0_int32) hook_rise = f
      if (ctx%want_save_ini) then
         hook_ok = .false.
         write(output_unit, '(A,I0,A,2L2)') 'frame ', f, ': the hook (B flag, file)', ctx%want_save_ini, found
      endif
   endif
   endsubroutine check_want

   subroutine start_hook()
   !< F_HOOK: the flag cleared (the application's part), the settings file set (none there yet).
   integer(int32) :: st    !< Status.
   logical        :: found !< The file exists.

   ctx%want_save_ini = .false.
   inquire(file=path_hook, exist=found)
   if (found) error stop 'figure_test_ui_settings: the hook file exists before the test'
   call ui_settings_set_file(ctx, path_hook, st)
   if (st /= 0_int32) hook_ok = .false.
   endsubroutine start_hook

   ! the saves

   subroutine check_saves()
   !< F_CHECK: B's ini text (Dear ImGui's form) checked; FIGURE's INI to a file and a string; fresh contexts from both.
   character(len=:), allocatable   :: btxt    !< B's text.
   character(len=:), allocatable   :: stxt    !< FIGURE's INI, string.
   character(len=:), allocatable   :: ftxt    !< FIGURE's INI, the file's bytes.
   type(ui_context)                :: c2      !< Fresh context, from the file.
   type(ui_context)                :: c3      !< Fresh context, from the string.
   integer(int32)                  :: i       !< Counter.
   integer(int32)                  :: st      !< Status.
   integer(int32)                  :: s       !< Entry.

   call ui_settings_save(ctx, btxt)
   do i = 1_int32, NW - 1_int32
      call cmp_section(settings_name(trim(NAMES(i))), btxt)
   enddo
   call cmp_section(child_name, btxt)
   if (index(btxt, '[Window][Volatile]') > 0) then
      nset_bad = nset_bad + 1_int32
      write(output_unit, '(A)') 'the NoSavedSettings window has an ini section'
   endif
   write(output_unit, '(A)') 'figure_test_ui_settings: B ini text (Dear ImGui form):'
   write(output_unit, '(A)') btxt
   ! FIGURE's INI through FiNeR
   call ui_settings_save_string(ctx, stxt)
   call ui_settings_save_file(ctx, path_save, st)
   ftxt = read_file(path_save)
   io_ok = st == 0_int32 .and. ftxt == stxt .and. len(ftxt) == len(stxt) .and. len(stxt) > 0
   if (.not. io_ok) write(output_unit, '(A,I0)') 'FIGURE INI: the file differs from the string, or not saved: ', st
   io_ok = io_ok .and. index(stxt, 'name = Semi%3Bcolon 50%25' // new_line('a')) > 0 .and. &
           index(stxt, 'name = stable' // new_line('a')) > 0
   write(output_unit, '(A)') 'figure_test_ui_settings: FIGURE INI:'
   write(output_unit, '(A)') stxt
   call fresh_context(c2)
   call ui_settings_load_file(c2, path_save, st)
   if (st /= 0_int32) call fresh_bad('load from the file, status', st)
   s = 0_int32
   do i = 1_int32, c2%n_settings
      if (c2%settings_name(i) == 'Semi;colon 50%') s = i
   enddo
   io_ok = io_ok .and. s > 0_int32 .and. c2%n_settings == ctx%n_settings
   if (s > 0_int32) io_ok = io_ok .and. c2%settings_id(s) == ctx%windows(wnd('Semi;colon 50%'))%id
   call run_fresh(c2, 'file')
   call fresh_context(c3)
   call ui_settings_load_string(c3, stxt, st)
   if (st /= 0_int32) call fresh_bad('load from the string, status', st)
   call run_fresh(c3, 'string')
   endsubroutine check_saves

   function settings_name(name) result(sname)
   !< A window name as its settings keep it (after its last `###`, Dear ImGui's ImHashSkipUncontributingPrefix).
   character(len=*), intent(in)  :: name  !< Window name.
   character(len=:), allocatable :: sname !< Settings name.
   integer                       :: k     !< `###`.

   k = index(name, '###', back=.true.)
   sname = name(merge(k + 3, 1, k > 0):)
   endfunction settings_name

   subroutine run_fresh(c, label)
   !< A frame of a fresh context with the session's windows (same calls, no input): every saved window as in the
   !< snapshot, to the bit; Volatile where it starts.
   type(ui_context), intent(inout) :: c     !< Fresh context.
   character(len=*), intent(in)    :: label !< Source.
   integer(int32)                  :: i     !< Window.
   integer(int32)                  :: w     !< Its handle.
   logical                         :: vb    !< Begin's result.
   integer(int32)                  :: fl    !< Flags.

   call ui_new_frame(c, dt, .false.)
   do i = 1_int32, NW
      fl = ImGuiWindowFlags_NoDocking
      if (NAMES(i) == 'Volatile') fl = ior(fl, ImGuiWindowFlags_NoSavedSettings)
      call ui_set_next_window_pos(c, POS0(1, i), POS0(2, i), ImGuiCond_FirstUseEver)
      call ui_set_next_window_size(c, SIZE0(1, i), SIZE0(2, i), ImGuiCond_FirstUseEver)
      vb = ui_begin(c, trim(NAMES(i)), fl)
      w = c%current_window
      if (i == NW) then
         if (all(c%windows(w)%pos == snap_pos(:, i)) .or. any(c%windows(w)%pos /= POS0(:, i))) &
            call fresh_bad(label // ': Volatile not where it starts', 0_int32)
      else
         call cmp_fresh(label // ' ' // trim(NAMES(i)), c, w, i)
      endif
      if (i == 1_int32 .and. vb) then
         vb = ui_begin_child(c, 'kid', 0.0_c_float, 60.0_c_float, ior(ImGuiChildFlags_Borders, ImGuiChildFlags_ResizeY), &
                             0_int32)
         call cmp_fresh(label // ' ' // child_name, c, c%current_window, NW + 1_int32)
         call ui_end_child(c)
      endif
      call ui_end(c)
   enddo
   call ui_end_frame(c)
   endsubroutine run_fresh

   subroutine cmp_fresh(label, c, w, i)
   !< A fresh context's window against the session's snapshot, to the bit.
   character(len=*), intent(in) :: label !< Window.
   type(ui_context), intent(in) :: c     !< Fresh context.
   integer(int32),   intent(in) :: w     !< Its window.
   integer(int32),   intent(in) :: i     !< Snapshot.
   integer(int32)               :: k     !< Axis.

   do k = 1_int32, 2_int32
      nfresh_cmp = nfresh_cmp + 2_int32
      if (transfer(c%windows(w)%pos(k), 0_int32) /= transfer(snap_pos(k, i), 0_int32)) &
         call fresh_bad(label // ' pos', k)
      if (transfer(c%windows(w)%size_full(k), 0_int32) /= transfer(snap_size(k, i), 0_int32)) &
         call fresh_bad(label // ' size', k)
   enddo
   nfresh_cmp = nfresh_cmp + 1_int32
   if (c%windows(w)%collapsed .neqv. snap_coll(i)) call fresh_bad(label // ' collapsed', 0_int32)
   endsubroutine cmp_fresh

   subroutine fresh_bad(label, v)
   !< Count and print a fresh context's difference.
   character(len=*), intent(in) :: label !< What differs.
   integer(int32),   intent(in) :: v     !< A value (axis, status).

   nfresh_bad = nfresh_bad + 1_int32
   write(output_unit, '(3A,I0)') 'fresh context: ', label, ' differs ', v
   endsubroutine fresh_bad

   subroutine check_hook_file()
   !< After the frames: the hook's file equals the settings as a string now, and a fresh context loaded from it
   !< matches Alpha's new position (and every other saved window).
   character(len=:), allocatable :: stxt !< FIGURE's INI, string.
   character(len=:), allocatable :: ftxt !< The hook's file.
   type(ui_context)              :: c4   !< Fresh context.
   integer(int32)                :: st   !< Status.
   real(c_float)                 :: alpha_before(2) !< Alpha's position at F_CHECK.

   if (hook_rise == 0_int32) return
   call ui_settings_save_string(ctx, stxt)
   ftxt = read_file(path_hook)
   if (ftxt /= stxt .or. len(ftxt) /= len(stxt)) then
      hook_ok = .false.
      write(output_unit, '(A)') 'the hook file differs from the settings string'
   endif
   alpha_before = snap_pos(:, 1)
   call take_snapshot()
   if (all(snap_pos(:, 1) == alpha_before)) then
      hook_ok = .false.
      write(output_unit, '(A)') 'Alpha did not move after the settings file was set'
   endif
   call fresh_context(c4)
   call ui_settings_load_file(c4, path_hook, st)
   if (st /= 0_int32) hook_ok = .false.
   call run_fresh(c4, 'hook file')
   endsubroutine check_hook_file

   ! without an oracle

   function store_exact() result(ok)
   !< Entries of arbitrary `real(c_float)` values through FIGURE's INI string: the same bits read back, the second
   !< save equal to the first.
   logical                       :: ok    !< Passed.
   type(ui_context)              :: a     !< Context written.
   type(ui_context)              :: b     !< Context read.
   character(len=:), allocatable :: t1    !< First save.
   character(len=:), allocatable :: t2    !< Second save.
   real(c_float)                 :: v(8)  !< Values.
   integer(int32)                :: s     !< Entry.
   integer(int32)                :: sb    !< Entry read.
   integer(int32)                :: k     !< Counter.
   integer(int32)                :: st    !< Status.
   integer(int32)                :: nb    !< Values differing.
   character(len=8)              :: buf   !< -0.0 written.
   type(ieee_status_type)        :: env   !< The floating-point environment.

   v = [0.1_c_float, -1.0_c_float / 3.0_c_float, tiny(1.0_c_float), huge(1.0_c_float), &
        transfer(1_int32, 1.0_c_float), transfer(-huge(1_int32) - 1_int32, 1.0_c_float), 123456.789_c_float, &
        -2.5e-7_c_float]
   do k = 1_int32, 4_int32
      s = ui_settings_open(a, 'Entry ' // achar(48 + k), 1000_int32 * k - 7_int32)
      a%settings_pos(1, s) = v(2 * k - 1)
      a%settings_pos(2, s) = v(2 * k)
      a%settings_size(1, s) = v(9 - 2 * k)
      a%settings_size(2, s) = v(10 - 2 * k)
      a%settings_collapsed(s) = mod(k, 2_int32) == 0_int32
      a%settings_is_child(s) = k == 3_int32
   enddo
   ! FLT_MAX written raises overflow in PENF's `str` (its shortest-text search reads back 3.403E+38, past the range):
   ! on purpose, with overflow's halting off (a debug build halts on it), the flags quiet before ieee_support_halting
   ! (nvfortran's probe halts on a flag raised), the environment restored after
   call ieee_get_status(env)
   call ieee_set_flag(ieee_all, .false.)
   if (ieee_support_halting(ieee_overflow)) call ieee_set_halting_mode(ieee_overflow, .false.)
   call ui_settings_save_string(a, t1)
   call ui_settings_load_string(b, t1, st)
   call ieee_set_status(env)
   write(buf, '(F5.1)') transfer(-huge(1_int32) - 1_int32, 1.0_c_float)
   minus0 = index(buf, '-') > 0
   nminus0 = 0_int32
   denormals = v(5) /= 0.0_c_float
   nsubnormal = 0_int32
   nb = 0_int32
   if (st /= 0_int32 .or. b%n_settings /= a%n_settings) nb = nb + 1_int32
   do s = 1_int32, min(a%n_settings, b%n_settings)
      sb = 0_int32
      do k = 1_int32, b%n_settings
         if (b%settings_id(k) == a%settings_id(s)) sb = k
      enddo
      if (sb == 0_int32) then
         nb = nb + 1_int32
         cycle
      endif
      do k = 1_int32, 2_int32
         if (.not. same_bits(a%settings_pos(k, s), b%settings_pos(k, sb))) nb = nb + 1_int32
         if (.not. same_bits(a%settings_size(k, s), b%settings_size(k, sb))) nb = nb + 1_int32
      enddo
      if ((a%settings_collapsed(s) .neqv. b%settings_collapsed(sb)) .or. &
          (a%settings_is_child(s) .neqv. b%settings_is_child(sb)) .or. a%settings_name(s) /= b%settings_name(sb)) &
         nb = nb + 1_int32
   enddo
   call ieee_get_status(env) ! (FLT_MAX again)
   call ieee_set_flag(ieee_all, .false.)
   if (ieee_support_halting(ieee_overflow)) call ieee_set_halting_mode(ieee_overflow, .false.)
   call ui_settings_save_string(b, t2)
   call ieee_set_status(env)
   if (t2 /= t1 .or. len(t2) /= len(t1)) nb = nb + 1_int32
   ok = nb == 0_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_settings: store values through the string differing: ', nb
   if (.not. minus0) write(output_unit, '(A,I0,A)') 'figure_test_ui_settings: this processor writes -0.0 without its ' // &
      'sign (ifx without -assume minus0): ', nminus0, ' negative zeros read back as +0.0 accepted'
   if (.not. denormals) write(output_unit, '(A,I0,A)') 'figure_test_ui_settings: this processor flushes subnormals ' // &
      'to zero (nvfortran without -Mnoflushz -Mnodaz): ', nsubnormal, ' subnormals read back as zero accepted'
   write(output_unit, '(A)') t1
   endfunction store_exact

   function same_bits(x, y) result(same)
   !< Two values with the same bits; a negative zero read back as a positive one where the processor writes -0.0
   !< without its sign, a subnormal read back as a zero where the processor flushes subnormals (both counted).
   real(c_float), intent(in) :: x    !< Written.
   real(c_float), intent(in) :: y    !< Read back.
   logical                   :: same !< Same bits.

   same = transfer(x, 0_int32) == transfer(y, 0_int32)
   if (.not. same .and. .not. minus0 .and. transfer(x, 0_int32) == -huge(1_int32) - 1_int32 .and. &
       transfer(y, 0_int32) == 0_int32) then
      same = .true.
      nminus0 = nminus0 + 1_int32
   endif
   if (.not. same .and. .not. denormals .and. iand(transfer(x, 0_int32), 2139095040_int32) == 0_int32 .and. &
       iand(transfer(y, 0_int32), huge(1_int32)) == 0_int32) then ! x subnormal, y a zero
      same = .true.
      nsubnormal = nsubnormal + 1_int32
   endif
   endfunction same_bits

   function kept_and_refused() result(ok)
   !< The sections and keys FIGURE does not read kept and saved back (a fixed point); texts not of format 1 refused.
   logical                       :: ok  !< Passed.
   type(ui_context)              :: a   !< Context.
   type(ui_context)              :: b   !< Context of the second load.
   character(len=:), allocatable :: src !< A text.
   character(len=:), allocatable :: t1  !< First save.
   character(len=:), allocatable :: t2  !< Second save.
   character(len=1), parameter   :: NL = new_line('a') !< Newline.
   integer(int32)                :: st  !< Status.
   integer(int32)                :: s   !< Entry.
   integer(int32)                :: nb  !< Failures.

   nb = 0_int32
   src = 'app = demo' // NL // '[figure]' // NL // 'format = 1' // NL // 'note = kept ; a comment' // NL // &
         '[window.0000ABCD]' // NL // 'name = Zed' // NL // 'pos = 1.5 2.5' // NL // 'size = 10.0 20.0' // NL // &
         'collapsed = T' // NL // 'dock = 0x00001234' // NL // '[plot.view]' // NL // 'x = 1 2 3' // NL // &
         'label = a b' // NL
   call ui_settings_load_string(a, src, st)
   if (st /= 0_int32 .or. a%n_settings /= 1_int32) nb = nb + 1_int32
   if (a%n_settings == 1_int32) then
      s = 1_int32
      if (a%settings_id(s) /= 43981_int32 .or. a%settings_name(s) /= 'Zed' .or. &
          any(a%settings_pos(:, s) /= [1.5_c_float, 2.5_c_float]) .or. &
          any(a%settings_size(:, s) /= [10.0_c_float, 20.0_c_float]) .or. .not. a%settings_collapsed(s)) nb = nb + 1_int32
   endif
   call ui_settings_save_string(a, t1)
   if (index(t1, 'app = demo' // NL // '[figure]' // NL // 'format = 1' // NL // 'note = kept' // NL) /= 1) nb = nb + 1_int32
   if (index(t1, NL // 'dock = 0x00001234' // NL) == 0 .or. index(t1, NL // '[plot.view]' // NL // 'x = 1 2 3' // NL // &
             'label = a b' // NL) == 0) nb = nb + 1_int32
   call ui_settings_load_string(b, t1, st)
   call ui_settings_save_string(b, t2)
   if (st /= 0_int32 .or. t2 /= t1 .or. len(t2) /= len(t1)) nb = nb + 1_int32
   write(output_unit, '(A)') 'figure_test_ui_settings: kept sections and keys, saved back:'
   write(output_unit, '(A)') t1
   ! refused: Dear ImGui's ini text, another format version, a missing file
   call ui_settings_load_string(b, '[Window][Alpha]' // NL // 'Pos=1,2' // NL // 'Size=3,4' // NL, st)
   if (st /= UI_SETTINGS_ERR_FORMAT .or. b%n_settings /= 1_int32) nb = nb + 1_int32
   call ui_settings_load_string(b, '[figure]' // NL // 'format = 2' // NL // '[window.00000001]' // NL // 'name = X' // NL, st)
   if (st /= UI_SETTINGS_ERR_FORMAT .or. b%n_settings /= 1_int32) nb = nb + 1_int32
   call ui_settings_load_file(b, tmpdir // '/figure_test_ui_settings_no_such_file.ini', st)
   if (st /= UI_SETTINGS_ERR_READ .or. b%n_settings /= 1_int32) nb = nb + 1_int32
   ok = nb == 0_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_settings: kept and refused texts, failures: ', nb
   endfunction kept_and_refused

   ! helpers

   function clear_checked() result(ok)
   !< `ClearIniSettings` (G3, H7): a `Ghost` entry loaded, saved, cleared away; the live windows' sections checked
   !< after the clear; B's entries the live saved windows' only.
   logical                       :: ok    !< Passed.
   character(len=*), parameter   :: NL = achar(10) !< Newline.
   character(len=*), parameter   :: GHOST = '[Window][Ghost]' // NL // 'Pos=11,22' // NL // 'Size=120,80' // NL // &
                                            'Collapsed=0' // NL // NL !< An entry of no window.
   character(len=:), allocatable :: btxt !< B's text.
   integer(int32)                :: i, nset0, nlive !< Counter, ini differences before, live saved windows.

   ok = .true.
   call ui_settings_load(ctx, GHOST)
   call ui_settings_save(ctx, btxt)
   if (index(btxt, '[Window][Ghost]') == 0) then
      ok = .false.
      write(output_unit, '(A)') 'ClearIniSettings: the Ghost entry not loaded'
   endif
   call ui_settings_clear(ctx)
   call ui_settings_save(ctx, btxt)
   if (index(btxt, '[Window][Ghost]') > 0) then
      ok = .false.
      write(output_unit, '(A)') 'ClearIniSettings: the Ghost entry kept'
   endif
   nset0 = nset_bad
   do i = 1_int32, NW - 1_int32
      call cmp_section(settings_name(trim(NAMES(i))), btxt)
   enddo
   call cmp_section(child_name, btxt)
   if (nset_bad /= nset0) ok = .false.
   nlive = 0_int32
   do i = 1_int32, ctx%n_windows
      if (iand(ctx%windows(i)%flags, ImGuiWindowFlags_NoSavedSettings) == 0_int32) nlive = nlive + 1_int32
   enddo
   if (ctx%n_settings /= nlive) then
      ok = .false.
      write(output_unit, '(A,2(1X,I0))') 'ClearIniSettings: B''s entries, live saved windows', ctx%n_settings, nlive
   endif
   write(output_unit, '(A,I0,A,L1)') 'figure_test_ui_settings: ClearIniSettings, entries after it ', ctx%n_settings, &
                                     ', passed ', ok
   endfunction clear_checked

   subroutine cmp_section(name, btxt)
   !< One window's settings section of B's ini text checked (`ini section: <name>`); a missing one counted.
   character(len=*), intent(in)  :: name !< Settings name.
   character(len=*), intent(in)  :: btxt !< B's text.
   character(len=:), allocatable :: sb   !< B's section.

   sb = section(btxt, '[Window][' // name // ']')
   call expect('ini section: ' // name, sb)
   if (len(sb) == 0) then
      nset_bad = nset_bad + 1_int32
      write(output_unit, '(3A)') 'settings of ', name, ': no section'
   endif
   endsubroutine cmp_section

   function section(txt, head) result(s)
   !< The lines of an ini section after its header, up to the empty line.
   character(len=*), intent(in)  :: txt  !< Text.
   character(len=*), intent(in)  :: head !< Header.
   character(len=:), allocatable :: s    !< Section.
   integer(int32)                :: a    !< Start.
   integer(int32)                :: b    !< End.

   s = ''
   a = index(txt, head // new_line('a'), kind=int32)
   if (a == 0_int32) return
   a = a + len(head, kind=int32) + 1_int32
   b = index(txt(a:), new_line('a') // new_line('a'), kind=int32)
   if (b == 0_int32) b = len(txt(a:), kind=int32)
   s = txt(a:a + b - 1_int32)
   endfunction section

   function read_file(path) result(txt)
   !< A file's bytes (empty if it cannot be read).
   character(len=*), intent(in)  :: path !< File.
   character(len=:), allocatable :: txt  !< Bytes.
   integer(int32)                :: u    !< Unit.
   integer(int32)                :: n    !< Size.
   integer(int32)                :: ios  !< Status.

   txt = ''
   inquire(file=path, size=n)
   if (n <= 0_int32) return
   deallocate(txt)
   allocate(character(len=n) :: txt)
   open(newunit=u, file=path, access='stream', form='unformatted', action='read', status='old', iostat=ios)
   if (ios /= 0_int32) then
      txt = ''
      return
   endif
   read(u, iostat=ios) txt
   close(u)
   if (ios /= 0_int32) txt = ''
   endfunction read_file

   subroutine remove_file(path)
   !< A file deleted, if it exists.
   character(len=*), intent(in) :: path  !< File.
   integer(int32)               :: u     !< Unit.
   integer(int32)               :: ios   !< Status.
   logical                      :: found !< It exists.

   inquire(file=path, exist=found)
   if (.not. found) return
   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete')
   endsubroutine remove_file

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa
endprogram figure_test_ui_settings
