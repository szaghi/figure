!< figure_test_hub_text_paths_lib, the script of figure_test_hub_text_paths: the text buffers of figure_hub_text.
module figure_test_hub_text_paths_lib
!< figure_test_hub_text_paths_lib, the script of figure_test_hub_text_paths: the text buffers of figure_hub_text.
!<
!< The store is the Fortran path's seam (figure_hub_text, its field figure_core_widgets'
!< `core_input_text_multiline_owned`). Every answer is checked (`note`: an `expect` of the current section's label).
!< The tasks' work (`text_work`) is here too: module procedures run on other threads.
use, intrinsic :: iso_c_binding, only : c_int
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure, only : task_handle_object
use figure_hub_text, only : text_get, text_length, text_set
use figure_test_expect, only : expect

implicit none
private
public :: set_section, note, itoa, hex, fnv_text
public :: text_job, text_work, value_of, folded, valid_shared

type :: text_job
   !< A task setting and reading texts: its own buffer and the shared one, `iters` times.
   integer        :: k = 1            !< The task (1-9): its values' fill.
   integer(c_int) :: own = 0_c_int    !< Its own buffer.
   integer(c_int) :: shared = 0_c_int !< The buffer every task and the program set.
   integer        :: iters = 0        !< Sets of each.
   integer        :: bad_own = 0      !< Reads of its own buffer that were not its last set.
   integer        :: bad_shared = 0   !< Reads of the shared buffer that were no whole value.
   integer        :: bad_status = 0   !< Sets that did not return FIG_OK.
endtype text_job

character(len=:), allocatable :: section !< The label of the next checks.

contains
   subroutine set_section(label)
   !< The label of the next lines' checks.
   character(len=*), intent(in) :: label !< Label.

   section = label
   endsubroutine set_section

   subroutine note(text)
   !< A line, checked under the current section's label.
   character(len=*), intent(in) :: text !< Text.

   call expect(section, text)
   endsubroutine note

   ! ---- the tasks ---------------------------------------------------------------------------------------------------

   recursive subroutine text_work(h, data)
   !< `iters` times: its own buffer set and read back (it must be the value set), the shared one set and read (it must
   !< be a whole value of some task's or the program's).
   type(task_handle_object), intent(inout) :: h    !< Handle.
   class(*),                 intent(inout) :: data !< A text_job.
   character(len=:), allocatable           :: v, r, f !< A value, a read, the value kept.
   integer                                 :: j    !< Iteration.

   select type (data)
   type is (text_job)
      do j = 1, data%iters
         if (h%cancelled()) return
         call value_of(data%k, j, v)
         if (text_set(data%own, v) /= 0_c_int) data%bad_status = data%bad_status + 1
         call text_get(data%own, r)
         call folded(v, f)
         if (r /= f) data%bad_own = data%bad_own + 1
         if (text_set(data%shared, v) /= 0_c_int) data%bad_status = data%bad_status + 1
         call text_get(data%shared, r)
         if (.not. valid_shared(r)) data%bad_shared = data%bad_shared + 1
      enddo
   endselect
   endsubroutine text_work

   recursive subroutine value_of(k, j, v)
   !< Value j of task k (0: the program): `k<k> j<jjjjj> n<nnn>`, CR LF, then n bytes of its fill (no internal I/O:
   !< tasks run it, and nvfortran's I/O is thread-safe with -mp only).
   integer,                       intent(in)  :: k !< Task.
   integer,                       intent(in)  :: j !< Iteration.
   character(len=:), allocatable, intent(out) :: v !< Value.
   integer                                    :: n !< Fill bytes.

   n = mod(j * 37 + k * 11, 500) + 1
   allocate(character(len=18 + n) :: v)
   v(1:1) = 'k'
   call digits(k, v(2:2))
   v(3:4) = ' j'
   call digits(j, v(5:9))
   v(10:11) = ' n'
   call digits(n, v(12:14))
   v(15:16) = achar(13) // achar(10)
   v(17:18) = '> '
   v(19:) = repeat(achar(iachar('a') + k), n)
   endsubroutine value_of

   recursive subroutine folded(v, f)
   !< A value as a set keeps it (its CR LF as LF). A subroutine, not a function: tasks call it, and gfortran keeps a
   !< deferred-length function result's length in static storage.
   character(len=*),              intent(in)  :: v !< Value.
   character(len=:), allocatable, intent(out) :: f !< Kept.

   f = v(1:14) // v(16:)
   endsubroutine folded

   recursive function valid_shared(r) result(ok)
   !< `r` is a whole value of some task or of the program, as kept.
   character(len=*), intent(in)  :: r  !< Read.
   logical                       :: ok !< Whole.
   character(len=:), allocatable :: v, f !< The value its header names, as kept.
   integer                       :: k, j !< Its task, iteration.

   ok = .false.
   if (len(r) < 17) return
   if (r(1:1) /= 'k') return
   k = number(r(2:2))
   j = number(r(5:9))
   if (k < 0 .or. j < 0) return
   call value_of(k, j, v)
   call folded(v, f)
   ok = r == f
   endfunction valid_shared

   recursive subroutine digits(i, s)
   !< `i` as decimal digits, zero-padded to the length of `s`.
   integer,          intent(in)  :: i !< Value (>= 0).
   character(len=*), intent(out) :: s !< Digits.
   integer                       :: m, p !< Remaining, place.

   m = i
   do p = len(s), 1, -1
      s(p:p) = achar(iachar('0') + mod(m, 10))
      m = m / 10
   enddo
   endsubroutine digits

   recursive function number(s) result(i)
   !< The decimal digits `s` as a value (-1: not all digits).
   character(len=*), intent(in) :: s !< Digits.
   integer                      :: i !< Value.
   integer                      :: p !< Place.

   i = 0
   do p = 1, len(s)
      if (s(p:p) < '0' .or. s(p:p) > '9') then
         i = -1
         return
      endif
      i = 10 * i + (iachar(s(p:p)) - iachar('0'))
   enddo
   endfunction number

   ! ---- hashes and text ---------------------------------------------------------------------------------------------

   function fnv_text(s) result(h)
   !< The FNV-1a hash of a text's bytes, as hex.
   character(len=*), intent(in)  :: s !< Text.
   character(len=:), allocatable :: h !< Hash.
   integer(int64)                :: hv !< Its value.
   integer(int64)                :: i  !< Byte.

   hv = int(z'CBF29CE484222325', int64)
   do i = 1_int64, len(s, kind=int64)
      hv = ieor(hv, int(iachar(s(i:i)), int64))
      hv = hv * 1099511628211_int64
   enddo
   h = hex(hv)
   endfunction fnv_text

   function itoa(i) result(s)
   !< An integer as text.
   integer(int64), intent(in)    :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=24)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   function hex(i) result(s)
   !< An integer's 64 bits as hex.
   integer(int64), intent(in)    :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(Z16.16)') i
   s = buf
   endfunction hex
endmodule figure_test_hub_text_paths_lib

program figure_test_hub_text_paths
!< figure_test_hub_text_paths, the hub's text buffers on the Fortran path (figure_hub_text), recorded.
!<
!< szaghi/figure#15 G3, the hub map's H4 (the text buffers' seam, src/paths/fortran/hub/figure_hub_text.F90), P27 (K12).
!< Once a side-by-side test of the C++ store (native/figure_native.cpp's `fig_text_*`, its field
!< `fig_widget_input_text_multiline`) and the Fortran one, their logs compared line by line; the C++ hub goes at P27,
!< so each line of the Fortran store's log is now checked against the value recorded from it where it equalled the
!< C++ store's (figure_test_expect, src/tests/data/sbs):
!<
!< 1. the store's operations, byte for byte (label `store`): handles given (from 1, never reused, a released, negative
!<    or unknown handle giving a new one), texts read back after sets with CRLF, lone CR, NUL bytes, every byte value,
!<    UTF-8, empty texts, 1 MiB, lengths and reads of unknown handles, releases; a text of 2 GiB refused with the hub's
!<    status and message (the handle made first);
!< 2. a lifecycle of the path's loop (`app%init_headless` to `destroy`, the frames through the seam figure_hub_loop),
!<    label `lifecycle`: the field without a context (no handle made), then typing past the capacity (the resize
!<    callback growing the text), Enter, a paste of 3000 bytes with UTF-8, undo and redo, a set while the field is
!<    edited (reloaded, the undo kept), select all, a read-only word-wrapped field set and then active, a field made by
!<    its draw with Tab input and Escape; per frame the edited flags and every text, the draw data
!<    (`expect_drawdata`, `lifecycle: frame`) and the frame's status;
!< 3. tasks (`os_task`) setting and reading their own texts and a shared one while frames draw the shared one active
!<    (not typed into: its reloads race the sets), label `tasks`: no torn read (every read a whole value), each task's
!<    last set kept; the failures counted (`tasks: failures`) and asserted 0.
use, intrinsic :: iso_c_binding, only : c_int
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object, figure_last_error, ig_begin, ig_end, ig_item_rect, ig_set_clipboard, ig_set_next_window, &
                   ImGuiWindowFlags_NoDecoration, task_object
use figure_cimgui_enums, only : ImGuiInputTextFlags_AllowTabInput, ImGuiInputTextFlags_ReadOnly, &
                                ImGuiInputTextFlags_WordWrap
use figure_hub_leaves, only : hub_error_set
use figure_hub_loop, only : loop_begin_frame, loop_end_frame
use figure_hub_text, only : text_get, text_input_multiline, text_length, text_release, text_set
use figure_testing, only : test_click, test_key, test_type
use figure_core_render, only : core_render_frame
use figure_render, only : render_frame
use figure_test_expect, only : expect, expect_done, expect_drawdata
use figure_test_hub_text_paths_lib, only : fnv_text, folded, hex, itoa, note, set_section, text_job, &
                                           text_work, valid_shared, value_of

implicit none
integer, parameter :: TASKS = 4           !< Tasks of script 3.
integer, parameter :: ITERS = 3000        !< Their sets of each buffer.
integer            :: bad                 !< Script 3's failures.

call set_section('store')
call store_ops()
call set_section('lifecycle')
call lifecycle()
call set_section('tasks')
call threads(bad)
call expect('tasks: failures', bad)
if (bad /= 0) write(output_unit, '(A,I0)') 'figure_test_hub_text_paths: tasks failures ', bad
call expect_done()
if (bad /= 0) error stop 1

contains
   ! ---- 1. the store ------------------------------------------------------------------------------------------------

   subroutine store_ops()
   !< The store's operations, every answer checked.
   integer(c_int)                :: a, b, c, d, e !< Handles.
   character(len=:), allocatable :: all_bytes, big, mib !< Every byte value; 2 GiB (untouched); 1 MiB.
   integer                       :: i     !< Byte.
   character(len=1), parameter   :: CR = achar(13), LF = achar(10), NUL = achar(0) !< Bytes.

   ! unknown handles
   call get_note(0_c_int)
   call get_note(-1_c_int)
   call get_note(7_c_int)
   call text_release(0_c_int)
   call text_release(99_c_int)
   ! sets: a new handle each from 0, a negative and an unknown one
   a = 0_c_int
   call set_note(a, 'abc')
   b = -3_c_int
   call set_note(b, 'line one' // CR // LF // 'line two' // CR // LF)
   c = 1000_c_int
   call set_note(c, '')
   call set_note(a, CR // LF // CR // CR // LF // LF // CR // 'x' // CR // CR // LF)
   call set_note(a, 'end' // CR)
   call set_note(a, CR)
   call set_note(a, 'ab' // NUL // 'cd')
   call set_note(a, NUL // 'hidden')
   call set_note(a, CR // NUL // LF)
   call set_note(a, 'caf' // achar(195) // achar(169) // ' ' // achar(226) // achar(134) // achar(146))
   allocate(character(len=255) :: all_bytes)
   do i = 1, 255
      all_bytes(i:i) = achar(i)
   enddo
   call set_note(b, all_bytes)
   call set_note(b, all_bytes(1:9) // CR // all_bytes(10:255))
   mib = repeat('0123456789abcdef' // CR // LF, 2**16)
   call set_note(c, mib)
   ! releases: a released handle is not given again
   call text_release(a)
   call get_note(a)
   call set_note(a, 'after release')
   d = 0_c_int
   call set_note(d, 'fresh')
   call text_release(d)
   call text_release(d)
   e = d
   call set_note(e, 'again')
   call get_note(b)
   call get_note(c)
   ! 2 GiB: refused after the handle is made, with the hub's message
   allocate(character(len=huge(0_c_int)) :: big)
   d = 0_c_int
   call big_note(d, big)
   call big_note(e, big)
   call get_note(e)
   deallocate(big)
   ! the store's state at the end
   call get_note(b)
   call get_note(c)
   call text_release(b)
   call text_release(c)
   call text_release(e)
   call get_note(b)
   endsubroutine store_ops

   subroutine set_note(id, text)
   !< A set, checked with its answer and the text read back.
   integer(c_int),   intent(inout) :: id   !< Handle.
   character(len=*), intent(in)    :: text !< Text.
   integer(c_int)                  :: st   !< Status.

   st = text_set(id, text)
   call note('set ' // itoa(int(id, int64)) // ' status ' // itoa(int(st, int64)))
   call get_note(id)
   endsubroutine set_note

   subroutine get_note(id)
   !< A handle's length and text, checked (the text's bytes up to 64, its hash beyond).
   integer(c_int), intent(in)    :: id   !< Handle.
   character(len=:), allocatable :: t    !< Text.
   integer                       :: i    !< Byte.
   character(len=:), allocatable :: s    !< Line.

   call text_get(id, t)
   s = 'get ' // itoa(int(id, int64)) // ' length ' // itoa(text_length(id)) // ' read ' // &
       itoa(len(t, kind=int64)) // ' hash ' // fnv_text(t) // ' bytes'
   do i = 1, min(len(t), 64)
      s = s // ' ' // itoa(int(iachar(t(i:i)), int64))
   enddo
   call note(s)
   endsubroutine get_note

   subroutine big_note(id, big)
   !< A set of 2 GiB, checked with its status and message.
   integer(c_int),   intent(inout) :: id   !< Handle.
   character(len=*), intent(in)    :: big  !< Text.
   integer(c_int)                  :: st   !< Status.

   call hub_error_set('')
   st = text_set(id, big)
   call note('big set ' // itoa(int(id, int64)) // ' status ' // itoa(int(st, int64)) // ' message ' // &
             figure_last_error())
   endsubroutine big_note

   ! ---- 2. the lifecycle --------------------------------------------------------------------------------------------

   subroutine lifecycle()
   !< The fields from `init_headless` to `destroy`: typing past the capacity, paste, undo, a set while edited, a
   !< read-only field, a field made by its draw; per frame the draw hash, the edited flags, the texts.
   type(app_object)              :: app      !< Application.
   integer(c_int)                :: ids(3)   !< The fields' buffers.
   real(real64)                  :: rect(4, 3) !< Their rectangles.
   integer(c_int)                :: st       !< Status.
   character(len=:), allocatable :: clip     !< The clipboard's text.
   integer                       :: k        !< Chunk.

   ids = 0_c_int
   if (text_input_multiline(ids(3), '##fresh', 300.0_real64, 60.0_real64, 0_c_int)) &
      call note('edited without a context')
   call note('no context: handle ' // itoa(int(ids(3), int64)))
   st = text_set(ids(1), 'first line' // achar(13) // achar(10) // 'second line')
   st = text_set(ids(2), 'log: 0')
   call app%init_headless(900_int32, 600_int32)
   if (.not. app%next_frame()) error stop 'figure_test_hub_text_paths: no first frame'
   call draw(ids, rect)
   call frames(ids, rect, 2)
   ! the field activated at the end of its text, then typing past its capacity
   call test_click(rect(3, 1) - 12.0_real64, rect(4, 1) - 12.0_real64)
   call frames(ids, rect, 5)
   do k = 1, 4
      call test_type(repeat('abcdefghij', 2 + k))
      call frames(ids, rect, 1)
   enddo
   call test_key('enter')
   call test_type('third ' // achar(195) // achar(169))
   call frames(ids, rect, 2)
   ! a paste of 3000 bytes
   clip = repeat('pasted ' // achar(226) // achar(134) // achar(146) // ' text' // achar(10), 200)
   call ig_set_clipboard(clip(1:3000))
   call chord('v')
   call frames(ids, rect, 2)
   ! undo twice, redo once
   call chord('z')
   call frames(ids, rect, 1)
   call chord('z')
   call frames(ids, rect, 1)
   call chord('y')
   call frames(ids, rect, 2)
   ! a set while the field is edited: reloaded, its undo kept
   st = text_set(ids(1), 'replaced while edited' // achar(10) // 'line 2')
   call note('set while edited status ' // itoa(int(st, int64)))
   call frames(ids, rect, 2)
   call test_type('XYZ')
   call frames(ids, rect, 2)
   call chord('z')
   call frames(ids, rect, 2)
   ! select all, typed over, three backspaces
   call chord('a')
   call test_type('all')
   call frames(ids, rect, 2)
   do k = 1, 3
      call test_key('backspace')
   enddo
   call frames(ids, rect, 2)
   ! the read-only field: set while idle, then active (not set while active: Dear ImGui's reload of an active
   ! read-only field reads its state's text, which read-only mode never fills; B keeps that behaviour)
   st = text_set(ids(2), 'log: idle' // achar(10) // repeat('word ', 60))
   call frames(ids, rect, 2)
   call test_click(0.5_real64 * (rect(1, 2) + rect(3, 2)), 0.5_real64 * (rect(2, 2) + rect(4, 2)))
   call frames(ids, rect, 5)
   call test_key('end')
   call frames(ids, rect, 3)
   ! the field made by its draw: Tab input, then Escape
   call test_click(0.5_real64 * (rect(1, 3) + rect(3, 3)), 0.5_real64 * (rect(2, 3) + rect(4, 3)))
   call frames(ids, rect, 5)
   call test_type('tab')
   call test_key('tab')
   call test_type('here')
   call frames(ids, rect, 2)
   call test_key('escape')
   call frames(ids, rect, 2)
   ! the first field emptied and given one long line (scrolled)
   call test_click(rect(1, 1) + 20.0_real64, rect(2, 1) + 12.0_real64)
   call frames(ids, rect, 5)
   call chord('a')
   call test_key('delete')
   call frames(ids, rect, 2)
   call test_type(repeat('0123456789', 60))
   call frames(ids, rect, 3)
   call app%destroy()
   ! the texts outlive the context; released
   call texts_note(ids)
   do k = 1, 3
      call text_release(ids(k))
   enddo
   call texts_note(ids)
   endsubroutine lifecycle

   subroutine draw(ids, rect)
   !< The window and its three fields; their rectangles.
   integer(c_int), intent(inout) :: ids(3)    !< The fields' buffers.
   real(real64),   intent(out)   :: rect(4, 3) !< Their rectangles.
   logical                       :: e(3)      !< Edited.

   e = .false.
   rect = 0.0_real64
   call ig_set_next_window(0.0_real64, 0.0_real64, 900.0_real64, 600.0_real64, always=.true.)
   if (ig_begin('texts', flags=ImGuiWindowFlags_NoDecoration)) then
      e(1) = text_input_multiline(ids(1), '##notes', 600.0_real64, 160.0_real64, 0_c_int)
      call ig_item_rect(rect(1, 1), rect(2, 1), rect(3, 1), rect(4, 1))
      e(2) = text_input_multiline(ids(2), 'Log', 0.0_real64, 80.0_real64, &
                                  ior(ImGuiInputTextFlags_ReadOnly, ImGuiInputTextFlags_WordWrap))
      call ig_item_rect(rect(1, 2), rect(2, 2), rect(3, 2), rect(4, 2))
      e(3) = text_input_multiline(ids(3), '##fresh', 300.0_real64, 60.0_real64, ImGuiInputTextFlags_AllowTabInput)
      call ig_item_rect(rect(1, 3), rect(2, 3), rect(3, 3), rect(4, 3))
   endif
   call ig_end()
   call note('edited ' // merge('T', 'F', e(1)) // merge('T', 'F', e(2)) // merge('T', 'F', e(3)))
   endsubroutine draw

   subroutine frames(ids, rect, n)
   !< `n` frames: each ended (its draw data hashed, the texts checked), the next begun and drawn.
   integer(c_int), intent(inout) :: ids(3)    !< The fields' buffers.
   real(real64),   intent(inout) :: rect(4, 3) !< Their rectangles.
   integer,        intent(in)    :: n         !< Frames.
   integer                       :: k         !< Frame.
   integer(c_int)                :: st, running !< Status, the loop runs.
   type(render_frame), save      :: fr        !< The frame's draw data.

   do k = 1, n
      st = loop_end_frame()
      call core_render_frame(fr)
      call expect_drawdata('lifecycle: frame', fr)
      call expect('lifecycle: frame status', int(st, int32))
      call texts_note(ids)
      st = loop_begin_frame(running)
      call draw(ids, rect)
   enddo
   endsubroutine frames

   subroutine texts_note(ids)
   !< The fields' handles, lengths and texts' hashes.
   integer(c_int), intent(in)    :: ids(3) !< The fields' buffers.
   character(len=:), allocatable :: t      !< A text.
   character(len=:), allocatable :: s      !< Line.
   integer                       :: k      !< Field.

   s = 'texts'
   do k = 1, 3
      call text_get(ids(k), t)
      s = s // ' ' // itoa(int(ids(k), int64)) // ':' // itoa(text_length(ids(k))) // ':' // fnv_text(t)
   enddo
   call note(s)
   endsubroutine texts_note

   subroutine chord(key)
   !< The platform's shortcut key held while `key` is pressed.
   character(len=*), intent(in) :: key !< Key.

   call test_key('shortcut', down=.true.)
   call test_key(key)
   call test_key('shortcut', down=.false.)
   endsubroutine chord

   ! ---- 3. the tasks ------------------------------------------------------------------------------------------------

   subroutine threads(bad)
   !< Tasks setting and reading texts while frames draw the shared one, active; the program sets it too.
   integer, intent(out)          :: bad      !< Failures.
   type(app_object)              :: app      !< Application.
   type(task_object)             :: t(TASKS) !< Tasks.
   integer(c_int)                :: own(TASKS) !< Their buffers.
   integer(c_int)                :: shared   !< The shared one.
   integer(c_int)                :: st, running !< Status, the loop runs.
   class(*), allocatable         :: data     !< A task's result.
   character(len=:), allocatable :: v, r, kept !< A value, a read, the value kept.
   real(real64)                  :: rect(4)  !< The shared field.
   integer                       :: k, f, reads, frames_drawn !< Task, frame, the program's reads, frames.
   integer(int32)                :: stat     !< Status.

   bad = 0
   reads = 0
   frames_drawn = 0
   own = 0_c_int
   shared = 0_c_int
   call value_of(0, 0, v)
   st = text_set(shared, v)
   do k = 1, TASKS
      st = text_set(own(k), '')
   enddo
   call app%init_headless(700_int32, 400_int32)
   if (.not. app%next_frame()) error stop 'figure_test_hub_text_paths: no first frame'
   call shared_field(shared, rect)
   ! the shared field active (a click), then the tasks
   call test_click(0.5_real64 * (rect(1) + rect(3)), 0.5_real64 * (rect(2) + rect(4)))
   do f = 1, 5
      st = loop_end_frame()
      st = loop_begin_frame(running)
      call shared_field(shared, rect)
   enddo
   do k = 1, TASKS
      call t(k)%start(text_work, text_job(k=k, own=own(k), shared=shared, iters=ITERS), stat)
      if (stat /= 0_int32) bad = bad + 1
   enddo
   f = 0
   do
      f = f + 1
      st = loop_end_frame()
      st = loop_begin_frame(running)
      call shared_field(shared, rect)
      frames_drawn = frames_drawn + 1
      if (mod(f, 3) == 0) then ! the program sets it too
         call value_of(0, f, v)
         st = text_set(shared, v)
      endif
      call text_get(shared, r)
      reads = reads + 1
      if (.not. valid_shared(r)) bad = bad + 1
      if (all([(t(k)%done(), k=1, TASKS)])) exit
   enddo
   do k = 1, TASKS
      call t(k)%result(data, stat)
      if (stat /= 0_int32) bad = bad + 1
      select type (data)
      type is (text_job)
         bad = bad + data%bad_own + data%bad_shared + data%bad_status
         call note('task ' // itoa(int(k, int64)) // ' bad own ' // itoa(int(data%bad_own, int64)) // ' shared ' // &
                   itoa(int(data%bad_shared, int64)) // ' status ' // itoa(int(data%bad_status, int64)))
      class default
         bad = bad + 1
      endselect
      call text_get(own(k), r) ! its last set kept
      call value_of(k, ITERS, v)
      call folded(v, kept)
      if (r /= kept) bad = bad + 1
      call note('task ' // itoa(int(k, int64)) // ' last ' // fnv_text(r))
   enddo
   call text_get(shared, r)
   if (.not. valid_shared(r)) bad = bad + 1
   call note('shared whole ' // merge('T', 'F', valid_shared(r)))
   call app%destroy()
   do k = 1, TASKS
      call text_release(own(k))
   enddo
   call text_release(shared)
   write(output_unit, '(A,I0,A,I0,A,I0)') 'tasks: frames ', frames_drawn, ', reads ', reads, ', failures ', bad
   endsubroutine threads

   subroutine shared_field(shared, rect)
   !< The window with the shared field (editable, never typed into: only the sets change it; not read-only, whose
   !< reload while active is not supported).
   integer(c_int), intent(inout) :: shared  !< Its buffer.
   real(real64),   intent(out)   :: rect(4) !< Its rectangle.

   rect = 0.0_real64
   call ig_set_next_window(0.0_real64, 0.0_real64, 700.0_real64, 400.0_real64, always=.true.)
   if (ig_begin('tasks', flags=ImGuiWindowFlags_NoDecoration)) then
      if (text_input_multiline(shared, '##shared', 600.0_real64, 300.0_real64, 0_c_int)) call note('shared edited')
      call ig_item_rect(rect(1), rect(2), rect(3), rect(4))
   endif
   call ig_end()
   endsubroutine shared_field
endprogram figure_test_hub_text_paths
