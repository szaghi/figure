!< figure_test_ui_idx16, B's draw lists: indices written as 16-bit patterns into a list's own 16-bit buffer and claimed.
program figure_test_ui_idx16
!< figure_test_ui_idx16, B's draw lists: indices written as 16-bit patterns into a list's own 16-bit buffer and claimed.
!<
!< figure_core's runs of plot primitives (szaghi/figure#16 D2, `core_run_reserve`) write Dear ImGui's 16-bit indices
!< straight into the target list's `idx16`, the buffer its draw data hands to a renderer, and claim those places
!< (figure_ui_drawlist's `ui_dl_idx16_room`, `ui_dl_idx16_mark`, `ui_dl_idx16_cut`): the draw data skips them when it
!< converts the 32-bit indices, and the claims are copied into the 32-bit indices before the list's indices move (a
!< channel set, a splitter's channel set). Two lists get the same drawing, one with the runs' indices written into
!< `l%dl%idx` (32-bit, the reference), the other through the claims; their draw data must be the same to the bit (the
!< commands, the vertices, the indices). The drawing: a rectangle, runs past 65536 vertices (a new batch, patterns
!< with the high bit set), a run's tail given back, runs in a channel of the list's own (`ChannelsSplit`) and in a
!< splitter's (a table's), each merged, and a second frame on the lists reset (the claims dropped). A third frame gives
!< room back inside the channels (`ui_dl_prim_unreserve`, `PrimUnreserve`), a tail and a whole run (all the channel
!< holds since it was set): the open batch started in channel 0's indices, at a place past the other channels' indices,
!< which the room given back must not reach (it set the count past the channel's array, read out of bounds at the
!< merge). Both draw data hold exactly the vertices and indices of the quads kept. The oracle is B's own 32-bit path, no
!< Dear ImGui: in $FORTRAN_ONLY because B's core is compiled there alongside A.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int16_t, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_drawlist, only : dl_reserve
use figure_render, only : render_frame
use figure_ui_drawlist, only : ui_draw_list, ui_draw_shared, ui_draw_splitter, ui_shared_init, ui_dl_reset,         &
                               ui_dl_add_rect_filled, ui_dl_channels_split, ui_dl_channels_set_current,             &
                               ui_dl_channels_merge, ui_splitter_split, ui_splitter_set_current, ui_splitter_merge, &
                               ui_dl_prim_done, ui_dl_prim_unreserve, ui_draw_data, ui_dl_idx16_room, ui_dl_idx16_mark

implicit none
type(ui_draw_shared)            :: sh       !< Shared state.
type(ui_draw_list), target      :: ls(2)    !< The reference (32-bit indices), the claims'.
type(ui_draw_splitter)          :: sp(2)    !< A splitter on each.
type(render_frame)              :: fr(2)    !< Their draw data.
integer(int32)                  :: nfail    !< Failures.
integer(int32)                  :: frame    !< Frame.
integer(int32)                  :: k        !< List.
integer(int32)                  :: kept(2)  !< Quads kept in each list.

nfail = 0_int32
call ui_shared_init(sh, 0.30_c_float, 1.12_c_float)
do frame = 1_int32, 3_int32
   do k = 1_int32, 2_int32
      call draw(ls(k), sp(k), k == 2_int32, frame, kept(k))
      call ui_draw_data(fr(k), ls(k:k), 1_int32, [0.0_c_float, 0.0_c_float], [800.0_c_float, 600.0_c_float], &
                        [1.0_c_float, 1.0_c_float])
   enddo
   call compare(frame)
enddo
if (nfail > 0_int32) then
   write(output_unit, '(A,I0,A)') 'figure_test_ui_idx16: ', nfail, ' failure(s)'
   error stop 1
endif
write(output_unit, '(A)') 'figure_test_ui_idx16: the claimed 16-bit indices give the 32-bit path''s draw data'

contains
   subroutine draw(l, s, claims, frame, kept)
   !< The drawing, the runs' indices into `l%dl%idx` or claimed in `l%idx16`.
   type(ui_draw_list),     intent(inout) :: l      !< List.
   type(ui_draw_splitter), intent(inout) :: s      !< Splitter.
   logical,                intent(in)    :: claims !< The runs' indices claimed in idx16.
   integer(int32),         intent(in)    :: frame  !< Frame (the second draws less, the third gives room back in
                                                   !< the channels).
   integer(int32),         intent(out)   :: kept   !< Quads kept.

   kept = 0_int32
   call ui_dl_reset(l, sh)
   call ui_dl_add_rect_filled(l, 10.0_c_float, 10.0_c_float, 50.0_c_float, 40.0_c_float, -1_c_int32_t, &
                              0.0_c_float, 0_c_int)
   call run(l, claims, 9000_int32, 0_int32, 1.0_c_float, kept)   ! 36000 vertices
   call run(l, claims, 9000_int32, 0_int32, 2.0_c_float, kept)   ! past 65536: a new batch
   call run(l, claims, 5000_int32, 1200_int32, 3.0_c_float, kept) ! a tail given back
   call ui_dl_add_rect_filled(l, 60.0_c_float, 10.0_c_float, 90.0_c_float, 40.0_c_float, -16776961_c_int32_t, &
                              0.0_c_float, 0_c_int)
   select case (frame)
   case (1_int32)
      call run(l, claims, 300_int32, 0_int32, 4.0_c_float, kept)
      call ui_dl_channels_split(l, 2_int32)
      call ui_dl_channels_set_current(l, 1_int32)
      call run(l, claims, 200_int32, 0_int32, 5.0_c_float, kept)
      call ui_dl_channels_set_current(l, 0_int32)
      call run(l, claims, 100_int32, 0_int32, 6.0_c_float, kept)
      call ui_dl_channels_merge(l)
      call ui_splitter_split(s, l, 3_int32)
      call ui_splitter_set_current(s, l, 2_int32)
      call run(l, claims, 150_int32, 0_int32, 7.0_c_float, kept)
      call ui_splitter_set_current(s, l, 1_int32)
      call run(l, claims, 120_int32, 0_int32, 8.0_c_float, kept)
      call ui_splitter_set_current(s, l, 0_int32)
      call ui_splitter_merge(s, l)
   case (3_int32) ! room given back inside channels whose indices start below the open batch's first index
      call ui_dl_channels_split(l, 2_int32)
      call ui_dl_channels_set_current(l, 1_int32)
      call run(l, claims, 200_int32, 60_int32, 5.0_c_float, kept)  ! a tail
      call run(l, claims, 40_int32, 40_int32, 5.5_c_float, kept)   ! a whole run
      call ui_dl_channels_set_current(l, 0_int32)
      call run(l, claims, 100_int32, 30_int32, 6.0_c_float, kept)
      call ui_dl_channels_merge(l)
      call ui_splitter_split(s, l, 3_int32)
      call ui_splitter_set_current(s, l, 2_int32)
      call run(l, claims, 150_int32, 150_int32, 7.0_c_float, kept) ! all the channel holds
      call run(l, claims, 90_int32, 20_int32, 7.5_c_float, kept)
      call ui_splitter_set_current(s, l, 1_int32)
      call run(l, claims, 120_int32, 45_int32, 8.0_c_float, kept)
      call ui_splitter_set_current(s, l, 0_int32)
      call ui_splitter_merge(s, l)
   endselect
   call run(l, claims, 700_int32, 0_int32, 9.0_c_float, kept)
   endsubroutine draw

   subroutine run(l, claims, nq, back, y, kept)
   !< A run of `nq` quads (`core_run_reserve`'s writing), the last `back` given back (`core_run_unreserve`), claimed
   !< (`run_flush`) or written as 32-bit indices.
   type(ui_draw_list), intent(inout) :: l      !< List.
   logical,            intent(in)    :: claims !< Claimed in idx16.
   integer(int32),     intent(in)    :: nq     !< Quads.
   integer(int32),     intent(in)    :: back   !< Quads given back.
   real(c_float),      intent(in)    :: y      !< Ordinate [pixels].
   integer(int32),     intent(inout) :: kept   !< Quads kept.
   integer(int32)                    :: nb, ni, base, iv, ii, q, v, j, ni0 !< Reservation, quad, vertex, index.
   integer(int32)                    :: ix(6)  !< A quad's indices.

   nb = l%dl%nbatch
   ni = l%dl%nidx
   ni0 = ni
   call dl_reserve(l%dl, 4_int32 * nq, 6_int32 * nq, base)
   call ui_dl_prim_done(l, nb, ni)
   if (claims) call ui_dl_idx16_room(l, l%dl%nidx)
   iv = l%dl%nvtx - 4_int32 * nq + 1_int32
   ii = l%dl%nidx - 6_int32 * nq + 1_int32
   do q = 0_int32, nq - back - 1_int32
      do v = 0_int32, 3_int32
         l%dl%vtx(iv + 4_int32 * q + v)%x = real(mod(q, 700_int32), c_float) + real(iand(v, 1_int32), c_float)
         l%dl%vtx(iv + 4_int32 * q + v)%y = y + real(v / 2_int32, c_float)
         l%dl%vtx(iv + 4_int32 * q + v)%u = 0.0_c_float
         l%dl%vtx(iv + 4_int32 * q + v)%v = 0.0_c_float
         l%dl%vtx(iv + 4_int32 * q + v)%col = int(q, c_int32_t)
      enddo
      v = base + 4_int32 * q
      ix = [v, v + 1_int32, v + 2_int32, v, v + 2_int32, v + 3_int32]
      do j = 1_int32, 6_int32
         if (claims) then
            l%idx16(ii + 6_int32 * q + j - 1_int32) = int(ix(j) - ishft(iand(ix(j), 32768_int32), 1), c_int16_t)
         else
            l%dl%idx(ii + 6_int32 * q + j - 1_int32) = int(ix(j), c_int)
         endif
      enddo
   enddo
   if (back > 0_int32) call ui_dl_prim_unreserve(l, 4_int32 * back, 6_int32 * back) ! figure_core's unreserve
   if (claims) call ui_dl_idx16_mark(l, ni0 + 1_int32, l%dl%nidx)
   kept = kept + nq - back
   endsubroutine run

   subroutine compare(frame)
   !< The two draw data the same: commands, vertices (to the bit), indices; their sizes those of the quads kept and
   !< the two rectangles.
   integer(int32), intent(in) :: frame !< Frame.
   integer(int32)             :: c, nv, ni, j !< Command, sizes, element.

   if (fr(1)%nlists /= 1_int32 .or. fr(2)%nlists /= 1_int32) then
      call fail(frame, 'lists', fr(2)%nlists, fr(1)%nlists)
      return
   endif
   associate(a => fr(1)%lists(1), b => fr(2)%lists(1))
      if (a%ncmd /= b%ncmd) then
         call fail(frame, 'commands', b%ncmd, a%ncmd)
         return
      endif
      do c = 1_int32, a%ncmd
         if (a%vtx_offset(c) /= b%vtx_offset(c) .or. a%idx_offset(c) /= b%idx_offset(c) .or. &
             a%count(c) /= b%count(c) .or. a%kind(c) /= b%kind(c) .or. any(a%clip(:, c) /= b%clip(:, c))) &
            call fail(frame, 'command', c, 0_int32)
      enddo
      nv = size(a%vtx, kind=int32)
      ni = size(a%idx, kind=int32)
      if (nv /= size(b%vtx, kind=int32)) call fail(frame, 'vertices', size(b%vtx, kind=int32), nv)
      if (ni /= size(b%idx, kind=int32)) call fail(frame, 'indices', size(b%idx, kind=int32), ni)
      if (nfail > 0_int32) return
      do j = 1_int32, nv
         if (a%vtx(j)%x /= b%vtx(j)%x .or. a%vtx(j)%y /= b%vtx(j)%y .or. a%vtx(j)%col /= b%vtx(j)%col) then
            call fail(frame, 'vertex', j, 0_int32)
            exit
         endif
      enddo
      do j = 1_int32, ni
         if (a%idx(j) /= b%idx(j)) then
            call fail(frame, 'index', j, int(b%idx(j), int32))
            exit
         endif
      enddo
      if (ni /= 6_int32 * kept(1) + 12_int32) call fail(frame, 'indices kept', ni, 6_int32 * kept(1) + 12_int32)
      if (nv /= 4_int32 * kept(1) + 8_int32) call fail(frame, 'vertices kept', nv, 4_int32 * kept(1) + 8_int32)
      if (kept(2) /= kept(1)) call fail(frame, 'quads kept', kept(2), kept(1))
   endassociate
   endsubroutine compare

   subroutine fail(frame, what, got, expected)
   !< A failure printed.
   integer(int32),   intent(in) :: frame         !< Frame.
   character(len=*), intent(in) :: what          !< What differs.
   integer(int32),   intent(in) :: got, expected !< Values.

   nfail = nfail + 1_int32
   write(output_unit, '(A,I0,3A,I0,A,I0)') 'figure_test_ui_idx16: frame ', frame, ': ', what, ': ', got, ' against ', &
                                            expected
   endsubroutine fail
endprogram figure_test_ui_idx16
