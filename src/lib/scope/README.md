# The Fortran path's scope record (szaghi/figure#15 G3)

The seam is one module, `figure_scope_record`, the usage checks under `figure_base` (`figure_draw_refused`,
`figure_usage_error`, `figure_scope_open`, `figure_scope_refused`), `app%set_checks`, the report of `app%next_frame` and
the Fortran plot frames' part of the record (figure_plot_scope), which stay where they are. It is
native/figure_scope.cpp (the native layer's C++ up to v0.9: `fig_set_checks`, `fig_checks`, `fig_draw_refuse`,
`fig_usage_error`, `fig_scope_open`, `fig_scope_close`, `fig_scope_report`, `fig_scope_plot_hooks`) in Fortran, with the
same arguments, answers (0 go on, 1 refused, 2 stop), statuses and messages, word for word, in the three modes ('abort',
'report', 'recover').

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (G3), not here.

## Module

- `figure_scope_record`: the record of the frame (entries: kind, opener, label, what the begin returned, an id, the
  sizes of Dear ImGui's stacks after a nesting begin), the errors kept for the next report (20, then counted), the last
  begin of each kind that returned false; `sc_open`, `sc_close` (the innermost scope's end, wrong ends named and, in
  'recover', the scopes opened after it closed; style pops counted; fonts and disabled blocks still open in a window;
  raw leftovers recovered), `sc_draw_refuse`, `sc_usage_error`, `sc_report`, `sc_set_checks`, `sc_checks`,
  `sc_plot_hooks`. A task is refused first, by the Fortran tasks (`os_task_refuse`, figure_os_task).

The frame loop calls the record at a frame's begin (after NewFrame), at its end (what is left open closed and reported)
and at shutdown (the mode back to 'report'), from `sc_attach` (`app%init*`, before the first frame) on. The Fortran plot
frames' hooks (`sc_plot_hooks`) are kept here.

What the record asks of the core is figure_core_scope's (`../core/seam/`): whether a frame is open, the sizes of its
stacks stored and recovered to (`ImGuiErrorRecoveryState`, `ErrorRecoveryTryToRecoverState`, `...WindowState`), the
current table and tab bar, the error recovery set up at a frame's begin (io.ConfigErrorRecovery, its assertions,
g.ErrorCallback: this record's `on_imgui_error`) and its assertions switched off while FIGURE repairs, and the ends of
the scopes the core owns. An aligned group is ended through the core too (figure_core_widgets' `core_align_end`). ImPlot
is not linked (G2), so native/figure_scope.cpp's ImPlot side (`fig_implot`) has no counterpart here: the plots are the
Fortran plot frames'.

## Tests

Up to v0.9 a side-by-side test compared this seam with the C++ record (one script in each mode: every answer, last
error, report and the sizes of the core's stacks at chosen points; wrong ends, no scope open, style pops, fonts and
disabled blocks open at a window's end, raw leftovers, begins that returned false, every kind left open at the frame's
end, calls between frames, the core's own error, more than 20 errors, an unknown mode, the refusals from a task) in one
program, to the bit. Since szaghi/figure#15 P27 its checks are recorded expectations (src/tests/recorded/, through the
shared module figure_test_expect): this implementation's outputs, recorded on the last commit where the side-by-side
suite was green on gnu, nvf and ifx, then replayed and compared to the bit. The public tests (`figure_test_errors`, ...)
are in the default suite.

`figure_scope_record`'s procedures are in submodules (`<module>_impl.F90`), so that a use of the module reads its
interfaces only (szaghi/figure#18; docs/guide/architecture.md).
