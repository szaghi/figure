!< figure_test_plot_alloc_counter, a count of the heap allocations a thread makes between two calls (tests only).
module figure_test_plot_alloc_counter
!< figure_test_plot_alloc_counter, a count of the heap allocations a thread makes between two calls (tests only).
!<
!< szaghi/figure#15 P10, step 9 (ADR 0001: no allocation per item per frame in the plot frame). The C library's
!< allocator entry points, `malloc`, `calloc`, `realloc`, `posix_memalign`, `aligned_alloc` and `memalign`, are defined
!< here (`bind(C)` with their C names) and forward to glibc's own (`__libc_malloc`, `__libc_calloc`, `__libc_realloc`,
!< `__libc_memalign`, exported by glibc for this use): a program linking this module takes every allocation of the
!< process through them, the Fortran run-time's (gfortran's, nvfortran's, ifx's ALLOCATE and character temporaries),
!< Dear ImGui's and the C++ library's, since an executable's definition of a symbol comes first in the dynamic
!< linker's lookup. `free` stays glibc's: every block still comes from glibc's allocator. Between `alloc_arm` and
!< `alloc_disarm` the allocations of the thread that armed it are counted (other threads, a GL driver's, are not);
!< the first `TRACES` of them print their call stack on standard error (glibc's `backtrace_symbols_fd`: no
!< allocation; addresses resolved with `addr2line -f -e <program> <offset>`). Linux with glibc only.
!<
!< `alloc_snapshot`, called first in a program, keeps the code mapped then (the executable and the libraries loaded
!< with it, from /proc/self/maps). From then on an allocation whose call stack has a return address outside that code
!< (a library loaded at run time, as the GL driver SDL loads, or code generated at run time, as llvmpipe's) is counted
!< apart, by `alloc_foreign`, not by `alloc_count`: the program's own allocations are checked without the driver's,
!< whose number is the machine's (szaghi/figure#20). Each counted allocation then takes a `backtrace`.
!<
!< Only test programs use this module: linked into a library, it would take every program's allocations.
!<
!< On macOS and Windows (`__APPLE__`, `_WIN32`: fobos' $OS_DEFINES for gfortran) there is no glibc to forward to: the
!< module counts nothing (`ALLOC_COUNTED` false, `alloc_count` 0), and its tests skip the checks of the count.
#include "figure_test_alloc_counter.inc"
endmodule figure_test_plot_alloc_counter
