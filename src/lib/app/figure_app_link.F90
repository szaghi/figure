!< figure_app_link, what the core and the application layer share on the Fortran path: the pending layout, the dock rebuild.
module figure_app_link
!< figure_app_link, what the core and the application layer share on the Fortran path: the pending layout, the dock rebuild.
!<
!< szaghi/figure#15 G3 H9 (S3, R3-5). A leaf (it uses no other module of FIGURE), so that both sides reach it without a
!< round trip through the hub's C++ (native/figure_native.cpp's `fig_layout_text`, native/figure_app.cpp's
!< `fig_app_layout_rebuild`):
!<
!< - the pending layout: Dear ImGui's settings text of a layout, set by figure_app_layer (a switch to a layout, the
!<   arrangement read with the preferences) and taken once before the next frame (`app_link_layout_set`,
!<   `app_link_layout_take`), as the C++'s `layout_pending` and `layout_due`; implementation B's `core_load_layout`
!<   and `core_apply_layout` may share it (one slot: the last text set is the one applied);
!< - the dock rebuild: a dock space laid out by `ig_dock_layout_begin` asks the application layer whether to lay it out
!<   again (`app_link_layout_rebuild`, answered by the procedure figure_app_layer's `ap_attach` registers with
!<   `app_link_set_rebuild`; with none registered, never). Implementation A of the core asks through the hub's C++
!<   (`fig_set_app_hooks`); implementation B's `core_dock_layout_begin` asks here.
use, intrinsic :: iso_fortran_env, only : int32

implicit none
private
public :: app_layout_rebuild_fn
public :: app_link_layout_set, app_link_layout_take, app_link_set_rebuild, app_link_layout_rebuild

abstract interface
   recursive function app_layout_rebuild_fn(id) result(again)
   !< A dock space laid out: remembered by the application layer; true when it is to be laid out again.
   import :: int32
   implicit none
   integer(int32), intent(in) :: id    !< Its dock id (ImGuiID's bits).
   logical                    :: again !< Lay it out again.
   endfunction app_layout_rebuild_fn
endinterface

character(len=:), allocatable, save :: pending           !< The layout's settings text.
logical,                       save :: due = .false.     !< `pending` is to be applied before the next frame.
procedure(app_layout_rebuild_fn), pointer, save :: rebuild_answer => null() !< The application layer's answer.

contains
   recursive subroutine app_link_layout_set(text)
   !< `text` (Dear ImGui's settings) applied before the next frame, in place of any text still pending.
   character(len=*), intent(in) :: text !< Settings text.

   pending = text
   due = .true.
   endsubroutine app_link_layout_set

   recursive function app_link_layout_take(text) result(taken)
   !< The pending text, taken (nothing is pending afterwards); false when none is. Nothing is allocated when none is
   !< (it is asked at every frame's start).
   character(len=:), allocatable, intent(out) :: text  !< Settings text (unallocated when none).
   logical                                    :: taken !< A text was pending.

   taken = due
   if (.not. taken) return
   due = .false.
   if (allocated(pending)) then
      text = pending ! not move_alloc: nvfortran loses the length (#21)
      deallocate(pending)
   else
      text = ''
   endif
   endfunction app_link_layout_take

   recursive subroutine app_link_set_rebuild(answer)
   !< The application layer's answer to a dock space laid out (null: none, never laid out again).
   procedure(app_layout_rebuild_fn), pointer, intent(in) :: answer !< Answer.

   rebuild_answer => answer
   endsubroutine app_link_set_rebuild

   recursive function app_link_layout_rebuild(id) result(again)
   !< A dock space laid out by `ig_dock_layout_begin`: true when the application layer wants it laid out again.
   integer(int32), intent(in) :: id    !< Its dock id (ImGuiID's bits).
   logical                    :: again !< Lay it out again.

   again = .false.
   if (associated(rebuild_answer)) again = rebuild_answer(id)
   endfunction app_link_layout_rebuild
endmodule figure_app_link
