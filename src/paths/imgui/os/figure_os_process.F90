!< figure_os_process, the processes' operating-system layer on the current path: native/figure_process.cpp.
module figure_os_process
!< figure_os_process, the processes' operating-system layer on the current path: native/figure_process.cpp.
!<
!< The seam of `figure_process` (szaghi/figure#15 §2, P25): the same names on both paths. Here they are the native
!< layer's C++ (fig_process_*, figure_c_native); src/paths/fortran/os/figure_os_process.F90 implements them in
!< Fortran over SDL3 and libc.
use figure_c_native, only : os_process_info => fig_process_info, os_process_kill => fig_process_kill,             &
                            os_process_pending => fig_process_pending, os_process_release => fig_process_release, &
                            os_process_start => fig_process_start, os_process_take => fig_process_take

implicit none
private
public :: os_process_info, os_process_kill, os_process_pending, os_process_release, os_process_start, os_process_take
endmodule figure_os_process
