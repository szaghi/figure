!< figure_os_task, the tasks' operating-system layer on the current path: native/figure_task.cpp.
module figure_os_task
!< figure_os_task, the tasks' operating-system layer on the current path: native/figure_task.cpp.
!<
!< The seam of `figure_task` and of `figure_base`'s refusal of drawing calls from a task (szaghi/figure#15 §2, P25):
!< the same names on both paths. Here they are the native layer's C++ (fig_task_*, figure_c_native);
!< src/paths/fortran/os/figure_os_task.F90 implements them in Fortran over SDL3's threads.
use figure_c_native, only : os_task_cancel => fig_task_cancel, os_task_cancelled => fig_task_cancelled,           &
                            os_task_fail => fig_task_fail, os_task_finish => fig_task_finish,                     &
                            os_task_refuse => fig_task_refuse, os_task_release => fig_task_release,               &
                            os_task_report => fig_task_report, os_task_start => fig_task_start,                   &
                            os_task_state => fig_task_state

implicit none
private
public :: os_task_cancel, os_task_cancelled, os_task_fail, os_task_finish, os_task_refuse, os_task_release
public :: os_task_report, os_task_start, os_task_state
endmodule figure_os_task
