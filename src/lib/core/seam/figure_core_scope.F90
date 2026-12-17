!< figure_core_scope, implementation B of the seam: the scope record's stacks, error recovery, error texts and the ends.
module figure_core_scope
!< figure_core_scope, implementation B of the seam: the scope record's stacks, error recovery, error texts and the ends.
!<
!< szaghi/figure#15 G3 H9: the same module name and public interface as implementation A
!< (v0.9.0's src/paths/imgui/core/figure_core_scope.F90), its public types and constants, over implementation B's core on the
!< seam's context (figure_core_state's `cs_ctx`):
!<
!< - a frame open: the context's frame scope (`within_frame_scope`, g.WithinFrameScope);
!< - the error recovery set up for a frame (`core_scope_errors`) and its assertion switch (`core_scope_asserts`): B's
!<   context's `config_error_recovery`, `config_error_recovery_enable_assert` and `error_callback`, which
!<   figure_ui_stack's `ui_error_log` hands each error to with Dear ImGui's message text (B never asserts: Dear ImGui's
!<   `IM_ASSERT` of the native layer's release build);
!< - the stacks' sizes (Dear ImGui's `ImGuiErrorRecoveryState`) read from B's context, and the recovery to them
!<   (`core_stack_sizes_recover`): Dear ImGui's `ErrorRecoveryTryToRecoverState` and
!<   `ErrorRecoveryTryToRecoverWindowState` written here over B's ends, in Dear ImGui's order and with its messages
!<   (the windows, the tables, tab bars, multi-selections and menu bar of the current window, the tree nodes, groups,
!<   IDs, disabled blocks, colours, item flags, variables, fonts, focus scopes);
!< - the current table and tab bar (their handles in B's context: identities, 0 none) and Dear ImGui's ends.
use, intrinsic :: iso_c_binding, only : c_funptr, c_int, c_intptr_t, c_short
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiWindowFlags_ChildWindow
use figure_core_state, only : cs_ctx
use figure_ui_context, only : ui_current_table, ui_end_disabled, ui_pop_focus_scope, ui_pop_id, ui_pop_item_flag
use figure_ui_dock, only : ui_dock_builder_finish
use figure_ui_layout, only : ui_end_group, ui_pop_item_width
use figure_ui_menu, only : ui_end_menu
use figure_ui_multiselect, only : ui_end_multi_select
use figure_ui_popup, only : ui_end_popup
use figure_ui_stack, only : ui_error_log, ui_pop_font, ui_pop_style_color, ui_pop_style_var
use figure_ui_tabbar, only : ui_current_tab_bar, ui_end_tab_bar, ui_end_tab_item
use figure_ui_table, only : ui_end_table
use figure_ui_widgets_basic, only : ui_tree_pop
use figure_ui_window, only : ui_end, ui_end_child, ui_end_main_menu_bar, ui_end_menu_bar, ui_end_tooltip

implicit none
private
public :: core_stack_sizes
public :: core_scope_in_frame, core_scope_errors, core_scope_asserts, core_stack_sizes_store, core_stack_sizes_recover
public :: core_current_table, core_current_tab_bar, core_scope_end
public :: CORE_END_WINDOW, CORE_END_CHILD, CORE_END_TAB_BAR, CORE_END_TAB, CORE_END_TABLE, CORE_TREE_POP
public :: CORE_END_MAIN_MENU_BAR, CORE_END_MENU_BAR, CORE_END_MENU, CORE_END_POPUP, CORE_DOCK_BUILDER_FINISH
public :: CORE_POP_ID, CORE_END_DISABLED, CORE_POP_FONT, CORE_END_GROUP, CORE_POP_ITEM_WIDTH, CORE_END_TOOLTIP
public :: CORE_END_MULTI_SELECT

type, bind(C) :: core_stack_sizes
   !< The sizes of Dear ImGui's stacks (imgui_internal.h's ImGuiErrorRecoveryState, 1.93: its members in order).
   integer(c_short) :: window      = 0_c_short !< SizeOfWindowStack.
   integer(c_short) :: id          = 0_c_short !< SizeOfIDStack.
   integer(c_short) :: tree        = 0_c_short !< SizeOfTreeStack.
   integer(c_short) :: color       = 0_c_short !< SizeOfColorStack.
   integer(c_short) :: style_var   = 0_c_short !< SizeOfStyleVarStack.
   integer(c_short) :: font        = 0_c_short !< SizeOfFontStack.
   integer(c_short) :: focus_scope = 0_c_short !< SizeOfFocusScopeStack.
   integer(c_short) :: group       = 0_c_short !< SizeOfGroupStack.
   integer(c_short) :: item_flags  = 0_c_short !< SizeOfItemFlagsStack.
   integer(c_short) :: begin_popup = 0_c_short !< SizeOfBeginPopupStack.
   integer(c_short) :: disabled    = 0_c_short !< SizeOfDisabledStack.
endtype core_stack_sizes

! The ends `core_scope_end` makes (Dear ImGui's calls).
integer(c_int), parameter :: CORE_END_WINDOW          = 1_c_int  !< End.
integer(c_int), parameter :: CORE_END_CHILD           = 2_c_int  !< EndChild.
integer(c_int), parameter :: CORE_END_TAB_BAR         = 3_c_int  !< EndTabBar.
integer(c_int), parameter :: CORE_END_TAB             = 4_c_int  !< EndTabItem.
integer(c_int), parameter :: CORE_END_TABLE           = 5_c_int  !< EndTable.
integer(c_int), parameter :: CORE_TREE_POP            = 6_c_int  !< TreePop.
integer(c_int), parameter :: CORE_END_MAIN_MENU_BAR   = 7_c_int  !< EndMainMenuBar.
integer(c_int), parameter :: CORE_END_MENU_BAR        = 8_c_int  !< EndMenuBar.
integer(c_int), parameter :: CORE_END_MENU            = 9_c_int  !< EndMenu.
integer(c_int), parameter :: CORE_END_POPUP           = 10_c_int !< EndPopup.
integer(c_int), parameter :: CORE_DOCK_BUILDER_FINISH = 11_c_int !< DockBuilderFinish(id).
integer(c_int), parameter :: CORE_POP_ID              = 12_c_int !< PopID.
integer(c_int), parameter :: CORE_END_DISABLED        = 13_c_int !< EndDisabled.
integer(c_int), parameter :: CORE_POP_FONT            = 14_c_int !< PopFont.
integer(c_int), parameter :: CORE_END_GROUP           = 15_c_int !< EndGroup.
integer(c_int), parameter :: CORE_POP_ITEM_WIDTH      = 16_c_int !< PopItemWidth.
integer(c_int), parameter :: CORE_END_TOOLTIP         = 17_c_int !< EndTooltip.
integer(c_int), parameter :: CORE_END_MULTI_SELECT    = 18_c_int !< EndMultiSelect (its requests not read).

contains
   recursive function core_scope_in_frame() result(yes)
   !< A frame is open: a context, and its frame begun and not ended (g.WithinFrameScope).
   logical :: yes !< In a frame.

   yes = .false.
   if (allocated(cs_ctx)) yes = cs_ctx%within_frame_scope
   endfunction core_scope_in_frame

   recursive subroutine core_scope_errors(enable_assert, callback)
   !< Dear ImGui's error recovery set up for a frame: on, its assertions as `enable_assert`, no tooltip, no debug log;
   !< its error callback `callback` (`void (ImGuiContext*, void*, const char*)`, bind(C)). B: the context's
   !< `config_error_recovery`, `config_error_recovery_enable_assert`, `error_callback` (B has no tooltip nor log).
   logical,        intent(in) :: enable_assert !< Dear ImGui's assertions stay.
   type(c_funptr), intent(in) :: callback      !< The error callback.

   if (.not. allocated(cs_ctx)) return
   cs_ctx%config_error_recovery = .true.
   cs_ctx%config_error_recovery_enable_assert = enable_assert
   cs_ctx%error_callback = callback
   endsubroutine core_scope_errors

   recursive function core_scope_asserts(enable) result(was)
   !< Dear ImGui's error recovery's assertions switched on or off; their previous state.
   logical, intent(in) :: enable !< On.
   logical             :: was    !< They were on.

   was = .false.
   if (.not. allocated(cs_ctx)) return
   was = cs_ctx%config_error_recovery_enable_assert
   cs_ctx%config_error_recovery_enable_assert = enable
   endfunction core_scope_asserts

   recursive subroutine core_stack_sizes_store(sizes)
   !< The sizes of Dear ImGui's stacks now (ErrorRecoveryStoreState). B: the ID stack and the tree depth are the
   !< current window's; the focus scopes are those pushed beyond the windows' own (B's count, compared only with
   !< itself).
   type(core_stack_sizes), intent(out), target :: sizes !< Sizes.
   integer(int32)                              :: w     !< Current window.

   sizes = core_stack_sizes()
   if (.not. allocated(cs_ctx)) return
   w = cs_ctx%current_window
   sizes%window = int(cs_ctx%n_stack, c_short)
   if (w > 0_int32) then
      sizes%id = int(cs_ctx%windows(w)%ids%n, c_short)
      sizes%tree = int(cs_ctx%windows(w)%tree_depth, c_short)
   endif
   sizes%color = int(cs_ctx%n_color_stack, c_short)
   sizes%style_var = int(cs_ctx%n_var_stack, c_short)
   sizes%font = int(cs_ctx%n_font_stack, c_short)
   sizes%focus_scope = int(cs_ctx%n_focus_scopes, c_short)
   sizes%group = int(cs_ctx%n_groups, c_short)
   sizes%item_flags = int(cs_ctx%n_item_flags, c_short)
   sizes%begin_popup = int(cs_ctx%n_begin_popups, c_short)
   sizes%disabled = int(cs_ctx%disabled_stack_size, c_short)
   endsubroutine core_stack_sizes_store

   recursive subroutine core_stack_sizes_recover(sizes, window_only)
   !< Dear ImGui's error recovery back to `sizes`: its windows, then the current window's stacks
   !< (ErrorRecoveryTryToRecoverState), or the current window's stacks only (...WindowState).
   type(core_stack_sizes), intent(in), target :: sizes       !< Sizes.
   logical,                intent(in)         :: window_only !< The current window's stacks only.
   integer(int32)                             :: w           !< Current window.
   integer(int32)                             :: t           !< Current table.

   if (.not. allocated(cs_ctx)) return
   if (.not. window_only) then
      do while (cs_ctx%n_stack > int(sizes%window, int32) .and. cs_ctx%n_stack > 0_int32)
         w = cs_ctx%current_window
         if (iand(cs_ctx%windows(w)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32) then
            t = ui_current_table(cs_ctx)
            if (t /= 0_int32) then
               if (cs_ctx%tables(t)%inner_window == w) then
                  call ui_error_log(cs_ctx, 'Missing EndTable()')
                  call ui_end_table(cs_ctx)
                  cycle
               endif
            endif
            call ui_error_log(cs_ctx, 'Missing EndChild()')
            call ui_end_child(cs_ctx)
         else
            call ui_error_log(cs_ctx, 'Missing End()')
            call ui_end(cs_ctx)
         endif
      enddo
      if (cs_ctx%n_stack /= int(sizes%window, int32)) return
   endif
   call recover_window_state(sizes)
   endsubroutine core_stack_sizes_recover

   recursive function core_current_table() result(id)
   !< The current table's identity (its address; 0 none). B: its handle in the context.
   integer(c_intptr_t) :: id !< Identity.

   id = 0_c_intptr_t
   if (allocated(cs_ctx)) id = int(ui_current_table(cs_ctx), c_intptr_t)
   endfunction core_current_table

   recursive function core_current_tab_bar() result(id)
   !< The current tab bar's identity (its address; 0 none). B: its handle in the context.
   integer(c_intptr_t) :: id !< Identity.

   id = 0_c_intptr_t
   if (allocated(cs_ctx)) id = int(ui_current_tab_bar(cs_ctx), c_intptr_t)
   endfunction core_current_tab_bar

   recursive subroutine core_scope_end(what, id)
   !< One of Dear ImGui's ends (CORE_END_*, CORE_TREE_POP, CORE_POP_*, CORE_DOCK_BUILDER_FINISH); another `what` is
   !< ignored.
   integer(c_int), intent(in) :: what !< The end.
   integer(c_int), intent(in) :: id   !< The dock node of CORE_DOCK_BUILDER_FINISH (ImGuiID's bits).
   integer(int32)             :: m    !< EndMultiSelect's scope (not read).

   select case (what)
   case (CORE_END_WINDOW)
      call ui_end(cs_ctx)
   case (CORE_END_CHILD)
      call ui_end_child(cs_ctx)
   case (CORE_END_TAB_BAR)
      call ui_end_tab_bar(cs_ctx)
   case (CORE_END_TAB)
      call ui_end_tab_item(cs_ctx)
   case (CORE_END_TABLE)
      call ui_end_table(cs_ctx)
   case (CORE_TREE_POP)
      call ui_tree_pop(cs_ctx)
   case (CORE_END_MAIN_MENU_BAR)
      call ui_end_main_menu_bar(cs_ctx)
   case (CORE_END_MENU_BAR)
      call ui_end_menu_bar(cs_ctx)
   case (CORE_END_MENU)
      call ui_end_menu(cs_ctx)
   case (CORE_END_POPUP)
      call ui_end_popup(cs_ctx)
   case (CORE_DOCK_BUILDER_FINISH)
      call ui_dock_builder_finish(cs_ctx, int(id, int32))
   case (CORE_POP_ID)
      call ui_pop_id(cs_ctx)
   case (CORE_END_DISABLED)
      call ui_end_disabled(cs_ctx)
   case (CORE_POP_FONT)
      call ui_pop_font(cs_ctx)
   case (CORE_END_GROUP)
      call ui_end_group(cs_ctx)
   case (CORE_POP_ITEM_WIDTH)
      call ui_pop_item_width(cs_ctx)
   case (CORE_END_TOOLTIP)
      call ui_end_tooltip(cs_ctx)
   case (CORE_END_MULTI_SELECT)
      m = ui_end_multi_select(cs_ctx)
   endselect
   endsubroutine core_scope_end

   ! ---- private ------------------------------------------------------------------------------------------------------
   recursive subroutine recover_window_state(sizes)
   !< `ErrorRecoveryTryToRecoverWindowState(state_in)` over B, in Dear ImGui's order and with its messages: the current
   !< window's tables, tab bars, multi-selections and menu bar ended; the tree nodes popped, the groups ended, the IDs
   !< popped, the disabled blocks ended, the colours, item flags, variables and fonts popped, the focus scopes popped,
   !< down to `sizes`. A step that cannot shrink its stack stops the loop (B's ends refuse what is not theirs).
   type(core_stack_sizes), intent(in) :: sizes !< Sizes to come back to.
   integer(int32)                     :: w     !< Current window.
   integer(int32)                     :: t     !< Table, tab bar, multi-selection.
   integer(int32)                     :: n     !< A stack's size before a repair.

   w = cs_ctx%current_window
   if (w <= 0_int32) return
   do
      t = ui_current_table(cs_ctx)
      if (t == 0_int32) exit
      if (cs_ctx%tables(t)%inner_window /= cs_ctx%current_window) exit
      call ui_error_log(cs_ctx, 'Missing EndTable()')
      call ui_end_table(cs_ctx)
      if (ui_current_table(cs_ctx) == t) exit
   enddo
   w = cs_ctx%current_window
   do
      t = ui_current_tab_bar(cs_ctx)
      if (t == 0_int32) exit
      if (cs_ctx%tab_bars(t)%window /= w) exit
      call ui_error_log(cs_ctx, 'Missing EndTabBar()')
      call ui_end_tab_bar(cs_ctx)
      if (ui_current_tab_bar(cs_ctx) == t) exit
   enddo
   do while (cs_ctx%ms_stacked > 0_int32)
      if (cs_ctx%ms_temp(cs_ctx%ms_stacked)%window /= w) exit
      call ui_error_log(cs_ctx, 'Missing EndMultiSelect()')
      n = cs_ctx%ms_stacked
      t = ui_end_multi_select(cs_ctx)
      if (cs_ctx%ms_stacked >= n) exit
   enddo
   if (cs_ctx%windows(w)%menu_bar_appending) then
      call ui_error_log(cs_ctx, 'Missing EndMenuBar()')
      call ui_end_menu_bar(cs_ctx)
   endif
   do while (cs_ctx%windows(w)%tree_depth > int(sizes%tree, int32))
      call ui_error_log(cs_ctx, 'Missing TreePop()')
      n = cs_ctx%windows(w)%tree_depth
      call ui_tree_pop(cs_ctx)
      if (cs_ctx%windows(w)%tree_depth >= n) exit
   enddo
   do while (cs_ctx%n_groups > int(sizes%group, int32))
      call ui_error_log(cs_ctx, 'Missing EndGroup()')
      n = cs_ctx%n_groups
      call ui_end_group(cs_ctx)
      if (cs_ctx%n_groups >= n) exit
   enddo
   do while (cs_ctx%windows(w)%ids%n > int(sizes%id, int32))
      call ui_error_log(cs_ctx, 'Missing PopID()')
      n = cs_ctx%windows(w)%ids%n
      call ui_pop_id(cs_ctx)
      if (cs_ctx%windows(w)%ids%n >= n) exit
   enddo
   do while (cs_ctx%disabled_stack_size > int(sizes%disabled, int32))
      call ui_error_log(cs_ctx, 'Missing EndDisabled()')
      n = cs_ctx%disabled_stack_size
      call ui_end_disabled(cs_ctx)
      if (cs_ctx%disabled_stack_size >= n) exit
   enddo
   do while (cs_ctx%n_color_stack > int(sizes%color, int32))
      call ui_error_log(cs_ctx, 'Missing PopStyleColor()')
      call ui_pop_style_color(cs_ctx)
   enddo
   do while (cs_ctx%n_item_flags > max(int(sizes%item_flags, int32), 1_int32))
      call ui_error_log(cs_ctx, 'Missing PopItemFlag()')
      n = cs_ctx%n_item_flags
      call ui_pop_item_flag(cs_ctx)
      if (cs_ctx%n_item_flags >= n) exit
   enddo
   do while (cs_ctx%n_var_stack > int(sizes%style_var, int32))
      call ui_error_log(cs_ctx, 'Missing PopStyleVar()')
      call ui_pop_style_var(cs_ctx)
   enddo
   do while (cs_ctx%n_font_stack > int(sizes%font, int32))
      call ui_error_log(cs_ctx, 'Missing PopFont()')
      call ui_pop_font(cs_ctx)
   enddo
   do while (cs_ctx%n_focus_scopes > int(sizes%focus_scope, int32))
      call ui_error_log(cs_ctx, 'Missing PopFocusScope()')
      n = cs_ctx%n_focus_scopes
      call ui_pop_focus_scope(cs_ctx)
      if (cs_ctx%n_focus_scopes >= n) exit
   enddo
   endsubroutine recover_window_state
endmodule figure_core_scope
