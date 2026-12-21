!< figure_os_files, the file operations' operating-system layer on the Fortran path: SDL3's filesystem API and libc.
module figure_os_files
!< figure_os_files, the file operations' operating-system layer on the Fortran path: SDL3's filesystem API and libc.
!<
!< The seam of `figure_files` (szaghi/figure#15 §2, P25), in Fortran: the same names as
!< v0.9.0's src/paths/imgui/os/figure_os_files.F90 (the native layer's C++, native/figure_files.cpp: std::filesystem and the
!< system's file times) and the same semantics, statuses and messages (the system's reason comes from SDL's error
!< text where C++ gave std::error_code's). SDL3 makes, removes and inspects paths (SDL_CreateDirectory,
!< SDL_RemovePath, SDL_GetPathInfo, SDL_EnumerateDirectory) and gives the local date of a time (SDL_TimeToDateTime:
!< localtime_r on POSIX); libc sets a file's time (`utimes`; Windows: SetFileTime) and turns a local date into a time
!< (`mktime`, which SDL has no equivalent of), and tells a symbolic link (`readlink`; Windows: the reparse-point
!< attribute), which a recursive removal deletes without entering, as std::filesystem::remove_all does. Paths are
!< UTF-8 everywhere (SDL converts them on Windows); the folder walk's paths are StringiFor strings (§6). Any thread.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_funloc, c_int, c_int64_t,     &
                                        c_int32_t, c_loc, c_null_ptr, c_ptr, c_size_t
use figure_os_sdl
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_OK
use stringifor, only : string

implicit none
private
public :: os_file_exists, os_file_time, os_make_folder, os_remove, os_set_file_time

type :: name_entry
   !< A folder entry's name. A type of its own, not StringiFor's `string`: with `string` here, nvfortran 26.9 and 26.11
   !< crash (fort2, signal 11) on programs using `figure` once its plot modules are in submodules (szaghi/figure#20).
   character(len=:), allocatable :: s !< The name.
endtype name_entry

type :: name_list
   !< The names of a folder's entries (SDL_EnumerateDirectory's callback appends to it).
   type(name_entry), allocatable :: names(:) !< Names (names(1:n)).
   integer                   :: n = 0        !< Names collected.
endtype name_list

#ifdef _WIN32
character(len=*), parameter :: SEPARATORS = '/'//achar(92) !< Path separators: / and the backslash.
#else
character(len=*), parameter :: SEPARATORS = '/'  !< Path separators.
#endif
integer(c_int),   parameter :: C_ENOENT = 2_c_int !< ENOENT (every C runtime).

contains
   recursive function os_make_folder(path, path_len, parents) result(status)
   !< Make a folder (parents /= 0: its missing parents too); one already there is no error.
   character(kind=c_char), intent(in) :: path(*)  !< Path, UTF-8.
   integer(c_int), value              :: path_len !< Its length.
   integer(c_int), value              :: parents  !< Make the missing parents.
   integer(c_int)                     :: status   !< Status.
   character(len=:), allocatable      :: s        !< The path.
   type(sdl_path_info)                :: info     !< What is there.
   type(sdl_path_info)                :: pinfo    !< What is at its parent.
   type(string)                       :: parent   !< Its parent folder.

   s = text(path, path_len)
   if (len(s) == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'figure_make_folder: the path is empty')
      return
   endif
   if (SDL_GetPathInfo(os_cstr(s), info)) then
      if (info%type == SDL_PATHTYPE_DIRECTORY) then ! there already
         status = FIG_OK
      else
         status = os_fail(FIG_ERR_FAILED, "figure_make_folder: '"//s//"' exists and is not a folder")
      endif
      return
   endif
   parent = parent_of(s)
   if (.not. SDL_GetPathInfo(os_cstr(parent%chars()), pinfo)) then ! a missing parent
      if (parents == 0_c_int) then
         status = os_fail(FIG_ERR_FAILED, "figure_make_folder: '"//s//"': "//os_strerror(C_ENOENT))
         return
      endif
      ! made first, here: SDL_CreateDirectory makes the missing parents on Linux and macOS, not on Windows
      if (parent%chars() /= s .and. parent%chars() /= '.') then
         status = os_make_folder(parent%chars(), int(len(parent%chars()), c_int), parents)
         if (status /= FIG_OK) return
      endif
   endif
   if (.not. SDL_CreateDirectory(os_cstr(s))) then
      status = os_fail(FIG_ERR_FAILED, "figure_make_folder: '"//s//"': "//os_sdl_error())
      return
   endif
   status = FIG_OK
   endfunction os_make_folder

   recursive function os_remove(path, path_len, recursive) result(status)
   !< Remove a file or an empty folder (recursive /= 0: a tree, its symbolic links removed, not entered); a missing
   !< path is no error (as rm -f).
   character(kind=c_char), intent(in) :: path(*)   !< Path, UTF-8.
   integer(c_int), value              :: path_len  !< Its length.
   integer(c_int), value              :: recursive !< Remove a tree.
   integer(c_int)                     :: status    !< Status.
   character(len=:), allocatable      :: s         !< The path.
   type(sdl_path_info)                :: info      !< What is there.
   type(string)                       :: p         !< The path, for the walk.
   logical                            :: ok        !< Removed.

   s = text(path, path_len)
   if (len(s) == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'figure_remove: the path is empty')
      return
   endif
   if (.not. is_link(s)) then
      if (.not. SDL_GetPathInfo(os_cstr(s), info)) then ! nothing to remove: not an error, as rm -f
         status = FIG_OK
         return
      endif
   endif
   if (recursive /= 0_c_int) then
      p = s
      call remove_tree(p, ok)
   else
      ok = SDL_RemovePath(os_cstr(s))
   endif
   if (.not. ok) then
      status = os_fail(FIG_ERR_FAILED, "figure_remove: '"//s//"': "//os_sdl_error())
      return
   endif
   status = FIG_OK
   endfunction os_remove

   recursive function os_set_file_time(path, path_len, when, when_len) result(status)
   !< Set a path's modification time to a local time 'YYYY-MM-DD hh:mm[:ss]'.
   character(kind=c_char), intent(in) :: path(*)  !< Path, UTF-8.
   integer(c_int), value              :: path_len !< Its length.
   character(kind=c_char), intent(in) :: when(*)  !< Local time.
   integer(c_int), value              :: when_len !< Its length.
   integer(c_int)                     :: status   !< Status.
   character(len=:), allocatable      :: s        !< The path.
   character(len=:), allocatable      :: w        !< The time.
   integer(c_int64_t)                 :: t        !< Seconds since the epoch.
#ifdef _WIN32
   type(c_ptr)                        :: wide     !< The path, UTF-16.
   type(c_ptr)                        :: h        !< The file's handle.
   type(w_filetime)                   :: ft       !< The time, Windows' ticks.
   integer(c_int64_t)                 :: ticks    !< 100 ns since 1601.
   integer(c_int32_t)                 :: halves(2) !< Its two halves.
   integer(c_int)                     :: r        !< SetFileTime's answer.
   integer(c_int)                     :: rc       !< CloseHandle's answer.
#else
   type(c_timeval)                    :: tv(2)    !< Access and modification times.
#endif

   s = text(path, path_len)
   w = text(when, when_len)
   if (.not. parse_local_time(w, t)) then
      status = os_fail(FIG_ERR_ARGUMENT, "figure_set_file_time: '"//w//"' is not a local time 'YYYY-MM-DD hh:mm[:ss]'")
      return
   endif
#ifdef _WIN32
   wide = SDL_iconv_string(os_cstr('UTF-16LE'), os_cstr('UTF-8'), os_cstr(s), int(len(s) + 1, c_size_t))
   h = w_create_file(wide, W_FILE_WRITE_ATTRIBUTES, W_FILE_SHARE_ALL, c_null_ptr, W_OPEN_EXISTING,          &
                     W_FILE_FLAG_BACKUP_SEMANTICS, c_null_ptr) ! a folder too
   call SDL_free(wide)
   if (transfer(h, 0_c_int64_t) == W_INVALID_HANDLE) then
      status = os_fail(FIG_ERR_FAILED, "figure_set_file_time: '"//s//"' cannot be opened")
      return
   endif
   ticks = (t + 11644473600_c_int64_t) * 10000000_c_int64_t
   halves = transfer(ticks, halves) ! Windows is little-endian: the low half first
   ft%low = halves(1)
   ft%high = halves(2)
   r = w_set_file_time(h, c_null_ptr, ft, ft)
   rc = w_close_handle(h)
   if (r == 0_c_int) then
      status = os_fail(FIG_ERR_FAILED, "figure_set_file_time: '"//s//"': SetFileTime failed")
      return
   endif
#else
   tv(1)%tv_sec = t
   tv(2)%tv_sec = t
   if (c_utimes(os_cstr(s), tv) /= 0_c_int) then
      status = os_fail(FIG_ERR_FAILED, "figure_set_file_time: '"//s//"': "//os_strerror(os_errno()))
      return
   endif
#endif
   status = FIG_OK
   endfunction os_set_file_time

   recursive function os_file_time(path, path_len, out) result(status)
   !< A path's modification time, 'YYYY-MM-DD hh:mm:ss' local, into the 19 characters of out (blank on a failure).
   character(kind=c_char), intent(in)    :: path(*)  !< Path, UTF-8.
   integer(c_int), value                 :: path_len !< Its length.
   character(kind=c_char), intent(inout) :: out(19)  !< The time.
   integer(c_int)                        :: status   !< Status.
   character(len=:), allocatable         :: s        !< The path.
   type(sdl_path_info)                   :: info     !< Its times.
   type(sdl_date_time)                   :: dt       !< Its modification time, local.
   integer(c_int64_t)                    :: secs     !< Seconds since the epoch (floor, as stat's st_mtime).
   character(len=19)                     :: t        !< The time as text.
   integer                               :: k        !< Character.

   s = text(path, path_len)
   out = ' '
   if (.not. SDL_GetPathInfo(os_cstr(s), info)) then
      status = os_fail(FIG_ERR_FAILED, "figure_file_time: '"//s//"': "//os_sdl_error())
      return
   endif
   secs = info%modify_time / 1000000000_c_int64_t
   if (secs * 1000000000_c_int64_t > info%modify_time) secs = secs - 1_c_int64_t
   if (.not. SDL_TimeToDateTime(secs * 1000000000_c_int64_t, dt, .true._c_bool)) then
      status = os_fail(FIG_ERR_FAILED, "figure_file_time: '"//s//"': no local time")
      return
   endif
   if (dt%year < 1000_c_int .or. dt%year > 9999_c_int) then ! strftime's %Y: not 4 digits
      status = os_fail(FIG_ERR_FAILED, "figure_file_time: '"//s//"': the time does not format")
      return
   endif
   t = zero_padded(dt%year, 4)//'-'//zero_padded(dt%month, 2)//'-'//zero_padded(dt%day, 2)//' '//                  &
       zero_padded(dt%hour, 2)//':'//zero_padded(dt%minute, 2)//':'//zero_padded(dt%second, 2)
   do k = 1, 19
      out(k) = t(k:k)
   enddo
   status = FIG_OK
   endfunction os_file_time

   recursive function os_file_exists(path, path_len) result(exists)
   !< 1 if the path exists (a file or a folder; a symbolic link followed), else 0.
   character(kind=c_char), intent(in) :: path(*)  !< Path, UTF-8.
   integer(c_int), value              :: path_len !< Its length.
   integer(c_int)                     :: exists   !< 1 or 0.
   type(sdl_path_info)                :: info     !< What is there.

   exists = 0_c_int
   if (path_len <= 0_c_int) return
   if (SDL_GetPathInfo(os_cstr(text(path, path_len)), info)) exists = 1_c_int
   endfunction os_file_exists

   ! ---- the tree's removal -------------------------------------------------------------------------------------------
   recursive subroutine remove_tree(p, ok)
   !< Remove `p` and, a folder, everything in it (a symbolic link is removed, not entered).
   type(string), intent(in)  :: p    !< Path.
   logical,      intent(out) :: ok   !< Every entry removed.
   type(sdl_path_info)       :: info !< What is there.
   type(name_list), target   :: list !< The folder's entries.
   type(string)              :: child !< An entry's path.
   integer                   :: k    !< Entry.

   ok = .true.
   if (.not. is_link(p%chars())) then
      if (SDL_GetPathInfo(os_cstr(p%chars()), info)) then
         if (info%type == SDL_PATHTYPE_DIRECTORY) then
            allocate(list%names(16))
            if (.not. SDL_EnumerateDirectory(os_cstr(p%chars()), c_funloc(collect), c_loc(list))) then
               ok = .false.
               return
            endif
            do k = 1, list%n
               child = p%chars()//'/'//list%names(k)%s
               call remove_tree(child, ok)
               if (.not. ok) return
            enddo
         endif
      endif
   endif
   ok = SDL_RemovePath(os_cstr(p%chars()))
   endsubroutine remove_tree

   recursive function collect(userdata, dirname, fname) result(next) bind(C, name='figure_os_files_collect')
   !< SDL_EnumerateDirectory's callback: the entry's name appended to the list.
   type(c_ptr), value                 :: userdata  !< The list (name_list).
   character(kind=c_char), intent(in) :: dirname(*) !< The folder (not used: the walk knows it).
   character(kind=c_char), intent(in) :: fname(*)  !< The entry's name, NUL-terminated.
   integer(c_int)                     :: next      !< SDL_ENUM_CONTINUE.
   type(name_list), pointer           :: list      !< The list.
   type(name_entry), allocatable      :: grown(:)  !< The list, grown.
   integer                            :: k         !< Entry.
   integer                            :: n         !< The name's length.

   call c_f_pointer(userdata, list)
   if (list%n == size(list%names)) then
      allocate(grown(2 * size(list%names)))
      do k = 1, list%n
         grown(k) = list%names(k)
      enddo
      if (allocated(list%names)) deallocate(list%names) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(grown, list%names)
   endif
   n = 0
   do while (fname(n + 1) /= achar(0, c_char))
      n = n + 1
   enddo
   list%n = list%n + 1
   list%names(list%n)%s = text(fname, int(n, c_int))
   next = SDL_ENUM_CONTINUE
   endfunction collect

   recursive function is_link(s) result(yes)
   !< True when `s` is a symbolic link (Windows: a reparse point, a junction too).
   character(len=*), intent(in)  :: s    !< Path.
   logical                       :: yes  !< A link.
#ifdef _WIN32
   type(c_ptr)                   :: wide !< The path, UTF-16.
   integer(c_int32_t)            :: a    !< Its attributes.

   wide = SDL_iconv_string(os_cstr('UTF-16LE'), os_cstr('UTF-8'), os_cstr(s), int(len(s) + 1, c_size_t))
   a = w_get_file_attributes(wide)
   call SDL_free(wide)
   yes = a /= W_INVALID_FILE_ATTRIBUTES .and. iand(a, W_FILE_ATTRIBUTE_REPARSE_POINT) /= 0
#else
   character(kind=c_char)        :: buf(1) !< readlink's buffer (not read).

   yes = c_readlink(os_cstr(s), buf, 1_c_size_t) >= 0
#endif
   endfunction is_link

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   recursive function parse_local_time(s, t) result(ok)
   !< "YYYY-MM-DD hh:mm" or "YYYY-MM-DD hh:mm:ss", a local time, to seconds since the epoch; false when malformed or
   !< not a date (2026-02-30), as the C++'s parse_local_time (mktime with the local rule deciding daylight time).
   character(len=*),   intent(in)  :: s    !< Text.
   integer(c_int64_t), intent(out) :: t    !< Seconds since the epoch.
   logical                         :: ok   !< Well formed and a date.
   type(c_tm)                      :: tm   !< Local time.
   integer                         :: i    !< Character.
   logical                         :: sep  !< A separator's place.
   character                       :: want !< The separator there.
   integer(c_int)                  :: year, mon, mday !< The date asked.

   ok = .false.
   t = 0_c_int64_t
   if (len(s) /= 16 .and. len(s) /= 19) return
   do i = 0, len(s) - 1
      sep = i == 4 .or. i == 7 .or. i == 10 .or. i == 13 .or. i == 16
      if (sep) then
         want = '-'
         if (i == 10) want = ' '
         if (i == 13 .or. i == 16) want = ':'
         if (s(i + 1:i + 1) /= want) return
      elseif (s(i + 1:i + 1) < '0' .or. s(i + 1:i + 1) > '9') then
         return
      endif
   enddo
   tm%tm_year = num(1, 4) - 1900_c_int
   tm%tm_mon = num(6, 2) - 1_c_int
   tm%tm_mday = num(9, 2)
   tm%tm_hour = num(12, 2)
   tm%tm_min = num(15, 2)
   tm%tm_sec = 0_c_int
   if (len(s) == 19) tm%tm_sec = num(18, 2)
   tm%tm_isdst = -1_c_int ! the local rule decides
   if (tm%tm_mon < 0 .or. tm%tm_mon > 11 .or. tm%tm_mday < 1 .or. tm%tm_mday > 31 .or. tm%tm_hour > 23 .or.     &
       tm%tm_min > 59 .or. tm%tm_sec > 59) return
   year = tm%tm_year
   mon = tm%tm_mon
   mday = tm%tm_mday
   t = c_mktime(tm)
   ok = t /= -1_c_int64_t .and. tm%tm_year == year .and. tm%tm_mon == mon .and. tm%tm_mday == mday
   contains
      recursive function num(at, n) result(v)
      !< The digits s(at:at+n-1) as a number.
      integer, intent(in) :: at !< First digit.
      integer, intent(in) :: n  !< Digits.
      integer(c_int)      :: v  !< Value.
      integer             :: k  !< Digit.

      v = 0_c_int
      do k = at, at + n - 1
         v = 10_c_int * v + int(ichar(s(k:k)) - ichar('0'), c_int)
      enddo
      endfunction num
   endfunction parse_local_time

   pure recursive function zero_padded(v, n) result(d)
   !< `v` (non-negative) in `n` digits, zero-padded (no Fortran I/O: any thread).
   integer(c_int), intent(in) :: v !< Value.
   integer,        intent(in) :: n !< Digits.
   character(len=n)           :: d !< Its digits.
   integer(c_int)             :: r !< What is left.
   integer                    :: k !< Digit.

   r = max(v, 0_c_int)
   do k = n, 1, -1
      d(k:k) = achar(48 + int(mod(r, 10_c_int)))
      r = r / 10_c_int
   enddo
   endfunction zero_padded

   recursive function parent_of(s) result(parent)
   !< The folder holding `s` (its trailing separators ignored): '.' for a bare name, the root for a name under it.
   character(len=*), intent(in) :: s      !< Path.
   type(string)                 :: parent !< Its parent.
   integer                      :: e      !< Its last character not a separator.
   integer                      :: k      !< The last separator before it.

   e = len(s)
   do while (e > 1)
      if (index(SEPARATORS, s(e:e)) == 0) exit
      e = e - 1
   enddo
   k = scan(s(1:e), SEPARATORS, back=.true.)
   if (k == 0) then
      parent = '.'
   elseif (k == 1) then
      parent = s(1:1)
   else
      parent = s(1:k - 1)
   endif
   endfunction parent_of

   recursive function text(b, n) result(t)
   !< The first `n` bytes of `b` as text (none for a negative `n`).
   character(kind=c_char), intent(in) :: b(*) !< Bytes.
   integer(c_int),         intent(in) :: n    !< Their count.
   character(len=:), allocatable      :: t    !< Text.
   integer(c_int)                     :: i    !< Byte.

   allocate(character(len=max(n, 0_c_int)) :: t)
   do i = 1_c_int, n
      t(i:i) = b(i)
   enddo
   endfunction text
endmodule figure_os_files
