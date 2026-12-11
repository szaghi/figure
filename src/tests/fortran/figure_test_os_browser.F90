!< figure_test_os_browser_frames, the draw data of the frames of figure_test_os_browser, kept and compared.
module figure_test_os_browser_frames
!< figure_test_os_browser_frames, the draw data of the frames of figure_test_os_browser, kept and compared.
!<
!< The frame hook (fig_set_frame_hook: after each headless frame's Render, while Dear ImGui's draw data are valid)
!< copies every draw list of the frame: each vertex (position, UV, colour) as its bits, each index, each command (clip
!< rectangle's bits, texture, offsets, element count). The first phase (the C++ browser) keeps its frames; the second
!< (the Fortran browser) compares each of its frames with the first phase's frame of the same number, to the bit.
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_float, c_int, c_int16_t, c_int32_t, c_ptr
use, intrinsic :: iso_fortran_env, only : error_unit, int32
use figure_cimgui, only : igGetDrawData

implicit none
private
public :: frames_reset, frame_hook, phase, nframes, mismatches, compared

type, bind(C) :: draw_data_head
   !< ImDrawData's first members (imgui.h, 1.93): the totals and the lists.
   integer(c_int32_t) :: valid_pad(2)  !< Valid and padding.
   integer(c_int)     :: total_idx     !< TotalIdxCount.
   integer(c_int)     :: total_vtx     !< TotalVtxCount.
   integer(c_int)     :: lists_size    !< CmdLists.Size.
   integer(c_int)     :: lists_cap     !< CmdLists.Capacity.
   type(c_ptr)        :: lists_data    !< CmdLists.Data.
endtype draw_data_head

type, bind(C) :: list_head
   !< ImDrawList's first members: its three buffers.
   integer(c_int) :: cmd_size, cmd_capacity !< CmdBuffer.
   type(c_ptr)    :: cmd_data               !< ...
   integer(c_int) :: idx_size, idx_capacity !< IdxBuffer.
   type(c_ptr)    :: idx_data               !< ...
   integer(c_int) :: vtx_size, vtx_capacity !< VtxBuffer.
   type(c_ptr)    :: vtx_data               !< ...
endtype list_head

type :: frame_t
   !< A frame's draw data, as words.
   integer(c_int32_t), allocatable :: w(:) !< Lists, commands, vertices and indices, in order.
endtype frame_t

integer(int32), parameter :: MAXFRAMES = 1000 !< Frames kept.
type(frame_t), save       :: kept(MAXFRAMES)  !< The first phase's frames.
integer(int32), save      :: phase = 0        !< 0 none, 1 recording (C++), 2 comparing (Fortran).
integer(int32), save      :: nframes = 0      !< Frames of the phase.
integer(int32), save      :: mismatches = 0   !< Frames that differ.
integer(int32), save      :: compared = 0     !< Frames compared.

contains
   subroutine frames_reset(p)
   !< Start phase `p`.
   integer(int32), intent(in) :: p !< Phase.

   phase = p
   nframes = 0
   endsubroutine frames_reset

   subroutine frame_hook(width, height, clear) bind(C, name='figure_test_os_browser_frame_hook')
   !< After Render: the frame's draw data kept (phase 1) or compared (phase 2).
   integer(c_int), value      :: width    !< Picture's width (not used).
   integer(c_int), value      :: height   !< Picture's height (not used).
   real(c_float),  intent(in) :: clear(3) !< Clear colour (not used).
   type(frame_t)              :: f        !< This frame.
   integer(int32)             :: k        !< First word that differs.

   if (phase == 0 .or. width < 0 .or. height < 0 .or. clear(1) < -1.0) return
   call snapshot(f)
   nframes = nframes + 1
   if (nframes > MAXFRAMES) return
   if (phase == 1) then
      call move_alloc(f%w, kept(nframes)%w)
      return
   endif
   compared = compared + 1
   if (size(f%w) == size(kept(nframes)%w)) then
      if (all(f%w == kept(nframes)%w)) return
   endif
   mismatches = mismatches + 1
   do k = 1, min(size(f%w), size(kept(nframes)%w))
      if (f%w(k) /= kept(nframes)%w(k)) exit
   enddo
   if (mismatches <= 5) write(error_unit, '(A,I0,A,I0,A,I0,A,I0)') 'frame ', nframes, ': words C++ ', &
                                                                   size(kept(nframes)%w), ', Fortran ', size(f%w), &
                                                                   ', first difference at ', k
   endsubroutine frame_hook

   subroutine snapshot(f)
   !< Every draw list of the frame, as words.
   type(frame_t), intent(out)       :: f      !< The frame.
   type(draw_data_head), pointer    :: dd     !< Draw data.
   type(c_ptr), pointer             :: lists(:) !< Its lists.
   type(list_head), pointer         :: h      !< A list.
   integer(c_int32_t), pointer      :: cw(:), vw(:) !< Its commands and vertices, as words.
   integer(c_int16_t), pointer      :: iw(:)  !< Its indices.
   integer(int32)                   :: n, l, c, k !< Words, list, command, word.

   allocate(f%w(0))
   if (.not. c_associated(igGetDrawData())) return
   call c_f_pointer(igGetDrawData(), dd)
   if (dd%lists_size <= 0) return
   call c_f_pointer(dd%lists_data, lists, [dd%lists_size])
   n = 1
   do l = 1, dd%lists_size
      call c_f_pointer(lists(l), h)
      n = n + 3 + 13 * h%cmd_size + 5 * h%vtx_size + h%idx_size
   enddo
   deallocate(f%w)
   allocate(f%w(n))
   f%w(1) = dd%lists_size
   n = 1
   do l = 1, dd%lists_size
      call c_f_pointer(lists(l), h)
      f%w(n + 1:n + 3) = [h%cmd_size, h%vtx_size, h%idx_size]
      n = n + 3
      if (h%cmd_size > 0) then
         call c_f_pointer(h%cmd_data, cw, [18 * h%cmd_size]) ! ImDrawCmd: 72 bytes
         do c = 0, h%cmd_size - 1
            f%w(n + 1:n + 4) = cw(18 * c + 1:18 * c + 4)    ! ClipRect
            f%w(n + 5:n + 8) = cw(18 * c + 5:18 * c + 8)    ! TexRef (data, id)
            f%w(n + 9:n + 11) = cw(18 * c + 9:18 * c + 11)  ! VtxOffset, IdxOffset, ElemCount
            f%w(n + 12:n + 13) = cw(18 * c + 13:18 * c + 14) ! UserCallback
            n = n + 13
         enddo
      endif
      if (h%vtx_size > 0) then
         call c_f_pointer(h%vtx_data, vw, [5 * h%vtx_size])
         f%w(n + 1:n + 5 * h%vtx_size) = vw
         n = n + 5 * h%vtx_size
      endif
      if (h%idx_size > 0) then
         call c_f_pointer(h%idx_data, iw, [h%idx_size])
         do k = 1, h%idx_size
            f%w(n + k) = int(iw(k), c_int32_t)
         enddo
         n = n + h%idx_size
      endif
   enddo
   endsubroutine snapshot
endmodule figure_test_os_browser_frames

!< figure_test_os_browser, the Fortran path's file browser side by side with the native layer's C++ browser.
program figure_test_os_browser
!< figure_test_os_browser, the Fortran path's file browser side by side with the native layer's C++ browser.
!<
!< szaghi/figure#15 P25. The same scripted session runs twice in one headless program on the same folder (written by
!< the test, its times set): first on the C++ browser (fig_file_browser, native/figure_files.cpp), then on the
!< Fortran path's (os_file_browser, src/paths/fortran/browser/), each driven by clicks, keys and typed text at the
!< parts each one reports. Every frame of the second run is compared with the frame of the first run of the same
!< number, to the bit: every draw list's commands, vertices and indices (the pictures follow). The script: open a
!< save browser with two filters; sort by size; show the hidden files; a place's tooltip; the other filter; a folder
!< entered by a double-click and left by the parent button; the new folder row with an existing name (its error); a
!< save over an existing file asked and kept; the path field completed by Tab and entered by Enter; cancel. The
!< browsers' texts (`_get`) are compared too. The program runs on the hub's C++ loop (figure_hub_loop_ref's
!< `ref_app_init_headless`), the loop that draws the C++ browser (`fig_file_browser_draw`) as well as the Fortran one
!< (through the hub's hooks).
use, intrinsic :: iso_c_binding, only : c_char, c_float, c_funloc, c_int, c_null_funptr
use, intrinsic :: iso_fortran_env, only : error_unit, int32, output_unit, real64
use figure, only : app_object, figure_make_folder, figure_remove, figure_set_file_time, FIG_OK
use figure_c_native, only : fig_file_browser, fig_file_browser_get, fig_file_browser_rect, fig_file_browser_settings, &
                            fig_set_frame_hook
use figure_hub_loop_ref, only : ref_app_init_headless
use figure_os_browser, only : os_file_browser, os_file_browser_get, os_file_browser_rect, os_file_browser_settings
use figure_testing, only : test_click, test_key, test_mouse_move, test_type
use figure_test_os_browser_frames, only : compared, frame_hook, frames_reset, mismatches, nframes

implicit none
character(len=*), parameter   :: BASE = 'figure_test_os_browser.tmp' !< The folder written.
character(len=*), parameter   :: FILTERS = 'Input files|inp'//achar(10)//'All files|*' !< Two filters.
type(app_object)              :: app            !< Application (headless).
logical                       :: test_passed(4) !< Outcomes.
character(len=:), allocatable :: texts(:, :)    !< The browsers' texts at the end of each step: C++, Fortran.
integer(int32)                :: nsteps(2)      !< Steps recorded by each run.
integer(int32)                :: s              !< Status.
integer(int32)                :: frames_cpp     !< The C++ run's frames.
integer(int32)                :: frames_fortran !< The Fortran run's frames.
character(len=8)              :: verbose        !< FIGURE_TEST_VERBOSE: every step's texts printed.
logical                       :: fortran        !< The run on the Fortran browser.

test_passed = .false.
allocate(character(len=512) :: texts(40, 2))
texts = ''
nsteps = 0
call cleanup()
call make_tree()
if (ref_app_init_headless(1000_c_int, 700_c_int) /= FIG_OK) error stop 'figure_test_os_browser: no init'
s = fig_file_browser_settings('', 0_c_int)   ! the recent folders in memory only
s = os_file_browser_settings('', 0_c_int)
s = fig_set_frame_hook(c_funloc(frame_hook))
call frames(3)
fortran = .false.
call session(1, frames_cpp)
fortran = .true.
call session(2, frames_fortran)
s = fig_set_frame_hook(c_null_funptr)
call app%destroy()
call cleanup()

test_passed(1) = frames_cpp > 100 .and. frames_fortran == frames_cpp
test_passed(2) = compared == frames_cpp .and. mismatches == 0
test_passed(3) = nsteps(1) == nsteps(2) .and. nsteps(1) > 10
test_passed(4) = all(texts(:, 1) == texts(:, 2))
call get_environment_variable('FIGURE_TEST_VERBOSE', verbose)
if (.not. test_passed(4) .or. len_trim(verbose) > 0) call report_texts(len_trim(verbose) > 0)
write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_os_browser: frames ', frames_cpp, ' compared ', compared, &
                                       ' differing ', mismatches
write(output_unit, '(A,*(L2))') 'figure_test_os_browser checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine session(p, nf)
   !< The scripted session on one browser (p 1: the C++, 2: the Fortran).
   integer(int32), intent(in)  :: p  !< Phase.
   integer(int32), intent(out) :: nf !< Its frames.
   integer(c_int)             :: st !< Status.

   call test_mouse_move(5.0_real64, 5.0_real64)  ! the same start for both runs
   call frames(4)
   call frames_reset(p)
   if (p == 1) then
      st = fig_file_browser(1_c_int, 'cside', 5_c_int, FILTERS, len(FILTERS, c_int), BASE, len(BASE, c_int))
   else
      st = os_file_browser(1_c_int, 'fside', 5_c_int, FILTERS, len(FILTERS, c_int), BASE, len(BASE, c_int))
   endif
   if (st /= 0_c_int) write(error_unit, '(A,I0)') 'open: status ', st
   call frames(3)
   call step()
   call click('sort:size')
   call step()
   call click('sort:size')                       ! descending
   call step()
   call click('hidden')
   call step()
   call hover('place:home', 40)                  ! its tooltip
   call step()
   call click('filter')
   call click('filter:2')
   call step()
   call double_click('entry:alpha')
   call step()
   call click('parent')
   call step()
   call click('new folder')
   call click('new folder name')
   call test_type('alpha')
   call frames(12)                               ! the typed input applied
   call click('create')                          ! already there: the error
   call step()
   call click('name')
   call test_key('end')
   call test_type('a.inp')
   call test_key('enter')
   call frames(16)
   call step()
   call click('keep')                            ! asked first: kept
   call step()
   call click('path')
   call test_key('end')
   call test_type('/su')
   call test_key('tab')
   call frames(16)
   call step()
   call test_key('enter')
   call frames(8)
   call step()
   call click('entry:deep.inp')
   call step()
   call click('cancel')
   call step()
   call frames(4)
   nf = nframes
   call frames_reset(0)
   endsubroutine session

   subroutine step()
   !< The browser's texts now, for the run's record.
   integer(int32)                :: k, n       !< Query, step.
   character(len=:), allocatable :: line       !< The texts.
   character(len=:), allocatable :: t          !< One text.
   integer(c_int)                :: count, i   !< List length, entry.

   k = 1
   if (fortran) k = 2
   nsteps(k) = nsteps(k) + 1
   n = nsteps(k)
   if (n > size(texts, 1)) return
   line = ''
   do i = 0_c_int, 6_c_int
      if (i == 5_c_int) cycle
      t = get(i, 1_c_int, count)
      line = line//'|'//t
   enddo
   t = get(1_c_int, 1_c_int, count)
   do i = 2_c_int, count
      line = line//'|'//get(1_c_int, i, count)
   enddo
   texts(n, k) = line
   endsubroutine step

   function get(what, idx, count) result(t)
   !< A text of the run's browser.
   integer(c_int), intent(in)    :: what  !< Query.
   integer(c_int), intent(in)    :: idx   !< Index.
   integer(c_int), intent(out)   :: count !< List's length.
   character(len=:), allocatable :: t     !< Text.
   character(kind=c_char, len=1024) :: buf !< Buffer.
   integer(c_int)                :: l, st !< Length, status.

   if (fortran) then
      st = os_file_browser_get(what, idx, buf, len(buf, c_int), l, count)
   else
      st = fig_file_browser_get(what, idx, buf, len(buf, c_int), l, count)
   endif
   t = buf(1:min(l, len(buf, c_int)))
   if (st /= 0_c_int) t = '?'
   endfunction get

   subroutine rect(part, r, found)
   !< A part of the run's browser.
   character(len=*), intent(in)  :: part  !< Part.
   real(real64),     intent(out) :: r(4)  !< Its rectangle.
   logical,          intent(out) :: found !< Drawn.
   real(c_float)                 :: rf(4) !< ... single precision.
   integer(c_int)                :: f, st !< Found, status.

   if (fortran) then
      st = os_file_browser_rect(part, len(part, c_int), rf, f)
   else
      st = fig_file_browser_rect(part, len(part, c_int), rf, f)
   endif
   found = f == 1_c_int
   r = real(rf, real64)
   if (.not. found) write(error_unit, '(A)') 'figure_test_os_browser: not drawn: '//part
   endsubroutine rect

   subroutine click(part)
   !< A click on a part of the browser, as drawn in the last frame.
   character(len=*), intent(in) :: part  !< Part.
   real(real64)                 :: r(4)  !< Its rectangle.
   logical                      :: found !< It was drawn.

   call rect(part, r, found)
   if (.not. found) return
   call test_click(0.5_real64 * (r(1) + r(3)), 0.5_real64 * (r(2) + r(4)))
   call frames(6)
   endsubroutine click

   subroutine double_click(part)
   !< A double-click on a part of the browser.
   character(len=*), intent(in) :: part  !< Part.
   real(real64)                 :: r(4)  !< Its rectangle.
   logical                      :: found !< It was drawn.

   call rect(part, r, found)
   if (.not. found) return
   call test_click(0.5_real64 * (r(1) + r(3)), 0.5_real64 * (r(2) + r(4)))
   call test_click(0.5_real64 * (r(1) + r(3)), 0.5_real64 * (r(2) + r(4)))
   call frames(10)
   endsubroutine double_click

   subroutine hover(part, n)
   !< The pointer resting on a part for `n` frames.
   character(len=*), intent(in) :: part  !< Part.
   integer,          intent(in) :: n     !< Frames.
   real(real64)                 :: r(4)  !< Its rectangle.
   logical                      :: found !< It was drawn.

   call rect(part, r, found)
   if (.not. found) return
   call test_mouse_move(0.5_real64 * (r(1) + r(3)), 0.5_real64 * (r(2) + r(4)))
   call frames(n)
   endsubroutine hover

   subroutine frames(n)
   !< Draw `n` frames.
   integer, intent(in) :: n !< Frames.
   integer             :: i !< Frame.

   do i = 1, n
      if (.not. app%next_frame()) exit
   enddo
   endsubroutine frames

   subroutine make_tree()
   !< The folder: three folders (one with a file), files of known sizes, a hidden one; every time set.
   call figure_make_folder(BASE//'/alpha')
   call figure_make_folder(BASE//'/sub folder')
   call figure_make_folder(BASE//'/zeta')
   call write_file(BASE//'/a.inp', 100)
   call write_file(BASE//'/b.dat', 3000)
   call write_file(BASE//'/c.inp', 1572864)
   call write_file(BASE//'/.hidden.inp', 10)
   call write_file(BASE//'/sub folder/deep.inp', 20)
   call figure_set_file_time(BASE//'/a.inp', '2026-10-15 09:10')
   call figure_set_file_time(BASE//'/b.dat', '2026-01-02 23:59:42')
   call figure_set_file_time(BASE//'/c.inp', '2025-07-04 12:00')
   call figure_set_file_time(BASE//'/.hidden.inp', '2024-02-29 08:00')
   call figure_set_file_time(BASE//'/sub folder/deep.inp', '2026-03-29 03:30')
   call figure_set_file_time(BASE//'/sub folder', '2026-11-30 18:45')
   call figure_set_file_time(BASE//'/alpha', '2026-11-01 01:30')
   call figure_set_file_time(BASE//'/zeta', '2020-12-31 23:59')
   endsubroutine make_tree

   subroutine write_file(path, n)
   !< A file of `n` bytes.
   character(len=*), intent(in) :: path !< File.
   integer,          intent(in) :: n    !< Bytes.
   integer                      :: u    !< Unit.

   open(newunit=u, file=path, access='stream', status='replace', action='write')
   if (n > 0) write(u) repeat('x', n)
   close(u)
   endsubroutine write_file

   subroutine cleanup()
   !< The folder removed.
   integer(int32) :: st !< Status.

   call figure_remove(BASE, recursive=.true., stat=st)
   if (st /= FIG_OK) write(error_unit, '(A)') 'figure_test_os_browser: cleanup failed'
   endsubroutine cleanup

   subroutine report_texts(all_steps)
   !< The steps whose texts differ (every step with `all_steps`).
   logical, intent(in) :: all_steps !< Every step.
   integer(int32)      :: k         !< Step.

   do k = 1, min(nsteps(1), size(texts, 1))
      if (texts(k, 1) == texts(k, 2) .and. .not. all_steps) cycle
      write(error_unit, '(A,I0)') 'texts differ at step ', k
      write(error_unit, '(A)') '  C++:     '//trim(texts(k, 1))
      write(error_unit, '(A)') '  Fortran: '//trim(texts(k, 2))
   enddo
   endsubroutine report_texts
endprogram figure_test_os_browser
