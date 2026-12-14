!< figure_test_scope_paths_work, the task's work of figure_test_scope_paths (a module procedure: it runs on a task's
!< thread).
module figure_test_scope_paths_work
!< figure_test_scope_paths_work, the task's work of figure_test_scope_paths (a module procedure: it runs on a task's
!< thread).
use, intrinsic :: iso_c_binding, only : c_int
use figure, only : task_handle_object
use figure_scope_record, only : sc_close, sc_draw_refuse

implicit none
private
public :: refuse_job, refuse_work

type :: refuse_job
   !< The record's entry points called from a task.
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
      data%draw = sc_draw_refuse('ig_text', 0_c_int)
      data%draw_stat = sc_draw_refuse('ig_button', 1_c_int)
      data%close = sc_close(K_WINDOW, 'ig_end', 1_c_int, 0_c_int)
   endselect
   endsubroutine refuse_work
endmodule figure_test_scope_paths_work

program figure_test_scope_paths
!< figure_test_scope_paths, the usage checks and the scope record: figure_scope_record's answers, errors and reports.
!<
!< szaghi/figure#15 G3, the scope record's seam (src/paths/fortran/scope/), P27 (K12). Once a side-by-side test (the
!< same script through native/figure_scope.cpp's record and the Fortran one, their logs compared line by line); since
!< K12 the Fortran record (the seam's `sc_*`, called by the Fortran path's frame loop at each frame's end and begin) runs
!< alone, around the core's begins and ends as the wrappers make them (implementation B's `ui_*`, FIGURE's style pushes
!< and aligned groups, the Fortran plot frame's plots), in each check mode ('abort', 'report', 'recover'), and every
!< answer (0 go on, 1 refused, 2 stop), last error, report (status, notify, messages) and the sizes of the core's stacks
!< at chosen points is checked against the log recorded from it where it equalled the C++ record's (figure_test_expect,
!< src/tests/data/sbs), after a first run, not checked, that warms the core up (its windows exist in every run):
!<
!< - wrong ends (the open scope named, `close it with ... before ...`), in 'recover' the scopes opened after it closed;
!<   ends with a stat of their own; no scope open; a kind not open; pops of style changes (too many, none open,
!<   ImPlot's and ImPlot3D's closers); fonts and disabled blocks still open inside a window's end; raw leftovers inside
!<   a window and a tree (`Dear ImGui holds ...`); ends after a begin that returned false (a table, a dock layout, a
!<   plot, a menu) and an always-paired begin that returned false (a collapsed window);
!< - scopes left open at the frame's end (windows, a menu bar, a child, a tab bar and tab, a table, a tree, an id, a
!<   group, an item width, an aligned group, a Fortran plot frame's plot, style changes, a popup, a tooltip, a disabled
!<   block, a font, a multi-selection) and a raw window and id (the frame's base recovered), reported by the next frame;
!< - calls between frames (`no frame open`), with and without a stat; the core's own error (End called too many times,
!<   not in 'abort'); more than 20 errors (`(and N more)`); the same error two frames running ('recover': notified
!<   once); an unknown mode refused (the mode kept); the mode set and read back in every mode;
!< - from a task: draw_refuse and scope_close refused, the task's failure.
!<
!< With FIGURE_TEST_TRACE set in the environment every log line is printed as it is made (the last one before a crash).
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, output_unit, real64
use figure, only : app_object, figure_last_error, FIG_OK, task_object
use figure_cimgui_enums, only : ImGuiCond_Always, ImGuiStyleVar_Alpha, ImGuiTreeNodeFlags_DefaultOpen, &
                                ImGuiWindowFlags_MenuBar
use figure_core_scope, only : core_stack_sizes, core_stack_sizes_store
use figure_core_state, only : cs_ctx
use figure_core_widgets, only : core_align_begin, core_align_end
use figure_hub_leaves, only : hub_error_set
use figure_hub_loop, only : loop_begin_frame, loop_end_frame
use figure_plot_frame, only : pf_begin_plot, pf_end_plot
use figure_plot_scope, only : plot_path_ready
use figure_scope_record, only : sc_checks, sc_close, sc_draw_refuse, sc_open, sc_report, sc_set_checks, sc_usage_error
use figure_style_engine, only : style_pop, style_push_color, style_push_var
use figure_test_expect, only : expect, expect_done
use figure_test_scope_paths_work, only : refuse_job, refuse_work
use figure_ui_context, only : ui_begin_disabled, ui_end_disabled, ui_pop_id, ui_push_id
use figure_ui_layout, only : ui_begin_group, ui_end_group, ui_pop_item_width, ui_push_item_width
use figure_ui_multiselect, only : ui_begin_multi_select
use figure_ui_popup, only : ui_begin_popup, ui_end_popup, ui_open_popup
use figure_ui_stack, only : ui_pop_font, ui_push_font, ui_push_style_var
use figure_ui_tabbar, only : ui_begin_tab_bar, ui_begin_tab_item, ui_end_tab_bar, ui_end_tab_item
use figure_ui_table, only : ui_begin_table, ui_end_table
use figure_ui_widgets_basic, only : ui_tree_node_ex, ui_tree_pop
use figure_ui_window, only : ui_begin, ui_begin_child, ui_begin_main_menu_bar, ui_begin_menu_bar, ui_begin_tooltip, &
                             ui_end, ui_end_child, ui_end_main_menu_bar, ui_end_menu_bar, ui_end_tooltip, &
                             ui_set_next_window_collapsed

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

type(app_object) :: app             !< Application.
type(line)       :: lg(MAX_LINES)   !< The run's log.
integer          :: nlog            !< Its lines.
integer          :: m               !< Mode.
logical          :: logging         !< The log lines checked (not in the warm-up run).
logical          :: test_passed(7)  !< Per-check outcome.
logical          :: trace           !< Every log line printed as it is made (FIGURE_TEST_TRACE set).
integer          :: tlen            !< Its length.

call get_environment_variable('FIGURE_TEST_TRACE', length=tlen)
trace = tlen > 0
test_passed = .false.
call app%init_headless(800_int32, 600_int32) ! the Fortran loop: it calls the record at each frame's end and begin
if (.not. app%next_frame()) error stop 'figure_test_scope_paths: no first frame'
call plot_path_ready() ! the Fortran plot frames' hooks, given to the record (sc_plot_hooks forwards them)
nlog = 0 ! a first run to warm the core up (its windows created, the collapsed one collapsed): not checked
logging = .false.
call run_mode(1_c_int)
logging = .true.
do m = 0, 2
   nlog = 0
   call run_mode(int(m, c_int))
   test_passed(m + 1) = nlog > 0 .and. nlog < MAX_LINES
   write(output_unit, '(A,I0,A)') 'mode '//trim(MODES(m))//': ', nlog, ' lines'
   if (m == 1) call print_log()
enddo
call task_refusals(test_passed(4))
call unknown_mode(test_passed(5))
call checks_query(test_passed(6))
call app%destroy()
call expect_done(test_passed(7))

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

   call attach()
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
   logical                    :: r    !< A begin's result.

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
   call ui_push_id(cs_ctx, 'raw')
   call fin(K_WINDOW, 'ig_end')
   call beg(K_WINDOW, 'E2')
   call beg(K_TREE, 'raw tree')
   call ui_push_style_var(cs_ctx, ImGuiStyleVar_Alpha, 0.5_c_float)
   call fin(K_TREE, 'ig_tree_pop')
   call fin(K_WINDOW, 'ig_end')
   call sizes('after E')
   ! ends after begins that returned false (no core call: the record only); no scope open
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
   ! the core's own error ('abort' excepted: Dear ImGui's assertions were on there)
   if (mode /= 0_c_int) then
      call ui_end(cs_ctx)
      call note('raw igEnd: "'//figure_last_error()//'"')
   endif
   ! a collapsed window: an always-paired begin that returned false, left open (reported by the next frame)
   call ui_set_next_window_collapsed(cs_ctx, .true., ImGuiCond_Always)
   r = ui_begin(cs_ctx, 'F', 0_int32)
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
   !< A window and an id pushed by the core's calls (no record), left open.
   logical :: r !< Begin's result.

   r = ui_begin(cs_ctx, 'raw window', 0_int32)
   call ui_push_id(cs_ctx, 'raw id')
   endsubroutine raw_window

   ! ---- the frames ---------------------------------------------------------------------------------------------------
   subroutine attach()
   !< A frame boundary, the record's report drained.
   integer(c_int)      :: s      !< Status.
   integer(c_int)      :: notify !< Notify.
   integer(c_int)      :: running !< The loop runs.

   s = loop_end_frame()
   s = loop_begin_frame(running)
   s = sc_report(notify)
   endsubroutine attach

   subroutine boundary(between)
   !< The frame ended and the next begun (the hub's: the record attached closes what is left open), `between`: calls
   !< made between the two; then the record's report, logged with the sizes of the core's stacks.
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
   s = sc_report(notify)
   call note('report: '//itoa(int(s))//' notify '//itoa(int(notify))//' "'//figure_last_error()//'"')
   call sizes('frame begun')
   endsubroutine boundary

   ! ---- a begin and an end as the wrappers make them --------------------------------------------------------------
   subroutine beg(kind, label, flags, who)
   !< A begin or a push of `kind` (the core's, FIGURE's style changes and aligned groups, the Fortran plot frame's),
   !< then its scope in the record.
   integer(c_int),   intent(in)           :: kind  !< Kind.
   character(len=*), intent(in)           :: label !< Label.
   integer(c_int),   intent(in), optional :: flags !< Window flags.
   character(len=*), intent(in), optional :: who   !< The opener, when not the usual one.
   character(len=:), allocatable          :: w     !< Opener.
   logical                                :: r     !< Result.
   integer(int32)                         :: ms    !< A multi-selection's handle.
   integer(c_int)                         :: s     !< Status.
   real(c_double)                         :: v(2)  !< A style variable.

   r = .true.
   select case (kind)
   case (K_WINDOW)
      w = 'ig_begin'
      if (present(flags)) then
         r = ui_begin(cs_ctx, label, int(flags, int32))
      else
         r = ui_begin(cs_ctx, label, 0_int32)
      endif
   case (K_CHILD)
      w = 'ig_begin_child'
      r = ui_begin_child(cs_ctx, label, 0.0_c_float, 0.0_c_float, 0_int32, 0_int32)
   case (K_TAB_BAR)
      w = 'ig_begin_tab_bar'
      r = ui_begin_tab_bar(cs_ctx, label, 0_int32)
   case (K_TAB)
      w = 'ig_begin_tab'
      r = ui_begin_tab_item(cs_ctx, label, flags=0_int32)
   case (K_TABLE)
      w = 'ig_begin_table'
      r = ui_begin_table(cs_ctx, label, 2_int32, 0_int32, 0.0_c_float, 0.0_c_float, 0.0_c_float)
   case (K_TREE)
      w = 'ig_tree_node'
      r = ui_tree_node_ex(cs_ctx, label, ImGuiTreeNodeFlags_DefaultOpen)
   case (K_MAIN_MENU_BAR)
      w = 'ig_begin_main_menu_bar'
      r = ui_begin_main_menu_bar(cs_ctx)
   case (K_MENU_BAR)
      w = 'ig_begin_menu_bar'
      r = ui_begin_menu_bar(cs_ctx)
   case (K_POPUP)
      w = 'ig_begin_popup'
      call ui_open_popup(cs_ctx, label, 0_int32)
      r = ui_begin_popup(cs_ctx, label, 0_int32)
   case (K_PLOT)
      w = 'ip_begin_plot'
      r = pf_begin_plot(label, 300.0_real64, 200.0_real64)
   case (K_ID)
      w = 'ig_push_id'
      call ui_push_id(cs_ctx, label)
   case (K_DISABLED)
      w = 'ig_begin_disabled'
      call ui_begin_disabled(cs_ctx, .true.)
   case (K_FONT)
      w = 'ig_push_font'
      call ui_push_font(cs_ctx, cs_ctx%font, 0.0_c_float)
   case (K_STYLE_COLOR)
      w = 'ig_push_style_color'
      s = style_push_color(0_c_int, label, [1.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float])
   case (K_STYLE_VAR)
      w = 'ig_push_style_var'
      v = [0.5_c_double, 0.0_c_double]
      s = style_push_var(0_c_int, label, v, 1_c_int)
   case (K_GROUP)
      w = 'ig_begin_group'
      call ui_begin_group(cs_ctx)
   case (K_ALIGN)
      w = 'ig_align_begin'
      s = core_align_begin(label, 1_c_int)
   case (K_ITEM_WIDTH)
      w = 'ig_push_item_width'
      call ui_push_item_width(cs_ctx, 100.0_c_float)
   case (K_TOOLTIP)
      w = 'ig_begin_tooltip'
      r = ui_begin_tooltip(cs_ctx)
   case (K_MULTI_SELECT)
      w = 'ig_begin_multi_select'
      ms = ui_begin_multi_select(cs_ctx, 0_int32, -1_int32, -1_int32)
   case default
      error stop 'figure_test_scope_paths: no begin for this kind'
   endselect
   if (present(who)) w = who
   call r_open(kind, w, label, merge(1_c_int, 0_c_int, r), 0_c_int)
   endsubroutine beg

   subroutine fin(kind, who, n, has_stat)
   !< An end or a pop of `kind`: the record first, then (answer 0) the core's end, FIGURE's style pop or aligned
   !< group's end, or the Fortran plot frame's.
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
      call ui_end(cs_ctx)
   case (K_CHILD)
      call ui_end_child(cs_ctx)
   case (K_TAB_BAR)
      call ui_end_tab_bar(cs_ctx)
   case (K_TAB)
      call ui_end_tab_item(cs_ctx)
   case (K_TABLE)
      call ui_end_table(cs_ctx)
   case (K_TREE)
      call ui_tree_pop(cs_ctx)
   case (K_MAIN_MENU_BAR)
      call ui_end_main_menu_bar(cs_ctx)
   case (K_MENU_BAR)
      call ui_end_menu_bar(cs_ctx)
   case (K_POPUP)
      call ui_end_popup(cs_ctx)
   case (K_PLOT)
      call pf_end_plot()
   case (K_ID)
      call ui_pop_id(cs_ctx)
   case (K_DISABLED)
      call ui_end_disabled(cs_ctx)
   case (K_FONT)
      call ui_pop_font(cs_ctx)
   case (K_STYLE_COLOR)
      s = style_pop(0_c_int, k)
   case (K_STYLE_VAR)
      s = style_pop(1_c_int, k)
   case (K_GROUP)
      call ui_end_group(cs_ctx)
   case (K_ALIGN)
      call core_align_end()
   case (K_ITEM_WIDTH)
      call ui_pop_item_width(cs_ctx)
   case (K_TOOLTIP)
      call ui_end_tooltip(cs_ctx)
   endselect
   endsubroutine fin

   subroutine r_close_note(kind, who)
   !< An end the record refuses (nothing of the kind open), logged.
   integer(c_int),   intent(in) :: kind !< Kind.
   character(len=*), intent(in) :: who  !< The procedure.
   integer(c_int)               :: a    !< Answer.

   a = r_close(kind, who, 1_c_int, 1_c_int)
   endsubroutine r_close_note

   ! ---- the record --------------------------------------------------------------------------------------
   subroutine r_open(kind, who, label, returned, aux)
   !< A scope opened in the record.
   integer(c_int),   intent(in) :: kind     !< Kind.
   character(len=*), intent(in) :: who      !< The procedure.
   character(len=*), intent(in) :: label    !< Label.
   integer(c_int),   intent(in) :: returned !< What the begin returned.
   integer(c_int),   intent(in) :: aux      !< Id.

   call sc_open(kind, who, label, returned, aux)
   call note('open '//who//"('"//label//"') returned "//itoa(int(returned)))
   endsubroutine r_open

   function r_close(kind, who, n, has_stat) result(action)
   !< An end checked by the record, logged with its last error.
   integer(c_int),   intent(in) :: kind     !< Kind.
   character(len=*), intent(in) :: who      !< The procedure.
   integer(c_int),   intent(in) :: n        !< Pops.
   integer(c_int),   intent(in) :: has_stat !< 1: with a stat.
   integer(c_int)               :: action   !< Answer.

   call clear_error()
   action = sc_close(kind, who, n, has_stat)
   call note('close '//who//' n '//itoa(int(n))//' stat '//itoa(int(has_stat))//': '//itoa(int(action))//' "'// &
             figure_last_error()//'"')
   endfunction r_close

   function r_usage(msg, has_stat) result(action)
   !< A wrapper's usage error, logged.
   character(len=*), intent(in) :: msg      !< Message.
   integer(c_int),   intent(in) :: has_stat !< 1: with a stat.
   integer(c_int)               :: action   !< Answer.

   call clear_error()
   action = sc_usage_error(msg, has_stat)
   call note('usage error stat '//itoa(int(has_stat))//': '//itoa(int(action))//' "'//figure_last_error()//'"')
   endfunction r_usage

   function r_draw(who, has_stat) result(action)
   !< A drawing entry point's check, logged.
   character(len=*), intent(in) :: who      !< The entry point.
   integer(c_int),   intent(in) :: has_stat !< 1: with a stat.
   integer(c_int)               :: action   !< Answer.

   call clear_error()
   action = sc_draw_refuse(who, has_stat)
   call note('draw '//who//' stat '//itoa(int(has_stat))//': '//itoa(int(action))//' "'//figure_last_error()//'"')
   endfunction r_draw

   function r_set(mode) result(status)
   !< The mode set in the record, logged.
   integer(c_int), intent(in) :: mode   !< Mode.
   integer(c_int)             :: status !< Status.

   call clear_error()
   status = sc_set_checks(mode)
   call note('set checks '//itoa(int(mode))//': '//itoa(int(status))//' "'//figure_last_error()//'"')
   endfunction r_set

   ! ---- the other checks ---------------------------------------------------------------------------------------------
   subroutine task_refusals(ok)
   !< draw_refuse and scope_close called from a task: refused (1), the task's failure checked.
   logical, intent(out)          :: ok      !< Outcome.
   type(task_object)             :: t       !< Task.
   type(refuse_job)              :: job     !< Its data.
   class(*), allocatable         :: data    !< Its result.
   integer(int32)                :: st      !< The result's status.
   integer(c_int)                :: got(3)  !< The answers.
   character(len=:), allocatable :: msg     !< The failure's message.
   integer                       :: i       !< Wait.

   got = -9_c_int
   call attach()
   call t%start(refuse_work, job, stat=st)
   do i = 1, 100000
      if (t%done()) exit
      call pause_ms()
   enddo
   call t%result(data, stat=st)
   msg = figure_last_error()
   select type (data)
   type is (refuse_job)
      got = [data%draw, data%draw_stat, data%close]
   endselect
   ok = all(got == 1_c_int) .and. st /= FIG_OK
   call expect('task: answers', int(got, int32))
   call expect('task: status', st)
   call expect('task: message', msg)
   write(output_unit, '(A,3(1X,I0),1X,I0)') 'task: answers; status', got, st
   write(output_unit, '(A)') 'task: "'//msg//'"'
   endsubroutine task_refusals

   subroutine unknown_mode(ok)
   !< A mode out of range: FIG_ERR_ARGUMENT and its message, the mode kept.
   logical, intent(out)          :: ok     !< Outcome.
   integer(c_int)                :: s(2)   !< Statuses.
   integer(c_int)                :: before !< The mode before.
   character(len=:), allocatable :: msg(:) !< Messages.

   allocate(character(len=128) :: msg(2))
   before = sc_checks()
   s(1) = sc_set_checks(3_c_int)
   msg(1) = figure_last_error()
   s(2) = sc_set_checks(-1_c_int)
   msg(2) = figure_last_error()
   ok = all(s /= FIG_OK) .and. sc_checks() == before
   call expect('unknown mode: statuses', int(s, int32))
   call expect('unknown mode: message 3', trim(msg(1)))
   call expect('unknown mode: message -1', trim(msg(2)))
   write(output_unit, '(A,2(1X,I0),A)') 'unknown mode: statuses', s, ' "'//trim(msg(1))//'"'
   endsubroutine unknown_mode

   subroutine checks_query(ok)
   !< The mode set and read back, in every mode.
   logical, intent(out) :: ok   !< Outcome.
   integer(c_int)       :: k    !< Mode.
   integer(c_int)       :: s    !< Status.

   ok = .true.
   do k = 0_c_int, 2_c_int
      s = sc_set_checks(k)
      ok = ok .and. s == FIG_OK .and. sc_checks() == k
   enddo
   s = sc_set_checks(1_c_int)
   endsubroutine checks_query

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   subroutine sizes(tag)
   !< The sizes of the core's stacks (Dear ImGui's ImGuiErrorRecoveryState), logged.
   character(len=*), intent(in) :: tag !< Where.
   type(core_stack_sizes)       :: z   !< Sizes.

   call core_stack_sizes_store(z)
   call note('sizes '//tag//': '//itoa(int(z%window))//' '//itoa(int(z%id))//' '//itoa(int(z%tree))//' '// &
             itoa(int(z%color))//' '//itoa(int(z%style_var))//' '//itoa(int(z%font))//' '//                  &
             itoa(int(z%focus_scope))//' '//itoa(int(z%group))//' '//itoa(int(z%item_flags))//' '//           &
             itoa(int(z%begin_popup))//' '//itoa(int(z%disabled)))
   endsubroutine sizes

   subroutine note(text)
   !< A line of the log, checked against the recording (label: the mode).
   character(len=*), intent(in) :: text !< Text.

   if (trace) write(output_unit, '(A)') text
   if (trace) flush(output_unit)
   if (logging) call expect(trim(MODES(m))//': log', text)
   if (nlog >= MAX_LINES) return
   nlog = nlog + 1
   lg(nlog)%s = text
   endsubroutine note

   subroutine print_log()
   !< The log printed.
   integer             :: i     !< Line.

   do i = 1, nlog
      write(output_unit, '(A)') '  | '//lg(i)%s
   enddo
   endsubroutine print_log

   subroutine clear_error()
   !< The last error emptied.
   call hub_error_set('')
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
