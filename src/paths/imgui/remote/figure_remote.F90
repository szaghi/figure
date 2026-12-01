!< figure_remote, the remote mode's seam: which server serves the browser (the current path: figure_remote.cpp's).
module figure_remote
!< figure_remote, the remote mode's seam: which server serves the browser (the current path: figure_remote.cpp's).
!<
!< szaghi/figure#15 P25, §2: one module name, two implementations, a build mode's `src` picking one (no run-time flag).
!< This one, `src/paths/imgui/remote/`, is the current path's: native/figure_remote.cpp's server serves the browser,
!< so it installs nothing. The Fortran path's (`src/paths/fortran/remote/`) installs the server written in Fortran.
implicit none
private
public :: remote_install

contains
   subroutine remote_install()
   !< Install the path's remote server in the native layer, before the app's contexts are made (nothing here).
   endsubroutine remote_install
endmodule figure_remote
