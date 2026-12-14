!< figure_test_alloc_counter, the heap allocations a thread makes, for the recorded tests (tests only).
module figure_test_alloc_counter
!< figure_test_alloc_counter, the heap allocations a thread makes, for the recorded tests (tests only).
!<
!< The same counter as src/tests/figure_test_plot_alloc_counter.F90 (its documentation; the body is
!< src/tests/figure_test_alloc_counter.inc), beside the recorded tests that count (figure_test_hub_frame_paths,
!< figure_test_hub_window_paths): fpm finds a test's own modules only in its main source's directory (szaghi/figure#15
!< P27, K12). A program uses one of the two modules, never both: each defines the C library's allocator entry points.
#include "../figure_test_alloc_counter.inc"
endmodule figure_test_alloc_counter
