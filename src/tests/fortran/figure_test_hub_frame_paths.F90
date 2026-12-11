!< figure_test_hub_frame_paths_lib, the script of figure_test_hub_frame_paths: the window frame's content on either side.
module figure_test_hub_frame_paths_lib
!< figure_test_hub_frame_paths_lib, the script of figure_test_hub_frame_paths: the window frame's content on either side.
!<
!< Side 1 is the hub's C++ frame (`decorations='figure'`: native/figure_native.cpp draws the bar and the notifications,
!< figure_hub_frame's entries call its `fig_*`); side 2 the Fortran frame (`decorations='native'`, then figure_hub_frame's
!< `frame_init`: the program's frame starts with `frame_bar_open` and ends with `frame_bar_close` and
!< `frame_notes_draw`, where the hub calls its own). Both run on the hub's C++ loop (figure_hub_loop_ref's
!< `ref_app_init*`). Side 3 is the Fortran path's own loop (`app%init*` with `decorations='figure'`): figure_hub_loop
!< owns the Fortran frame and draws it, nothing called by the test. Every answer is logged (`note`), with the hash of
!< each frame's draw data (vertices, indices, commands: every byte but the textures' identities), taken in the frame
!< hook after Render, so that the runs compare line by line.
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_float, c_funloc, c_int, c_int8_t, c_long_long, &
                                         c_null_funptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure, only : app_object, figure_last_error, FIG_OK, ig_begin, ig_begin_main_menu_bar, ig_begin_menu, ig_end, &
                   ig_end_main_menu_bar, ig_end_menu, ig_item_rect, ig_menu_item, ig_set_next_window, ig_text
use figure_c_native, only : fig_set_frame_hook, fig_set_last_error
use figure_cimgui, only : igGetDrawData
use figure_cimgui_core, only : figure_ImDrawData_cmd, figure_ImDrawData_get, figure_ImDrawData_list
use figure_hub_frame, only : frame_bar_close, frame_bar_open, frame_hit, frame_notes_draw
use figure_test_plot_alloc_counter, only : alloc_arm, alloc_count, alloc_disarm
use figure_testing, only : test_frame_rect, test_frame_state, test_notification_rect

implicit none
private
public :: app, side, running, title, lg, nlog, line, note, frames, hit_grid, said, itoa, hexf, set_side, allocs, file_menu
public :: loop_allocs
public :: part_center, shown_center, hook_on, in_frame

integer, parameter :: MAX_LINES = 40000 !< Log lines per run.

type :: line
   !< A log line.
   character(len=:), allocatable :: s !< Text.
endtype line

type(app_object)              :: app                !< The application.
integer                       :: side = 1           !< The side running: 1 the hub's C++ frame, 2 the Fortran frame
                                                    !< on the hub's loop, 3 the Fortran loop.
logical                       :: running = .false.  !< The loop runs.
logical                       :: in_frame = .false. !< A frame is open (its end at the next `frames`).
character(len=:), allocatable :: title              !< The window's title (the Fortran bar's).
integer                       :: nlog(3) = 0        !< Lines per log.
type(line)                    :: lg(MAX_LINES, 3)   !< The logs.
integer(int64)                :: allocs = 0_int64   !< Allocations of the Fortran frame's calls in counted frames.
integer(int64)                :: loop_allocs = 0_int64 !< Allocations of the Fortran loop's `next_frame` (side 3) in
                                                       !< counted frames: the frame's end, its pictures, the next begin.
logical                       :: loop_counting = .false. !< The loop's `next_frame` is being counted (the hook's own
                                                         !< logging is left out of the count).
integer(int64)                :: loop_held = 0_int64     !< Counted before the hook stepped out.
real(real64)                  :: file_menu(4) = 0.0_real64 !< The program's File menu (its item rectangle).

contains
   subroutine set_side(which)
   !< The side of the next run, its log emptied.
   integer, intent(in) :: which !< 1 C++, 2 Fortran frame on the C++ loop, 3 the Fortran loop.

   side = which
   nlog(which) = 0
   endsubroutine set_side

   subroutine note(text)
   !< A line of the running log.
   character(len=*), intent(in) :: text !< Text.

   if (nlog(side) >= MAX_LINES) return
   nlog(side) = nlog(side) + 1
   lg(nlog(side), side)%s = text
   endsubroutine note

   ! ---- frames -------------------------------------------------------------------------------------------------------
   subroutine frames(n, count)
   !< `n` frames of the program, each begun (`app%next_frame`; the loop's end logged), its queries logged, the
   !< program's UI drawn, and ended; on side 2 the Fortran frame's bar and notifications around the UI (their
   !< allocations counted with `count`); on side 3 the Fortran loop's `next_frame` counted with `count`.
   integer, intent(in)           :: n     !< Frames.
   logical, intent(in), optional :: count !< Count the Fortran frame's allocations.
   integer                       :: k     !< Frame.
   logical                       :: c     !< Counting.
   logical                       :: ok    !< The loop goes on.

   c = .false.
   if (present(count)) c = count
   do k = 1, n
      if (.not. running) return
      if (side == 2 .and. in_frame) then ! the frame's end, where the hub's next_frame ends it
         if (c) call alloc_arm()
         call frame_bar_close(title)
         call frame_notes_draw()
         if (c) call alloc_disarm()
         if (c) allocs = allocs + alloc_count()
      endif
      in_frame = .false.
      if (c .and. side == 3) then
         loop_held = 0_int64
         loop_counting = .true.
         call alloc_arm()
      endif
      ok = app%next_frame()
      if (c .and. side == 3) then
         call alloc_disarm()
         loop_counting = .false.
         loop_allocs = loop_allocs + loop_held + alloc_count()
      endif
      if (.not. ok) then
         running = .false.
         call note('the loop ended')
         return
      endif
      in_frame = .true.
      if (side == 2) then
         if (c) call alloc_arm()
         call frame_bar_open()
         if (c) call alloc_disarm()
         if (c) allocs = allocs + alloc_count()
      endif
      call queries()
      call ui()
   enddo
   endsubroutine frames

   subroutine ui()
   !< The program's interface: a main menu bar (inside the title bar) with a File menu, and a window below.

   if (ig_begin_main_menu_bar()) then
      if (ig_begin_menu('File')) then
         if (ig_menu_item('Quit')) call note('menu item clicked')
         call ig_end_menu()
      endif
      call ig_item_rect(file_menu(1), file_menu(2), file_menu(3), file_menu(4))
      call ig_end_main_menu_bar()
   endif
   call ig_set_next_window(100.0_real64, 100.0_real64, 300.0_real64, 200.0_real64)
   if (ig_begin('Below')) call ig_text('below the bar')
   call ig_end()
   endsubroutine ui

   subroutine queries()
   !< The frame's state as the tests read it, from the last frame: the bar's parts, minimized and maximized, the
   !< notifications shown (rectangles and alphas, newest first).
   character(len=8), parameter :: PARTS(0:6) = [character(len=8) :: 'bar', 'icon', 'menus', 'title', 'minimize', &
                                                'maximize', 'close'] !< Parts.
   real(real64)                :: r(4), a !< A rectangle, an alpha.
   logical                     :: found, mn, mx !< Drawn, state.
   integer(int32)              :: s      !< Status.
   integer                     :: p, i   !< Part, notification.

   do p = 0, 6
      call test_frame_rect(trim(PARTS(p)), r(1), r(2), r(3), r(4), found, s)
      call note('  '//trim(PARTS(p))//' '//hexf(r(1))//' '//hexf(r(2))//' '//hexf(r(3))//' '//hexf(r(4))//' '// &
                merge('T', 'F', found)//' '//itoa(int(s)))
   enddo
   call test_frame_state(mn, mx, s)
   call note('  state '//merge('T', 'F', mn)//merge('T', 'F', mx)//' '//itoa(int(s)))
   i = 0
   do
      i = i + 1
      call test_notification_rect(int(i, int32), r(1), r(2), r(3), r(4), found, a)
      if (.not. found) exit
      call note('  note '//itoa(i)//' '//hexf(r(1))//' '//hexf(r(2))//' '//hexf(r(3))//' '//hexf(r(4))//' alpha '// &
                hexf(a))
   enddo
   call note('  past the last shown: alpha '//hexf(a))
   endsubroutine queries

   subroutine hit_grid(w, h, bar_bottom)
   !< The hit test on a grid: every 10 pixels across, rows at the edges, through the bar and below it; one digit
   !< (SDL_HitTestResult) a point.
   real(real64), intent(in) :: w, h       !< The display.
   real(real64), intent(in) :: bar_bottom !< The bar's bottom.
   real(real64)             :: ys(16)     !< Rows.
   real(real64)             :: xs(89)     !< Columns.
   character(len=89)        :: row        !< A row.
   integer(c_int)           :: hit, s     !< Class, status.
   integer                  :: i, j       !< Row, column.

   ys = [0.0_real64, 1.0_real64, 5.5_real64, 6.0_real64, 11.5_real64, 12.0_real64, 0.5_real64 * bar_bottom, &
         bar_bottom - 0.5_real64, bar_bottom, 100.0_real64, 0.5_real64 * h, h - 12.5_real64, h - 12.0_real64, &
         h - 6.5_real64, h - 6.0_real64, h - 0.5_real64]
   do j = 1, 81
      xs(j) = 10.0_real64 * real(j - 1, real64)
   enddo
   xs(82:89) = [1.0_real64, 5.5_real64, 6.0_real64, 11.5_real64, w - 12.5_real64, w - 6.5_real64, w - 6.0_real64, &
                w - 0.5_real64]
   do i = 1, size(ys)
      do j = 1, size(xs)
         s = frame_hit(real(xs(j), c_float), real(ys(i), c_float), hit)
         row(j:j) = achar(48 + int(hit))
      enddo
      call note('  hits '//hexf(ys(i))//' '//row)
   enddo
   endsubroutine hit_grid

   subroutine part_center(part, x, y)
   !< The centre of a part of the bar.
   character(len=*), intent(in)  :: part !< Part.
   real(real64),     intent(out) :: x, y !< Centre.
   real(real64)                  :: r(4) !< Rectangle.

   call test_frame_rect(part, r(1), r(2), r(3), r(4))
   x = 0.5_real64 * (r(1) + r(3))
   y = 0.5_real64 * (r(2) + r(4))
   endsubroutine part_center

   subroutine shown_center(index, x, y, found)
   !< The centre of a notification shown in the last frame (1 the newest).
   integer(int32), intent(in)  :: index !< Index.
   real(real64),   intent(out) :: x, y  !< Centre.
   logical,        intent(out) :: found !< Shown.
   real(real64)                :: r(4)  !< Rectangle.

   call test_notification_rect(index, r(1), r(2), r(3), r(4), found)
   x = 0.5_real64 * (r(1) + r(3))
   y = 0.5_real64 * (r(2) + r(4))
   endsubroutine shown_center

   ! ---- the frame hook: the draw data's hash, after Render ----------------------------------------------------------
   subroutine hook(width, height, clear) bind(C, name='figure_test_hub_frame_paths_hook')
   !< After Dear ImGui's Render (the hub's frame hook): the frame's draw data hashed and logged.
   integer(c_int), value      :: width    !< Picture's width [pixels].
   integer(c_int), value      :: height   !< Picture's height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.

   if (loop_counting) then ! the test's logging out of the loop's count
      call alloc_disarm()
      loop_held = loop_held + alloc_count()
   endif
   call note('frame '//itoa(int(width))//'x'//itoa(int(height))//' clear '//hexf(real(clear(1), real64))// &
             hexf(real(clear(2), real64))//hexf(real(clear(3), real64))//' '//draw_hash())
   if (loop_counting) call alloc_arm() ! counting again (the count so far kept in loop_held)
   endsubroutine hook

   subroutine hook_on(on)
   !< The frame hook set or removed.
   logical, intent(in) :: on !< Set.
   integer(c_int)      :: s  !< Status.

   if (on) then
      s = fig_set_frame_hook(c_funloc(hook))
   else
      s = fig_set_frame_hook(c_null_funptr)
   endif
   endsubroutine hook_on

   function draw_hash() result(h)
   !< The frame's draw data: lists, vertices, indices, commands, and the FNV-1a hash of their bytes (textures'
   !< identities left out), as text.
   character(len=:), allocatable :: h       !< Text.
   type(c_ptr)                   :: dd      !< ImDrawData*.
   real(c_float)                 :: view(6) !< View.
   integer(c_int)                :: nl, l, c !< Lists, list, command.
   type(c_ptr)                   :: vtx, idx, tex_data !< Buffers, texture.
   integer(c_int)                :: n_vtx, n_idx, n_cmd, kind !< Counts, command kind.
   integer(c_int8_t), pointer    :: b(:)    !< Bytes.
   real(c_float)                 :: clip(4) !< Clip rectangle.
   integer(c_long_long)          :: tex_id  !< Texture id (not hashed).
   integer(c_int)                :: offsets(3) !< Vertex, index offsets, count.
   integer(int64)                :: hv      !< Hash.
   integer(int64)                :: nv, ni, nc !< Totals.

   hv = int(z'CBF29CE484222325', int64)
   nv = 0_int64
   ni = 0_int64
   nc = 0_int64
   dd = igGetDrawData()
   nl = -1_c_int
   if (c_associated(dd)) nl = figure_ImDrawData_get(dd, view)
   do l = 0_c_int, nl - 1_c_int
      call figure_ImDrawData_list(dd, l, vtx, n_vtx, idx, n_idx, n_cmd)
      if (n_vtx > 0_c_int) then
         call c_f_pointer(vtx, b, [20 * n_vtx])
         call fnv(b)
      endif
      if (n_idx > 0_c_int) then
         call c_f_pointer(idx, b, [2 * n_idx])
         call fnv(b)
      endif
      do c = 0_c_int, n_cmd - 1_c_int
         kind = figure_ImDrawData_cmd(dd, l, c, clip, tex_data, tex_id, offsets)
         call fnv(transfer(clip, [0_c_int8_t]))
         call fnv(transfer([offsets, kind], [0_c_int8_t]))
      enddo
      nv = nv + n_vtx
      ni = ni + n_idx
      nc = nc + n_cmd
   enddo
   h = itoa(int(nl))//' lists, '//itoa(int(nv))//' vertices, '//itoa(int(ni))//' indices, '//itoa(int(nc))// &
       ' commands, hash '//hex64(hv)
   contains
      subroutine fnv(bytes)
      !< Bytes added to the hash.
      integer(c_int8_t), intent(in) :: bytes(:) !< Bytes.
      integer                       :: i        !< Byte.

      do i = 1, size(bytes)
         hv = ieor(hv, iand(int(bytes(i), int64), 255_int64))
         hv = hv * 1099511628211_int64
      enddo
      endsubroutine fnv
   endfunction draw_hash

   ! ---- text ---------------------------------------------------------------------------------------------------------
   function said(st) result(t)
   !< A status and the last error (then emptied).
   integer(c_int), intent(in)    :: st !< Status.
   character(len=:), allocatable :: t  !< Text.

   t = itoa(int(st))
   if (st /= FIG_OK) t = t//' "'//figure_last_error()//'"'
   call fig_set_last_error('', 0_c_int)
   endfunction said

   function itoa(i) result(s)
   !< An integer as text.
   integer, intent(in)           :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   function hexf(x) result(s)
   !< A single-precision value's bits as hexadecimal (x is a float widened to double: exact).
   real(real64), intent(in) :: x !< Value.
   character(len=8)         :: s !< Bits.

   write(s, '(Z8.8)') transfer(real(x, c_float), 0_int32)
   endfunction hexf

   function hex64(v) result(s)
   !< A 64-bit value as hexadecimal.
   integer(int64), intent(in) :: v !< Value.
   character(len=16)          :: s !< Text.

   write(s, '(Z16.16)') v
   endfunction hex64
endmodule figure_test_hub_frame_paths_lib

program figure_test_hub_frame_paths
!< figure_test_hub_frame_paths, the window frame's content on both paths: the hub's C++ and figure_hub_frame, side by side.
!<
!< szaghi/figure#15 G3, H4 (S2, S4). Each scenario runs three times, from init to destroy: on the hub's C++ loop, side 1
!< with the hub's own frame (`decorations='figure'`), side 2 with the Fortran frame (figure_hub_frame's `frame_init`
!< after a `decorations='native'` init, the bar opened as the frame's first call, closed and the notifications drawn as
!< its last before `next_frame`); side 3 on the Fortran path's loop with `decorations='figure'` (figure_hub_loop draws
!< the Fortran frame itself). Sides 2 and 3 are each compared with side 1, line by line:
!<
!< - every frame's draw data, hashed to the bit in the hub's frame hook; the bar's seven rectangles, minimized and
!<   maximized, every notification shown (rectangle and largest vertex alpha) as the tests read them; the hit test on a
!<   grid through the edges, the corners, the bar and below it; `test_capture`'s PNG files compared byte by byte;
!< - the bar: on the right and on the left, the menu bar's height and a look's TitleBarHeight (the menus centred in a
!<   taller bar), the dark style's inferred roles and a palette's; the buttons hovered (close in the error colour),
!<   maximize (the restore shape, no resize edges), a double-click on the empty bar, minimize, close as a quit request
!<   (confirm_quit) and as the end of the loop;
!< - the notifications: the four kinds, wrapped text, the fade (alphas below 1, the frames it asks), a click
!<   dismissing one, until clicked, the frames `test_run` draws while they fade, the last 100 of 105 kept (texts,
!<   kinds, shown), an unknown kind refused;
!< - the icon: refused headless, and for a window's program captured headless (FIGURE_CAPTURE_HEADLESS) the glyph and
!<   the image in the bar, their checks and messages (empty, two characters, a code point that is no icon, a side
!<   past 1024).
!<
!< The Fortran frame's calls allocate nothing in frames of a steady interface (counted by
!< figure_test_plot_alloc_counter on side 2), nor does the Fortran loop's whole `next_frame` (side 3: the frame's end,
!< Render, the next begin). Before the logs, the scope record: figure_core's begin and end calls
!< (the Fortran frame's) are not recorded by it (only figure_base's public wrappers call `sc_open`/`sc_close`), so the
!< frame's end order matches the hub's (no file browser nor message box drawn here).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : error_unit, int8, int32, int64, output_unit, real64
use figure, only : FIG_OK, ICON_CHART_LINE, ICON_INFO
use figure_hub_frame, only : frame_init, frame_rect, frame_reset, notify
use figure_hub_loop_ref, only : ref_app_init, ref_app_init_headless
use figure_testing, only : test_capture, test_click, test_frame_rect, test_mouse_move, test_run
use figure_test_hub_frame_paths_lib, only : allocs, loop_allocs, app, file_menu, frames, hit_grid, hook_on, itoa, lg, nlog, note, &
                                            in_frame, part_center, running, said, set_side, shown_center, side, title

implicit none
character(len=*), parameter :: STEM = 'figure_test_hub_frame_paths.' !< Files' prefix.
real(real64),     parameter :: W = 800.0_real64 !< Display width [pixels].
real(real64),     parameter :: H = 600.0_real64 !< Display height [pixels].
character(len=*), parameter :: THEME = STEM//'tmp.toml' !< A look with a taller title bar.
integer,          parameter :: SHOTS = 4 !< Captures a scenario.
logical                     :: test_passed(4) !< Per-check outcome.
integer                     :: sc, sd, u    !< Scenario, side, unit.
integer                     :: checked = 2  !< The side whose log `happened` reads.
logical                     :: pictures_ok  !< Every capture equal.

interface
   function SDL_setenv_unsafe(name, value, overwrite) result(status) bind(C, name='SDL_setenv_unsafe')
   !< An environment variable set (the C library's `setenv`).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)   !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*)  !< Value, NUL-terminated.
   integer(c_int), value              :: overwrite !< Replace an existing value.
   integer(c_int)                     :: status    !< 0 on success.
   endfunction SDL_setenv_unsafe

   function SDL_unsetenv_unsafe(name) result(status) bind(C, name='SDL_unsetenv_unsafe')
   !< An environment variable removed (the C library's `unsetenv`).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   integer(c_int)                     :: status  !< 0 on success.
   endfunction SDL_unsetenv_unsafe
endinterface

open(newunit=u, file=THEME, status='replace')
write(u, '(A)') 'look = "seal"', 'palette = "seal"', '[figure.vars]', 'TitleBarHeight = 44'
close(u)
pictures_ok = .true.
do sc = 1, 3
   do sd = 1, 3
      call set_side(sd)
      select case (sc)
      case (1)
         call scenario_dark_right()
      case (2)
         call scenario_palette_left()
      case (3)
         call scenario_window_capture()
      endselect
   enddo
   test_passed(sc) = compare(1, 2, 'scenario '//itoa(sc)) .and. happened(sc, 2) .and. &
                     compare(1, 3, 'scenario '//itoa(sc)//', the Fortran loop') .and. happened(sc, 3)
   pictures_ok = pictures_ok .and. pictures_equal(sc)
enddo
open(newunit=u, file=THEME, status='old')
close(u, status='delete')
test_passed(4) = pictures_ok .and. allocs == 0_int64 .and. loop_allocs == 0_int64
write(output_unit, '(A,L1,A,I0)') 'captures equal: ', pictures_ok, ', allocations of the Fortran frame in counted frames: ', &
                                  allocs
write(output_unit, '(A,I0)') 'allocations of the Fortran loop''s next_frame in counted frames: ', loop_allocs
write(output_unit, '(A,4L2)') 'figure_test_hub_frame_paths checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! ---- the scenarios ------------------------------------------------------------------------------------------------
   subroutine start_headless(buttons)
   !< A headless init of the running side: the hub's bar (side 1), the Fortran frame on the hub's loop (side 2), the
   !< Fortran loop (side 3).
   character(len=*), intent(in) :: buttons !< 'right' or 'left'.
   integer(int32)               :: s       !< Status.
   integer(c_int)               :: b       !< The buttons' code.

   b = merge(2_c_int, 1_c_int, buttons == 'left')
   select case (side)
   case (1)
      s = int(ref_app_init_headless(int(W, c_int), int(H, c_int), 1_c_int, b), int32)
   case (2)
      s = int(ref_app_init_headless(int(W, c_int), int(H, c_int), 0_c_int, b), int32)
      call frame_init(.true., buttons == 'left', .false.)
   case default
      call app%init_headless(int(W, int32), int(H, int32), decorations='figure', buttons=buttons, stat=s)
   endselect
   call note('init '//said(int(s, c_int)))
   running = s == FIG_OK
   title = 'FIGURE: the frame, side by side'
   call app%set_title(title)
   call hook_on(.true.)
   endsubroutine start_headless

   subroutine finish()
   !< The run ended: the hook removed, figure destroyed, the Fortran frame reset.

   call hook_on(.false.)
   call app%destroy() ! a frame still open is not ended: the hub's shutdown draws no bar nor notification
   in_frame = .false.
   if (side == 2) call frame_reset()
   endsubroutine finish

   subroutine scenario_dark_right()
   !< The dark style (roles inferred from Dear ImGui's colours), the buttons on the right: notifications of every kind,
   !< the fade, a dismissal, the buttons, the quit paths, test_run, the last 100 kept, the refusals.
   real(real64)                  :: x, y   !< A point.
   real(real64)                  :: r(4)   !< The bar.
   logical                       :: found  !< Shown.
   integer                       :: k, n   !< Counters.
   integer(int32)                :: s      !< Status.
   integer(int8)                 :: image(4, 16, 16) !< An icon.
   character(len=:), allocatable :: list(:) !< Notifications' texts.
   character(len=7), allocatable :: kinds(:) !< ... kinds.
   logical,          allocatable :: shown(:) !< ... shown.
   real(c_float)                 :: rc(4)  !< A rectangle.
   integer(c_int)                :: f      !< Found.

   call start_headless('right')
   call app%set_confirm_quit(.true.)
   call frames(3)
   call test_frame_rect('bar', r(1), r(2), r(3), r(4))
   call hit_grid(W, H, r(4))
   ! the four kinds, a long text wrapped, a fade, one until clicked
   call app%notify('Saved the case.', stat=s)
   call note('notify '//said(int(s, c_int)))
   call app%notify('Exported 3 files.', 'success', 0.4_real64, stat=s)
   call app%notify('The mesh has 12 degenerate cells; they were skipped.', 'warning', 0.0_real64, stat=s)
   call app%notify('The solver stopped: the residual grew past 1e10 after 340 iterations, see the log for '// &
                   'the details of the last step and the boundary conditions in use.', 'error', 2.0_real64, stat=s)
   call frames(3)
   call frames(4, count=.true.)
   call test_capture(picture(1, 1))
   call frames(1)
   call frames(25) ! the success one fades out
   ! a click on the newest shown dismisses it
   call shown_center(1_int32, x, y, found)
   call note('dismiss at '//itoa(nint(x))//' '//itoa(nint(y))//' '//merge('T', 'F', found))
   call test_click(x, y)
   call frames(6)
   ! the close button hovered: the error colour, the ink on it
   call part_center('close', x, y)
   call test_mouse_move(x, y)
   call frames(3)
   call test_capture(picture(1, 2))
   call frames(1)
   call test_mouse_move(W / 2.0_real64, H / 2.0_real64)
   call frames(2)
   ! maximize: the restore shape, no resize edges; restored by a double-click on the empty bar
   call part_center('maximize', x, y)
   call test_click(x, y)
   call frames(6)
   call test_capture(picture(1, 3))
   call frames(1)
   call hit_grid(W, H, r(4))
   call test_click(0.5_real64 * (file_menu(3) + W / 2.0_real64) - 40.0_real64, 0.5_real64 * (r(2) + r(4)))
   call test_click(0.5_real64 * (file_menu(3) + W / 2.0_real64) - 40.0_real64, 0.5_real64 * (r(2) + r(4)))
   call frames(10)
   ! minimize; close with confirm_quit: a request
   call part_center('minimize', x, y)
   call test_click(x, y)
   call frames(6)
   call part_center('close', x, y)
   call test_click(x, y)
   call frames(6)
   call note('quit requested '//merge('T', 'F', app%quit_requested()))
   call note('quit requested again '//merge('T', 'F', app%quit_requested()))
   ! test_run while a notification fades
   call app%notify('Fading.', 'info', 0.3_real64)
   n = 0
   do while (test_run(200_int32, s))
      call frames(1)
      n = n + 1
   enddo
   call note('test_run drew '//itoa(n)//' frames, '//said(int(s, c_int)))
   ! the last 100 kept
   do k = 1, 105
      select case (mod(k, 4))
      case (0)
         call app%notify('note '//itoa(k), 'info', 1.0_real64)
      case (1)
         call app%notify('note '//itoa(k), 'success', 0.0_real64)
      case (2)
         call app%notify('note '//itoa(k), 'warning', 0.2_real64)
      case default
         call app%notify('note '//itoa(k), 'error', 3.0_real64)
      endselect
   enddo
   call frames(20)
   call app%notifications(list, kinds, shown)
   call note('kept '//itoa(size(list)))
   do k = 1, size(list)
      call note('  '//trim(list(k))//' '//trim(kinds(k))//' '//merge('T', 'F', shown(k)))
   enddo
   call frames(2, count=.true.)
   ! refusals: the icon headless, an unknown kind, an unknown part
   call app%set_icon(ICON_CHART_LINE, stat=s)
   call note('set_icon glyph '//said(int(s, c_int)))
   image = 0_int8
   call app%set_icon(image, stat=s)
   call note('set_icon image '//said(int(s, c_int)))
   call note('notify kind 7 '//said(notify('x', 7_c_int, ICON_INFO, 1.0_c_double)))
   call note('frame_rect 9 '//said(frame_rect(9_c_int, rc, f)))
   ! close without confirm_quit: the end of the loop
   call app%set_confirm_quit(.false.)
   call part_center('close', x, y)
   call test_click(x, y)
   call frames(8)
   call note('running '//merge('T', 'F', running))
   call finish()
   endsubroutine scenario_dark_right

   subroutine scenario_palette_left()
   !< A look's TitleBarHeight and a palette (roles given), the buttons on the left: the menus centred in the taller
   !< bar, the buttons hovered, maximize, notifications of every kind.
   real(real64)   :: x, y  !< A point.
   real(real64)   :: r(4)  !< The bar.
   integer(int32) :: s     !< Status.

   call start_headless('left')
   call app%load_style(THEME, stat=s)
   call note('load_style '//said(int(s, c_int)))
   call frames(3)
   call test_frame_rect('bar', r(1), r(2), r(3), r(4))
   call hit_grid(W, H, r(4))
   call app%notify('Info.', 'info', 1.0_real64)
   call app%notify('Success.', 'success', 1.0_real64)
   call app%notify('Warning.', 'warning', 1.0_real64)
   call app%notify('Error.', 'error', 1.0_real64)
   call frames(4)
   call frames(3, count=.true.)
   call test_capture(picture(2, 1))
   call frames(1)
   call part_center('minimize', x, y)
   call test_mouse_move(x, y)
   call frames(3)
   call test_capture(picture(2, 2))
   call frames(1)
   call part_center('maximize', x, y)
   call test_click(x, y)
   call frames(6)
   call test_capture(picture(2, 3))
   call frames(1)
   call hit_grid(W, H, r(4))
   call part_center('close', x, y)
   call test_mouse_move(x, y)
   call frames(3)
   call test_capture(picture(2, 4))
   call frames(40) ! every notification times out
   call finish()
   endsubroutine scenario_palette_left

   subroutine scenario_window_capture()
   !< A window's program captured headless (FIGURE_CAPTURE_HEADLESS): the icon in the bar, a glyph then an image, and
   !< their checks; notifications timed by the capture's frame clock.
   real(real64)   :: r(4)              !< The bar.
   integer(int32) :: s                 !< Status.
   integer(int8)  :: image(4, 16, 16)  !< An icon.
   integer(int8), allocatable :: wide(:, :, :) !< Too wide an icon.
   integer        :: i, j              !< Pixel.

   s = int(SDL_setenv_unsafe('FIGURE_CAPTURE'//c_null_char, STEM//'capture.'//c_null_char, 1_c_int), int32)
   s = int(SDL_setenv_unsafe('FIGURE_CAPTURE_HEADLESS'//c_null_char, '1'//c_null_char, 1_c_int), int32)
   s = int(SDL_setenv_unsafe('FIGURE_CAPTURE_FROM'//c_null_char, '1000000000'//c_null_char, 1_c_int), int32)
   title = 'FIGURE: captured'
   select case (side)
   case (1)
      s = int(ref_app_init(title, 640_c_int, 400_c_int, 1_c_int, 1_c_int), int32)
   case (2)
      s = int(ref_app_init(title, 640_c_int, 400_c_int, 0_c_int, 1_c_int), int32)
      call frame_init(.true., .false., .true.)
   case default
      call app%init(title, 640, 400, decorations='figure', buttons='right', stat=s)
   endselect
   call note('init '//said(int(s, c_int)))
   running = s == FIG_OK
   call hook_on(.true.)
   call frames(2)
   call app%set_icon(ICON_CHART_LINE, stat=s)
   call note('set_icon glyph '//said(int(s, c_int)))
   call frames(3)
   call test_frame_rect('bar', r(1), r(2), r(3), r(4))
   call hit_grid(640.0_real64, 400.0_real64, r(4))
   call test_capture(picture(3, 1))
   call frames(1)
   call app%set_icon('', stat=s)
   call note('set_icon empty '//said(int(s, c_int)))
   call app%set_icon(ICON_CHART_LINE//ICON_INFO, stat=s)
   call note('set_icon two '//said(int(s, c_int)))
   call app%set_icon('A', stat=s)
   call note('set_icon A '//said(int(s, c_int)))
   call app%set_icon(char(255), stat=s)
   call note('set_icon invalid '//said(int(s, c_int)))
   do j = 1, 16
      do i = 1, 16
         image(1, i, j) = int(16 * i - 1, int8)
         image(2, i, j) = int(16 * j - 1, int8)
         image(3, i, j) = int(-128 + 8 * (i + j), int8)
         image(4, i, j) = -1_int8
      enddo
   enddo
   call app%set_icon(image, stat=s)
   call note('set_icon image '//said(int(s, c_int)))
   call frames(3)
   call test_capture(picture(3, 2))
   call frames(1)
   allocate(wide(4, 1025, 2))
   wide = 0_int8
   call app%set_icon(wide, stat=s)
   call note('set_icon wide '//said(int(s, c_int)))
   call app%notify('Captured.', 'success', 0.5_real64)
   call frames(4)
   call test_capture(picture(3, 3))
   call frames(1)
   call app%set_icon(ICON_INFO, stat=s)
   call note('set_icon glyph again '//said(int(s, c_int)))
   call frames(20)
   call test_capture(picture(3, 4))
   call frames(1)
   call finish()
   s = int(SDL_unsetenv_unsafe('FIGURE_CAPTURE'//c_null_char), int32)
   s = int(SDL_unsetenv_unsafe('FIGURE_CAPTURE_HEADLESS'//c_null_char), int32)
   s = int(SDL_unsetenv_unsafe('FIGURE_CAPTURE_FROM'//c_null_char), int32)
   endsubroutine scenario_window_capture

   ! ---- comparisons --------------------------------------------------------------------------------------------------
   function picture(scenario, shot) result(path)
   !< A capture's file on the running side.
   integer, intent(in)           :: scenario, shot !< Scenario, shot.
   character(len=:), allocatable :: path           !< File.

   path = STEM//itoa(scenario)//'.'//itoa(shot)//'.'//itoa(side)//'.png.tmp'
   path = trim(path)
   endfunction picture

   function pictures_equal(scenario) result(same)
   !< Each capture of a scenario the same bytes on the three sides (the files then removed).
   integer, intent(in)            :: scenario !< Scenario.
   logical                        :: same     !< Equal.
   character(len=:), allocatable  :: a, b     !< Files.
   integer(int8), allocatable     :: da(:), db(:) !< Their bytes.
   integer                        :: shot     !< Shot.
   integer                        :: other    !< The side compared with side 1.
   logical                        :: there    !< The file exists.
   logical                        :: equal    !< This capture equal.

   same = .true.
   do shot = 1, SHOTS
      side = 1
      a = picture(scenario, shot)
      inquire(file=a, exist=there)
      if (.not. there) cycle
      call read_bytes(a, da)
      equal = .true.
      do other = 2, 3
         side = other
         b = picture(scenario, shot)
         call read_bytes(b, db)
         if (size(da) /= size(db) .or. size(da) == 0) then
            equal = .false.
         elseif (any(da /= db)) then
            equal = .false.
         endif
         write(output_unit, '(A,I0,A,I0,A,I0,A,L1,A,I0,A)') 'capture ', scenario, '.', shot, ' side ', other, ' equal: ', &
                                                           equal, ' (', size(da), ' bytes)'
      enddo
      same = same .and. equal
      if (equal) then
         do other = 1, 3
            side = other
            call remove_file(picture(scenario, shot))
         enddo
      endif
   enddo
   endfunction pictures_equal

   subroutine read_bytes(path, bytes)
   !< A file's bytes (none when it cannot be read).
   character(len=*),           intent(in)  :: path     !< File.
   integer(int8), allocatable, intent(out) :: bytes(:) !< Bytes.
   integer                                 :: v, n, ios !< Unit, size, status.

   open(newunit=v, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0) then
      allocate(bytes(0))
      return
   endif
   inquire(unit=v, size=n)
   allocate(bytes(max(n, 0)))
   if (n > 0) read(v, iostat=ios) bytes
   close(v)
   endsubroutine read_bytes

   subroutine remove_file(path)
   !< A file removed, if there.
   character(len=*), intent(in) :: path  !< File.
   integer                      :: v, ios !< Unit, status.
   logical                      :: there !< Exists.

   inquire(file=path, exist=there)
   if (.not. there) return
   open(newunit=v, file=path, status='old', iostat=ios)
   if (ios == 0) close(v, status='delete')
   endsubroutine remove_file

   function compare(a, b, what) result(same)
   !< Two logs equal, line by line (the first differences printed).
   integer,          intent(in) :: a, b !< Logs.
   character(len=*), intent(in) :: what !< The runs.
   logical                      :: same !< Equal.
   integer                      :: i, bad !< Line, differences.

   bad = 0
   do i = 1, min(nlog(a), nlog(b))
      if (len(lg(i, a)%s) == len(lg(i, b)%s)) then
         if (lg(i, a)%s == lg(i, b)%s) cycle
      endif
      bad = bad + 1
      if (bad <= 8) then
         write(error_unit, '(A,I0,A)') what//': line ', i, ' differs'
         write(error_unit, '(A)') '  C++:     '//lg(i, a)%s
         write(error_unit, '(A)') '  Fortran: '//lg(i, b)%s
      endif
   enddo
   same = bad == 0 .and. nlog(a) == nlog(b) .and. nlog(a) > 0
   write(output_unit, '(A,I0,A,I0,A,I0,A)') what//': ', nlog(a), ' and ', nlog(b), ' lines, ', bad, ' differ'
   do i = 1, nlog(b) ! the script's lines (not the frames' hashes nor the queries)
      if (index(lg(i, b)%s, 'frame ') == 1 .or. index(lg(i, b)%s, '  ') == 1) cycle
      write(output_unit, '(A)') '  | '//lg(i, b)%s
   enddo
   endfunction compare

   function happened(scenario, which) result(yes)
   !< What a scenario is for happened (the logs are not vacuously equal): on side `which`, frames drawn and their bar
   !< found, and per scenario its events.
   integer, intent(in) :: scenario !< Scenario.
   integer, intent(in) :: which    !< Side.
   logical             :: yes      !< All of them.

   checked = which
   if (scenario == 3) then
      yes = has('frame 640x400', 10)
   else
      yes = has('frame 800x600', 10)
   endif
   yes = yes .and. has('  bar ', 1) .and. index(first('  bar '), ' T 0') > 0
   select case (scenario)
   case (1)
      yes = yes .and. has('  note 4 ', 1) .and. has('  state FT', 1) .and. has('  state TF', 1) .and. &
            has('quit requested T', 1) .and. has('the loop ended', 1) .and. has('kept 100', 1) .and. &
            has('  note 50 ', 1) .and. has('dismiss at', 1) .and. has('set_icon glyph 1 "set_icon: there is no', 1) .and. &
            has('notify kind 7 2 "notify: kind is', 1) .and. has('frame_rect 9 2 "frame rectangle: unknown part"', 1) .and. &
            faded() .and. .not. has('test_run drew 0 ', 1, quiet=.true.)
   case (2)
      yes = yes .and. has('load_style 0', 1) .and. has('  note 4 ', 1) .and. has('  state FT', 1)
   case (3)
      yes = yes .and. has('set_icon glyph 0', 1) .and. has('set_icon image 0', 1) .and. &
            has('set_icon empty 2 "set_icon: the icon is one ICON_* character"', 1) .and. &
            has('set_icon two 2 "set_icon: the icon is one ICON_* character"', 1) .and. &
            has('set_icon A 2 "set_icon: no icon has this code point', 1) .and. &
            has('set_icon wide 2 "set_icon: the image is rgba(4, width, height), 1 to 1024 pixels a side"', 1) .and. &
            has('  icon ', 1) .and. index(first('  icon '), ' T 0') > 0
   endselect
   if (.not. yes) write(error_unit, '(A,I0,A,I0)') 'scenario ', scenario, &
                                                   ': an expected event is missing from the logs of side ', which
   endfunction happened

   function has(prefix, at_least, quiet) result(yes)
   !< The checked side's log has at least `at_least` lines starting with `prefix` (else said, unless `quiet`).
   character(len=*), intent(in)           :: prefix   !< Start.
   integer,          intent(in)           :: at_least !< Lines.
   logical,          intent(in), optional :: quiet    !< Say nothing.
   logical                                :: yes      !< Found.
   integer                      :: i, n     !< Line, found.

   n = 0
   do i = 1, nlog(checked)
      if (index(lg(i, checked)%s, prefix) == 1) n = n + 1
   enddo
   yes = n >= at_least
   if (present(quiet)) return
   if (.not. yes) write(error_unit, '(A)') 'missing from the logs: "'//prefix//'"'
   endfunction has

   function first(prefix) result(text)
   !< The checked side's last line starting with `prefix` ('' if none).
   character(len=*), intent(in)  :: prefix !< Start.
   character(len=:), allocatable :: text   !< Line.
   integer                       :: i      !< Line.

   text = ''
   do i = 1, nlog(checked)
      if (index(lg(i, checked)%s, prefix) == 1) text = lg(i, checked)%s
   enddo
   endfunction first

   function faded() result(yes)
   !< The checked side's log has a notification drawn with an alpha strictly between 0 and 1.
   logical :: yes !< Found.
   integer :: i, k !< Line, position.

   yes = .false.
   do i = 1, nlog(checked)
      if (index(lg(i, checked)%s, '  note ') /= 1) cycle
      k = index(lg(i, checked)%s, ' alpha ')
      if (k == 0) cycle
      if (lg(i, checked)%s(k + 7:) /= '3F800000' .and. lg(i, checked)%s(k + 7:) /= '00000000') yes = .true.
   enddo
   if (.not. yes) write(error_unit, '(A)') 'missing from the logs: a notification fading'
   endfunction faded
endprogram figure_test_hub_frame_paths
