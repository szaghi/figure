!< figure_scope_record, the usage checks and the scope record of the frame on the Fortran path, in Fortran.
module figure_scope_record
!< figure_scope_record, the usage checks and the scope record of the frame on the Fortran path, in Fortran.
!<
!< The seam of `figure_base`'s usage checks, of `app%set_checks` and of the report of `app%next_frame` (szaghi/figure#15
!< §2, G3): the same names, arguments, statuses and messages as src/paths/imgui/scope/ (native/figure_scope.cpp), here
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
use figure_c_native, only : FIG_ERR_ARGUMENT, FIG_ERR_STATE, FIG_OK, fig_scope_plot_hooks, fig_set_last_error
use figure_core_widgets, only : core_align_end
use figure_style_engine, only : style_pop
use figure_core_scope, only : core_stack_sizes, core_current_tab_bar, core_current_table, core_scope_asserts,   &
                              core_scope_end, core_scope_errors, core_scope_in_frame, core_stack_sizes_recover, &
                              core_stack_sizes_store, CORE_DOCK_BUILDER_FINISH, CORE_END_CHILD, CORE_END_DISABLED,  &
                              CORE_END_GROUP, CORE_END_MAIN_MENU_BAR, CORE_END_MENU, CORE_END_MENU_BAR,             &
                              CORE_END_MULTI_SELECT, CORE_END_POPUP, CORE_END_TAB, CORE_END_TAB_BAR, CORE_END_TABLE, &
                              CORE_END_TOOLTIP, CORE_END_WINDOW, CORE_POP_FONT, CORE_POP_ID, CORE_POP_ITEM_WIDTH,   &
                              CORE_TREE_POP
use figure_os_sdl, only : os_from_c
use figure_os_task, only : os_task_refuse

implicit none
private
public :: sc_attach, sc_set_checks, sc_checks, sc_draw_refuse, sc_usage_error, sc_open, sc_close, sc_report
public :: sc_plot_hooks
public :: sc_frame_begin, sc_frame_end, sc_reset

! Kinds: figure_base's SCOPE_* (native/figure_scope.cpp's kind_t), the same values.
integer(c_int), parameter :: K_WINDOW        = 1_c_int !< SCOPE_WINDOW.
integer(c_int), parameter :: K_CHILD         = 2_c_int !< SCOPE_CHILD.
integer(c_int), parameter :: K_TAB_BAR       = 3_c_int !< SCOPE_TAB_BAR.
integer(c_int), parameter :: K_TAB           = 4_c_int !< SCOPE_TAB.
integer(c_int), parameter :: K_TABLE         = 5_c_int !< SCOPE_TABLE.
integer(c_int), parameter :: K_TREE          = 6_c_int !< SCOPE_TREE.
integer(c_int), parameter :: K_MAIN_MENU_BAR = 7_c_int !< SCOPE_MAIN_MENU_BAR.
integer(c_int), parameter :: K_MENU_BAR      = 8_c_int !< SCOPE_MENU_BAR.
integer(c_int), parameter :: K_MENU          = 9_c_int !< SCOPE_MENU.
integer(c_int), parameter :: K_POPUP         = 10_c_int !< SCOPE_POPUP.
integer(c_int), parameter :: K_PLOT          = 11_c_int !< SCOPE_PLOT.
integer(c_int), parameter :: K_SUBPLOTS      = 12_c_int !< SCOPE_SUBPLOTS.
integer(c_int), parameter :: K_DOCK_LAYOUT   = 13_c_int !< SCOPE_DOCK_LAYOUT.
integer(c_int), parameter :: K_ID            = 14_c_int !< SCOPE_ID.
integer(c_int), parameter :: K_DISABLED      = 15_c_int !< SCOPE_DISABLED.
integer(c_int), parameter :: K_FONT          = 16_c_int !< SCOPE_FONT.
integer(c_int), parameter :: K_STYLE_COLOR   = 17_c_int !< SCOPE_STYLE_COLOR.
integer(c_int), parameter :: K_STYLE_VAR     = 18_c_int !< SCOPE_STYLE_VAR.
integer(c_int), parameter :: K_GROUP         = 19_c_int !< SCOPE_GROUP.
integer(c_int), parameter :: K_ALIGN         = 20_c_int !< SCOPE_ALIGN.
integer(c_int), parameter :: K_ITEM_WIDTH    = 21_c_int !< SCOPE_ITEM_WIDTH.
integer(c_int), parameter :: K_TOOLTIP       = 22_c_int !< SCOPE_TOOLTIP.
integer(c_int), parameter :: K_PLOT3D        = 23_c_int !< SCOPE_PLOT3D.
integer(c_int), parameter :: K_ALIGNED       = 24_c_int !< SCOPE_ALIGNED.
integer(c_int), parameter :: K_LEGEND_POPUP  = 25_c_int !< SCOPE_LEGEND_POPUP.
integer(c_int), parameter :: K_MULTI_SELECT  = 26_c_int !< SCOPE_MULTI_SELECT.
integer(c_int), parameter :: K_COUNT         = 27_c_int !< One past the last kind.
! Per kind: the procedure that opens it (the usual one), the one that closes it; whether it nests (containers and id
! scopes: an end closes the innermost of them); "end only after a true begin" (else always paired); a Dear ImGui window
! (what was opened inside it must be closed before it: fonts, disabled blocks).
character(len=24), parameter :: OPENERS(K_COUNT - 1) = [character(len=24) :: &
   'ig_begin', 'ig_begin_child', 'ig_begin_tab_bar', 'ig_begin_tab', 'ig_begin_table', 'ig_tree_node', &
   'ig_begin_main_menu_bar', 'ig_begin_menu_bar', 'ig_begin_menu', 'ig_begin_popup', 'ip_begin_plot', &
   'ip_begin_subplots', 'ig_dock_layout_begin', 'ig_push_id', 'ig_begin_disabled', 'ig_push_font', &
   'ig_push_style_color', 'ig_push_style_var', 'ig_begin_group', 'ig_align_begin', 'ig_push_item_width', &
   'ig_begin_tooltip', 'ip3_begin_plot', 'ip_begin_aligned', 'ip_begin_legend_popup', &
   'ig_begin_multi_select'] !< Openers.
character(len=24), parameter :: CLOSERS(K_COUNT - 1) = [character(len=24) :: &
   'ig_end', 'ig_end_child', 'ig_end_tab_bar', 'ig_end_tab', 'ig_end_table', 'ig_tree_pop', 'ig_end_main_menu_bar', &
   'ig_end_menu_bar', 'ig_end_menu', 'ig_end_popup', 'ip_end_plot', 'ip_end_subplots', 'ig_dock_layout_end', &
   'ig_pop_id', 'ig_end_disabled', 'ig_pop_font', 'ig_pop_style_color', 'ig_pop_style_var', 'ig_end_group', &
   'ig_align_end', 'ig_pop_item_width', 'ig_end_tooltip', 'ip3_end_plot', 'ip_end_aligned', 'ip_end_legend_popup', &
   'ig_end_multi_select'] !< Closers.
logical, parameter :: NESTS(K_COUNT - 1) = [ &
   .true., .true., .true., .true., .true., .true., .true., .true., .true., .true., .true., .true., .true., .true., &
   .false., .false., .false., .false., .true., .true., .true., .true., .true., .true., .true., .true.] !< Nesting kinds.
logical, parameter :: TRUE_ONLY(K_COUNT - 1) = [ &
   .false., .false., .true., .true., .true., .true., .true., .true., .true., .true., .true., .true., .true., &
   .false., .false., .false., .false., .false., .false., .false., .false., .true., .true., .true., .true., &
   .false.] !< "End only after a true begin".
logical, parameter :: WINDOW(K_COUNT - 1) = [ &
   .true., .true., .false., .false., .false., .false., .true., .false., .true., .true., .false., .false., .false., &
   .false., .false., .false., .false., .false., .false., .false., .false., .true., .false., .false., .true., &
   .false.] !< Dear ImGui windows.

integer(c_int), parameter :: CHECKS_ABORT = 0_c_int   !< Mode 'abort'.
integer(c_int), parameter :: CHECKS_REPORT = 1_c_int  !< Mode 'report'.
integer(c_int), parameter :: CHECKS_RECOVER = 2_c_int !< Mode 'recover'.
integer, parameter        :: ERRORS_KEPT = 20         !< Messages kept per report; the others are counted.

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

interface
   subroutine fig_set_scope_hooks(begin, end, reset) bind(C, name='fig_set_scope_hooks')
   !< The hub's frame begin, frame end and reset of the record redirected here (native/figure_scope.cpp; NULL: its own).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: begin !< `void begin(void)`.
   type(c_funptr), value :: end   !< `void end(void)`.
   type(c_funptr), value :: reset !< `void reset(void)`.
   endsubroutine fig_set_scope_hooks

   subroutine fig_multi_select_reset() bind(C, name='fig_multi_select_reset')
   !< The multi-selection's requests dropped (native/figure_select.cpp: its open count reset).
   implicit none
   endsubroutine fig_multi_select_reset
endinterface

! The record (main thread only).
integer(c_int)                  :: mode = CHECKS_REPORT       !< Mode.
type(record_entry), allocatable :: stack(:)                    !< Open scopes, stack(1:n).
integer                         :: n = 0                       !< Open scopes.
character(len=:), allocatable   :: pool                        !< The entries' texts, pool(1:pool_n): grown by
                                                               !< doubling, emptied with the stack (#15 §5: no
                                                               !< allocation per frame; an entry has no allocatable).
integer                         :: pool_n = 0                  !< Its length used.
type(record_text), allocatable  :: errors(:)                   !< Since the last frame boundary, errors(1:ne).
integer                         :: ne = 0                      !< Their count.
type(record_text), allocatable  :: pending(:)                  !< For the next report, pending(1:np).
integer                         :: np = 0                      !< Their count.
integer                         :: dropped = 0                 !< Errors not kept.
type(false_begin)               :: last_false(K_COUNT - 1)     !< Per kind.
type(record_sizes)              :: base                        !< At the frame's begin.
logical                         :: muted = .false.             !< Dear ImGui's error callback ignored.
character(len=:), allocatable   :: last_notified               !< The messages notified last.
logical                         :: attached = .false.          !< The hub's hooks registered.
type(c_funptr)                  :: hook_state = c_null_funptr   !< The plot frames' state.
type(c_funptr)                  :: hook_recover = c_null_funptr !< ... recover.
type(c_funptr)                  :: hook_close = c_null_funptr   !< ... close.

contains
   ! ---- the seam -----------------------------------------------------------------------------------------------------
   recursive subroutine sc_attach(force)
   !< The record attached to the hub's frames (`fig_set_scope_hooks`): once, or again with `force` (after the hooks
   !< were set to NULL, as figure_test_scope_paths does to run the C++ record).
   logical, intent(in), optional :: force !< Register even if done before.
   logical                       :: again !< Register.

   again = .not. attached
   if (present(force)) again = again .or. force
   if (.not. again) return
   call fig_set_scope_hooks(c_funloc(sc_frame_begin), c_funloc(sc_frame_end), c_funloc(sc_reset))
   attached = .true.
   endsubroutine sc_attach

   recursive function sc_set_checks(m) result(status)
   !< The usage checks: 0 abort, 1 report, 2 recover; `FIG_ERR_ARGUMENT` for another value.
   integer(c_int), intent(in) :: m      !< Mode.
   integer(c_int)             :: status !< Status.
   character(len=*), parameter :: MSG = "app%set_checks: mode must be 'abort', 'report' or 'recover'" !< Refusal.

   if (m < CHECKS_ABORT .or. m > CHECKS_RECOVER) then
      call fig_set_last_error(MSG, len(MSG, c_int))
      status = FIG_ERR_ARGUMENT
      return
   endif
   mode = m
   status = FIG_OK
   endfunction sc_set_checks

   recursive function sc_checks() result(m)
   !< The usage checks in effect: 0 abort, 1 report, 2 recover.
   integer(c_int) :: m !< Mode.

   m = mode
   endfunction sc_checks

   recursive function sc_draw_refuse(who, has_stat) result(action)
   !< At a drawing entry point: 0 go on; 1 refused (from a task, or no frame open: `<who>: no frame open`); 2 refused,
   !< stop ('abort', no stat).
   character(len=*), intent(in) :: who      !< The entry point.
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 0, 1 or 2.

   if (os_task_refuse(who, len(who, c_int)) /= 0_c_int) then ! a task does not draw
      action = 1_c_int
      return
   endif
   if (core_scope_in_frame()) then
      action = 0_c_int
      return
   endif
   action = usage_error(who//': no frame open', has_stat)
   endfunction sc_draw_refuse

   recursive function sc_usage_error(msg, has_stat) result(action)
   !< A usage error found by a wrapper: 1 refused, 2 stop ('abort', no stat).
   character(len=*), intent(in) :: msg      !< The whole message.
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 1 or 2.

   action = usage_error(msg, has_stat)
   endfunction sc_usage_error

   recursive subroutine sc_open(kind, who, label, returned, aux)
   !< After a begin or a push: its scope in the record (a begin of the "end only after true" kind that returned false is
   !< remembered for the message of a wrong end, not opened). Nothing outside a frame.
   integer(c_int),   intent(in) :: kind     !< SCOPE_* of figure_base.
   character(len=*), intent(in) :: who      !< The procedure.
   character(len=*), intent(in) :: label    !< Its label ('' none).
   integer(c_int),   intent(in) :: returned !< What the begin returned (1 true).
   integer(c_int),   intent(in) :: aux      !< An integer id, a dock layout's dock id.
   type(record_entry)           :: e        !< The entry.

   if (kind <= 0_c_int .or. kind >= K_COUNT) return
   if (.not. core_scope_in_frame()) return
   if (TRUE_ONLY(kind) .and. returned == 0_c_int) then ! nothing to end: remembered for the message of a wrong end
      last_false(kind)%valid = .true.
      call pool_put(who, last_false(kind)%who_at, last_false(kind)%who_len) ! the pool: emptied with the frame
      call pool_put(label, last_false(kind)%label_at, last_false(kind)%label_len)
      last_false(kind)%aux = aux
      last_false(kind)%depth = nesting_open()
      return
   endif
   e%kind = kind
   if (same_text(who, OPENERS(kind)(1:len_trim(OPENERS(kind))))) then ! (a substring: trim would allocate)
      call pool_put('', e%who_at, e%who_len)
   else
      call pool_put(who, e%who_at, e%who_len)
   endif
   call pool_put(label, e%label_at, e%label_len)
   e%returned = returned /= 0_c_int
   e%aux = aux
   if (NESTS(kind)) call take_sizes(e%sizes)
   call push_entry(e)
   endsubroutine sc_open

   recursive function sc_close(kind, who, count, has_stat) result(action)
   !< Before an end or a pop: 0 go on; 1 refused (a task, no frame open, a wrong end); 2 refused, stop ('abort', no
   !< stat). In mode 'recover' an end whose scope is open further down closes the scopes opened after it and goes on.
   integer(c_int),   intent(in) :: kind     !< SCOPE_* of figure_base.
   character(len=*), intent(in) :: who      !< The procedure.
   integer(c_int),   intent(in) :: count    !< Pops (style changes; 1 otherwise).
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 0, 1 or 2.
   character(len=:), allocatable :: what    !< A message's part.
   character(len=:), allocatable :: left    !< Dear ImGui's stacks grown.
   type(record_entry)           :: e        !< The innermost nesting entry.
   type(record_entry)           :: l        !< An entry inside it.
   type(record_sizes)           :: sizes    !< The sizes recovered to.
   integer                      :: open     !< Entries of the kind open.
   integer                      :: pops     !< Pops asked.
   integer                      :: top      !< The innermost nesting entry (0 none).
   integer                      :: mine     !< The innermost entry of the kind below it (0 none).
   integer                      :: i, m     !< Counters.

   if (os_task_refuse(who, len(who, c_int)) /= 0_c_int) then ! a task does not draw
      action = 1_c_int
      return
   endif
   if (.not. core_scope_in_frame()) then
      action = usage_error(who//': no frame open', has_stat)
      return
   endif
   action = 0_c_int
   if (kind <= 0_c_int .or. kind >= K_COUNT) return
   if (.not. NESTS(kind)) then ! the newest pushes of this kind, wherever they were made
      open = 0
      do i = 1, n
         if (stack(i)%kind == kind) open = open + 1
      enddo
      pops = max(int(count), 1)
      if (open < pops) then
         if (pops == 1) then
            what = 'no '//kind_openers(kind)//' is open'
         else
            what = itoa(pops)//' pops for '//itoa(open)//' open '//kind_openers(kind)
         endif
         action = usage_error(who//': '//what, has_stat)
         return
      endif
      do m = 1, pops
         do i = n, 1, -1
            if (stack(i)%kind == kind) then
               call erase_entry(i)
               exit
            endif
         enddo
      enddo
      return
   endif
   top = innermost()
   if (top /= 0) then
      if (stack(top)%kind == kind) then
         e = stack(top)
         if (WINDOW(kind)) then ! fonts and disabled blocks opened inside it: Dear ImGui's End requires them closed
            do i = n, top + 1, -1
               l = stack(i)
               if (l%kind /= K_FONT .and. l%kind /= K_DISABLED) cycle
               action = usage_error(who//': '//named(l)//' is still open inside '//named(e)//' (close it with '// &
                                    closer_of(l)//' before '//who//')', 0_c_int)
               if (action == 2_c_int) return
               call close_entry(l)
               call erase_entry(i)
            enddo
         endif
         if (grown_any(e%sizes, kind)) then ! calls outside FIGURE (raw bindings) left something open inside this scope
            left = grown(e%sizes, kind) ! (built only then: no allocation on a close that finds nothing)
            action = usage_error(who//': Dear ImGui holds '//left//' inside '//named(e)// &
                                 ': a call outside FIGURE (a raw binding) did not close what it opened', 0_c_int)
            if (action == 2_c_int) return
            call recover_to(e%sizes)
         endif
         call erase_entry(top)
         last_false(kind)%valid = .false.
         action = 0_c_int
         return
      endif
   endif
   if (last_false(kind)%valid .and. last_false(kind)%depth == nesting_open()) then ! this level's begin returned false
      last_false(kind)%valid = .false.
      associate(f => last_false(kind))
         action = usage_error(who//': '//call_text(kind, pool(f%who_at:f%who_at + f%who_len - 1),             &
                                                  pool(f%label_at:f%label_at + f%label_len - 1), f%aux)//      &
                              ' returned false (end only after a true begin)', has_stat)
      endassociate
      return
   endif
   if (top == 0) then
      action = usage_error(who//': no '//kind_openers(kind)//' is open (no scope is open)', has_stat)
      return
   endif
   e = stack(top)
   mine = 0 ! the innermost open entry of this kind, below the innermost one
   do i = top - 1, 1, -1
      if (stack(i)%kind == kind) then
         mine = i
         exit
      endif
   enddo
   if (mine == 0) then
      action = usage_error(who//': no '//kind_openers(kind)//' is open; the open scope is '//named(e)// &
                           ' (closed by '//closer_of(e)//')', has_stat)
      return
   endif
   action = usage_error(who//': the open scope is '//named(e)//' (close it with '//closer_of(e)//' before '//who//')', &
                        has_stat)
   if (action /= 1_c_int .or. mode /= CHECKS_RECOVER .or. has_stat /= 0_c_int) return
   ! recover: what was opened after it is closed, then this end goes on
   sizes = stack(mine)%sizes
   call close_from(mine + 1, .true.)
   call erase_entry(mine)
   if (grown_any(sizes, kind)) call recover_to(sizes)
   action = 0_c_int
   endfunction sc_close

   recursive function sc_report(notify) result(status)
   !< The usage errors kept since the last report: FIG_ERR_STATE with the messages (one per line, "(and N more)" past
   !< 20) as the last error; in mode 'recover' FIG_OK, `notify` 1 when they differ from the last ones notified.
   integer(c_int), intent(out)   :: notify !< 1: show them.
   integer(c_int)                :: status !< Status.
   character(len=:), allocatable :: msg    !< The messages.
   integer                       :: i      !< Message.

   notify = 0_c_int
   status = FIG_OK
   if (np == 0 .and. dropped == 0) return
   msg = ''
   do i = 1, np
      if (len(msg) > 0) msg = msg//achar(10)
      msg = msg//pending(i)%s
   enddo
   if (dropped > 0) msg = msg//achar(10)//'(and '//itoa(dropped)//' more)'
   np = 0
   dropped = 0
   call fig_set_last_error(msg, len(msg, c_int))
   if (mode /= CHECKS_RECOVER) then
      status = FIG_ERR_STATE
      return
   endif
   if (.not. allocated(last_notified)) last_notified = ''
   if (.not. same_text(msg, last_notified)) notify = 1_c_int ! the same errors every frame: one notification
   last_notified = msg
   endfunction sc_report

   recursive subroutine sc_plot_hooks(state, recover, close)
   !< The Fortran plot frames' part of the record: `state(open)` their open plot, subplot and 3-D plot (as the C++
   !< snapshots ImPlot's), `recover(then)` ends what is open now and not in a snapshot, `close(kind)` ends an entry of a
   !< plot kind (1) or not (0). Given to native/figure_scope.cpp too, whose record stays idle while this one is attached
   !< (figure_test_scope_paths runs both).
   type(c_funptr), intent(in) :: state   !< `void state(int open[3])`.
   type(c_funptr), intent(in) :: recover !< `void recover(const int then[3])`.
   type(c_funptr), intent(in) :: close   !< `int close(int kind)`.

   hook_state = state
   hook_recover = recover
   hook_close = close
   call fig_scope_plot_hooks(state, recover, close)
   endsubroutine sc_plot_hooks

   ! ---- the hub's hooks ----------------------------------------------------------------------------------------------
   recursive subroutine sc_frame_begin() bind(C)
   !< The frame's begin (after NewFrame and FIGURE's own bar): the errors made between frames kept for the report, the
   !< record emptied, Dear ImGui's error recovery set up for the mode, the stack sizes kept.
   integer :: k !< Kind.

   call move_errors()
   n = 0
   pool_n = 0
   do k = 1, K_COUNT - 1
      last_false(k)%valid = .false.
   enddo
   call core_scope_errors(mode == CHECKS_ABORT, c_funloc(on_imgui_error)) ! 'abort': Dear ImGui's assertions stay
   call take_sizes(base)
   endsubroutine sc_frame_begin

   recursive subroutine sc_frame_end() bind(C)
   !< The frame's end (before it is rendered): what is still open reported and closed, newest first; raw leftovers
   !< recovered.
   character(len=:), allocatable :: left !< Dear ImGui's stacks grown.
   integer                       :: i    !< Entry.

   do i = n, 1, -1
      call keep('app%next_frame: '//named(stack(i))//' is still open (close it with '//closer_of(stack(i))//')')
   enddo
   call close_from(1, .false.)
   if (grown_any(base, 0_c_int)) then ! the text built only when something grew (no allocation a frame, #15 §5)
      left = grown(base, 0_c_int)
      call keep('app%next_frame: Dear ImGui holds '//left//' at the end of the frame: a call outside FIGURE (a raw '// &
                'binding) did not close what it opened')
      call recover_to(base)
   endif
   call move_errors()
   endsubroutine sc_frame_end

   recursive subroutine sc_reset() bind(C)
   !< The record forgotten, the mode back to 'report' (fig_shutdown).
   integer :: k !< Kind.

   n = 0
   pool_n = 0
   ne = 0
   np = 0
   dropped = 0
   mode = CHECKS_REPORT
   last_notified = ''
   do k = 1, K_COUNT - 1
      last_false(k)%valid = .false.
   enddo
   endsubroutine sc_reset

   recursive subroutine on_imgui_error(ctx, user_data, msg) bind(C)
   !< Dear ImGui's error callback (an error it detects itself: raw calls FIGURE does not see).
   type(c_ptr), value :: ctx       !< ImGuiContext (not used).
   type(c_ptr), value :: user_data !< Not used (NULL).
   type(c_ptr), value :: msg       !< Its message.
   integer(c_int)     :: action    !< Not used.

   if (muted) return
   action = usage_error('Dear ImGui: '//os_from_c(msg), 0_c_int)
   endsubroutine on_imgui_error

   ! ---- private ------------------------------------------------------------------------------------------------------
   recursive function usage_error(msg, has_stat) result(action)
   !< A usage error: the last error, and kept for the report when the call has no stat of its own. 1 return at once
   !< (refused, or stat set), 2 stop the program ('abort', no stat).
   character(len=*), intent(in) :: msg      !< Message.
   integer(c_int),   intent(in) :: has_stat !< 1: the caller has a stat.
   integer(c_int)               :: action   !< 1 or 2.

   call fig_set_last_error(msg, len(msg, c_int))
   action = 1_c_int
   if (has_stat /= 0_c_int) return
   if (mode == CHECKS_ABORT) then
      action = 2_c_int
      return
   endif
   call keep(msg)
   endfunction usage_error

   recursive subroutine keep(msg)
   !< A message kept for the report (ERRORS_KEPT at most, the others counted).
   character(len=*), intent(in)   :: msg   !< Message.
   type(record_text), allocatable :: grown_list(:) !< A larger list.

   if (ne + np >= ERRORS_KEPT) then
      dropped = dropped + 1
      return
   endif
   if (.not. allocated(errors)) allocate(errors(ERRORS_KEPT))
   if (ne >= size(errors)) then
      allocate(grown_list(2 * size(errors)))
      grown_list(1:ne) = errors(1:ne)
      call move_alloc(grown_list, errors)
   endif
   ne = ne + 1
   errors(ne)%s = msg
   endsubroutine keep

   recursive subroutine move_errors()
   !< The errors since the last frame boundary moved to the report's.
   type(record_text), allocatable :: grown_list(:) !< A larger list.
   integer                        :: i             !< Error.

   if (ne == 0) return
   if (.not. allocated(pending)) allocate(pending(ERRORS_KEPT))
   if (np + ne > size(pending)) then
      allocate(grown_list(2 * (np + ne)))
      grown_list(1:np) = pending(1:np)
      call move_alloc(grown_list, pending)
   endif
   do i = 1, ne
      pending(np + i)%s = errors(i)%s
   enddo
   np = np + ne
   ne = 0
   endsubroutine move_errors

   recursive subroutine push_entry(e)
   !< An entry pushed on the record.
   type(record_entry), intent(in)  :: e     !< Entry.
   type(record_entry), allocatable :: more(:) !< A larger stack.

   if (.not. allocated(stack)) allocate(stack(32))
   if (n >= size(stack)) then
      allocate(more(2 * size(stack)))
      more(1:n) = stack(1:n)
      call move_alloc(more, stack)
   endif
   n = n + 1
   stack(n) = e
   endsubroutine push_entry

   recursive subroutine pool_put(text, at, length)
   !< A text kept in the pool: where it starts and its length (the pool grown by doubling, never per call once large
   !< enough).
   character(len=*), intent(in)  :: text   !< Text.
   integer,          intent(out) :: at     !< Its start in `pool`.
   integer,          intent(out) :: length !< Its length.
   character(len=:), allocatable :: more   !< A larger pool.

   if (.not. allocated(pool)) allocate(character(len=max(4096, 2 * len(text))) :: pool)
   if (pool_n + len(text) > len(pool)) then
      allocate(character(len=max(2 * len(pool), pool_n + len(text))) :: more)
      more(1:pool_n) = pool(1:pool_n)
      call move_alloc(more, pool)
   endif
   at = pool_n + 1
   length = len(text)
   if (length > 0) pool(at:at + length - 1) = text
   pool_n = pool_n + length
   endsubroutine pool_put

   recursive subroutine erase_entry(i)
   !< The entry `i` removed (those after it moved down).
   integer, intent(in) :: i !< Entry.
   integer             :: j !< Counter.

   do j = i, n - 1
      stack(j) = stack(j + 1)
   enddo
   n = n - 1
   endsubroutine erase_entry

   recursive subroutine take_sizes(z)
   !< The sizes of Dear ImGui's stacks, its current table and tab bar, and the Fortran plot frames' open plots now.
   type(record_sizes), intent(out) :: z     !< Sizes.
   procedure(state_hook), pointer  :: state !< The plot frames' hook.

   call core_stack_sizes_store(z%s)
   z%table = core_current_table()
   z%tab_bar = core_current_tab_bar()
   z%frames = 0_c_int
   if (c_associated(hook_state)) then
      call c_f_procpointer(hook_state, state)
      call state(z%frames)
   endif
   endsubroutine take_sizes

   recursive function grown_any(then, kind) result(yes)
   !< Some stack holds more now than in `then` (or another table, tab bar, plot is current): `grown` is not empty,
   !< found without building its text (no allocation on a close that finds nothing, #15 §5).
   type(record_sizes), intent(in) :: then !< Then.
   integer(c_int),     intent(in) :: kind !< The scope's kind (0: the frame).
   logical                        :: yes  !< Something grew.
   type(record_sizes)             :: now  !< Now.
   logical                        :: win  !< Fonts and disabled blocks compare.

   call take_sizes(now)
   yes = now%s%window > then%s%window
   if (now%s%window == then%s%window) then
      if (kind /= K_PLOT .and. kind /= K_SUBPLOTS .and. kind /= K_PLOT3D) yes = yes .or. now%s%id > then%s%id
      yes = yes .or. now%s%tree > then%s%tree
   endif
   yes = yes .or. now%s%color > then%s%color .or. now%s%style_var > then%s%style_var .or.                    &
         now%s%focus_scope > then%s%focus_scope .or. now%s%group > then%s%group .or.                          &
         now%s%begin_popup > then%s%begin_popup
   win = kind == 0_c_int
   if (.not. win) win = WINDOW(kind)
   if (win) yes = yes .or. now%s%font > then%s%font .or. now%s%item_flags > then%s%item_flags .or.          &
                  now%s%disabled > then%s%disabled
   yes = yes .or. now%table /= then%table .or. now%tab_bar /= then%tab_bar .or. any(now%frames /= then%frames)
   endfunction grown_any

   recursive function grown(then, kind) result(out)
   !< The stacks that hold more now than in `then` (or another table, tab bar, plot): Dear ImGui's names, comma
   !< separated ('' none).
   type(record_sizes), intent(in) :: then !< Then.
   integer(c_int),     intent(in) :: kind !< The scope's kind (0: the frame).
   character(len=:), allocatable  :: out  !< The stacks grown.
   type(record_sizes)             :: now  !< Now.
   logical                        :: win  !< Fonts and disabled blocks compare.

   call take_sizes(now)
   out = ''
   call add('windows', now%s%window, then%s%window)
   if (now%s%window == then%s%window) then ! the same window: its own stacks compare
      if (kind /= K_PLOT .and. kind /= K_SUBPLOTS .and. kind /= K_PLOT3D) & ! ImPlot, ImPlot3D push an id of their own
         call add('ids', now%s%id, then%s%id)
      call add('tree depth', now%s%tree, then%s%tree)
   endif
   call add('colours', now%s%color, then%s%color)
   call add('style variables', now%s%style_var, then%s%style_var)
   call add('focus scopes', now%s%focus_scope, then%s%focus_scope)
   call add('groups', now%s%group, then%s%group)
   call add('popups', now%s%begin_popup, then%s%begin_popup)
   win = kind == 0_c_int
   if (.not. win) win = WINDOW(kind)
   if (win) then ! fonts and disabled blocks may outlive a scope that is not a window
      call add('fonts', now%s%font, then%s%font)
      call add('item flags', now%s%item_flags, then%s%item_flags)
      call add('disabled blocks', now%s%disabled, then%s%disabled)
   endif
   call other('table', now%table /= then%table)
   call other('tab bar', now%tab_bar /= then%tab_bar)
   call other('plot', now%frames(1) /= then%frames(1))
   call other('subplot figure', now%frames(2) /= then%frames(2))
   call other('3-D plot', now%frames(3) /= then%frames(3))
   contains
      subroutine add(name, a, b)
      !< `name a (b expected)` when a > b.
      character(len=*), intent(in) :: name !< Stack.
      integer(c_short), intent(in) :: a    !< Now.
      integer(c_short), intent(in) :: b    !< Then.

      if (a <= b) return
      if (len(out) > 0) out = out//', '
      out = out//name//' '//itoa(int(a))//' ('//itoa(int(b))//' expected)'
      endsubroutine add

      subroutine other(name, differs)
      !< `another name current` when it differs.
      character(len=*), intent(in) :: name    !< What.
      logical,          intent(in) :: differs !< It differs.

      if (.not. differs) return
      if (len(out) > 0) out = out//', '
      out = out//'another '//name//' current'
      endsubroutine other
   endfunction grown

   recursive subroutine recover_to(then)
   !< Back to `then`: the Fortran plot frames' plots ended, then Dear ImGui's error recovery (windows, then the current
   !< window's stacks); Dear ImGui's assertions off meanwhile (FIGURE's own repair, 'abort' included).
   type(record_sizes), intent(in)   :: then    !< Then.
   type(core_stack_sizes)           :: now     !< Dear ImGui's stacks now.
   procedure(recover_hook), pointer :: recover !< The plot frames' hook.
   logical                          :: asserts !< Dear ImGui's assertions were on.
   logical                          :: was     !< Not used.

   asserts = core_scope_asserts(.false.)
   muted = .true.
   if (c_associated(hook_recover)) then ! the Fortran frames' plots (before Dear ImGui's, as their ends)
      call c_f_procpointer(hook_recover, recover)
      call recover(then%frames)
   endif
   call core_stack_sizes_store(now)
   call core_stack_sizes_recover(then%s, window_only=now%window <= then%s%window)
   muted = .false.
   was = core_scope_asserts(asserts)
   endsubroutine recover_to

   recursive subroutine close_entry(e)
   !< Close what the entry opened, as its end would (Dear ImGui's end, the plot frames', FIGURE's style pop).
   type(record_entry), intent(in) :: e      !< Entry.
   procedure(close_hook), pointer :: close  !< The plot frames' hook.
   integer(c_int)                 :: status !< Not used.

   if (c_associated(hook_close)) then ! a Fortran frame's plot, subplot, aligned group or legend popup
      call c_f_procpointer(hook_close, close)
      if (close(e%kind) /= 0_c_int) return
   endif
   select case (e%kind)
   case (K_WINDOW)
      call core_scope_end(CORE_END_WINDOW, 0_c_int)
   case (K_CHILD)
      call core_scope_end(CORE_END_CHILD, 0_c_int)
   case (K_TAB_BAR)
      call core_scope_end(CORE_END_TAB_BAR, 0_c_int)
   case (K_TAB)
      call core_scope_end(CORE_END_TAB, 0_c_int)
   case (K_TABLE)
      call core_scope_end(CORE_END_TABLE, 0_c_int)
   case (K_TREE)
      call core_scope_end(CORE_TREE_POP, 0_c_int)
   case (K_MAIN_MENU_BAR)
      call core_scope_end(CORE_END_MAIN_MENU_BAR, 0_c_int)
   case (K_MENU_BAR)
      call core_scope_end(CORE_END_MENU_BAR, 0_c_int)
   case (K_MENU)
      call core_scope_end(CORE_END_MENU, 0_c_int)
   case (K_POPUP, K_LEGEND_POPUP) ! (a legend's popup outside a plot frame: EndLegendPopup is EndPopup)
      call core_scope_end(CORE_END_POPUP, 0_c_int)
   case (K_DOCK_LAYOUT)
      call core_scope_end(CORE_DOCK_BUILDER_FINISH, e%aux)
   case (K_ID)
      call core_scope_end(CORE_POP_ID, 0_c_int)
   case (K_DISABLED)
      call core_scope_end(CORE_END_DISABLED, 0_c_int)
   case (K_FONT)
      call core_scope_end(CORE_POP_FONT, 0_c_int)
   case (K_STYLE_COLOR)
      status = style_pop(0_c_int, 1_c_int)
   case (K_STYLE_VAR)
      status = style_pop(1_c_int, 1_c_int)
   case (K_GROUP)
      call core_scope_end(CORE_END_GROUP, 0_c_int)
   case (K_ALIGN)
      call core_align_end()
   case (K_ITEM_WIDTH)
      call core_scope_end(CORE_POP_ITEM_WIDTH, 0_c_int)
   case (K_TOOLTIP)
      call core_scope_end(CORE_END_TOOLTIP, 0_c_int)
   case (K_MULTI_SELECT) ! its requests dropped
      call core_scope_end(CORE_END_MULTI_SELECT, 0_c_int)
      call fig_multi_select_reset()
   case default ! K_PLOT, K_SUBPLOTS, K_PLOT3D, K_ALIGNED: the plot frames' (no ImPlot on the Fortran path)
   endselect
   endsubroutine close_entry

   recursive subroutine close_from(i, keep_style)
   !< Close the entries from `i` up, newest first, raw leftovers inside each recovered first. keep_style: the style
   !< colours and variables stay open (they belong to the frame, not to a scope: 'recover' closing missing ends).
   integer, intent(in) :: i          !< First entry.
   logical, intent(in) :: keep_style !< Style changes kept.
   type(record_entry)  :: e          !< The entry closed.
   integer             :: j          !< Entry.

   do j = n, i, -1
      if (j > n) cycle
      e = stack(j)
      if (keep_style .and. (e%kind == K_STYLE_COLOR .or. e%kind == K_STYLE_VAR)) cycle
      call erase_entry(j)
      if (NESTS(e%kind)) then
         if (grown_any(e%sizes, e%kind)) call recover_to(e%sizes)
      endif
      muted = .true.
      call close_entry(e)
      muted = .false.
   enddo
   endsubroutine close_from

   recursive function innermost() result(i)
   !< The innermost nesting entry (fonts, disabled blocks and style changes skipped); 0 when none.
   integer :: i !< Entry.

   do i = n, 1, -1
      if (NESTS(stack(i)%kind)) return
   enddo
   i = 0
   endfunction innermost

   recursive function nesting_open() result(c)
   !< The nesting entries open.
   integer :: c !< Count.
   integer :: i !< Entry.

   c = 0
   do i = 1, n
      if (NESTS(stack(i)%kind)) c = c + 1
   enddo
   endfunction nesting_open

   recursive function opener_of(e) result(s)
   !< The procedure that opened an entry.
   type(record_entry), intent(in) :: e !< Entry.
   character(len=:), allocatable  :: s !< Its name.

   if (e%who_len == 0) then
      s = trim(OPENERS(e%kind))
   else
      s = pool(e%who_at:e%who_at + e%who_len - 1)
   endif
   endfunction opener_of

   recursive function closer_of(e) result(s)
   !< The procedure that closes an entry (ImPlot's and ImPlot3D's style pops for their pushes).
   type(record_entry), intent(in) :: e !< Entry.
   character(len=:), allocatable  :: s !< Its name.

   s = trim(CLOSERS(e%kind))
   if (e%kind /= K_STYLE_COLOR .and. e%kind /= K_STYLE_VAR) return
   if (starts(pool(e%who_at:e%who_at + e%who_len - 1), 'ip_')) then
      s = 'ip_'//s(4:)
   elseif (starts(pool(e%who_at:e%who_at + e%who_len - 1), 'ip3_')) then
      s = 'ip3_'//s(4:)
   endif
   endfunction closer_of

   recursive function call_text(kind, opener, label, aux) result(s)
   !< A call as the program wrote it: opener('label'), opener(7) for an integer id or a dock id, opener() without
   !< label.
   integer(c_int),   intent(in)  :: kind   !< Kind.
   character(len=*), intent(in)  :: opener !< The procedure.
   character(len=*), intent(in)  :: label  !< Its label.
   integer(c_int),   intent(in)  :: aux    !< Its id.
   character(len=:), allocatable :: s      !< The call.

   if (len(label) > 0) then
      s = opener//"('"//label//"')"
   elseif (kind == K_ID .or. kind == K_DOCK_LAYOUT) then
      s = opener//'('//itoa(int(aux))//')'
   else
      s = opener//'()'
   endif
   endfunction call_text

   recursive function named(e) result(s)
   !< An entry as the program wrote it, with "(it returned false)" for an always-paired begin that returned false.
   type(record_entry), intent(in) :: e !< Entry.
   character(len=:), allocatable  :: s !< The call.

   s = call_text(e%kind, opener_of(e), pool(e%label_at:e%label_at + e%label_len - 1), e%aux)
   if (.not. TRUE_ONLY(e%kind) .and. .not. e%returned) s = s//' (it returned false)'
   endfunction named

   recursive function kind_openers(kind) result(s)
   !< The procedures that open a kind, for a message.
   integer(c_int), intent(in)    :: kind !< Kind.
   character(len=:), allocatable :: s    !< Their names.

   select case (kind)
   case (K_STYLE_COLOR)
      s = 'ig_push_style_color or ip_push_style_color'
   case (K_STYLE_VAR)
      s = 'ig_push_style_var or ip_push_style_var'
   case (K_WINDOW)
      s = 'ig_begin or ig_begin_side_bar'
   case (K_POPUP)
      s = 'ig_begin_popup, ig_begin_popup_context or ig_begin_popup_modal'
   case (K_TOOLTIP)
      s = 'ig_begin_tooltip or ig_begin_item_tooltip'
   case default
      s = trim(OPENERS(kind))
   endselect
   endfunction kind_openers

   pure recursive function starts(s, prefix) result(yes)
   !< `s` begins with `prefix`.
   character(len=*), intent(in) :: s      !< Text.
   character(len=*), intent(in) :: prefix !< Prefix.
   logical                      :: yes    !< It does.

   yes = .false.
   if (len(s) >= len(prefix)) yes = s(1:len(prefix)) == prefix
   endfunction starts

   pure recursive function same_text(a, b) result(yes)
   !< `a` and `b` are the same text (lengths included: Fortran's comparison pads with blanks).
   character(len=*), intent(in) :: a   !< Text.
   character(len=*), intent(in) :: b   !< Text.
   logical                      :: yes !< Equal.

   yes = len(a) == len(b)
   if (yes) yes = a == b
   endfunction same_text

   pure recursive function itoa(i) result(s)
   !< An integer as text (std::to_string's).
   integer, intent(in)           :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=12)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa
endmodule figure_scope_record
