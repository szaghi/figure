!< figure_test_layout_reset_ui, the interface figure_test_layout_reset draws: three registered windows in a dock space
!< with one layout, and a floating window.
module figure_test_layout_reset_ui
!< figure_test_layout_reset_ui, the interface figure_test_layout_reset draws: three registered windows in a dock space
!< with one layout, and a floating window.
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure, only : app_object, ig_begin, ig_dock_id, ig_dock_layout_begin, ig_dock_layout_end, ig_dock_space, &
                   ig_dock_split, ig_dock_window, ig_end, ig_set_next_window, ig_text, ig_window_dock

implicit none
private
public :: ui_state, draw_ui, NAMES

character(len=8), parameter :: NAMES(3) = [character(len=8) :: 'Controls', 'Plots', 'Log'] !< Registered windows.

type :: ui_state
   !< What the interface asked, built and drew.
   logical        :: docked_ui = .false.     !< Draw the dock space and its windows.
   logical        :: floating = .false.      !< Draw the floating window 'Reset'.
   logical        :: move = .false.          !< Place 'Reset' at `at` in this frame (`always`), not on first use only.
   real(real64)   :: at(2) = 0.0_real64      !< Where 'Reset' is placed [pixels].
   integer(int32) :: built = 0_int32         !< Times the layout 'Default' was built.
   integer(int32) :: node(3) = 0_int32       !< The dock node of Controls, Plots, Log in the last frame.
   logical        :: drawn(3) = .false.      !< Controls, Plots, Log drawn in the last frame.
endtype ui_state

contains
   subroutine draw_ui(app, s)
   !< The interface, one frame of it.
   type(app_object), intent(inout) :: app         !< Application.
   type(ui_state),   intent(inout) :: s           !< State.
   integer(int32)                  :: root        !< The dock space.
   integer(int32)                  :: left, right !< Dock nodes.
   integer(int32)                  :: top, bottom !< Dock nodes.
   integer(int32)                  :: k           !< Window.
   logical                         :: docked      !< Docked.

   if (s%floating) then
      call ig_set_next_window(s%at(1), s%at(2), 300.0_real64, 200.0_real64, always=s%move)
      if (ig_begin('Reset')) call ig_text('placed')
      call ig_end()
   endif
   if (.not. s%docked_ui) return
   root = ig_dock_id('main')
   if (ig_dock_layout_begin(root)) then
      s%built = s%built + 1_int32
      call ig_dock_split(root, 'left', 0.3_real64, left, right)
      call ig_dock_split(right, 'down', 0.3_real64, bottom, top)
      call ig_dock_window('Controls', left)
      call ig_dock_window('Plots', top)
      call ig_dock_window('Log', bottom)
      call ig_dock_layout_end(root)
   endif
   call ig_dock_space(root)
   s%drawn = .false.
   s%node = 0_int32
   do k = 1_int32, 3_int32
      if (.not. app%window_visible(trim(NAMES(k)))) cycle
      if (ig_begin(trim(NAMES(k)))) then
         call ig_text('in '//trim(NAMES(k)))
         call ig_window_dock(s%node(k), docked)
         s%drawn(k) = .true.
      endif
      call ig_end()
   enddo
   endsubroutine draw_ui
endmodule figure_test_layout_reset_ui

!< figure_test_layout_reset, the layouts of FIGURE 0.8 and earlier reset once (szaghi/figure#15 K8), headless.
program figure_test_layout_reset
!< figure_test_layout_reset, the layouts of FIGURE 0.8 and earlier reset once (szaghi/figure#15 K8), headless.
!<
!< FIGURE's Fortran core keeps the windows' places in FIGURE's INI (`[figure] format = 1`, `[window.XXXXXXXX]`,
!< `[dock.XXXXXXXX]`); the files of Dear ImGui's ini text that FIGURE 0.8 and earlier wrote are not read, and are
!< replaced at the first save. The settings file of the session (`app%init`'s `ini_file`, set here headless by the
!< core's `core_set_ini_file`), a layout file (`app%load_layout`) and an arrangement kept by the preferences
!< (`app%open_prefs`), each holding Dear ImGui's text: the program starts from its own places once, then reads what it
!< wrote. The Fortran path's test: the Dear ImGui build (the `-imgui` modes, and the Fortran path over core A) reads
!< these files, so it leaves this test out.
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, FIG_OK, FIG_ERR_ARGUMENT, figure_last_error
use figure_core_dock, only : core_set_ini_file
use figure_testing, only : test_window_rect
use figure_test_layout_reset_ui, only : ui_state, draw_ui, NAMES

implicit none
integer(int32),   parameter   :: NCHECKS = 9_int32       !< Checks.
character(len=*), parameter   :: INI = 'figure_test_layout_reset.ini'     !< The session's settings file.
character(len=*), parameter   :: OLD = 'figure_test_layout_reset.old.ini' !< A layout file of FIGURE 0.8.
character(len=*), parameter   :: PREFS = 'figure_test_layout_reset.prefs' !< The preferences' file.
character(len=1), parameter   :: NL = new_line('a')     !< Newline.
type(app_object)              :: app                     !< Application.
type(ui_state)                :: s                       !< The interface's state.
logical                       :: ok(NCHECKS)             !< Per-check outcome.
integer(int32)                :: st, st2                 !< Statuses.
integer(int32)                :: k                       !< Counter.
real(real64)                  :: r(4)                    !< A window's rectangle.
real(real64)                  :: now(4), nord(4)         !< Background colours.
character(len=:), allocatable :: text                    !< A file's text.
character(len=:), allocatable :: msg                     !< The last error.
character(len=40)             :: pref                    !< A preference.
logical                       :: found                   !< A result.

call forget(INI)
call forget(OLD)
call forget(PREFS)
ok = .false.

! 1-2: the session's settings file holds Dear ImGui's ini text (FIGURE 0.8's imgui.ini): accepted, not read; the window
! at its first-use place, not at the old file's
call write_text(INI, imgui_ini())
call app%init_headless(1000_int32, 700_int32)
st = core_set_ini_file(INI)
ok(1) = st == FIG_OK
s = ui_state(floating=.true., at=[40.0_real64, 50.0_real64])
call frames(3_int32)
call test_window_rect('Reset', r(1), r(2), r(3), r(4), found)
ok(2) = found .and. abs(r(1) - 40.0_real64) < 0.5_real64 .and. abs(r(2) - 50.0_real64) < 0.5_real64
if (.not. ok(2)) write(output_unit, '(A,L2,4F9.1)') 'first use: ', found, r

! 3: the window moved: the file written again by the save after a change (io.IniSavingRate, 5 s of frame time), in
! FIGURE's INI, nothing of Dear ImGui's text kept
s%at = [120.0_real64, 130.0_real64]
s%move = .true.
call frames(1_int32)
s%move = .false.
call frames(360_int32)                                             ! 6 s of frame time (1/60 s a frame)
text = read_text(INI)
ok(3) = starts_with(text, '[figure]'//NL) .and. index(text, 'format = 1') > 0 .and. index(text, '[window.') > 0 .and. &
        index(text, '[Window][') == 0 .and. index(text, '[Docking]') == 0
if (.not. ok(3)) write(output_unit, '(A)') 'the settings file written:'//NL//text

! 4: a restart: the file FIGURE wrote is read, the window where it was left (first-use placement not applied)
call app%destroy()
call app%init_headless(1000_int32, 700_int32)
st = core_set_ini_file(INI)
s = ui_state(floating=.true., at=[40.0_real64, 50.0_real64])
call frames(3_int32)
call test_window_rect('Reset', r(1), r(2), r(3), r(4), found)
ok(4) = st == FIG_OK .and. found .and. abs(r(1) - 120.0_real64) < 0.5_real64 .and. abs(r(2) - 130.0_real64) < 0.5_real64
if (.not. ok(4)) write(output_unit, '(A,L2,4F9.1)') 'restart: ', found, r

! 5: load_layout of a layout file of FIGURE 0.8: refused (FIG_ERR_ARGUMENT, the message says why); of FIGURE's: loaded
call write_text(OLD, imgui_ini())
call app%load_layout(OLD, stat=st)
msg = figure_last_error()
call app%load_layout(INI, stat=st2)
ok(5) = st == FIG_ERR_ARGUMENT .and. index(msg, OLD) > 0 .and. index(msg, 'FIGURE 0.8') > 0 .and. st2 == FIG_OK
if (.not. ok(5)) write(output_unit, '(A,2I4,A)') 'load_layout: ', st, st2, ' "'//msg//'"'
call frames(3_int32)
call app%destroy()

! 6-7: the preferences of FIGURE 0.8: the style, the windows' visibility, the current layout and the program's
! preferences kept; the arrangement of the layout, Dear ImGui's text, not read: the layout built again, its windows
! docked
call write_text(PREFS, old_prefs())
call app%init_headless(1000_int32, 700_int32)
do k = 1_int32, 3_int32
   call app%add_window(trim(NAMES(k)))
enddo
call app%open_prefs('figure test layout reset', file=PREFS)
call app%add_layout('Default', windows=NAMES)
pref = ''
found = app%load_pref('case', pref)
ok(6) = found .and. trim(pref) == 'naca 0012' .and. .not. app%window_visible('Log') .and. &
        app%window_visible('Plots') .and. app%layout() == 'Default'
call app%palette_color('background', now)
s = ui_state(docked_ui=.true.)
call frames(60_int32)
ok(7) = s%built == 1_int32 .and. s%drawn(1) .and. s%drawn(2) .and. .not. s%drawn(3) .and. s%node(1) /= 0_int32 .and. &
        s%node(2) /= 0_int32 .and. s%node(1) /= s%node(2)
if (.not. ok(7)) write(output_unit, '(A,I3,3I12,3L2)') 'built, nodes, drawn: ', s%built, s%node, s%drawn
call app%set_style(palette='nord')
call app%palette_color('background', nord)
ok(6) = ok(6) .and. all(abs(now - nord) < 1.0e-6_real64)

! 8: the preferences written at the end: the arrangement in FIGURE's INI, nothing of Dear ImGui's text kept
call app%destroy()
text = read_text(PREFS)
k = index(text, '[arrangement Default]'//NL)
ok(8) = k > 0 .and. index(text, '|[Window][') == 0 .and. index(text, '|[Docking]') == 0
if (ok(8)) ok(8) = starts_with(text(k + len('[arrangement Default]') + 1:), '|[figure]'//NL)
if (.not. ok(8)) write(output_unit, '(A)') 'the preferences written:'//NL//text

! 9: a restart with them: the arrangement read, the layout not built again, its windows docked
call app%init_headless(1000_int32, 700_int32)
do k = 1_int32, 3_int32
   call app%add_window(trim(NAMES(k)))
enddo
call app%open_prefs('figure test layout reset', file=PREFS)
call app%add_layout('Default', windows=NAMES)
s = ui_state(docked_ui=.true.)
call frames(60_int32)
ok(9) = s%built == 0_int32 .and. s%drawn(1) .and. s%drawn(2) .and. s%node(1) /= 0_int32 .and. s%node(2) /= 0_int32
if (.not. ok(9)) write(output_unit, '(A,I3,3I12,3L2)') 'restart, built, nodes, drawn: ', s%built, s%node, s%drawn

call app%destroy()
call forget(INI)
call forget(OLD)
call forget(PREFS)
write(output_unit, '(A,*(L2))') 'figure_test_layout_reset checks:', ok
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) then
   write(output_unit, '(A)') 'last error: '//figure_last_error()
   error stop 1
endif

contains
   subroutine frames(n)
   !< Draw `n` frames, the interface in each (the settings' save is timed by the frames, not by idleness).
   integer(int32), intent(in) :: n !< Frames.
   integer(int32)             :: f !< Frame.

   do f = 1_int32, n
      if (.not. app%next_frame()) exit
      call draw_ui(app, s)
   enddo
   endsubroutine frames

   function imgui_ini() result(t)
   !< Dear ImGui's ini text, as FIGURE 0.8 wrote it (imgui.ini, save_layout): the window 'Reset' elsewhere, a dock space.
   character(len=:), allocatable :: t !< Text.

   t = '; kept by the program'//NL//                                                                   &
       '[Window][Reset]'//NL//'Pos=400,300'//NL//'Size=300,200'//NL//'Collapsed=0'//NL//NL//              &
       '[Window][Controls]'//NL//'Pos=0,0'//NL//'Size=300,700'//NL//'Collapsed=0'//NL//                   &
       'DockId=0x00000001,0'//NL//NL//                                                                    &
       '[Docking][Data]'//NL//                                                                            &
       'DockSpace   ID=0x8B93E3BD Window=0xA787BDB4 Pos=0,0 Size=1000,700 Split=X'//NL//                  &
       '  DockNode  ID=0x00000001 Parent=0x8B93E3BD SizeRef=300,700 Selected=0x1CC1C7A9'//NL//            &
       '  DockNode  ID=0x00000002 Parent=0x8B93E3BD SizeRef=700,700 CentralNode=1'//NL
   endfunction imgui_ini

   function old_prefs() result(t)
   !< A preferences' file of FIGURE 0.8: its arrangement of the layout 'Default' is Dear ImGui's text.
   character(len=:), allocatable :: t    !< Text.
   character(len=:), allocatable :: arr  !< The arrangement.
   integer(int32)                :: a, e !< Its lines' bounds.

   t = '# Preferences of figure test layout reset, kept by FIGURE.'//NL//                                &
       '[figure]'//NL//'palette = nord'//NL//'layout = Default'//NL//NL//                                 &
       '[windows]'//NL//'Controls = shown'//NL//'Plots = shown'//NL//'Log = hidden'//NL//NL//             &
       '[preferences]'//NL//'case = naca 0012'//NL//NL//'[arrangement Default]'//NL
   arr = imgui_ini()
   a = 1_int32
   do while (a <= len(arr))
      e = index(arr(a:), NL) + a - 1_int32
      if (e < a) e = len(arr) + 1_int32
      if (e > a) t = t//'|'//arr(a:e - 1_int32)//NL
      a = e + 1_int32
   enddo
   endfunction old_prefs

   logical function starts_with(t, head)
   !< `t` begins with `head`.
   character(len=*), intent(in) :: t    !< Text.
   character(len=*), intent(in) :: head !< Its beginning.

   starts_with = .false.
   if (len(t) >= len(head)) starts_with = t(1:len(head)) == head
   endfunction starts_with

   subroutine write_text(path, t)
   !< Write the text `t` to the file `path` (its bytes, no record markers).
   character(len=*), intent(in) :: path !< File.
   character(len=*), intent(in) :: t    !< Text.
   integer(int32)               :: u    !< Unit.

   open(newunit=u, file=path, access='stream', form='unformatted', status='replace', action='write')
   write(u) t
   close(u)
   endsubroutine write_text

   function read_text(path) result(t)
   !< The text of the file `path` ('' if it cannot be read).
   character(len=*), intent(in)  :: path   !< File.
   character(len=:), allocatable :: t      !< Text.
   integer(int32)                :: u, ios !< Unit, I/O status.
   integer(int32)                :: n      !< Bytes.

   t = ''
   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0_int32) return
   inquire(unit=u, size=n)
   if (n > 0_int32) then
      deallocate(t)
      allocate(character(len=n) :: t)
      read(u, iostat=ios) t
      if (ios /= 0_int32) t = ''
   endif
   close(u)
   endfunction read_text

   subroutine forget(path)
   !< Delete a file and its temporary file, if they exist.
   character(len=*), intent(in) :: path   !< File.
   integer(int32)               :: u, ios !< Unit, I/O status.
   logical                      :: there  !< It exists.

   inquire(file=path, exist=there)
   if (there) then
      open(newunit=u, file=path, status='old', iostat=ios)
      if (ios == 0_int32) close(u, status='delete')
   endif
   inquire(file=path//'.tmp', exist=there)
   if (there) then
      open(newunit=u, file=path//'.tmp', status='old', iostat=ios)
      if (ios == 0_int32) close(u, status='delete')
   endif
   endsubroutine forget
endprogram figure_test_layout_reset
