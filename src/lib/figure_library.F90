!< figure_library: the root of the static library (fobos modes figure-static-*): what libfigure.a ships.
module figure_library
!< figure_library: the root of the static library (fobos modes figure-static-*): what libfigure.a ships.
!<
!< FoBiS builds a library from one target and the modules it uses. `figure` alone leaves out `figure_testing`, which
!< no part of the interface uses but every downstream test needs, and `figure_foresight` and `figure_foresight_export`,
!< which `figure` does not re-export (szaghi/figure#17 D6) but a program that draws foresight figures uses: this module
!< uses them all, so the archive and lib/mod hold them. It exports nothing; programs `use figure` (and
!< `use figure_testing` in their tests, `use figure_foresight` to draw foresight figures).
use figure, only : app_object
use figure_testing, only : test_click
use figure_foresight, only : foresight_view
use figure_foresight_export, only : foresight_capture_figure

implicit none
private
endmodule figure_library
