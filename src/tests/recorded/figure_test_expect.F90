!< figure_test_expect, recorded expectations: a test's checks against values recorded once from the Fortran path.
module figure_test_expect
!< figure_test_expect, recorded expectations: a test's checks against values recorded once from the Fortran path.
!<
!< szaghi/figure#15 P27, K12 (b). The side-by-side tests checked implementation B against Dear ImGui and ImPlot in the
!< same program, to the bit. Without that oracle each check's expected value is recorded once from B, on a commit where
!< the side-by-side suite passed (B equal to the oracle there), and the test then runs B alone and compares with the
!< recording: a golden regression test of B. Any intended change of B fails it; the data are then recorded again, in
!< a commit of their own, with the differences examined (#15 §4).
!<
!< Mode, from the environment variable `FIGURE_EXPECT`:
!< - unset or empty: replay, each check compared with the recording; a missing data file is a failure;
!< - `record`: each check's value recorded; `expect_done` writes the data.
!< `FIGURE_EXPECT_DIR` replaces the data directory, `src/tests/data/sbs` (relative to the directory the test runs in,
!< the repository's root under scripts/run_tests.sh and fpm).
!<
!< Data of a program `<prog>` (its executable's name, or `expect_init`'s): `<dir>/<prog>.expect`, plain text, one line
!< per check, `<key><TAB><value>` (`#` lines are comments), and its pictures `<dir>/<prog>.<n>.png`. A check's key is
!< its label and the number of times that label was checked so far, `label#k`: unique, and stable when checks are
!< added elsewhere. A frame's check, a label that starts with `f<frame> ` (`f12 File: item`), is written only when its
!< value differs from the last one written for the same label without the frame (its stem, `File: item#1`): a replay
!< takes the stem's last value for a frame without a line. The last line, `checks`, is the number of checks made.
!< Values: logicals `T`/`F` (an array one letter each), integers as `I0`, reals in exponent form with
!< the digits that read back to the same value (`NaN`, `Inf`, `-Inf`), arrays separated by spaces, text as given
!< (trailing blanks dropped; tabs and line ends written as blanks).
!<
!< The interface:
!< - `expect(label, value [, tol])`: `value` a logical, an integer (int32, int64), a real (real32, real64) or text,
!<   or a rank-1 array of logicals, int32, real32 or real64; reals are compared exactly (`==`: -0 equals 0, a NaN
!<   equals a NaN) or within the absolute tolerance `tol`;
!< - `expect(label, flags, values [, tol])`: logicals and real32 values in one check (an item's state and its rect: one
!<   line, `TFF... v1 v2 ...`);
!< - `expect_picture(label, pixels, width, height [, channels] [, threshold])`: a picture (rows from the top, `channels`
!<   bytes a pixel, 3 by default), recorded as a PNG and compared by figure_testing's `test_compare_image` (no channel
!<   differing by more than `threshold`, 2 by default; on a mismatch its `.new.png` and `.diff.png` beside the data);
!< - `expect_drawdata(label, frame)`: a frame's draw data (figure_render's `render_frame`): its number of lists, then
!<   per list its numbers of commands, vertices and indices and three 64-bit digests (FNV-1a over 32-bit words):
!<   positions, colours and indices; texture coordinates; commands (clip rectangles, offsets, counts, kinds, textures).
!<   Where the math library is not the recordings' (`LIBM_RECORDED` false) only the numbers are compared: the digests
!<   are of gfortran's bits on Linux (glibc's `sinf`, `cosf`), and another math library may round a vertex otherwise
!<   (ifx's sine and cosine, Intel's, differ from glibc's in the last bit for about 2% of single-precision arguments;
!<   Apple's and MinGW's too, for other arguments); the pictures, at their tolerance, still check;
!< - `expect_geo(label, text)`: a text with a positions' digest (the word after ` geo `): compared to the byte, or
!<   where the math library is not the recordings' without that word (its other words still compared: counts,
!<   texture coordinates' digest);
!< - `expect_done([ok])`: the end of the checks. Replay: every recorded check not made is a failure too; the outcome
!<   printed. Record: the data written. Without `ok` a failure stops the program (`error stop 1`); with it the outcome
!<   is returned (`.true.`: no failure) and the program goes on;
!< - `expect_init(name)` (optional, before the first check): the data's name instead of the executable's;
!< - `expect_recording()`: the mode is record (a test may skip what only replay needs);
!< - `expect_skip(label)`: a check this build cannot make (its value the run time's, not FIGURE's: a math library's
!<   last bit), counted and its recorded line taken as checked in replay; refused in record mode (`error stop`), so that
!<   no recording lacks the value: record with a build that makes the check.
!< - `expect_skip_all(label)`: every recorded check of `label` (`label#1`, `label#2`, ...) skipped as `expect_skip`
!<   skips one: for checks whose number this build cannot know (the lines of a file it could not write);
!< - `LIBM_RECORDED`: the math library is the recordings' (glibc's, with gfortran or nvfortran on Linux); false on macOS
!<   and Windows (`__APPLE__`, `_WIN32`: Apple's libm, MinGW's) and with ifx (Intel's libimf, linked before libm),
!<   whose `sin`, `cos`, `pow`, `log`... may differ from glibc's in the last bit: a check of values computed with them
!<   is then made at a tolerance, or without their digests, or skipped (`expect_skip`).
!< Failures are printed as they happen (the first 40), with the recorded value and the current one.
use, intrinsic :: iso_c_binding, only : c_associated, c_int, c_loc
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real32, real64, output_unit
use, intrinsic :: ieee_arithmetic, only : ieee_is_finite, ieee_is_nan
use figure_base, only : figure_last_error
use figure_image_files, only : img_write
use figure_render, only : render_frame
use figure_testing, only : test_compare_image

implicit none
private
public :: expect, expect_picture, expect_drawdata, expect_done, expect_init, expect_recording, expect_skip
public :: expect_skip_all
public :: expect_geo, LIBM_RECORDED

#if defined(__APPLE__) || defined(_WIN32) || defined(__INTEL_COMPILER) || defined(__INTEL_LLVM_COMPILER)
logical, parameter :: LIBM_RECORDED = .false. !< The math library is the recordings' (glibc's): not Apple's, MinGW's,
                                              !< Intel's.
#else
logical, parameter :: LIBM_RECORDED = .true.  !< The math library is the recordings' (glibc's): not Apple's, MinGW's,
                                              !< Intel's.
#endif

interface expect
   !< A check: its value recorded, or compared with the recording.
   module procedure expect_l, expect_i4, expect_i8, expect_r4, expect_r8, expect_s
   module procedure expect_l1, expect_i41, expect_r41, expect_r81, expect_lr41
endinterface expect

type :: str_index
   !< Text keys to integers (open addressing, FNV-1a of the key), the keys kept in one buffer.
   integer(int32),   allocatable :: slot(:)        !< Entry of each slot (0: empty).
   character(len=:), allocatable :: buf            !< The keys, one after the other.
   integer(int64)                :: nbuf = 0_int64 !< Bytes of `buf` used.
   integer(int64),   allocatable :: kstart(:)      !< Entry's key: first byte in `buf`.
   integer(int32),   allocatable :: klen(:)        !< ... its length.
   integer(int32),   allocatable :: val(:)         !< Entry's value.
   integer(int32)                :: n = 0_int32    !< Entries.
endtype str_index

type :: text_value
   !< A text.
   character(len=:), allocatable :: s !< Text.
endtype text_value

integer(int32),   parameter :: MAX_PRINTED = 40_int32 !< Failures printed.
character(len=1), parameter :: TAB = achar(9)         !< Key and value's separator.
character(len=*), parameter :: CHECKS_KEY = 'checks'   !< The recording's last line: the number of checks.
character(len=*), parameter :: DEFAULT_DIR = 'src/tests/data/sbs' !< The data's directory.

logical                       :: started = .false.   !< The mode and the data set up.
logical                       :: recording = .false. !< Record (else replay).
logical                       :: missing = .false.   !< Replay without data.
character(len=:), allocatable :: prog                !< The data's name.
character(len=:), allocatable :: dir                 !< The data's directory.
integer(int64)                :: nchecks = 0_int64   !< Checks made.
integer(int64)                :: nfail = 0_int64     !< Failures.
integer(int32)                :: npictures = 0_int32 !< Pictures.
type(str_index)               :: labels              !< Labels: times checked.
type(str_index)               :: stems               !< Frames' checks' stems: their last value's index.
type(text_value), allocatable :: stem_val(:)         !< Stems' last values.
integer(int32)                :: nstems = 0_int32    !< Stems.
! record
character(len=:), allocatable :: out                 !< The data written.
integer(int64)                :: nout = 0_int64      !< Bytes of `out` used.
! replay
character(len=:), allocatable :: data                !< The recorded data.
type(str_index)               :: keys                !< Recorded keys: their line.
integer(int64),   allocatable :: vstart(:)           !< A line's value: first byte in `data`.
integer(int32),   allocatable :: vlen(:)             !< ... its length.
logical,          allocatable :: used(:)             !< A line checked.
integer(int32)                :: nlines = 0_int32    !< Recorded lines.

contains
   ! public

   subroutine expect_init(name)
   !< The data's name (`<dir>/<name>.expect`), instead of the executable's: before the first check.
   character(len=*), intent(in) :: name !< Name.

   if (started) error stop 'figure_test_expect: expect_init after the first check'
   prog = trim(name)
   call start()
   endsubroutine expect_init

   function expect_recording() result(yes)
   !< The mode is record.
   logical :: yes !< Recording.

   call start()
   yes = recording
   endfunction expect_recording

   subroutine expect_done(ok)
   !< The end of the checks: the data written (record) or the checks not made counted as failures (replay).
   logical, intent(out), optional :: ok !< No failure (absent: a failure stops the program).
   integer(int32)                 :: i  !< Line.
   integer(int64)                 :: notmade !< Recorded checks not made.
   character(len=24)              :: t       !< Text.

   call start()
   if (recording) then
      call write_data()
      write(output_unit, '(5A,I0,A,I0,A)') 'figure_test_expect: ', prog, ': recorded in ', dir, ': ', nchecks, &
         ' checks, ', npictures, ' pictures'
   else
      notmade = 0_int64
      write(t, '(I0)') nchecks
      i = ix_get(keys, CHECKS_KEY)
      if (.not. missing) then
         if (i == 0_int32) then
            call fail(CHECKS_KEY, 'not recorded', '', trim(t))
         else
            used(i) = .true.
            if (line_value(i) /= trim(t)) call fail(CHECKS_KEY, 'differs', line_value(i), trim(t))
         endif
      endif
      do i = 1_int32, nlines
         if (used(i)) cycle
         notmade = notmade + 1_int64
         call fail(key_of(i), 'recorded, never checked', line_value(i), '')
      enddo
      write(output_unit, '(3A,I0,A,I0,A,I0,A)') 'figure_test_expect: ', prog, ': ', nchecks, ' checks, ', npictures, &
         ' pictures, ', nfail, ' failures'
   endif
   if (present(ok)) then
      ok = nfail == 0_int64
   elseif (nfail > 0_int64) then
      error stop 1
   endif
   endsubroutine expect_done

   subroutine expect_skip(label)
   !< A check not made by this build: replay counts it and takes its recorded line as checked; record stops.
   character(len=*), intent(in)  :: label !< Label.
   character(len=:), allocatable :: key   !< Key.
   character(len=:), allocatable :: v     !< The recorded value (not compared).

   call start()
   key = next_key(label)
   nchecks = nchecks + 1_int64
   if (recording) then
      write(output_unit, '(3A)') 'figure_test_expect: ', key, ': not made by this build, which cannot record it'
      error stop 1
   endif
   if (recorded(key, '(not made by this build)', v)) return
   endsubroutine expect_skip

   subroutine expect_skip_all(label)
   !< Every recorded check of `label` not yet made, skipped (`expect_skip`); record stops.
   character(len=*), intent(in)  :: label !< Label.
   character(len=:), allocatable :: c     !< The label, clean.
   character(len=16)             :: k     !< The next check's number.

   call start()
   if (recording) call expect_skip(label) ! stops
   if (missing) return
   c = clean(label)
   do
      write(k, '(I0)') ix_get(labels, c) + 1_int32
      if (ix_get(keys, c // '#' // trim(k)) == 0_int32) exit
      call expect_skip(label)
   enddo
   endsubroutine expect_skip_all

   subroutine expect_l(label, value)
   !< A logical.
   character(len=*), intent(in) :: label !< Label.
   logical,          intent(in) :: value !< Value.

   call check(label, merge('T', 'F', value))
   endsubroutine expect_l

   subroutine expect_i4(label, value)
   !< An int32.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: value !< Value.
   character(len=16)            :: t     !< Text.

   write(t, '(I0)') value
   call check(label, trim(t))
   endsubroutine expect_i4

   subroutine expect_i8(label, value)
   !< An int64.
   character(len=*), intent(in) :: label !< Label.
   integer(int64),   intent(in) :: value !< Value.
   character(len=24)            :: t     !< Text.

   write(t, '(I0)') value
   call check(label, trim(t))
   endsubroutine expect_i8

   subroutine expect_r4(label, value, tol)
   !< A real32, exact or within `tol`.
   character(len=*), intent(in)           :: label !< Label.
   real(real32),     intent(in)           :: value !< Value.
   real(real32),     intent(in), optional :: tol   !< Absolute tolerance.

   call expect_r41(label, [value], tol)
   endsubroutine expect_r4

   subroutine expect_r8(label, value, tol)
   !< A real64, exact or within `tol`.
   character(len=*), intent(in)           :: label !< Label.
   real(real64),     intent(in)           :: value !< Value.
   real(real64),     intent(in), optional :: tol   !< Absolute tolerance.

   call expect_r81(label, [value], tol)
   endsubroutine expect_r8

   subroutine expect_s(label, value)
   !< Text (trailing blanks dropped; tabs and line ends as blanks).
   character(len=*), intent(in)  :: label !< Label.
   character(len=*), intent(in)  :: value !< Value.

   call check(label, clean(trim(value)))
   endsubroutine expect_s

   subroutine expect_l1(label, value)
   !< Logicals, one letter each.
   character(len=*), intent(in) :: label    !< Label.
   logical,          intent(in) :: value(:) !< Values.
   character(len=size(value))   :: t        !< Text.
   integer(int32)               :: i        !< Counter.

   do i = 1_int32, size(value, kind=int32)
      t(i:i) = merge('T', 'F', value(i))
   enddo
   call check(label, t)
   endsubroutine expect_l1

   subroutine expect_i41(label, value)
   !< int32 values.
   character(len=*), intent(in)  :: label    !< Label.
   integer(int32),   intent(in)  :: value(:) !< Values.
   character(len=:), allocatable :: t        !< Text.
   character(len=16)             :: w        !< A value.
   integer(int32)                :: i        !< Counter.

   t = ''
   do i = 1_int32, size(value, kind=int32)
      write(w, '(I0)') value(i)
      if (i > 1_int32) t = t // ' '
      t = t // trim(w)
   enddo
   call check(label, t)
   endsubroutine expect_i41

   subroutine expect_r41(label, value, tol)
   !< real32 values, exact or within `tol`.
   character(len=*), intent(in)           :: label    !< Label.
   real(real32),     intent(in)           :: value(:) !< Values.
   real(real32),     intent(in), optional :: tol      !< Absolute tolerance.
   character(len=:), allocatable          :: t, key, v !< Text, key, the recorded value.
   real(real32),     allocatable          :: rec(:)   !< Recorded.
   integer(int32)                         :: i        !< Counter.
   logical                                :: ok       !< Equal.

   t = ''
   do i = 1_int32, size(value, kind=int32)
      if (i > 1_int32) t = t // ' '
      t = t // r4_text(value(i))
   enddo
   call start()
   key = next_key(label)
   nchecks = nchecks + 1_int64
   if (recording) then
      call append(key, t)
      return
   endif
   if (.not. recorded(key, t, v)) return
   allocate(rec(size(value)))
   ok = parse_r4(v, rec)
   if (ok) then
      do i = 1_int32, size(value, kind=int32)
         if (present(tol)) then
            ok = ok .and. (abs(rec(i) - value(i)) <= tol .or. (ieee_is_nan(rec(i)) .and. ieee_is_nan(value(i))) .or. &
                           rec(i) == value(i))
         else
            ok = ok .and. (rec(i) == value(i) .or. (ieee_is_nan(rec(i)) .and. ieee_is_nan(value(i))))
         endif
      enddo
   endif
   if (.not. ok) call fail(key, 'differs', v, t)
   endsubroutine expect_r41

   subroutine expect_lr41(label, flags, values, tol)
   !< Logicals and real32 values in one check (the reals exact or within `tol`).
   character(len=*), intent(in)           :: label     !< Label.
   logical,          intent(in)           :: flags(:)  !< Logicals.
   real(real32),     intent(in)           :: values(:) !< Reals.
   real(real32),     intent(in), optional :: tol       !< Absolute tolerance.
   character(len=size(flags))             :: f         !< The logicals as text.
   character(len=:), allocatable          :: t, key, w, v !< Text, key, the recorded logicals, the recorded line.
   real(real32),     allocatable          :: rec(:)    !< Recorded.
   integer(int32)                         :: i, p      !< Counter, position.
   logical                                :: ok        !< Equal.

   do i = 1_int32, size(flags, kind=int32)
      f(i:i) = merge('T', 'F', flags(i))
   enddo
   t = f
   do i = 1_int32, size(values, kind=int32)
      t = t // ' ' // r4_text(values(i))
   enddo
   call start()
   key = next_key(label)
   nchecks = nchecks + 1_int64
   if (recording) then
      call append(key, t)
      return
   endif
   if (.not. recorded(key, t, v)) return
   p = 1_int32
   call next_word(v, p, w)
   ok = w == f
   allocate(rec(size(values)))
   if (ok) ok = parse_r4(v(p:), rec)
   if (ok) then
      do i = 1_int32, size(values, kind=int32)
         if (present(tol)) then
            ok = ok .and. (abs(rec(i) - values(i)) <= tol .or. (ieee_is_nan(rec(i)) .and. ieee_is_nan(values(i))) .or. &
                           rec(i) == values(i))
         else
            ok = ok .and. (rec(i) == values(i) .or. (ieee_is_nan(rec(i)) .and. ieee_is_nan(values(i))))
         endif
      enddo
   endif
   if (.not. ok) call fail(key, 'differs', v, t)
   endsubroutine expect_lr41

   subroutine expect_r81(label, value, tol)
   !< real64 values, exact or within `tol`.
   character(len=*), intent(in)           :: label    !< Label.
   real(real64),     intent(in)           :: value(:) !< Values.
   real(real64),     intent(in), optional :: tol      !< Absolute tolerance.
   character(len=:), allocatable          :: t, key, v !< Text, key, the recorded value.
   real(real64),     allocatable          :: rec(:)   !< Recorded.
   integer(int32)                         :: i        !< Counter.
   logical                                :: ok       !< Equal.

   t = ''
   do i = 1_int32, size(value, kind=int32)
      if (i > 1_int32) t = t // ' '
      t = t // r8_text(value(i))
   enddo
   call start()
   key = next_key(label)
   nchecks = nchecks + 1_int64
   if (recording) then
      call append(key, t)
      return
   endif
   if (.not. recorded(key, t, v)) return
   allocate(rec(size(value)))
   ok = parse_r8(v, rec)
   if (ok) then
      do i = 1_int32, size(value, kind=int32)
         if (present(tol)) then
            ok = ok .and. (abs(rec(i) - value(i)) <= tol .or. (ieee_is_nan(rec(i)) .and. ieee_is_nan(value(i))) .or. &
                           rec(i) == value(i))
         else
            ok = ok .and. (rec(i) == value(i) .or. (ieee_is_nan(rec(i)) .and. ieee_is_nan(value(i))))
         endif
      enddo
   endif
   if (.not. ok) call fail(key, 'differs', v, t)
   endsubroutine expect_r81

   subroutine expect_picture(label, pixels, width, height, channels, threshold)
   !< A picture: recorded as `<dir>/<prog>.<n>.png`, or compared with it by `test_compare_image`.
   character(len=*), intent(in)                   :: label     !< Label.
   integer(int8),    intent(in), target, contiguous :: pixels(:) !< Pixels, rows from the top.
   integer(int32),   intent(in)                   :: width     !< Width [pixels].
   integer(int32),   intent(in)                   :: height    !< Height [pixels].
   integer(int32),   intent(in), optional         :: channels  !< Bytes a pixel (default 3, RGB).
   integer(int32),   intent(in), optional         :: threshold !< Largest channel difference that passes (default 2).
   character(len=:), allocatable                  :: key, name, path, shot, v !< Key, file name, its path, the
                                                                               !< picture, the recorded value.
   character(len=16)                              :: n         !< Picture number.
   integer(int32)                                 :: ch, st, u, ios !< Channels, status, unit, I/O status.
   integer(int64)                                 :: nbad      !< Pixels over the threshold.
   logical                                        :: ok        !< Equal.

   call start()
   ch = 3_int32
   if (present(channels)) ch = channels
   if (size(pixels, kind=int64) < int(ch, int64) * int(width, int64) * int(height, int64)) &
      error stop 'figure_test_expect: expect_picture: fewer pixels than channels * width * height'
   npictures = npictures + 1_int32
   write(n, '(I0)') npictures
   name = prog // '.' // trim(n) // '.png'
   path = dir // '/' // name
   key = next_key(label)
   nchecks = nchecks + 1_int64
   if (recording) then
      st = int(img_write(path, c_loc(pixels), int(ch, c_int), int(width, c_int), int(height, c_int), 0_c_int), int32)
      if (st /= 0_int32) then
         write(output_unit, '(4A)') 'figure_test_expect: cannot write ', path, ': ', figure_last_error()
         error stop 'figure_test_expect: a picture not recorded'
      endif
      call append(key, name)
      return
   endif
   if (.not. recorded(key, name, v)) return
   if (v /= name) then
      call fail(key, 'another picture', v, name)
      return
   endif
   shot = name // '.tmp'
   st = int(img_write(shot, c_loc(pixels), int(ch, c_int), int(width, c_int), int(height, c_int), 0_c_int), int32)
   if (st /= 0_int32) then
      call fail(key, 'cannot write ' // shot // ': ' // figure_last_error(), name, '')
      return
   endif
   ok = test_compare_image(shot, path, threshold=threshold, failed=nbad, stat=st)
   if (.not. ok) call fail(key, 'picture differs: ' // figure_last_error(), name, shot)
   open(newunit=u, file=shot, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete', iostat=ios)
   endsubroutine expect_picture

   subroutine expect_drawdata(label, frame)
   !< A frame's draw data: its lists, and per list its numbers and digests (`label list <l>`).
   character(len=*),   intent(in) :: label !< Label.
   type(render_frame), intent(in) :: frame !< Draw data.
   integer(int32)                 :: l     !< List.
   character(len=16)              :: n     !< Text.

   write(n, '(I0)') max(frame%nlists, 0_int32)
   call check(label, 'lists ' // trim(n))
   do l = 1_int32, frame%nlists
      write(n, '(I0)') l
      call check_list(label // ' list ' // trim(n), list_text(frame, l))
   enddo
   endsubroutine expect_drawdata

   ! private: the mode, the data

   subroutine start()
   !< The mode and the data, on first use.
   character(len=:), allocatable :: mode !< FIGURE_EXPECT.
   integer(int32)                :: n    !< Length.

   if (started) return
   started = .true.
   call get_environment_variable('FIGURE_EXPECT', length=n)
   allocate(character(len=max(n, 0_int32)) :: mode)
   if (n > 0_int32) call get_environment_variable('FIGURE_EXPECT', mode)
   select case (trim(mode))
   case ('')
      recording = .false.
   case ('record')
      recording = .true.
   case default
      write(output_unit, '(3A)') 'figure_test_expect: FIGURE_EXPECT=', trim(mode), ' (record, or unset to replay)'
      error stop 'figure_test_expect: unknown FIGURE_EXPECT'
   endselect
   call get_environment_variable('FIGURE_EXPECT_DIR', length=n)
   if (n > 0_int32) then
      allocate(character(len=n) :: dir)
      call get_environment_variable('FIGURE_EXPECT_DIR', dir)
   else
      dir = DEFAULT_DIR
   endif
   if (.not. allocated(prog)) prog = program_name()
   if (recording) then
      allocate(character(len=65536) :: out)
      nout = 0_int64
   else
      call read_data()
   endif
   endsubroutine start

   function program_name() result(name)
   !< The executable's name, without its directories and `.exe`.
   character(len=:), allocatable :: name !< Name.
   character(len=:), allocatable :: arg0 !< The command's first word.
   integer(int32)                :: n, i !< Length, position.

   call get_command_argument(0, length=n)
   allocate(character(len=max(n, 0_int32)) :: arg0)
   if (n > 0_int32) call get_command_argument(0, arg0)
   i = max(index(arg0, '/', back=.true.), index(arg0, achar(92), back=.true.))
   name = arg0(i + 1:)
   n = len(name)
   if (n > 4) then
      if (name(n - 3:) == '.exe' .or. name(n - 3:) == '.EXE') name = name(1:n - 4)
   endif
   if (len(name) == 0) name = 'figure_test'
   endfunction program_name

   subroutine read_data()
   !< The recording read (replay): its lines indexed by key.
   character(len=:), allocatable :: path      !< File.
   integer(int32)                :: u, ios    !< Unit, I/O status.
   integer(int64)                :: size_b    !< Bytes.
   integer(int64)                :: p, e, t   !< A line's first byte, its end, its TAB.
   logical                       :: exists    !< The file exists.

   path = dir // '/' // prog // '.expect'
   inquire(file=path, exist=exists, size=size_b)
   allocate(vstart(1024), vlen(1024))
   nlines = 0_int32
   if (.not. exists) then
      missing = .true.
      nfail = nfail + 1_int64
      write(output_unit, '(5A)') 'figure_test_expect: ', prog, ': FAIL no recording ', path, &
         ' (record it with FIGURE_EXPECT=record)'
      allocate(used(0))
      return
   endif
   allocate(character(len=max(size_b, 0_int64)) :: data)
   if (size_b > 0_int64) then
      open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
      if (ios == 0_int32) read(u, iostat=ios) data
      if (ios /= 0_int32) then
         write(output_unit, '(4A)') 'figure_test_expect: ', prog, ': cannot read ', path
         error stop 'figure_test_expect: the recording cannot be read'
      endif
      close(u)
   endif
   p = 1_int64
   do while (p <= size_b)
      e = p
      do while (e <= size_b)
         if (data(e:e) == achar(10)) exit
         e = e + 1_int64
      enddo
      ! the line is data(p:e-1), less a carriage return (a checkout with Windows line ends)
      t = e - 1_int64
      if (t >= p) then
         if (data(t:t) == achar(13)) t = t - 1_int64
      endif
      if (t >= p) then
         if (data(p:p) /= '#') call add_line(p, t)
      endif
      p = e + 1_int64
   enddo
   allocate(used(nlines))
   used = .false.
   endsubroutine read_data

   subroutine add_line(p, e)
   !< A recorded line, data(p:e), indexed.
   integer(int64), intent(in) :: p, e !< First and last bytes.
   integer(int64)             :: t    !< The TAB.
   integer(int32),  allocatable :: il(:) !< Grown.
   integer(int64),  allocatable :: i8(:) !< Grown.

   t = int(index(data(p:e), TAB), int64)
   if (t == 0_int64) then
      write(output_unit, '(3A)') 'figure_test_expect: ', prog, ': a line without a TAB: ' // data(p:e)
      error stop 'figure_test_expect: the recording is malformed'
   endif
   t = p + t - 1_int64
   if (nlines >= size(vstart, kind=int32)) then
      allocate(i8(2 * size(vstart)))
      i8(1:nlines) = vstart(1:nlines)
      call move_alloc(i8, vstart)
      allocate(il(2 * size(vlen)))
      il(1:nlines) = vlen(1:nlines)
      call move_alloc(il, vlen)
   endif
   nlines = nlines + 1_int32
   vstart(nlines) = t + 1_int64
   vlen(nlines) = int(e - t, int32)
   if (ix_get(keys, data(p:t - 1_int64)) /= 0_int32) then
      write(output_unit, '(4A)') 'figure_test_expect: ', prog, ': a key recorded twice: ', data(p:t - 1_int64)
      error stop 'figure_test_expect: the recording is malformed'
   endif
   call ix_put(keys, data(p:t - 1_int64), nlines)
   endsubroutine add_line

   subroutine write_data()
   !< The recording written (record): `<dir>/<prog>.expect`, and the pictures of an earlier recording past this one's
   !< removed.
   character(len=:), allocatable :: path !< File.
   character(len=16)             :: n    !< Picture number.
   integer(int32)                :: u, ios, k !< Unit, I/O status, picture.
   logical                       :: exists    !< A picture exists.

   path = dir // '/' // prog // '.expect'
   open(newunit=u, file=path, access='stream', form='unformatted', status='replace', action='write', iostat=ios)
   if (ios /= 0_int32) then
      write(output_unit, '(4A)') 'figure_test_expect: ', prog, ': cannot write ', path
      error stop 'figure_test_expect: the recording cannot be written'
   endif
   write(u) '# ' // prog // ': recorded expectations (src/tests/recorded/figure_test_expect.F90): ' // &
            'FIGURE_EXPECT=record writes them again' // achar(10)
   if (nout > 0_int64) write(u) out(1:nout)
   write(n, '(I0)') nchecks
   write(u) CHECKS_KEY // TAB // trim(n) // achar(10)
   close(u)
   k = npictures
   do
      k = k + 1_int32
      write(n, '(I0)') k
      inquire(file=dir // '/' // prog // '.' // trim(n) // '.png', exist=exists)
      if (.not. exists) exit
      open(newunit=u, file=dir // '/' // prog // '.' // trim(n) // '.png', status='old', iostat=ios)
      if (ios == 0_int32) close(u, status='delete', iostat=ios)
   enddo
   endsubroutine write_data

   ! private: checks

   subroutine check(label, text)
   !< A check of a value as text: recorded, or compared with the recording to the byte.
   character(len=*), intent(in)  :: label !< Label.
   character(len=*), intent(in)  :: text  !< Value.
   character(len=:), allocatable :: key   !< Key.
   character(len=:), allocatable :: v     !< The recorded value.

   call start()
   key = next_key(label)
   nchecks = nchecks + 1_int64
   if (recording) then
      call append(key, text)
      return
   endif
   if (.not. recorded(key, text, v)) return
   if (v /= text) call fail(key, 'differs', v, text)
   endsubroutine check

   subroutine check_list(label, text)
   !< A list's numbers and digests: compared to the byte, or (the math library not the recordings') its numbers only.
   character(len=*), intent(in)  :: label !< Label.
   character(len=*), intent(in)  :: text  !< Value.
   character(len=:), allocatable :: key   !< Key.
   character(len=:), allocatable :: v     !< The recorded value.

   if (LIBM_RECORDED) then
      call check(label, text)
      return
   endif
   call start()
   key = next_key(label)
   nchecks = nchecks + 1_int64
   if (recording) then
      call append(key, text)
      return
   endif
   if (.not. recorded(key, text, v)) return
   if (numbers_of(v) /= numbers_of(text)) call fail(key, 'differs', v, text)
   endsubroutine check_list

   subroutine expect_geo(label, text)
   !< A text with a positions' digest (the word after ` geo `): compared to the byte, or (the math library not the
   !< recordings') without that word.
   character(len=*), intent(in)  :: label !< Label.
   character(len=*), intent(in)  :: text  !< Value.
   character(len=:), allocatable :: key   !< Key.
   character(len=:), allocatable :: v     !< The recorded value.

   if (LIBM_RECORDED) then
      call check(label, text)
      return
   endif
   call start()
   key = next_key(label)
   nchecks = nchecks + 1_int64
   if (recording) then
      call append(key, text)
      return
   endif
   if (.not. recorded(key, text, v)) return
   if (without_geo(v) /= without_geo(text)) call fail(key, 'differs', v, text)
   endsubroutine expect_geo

   pure function numbers_of(text) result(s)
   !< A list's text without its digests: up to ` geo `.
   character(len=*), intent(in)  :: text !< A list's value.
   character(len=:), allocatable :: s    !< Its numbers.
   integer(int32)                :: i    !< Position.

   i = index(text, ' geo ')
   if (i == 0) then
      s = text
   else
      s = text(1:i - 1)
   endif
   endfunction numbers_of

   pure function without_geo(text) result(s)
   !< A text without its positions' digest: ` geo ` and the word after it dropped.
   character(len=*), intent(in)  :: text !< A text.
   character(len=:), allocatable :: s    !< The text without it.
   integer(int32)                :: i, j !< Positions.

   i = index(text, ' geo ')
   if (i == 0) then
      s = text
      return
   endif
   j = index(text(i + 5:), ' ')
   if (j == 0) then
      s = text(1:i - 1)
   else
      s = text(1:i - 1) // text(i + 4 + j:)
   endif
   endfunction without_geo

   function recorded(key, text, v) result(found)
   !< The value expected of a key, its line marked checked: the recorded line's, or for a frame's check (`stem_of`)
   !< without a line of its own the last value of its stem (unchanged since); `.false.` (a failure) when neither.
   character(len=*),              intent(in)  :: key   !< Key.
   character(len=*),              intent(in)  :: text  !< The current value (for the message).
   character(len=:), allocatable, intent(out) :: v     !< The value expected.
   logical                                    :: found !< A value is expected.
   character(len=:), allocatable              :: stem  !< The key without its frame.
   integer(int32)                             :: l, k  !< Line, stem.

   found = .false.
   v = ''
   if (missing) return
   stem = stem_of(key)
   l = ix_get(keys, key)
   if (l /= 0_int32) then
      used(l) = .true.
      v = line_value(l)
      if (len(stem) > 0) call stem_set(stem, v)
      found = .true.
      return
   endif
   k = 0_int32
   if (len(stem) > 0) k = ix_get(stems, stem)
   if (k == 0_int32) then
      call fail(key, 'not recorded', '', text)
      return
   endif
   v = stem_val(k)%s
   found = .true.
   endfunction recorded

   pure function stem_of(key) result(stem)
   !< A frame's check's key without the frame (`f<digits> ` in front): '' for another key.
   character(len=*), intent(in)  :: key  !< Key.
   character(len=:), allocatable :: stem !< Stem.
   integer(int32)                :: i    !< Position.

   stem = ''
   if (len(key) < 3) return
   if (key(1:1) /= 'f') return
   i = 2_int32
   do while (i <= len(key))
      if (key(i:i) < '0' .or. key(i:i) > '9') exit
      i = i + 1_int32
   enddo
   if (i == 2_int32 .or. i >= len(key)) return
   if (key(i:i) /= ' ') return
   stem = key(i + 1_int32:)
   endfunction stem_of

   subroutine stem_set(stem, v)
   !< A stem's last value set.
   character(len=*), intent(in) :: stem !< Stem.
   character(len=*), intent(in) :: v    !< Value.
   type(text_value), allocatable :: grown(:) !< Grown.
   integer(int32)               :: k    !< Stem.

   k = ix_get(stems, stem)
   if (k == 0_int32) then
      if (.not. allocated(stem_val)) allocate(stem_val(256))
      if (nstems >= size(stem_val, kind=int32)) then
         allocate(grown(2 * size(stem_val)))
         grown(1:nstems) = stem_val(1:nstems)
         if (allocated(stem_val)) deallocate(stem_val) ! frees the old elements' strings: nvfortran's move_alloc leaks them (#21)
         call move_alloc(grown, stem_val)
      endif
      nstems = nstems + 1_int32
      k = nstems
      call ix_put(stems, stem, k)
   endif
   stem_val(k)%s = v
   endsubroutine stem_set

   function next_key(label) result(key)
   !< A label's key: `label#k`, the k-th check of that label.
   character(len=*), intent(in)  :: label !< Label.
   character(len=:), allocatable :: key   !< Key.
   character(len=:), allocatable :: c     !< The label, clean.
   character(len=16)             :: k     !< Times.
   integer(int32)                :: n     !< Times.

   c = clean(label)
   n = ix_get(labels, c) + 1_int32
   call ix_put(labels, c, n)
   write(k, '(I0)') n
   key = c // '#' // trim(k)
   endfunction next_key

   subroutine append(key, text)
   !< A line recorded; a frame's check (`stem_of`) only when its value differs from its stem's last one.
   character(len=*), intent(in)  :: key  !< Key.
   character(len=*), intent(in)  :: text !< Value.
   character(len=:), allocatable :: grown !< Grown.
   character(len=:), allocatable :: stem  !< The key without its frame.
   integer(int64)                :: n     !< The line's bytes.
   integer(int32)                :: k     !< Stem.

   stem = stem_of(key)
   if (len(stem) > 0) then
      k = ix_get(stems, stem)
      if (k /= 0_int32) then
         if (stem_val(k)%s == text .and. len(stem_val(k)%s) == len(text)) return
      endif
      call stem_set(stem, text)
   endif
   n = int(len(key) + len(text) + 2, int64)
   if (nout + n > len(out, kind=int64)) then
      allocate(character(len=max(2_int64 * len(out, kind=int64), nout + n)) :: grown)
      grown(1:nout) = out(1:nout)
      out = grown ! not move_alloc: nvfortran 26.9 gives a text allocated by a typed ALLOCATE a wrong length when
                  ! moved (src/lib/core/figure_ui_textedit.F90's header)
   endif
   out(nout + 1_int64:nout + n) = key // TAB // text // achar(10)
   nout = nout + n
   endsubroutine append

   subroutine fail(key, what, was, now)
   !< A failure: counted, the first ones printed.
   character(len=*), intent(in) :: key  !< Key.
   character(len=*), intent(in) :: what !< What.
   character(len=*), intent(in) :: was  !< The recorded value.
   character(len=*), intent(in) :: now  !< The current one.

   nfail = nfail + 1_int64
   if (nfail > int(MAX_PRINTED, int64)) return
   write(output_unit, '(11A)') 'figure_test_expect: ', prog, ': FAIL ', key, ': ', what, ', recorded "', was, &
      '", now "', now, '"'
   if (nfail == int(MAX_PRINTED, int64)) write(output_unit, '(3A)') 'figure_test_expect: ', prog, &
      ': further failures not printed'
   endsubroutine fail

   function line_value(l) result(s)
   !< A recorded line's value.
   integer(int32), intent(in)    :: l !< Line.
   character(len=:), allocatable :: s !< Value.

   s = data(vstart(l):vstart(l) + int(vlen(l), int64) - 1_int64)
   endfunction line_value

   function key_of(l) result(s)
   !< A recorded line's key.
   integer(int32), intent(in)    :: l !< Line.
   character(len=:), allocatable :: s !< Key.
   integer(int32)                :: e !< Entry.

   s = ''
   do e = 1_int32, keys%n
      if (keys%val(e) == l) then
         s = keys%buf(keys%kstart(e):keys%kstart(e) + int(keys%klen(e), int64) - 1_int64)
         return
      endif
   enddo
   endfunction key_of

   pure function clean(s) result(c)
   !< Text with its tabs and line ends as blanks.
   character(len=*), intent(in) :: s !< Text.
   character(len=len(s))        :: c !< Clean.
   integer(int32)               :: i !< Counter.

   c = s
   do i = 1_int32, len(s, kind=int32)
      if (c(i:i) == TAB .or. c(i:i) == achar(10) .or. c(i:i) == achar(13)) c(i:i) = ' '
   enddo
   endfunction clean

   ! private: a list's numbers and digests

   function list_text(frame, l) result(t)
   !< A list's numbers (commands, vertices, indices) and digests (geometry, texture coordinates, commands).
   type(render_frame), intent(in) :: frame !< Draw data.
   integer(int32),     intent(in) :: l     !< List.
   character(len=:), allocatable  :: t     !< Text.
   integer(int64)                 :: hg(2), hu(2), hc(2) !< Digests' states.
   integer(int32)                 :: nv, ni, c, j !< Vertices, indices, command, counter.
   character(len=96)              :: w     !< Text.

   hg = fnv_start()
   hu = fnv_start()
   hc = fnv_start()
   associate(a => frame%lists(l))
   nv = 0_int32
   ni = 0_int32
   if (associated(a%vtx)) nv = size(a%vtx, kind=int32)
   if (associated(a%idx)) ni = size(a%idx, kind=int32)
   do j = 1_int32, nv
      call fnv_word(hg, transfer(a%vtx(j)%x, 0_int32))
      call fnv_word(hg, transfer(a%vtx(j)%y, 0_int32))
      call fnv_word(hg, a%vtx(j)%col)
      call fnv_word(hu, transfer(a%vtx(j)%u, 0_int32))
      call fnv_word(hu, transfer(a%vtx(j)%v, 0_int32))
   enddo
   do j = 1_int32, ni
      call fnv_word(hg, iand(int(a%idx(j), int32), 65535_int32))
   enddo
   do c = 1_int32, a%ncmd
      do j = 1_int32, 4_int32
         call fnv_word(hc, transfer(a%clip(j, c), 0_int32))
      enddo
      call fnv_word(hc, a%vtx_offset(c))
      call fnv_word(hc, a%idx_offset(c))
      call fnv_word(hc, a%count(c))
      if (allocated(a%kind)) call fnv_word(hc, a%kind(c))
      if (allocated(a%tex_data)) call fnv_word(hc, merge(1_int32, 0_int32, c_associated(a%tex_data(c))))
      if (allocated(a%tex_id)) then
         call fnv_word(hc, int(iand(int(a%tex_id(c), int64), 4294967295_int64), int32))
         call fnv_word(hc, int(ishft(int(a%tex_id(c), int64), -32), int32))
      endif
   enddo
   write(w, '(A,I0,A,I0,A,I0)') 'cmd ', a%ncmd, ' vtx ', nv, ' idx ', ni
   endassociate
   t = trim(w) // ' geo ' // fnv_hex(hg) // ' uv ' // fnv_hex(hu) // ' cmds ' // fnv_hex(hc)
   endfunction list_text

   pure function fnv_start() result(h)
   !< FNV-1a's 64-bit offset basis, as two 32-bit halves (high, low) in int64s.
   integer(int64) :: h(2) !< State.

   h = [3421674724_int64, 2216829733_int64] ! 0xCBF29CE4, 0x84222325
   endfunction fnv_start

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

   pure function fnv_hex(h) result(s)
   !< A digest as 16 hexadecimal digits.
   integer(int64), intent(in) :: h(2) !< State.
   character(len=16)          :: s    !< Digits.

   write(s, '(Z8.8,Z8.8)') h(1), h(2)
   endfunction fnv_hex

   ! private: reals as text

   function r4_text(x) result(s)
   !< A real32 in exponent form, the digits that read back to it (9 significant, trailing zeros dropped).
   real(real32), intent(in)      :: x !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=32)             :: b !< Buffer.

   if (ieee_is_nan(x)) then
      s = 'NaN'
   elseif (.not. ieee_is_finite(x)) then
      s = merge('Inf ', '-Inf', x > 0.0_real32)
      s = trim(s)
   else
      write(b, '(ES16.8E2)') x
      s = strip_zeros(trim(adjustl(b)))
   endif
   endfunction r4_text

   function r8_text(x) result(s)
   !< A real64 in exponent form, the digits that read back to it (17 significant, trailing zeros dropped).
   real(real64), intent(in)      :: x !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=40)             :: b !< Buffer.

   if (ieee_is_nan(x)) then
      s = 'NaN'
   elseif (.not. ieee_is_finite(x)) then
      s = merge('Inf ', '-Inf', x > 0.0_real64)
      s = trim(s)
   else
      write(b, '(ES25.16E3)') x
      s = strip_zeros(trim(adjustl(b)))
   endif
   endfunction r8_text

   pure function strip_zeros(t) result(s)
   !< `d.dddd000E+xx` as `d.dddE+xx` (one digit after the point kept).
   character(len=*), intent(in)  :: t !< Text.
   character(len=:), allocatable :: s !< Shorter.
   integer(int32)                :: e, p, k !< The exponent's letter, the point, the last digit kept.

   e = index(t, 'E')
   p = index(t, '.')
   if (e == 0 .or. p == 0 .or. p > e) then
      s = t
      return
   endif
   k = e - 1
   do while (k > p + 1)
      if (t(k:k) /= '0') exit
      k = k - 1
   enddo
   s = t(1:k) // t(e:)
   endfunction strip_zeros

   function parse_r4(text, x) result(ok)
   !< Blank-separated real32 values read (NaN, Inf, -Inf as written): as many as `x` holds.
   character(len=*), intent(in)  :: text !< Text.
   real(real32),     intent(out) :: x(:) !< Values.
   logical                       :: ok   !< All read.
   real(real64),     allocatable :: y(:) !< As real64 (NaN, Inf).
   character(len=:), allocatable :: w    !< A word.
   integer(int32)                :: i, p, ios !< Counter, position, I/O status.

   allocate(y(size(x)))
   ok = .true.
   p = 1_int32
   do i = 1_int32, size(x, kind=int32)
      call next_word(text, p, w)
      select case (w)
      case ('NaN', 'Inf', '-Inf', '')
         ok = ok .and. special(w, y(i))
         x(i) = real(y(i), real32)
      case default
         read(w, *, iostat=ios) x(i)
         ok = ok .and. ios == 0_int32
      endselect
   enddo
   endfunction parse_r4

   function parse_r8(text, x) result(ok)
   !< Blank-separated real64 values read (NaN, Inf, -Inf as written): as many as `x` holds.
   character(len=*), intent(in)  :: text !< Text.
   real(real64),     intent(out) :: x(:) !< Values.
   logical                       :: ok   !< All read.
   character(len=:), allocatable :: w    !< A word.
   integer(int32)                :: i, p, ios !< Counter, position, I/O status.

   ok = .true.
   p = 1_int32
   do i = 1_int32, size(x, kind=int32)
      call next_word(text, p, w)
      select case (w)
      case ('NaN', 'Inf', '-Inf', '')
         ok = ok .and. special(w, x(i))
      case default
         read(w, *, iostat=ios) x(i)
         ok = ok .and. ios == 0_int32
      endselect
   enddo
   endfunction parse_r8

   function special(w, x) result(ok)
   !< `NaN`, `Inf` or `-Inf` as a real64 (an empty word: none).
   use, intrinsic :: ieee_arithmetic, only : ieee_negative_inf, ieee_positive_inf, ieee_quiet_nan, ieee_value
   character(len=*), intent(in)  :: w  !< Word.
   real(real64),     intent(out) :: x  !< Value.
   logical                       :: ok !< A special value.

   ok = .true.
   select case (w)
   case ('NaN')
      x = ieee_value(x, ieee_quiet_nan)
   case ('Inf')
      x = ieee_value(x, ieee_positive_inf)
   case ('-Inf')
      x = ieee_value(x, ieee_negative_inf)
   case default
      x = 0.0_real64
      ok = .false.
   endselect
   endfunction special

   subroutine next_word(text, p, w)
   !< The blank-separated word at or after `p`; `p` moved past it.
   character(len=*),              intent(in)    :: text !< Text.
   integer(int32),                intent(inout) :: p    !< Position.
   character(len=:), allocatable, intent(out)   :: w    !< Word ('' at the end).
   integer(int32)                               :: q    !< Its end.

   do while (p <= len(text))
      if (text(p:p) /= ' ') exit
      p = p + 1_int32
   enddo
   q = p
   do while (q <= len(text))
      if (text(q:q) == ' ') exit
      q = q + 1_int32
   enddo
   w = text(p:q - 1_int32)
   p = q
   endsubroutine next_word

   ! private: text keys to integers

   function ix_get(ix, key) result(v)
   !< A key's value (0: absent).
   type(str_index),  intent(in) :: ix  !< Index.
   character(len=*), intent(in) :: key !< Key.
   integer(int32)               :: v   !< Value.
   integer(int32)               :: s, e !< Slot, entry.

   v = 0_int32
   if (.not. allocated(ix%slot)) return
   s = ix_slot(ix, key)
   e = ix%slot(s)
   if (e /= 0_int32) v = ix%val(e)
   endfunction ix_get

   subroutine ix_put(ix, key, v)
   !< A key's value set (added if absent).
   type(str_index),  intent(inout) :: ix  !< Index.
   character(len=*), intent(in)    :: key !< Key.
   integer(int32),   intent(in)    :: v   !< Value.
   integer(int32)                  :: s, e !< Slot, entry.

   if (.not. allocated(ix%slot)) call ix_grow(ix, 1024_int32)
   s = ix_slot(ix, key)
   e = ix%slot(s)
   if (e /= 0_int32) then
      ix%val(e) = v
      return
   endif
   if (2_int32 * (ix%n + 1_int32) > size(ix%slot, kind=int32)) then
      call ix_grow(ix, 2_int32 * size(ix%slot, kind=int32))
      s = ix_slot(ix, key)
   endif
   if (ix%nbuf + len(key, kind=int64) > len(ix%buf, kind=int64)) call buf_grow(ix, ix%nbuf + len(key, kind=int64))
   if (ix%n >= size(ix%val, kind=int32)) call entries_grow(ix)
   ix%n = ix%n + 1_int32
   ix%kstart(ix%n) = ix%nbuf + 1_int64
   ix%klen(ix%n) = len(key, kind=int32)
   ix%val(ix%n) = v
   if (len(key) > 0) ix%buf(ix%nbuf + 1_int64:ix%nbuf + len(key, kind=int64)) = key
   ix%nbuf = ix%nbuf + len(key, kind=int64)
   ix%slot(s) = ix%n
   endsubroutine ix_put

   function ix_slot(ix, key) result(s)
   !< The slot of a key: its entry's, or the empty one where it goes (linear probing).
   type(str_index),  intent(in) :: ix  !< Index.
   character(len=*), intent(in) :: key !< Key.
   integer(int32)               :: s   !< Slot (1-based).
   integer(int64)               :: h(2) !< Hash.
   integer(int32)               :: i, e, m !< Counter, entry, mask.

   h = fnv_start()
   do i = 1_int32, len(key, kind=int32)
      call fnv_word(h, iachar(key(i:i), int32))
   enddo
   m = size(ix%slot, kind=int32) - 1_int32
   s = int(iand(ieor(h(1), h(2)), int(m, int64)), int32) + 1_int32
   do
      e = ix%slot(s)
      if (e == 0_int32) return
      if (ix%klen(e) == len(key, kind=int32)) then
         if (len(key) == 0) return
         if (ix%buf(ix%kstart(e):ix%kstart(e) + int(ix%klen(e), int64) - 1_int64) == key) return
      endif
      s = iand(s, m) + 1_int32
   enddo
   endfunction ix_slot

   subroutine ix_grow(ix, n)
   !< The slots resized to `n` (a power of 2), the entries placed again.
   type(str_index), intent(inout) :: ix !< Index.
   integer(int32),  intent(in)    :: n  !< Slots.
   integer(int32)                 :: e, s !< Entry, slot.

   if (allocated(ix%slot)) deallocate(ix%slot)
   allocate(ix%slot(n))
   ix%slot = 0_int32
   if (.not. allocated(ix%val)) then
      allocate(ix%kstart(256), ix%klen(256), ix%val(256))
      allocate(character(len=4096) :: ix%buf)
   endif
   do e = 1_int32, ix%n
      s = ix_slot(ix, ix%buf(ix%kstart(e):ix%kstart(e) + int(ix%klen(e), int64) - 1_int64))
      ix%slot(s) = e
   enddo
   endsubroutine ix_grow

   subroutine buf_grow(ix, n)
   !< The keys' buffer grown to hold `n` bytes.
   type(str_index), intent(inout) :: ix !< Index.
   integer(int64),  intent(in)    :: n  !< Bytes needed.
   character(len=:), allocatable  :: grown !< Grown.

   allocate(character(len=max(2_int64 * len(ix%buf, kind=int64), n)) :: grown)
   if (ix%nbuf > 0_int64) grown(1:ix%nbuf) = ix%buf(1:ix%nbuf)
   ix%buf = grown ! not move_alloc (nvfortran 26.9: as `append`)
   endsubroutine buf_grow

   subroutine entries_grow(ix)
   !< The entries' arrays doubled.
   type(str_index), intent(inout) :: ix   !< Index.
   integer(int64),  allocatable   :: i8(:) !< Grown.
   integer(int32),  allocatable   :: i4(:) !< Grown.

   allocate(i8(2 * size(ix%kstart)))
   i8(1:ix%n) = ix%kstart(1:ix%n)
   call move_alloc(i8, ix%kstart)
   allocate(i4(2 * size(ix%klen)))
   i4(1:ix%n) = ix%klen(1:ix%n)
   call move_alloc(i4, ix%klen)
   allocate(i4(2 * size(ix%val)))
   i4(1:ix%n) = ix%val(1:ix%n)
   call move_alloc(i4, ix%val)
   endsubroutine entries_grow
endmodule figure_test_expect
