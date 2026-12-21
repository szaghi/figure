!< figure_test_alloc_counter.inc, the heap allocation counter's body (tests only): see figure_test_plot_alloc_counter.
!<
!< Included by figure_test_plot_alloc_counter (src/tests) and figure_test_alloc_counter (src/tests/recorded), the same
!< counter under two names: fpm finds a test's own modules only in its main source's directory (szaghi/figure#15 P27,
!< K12). A program uses one of them, never both: each defines the C library's allocator entry points.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_int, c_intptr_t, c_long, c_new_line, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64

implicit none
private
public :: alloc_arm, alloc_disarm, alloc_count, alloc_foreign, alloc_snapshot, ALLOC_COUNTED

#if defined(__APPLE__) || defined(_WIN32)
logical, parameter :: ALLOC_COUNTED = .false. !< Allocations are counted (glibc only).
#else
logical, parameter :: ALLOC_COUNTED = .true.  !< Allocations are counted (glibc only).
#endif

integer(c_int), parameter :: TRACES = 8_c_int      !< Allocations whose call stack is printed.
integer(c_int), parameter :: DEPTH = 24_c_int      !< Frames of a stack.
integer(c_int), parameter :: ENOMEM = 12_c_int     !< errno ENOMEM.
integer,        parameter :: MAX_RANGES = 1024   !< Code ranges a snapshot keeps.

logical         :: armed = .false.   !< Counting.
logical         :: inside = .false.  !< In a trace (its own allocations not counted).
integer(c_long) :: owner = 0_c_long  !< The thread counted (pthread_t).
integer(int64)  :: counted = 0_int64 !< Allocations counted (of the program's own code, after `alloc_snapshot`).
integer(int64)  :: foreign = 0_int64 !< Allocations whose stack enters code loaded after `alloc_snapshot`.
logical         :: snapped = .false. !< `alloc_snapshot` called.
integer         :: nranges = 0       !< Code ranges of the snapshot.
integer(c_intptr_t) :: range_lo(MAX_RANGES) !< A range's first address.
integer(c_intptr_t) :: range_hi(MAX_RANGES) !< Its end (excluded).
integer(c_int)  :: traced = 0_c_int  !< Stacks printed.
type(c_ptr)     :: frames(DEPTH)     !< A stack's return addresses.

#if !(defined(__APPLE__) || defined(_WIN32))
interface
   function libc_malloc(n) result(p) bind(C, name='__libc_malloc')
   !< glibc's `malloc`.
   import :: c_ptr, c_size_t
   implicit none
   integer(c_size_t), value :: n !< Bytes.
   type(c_ptr)              :: p !< Block.
   endfunction libc_malloc

   function libc_calloc(m, n) result(p) bind(C, name='__libc_calloc')
   !< glibc's `calloc`.
   import :: c_ptr, c_size_t
   implicit none
   integer(c_size_t), value :: m, n !< Elements, bytes each.
   type(c_ptr)              :: p    !< Block.
   endfunction libc_calloc

   function libc_realloc(q, n) result(p) bind(C, name='__libc_realloc')
   !< glibc's `realloc`.
   import :: c_ptr, c_size_t
   implicit none
   type(c_ptr),       value :: q !< Block.
   integer(c_size_t), value :: n !< Bytes.
   type(c_ptr)              :: p !< Block.
   endfunction libc_realloc

   function libc_memalign(a, n) result(p) bind(C, name='__libc_memalign')
   !< glibc's `memalign`.
   import :: c_ptr, c_size_t
   implicit none
   integer(c_size_t), value :: a, n !< Alignment, bytes.
   type(c_ptr)              :: p    !< Block.
   endfunction libc_memalign

   function pthread_self() result(t) bind(C, name='pthread_self')
   !< The calling thread.
   import :: c_long
   implicit none
   integer(c_long) :: t !< pthread_t.
   endfunction pthread_self

   function backtrace(buffer, size) result(n) bind(C, name='backtrace')
   !< glibc's `backtrace`.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    intent(inout) :: buffer(*) !< Return addresses.
   integer(c_int), value         :: size      !< Room.
   integer(c_int)                :: n         !< Frames.
   endfunction backtrace

   subroutine backtrace_symbols_fd(buffer, size, fd) bind(C, name='backtrace_symbols_fd')
   !< glibc's `backtrace_symbols_fd`.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    intent(in) :: buffer(*) !< Return addresses.
   integer(c_int), value      :: size      !< Frames.
   integer(c_int), value      :: fd        !< File descriptor.
   endsubroutine backtrace_symbols_fd

   function c_write(fd, buffer, n) result(r) bind(C, name='write')
   !< POSIX `write`.
   import :: c_char, c_int, c_long, c_size_t
   implicit none
   integer(c_int),         value      :: fd        !< File descriptor.
   character(kind=c_char), intent(in) :: buffer(*) !< Bytes.
   integer(c_size_t),      value      :: n         !< Bytes to write.
   integer(c_long)                    :: r         !< Bytes written.
   endfunction c_write
endinterface
#endif

contains
   subroutine alloc_arm()
   !< Count the calling thread's allocations from now (the count reset).
   integer(c_int) :: n !< Frames.

   counted = 0_int64
   foreign = 0_int64
   traced = 0_c_int
#if !(defined(__APPLE__) || defined(_WIN32))
   n = backtrace(frames, DEPTH) ! its first call loads the unwinder (allocating): before counting
   owner = pthread_self()
   armed = .true.
#else
   n = 0_c_int
#endif
   endsubroutine alloc_arm

   subroutine alloc_disarm()
   !< Stop counting.

   armed = .false.
   endsubroutine alloc_disarm

   function alloc_count() result(n)
   !< Allocations counted since the last `alloc_arm`: after `alloc_snapshot`, those of the program's own code only.
   integer(int64) :: n !< Allocations.

   n = counted
   endfunction alloc_count

   function alloc_foreign() result(n)
   !< Allocations since the last `alloc_arm` whose call stack enters code mapped after `alloc_snapshot` (a library
   !< loaded later, as the GL driver, or code generated at run time, as llvmpipe's): not in `alloc_count`.
   integer(int64) :: n !< Allocations.

   n = foreign
   endfunction alloc_foreign

   subroutine alloc_snapshot()
   !< The code mapped now (the executable and the libraries loaded with it, from /proc/self/maps): call it first in
   !< the program, before a library is loaded at run time. From then on an allocation whose call stack has a return
   !< address outside that code is counted apart (`alloc_foreign`).
   character(len=1024) :: line          !< A line of the map: `start-end perms offset device inode path`.
   integer             :: u, ios, d, sp !< Unit, status, the dash, the first blank.
   integer(int64)      :: lo, hi        !< A mapping's addresses.

   nranges = 0
#if !(defined(__APPLE__) || defined(_WIN32))
   open(newunit=u, file='/proc/self/maps', action='read', status='old', iostat=ios)
   if (ios /= 0) return
   do
      read(u, '(A)', iostat=ios) line
      if (ios /= 0) exit
      d = index(line, '-')
      sp = index(line, ' ')
      if (d < 2 .or. sp < d + 2 .or. sp - d - 1 > 16) cycle
      if (line(sp+3:sp+3) /= 'x') cycle                  ! executable mappings only
      if (sp - d - 1 == 16 .and. line(d+1:d+1) >= '8') cycle ! the kernel's (vsyscall): above the signed range
      read(line(1:d-1), '(Z16)', iostat=ios) lo
      if (ios /= 0) cycle
      read(line(d+1:sp-1), '(Z16)', iostat=ios) hi
      if (ios /= 0) cycle
      if (nranges == MAX_RANGES) exit
      nranges = nranges + 1
      range_lo(nranges) = int(lo, c_intptr_t)
      range_hi(nranges) = int(hi, c_intptr_t)
   enddo
   close(u)
   snapped = nranges > 0
#endif
   endsubroutine alloc_snapshot
#if !(defined(__APPLE__) || defined(_WIN32))

   subroutine note()
   !< An allocation: counted if armed, on the armed thread; the first ones' stacks printed.
   character(kind=c_char, len=*), parameter :: HEAD = 'figure_test_plot_alloc_counter: an allocation counted' &
                                                      //c_new_line !< A stack's header.
   integer(c_int)                          :: n    !< Frames.
   integer(c_long)                         :: r    !< Bytes written.

   if (.not. armed) return
   if (inside) return
   if (pthread_self() /= owner) return
   if (snapped) then
      inside = .true.
      n = backtrace(frames, DEPTH)
      if (.not. own_stack(n)) then
         foreign = foreign + 1_int64
         inside = .false.
         return
      endif
      inside = .false.
   endif
   counted = counted + 1_int64
   if (traced >= TRACES) return
   inside = .true.
   traced = traced + 1_c_int
   r = c_write(2_c_int, HEAD, len(HEAD, c_size_t))
   n = backtrace(frames, DEPTH)
   call backtrace_symbols_fd(frames, n, 2_c_int)
   inside = .false.
   endsubroutine note

   function own_stack(n) result(own)
   !< Every return address of the stack's first n frames lies in the code of the snapshot.
   integer(c_int), intent(in) :: n   !< Frames.
   logical                    :: own !< The program's own.
   integer(c_intptr_t)        :: a   !< An address.
   integer                    :: i, k !< Counters.

   own = .true.
   do i = 1, int(n)
      a = transfer(frames(i), a)
      do k = 1, nranges
         if (a >= range_lo(k) .and. a < range_hi(k)) exit
      enddo
      if (k > nranges) then
         own = .false.
         return
      endif
   enddo
   endfunction own_stack

   function hook_malloc(n) result(p) bind(C, name='malloc')
   !< `malloc`.
   integer(c_size_t), value :: n !< Bytes.
   type(c_ptr)              :: p !< Block.

   call note()
   p = libc_malloc(n)
   endfunction hook_malloc

   function hook_calloc(m, n) result(p) bind(C, name='calloc')
   !< `calloc`.
   integer(c_size_t), value :: m, n !< Elements, bytes each.
   type(c_ptr)              :: p    !< Block.

   call note()
   p = libc_calloc(m, n)
   endfunction hook_calloc

   function hook_realloc(q, n) result(p) bind(C, name='realloc')
   !< `realloc`.
   type(c_ptr),       value :: q !< Block.
   integer(c_size_t), value :: n !< Bytes.
   type(c_ptr)              :: p !< Block.

   call note()
   p = libc_realloc(q, n)
   endfunction hook_realloc

   function hook_memalign(a, n) result(p) bind(C, name='memalign')
   !< `memalign`.
   integer(c_size_t), value :: a, n !< Alignment, bytes.
   type(c_ptr)              :: p    !< Block.

   call note()
   p = libc_memalign(a, n)
   endfunction hook_memalign

   function hook_aligned_alloc(a, n) result(p) bind(C, name='aligned_alloc')
   !< `aligned_alloc`.
   integer(c_size_t), value :: a, n !< Alignment, bytes.
   type(c_ptr)              :: p    !< Block.

   call note()
   p = libc_memalign(a, n)
   endfunction hook_aligned_alloc

   function hook_posix_memalign(q, a, n) result(r) bind(C, name='posix_memalign')
   !< `posix_memalign`.
   type(c_ptr),       intent(out) :: q    !< Block.
   integer(c_size_t), value       :: a, n !< Alignment, bytes.
   integer(c_int)                 :: r    !< 0, or ENOMEM.

   call note()
   q = libc_memalign(a, n)
   r = 0_c_int
   if (.not. c_associated(q)) r = ENOMEM
   endfunction hook_posix_memalign
#endif
