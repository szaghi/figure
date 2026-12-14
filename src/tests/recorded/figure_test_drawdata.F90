!< figure_test_drawdata, the recorded plot tests' draw data: the window's draw commands, vertices and indices.
module figure_test_drawdata
!< figure_test_drawdata, the recorded plot tests' draw data: the window's draw commands, vertices and indices.
!<
!< szaghi/figure#16 S2 step 05, szaghi/figure#15 P27 (K12). The plot tests' pictures do not see how the vertices are
!< batched into draw commands. A test takes `dd_snapshot` of the current window's draw list (FIGURE's core, B: the list
!< of the window the current one draws into) at the end of a frame (before `ig_end`) and checks it with `expect_dd`
!< (figure_test_expect): the numbers of draw commands, vertices and indices, and each command's vertex offset, index
!< offset and element count, as recorded. A change in the batching (a 16-bit split where Dear ImGui's `PrimReserve`
!< would not make it, or the other way round) fails the test even when the pictures are equal.
use, intrinsic :: iso_fortran_env, only : int32
use figure_core_state, only : cs_ctx
use figure_test_expect, only : expect
use figure_ui_context, only : ui_write_window

implicit none
private
public :: draw_data, dd_snapshot, expect_dd

integer(int32), parameter :: DD_CMDS = 512_int32 !< Commands kept (offsets and counts) at most.

type :: draw_data
   !< A window's draw data at a point of a frame.
   integer(int32) :: ncmd = 0_int32             !< Draw commands.
   integer(int32) :: nvtx = 0_int32             !< Vertices.
   integer(int32) :: nidx = 0_int32             !< Indices.
   integer(int32) :: cmd(3, DD_CMDS) = 0_int32  !< Each command's VtxOffset, IdxOffset, ElemCount (the first DD_CMDS).
endtype draw_data

contains
   subroutine dd_snapshot(d)
   !< The current window's draw data now: its list's commands (the current channel's), vertices and indices.
   type(draw_data), intent(out) :: d  !< Draw data.
   integer(int32)               :: lw !< The window whose list.
   integer(int32)               :: k  !< Command.

   lw = cs_ctx%windows(ui_write_window(cs_ctx))%dl_window
   associate(l => cs_ctx%windows(lw)%draw_list)
      d%ncmd = l%ch(l%cur)%cmd%n
      d%nvtx = l%dl%nvtx
      d%nidx = l%dl%nidx
      do k = 1_int32, min(d%ncmd, DD_CMDS)
         d%cmd(1, k) = l%ch(l%cur)%cmd%vtx_offset(k)
         d%cmd(2, k) = l%ch(l%cur)%cmd%idx_offset(k)
         d%cmd(3, k) = l%ch(l%cur)%cmd%count(k)
      enddo
   endassociate
   endsubroutine dd_snapshot

   subroutine expect_dd(label, d)
   !< Draw data checked as `label`: the counts, then each command's offsets and count.
   character(len=*), intent(in) :: label !< Label.
   type(draw_data),  intent(in) :: d     !< Draw data.
   integer(int32)               :: n     !< Commands kept.

   n = max(min(d%ncmd, DD_CMDS), 0_int32)
   call expect(label, [d%ncmd, d%nvtx, d%nidx, reshape(d%cmd(:, 1:n), [3_int32 * n])])
   endsubroutine expect_dd
endmodule figure_test_drawdata
