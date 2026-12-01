!< figure_os_files, the file operations' operating-system layer on the current path: native/figure_files.cpp.
module figure_os_files
!< figure_os_files, the file operations' operating-system layer on the current path: native/figure_files.cpp.
!<
!< The seam of `figure_files` (szaghi/figure#15 §2, P25): the same names on both paths. Here they are the native
!< layer's C++ (std::filesystem and the system's file times, figure_c_native); src/paths/fortran/os/figure_os_files.F90
!< implements them in Fortran over SDL3's filesystem API and libc.
use figure_c_native, only : os_file_exists => fig_file_exists, os_file_time => fig_file_time,                     &
                            os_make_folder => fig_make_folder, os_remove => fig_remove,                           &
                            os_set_file_time => fig_set_file_time

implicit none
private
public :: os_file_exists, os_file_time, os_make_folder, os_remove, os_set_file_time
endmodule figure_os_files
