!< foresight_sys, minimal libc interop for the services standard Fortran lacks.
module foresight_sys
!< foresight_sys, minimal libc interop for the services standard Fortran lacks.
!<
!< Standard Fortran has neither a file rename nor a sub-second sleep. Both are needed by the live (watch) mode: the
!< output page is rewritten into a temporary file and atomically renamed over the published one (the browser must
!< never read a half-written page), and data files are polled at a fixed cadence. Nor can it read the output of a
!< shell command (gnuplot's `system("command")`): `command_output` reads it through a pipe.
!< `publish_file` closes a file written under a temporary name and renames it over the published one, unless writing
!< it failed: the published one is then left as it was.
!<
!< @note POSIX only for now: `rename` replaces an existing destination atomically on POSIX, whereas on Windows the C
!< runtime `rename` fails if the destination exists; `nanosleep` and `popen` are POSIX. The `timespec` layout assumes an LP64 ABI
!< (`time_t` and `long` both 64 bit), true on Linux and macOS x86_64/aarch64.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_int, c_long, c_null_char, c_ptr, c_size_t
use penf, only : I4P, I8P

implicit none
private
public :: command_output
public :: publish_file
public :: rename_file
public :: sleep_ms

type, bind(C) :: timespec
   !< POSIX `struct timespec`.
   integer(c_long) :: tv_sec  = 0_c_long !< Seconds.
   integer(c_long) :: tv_nsec = 0_c_long !< Nanoseconds, in [0, 999999999].
endtype timespec

interface
   function c_rename(old, new) result(ierr) bind(C, name='rename')
   !< C `int rename(const char *old, const char *new)`.
   import :: c_char, c_int
   character(kind=c_char), intent(in) :: old(*) !< Old path, null-terminated.
   character(kind=c_char), intent(in) :: new(*) !< New path, null-terminated.
   integer(c_int)                     :: ierr   !< 0 on success, -1 on error.
   endfunction c_rename

   function c_fopen(path, mode) result(stream) bind(C, name='fopen')
   !< C `FILE *fopen(const char *path, const char *mode)`.
   import :: c_char, c_ptr
   character(kind=c_char), intent(in) :: path(*) !< Path, null-terminated.
   character(kind=c_char), intent(in) :: mode(*) !< `w`, null-terminated.
   type(c_ptr)                        :: stream  !< Stream, null on error.
   endfunction c_fopen

   function c_fseek(stream, offset, whence) result(ierr) bind(C, name='fseek')
   !< C `int fseek(FILE *stream, long offset, int whence)`.
   import :: c_int, c_long, c_ptr
   type(c_ptr),     intent(in), value :: stream !< Stream.
   integer(c_long), intent(in), value :: offset !< Offset.
   integer(c_int),  intent(in), value :: whence !< From where.
   integer(c_int)                     :: ierr   !< 0 on success.
   endfunction c_fseek

   function c_ftell(stream) result(offset) bind(C, name='ftell')
   !< C `long ftell(FILE *stream)`.
   import :: c_long, c_ptr
   type(c_ptr), intent(in), value :: stream !< Stream.
   integer(c_long)                :: offset !< Position, -1 on error.
   endfunction c_ftell

   function c_fclose(stream) result(ierr) bind(C, name='fclose')
   !< C `int fclose(FILE *stream)`.
   import :: c_int, c_ptr
   type(c_ptr), intent(in), value :: stream !< Stream.
   integer(c_int)                 :: ierr   !< 0 on success.
   endfunction c_fclose

   function c_remove(path) result(ierr) bind(C, name='remove')
   !< C `int remove(const char *path)`.
   import :: c_char, c_int
   character(kind=c_char), intent(in) :: path(*) !< Path, null-terminated.
   integer(c_int)                     :: ierr    !< 0 on success, -1 on error.
   endfunction c_remove

   function c_nanosleep(req, rem) result(ierr) bind(C, name='nanosleep')
   !< C `int nanosleep(const struct timespec *req, struct timespec *rem)`.
   import :: c_int, timespec
   type(timespec), intent(in)  :: req  !< Requested interval.
   type(timespec), intent(out) :: rem  !< Remaining interval if interrupted.
   integer(c_int)              :: ierr !< 0 on success, -1 on error or interruption.
   endfunction c_nanosleep

   function c_popen(command, mode) result(stream) bind(C, name='popen')
   !< C `FILE *popen(const char *command, const char *mode)`.
   import :: c_char, c_ptr
   character(kind=c_char), intent(in) :: command(*) !< Shell command, null-terminated.
   character(kind=c_char), intent(in) :: mode(*)    !< `r`, null-terminated.
   type(c_ptr)                        :: stream     !< Pipe, null on error.
   endfunction c_popen

   function c_fread(buffer, size, count, stream) result(items) bind(C, name='fread')
   !< C `size_t fread(void *ptr, size_t size, size_t nmemb, FILE *stream)`.
   import :: c_char, c_ptr, c_size_t
   character(kind=c_char), intent(out)       :: buffer(*) !< Bytes read.
   integer(c_size_t),      intent(in), value :: size      !< Item size.
   integer(c_size_t),      intent(in), value :: count     !< Items wanted.
   type(c_ptr),            intent(in), value :: stream    !< Stream.
   integer(c_size_t)                         :: items     !< Items read.
   endfunction c_fread

   function c_pclose(stream) result(status) bind(C, name='pclose')
   !< C `int pclose(FILE *stream)`.
   import :: c_int, c_ptr
   type(c_ptr), intent(in), value :: stream !< Pipe.
   integer(c_int)                 :: status !< Wait status of the command, -1 on error.
   endfunction c_pclose
endinterface

contains
   subroutine command_output(command, output, status)
   !< Run the shell `command` (`/bin/sh -c`) and read its standard output, as gnuplot's `system("command")`.
   !<
   !< `status` is the command's exit status (0 on success), -1 if it could not run.
   character(len=*),              intent(in)  :: command !< Shell command.
   character(len=:), allocatable, intent(out) :: output  !< Its standard output.
   integer(I4P),                  intent(out) :: status  !< Exit status, -1 if it did not run.
   integer(c_size_t), parameter               :: CHUNK = 4096_c_size_t !< Bytes read at once.
   character(kind=c_char)                     :: buffer(CHUNK) !< Bytes read.
   type(c_ptr)                                :: stream  !< Pipe.
   integer(c_size_t)                          :: n       !< Bytes read.
   integer(c_int)                             :: code    !< Wait status.
   integer(I4P)                               :: k       !< Byte counter.

   output = ''
   status = -1_I4P
   stream = c_popen(command//c_null_char, 'r'//c_null_char)
   if (.not. c_associated(stream)) return
   do
      n = c_fread(buffer, 1_c_size_t, CHUNK, stream)
      if (n <= 0_c_size_t) exit
      block
         character(len=int(n, I4P)) :: piece !< Bytes as text.

         do k = 1_I4P, int(n, I4P)
            piece(k:k) = buffer(k)
         enddo
         output = output//piece
      endblock
   enddo
   code = c_pclose(stream)
   if (code == -1_c_int) return
   ! the exit status of a normal exit (WEXITSTATUS), else (a signal) the wait status
   if (iand(code, 127_c_int) == 0_c_int) then
      status = int(iand(ishft(code, -8), 255_c_int), I4P)
   else
      status = int(code, I4P)
   endif
   endsubroutine command_output

   subroutine publish_file(unit, tmp, file, iostat, iomsg, bytes)
   !< Close `unit`, connected to `tmp`, and rename `tmp` over `file`; if the writes failed (`iostat` not 0 on entry) or
   !< are found short now, delete `tmp` and leave `file` as it was.
   !<
   !< The size of `tmp` is compared with the bytes written: gfortran 16 reports neither a `write`, a `flush` nor a
   !< `close` losing data on a full disk (all return 0), nvfortran 26.9 does. A file longer than `bytes` is not short
   !< (record ends of two characters).
   integer(I4P),     intent(in)           :: unit   !< Unit, a stream one when `bytes` is absent.
   character(len=*), intent(in)           :: tmp    !< File written.
   character(len=*), intent(in)           :: file   !< File to publish.
   integer(I4P),     intent(inout)        :: iostat !< Status of the writes on entry, of the publication on exit.
   character(len=*), intent(inout)        :: iomsg  !< Its message.
   integer(I8P),     intent(in), optional :: bytes  !< Bytes written; the stream's position when absent.
   integer(I8P)                           :: wanted !< Bytes written.
   integer(I8P)                           :: found  !< Bytes in the file.
   integer(I4P)                           :: status !< I/O status.
   integer(c_int)                         :: ierr   !< C return code.

   wanted = 0_I8P
   if (present(bytes)) then
      wanted = bytes
   else
      inquire(unit=unit, pos=wanted, iostat=status)
      if (status /= 0_I4P) wanted = 1_I8P
      wanted = wanted - 1_I8P
   endif
   if (iostat == 0_I4P) flush(unit, iostat=iostat, iomsg=iomsg)
   if (iostat == 0_I4P) then
      ! by the system: gfortran's inquire answers with the unit's own count while the file is connected
      found = file_bytes(tmp)
      if (found < wanted) then
         iostat = 1_I4P
         iomsg = 'cannot write "'//tmp//'": the file is shorter than what was written (disk full?)'
      endif
   endif
   if (iostat == 0_I4P) then
      close(unit, iostat=status)
      if (status /= 0_I4P) then
         iostat = status
         iomsg = 'cannot close "'//tmp//'"'
      else
         call rename_file(tmp, file, iostat=iostat)
         if (iostat == 0_I4P) return
         iostat = 1_I4P
         iomsg = 'cannot rename "'//tmp//'" to "'//file//'"'
      endif
      call drop
   else
      ! emptied before it is closed: the close writes what is buffered, and where it cannot both gfortran and nvfortran
      ! keep the file open, its space and its descriptor lost (closed again, nvfortran frees its stream twice); and
      ! emptied after it, for its space where even a buffer does not fit (gfortran then loses the descriptor)
      call drop
      close(unit, iostat=status)
      call drop
   endif
   ierr = c_remove(tmp//c_null_char)
   contains
      subroutine drop
      !< Empty the temporary file, by its name.
      type(c_ptr) :: stream !< The file.

      stream = c_fopen(tmp//c_null_char, 'w'//c_null_char)
      if (c_associated(stream)) ierr = c_fclose(stream)
      endsubroutine drop
   endsubroutine publish_file

   function file_bytes(file) result(bytes)
   !< Size of `file` by the system, whatever a Fortran unit connected to it believes; -1 if it cannot be opened.
   character(len=*), intent(in) :: file   !< File.
   integer(I8P)                 :: bytes  !< Size.
   integer(c_int), parameter    :: SEEK_END = 2_c_int !< POSIX.
   type(c_ptr)                  :: stream !< Stream.
   integer(c_int)               :: ierr   !< C return code.

   bytes = -1_I8P
   stream = c_fopen(file//c_null_char, 'r'//c_null_char)
   if (.not. c_associated(stream)) return
   if (c_fseek(stream, 0_c_long, SEEK_END) == 0_c_int) bytes = int(c_ftell(stream), I8P)
   ierr = c_fclose(stream)
   endfunction file_bytes

   subroutine rename_file(old, new, iostat)
   !< Rename (move) file `old` to `new`, replacing `new` if it exists.
   !<
   !< On POSIX the replacement is atomic: a concurrent reader sees either the old or the new `new`, never a partial file.
   !< Both paths must be on the same filesystem.
   character(len=*), intent(in)            :: old    !< Current path.
   character(len=*), intent(in)            :: new    !< Target path.
   integer(I4P),     intent(out), optional :: iostat !< 0 on success, non-zero on failure; if absent, failure stops.
   integer(c_int)                          :: ierr   !< C return code.

   ierr = c_rename(trim(old)//c_null_char, trim(new)//c_null_char)
   if (present(iostat)) then
      iostat = int(ierr, I4P)
   elseif (ierr /= 0_c_int) then
      error stop 'foresight_sys: rename_file failed: "'//trim(old)//'" -> "'//trim(new)//'"'
   endif
   endsubroutine rename_file

   subroutine sleep_ms(milliseconds)
   !< Suspend the calling thread for at least `milliseconds` ms.
   !<
   !< An interruption by a signal resumes the sleep for the remaining interval.
   integer(I8P), intent(in) :: milliseconds !< Interval to sleep [ms]; non-positive values return immediately.
   type(timespec)           :: req          !< Requested interval.
   type(timespec)           :: rem          !< Remaining interval after an interruption.

   if (milliseconds <= 0_I8P) return
   req%tv_sec  = int(milliseconds / 1000_I8P, c_long)
   req%tv_nsec = int(mod(milliseconds, 1000_I8P) * 1000000_I8P, c_long)
   do while (c_nanosleep(req, rem) /= 0_c_int)
      req = rem
   enddo
   endsubroutine sleep_ms
endmodule foresight_sys
