!< figure_os_browser, FIGURE's file browser and the system's file dialogs on the current path: the native layer's C++.
module figure_os_browser
!< figure_os_browser, FIGURE's file browser and the system's file dialogs on the current path: the native layer's C++.
!<
!< The seam of `figure_app`'s file dialogs (`open_file_dialog`, ..., `open_file_browser`, ..., `file_dialog_result`) and
!< of `figure_testing`'s browser queries (szaghi/figure#15 §2, P25): the same names on both paths. Here they are the
!< native layer's C++ (fig_file_browser*, native/figure_files.cpp; fig_file_dialog*, native/figure_native.cpp, over
!< SDL's dialogs); src/paths/fortran/browser/figure_os_browser.F90 implements them in Fortran.
use figure_c_native, only : os_file_browser => fig_file_browser, os_file_browser_get => fig_file_browser_get,     &
                            os_file_browser_rect => fig_file_browser_rect,                                          &
                            os_file_browser_settings => fig_file_browser_settings,                                  &
                            os_file_dialog => fig_file_dialog, os_file_dialog_result => fig_file_dialog_result

implicit none
private
public :: os_file_browser, os_file_browser_get, os_file_browser_rect, os_file_browser_settings, os_file_dialog
public :: os_file_dialog_result
endmodule figure_os_browser
