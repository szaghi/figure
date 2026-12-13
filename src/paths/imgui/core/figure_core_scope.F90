!< figure_core_scope, the core's part of the scope record: Dear ImGui's stacks, its error recovery and the ends.
module figure_core_scope
!< figure_core_scope, the core's part of the scope record: Dear ImGui's stacks, its error recovery and the ends.
!<
!< szaghi/figure#15 G3, implementation A (over Dear ImGui, through cimgui and the generated glue): what the Fortran
!< path's scope record (src/paths/fortran/scope/) asks of the core, as native/figure_scope.cpp asks it of Dear ImGui.
!< Whether a frame is open (g.WithinFrameScope); the sizes of Dear ImGui's stacks (ImGuiErrorRecoveryState) stored and
!< recovered to (ErrorRecoveryTryToRecoverState, ...WindowState); the current table and tab bar (their identities);
!< the error recovery set up at a frame's begin (io.ConfigErrorRecovery, its assertions, g.ErrorCallback) and its
!< assertions switched; and the ends of the scopes Dear ImGui owns (`core_scope_end`). Kept beside figure_core (one
!< module per subject, as figure_core_layout): implementation B of the core provides the same names when the Fortran
!< path moves to it.
use, intrinsic :: iso_c_binding, only : c_funptr, c_int, c_intptr_t, c_loc, c_ptr, c_short
use figure_cimgui, only : igEnd, igEndChild, igEndDisabled, igEndGroup, igEndMainMenuBar, igEndMenu, igEndMenuBar, &
                          igEndMultiSelect, igEndPopup, igEndTabBar, igEndTabItem, igEndTable, igEndTooltip, &
                          igPopFont, igPopID, igPopItemWidth, igTreePop
use figure_cimgui_core, only : figure_scope_asserts, figure_scope_errors, figure_scope_in_frame, igDockBuilderFinish, &
                               igErrorRecoveryStoreState, igErrorRecoveryTryToRecoverState, &
                               igErrorRecoveryTryToRecoverWindowState, igGetCurrentTabBar, igGetCurrentTable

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
integer(c_int), parameter :: CORE_END_MULTI_SELECT    = 18_c_int !< EndMultiSelect (its requests not read), and the
                                                                   !< multi-selection's open count reset.

interface
   subroutine fig_multi_select_reset() bind(C, name='fig_multi_select_reset')
   !< The multi-selection's requests dropped (native/figure_select.cpp: its open count reset).
   implicit none
   endsubroutine fig_multi_select_reset
endinterface

contains
   recursive function core_scope_in_frame() result(yes)
   !< A frame is open: a context, and its frame begun and not ended (g.WithinFrameScope).
   logical :: yes !< In a frame.

   yes = figure_scope_in_frame() /= 0_c_int
   endfunction core_scope_in_frame

   recursive subroutine core_scope_errors(enable_assert, callback)
   !< Dear ImGui's error recovery set up for a frame: on, its assertions as `enable_assert`, no tooltip, no debug log;
   !< its error callback `callback` (`void (ImGuiContext*, void*, const char*)`, bind(C)).
   logical,        intent(in) :: enable_assert !< Dear ImGui's assertions stay.
   type(c_funptr), intent(in) :: callback      !< The error callback.

   call figure_scope_errors(merge(1_c_int, 0_c_int, enable_assert), callback)
   endsubroutine core_scope_errors

   recursive function core_scope_asserts(enable) result(was)
   !< Dear ImGui's error recovery's assertions switched on or off; their previous state.
   logical, intent(in) :: enable !< On.
   logical             :: was    !< They were on.

   was = figure_scope_asserts(merge(1_c_int, 0_c_int, enable)) /= 0_c_int
   endfunction core_scope_asserts

   recursive subroutine core_stack_sizes_store(sizes)
   !< The sizes of Dear ImGui's stacks now (ErrorRecoveryStoreState).
   type(core_stack_sizes), intent(out), target :: sizes !< Sizes.

   call igErrorRecoveryStoreState(c_loc(sizes))
   endsubroutine core_stack_sizes_store

   recursive subroutine core_stack_sizes_recover(sizes, window_only)
   !< Dear ImGui's error recovery back to `sizes`: its windows, then the current window's stacks
   !< (ErrorRecoveryTryToRecoverState), or the current window's stacks only (...WindowState).
   type(core_stack_sizes), intent(in), target :: sizes       !< Sizes.
   logical,                intent(in)         :: window_only !< The current window's stacks only.

   if (window_only) then
      call igErrorRecoveryTryToRecoverWindowState(c_loc(sizes))
   else
      call igErrorRecoveryTryToRecoverState(c_loc(sizes))
   endif
   endsubroutine core_stack_sizes_recover

   recursive function core_current_table() result(id)
   !< The current table's identity (its address; 0 none).
   integer(c_intptr_t) :: id !< Identity.
   type(c_ptr)         :: p  !< ImGuiTable*.

   p = igGetCurrentTable()
   id = transfer(p, 0_c_intptr_t)
   endfunction core_current_table

   recursive function core_current_tab_bar() result(id)
   !< The current tab bar's identity (its address; 0 none).
   integer(c_intptr_t) :: id !< Identity.
   type(c_ptr)         :: p  !< ImGuiTabBar*.

   p = igGetCurrentTabBar()
   id = transfer(p, 0_c_intptr_t)
   endfunction core_current_tab_bar

   recursive subroutine core_scope_end(what, id)
   !< One of Dear ImGui's ends (CORE_END_*, CORE_TREE_POP, CORE_POP_*, CORE_DOCK_BUILDER_FINISH); another `what` is
   !< ignored.
   integer(c_int), intent(in) :: what !< The end.
   integer(c_int), intent(in) :: id   !< The dock node of CORE_DOCK_BUILDER_FINISH (ImGuiID's bits).
   type(c_ptr)                :: io   !< EndMultiSelect's requests (not read).

   select case (what)
   case (CORE_END_WINDOW)
      call igEnd()
   case (CORE_END_CHILD)
      call igEndChild()
   case (CORE_END_TAB_BAR)
      call igEndTabBar()
   case (CORE_END_TAB)
      call igEndTabItem()
   case (CORE_END_TABLE)
      call igEndTable()
   case (CORE_TREE_POP)
      call igTreePop()
   case (CORE_END_MAIN_MENU_BAR)
      call igEndMainMenuBar()
   case (CORE_END_MENU_BAR)
      call igEndMenuBar()
   case (CORE_END_MENU)
      call igEndMenu()
   case (CORE_END_POPUP)
      call igEndPopup()
   case (CORE_DOCK_BUILDER_FINISH)
      call igDockBuilderFinish(id)
   case (CORE_POP_ID)
      call igPopID()
   case (CORE_END_DISABLED)
      call igEndDisabled()
   case (CORE_POP_FONT)
      call igPopFont()
   case (CORE_END_GROUP)
      call igEndGroup()
   case (CORE_POP_ITEM_WIDTH)
      call igPopItemWidth()
   case (CORE_END_TOOLTIP)
      call igEndTooltip()
   case (CORE_END_MULTI_SELECT)
      io = igEndMultiSelect()
      call fig_multi_select_reset() ! its open count: the next item is outside any selection
   endselect
   endsubroutine core_scope_end
endmodule figure_core_scope
