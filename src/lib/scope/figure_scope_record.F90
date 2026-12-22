!< figure_scope_record, the usage checks and the scope record of the frame on the Fortran path, in Fortran.
module figure_scope_record
!< figure_scope_record, the usage checks and the scope record of the frame on the Fortran path, in Fortran.
!<
!< The seam of `figure_base`'s usage checks, of `app%set_checks` and of the report of `app%next_frame` (szaghi/figure#15
!< §2, G3): the same names, arguments, statuses and messages as v0.9.0's src/paths/imgui/scope/ (native/figure_scope.cpp), here
!< in Fortran over figure_core_scope (Dear ImGui's stacks, error recovery and ends) and the Fortran tasks
!< (`os_task_refuse`). The hub's frame begin, frame end and reset (still C++) reach this record through the hooks
!< `sc_attach` registers (`fig_set_scope_hooks`, before the first frame: `app%init*`); native/figure_scope.cpp's own
!< record then stays idle. The Fortran frame loop (H4) calls them directly (`sc_frame_begin`, `sc_frame_end`,
!< `sc_reset`).
!<
!< Every begin/end and push/pop pair FIGURE wraps registers here: a begin (after Dear ImGui's own) opens an entry (its
!< kind, the Fortran procedure, its label, what the begin returned, and the sizes of Dear ImGui's stacks it left); an
!< end (before Dear ImGui's) is checked against the record first. Scopes still open when the frame ends are closed
!< here, in reverse order, and reported by the next `app%next_frame`. Main thread only: the entry points that may be
!< reached from a task refuse it first. The ImPlot side of native/figure_scope.cpp (`fig_implot`) is not here: the
!< Fortran path links no ImPlot (G2); its plots are the Fortran plot frames', through the hooks of `sc_plot_hooks`.
use, intrinsic :: iso_c_binding, only : c_associated, c_f_procpointer, c_funloc, c_funptr, c_int, c_intptr_t, &
                                        c_null_funptr, c_ptr, c_short
use figure_core_scope, only : core_stack_sizes, core_current_tab_bar, core_current_table, core_scope_asserts,   &
                              core_scope_end, core_scope_errors, core_scope_in_frame, core_stack_sizes_recover, &
                              core_stack_sizes_store, CORE_DOCK_BUILDER_FINISH, CORE_END_CHILD, CORE_END_DISABLED,  &
                              CORE_END_GROUP, CORE_END_MAIN_MENU_BAR, CORE_END_MENU, CORE_END_MENU_BAR,             &
                              CORE_END_MULTI_SELECT, CORE_END_POPUP, CORE_END_TAB, CORE_END_TAB_BAR, CORE_END_TABLE, &
                              CORE_END_TOOLTIP, CORE_END_WINDOW, CORE_POP_FONT, CORE_POP_ID, CORE_POP_ITEM_WIDTH,   &
                              CORE_TREE_POP

implicit none
private
public :: sc_attach, sc_set_checks, sc_checks, sc_draw_refuse, sc_usage_error, sc_open, sc_close, sc_report
public :: sc_plot_hooks
public :: sc_frame_begin, sc_frame_end, sc_reset

! Kinds: figure_base's SCOPE_* (native/figure_scope.cpp's kind_t), the same values.
integer(c_int), parameter :: K_COUNT         = 27_c_int !< One past the last kind.
! Per kind: the procedure that opens it (the usual one), the one that closes it; whether it nests (containers and id
! scopes: an end closes the innermost of them); "end only after a true begin" (else always paired); a Dear ImGui window
! (what was opened inside it must be closed before it: fonts, disabled blocks).

integer(c_int), parameter :: CHECKS_REPORT = 1_c_int  !< Mode 'report'.

type :: record_sizes
   !< What Dear ImGui's stacks held when a scope began (after its begin), or when the frame began.
   type(core_stack_sizes) :: s                     !< Dear ImGui's stacks.
   integer(c_intptr_t)    :: table = 0_c_intptr_t   !< The current table.
   integer(c_intptr_t)    :: tab_bar = 0_c_intptr_t !< The current tab bar.
   integer(c_int)         :: frames(3) = 0_c_int    !< The Fortran plot frames' plot, subplot, 3-D plot (the hooks).
endtype record_sizes

type :: record_entry
   !< An open scope.
   integer(c_int)                :: kind = 0_c_int   !< Kind.
   integer                       :: who_at = 1       !< The opener in `pool`, when not the kind's usual one: start.
   integer                       :: who_len = 0      !< ... its length (0: the kind's usual one).
   integer                       :: label_at = 1     !< Its label in `pool`: start.
   integer                       :: label_len = 0    !< ... its length.
   logical                       :: returned = .true. !< What the begin returned.
   integer(c_int)                :: aux = 0_c_int    !< An integer id, a dock layout's dock id.
   type(record_sizes)            :: sizes            !< Nesting kinds only.
endtype record_entry

type :: false_begin
   !< The last begin of a kind that returned false (for the message of a wrong end).
   logical                       :: valid = .false. !< Remembered.
   integer                       :: who_at = 1      !< The opener in `pool`: start (no allocatable component: a
                                                    !< deferred-length component of an array element was allocated
                                                    !< again on every call by gfortran 16.2).
   integer                       :: who_len = 0     !< ... its length.
   integer                       :: label_at = 1    !< Its label in `pool`: start.
   integer                       :: label_len = 0   !< ... its length.
   integer(c_int)                :: aux = 0_c_int   !< Its id.
   integer                       :: depth = 0       !< Nesting entries open when it returned false.
endtype false_begin

type :: record_text
   !< A message.
   character(len=:), allocatable :: s !< Text.
endtype record_text

abstract interface
   subroutine state_hook(open) bind(C)
   !< The Fortran plot frames' open plot, subplot, 3-D plot.
   import :: c_int
   implicit none
   integer(c_int), intent(out) :: open(3) !< Their slots, 0 none.
   endsubroutine state_hook

   subroutine recover_hook(then) bind(C)
   !< The Fortran plot frames' plots open now and not in `then` ended.
   import :: c_int
   implicit none
   integer(c_int), intent(in) :: then(3) !< A snapshot.
   endsubroutine recover_hook

   function close_hook(kind) result(done) bind(C)
   !< An entry of a plot kind closed by the Fortran plot frames: 1, or 0 for another kind.
   import :: c_int
   implicit none
   integer(c_int), value :: kind !< Kind.
   integer(c_int)        :: done !< 1: closed.
   endfunction close_hook
endinterface

! The record (main thread only).

interface
   module recursive subroutine sc_attach(force)
   !< The record attached to the hub's frames (`fig_set_scope_hooks`): once, or again with `force` (after the hooks
   !< were set to NULL, as figure_test_scope_paths does to run the C++ record).
   logical, intent(in), optional :: force !< Register even if done before.
   endsubroutine sc_attach

   module recursive function sc_set_checks(m) result(status)
   !< The usage checks: 0 abort, 1 report, 2 recover; `FIG_ERR_ARGUMENT` for another value.
   integer(c_int), intent(in) :: m      !< Mode.
   integer(c_int)             :: status !< Status.
   endfunction sc_set_checks

   module recursive function sc_checks() result(m)
   !< The usage checks in effect: 0 abort, 1 report, 2 recover.
   integer(c_int) :: m !< Mode.
   endfunction sc_checks

   module recursive function sc_draw_refuse(who, has_stat) result(action)
   !< At a drawing entry point: 0 go on; 1 refused (from a task, or no frame open: `<who>: no frame open`); 2 refused,
   !< stop ('abort', no stat).
   character(len=*), intent(in) :: who      !< The entry point.
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 0, 1 or 2.
   endfunction sc_draw_refuse

   module recursive function sc_usage_error(msg, has_stat) result(action)
   !< A usage error found by a wrapper: 1 refused, 2 stop ('abort', no stat).
   character(len=*), intent(in) :: msg      !< The whole message.
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 1 or 2.
   endfunction sc_usage_error

   module recursive subroutine sc_open(kind, who, label, returned, aux)
   !< After a begin or a push: its scope in the record (a begin of the "end only after true" kind that returned false is
   !< remembered for the message of a wrong end, not opened). Nothing outside a frame.
   integer(c_int),   intent(in) :: kind     !< SCOPE_* of figure_base.
   character(len=*), intent(in) :: who      !< The procedure.
   character(len=*), intent(in) :: label    !< Its label ('' none).
   integer(c_int),   intent(in) :: returned !< What the begin returned (1 true).
   integer(c_int),   intent(in) :: aux      !< An integer id, a dock layout's dock id.
   endsubroutine sc_open

   module recursive function sc_close(kind, who, count, has_stat) result(action)
   !< Before an end or a pop: 0 go on; 1 refused (a task, no frame open, a wrong end); 2 refused, stop ('abort', no
   !< stat). In mode 'recover' an end whose scope is open further down closes the scopes opened after it and goes on.
   integer(c_int),   intent(in) :: kind     !< SCOPE_* of figure_base.
   character(len=*), intent(in) :: who      !< The procedure.
   integer(c_int),   intent(in) :: count    !< Pops (style changes; 1 otherwise).
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 0, 1 or 2.
   endfunction sc_close

   module recursive function sc_report(notify) result(status)
   !< The usage errors kept since the last report: FIG_ERR_STATE with the messages (one per line, "(and N more)" past
   !< 20) as the last error; in mode 'recover' FIG_OK, `notify` 1 when they differ from the last ones notified.
   integer(c_int), intent(out)   :: notify !< 1: show them.
   integer(c_int)                :: status !< Status.
   endfunction sc_report

   module recursive subroutine sc_plot_hooks(state, recover, close)
   !< The Fortran plot frames' part of the record: `state(open)` their open plot, subplot and 3-D plot (as the C++
   !< snapshots ImPlot's), `recover(then)` ends what is open now and not in a snapshot, `close(kind)` ends an entry of a
   !< plot kind (1) or not (0). Given to native/figure_scope.cpp too, whose record stays idle while this one is attached
   !< (figure_test_scope_paths runs both).
   type(c_funptr), intent(in) :: state   !< `void state(int open[3])`.
   type(c_funptr), intent(in) :: recover !< `void recover(const int then[3])`.
   type(c_funptr), intent(in) :: close   !< `int close(int kind)`.
   endsubroutine sc_plot_hooks

   module recursive subroutine sc_frame_begin() bind(C)
   !< The frame's begin (after NewFrame and FIGURE's own bar): the errors made between frames kept for the report, the
   !< record emptied, Dear ImGui's error recovery set up for the mode, the stack sizes kept.
   endsubroutine sc_frame_begin

   module recursive subroutine sc_frame_end() bind(C)
   !< The frame's end (before it is rendered): what is still open reported and closed, newest first; raw leftovers
   !< recovered.
   endsubroutine sc_frame_end

   module recursive subroutine sc_reset() bind(C)
   !< The record forgotten, the mode back to 'report' (fig_shutdown).
   endsubroutine sc_reset

   module recursive subroutine on_imgui_error(ctx, user_data, msg) bind(C)
   !< Dear ImGui's error callback (an error it detects itself: raw calls FIGURE does not see).
   type(c_ptr), value :: ctx       !< ImGuiContext (not used).
   type(c_ptr), value :: user_data !< Not used (NULL).
   type(c_ptr), value :: msg       !< Its message.
   endsubroutine on_imgui_error
endinterface
endmodule figure_scope_record
