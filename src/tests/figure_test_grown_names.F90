!< figure_test_grown_names, names kept in growing tables: the file browser's entries and the tab bars' names.
program figure_test_grown_names
!< figure_test_grown_names, names kept in growing tables: the file browser's entries and the tab bars' names.
!<
!< szaghi/figure#21 F1. nvfortran (26.9, 26.11) loses the length of a deferred-length string moved by `move_alloc`
!< when its allocation had a type-spec (#4 N20): the browser's entry names were moved so when its table grew (more
!< than 16 entries), the tab bars' name buffers when the bars' table grew (more than 8 bars). Checked: a folder of 40
!< files is listed by the browser with every name right; 12 tab bars, each with two tabs, are drawn for 4 frames
!< (the stale buffer made the next name's append loop for ever: the runner's timeout fails the test).
use, intrinsic :: iso_c_binding, only : c_char, c_int
use, intrinsic :: iso_fortran_env, only : error_unit, int32, output_unit, real64
use figure, only : app_object, figure_make_folder, figure_remove, FIG_OK, ig_begin, ig_begin_tab, ig_begin_tab_bar, &
                   ig_end, ig_end_tab, ig_end_tab_bar, ig_set_next_window
use figure_os_browser, only : os_file_browser, os_file_browser_get

implicit none
character(len=*), parameter :: BASE = 'figure_test_grown_names.tmp' !< The folder written (in the working directory).
character(len=*), parameter :: FILTERS = 'All files|*'               !< One filter.
integer,          parameter :: NFILES = 40                           !< Files in it (the table grows at 16 and 32).
integer(int32),   parameter :: NBARS = 12_int32                      !< Tab bars (their table grows at 8).
type(app_object)            :: app                                   !< Application (headless).
logical                     :: test_passed(3)                        !< Per-check outcome.
integer(int32)              :: s                                     !< Status.

test_passed = .false.
call cleanup()
call make_folder()
call app%init_headless(800_int32, 600_int32, stat=s)
if (s /= FIG_OK) error stop 'figure_test_grown_names: no init'
call browse(test_passed(1:2))
call tab_bars(test_passed(3))
call cleanup()
write(output_unit, '(A,3L2)') 'figure_test_grown_names checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine browse(ok)
   !< The browser on the folder: 40 entries (1), each a file's name, all different (2).
   logical, intent(out) :: ok(2)      !< Checks.
   logical              :: seen(NFILES) !< Files listed.
   character(len=:), allocatable :: t !< An entry.
   integer(c_int)       :: count, i, st !< Entries, entry, status.
   integer              :: k            !< File.

   st = os_file_browser(0_c_int, 'grown', 5_c_int, FILTERS, len(FILTERS, c_int), BASE, len(BASE, c_int))
   if (st /= 0_c_int) write(error_unit, '(A,I0)') 'figure_test_grown_names: open, status ', st
   call frames(3)
   t = get(1_c_int, 1_c_int, count)
   ok(1) = count == NFILES
   if (.not. ok(1)) write(error_unit, '(A,I0,A,I0)') 'figure_test_grown_names: entries ', count, ', expected ', NFILES
   seen = .false.
   ok(2) = .true.
   do i = 1_c_int, count
      t = get(1_c_int, i, count)
      k = file_index(t)
      if (k == 0) then
         write(error_unit, '(A,I0,3A)') 'figure_test_grown_names: entry ', i, ' is [', t, ']'
         ok(2) = .false.
      elseif (seen(k)) then
         ok(2) = .false.
      else
         seen(k) = .true.
      endif
   enddo
   ok(2) = ok(2) .and. all(seen)
   endsubroutine browse

   subroutine tab_bars(ok)
   !< NBARS bars of two tabs each, 4 frames: the program gets to the end (a stale buffer loops for ever).
   logical, intent(out) :: ok    !< Check.
   integer(int32)       :: f, b  !< Frame, bar.
   character(len=16)    :: id    !< A bar's id.

   do f = 1_int32, 4_int32
      if (.not. app%next_frame()) exit
      call ig_set_next_window(10.0_real64, 10.0_real64, 700.0_real64, 560.0_real64, always=.true.)
      if (ig_begin('bars')) then
         do b = 1_int32, NBARS
            write(id, '(A,I0)') 'bar', b
            if (ig_begin_tab_bar(trim(id))) then
               if (ig_begin_tab('first tab of '//trim(id))) call ig_end_tab()
               if (ig_begin_tab('second tab of '//trim(id))) call ig_end_tab()
               call ig_end_tab_bar()
            endif
         enddo
      endif
      call ig_end()
   enddo
   ok = f > 4_int32
   endsubroutine tab_bars

   function get(what, idx, count) result(t)
   !< A text of the browser.
   integer(c_int), intent(in)       :: what  !< Query.
   integer(c_int), intent(in)       :: idx   !< Index.
   integer(c_int), intent(out)      :: count !< List's length.
   character(len=:), allocatable    :: t     !< Text.
   character(kind=c_char, len=1024) :: buf   !< Buffer.
   integer(c_int)                   :: l, st !< Length, status.

   st = os_file_browser_get(what, idx, buf, len(buf, c_int), l, count)
   t = buf(1:min(l, len(buf, c_int)))
   if (st /= 0_c_int) t = '?'
   endfunction get

   function file_index(name) result(k)
   !< The file a name is (1 to NFILES), 0 if none.
   character(len=*), intent(in) :: name !< An entry.
   integer                      :: k    !< Its file.
   integer                      :: j    !< Candidate.

   k = 0
   do j = 1, NFILES
      if (name == file_name(j)) k = j
   enddo
   endfunction file_index

   function file_name(k) result(name)
   !< The k-th file's name.
   integer, intent(in) :: k    !< File.
   character(len=16)   :: name !< Its name.

   write(name, '(A,I2.2,A)') 'file_', k, '.txt'
   endfunction file_name

   subroutine frames(n)
   !< `n` frames.
   integer, intent(in) :: n !< Frames.
   integer             :: i !< Frame.

   do i = 1, n
      if (.not. app%next_frame()) exit
   enddo
   endsubroutine frames

   subroutine make_folder()
   !< The folder and its files, one byte each.
   integer :: k, u !< File, unit.

   call figure_make_folder(BASE)
   do k = 1, NFILES
      open(newunit=u, file=BASE//'/'//trim(file_name(k)), access='stream', status='replace', action='write')
      write(u) 'x'
      close(u)
   enddo
   endsubroutine make_folder

   subroutine cleanup()
   !< The folder removed.
   integer(int32) :: st !< Status.

   call figure_remove(BASE, recursive=.true., stat=st)
   if (st /= FIG_OK) write(error_unit, '(A)') 'figure_test_grown_names: cleanup failed'
   endsubroutine cleanup
endprogram figure_test_grown_names
