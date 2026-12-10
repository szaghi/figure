!< figure_scope_record, the usage checks and the scope record of the frame on the current path: native/figure_scope.cpp.
module figure_scope_record
!< figure_scope_record, the usage checks and the scope record of the frame on the current path: native/figure_scope.cpp.
!<
!< The seam of `figure_base`'s usage checks (`figure_draw_refused`, `figure_usage_error`, `figure_scope_open`,
!< `figure_scope_refused`), of `app%set_checks` and of the report of `app%next_frame` (szaghi/figure#15 §2, G3): the
!< same names on both paths. Here they are the native layer's C++ (`fig_set_checks`, `fig_checks`, `fig_draw_refuse`,
!< `fig_usage_error`, `fig_scope_open`, `fig_scope_close`, `fig_scope_report`, `fig_scope_plot_hooks` of
!< figure_c_native), the texts as Fortran strings; the hub's frame begin, end and reset call the record itself.
!< src/paths/fortran/scope/figure_scope_record.F90 implements them in Fortran over figure_core_scope.
use, intrinsic :: iso_c_binding, only : c_funptr, c_int
use figure_c_native, only : fig_checks, fig_draw_refuse, fig_scope_close, fig_scope_open, fig_scope_plot_hooks, &
                            fig_scope_report, fig_set_checks, fig_usage_error

implicit none
private
public :: sc_attach, sc_set_checks, sc_checks, sc_draw_refuse, sc_usage_error, sc_open, sc_close, sc_report
public :: sc_plot_hooks

contains
   recursive subroutine sc_attach(force)
   !< The record attached to the hub's frames: nothing to do here (the hub calls native/figure_scope.cpp's own).
   logical, intent(in), optional :: force !< Not used.

   if (present(force)) continue
   endsubroutine sc_attach

   recursive function sc_set_checks(mode) result(status)
   !< The usage checks (`fig_set_checks`): 0 abort, 1 report, 2 recover; `FIG_ERR_ARGUMENT` for another value.
   integer(c_int), intent(in) :: mode   !< Mode.
   integer(c_int)             :: status !< Status.

   status = fig_set_checks(mode)
   endfunction sc_set_checks

   recursive function sc_checks() result(mode)
   !< The usage checks in effect (`fig_checks`): 0 abort, 1 report, 2 recover.
   integer(c_int) :: mode !< Mode.

   mode = fig_checks()
   endfunction sc_checks

   recursive function sc_draw_refuse(who, has_stat) result(action)
   !< At a drawing entry point (`fig_draw_refuse`): 0 go on; 1 refused (from a task, or no frame open); 2 refused,
   !< stop ('abort', no stat).
   character(len=*), intent(in) :: who      !< The entry point.
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 0, 1 or 2.

   action = fig_draw_refuse(who, len(who, c_int), has_stat)
   endfunction sc_draw_refuse

   recursive function sc_usage_error(msg, has_stat) result(action)
   !< A usage error found by a wrapper (`fig_usage_error`): 1 refused, 2 stop ('abort', no stat).
   character(len=*), intent(in) :: msg      !< The whole message.
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 1 or 2.

   action = fig_usage_error(msg, len(msg, c_int), has_stat)
   endfunction sc_usage_error

   recursive subroutine sc_open(kind, who, label, returned, aux)
   !< After a begin or a push: its scope in the record (`fig_scope_open`).
   integer(c_int),   intent(in) :: kind     !< SCOPE_* of figure_base.
   character(len=*), intent(in) :: who      !< The procedure.
   character(len=*), intent(in) :: label    !< Its label ('' none).
   integer(c_int),   intent(in) :: returned !< What the begin returned (1 true).
   integer(c_int),   intent(in) :: aux      !< An integer id, a dock layout's dock id.

   call fig_scope_open(kind, who, len(who, c_int), label, len(label, c_int), returned, aux)
   endsubroutine sc_open

   recursive function sc_close(kind, who, n, has_stat) result(action)
   !< Before an end or a pop (`fig_scope_close`): 0 go on; 1 refused; 2 refused, stop ('abort', no stat).
   integer(c_int),   intent(in) :: kind     !< SCOPE_* of figure_base.
   character(len=*), intent(in) :: who      !< The procedure.
   integer(c_int),   intent(in) :: n        !< Pops (style changes; 1 otherwise).
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 0, 1 or 2.

   action = fig_scope_close(kind, who, len(who, c_int), n, has_stat)
   endfunction sc_close

   recursive function sc_report(notify) result(status)
   !< The usage errors kept since the last report (`fig_scope_report`): FIG_ERR_STATE with the messages (one per line)
   !< as the last error; in mode 'recover' FIG_OK, `notify` 1 when they differ from the last ones notified.
   integer(c_int), intent(out) :: notify !< 1: show them.
   integer(c_int)              :: status !< Status.

   status = fig_scope_report(notify)
   endfunction sc_report

   recursive subroutine sc_plot_hooks(state, recover, close)
   !< The Fortran plot frames' part of the record (`fig_scope_plot_hooks`).
   type(c_funptr), intent(in) :: state   !< `void state(int open[3])`.
   type(c_funptr), intent(in) :: recover !< `void recover(const int then[3])`.
   type(c_funptr), intent(in) :: close   !< `int close(int kind)`.

   call fig_scope_plot_hooks(state, recover, close)
   endsubroutine sc_plot_hooks
endmodule figure_scope_record
