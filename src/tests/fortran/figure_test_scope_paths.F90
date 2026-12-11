!< figure_test_scope_paths_work, the task's work of figure_test_scope_paths (a module procedure: it runs on a task's
!< thread).
module figure_test_scope_paths_work
!< figure_test_scope_paths_work, the task's work of figure_test_scope_paths (a module procedure: it runs on a task's
!< thread).
use, intrinsic :: iso_c_binding, only : c_int
use, intrinsic :: iso_fortran_env, only : int32
use figure, only : task_handle_object
use figure_c_native, only : fig_draw_refuse, fig_scope_close
use figure_scope_record, only : sc_close, sc_draw_refuse

implicit none
private
public :: refuse_job, refuse_work

type :: refuse_job
   !< The record's entry points called from a task: through the C++ (impl 1) or the Fortran implementation (2).
   integer(int32) :: impl = 1_int32       !< Implementation.
   integer(c_int) :: draw = -1_c_int      !< draw_refuse's answer.
   integer(c_int) :: draw_stat = -1_c_int !< ... with a stat.
   integer(c_int) :: close = -1_c_int     !< scope_close's answer.
endtype refuse_job

contains
   recursive subroutine refuse_work(h, data)
   !< draw_refuse (without and with a stat) and scope_close from the task: each refused (1), the first refusal kept
   !< in the task.
   type(task_handle_object), intent(inout) :: h    !< Handle.
   class(*),                 intent(inout) :: data !< A refuse_job.
   integer(c_int), parameter :: K_WINDOW = 1_c_int !< SCOPE_WINDOW.

   select type (data)
   type is (refuse_job)
      if (data%impl == 1_int32) then
         data%draw = fig_draw_refuse('ig_text', 7_c_int, 0_c_int)
         data%draw_stat = fig_draw_refuse('ig_button', 9_c_int, 1_c_int)
         data%close = fig_scope_close(K_WINDOW, 'ig_end', 6_c_int, 1_c_int, 0_c_int)
      else
         data%draw = sc_draw_refuse('ig_text', 0_c_int)
         data%draw_stat = sc_draw_refuse('ig_button', 1_c_int)
         data%close = sc_close(K_WINDOW, 'ig_end', 1_c_int, 0_c_int)
      endif
   endselect
   endsubroutine refuse_work
endmodule figure_test_scope_paths_work

program figure_test_scope_paths
!< figure_test_scope_paths, the usage checks and the scope record on both paths: native/figure_scope.cpp and
!< figure_scope_record, side by side.
!<
!< szaghi/figure#15 G3, the scope record's seam (src/paths/fortran/scope/). One headless program runs the same script
!< in each check mode ('abort', 'report', 'recover') twice: through the C++ record (`fig_scope_open`, `fig_scope_close`,
!< `fig_draw_refuse`, `fig_usage_error`, `fig_set_checks`, `fig_checks`, `fig_scope_report` of figure_c_native, the
!< hub's frames calling native/figure_scope.cpp's, its Fortran hooks set to NULL) and through the Fortran one (the
!< seam's `sc_*`, the hub's frames calling it through `sc_attach`'s hooks), the same Dear ImGui calls around both (the
!< begins and ends the wrappers make). Every answer (0 go on, 1 refused, 2 stop), last error, report (status, notify,
!< messages) and the sizes of Dear ImGui's stacks at chosen points are logged and the two logs compared line by line
!< (after a first run through the C++, not compared, that warms Dear ImGui up: its windows exist in both runs):
!<
!< - wrong ends (the open scope named, `close it with ... before ...`), in 'recover' the scopes opened after it closed;
!<   ends with a stat of their own; no scope open; a kind not open; pops of style changes (too many, none open,
!<   ImPlot's and ImPlot3D's closers); fonts and disabled blocks still open inside a window's end; raw leftovers inside
!<   a window and a tree (`Dear ImGui holds ...`); ends after a begin that returned false (a table, a dock layout, a
!<   plot, a menu) and an always-paired begin that returned false (a collapsed window);
!< - scopes left open at the frame's end (windows, a menu bar, a child, a tab bar and tab, a table, a tree, an id, a
!<   group, an item width, an aligned group, a Fortran plot frame's plot, style changes, a popup, a tooltip, a disabled
!<   block, a font, a multi-selection) and a raw window and id (the frame's base recovered), reported by the next frame;
!< - calls between frames (`no frame open`), with and without a stat; Dear ImGui's own error (End called too many
!<   times, not in 'abort', where Dear ImGui asserts); more than 20 errors (`(and N more)`); the same error two frames
!<   running ('recover': notified once); an unknown mode refused;
!< - from a task: draw_refuse and scope_close refused, the task's failure the same.
!<
!< Each record also stays idle while the other is attached (its report empty). With FIGURE_TEST_TRACE set in the
!< environment every log line is printed as it is made (the last one before a crash).
use, intrinsic :: iso_c_binding, only : c_bool, c_double, c_float, c_funptr, c_int, c_null_char, c_null_funptr, &
                                         c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : error_unit, int32, output_unit, real64
use figure, only : app_object, figure_last_error, FIG_OK, task_object
use figure_c_native, only : fig_align_begin, fig_align_end, fig_checks, fig_draw_refuse, fig_pop_style, &
                            fig_push_style_color, fig_push_style_var, fig_scope_close, fig_scope_open, &
                            fig_scope_report, fig_set_checks, fig_set_last_error, fig_usage_error
use figure_cimgui, only : im_vec2, igBegin, igBeginChild_Str, igBeginDisabled, igBeginGroup, igBeginMainMenuBar, &
                          igBeginMenuBar, igBeginMultiSelect, igBeginPopup, igBeginTabBar, igBeginTabItem, &
                          igBeginTable, igBeginTooltip, igEnd, igEndChild, igEndDisabled, igEndGroup, &
                          igEndMainMenuBar, igEndMenuBar, igEndPopup, igEndTabBar, igEndTabItem, igEndTable, &
                          igEndTooltip, igGetFont, igOpenPopup_Str, igPopFont, igPopID, igPopItemWidth, igPushFont, &
                          igPushID_Str, igPushItemWidth, igPushStyleVar_Float, igSetNextWindowCollapsed, &
                          igTreeNodeEx_Str, igTreePop
use figure_cimgui_enums, only : ImGuiCond_Always, ImGuiStyleVar_Alpha, ImGuiTreeNodeFlags_DefaultOpen, &
                                ImGuiWindowFlags_MenuBar
use figure_core_scope, only : core_stack_sizes, core_stack_sizes_store
use figure_hub_loop, only : loop_begin_frame, loop_end_frame
use figure_hub_loop_ref, only : ref_app_init_headless
use figure_plot_frame, only : pf_begin_plot, pf_end_plot
use figure_plot_scope, only : plot_path_ready
use figure_scope_record, only : sc_attach, sc_checks, sc_close, sc_draw_refuse, sc_open, sc_report, sc_set_checks, &
                                sc_usage_error
use figure_test_scope_paths_work, only : refuse_job, refuse_work

implicit none
integer(c_int), parameter :: K_WINDOW = 1_c_int, K_CHILD = 2_c_int, K_TAB_BAR = 3_c_int, K_TAB = 4_c_int    !< Kinds.
integer(c_int), parameter :: K_TABLE = 5_c_int, K_TREE = 6_c_int, K_MAIN_MENU_BAR = 7_c_int                 !< Kinds.
integer(c_int), parameter :: K_MENU_BAR = 8_c_int, K_MENU = 9_c_int, K_POPUP = 10_c_int, K_PLOT = 11_c_int  !< Kinds.
integer(c_int), parameter :: K_DOCK_LAYOUT = 13_c_int, K_ID = 14_c_int, K_DISABLED = 15_c_int               !< Kinds.
integer(c_int), parameter :: K_FONT = 16_c_int, K_STYLE_COLOR = 17_c_int, K_STYLE_VAR = 18_c_int            !< Kinds.
integer(c_int), parameter :: K_GROUP = 19_c_int, K_ALIGN = 20_c_int, K_ITEM_WIDTH = 21_c_int                !< Kinds.
integer(c_int), parameter :: K_TOOLTIP = 22_c_int, K_MULTI_SELECT = 26_c_int                                !< Kinds.
integer,        parameter :: MAX_LINES = 2000 !< Log lines per run.
character(len=*), parameter :: MODES(0:2) = [character(len=7) :: 'abort', 'report', 'recover'] !< The modes.

type :: line
   !< A log line.
   character(len=:), allocatable :: s !< Text.
endtype line

interface
   subroutine fig_set_scope_hooks(begin, end, reset) bind(C, name='fig_set_scope_hooks')
   !< The hub's frame hooks of the record (NULL: native/figure_scope.cpp's own).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: begin !< Frame begin.
   type(c_funptr), value :: end   !< Frame end.
   type(c_funptr), value :: reset !< Reset.
   endsubroutine fig_set_scope_hooks
endinterface

type(app_object) :: app             !< Application.
type(line)       :: lg(MAX_LINES, 2) !< The two runs' logs.
integer          :: nlog(2)         !< Their lines.
integer          :: impl            !< The implementation running: 1 C++, 2 Fortran.
integer          :: m               !< Mode.
logical          :: test_passed(6)  !< Per-check outcome.
logical          :: idle(2)         !< The other record stayed idle.
logical          :: trace           !< Every log line printed as it is made (FIGURE_TEST_TRACE set).
integer          :: tlen            !< Its length.

call get_environment_variable('FIGURE_TEST_TRACE', length=tlen)
trace = tlen > 0
test_passed = .false.
! the hub's C++ loop: the only one that calls a record through the hub's hooks, so that either record is attached
if (ref_app_init_headless(800_c_int, 600_c_int) /= FIG_OK) error stop 'figure_test_scope_paths: no init'
if (.not. app%next_frame()) error stop 'figure_test_scope_paths: no first frame'
call plot_path_ready() ! the Fortran plot frames' hooks, given to both records (sc_plot_hooks forwards them)
nlog = 0 ! a first run through the C++ to warm Dear ImGui up (its windows created, the collapsed one collapsed): not
impl = 1  ! compared
idle = .true.
call run_mode(1_c_int)
do m = 0, 2
   nlog = 0
   idle = .true.
   do impl = 1, 2
      call run_mode(int(m, c_int))
   enddo
   test_passed(m + 1) = compare('mode '//trim(MODES(m))) .and. all(idle)
   if (.not. all(idle)) write(error_unit, '(A,2L2)') 'a record not idle while the other ran:', idle
   if (m == 1) call print_log(2)
enddo
call task_refusals(test_passed(4))
call unknown_mode(test_passed(5))
call checks_query(test_passed(6))
call app%destroy()

write(output_unit, '(A,*(L2))') 'figure_test_scope_paths checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   ! ---- the script ---------------------------------------------------------------------------------------------------
   subroutine run_mode(mode)
   !< The script in a mode, through the implementation `impl`.
   integer(c_int), intent(in) :: mode !< Mode.
   integer(c_int)             :: s    !< Status.
   integer                    :: k    !< Frame.

   call attach(impl)
   s = r_set(mode)
   call frame_pairs(mode)
   call boundary(.true.)
   call frame_left_open()
   call boundary(.false.)
   call frame_errors()
   call boundary(.false.)
   do k = 1, 2
      s = r_usage('the same error', 0_c_int)
      call boundary(.false.)
   enddo
   call boundary(.false.)
   s = r_set(1_c_int)
   endsubroutine run_mode

   subroutine frame_pairs(mode)
   !< Wrong ends, ends with a stat, no scope open, style pops, windows' inner fonts and disabled blocks, raw leftovers,
   !< begins that returned false.
   integer(c_int), intent(in) :: mode !< Mode.
   integer(c_int)             :: a    !< Answer.
   logical(c_bool)            :: r    !< A begin's result.

   ! a wrong end: the open scope is the tree ('recover': the tree and the id closed, the window ended)
   call beg(K_WINDOW, 'A')
   call beg(K_ID, 'id')
   call beg(K_TREE, 'T')
   call fin(K_WINDOW, 'ig_end')
   call fin(K_TREE, 'ig_tree_pop')
   call fin(K_ID, 'ig_pop_id')
   call fin(K_WINDOW, 'ig_end')
   call sizes('after A')
   ! an end of a kind not open, with a stat of its own; then the right ends
   call beg(K_WINDOW, 'B')
   call beg(K_GROUP, '')
   call fin(K_ID, 'ig_pop_id', has_stat=1_c_int)
   call fin(K_TABLE, 'ig_end_table')
   call fin(K_GROUP, 'ig_end_group')
   call fin(K_WINDOW, 'ig_end')
   ! style changes: too many pops, the right ones, none open; ImPlot's closer for a push of its own
   call beg(K_WINDOW, 'C')
   call beg(K_STYLE_COLOR, 'Text')
   call beg(K_STYLE_COLOR, 'Button')
   call fin(K_STYLE_COLOR, 'ig_pop_style_color', n=3_c_int)
   call fin(K_STYLE_COLOR, 'ig_pop_style_color', n=2_c_int)
   call fin(K_STYLE_VAR, 'ig_pop_style_var')
   call fin(K_STYLE_VAR, 'ig_pop_style_var', n=2_c_int, has_stat=1_c_int)
   call fin(K_WINDOW, 'ig_end')
   call sizes('after C')
   ! a font and a disabled block still open at a window's end
   call beg(K_WINDOW, 'D')
   call beg(K_FONT, '')
   call beg(K_DISABLED, '')
   call fin(K_WINDOW, 'ig_end')
   call sizes('after D')
   ! raw leftovers inside a window and inside a tree
   call beg(K_WINDOW, 'E')
   call igPushID_Str('raw'//c_null_char)
   call fin(K_WINDOW, 'ig_end')
   call beg(K_WINDOW, 'E2')
   call beg(K_TREE, 'raw tree')
   call igPushStyleVar_Float(ImGuiStyleVar_Alpha, 0.5_c_float)
   call fin(K_TREE, 'ig_tree_pop')
   call fin(K_WINDOW, 'ig_end')
   call sizes('after E')
   ! ends after begins that returned false (no Dear ImGui call: the record only); no scope open
   call r_open(K_TABLE, 'ig_begin_table', 'tb', 0_c_int, 0_c_int)
   call fin(K_TABLE, 'ig_end_table')
   call r_open(K_DOCK_LAYOUT, 'ig_dock_layout_begin', '', 0_c_int, 7_c_int)
   call fin(K_DOCK_LAYOUT, 'ig_dock_layout_end')
   call r_open(K_PLOT, 'ip_begin_plot', 'P0', 0_c_int, 0_c_int)
   call fin(K_PLOT, 'ip_end_plot', has_stat=1_c_int)
   call r_open(K_MENU, 'ig_begin_menu', 'File', 0_c_int, 0_c_int)
   call fin(K_MENU, 'ig_end_menu')
   call fin(K_TREE, 'ig_tree_pop')
   call fin(K_TOOLTIP, 'ig_end_tooltip')
   ! the main menu bar, paired
   call beg(K_MAIN_MENU_BAR, '')
   call fin(K_MAIN_MENU_BAR, 'ig_end_main_menu_bar')
   ! usage errors of the wrappers, a drawing call in the frame
   a = r_usage('ig_table_sort: no table is open', 0_c_int)
   a = r_usage('ig_table_sort: no table is open', 1_c_int)
   a = r_draw('ig_text', 0_c_int)
   ! Dear ImGui's own error ('abort' excepted: its assertions are on there)
   if (mode /= 0_c_int) then
      call igEnd()
      call note('raw igEnd: "'//figure_last_error()//'"')
   endif
   ! a collapsed window: an always-paired begin that returned false, left open (reported by the next frame)
   call igSetNextWindowCollapsed(.true._c_bool, ImGuiCond_Always)
   r = igBegin('F'//c_null_char, c_null_ptr, 0_c_int)
   call r_open(K_WINDOW, 'ig_begin', 'F', merge(1_c_int, 0_c_int, logical(r)), 0_c_int)
   call sizes('end of frame pairs')
   endsubroutine frame_pairs

   subroutine frame_left_open()
   !< Scopes of every kind left open at the frame's end, and a raw window and id: closed by the frame's end, reported
   !< by the next frame.

   call raw_window() ! first, at the top level: the frame's base recovered at its end
   call beg(K_WINDOW, 'H', ImGuiWindowFlags_MenuBar)
   call beg(K_MENU_BAR, '')
   call r_close_note(K_DISABLED, 'ig_end_disabled')
   call beg(K_WINDOW, 'G')
   call beg(K_CHILD, 'ch')
   call beg(K_TAB_BAR, 'tabs')
   call beg(K_TAB, 'tab')
   call beg(K_TREE, 'tree')
   call beg(K_ID, 'id2')
   call beg(K_TABLE, 't2')
   call sizes('end of frame left open, part 1')
   call boundary(.false.) ! (two frames: each report under 20 messages)
   call beg(K_WINDOW, 'G2')
   call beg(K_GROUP, '')
   call beg(K_ITEM_WIDTH, '')
   call beg(K_ALIGN, 'al')
   call beg(K_STYLE_COLOR, 'Text', who='ip_push_style_color')
   call beg(K_STYLE_VAR, 'Alpha', who='ip3_push_style_var')
   call beg(K_DISABLED, '')
   call beg(K_FONT, '')
   call beg(K_WINDOW, 'G3')
   call beg(K_PLOT, 'P')
   call beg(K_WINDOW, 'G4')
   call beg(K_POPUP, 'pp')
   call beg(K_WINDOW, 'G5')
   call beg(K_TOOLTIP, '')
   call beg(K_WINDOW, 'G6')
   call beg(K_MULTI_SELECT, '')
   call sizes('end of frame left open, part 2')
   endsubroutine frame_left_open

   subroutine frame_errors()
   !< More than 20 usage errors in a frame.
   integer(c_int) :: a !< Answer.
   integer        :: k !< Error.

   do k = 1, 25
      a = r_usage('usage error '//itoa(k), 0_c_int)
   enddo
   endsubroutine frame_errors

   subroutine raw_window()
   !< A window and an id pushed through the raw bindings, left open.
   logical(c_bool) :: r !< Begin's result.

   r = igBegin('raw window'//c_null_char, c_null_ptr, 0_c_int)
   call igPushID_Str('raw id'//c_null_char)
   endsubroutine raw_window

   ! ---- the frames ---------------------------------------------------------------------------------------------------
   subroutine attach(which)
   !< The hub's frames given to the C++ record (1: the Fortran hooks NULL) or to the Fortran one (2), at a frame
   !< boundary; both reports drained (and logged, the other's checked empty).
   integer, intent(in) :: which  !< Implementation.
   integer(c_int)      :: s      !< Status.
   integer(c_int)      :: notify !< Notify.
   integer(c_int)      :: running !< The loop runs.

   s = loop_end_frame()
   if (which == 1) then
      call fig_set_scope_hooks(c_null_funptr, c_null_funptr, c_null_funptr)
   else
      call sc_attach(force=.true.)
   endif
   s = loop_begin_frame(running)
   s = fig_scope_report(notify)
   s = sc_report(notify)
   endsubroutine attach

   subroutine boundary(between)
   !< The frame ended and the next begun (the hub's: the record attached closes what is left open), `between`: calls
   !< made between the two; then the report of the implementation running, logged with the sizes of Dear ImGui's
   !< stacks. The other record's report is checked empty.
   logical, intent(in) :: between !< Calls between the frames.
   integer(c_int)      :: s       !< Status.
   integer(c_int)      :: notify  !< Notify.
   integer(c_int)      :: running !< The loop runs.
   integer(c_int)      :: a       !< Answer.

   s = loop_end_frame()
   call note('end frame: '//itoa(int(s)))
   if (between) then
      a = r_draw('ig_text', 0_c_int)
      a = r_draw('ig_button', 1_c_int)
      a = r_close(K_WINDOW, 'ig_end', 1_c_int, 0_c_int)
      a = r_close(K_WINDOW, 'ig_end', 1_c_int, 1_c_int)
      a = r_usage('between frames', 0_c_int)
      call r_open(K_WINDOW, 'ig_begin', 'outside', 1_c_int, 0_c_int) ! (ignored: no frame)
   endif
   s = loop_begin_frame(running)
   call note('begin frame: '//itoa(int(s)))
   call clear_error()
   if (impl == 1) then
      s = fig_scope_report(notify)
   else
      s = sc_report(notify)
   endif
   call note('report: '//itoa(int(s))//' notify '//itoa(int(notify))//' "'//figure_last_error()//'"')
   call clear_error()
   if (impl == 1) then ! the other record's report: empty
      s = sc_report(notify)
      if (s /= FIG_OK .or. len(figure_last_error()) > 0) idle(2) = .false.
   else
      s = fig_scope_report(notify)
      if (s /= FIG_OK .or. len(figure_last_error()) > 0) idle(1) = .false.
   endif
   call sizes('frame begun')
   endsubroutine boundary

   ! ---- a begin and an end as the wrappers make them --------------------------------------------------------------
   subroutine beg(kind, label, flags, who)
   !< A begin or a push of `kind` (Dear ImGui's, FIGURE's native ones for style changes and aligned groups, the
   !< Fortran plot frame's), then its scope in the record.
   integer(c_int),   intent(in)           :: kind  !< Kind.
   character(len=*), intent(in)           :: label !< Label.
   integer(c_int),   intent(in), optional :: flags !< Window flags.
   character(len=*), intent(in), optional :: who   !< The opener, when not the usual one.
   character(len=:), allocatable          :: w     !< Opener.
   logical(c_bool)                        :: r     !< Result.
   type(c_ptr)                            :: p     !< Pointer result.
   integer(c_int)                         :: s     !< Status.
   real(c_double)                         :: v(2)  !< A style variable.

   r = .true.
   select case (kind)
   case (K_WINDOW)
      w = 'ig_begin'
      if (present(flags)) then
         r = igBegin(label//c_null_char, c_null_ptr, flags)
      else
         r = igBegin(label//c_null_char, c_null_ptr, 0_c_int)
      endif
   case (K_CHILD)
      w = 'ig_begin_child'
      r = igBeginChild_Str(label//c_null_char, im_vec2(0.0_c_float, 0.0_c_float), 0_c_int, 0_c_int)
   case (K_TAB_BAR)
      w = 'ig_begin_tab_bar'
      r = igBeginTabBar(label//c_null_char, 0_c_int)
   case (K_TAB)
      w = 'ig_begin_tab'
      r = igBeginTabItem(label//c_null_char, c_null_ptr, 0_c_int)
   case (K_TABLE)
      w = 'ig_begin_table'
      r = igBeginTable(label//c_null_char, 2_c_int, 0_c_int, im_vec2(0.0_c_float, 0.0_c_float), 0.0_c_float)
   case (K_TREE)
      w = 'ig_tree_node'
      r = igTreeNodeEx_Str(label//c_null_char, ImGuiTreeNodeFlags_DefaultOpen)
   case (K_MAIN_MENU_BAR)
      w = 'ig_begin_main_menu_bar'
      r = igBeginMainMenuBar()
   case (K_MENU_BAR)
      w = 'ig_begin_menu_bar'
      r = igBeginMenuBar()
   case (K_POPUP)
      w = 'ig_begin_popup'
      r = igOpenPopup_Str(label//c_null_char, 0_c_int)
      r = igBeginPopup(label//c_null_char, 0_c_int)
   case (K_PLOT)
      w = 'ip_begin_plot'
      r = logical(pf_begin_plot(label, 300.0_real64, 200.0_real64), c_bool)
   case (K_ID)
      w = 'ig_push_id'
      call igPushID_Str(label//c_null_char)
   case (K_DISABLED)
      w = 'ig_begin_disabled'
      call igBeginDisabled(.true._c_bool)
   case (K_FONT)
      w = 'ig_push_font'
      call igPushFont(igGetFont(), 0.0_c_float)
   case (K_STYLE_COLOR)
      w = 'ig_push_style_color'
      s = fig_push_style_color(0_c_int, label, len(label, c_int), [1.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float])
   case (K_STYLE_VAR)
      w = 'ig_push_style_var'
      v = [0.5_c_double, 0.0_c_double]
      s = fig_push_style_var(0_c_int, label, len(label, c_int), v, 1_c_int)
   case (K_GROUP)
      w = 'ig_begin_group'
      call igBeginGroup()
   case (K_ALIGN)
      w = 'ig_align_begin'
      s = fig_align_begin(label, len(label, c_int), 1_c_int)
   case (K_ITEM_WIDTH)
      w = 'ig_push_item_width'
      call igPushItemWidth(100.0_c_float)
   case (K_TOOLTIP)
      w = 'ig_begin_tooltip'
      r = igBeginTooltip()
   case (K_MULTI_SELECT)
      w = 'ig_begin_multi_select'
      p = igBeginMultiSelect(0_c_int, -1_c_int, -1_c_int)
   case default
      error stop 'figure_test_scope_paths: no begin for this kind'
   endselect
   if (present(who)) w = who
   call r_open(kind, w, label, merge(1_c_int, 0_c_int, logical(r)), 0_c_int)
   endsubroutine beg

   subroutine fin(kind, who, n, has_stat)
   !< An end or a pop of `kind`: the record first, then (answer 0) Dear ImGui's end, FIGURE's native one or the
   !< Fortran plot frame's.
   integer(c_int),   intent(in)           :: kind     !< Kind.
   character(len=*), intent(in)           :: who      !< The procedure.
   integer(c_int),   intent(in), optional :: n        !< Pops.
   integer(c_int),   intent(in), optional :: has_stat !< 1: with a stat.
   integer(c_int)                         :: k        !< Pops.
   integer(c_int)                         :: hs       !< Stat.
   integer(c_int)                         :: s        !< Status.

   k = 1_c_int
   if (present(n)) k = n
   hs = 0_c_int
   if (present(has_stat)) hs = has_stat
   if (r_close(kind, who, k, hs) /= 0_c_int) return
   select case (kind)
   case (K_WINDOW)
      call igEnd()
   case (K_CHILD)
      call igEndChild()
   case (K_TAB_BAR)
      call igEndTabBar()
   case (K_TAB)
      call igEndTabItem()
   case (K_TABLE)
      call igEndTable()
   case (K_TREE)
      call igTreePop()
   case (K_MAIN_MENU_BAR)
      call igEndMainMenuBar()
   case (K_MENU_BAR)
      call igEndMenuBar()
   case (K_POPUP)
      call igEndPopup()
   case (K_PLOT)
      call pf_end_plot()
   case (K_ID)
      call igPopID()
   case (K_DISABLED)
      call igEndDisabled()
   case (K_FONT)
      call igPopFont()
   case (K_STYLE_COLOR)
      s = fig_pop_style(0_c_int, k)
   case (K_STYLE_VAR)
      s = fig_pop_style(1_c_int, k)
   case (K_GROUP)
      call igEndGroup()
   case (K_ALIGN)
      call fig_align_end()
   case (K_ITEM_WIDTH)
      call igPopItemWidth()
   case (K_TOOLTIP)
      call igEndTooltip()
   endselect
   endsubroutine fin

   subroutine r_close_note(kind, who)
   !< An end the record refuses (nothing of the kind open), logged.
   integer(c_int),   intent(in) :: kind !< Kind.
   character(len=*), intent(in) :: who  !< The procedure.
   integer(c_int)               :: a    !< Answer.

   a = r_close(kind, who, 1_c_int, 1_c_int)
   endsubroutine r_close_note

   ! ---- the two implementations --------------------------------------------------------------------------------------
   subroutine r_open(kind, who, label, returned, aux)
   !< A scope opened in the record running.
   integer(c_int),   intent(in) :: kind     !< Kind.
   character(len=*), intent(in) :: who      !< The procedure.
   character(len=*), intent(in) :: label    !< Label.
   integer(c_int),   intent(in) :: returned !< What the begin returned.
   integer(c_int),   intent(in) :: aux      !< Id.

   if (impl == 1) then
      call fig_scope_open(kind, who, len(who, c_int), label, len(label, c_int), returned, aux)
   else
      call sc_open(kind, who, label, returned, aux)
   endif
   call note('open '//who//"('"//label//"') returned "//itoa(int(returned)))
   endsubroutine r_open

   function r_close(kind, who, n, has_stat) result(action)
   !< An end checked by the record running, logged with its last error.
   integer(c_int),   intent(in) :: kind     !< Kind.
   character(len=*), intent(in) :: who      !< The procedure.
   integer(c_int),   intent(in) :: n        !< Pops.
   integer(c_int),   intent(in) :: has_stat !< 1: with a stat.
   integer(c_int)               :: action   !< Answer.

   call clear_error()
   if (impl == 1) then
      action = fig_scope_close(kind, who, len(who, c_int), n, has_stat)
   else
      action = sc_close(kind, who, n, has_stat)
   endif
   call note('close '//who//' n '//itoa(int(n))//' stat '//itoa(int(has_stat))//': '//itoa(int(action))//' "'// &
             figure_last_error()//'"')
   endfunction r_close

   function r_usage(msg, has_stat) result(action)
   !< A wrapper's usage error, logged.
   character(len=*), intent(in) :: msg      !< Message.
   integer(c_int),   intent(in) :: has_stat !< 1: with a stat.
   integer(c_int)               :: action   !< Answer.

   call clear_error()
   if (impl == 1) then
      action = fig_usage_error(msg, len(msg, c_int), has_stat)
   else
      action = sc_usage_error(msg, has_stat)
   endif
   call note('usage error stat '//itoa(int(has_stat))//': '//itoa(int(action))//' "'//figure_last_error()//'"')
   endfunction r_usage

   function r_draw(who, has_stat) result(action)
   !< A drawing entry point's check, logged.
   character(len=*), intent(in) :: who      !< The entry point.
   integer(c_int),   intent(in) :: has_stat !< 1: with a stat.
   integer(c_int)               :: action   !< Answer.

   call clear_error()
   if (impl == 1) then
      action = fig_draw_refuse(who, len(who, c_int), has_stat)
   else
      action = sc_draw_refuse(who, has_stat)
   endif
   call note('draw '//who//' stat '//itoa(int(has_stat))//': '//itoa(int(action))//' "'//figure_last_error()//'"')
   endfunction r_draw

   function r_set(mode) result(status)
   !< The mode set in the record running, logged.
   integer(c_int), intent(in) :: mode   !< Mode.
   integer(c_int)             :: status !< Status.

   call clear_error()
   if (impl == 1) then
      status = fig_set_checks(mode)
   else
      status = sc_set_checks(mode)
   endif
   call note('set checks '//itoa(int(mode))//': '//itoa(int(status))//' "'//figure_last_error()//'"')
   endfunction r_set

   ! ---- the other checks ---------------------------------------------------------------------------------------------
   subroutine task_refusals(ok)
   !< draw_refuse and scope_close called from a task: refused (1) by both, the task's failure the same.
   logical, intent(out)          :: ok      !< Outcome.
   type(task_object)             :: t       !< Task.
   type(refuse_job)              :: job     !< Its data.
   class(*), allocatable         :: data    !< Its result.
   integer(int32)                :: st(2)   !< The results' statuses.
   integer(c_int)                :: got(3, 2) !< The answers.
   character(len=:), allocatable :: msg(:)  !< The failures' messages.
   integer                       :: k, i    !< Implementation, wait.

   allocate(character(len=256) :: msg(2))
   got = -9_c_int
   do k = 1, 2
      impl = k
      call attach(k)
      job%impl = int(k, int32)
      call t%start(refuse_work, job, stat=st(k))
      do i = 1, 100000
         if (t%done()) exit
         call pause_ms()
      enddo
      call t%result(data, stat=st(k))
      msg(k) = figure_last_error()
      select type (data)
      type is (refuse_job)
         got(:, k) = [data%draw, data%draw_stat, data%close]
      endselect
   enddo
   ok = all(got == 1_c_int) .and. st(1) == st(2) .and. msg(1) == msg(2) .and. st(1) /= FIG_OK
   write(output_unit, '(A,6(1X,I0),2(1X,I0))') 'task: answers C++, Fortran; statuses', got, st
   write(output_unit, '(A)') 'task: "'//trim(msg(2))//'"'
   if (.not. ok) write(error_unit, '(A)') 'task refusals differ: "'//trim(msg(1))//'"'
   endsubroutine task_refusals

   subroutine unknown_mode(ok)
   !< A mode out of range: FIG_ERR_ARGUMENT and the same message, the mode kept.
   logical, intent(out)          :: ok   !< Outcome.
   integer(c_int)                :: s(4) !< Statuses.
   character(len=:), allocatable :: msg(:) !< Messages.

   allocate(character(len=128) :: msg(4))
   s(1) = fig_set_checks(3_c_int)
   msg(1) = figure_last_error()
   s(2) = sc_set_checks(3_c_int)
   msg(2) = figure_last_error()
   s(3) = fig_set_checks(-1_c_int)
   msg(3) = figure_last_error()
   s(4) = sc_set_checks(-1_c_int)
   msg(4) = figure_last_error()
   ok = s(1) == s(2) .and. s(3) == s(4) .and. s(1) /= FIG_OK .and. msg(1) == msg(2) .and. msg(3) == msg(4) .and. &
        fig_checks() == sc_checks()
   write(output_unit, '(A,4(1X,I0),A)') 'unknown mode: statuses', s, ' "'//trim(msg(2))//'"'
   endsubroutine unknown_mode

   subroutine checks_query(ok)
   !< The mode set and read back by both, in every mode.
   logical, intent(out) :: ok   !< Outcome.
   integer(c_int)       :: k    !< Mode.
   integer(c_int)       :: s(2) !< Statuses.

   ok = .true.
   do k = 0_c_int, 2_c_int
      s(1) = fig_set_checks(k)
      s(2) = sc_set_checks(k)
      ok = ok .and. all(s == FIG_OK) .and. fig_checks() == k .and. sc_checks() == k
   enddo
   s(1) = fig_set_checks(1_c_int)
   s(2) = sc_set_checks(1_c_int)
   endsubroutine checks_query

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   subroutine sizes(tag)
   !< The sizes of Dear ImGui's stacks, logged.
   character(len=*), intent(in) :: tag !< Where.
   type(core_stack_sizes)       :: z   !< Sizes.

   call core_stack_sizes_store(z)
   call note('sizes '//tag//': '//itoa(int(z%window))//' '//itoa(int(z%id))//' '//itoa(int(z%tree))//' '// &
             itoa(int(z%color))//' '//itoa(int(z%style_var))//' '//itoa(int(z%font))//' '//                  &
             itoa(int(z%focus_scope))//' '//itoa(int(z%group))//' '//itoa(int(z%item_flags))//' '//           &
             itoa(int(z%begin_popup))//' '//itoa(int(z%disabled)))
   endsubroutine sizes

   subroutine note(text)
   !< A line of the running implementation's log.
   character(len=*), intent(in) :: text !< Text.

   if (trace) write(output_unit, '(I0,A)') impl, ' '//text
   if (trace) flush(output_unit)
   if (nlog(impl) >= MAX_LINES) return
   nlog(impl) = nlog(impl) + 1
   lg(nlog(impl), impl)%s = text
   endsubroutine note

   function compare(what) result(same)
   !< The two logs equal, line by line (the first differences printed).
   character(len=*), intent(in) :: what !< The run.
   logical                      :: same !< Equal.
   integer                      :: i    !< Line.
   integer                      :: bad  !< Differences.

   bad = 0
   do i = 1, min(nlog(1), nlog(2))
      if (len(lg(i, 1)%s) == len(lg(i, 2)%s)) then
         if (lg(i, 1)%s == lg(i, 2)%s) cycle
      endif
      bad = bad + 1
      if (bad <= 5) then
         write(error_unit, '(A,I0,A)') what//': line ', i, ' differs'
         write(error_unit, '(A)') '  C++:     '//lg(i, 1)%s
         write(error_unit, '(A)') '  Fortran: '//lg(i, 2)%s
      endif
   enddo
   same = bad == 0 .and. nlog(1) == nlog(2) .and. nlog(1) > 0 .and. nlog(1) < MAX_LINES
   write(output_unit, '(A,I0,A,I0,A,I0,A)') what//': ', nlog(1), ' and ', nlog(2), ' lines, ', bad, ' differ'
   endfunction compare

   subroutine print_log(which)
   !< A run's log printed.
   integer, intent(in) :: which !< Implementation.
   integer             :: i     !< Line.

   do i = 1, nlog(which)
      write(output_unit, '(A)') '  | '//lg(i, which)%s
   enddo
   endsubroutine print_log

   subroutine clear_error()
   !< The last error emptied.
   call fig_set_last_error('', 0_c_int)
   endsubroutine clear_error

   subroutine pause_ms()
   !< About a millisecond.
   integer(int32) :: c0, c, rate !< Clock.

   call system_clock(c0, rate)
   do
      call system_clock(c)
      if (real(c - c0, real64) >= 1.0e-3_real64 * real(rate, real64)) exit
   enddo
   endsubroutine pause_ms

   function itoa(i) result(s)
   !< An integer as text.
   integer, intent(in)           :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=12)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa
endprogram figure_test_scope_paths
