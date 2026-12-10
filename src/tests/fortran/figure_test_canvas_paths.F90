!< figure_test_canvas_paths, the canvas on both paths: native/figure_canvas.cpp and figure_canvas_layer, side by side.
program figure_test_canvas_paths
!< figure_test_canvas_paths, the canvas on both paths: native/figure_canvas.cpp and figure_canvas_layer, side by side.
!<
!< szaghi/figure#15 G3, the canvas's seam (src/paths/fortran/canvas/). One headless program runs the same scripted
!< scenario of NF frames three times: through the C++ (`fig_canvas`, `fig_draw`, `fig_cursor_screen_pos`,
!< `fig_invisible_button`, `fig_drawn_extent_layer` of figure_c_native, called directly) a first time to warm Dear
!< ImGui up (the glyphs baked, the IDs seen), then through the C++ again and through the Fortran implementation (the
!< seam's `cv_*`), the runs SETTLE frames apart (the mouse away, the buttons and keys up). The last two are compared
!< frame by frame, to the bit:
!<
!< - every canvas event (three canvases: one 200 x 120 with a texture drawn over it, one of the space left minus 20
!<   pixels, one of all the space left), with synthetic input: hover, the wheels, a left drag with Ctrl held, right
!<   and middle clicks with Shift, a single and a double click, a drag that leaves the canvas with Alt and Super held,
!<   the wheel turned outside it, the mouse away and invalid;
!< - an invisible button of the space left (clicked), the cursor before and after the items;
!< - every primitive on the window, foreground and background layers (segments, rectangles, circles, polylines open
!<   and closed, polygons outlined and filled, one of 80 points, a polyline of 300, a text, an image tinted), on odd
!<   frames under a style Alpha of 0.5;
!< - the drawn extents of three colours on each layer (`test_drawn_extent`'s query);
!< - the three draw lists at the end of the frame: vertices (position, uv, colour), indices, commands (clip
!<   rectangle, texture, offsets, count, callback).
!<
!< After the context is gone (`app%destroy`), each entry point's status and message, both sides.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int, c_int16_t, c_int64_t, c_intptr_t, c_f_pointer, &
                                         c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64, output_unit
use figure, only : app_object, figure_last_error, ig_begin, ig_end, ig_set_next_window, ig_push_style_var, &
                   ig_pop_style_var, texture_object, ImGuiWindowFlags_NoDecoration
use figure_testing, only : test_key, test_mouse_button, test_mouse_move, test_wheel
use figure_c_native, only : fig_canvas, fig_canvas_event, fig_cursor_screen_pos, fig_draw, fig_drawn_extent_layer, &
                            fig_invisible_button
use figure_canvas_layer, only : cv_canvas, cv_cursor_screen_pos, cv_draw, cv_drawn_extent_layer, cv_invisible_button
use figure_cimgui, only : im_texture_ref, igGetBackgroundDrawList, igGetForegroundDrawList_ViewportPtr, &
                          igGetWindowDrawList
use figure_drawlist, only : draw_vert
use figure_texture, only : texture_ref

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 480_int32      !< Display height [pixels].
integer(int32), parameter :: NF = 30_int32      !< Frames of the scenario.
integer(int32), parameter :: SETTLE = 40_int32  !< Frames between runs.
integer(int32), parameter :: NST = 96_int32     !< Statuses kept per frame.
integer(int32), parameter :: NEXT = 9_int32     !< Extent queries per frame.
real(real64),   parameter :: RED(4) = [0.90_real64, 0.25_real64, 0.20_real64, 1.0_real64]   !< A colour.
real(real64),   parameter :: BLUE(4) = [0.20_real64, 0.45_real64, 0.95_real64, 0.6_real64]  !< Another, translucent.
real(real64),   parameter :: GREEN(3) = [0.30_real64, 0.80_real64, 0.35_real64]             !< A third, 3 components.
real(real64),   parameter :: TINT(4) = [1.0_real64, 0.8_real64, 0.6_real64, 0.9_real64]     !< An image's tint.

type, bind(C) :: list_head
   !< ImDrawList's first members (imgui.h, 1.93): its three buffers.
   integer(c_int) :: cmd_size, cmd_capacity !< CmdBuffer.
   type(c_ptr)    :: cmd_data               !< ...
   integer(c_int) :: idx_size, idx_capacity !< IdxBuffer.
   type(c_ptr)    :: idx_data               !< ...
   integer(c_int) :: vtx_size, vtx_capacity !< VtxBuffer.
   type(c_ptr)    :: vtx_data               !< ...
endtype list_head

type, bind(C) :: draw_cmd
   !< ImDrawCmd (imgui.h, 1.93), its pointers as integers.
   real(c_float)        :: clip(4) = 0.0_c_float     !< ClipRect.
   integer(c_intptr_t)  :: tex_data = 0_c_intptr_t  !< TexRef._TexData.
   integer(c_int64_t)   :: tex_id = 0_c_int64_t     !< TexRef._TexID.
   integer(c_int)       :: vtx_offset = 0_c_int     !< VtxOffset.
   integer(c_int)       :: idx_offset = 0_c_int     !< IdxOffset.
   integer(c_int)       :: elem_count = 0_c_int     !< ElemCount.
   integer(c_intptr_t)  :: callback = 0_c_intptr_t  !< UserCallback.
   integer(c_intptr_t)  :: cb_data = 0_c_intptr_t   !< UserCallbackData.
   integer(c_int)       :: cb_size = 0_c_int        !< UserCallbackDataSize.
   integer(c_int)       :: cb_offset = 0_c_int      !< UserCallbackDataOffset.
endtype draw_cmd

type :: list_copy
   !< A draw list copied at the end of a frame.
   type(draw_vert),    allocatable :: vtx(:) !< Vertices.
   integer(c_int16_t), allocatable :: idx(:) !< Indices.
   type(draw_cmd),     allocatable :: cmd(:) !< Commands.
endtype list_copy

type :: frame_rec
   !< What a frame of a run gave.
   type(fig_canvas_event) :: ev(3)                        !< The canvases' events.
   integer(c_int)         :: st(NST) = -99_c_int          !< Statuses, in call order.
   integer(int32)         :: nst = 0_int32                !< Statuses kept.
   integer(c_int)         :: pressed = -1_c_int           !< The invisible button.
   real(c_double)         :: cursor(4) = 0.0_c_double     !< The cursor, before and after the items.
   real(c_float)          :: ext_rect(4, NEXT) = -1.0_c_float !< Extents.
   integer(c_int)         :: ext_found(NEXT) = -1_c_int   !< ... found.
   integer(c_int)         :: ext_nv(NEXT) = -1_c_int      !< ... vertices.
   type(list_copy)        :: lists(3)                     !< Window, foreground, background lists.
endtype frame_rec

type(app_object)     :: app            !< Application.
type(texture_object) :: tex            !< An image.
type(im_texture_ref) :: ref            !< Its reference.
integer(int8)        :: pixels(4, 4, 3) !< Its pixels.
type(frame_rec)      :: run(NF, 2)     !< The C++ run, the Fortran run.
type(frame_rec)      :: warm(NF)       !< The warm-up run (not compared).
real(real64)         :: ax(7), ay(7)   !< An arrow (a concave polygon).
real(real64)         :: sx(80), sy(80) !< A star of 40 branches (80 points, concave).
real(real64)         :: lx(300), ly(300) !< A long polyline.
logical              :: test_passed(3) !< Runs equal; after the context; the scenario exercised.
integer(int32)       :: i, j, f        !< Counters.
integer(c_int)       :: dead_st(2, 5)  !< Statuses after the context, per side.
character(len=96)    :: dead_msg(2, 5) !< Messages after the context, per side.
integer(int64)       :: nvtx_cmp       !< Vertices compared.

call app%init_headless(W, H)
do j = 1_int32, 3_int32
   do i = 1_int32, 4_int32
      pixels(1, i, j) = byte(mod(60 * i, 256))
      pixels(2, i, j) = byte(mod(80 * j, 256))
      pixels(3, i, j) = byte(mod(40 * (i + j), 256))
      pixels(4, i, j) = byte(255)
   enddo
enddo
call tex%init(4_int32, 3_int32)
call tex%update(pixels)
ref = texture_ref(tex)
ax = [21.0_real64, 50.0_real64, 50.0_real64, 70.0_real64, 50.0_real64, 50.0_real64, 21.0_real64]
ay = [15.0_real64, 15.0_real64, 8.0_real64, 25.0_real64, 42.0_real64, 35.0_real64, 35.0_real64]
do i = 1_int32, 80_int32
   sx(i) = 420.0_real64 + merge(40.0_real64, 18.0_real64, mod(i, 2_int32) == 1_int32) * &
           cos(real(i - 1_int32, real64) * 6.283185307179586_real64 / 80.0_real64)
   sy(i) = 330.0_real64 + merge(40.0_real64, 18.0_real64, mod(i, 2_int32) == 1_int32) * &
           sin(real(i - 1_int32, real64) * 6.283185307179586_real64 / 80.0_real64)
enddo
do i = 1_int32, 300_int32
   lx(i) = 30.0_real64 + real(i - 1_int32, real64) * 1.9_real64
   ly(i) = 400.0_real64 + 25.0_real64 * sin(real(i, real64) * 0.11_real64)
enddo

call scenario(1_int32, warm)       ! the C++, warming up
call settle_frames()
call scenario(1_int32, run(:, 1))  ! the C++
call settle_frames()
call scenario(2_int32, run(:, 2))  ! the Fortran
call settle_frames()

nvtx_cmp = 0_int64
test_passed(1) = .true.
do f = 1_int32, NF
   if (.not. frames_equal(run(f, 1), run(f, 2), f)) test_passed(1) = .false.
enddo
test_passed(3) = exercised()
call tex%destroy()
call app%destroy()
call after_context(1_int32, dead_st(1, :), dead_msg(1, :))
call after_context(2_int32, dead_st(2, :), dead_msg(2, :))
test_passed(2) = all(dead_st(1, :) == dead_st(2, :)) .and. all(dead_msg(1, :) == dead_msg(2, :))
if (.not. test_passed(2)) then
   do i = 1_int32, 5_int32
      write(output_unit, '(A,I0,2(A,I0,1X,A))') 'after the context, call ', i, ': C++ ', dead_st(1, i), &
         trim(dead_msg(1, i)), ' | Fortran ', dead_st(2, i), trim(dead_msg(2, i))
   enddo
endif
write(output_unit, '(A,I0,A,I0,A)') 'figure_test_canvas_paths: ', NF, ' frames compared, ', nvtx_cmp, ' vertices'
write(output_unit, '(A,*(L2))') 'figure_test_canvas_paths checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine scenario(side, rec)
   !< The scenario's frames, through one side (1 the C++, 2 the Fortran), recorded.
   integer(int32),  intent(in)    :: side   !< Side.
   type(frame_rec), intent(inout) :: rec(:) !< Records.
   integer(int32)                 :: k      !< Frame.

   do k = 1_int32, NF
      call input(k)
      if (.not. app%next_frame()) error stop 'figure_test_canvas_paths: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('canvas paths', flags=ImGuiWindowFlags_NoDecoration)) call frame(side, k, rec(k))
      call ig_end()
   enddo
   endsubroutine scenario

   subroutine settle_frames()
   !< Frames apart: the mouse away, nothing held.
   integer(int32) :: k !< Frame.

   call test_mouse_move(-100.0_real64, -100.0_real64)
   do k = 1_int32, SETTLE
      if (.not. app%next_frame()) error stop 'figure_test_canvas_paths: next_frame returned false headless'
   enddo
   endsubroutine settle_frames

   subroutine input(k)
   !< The input queued for frame k (the canvases: A at (8, 8) 200 x 120, B at (8, 132) 604 x 80; the invisible button
   !< at (8, 216) 624 x 30).
   integer(int32), intent(in) :: k !< Frame.

   select case (k)
   case (1_int32)
      call test_mouse_move(-100.0_real64, -100.0_real64)
   case (2_int32)
      call test_mouse_move(60.0_real64, 50.0_real64)    ! over A
   case (3_int32)
      call test_wheel(1.0_real64, 0.5_real64)            ! the wheels over A
   case (4_int32)
      call test_key('ctrl', down=.true.)
   case (5_int32)
      call test_mouse_button(.true., 'left')             ! a drag with Ctrl
   case (6_int32)
      call test_mouse_move(70.0_real64, 58.0_real64)
   case (7_int32)
      call test_mouse_move(90.0_real64, 70.0_real64)
   case (8_int32)
      call test_mouse_button(.false., 'left')
   case (9_int32)
      call test_key('ctrl', down=.false.)
      call test_key('shift', down=.true.)
   case (10_int32)
      call test_mouse_button(.true., 'right')
   case (11_int32)
      call test_mouse_button(.false., 'right')
   case (12_int32)
      call test_key('shift', down=.false.)
      call test_mouse_button(.true., 'middle')
   case (13_int32)
      call test_mouse_button(.false., 'middle')
   case (14_int32)
      call test_mouse_button(.true., 'left')             ! a single click (the last one was elsewhere)
   case (15_int32)
      call test_mouse_button(.false., 'left')
   case (16_int32)
      call test_mouse_button(.true., 'left')             ! a double click
   case (17_int32)
      call test_mouse_button(.false., 'left')
   case (18_int32)
      call test_key('alt', down=.true.)
      call test_key('super', down=.true.)
      call test_mouse_move(100.0_real64, 170.0_real64)  ! over B
   case (19_int32)
      call test_mouse_button(.true., 'left')
   case (20_int32)
      call test_mouse_move(300.0_real64, 400.0_real64)  ! out of B, held
   case (21_int32)
      call test_wheel(-2.0_real64)                       ! not B's: not hovered
   case (22_int32)
      call test_mouse_button(.false., 'left')            ! released outside
   case (23_int32)
      call test_key('alt', down=.false.)
      call test_key('super', down=.false.)
      call test_mouse_move(300.0_real64, 230.0_real64)  ! over the invisible button
   case (24_int32)
      call test_mouse_button(.true., 'left')
   case (25_int32)
      call test_mouse_button(.false., 'left')            ! clicked
   case (26_int32)
      call test_mouse_move(-1.0e7_real64, -1.0e7_real64) ! invalid
   case (27_int32)
      call test_mouse_move(400.0_real64, 300.0_real64)  ! over C
   case (28_int32)
      call test_mouse_button(.true., 'right')
   case (29_int32)
      call test_mouse_button(.false., 'right')
   case default
      call test_mouse_move(-100.0_real64, -100.0_real64)
   endselect
   endsubroutine input

   subroutine frame(side, k, r)
   !< A frame's items, primitives and queries, through one side, recorded.
   integer(int32),  intent(in)    :: side !< Side.
   integer(int32),  intent(in)    :: k    !< Frame.
   type(frame_rec), intent(inout) :: r    !< Record.
   real(real64)                   :: d    !< The primitives' offset this frame.
   integer(c_int)                 :: l    !< Layer.
   integer(int32)                 :: q    !< Query.

   r%nst = 0_int32
   call cursor(side, r%cursor(1:2))
   call canvas(side, 'cva', 200.0_c_double, 120.0_c_double, ref%TexID, 1_int32, r)
   call canvas(side, 'cvb', -20.0_c_double, 80.0_c_double, 0_c_long_long, 2_int32, r)
   call button(side, 'ib', 0.0_c_double, 30.0_c_double, r)
   call cursor(side, r%cursor(3:4))
   call canvas(side, 'cvc', 0.0_c_double, 0.0_c_double, 0_c_long_long, 3_int32, r)
   d = real(3_int32 * k, real64)
   if (mod(k, 2_int32) == 1_int32) call ig_push_style_var('Alpha', 0.5_real64)
   do l = 1_c_int, 3_c_int
      call prim(side, 1_c_int, l, [20.0_real64 + d, 300.0_real64], [260.0_real64, 280.0_real64 + d], RED, r)
      call prim(side, 1_c_int, l, [25.0_real64, 310.5_real64], [300.0_real64 - d, 250.25_real64], BLUE, r, &
                t=2.5_real64)
      call prim(side, 2_c_int, l, [330.0_real64 + d, 250.0_real64], [260.0_real64, 300.0_real64], GREEN, r, &
                t=2.0_real64)
      call prim(side, 2_c_int, l, [340.0_real64, 380.5_real64 + d], [310.0_real64, 350.0_real64], RED, r, &
                filled=.true.)
      call prim(side, 3_c_int, l, [500.0_real64 + d], [280.0_real64], BLUE, r, t=1.5_real64, radius=20.0_real64)
      call prim(side, 3_c_int, l, [560.0_real64], [300.0_real64 - d], GREEN, r, radius=14.5_real64, filled=.true.)
      call prim(side, 3_c_int, l, [600.0_real64], [300.0_real64], RED, r, radius=0.0_real64)
      call prim(side, 4_c_int, l, [30.0_real64, 60.0_real64 + d, 90.0_real64, 120.0_real64, 150.0_real64], &
                [360.0_real64, 380.0_real64, 355.0_real64 + d, 390.0_real64, 362.0_real64], BLUE, r, t=3.0_real64)
      call prim(side, 4_c_int, l, [170.0_real64, 220.0_real64, 195.0_real64 + d], &
                [360.0_real64, 360.0_real64, 395.0_real64], RED, r, t=1.5_real64, filled=.true.)
      call prim(side, 5_c_int, l, ax + 220.0_real64, ay + 340.0_real64 + d, GREEN, r, t=2.0_real64)
      call prim(side, 5_c_int, l, ax + 300.0_real64 + d, ay + 340.0_real64, BLUE, r, filled=.true.)
      call prim(side, 5_c_int, l, sx, sy, RED, r, filled=.true.)
      call prim(side, 6_c_int, l, [400.0_real64 + d], [440.0_real64], GREEN, r, text='canvas: 1.5e+03')
      call prim(side, 7_c_int, l, [620.0_real64, 560.0_real64 + d], [470.0_real64, 430.0_real64], TINT, r, image=.true.)
   enddo
   call prim(side, 4_c_int, 1_c_int, lx, ly + d, GREEN, r, t=1.25_real64)
   if (mod(k, 2_int32) == 1_int32) call ig_pop_style_var()
   q = 0_int32
   do l = 1_c_int, 3_c_int
      call extent(side, RED, l, r, q)
      call extent(side, BLUE, l, r, q)
      call extent(side, [GREEN, 1.0_real64], l, r, q)
   enddo
   call snapshot(igGetWindowDrawList(), r%lists(1))
   call snapshot(igGetForegroundDrawList_ViewportPtr(c_null_ptr), r%lists(2))
   call snapshot(igGetBackgroundDrawList(c_null_ptr), r%lists(3))
   endsubroutine frame

   subroutine keep(r, s)
   !< A status kept.
   type(frame_rec), intent(inout) :: r !< Record.
   integer(c_int),  intent(in)    :: s !< Status.

   r%nst = r%nst + 1_int32
   if (r%nst <= NST) r%st(r%nst) = s
   endsubroutine keep

   subroutine cursor(side, xy)
   !< The cursor, through one side.
   integer(int32), intent(in)  :: side  !< Side.
   real(c_double), intent(out) :: xy(2) !< Position.

   if (side == 1_int32) then
      call fig_cursor_screen_pos(xy(1), xy(2))
   else
      call cv_cursor_screen_pos(xy(1), xy(2))
   endif
   endsubroutine cursor

   subroutine canvas(side, id, wd, ht, texture, e, r)
   !< A canvas, through one side, its event kept as the record's `e`-th.
   integer(int32),       intent(in)    :: side    !< Side.
   character(len=*),     intent(in)    :: id      !< Id.
   real(c_double),       intent(in)    :: wd, ht  !< Size.
   integer(c_long_long), intent(in)    :: texture !< Texture (0: none).
   integer(int32),       intent(in)    :: e       !< Which canvas.
   type(frame_rec),      intent(inout) :: r       !< Record.
   type(fig_canvas_event)              :: ev      !< Event.

   if (side == 1_int32) then
      call keep(r, fig_canvas(id, len(id, c_int), wd, ht, texture, ev))
   else
      call keep(r, cv_canvas(id, wd, ht, texture, ev))
   endif
   r%ev(e) = ev
   endsubroutine canvas

   subroutine button(side, id, wd, ht, r)
   !< The invisible button, through one side.
   integer(int32),   intent(in)    :: side   !< Side.
   character(len=*), intent(in)    :: id     !< Id.
   real(c_double),   intent(in)    :: wd, ht !< Size.
   type(frame_rec),  intent(inout) :: r      !< Record.

   if (side == 1_int32) then
      call keep(r, fig_invisible_button(id, len(id, c_int), wd, ht, r%pressed))
   else
      call keep(r, cv_invisible_button(id, wd, ht, r%pressed))
   endif
   endsubroutine button

   subroutine prim(side, kind, layer, x, y, col, r, t, radius, filled, text, image)
   !< A primitive, through one side, with figure_canvas's defaults (thickness 1, radius 0, not filled, alpha 1).
   integer(int32),   intent(in)           :: side       !< Side.
   integer(c_int),   intent(in)           :: kind       !< 1 line, ..., 7 image.
   integer(c_int),   intent(in)           :: layer      !< 1 window, 2 foreground, 3 background.
   real(real64),     intent(in)           :: x(:), y(:) !< Points [pixels].
   real(real64),     intent(in)           :: col(:)     !< Colour.
   type(frame_rec),  intent(inout)        :: r          !< Record.
   real(real64),     intent(in), optional :: t          !< Thickness.
   real(real64),     intent(in), optional :: radius     !< Radius.
   logical,          intent(in), optional :: filled     !< Filled (a polyline: closed).
   character(len=*), intent(in), optional :: text       !< Text.
   logical,          intent(in), optional :: image      !< The image.
   real(c_double)                         :: rgba(4), th, rr !< Colour, thickness, radius.
   integer(c_int)                         :: fl         !< Filled.
   integer(c_long_long)                   :: tx         !< Texture.

   rgba = 1.0_c_double
   rgba(1:size(col)) = col
   th = 1.0_c_double
   if (present(t)) th = t
   rr = 0.0_c_double
   if (present(radius)) rr = radius
   fl = 0_c_int
   if (present(filled)) fl = merge(1_c_int, 0_c_int, filled)
   tx = 0_c_long_long
   if (present(image)) tx = ref%TexID
   if (present(text)) then
      if (side == 1_int32) then
         call keep(r, fig_draw(kind, layer, x, y, size(x, kind=c_int), rgba, th, rr, fl, text, len(text, c_int), tx))
      else
         call keep(r, cv_draw(kind, layer, x, y, size(x, kind=c_int), rgba, th, rr, fl, text, tx))
      endif
   else
      if (side == 1_int32) then
         call keep(r, fig_draw(kind, layer, x, y, size(x, kind=c_int), rgba, th, rr, fl, '', 0_c_int, tx))
      else
         call keep(r, cv_draw(kind, layer, x, y, size(x, kind=c_int), rgba, th, rr, fl, '', tx))
      endif
   endif
   endsubroutine prim

   subroutine extent(side, col, layer, r, q)
   !< A drawn extent query, through one side.
   integer(int32),  intent(in)    :: side   !< Side.
   real(real64),    intent(in)    :: col(4) !< Colour.
   integer(c_int),  intent(in)    :: layer  !< Layer.
   type(frame_rec), intent(inout) :: r      !< Record.
   integer(int32),  intent(inout) :: q      !< Query.
   real(c_float)                  :: c(4)   !< Colour, C kind.

   q = q + 1_int32
   c = real(col, c_float)
   if (side == 1_int32) then
      call keep(r, fig_drawn_extent_layer(c, layer, r%ext_rect(:, q), r%ext_found(q), r%ext_nv(q)))
   else
      call keep(r, cv_drawn_extent_layer(c, layer, r%ext_rect(:, q), r%ext_found(q), r%ext_nv(q)))
   endif
   endsubroutine extent

   subroutine snapshot(dl, c)
   !< A draw list's buffers copied.
   type(c_ptr),     intent(in)  :: dl !< `ImDrawList*`.
   type(list_copy), intent(out) :: c  !< Copy.
   type(list_head),    pointer  :: hd     !< The list.
   type(draw_vert),    pointer  :: v(:)   !< Its vertices.
   integer(c_int16_t), pointer  :: x(:)   !< Its indices.
   type(draw_cmd),     pointer  :: m(:)   !< Its commands.

   call c_f_pointer(dl, hd)
   allocate(c%vtx(hd%vtx_size), c%idx(hd%idx_size), c%cmd(hd%cmd_size))
   if (hd%vtx_size > 0_c_int) then
      call c_f_pointer(hd%vtx_data, v, [hd%vtx_size])
      c%vtx = v
   endif
   if (hd%idx_size > 0_c_int) then
      call c_f_pointer(hd%idx_data, x, [hd%idx_size])
      c%idx = x
   endif
   if (hd%cmd_size > 0_c_int) then
      call c_f_pointer(hd%cmd_data, m, [hd%cmd_size])
      c%cmd = m
   endif
   endsubroutine snapshot

   function frames_equal(a, b, k) result(ok)
   !< A frame of the two runs equal to the bit; the first difference printed.
   type(frame_rec), intent(in) :: a, b !< The C++'s, the Fortran's.
   integer(int32),  intent(in) :: k    !< Frame.
   logical                     :: ok   !< Equal.
   integer(int32)              :: e, n !< Event, list.
   character(len=12), parameter :: LIST_NAME(3) = [character(len=12) :: 'window', 'foreground', 'background'] !< Lists.

   ok = .false.
   do e = 1_int32, 3_int32
      if (.not. events_equal(a%ev(e), b%ev(e))) then
         write(output_unit, '(A,I0,A,I0,A)') 'frame ', k, ': canvas ', e, ' events differ'
         call print_event('  C++    ', a%ev(e))
         call print_event('  Fortran', b%ev(e))
         return
      endif
   enddo
   if (a%nst /= b%nst .or. any(a%st /= b%st)) then
      write(output_unit, '(A,I0,A)') 'frame ', k, ': statuses differ'
      return
   endif
   if (a%pressed /= b%pressed) then
      write(output_unit, '(A,I0,A,2(1X,I0))') 'frame ', k, ': invisible button differs:', a%pressed, b%pressed
      return
   endif
   if (any(bits64(a%cursor) /= bits64(b%cursor))) then
      write(output_unit, '(A,I0,A,4F10.3,A,4F10.3)') 'frame ', k, ': cursor differs:', a%cursor, ' |', b%cursor
      return
   endif
   if (any(bits32(reshape(a%ext_rect, [4 * NEXT])) /= bits32(reshape(b%ext_rect, [4 * NEXT]))) .or. &
       any(a%ext_found /= b%ext_found) .or. any(a%ext_nv /= b%ext_nv)) then
      write(output_unit, '(A,I0,A)') 'frame ', k, ': drawn extents differ'
      write(output_unit, '(A,*(1X,I0))') '  C++     vertices', a%ext_nv
      write(output_unit, '(A,*(1X,I0))') '  Fortran vertices', b%ext_nv
      return
   endif
   do n = 1_int32, 3_int32
      if (.not. lists_equal(a%lists(n), b%lists(n), k, trim(LIST_NAME(n)))) return
   enddo
   ok = .true.
   endfunction frames_equal

   function events_equal(a, b) result(ok)
   !< Two events equal to the bit.
   type(fig_canvas_event), intent(in) :: a, b !< Events.
   logical                            :: ok   !< Equal.

   ok = a%hovered == b%hovered .and. a%active == b%active .and. all(a%clicked == b%clicked) .and. &
        all(a%double_clicked == b%double_clicked) .and. all(a%down == b%down) .and. all(a%released == b%released) .and. &
        a%ctrl == b%ctrl .and. a%shift == b%shift .and. a%alt == b%alt .and. a%super == b%super
   ok = ok .and. all(bits64(a%mouse) == bits64(b%mouse)) .and. all(bits64(a%drag) == bits64(b%drag)) .and. &
        all(bits64(a%delta) == bits64(b%delta)) .and. all(bits64([a%wheel, a%wheel_h]) == bits64([b%wheel, b%wheel_h])) &
        .and. all(bits64(a%origin) == bits64(b%origin)) .and. all(bits64(a%size) == bits64(b%size))
   endfunction events_equal

   subroutine print_event(label, e)
   !< An event printed.
   character(len=*),       intent(in) :: label !< Label.
   type(fig_canvas_event), intent(in) :: e     !< Event.

   write(output_unit, '(*(G0,1X))') label, ':', e%hovered, e%active, e%clicked, e%double_clicked, e%down, e%released, &
      '|', e%ctrl, e%shift, e%alt, e%super, '|', e%mouse, e%drag, e%delta, e%wheel, e%wheel_h, e%origin, e%size
   endsubroutine print_event

   function lists_equal(a, b, k, name) result(ok)
   !< Two copies of a draw list equal to the bit.
   type(list_copy),  intent(in) :: a, b !< The C++'s, the Fortran's.
   integer(int32),   intent(in) :: k    !< Frame.
   character(len=*), intent(in) :: name !< The list.
   logical                      :: ok   !< Equal.
   integer(int32)               :: i    !< Counter.

   ok = .false.
   if (size(a%vtx) /= size(b%vtx) .or. size(a%idx) /= size(b%idx) .or. size(a%cmd) /= size(b%cmd)) then
      write(output_unit, '(A,I0,A,A,A,3(1X,I0),A,3(1X,I0))') 'frame ', k, ': ', name, &
         ' list sizes (vertices, indices, commands) differ:', size(a%vtx), size(a%idx), size(a%cmd), ' |', &
         size(b%vtx), size(b%idx), size(b%cmd)
      return
   endif
   do i = 1_int32, size(a%vtx, kind=int32)
      if (any(bits32([a%vtx(i)%x, a%vtx(i)%y, a%vtx(i)%u, a%vtx(i)%v]) /= &
              bits32([b%vtx(i)%x, b%vtx(i)%y, b%vtx(i)%u, b%vtx(i)%v])) .or. a%vtx(i)%col /= b%vtx(i)%col) then
         write(output_unit, '(A,I0,A,A,A,I0,A,4(1X,G0.9),1X,Z8.8,A,4(1X,G0.9),1X,Z8.8)') 'frame ', k, ': ', name, &
            ' vertex ', i, ' differs:', a%vtx(i)%x, a%vtx(i)%y, a%vtx(i)%u, a%vtx(i)%v, a%vtx(i)%col, ' |', &
            b%vtx(i)%x, b%vtx(i)%y, b%vtx(i)%u, b%vtx(i)%v, b%vtx(i)%col
         return
      endif
   enddo
   if (any(a%idx /= b%idx)) then
      write(output_unit, '(A,I0,A,A,A)') 'frame ', k, ': ', name, ' indices differ'
      return
   endif
   do i = 1_int32, size(a%cmd, kind=int32)
      if (any(bits32(a%cmd(i)%clip) /= bits32(b%cmd(i)%clip)) .or. a%cmd(i)%tex_data /= b%cmd(i)%tex_data .or. &
          a%cmd(i)%tex_id /= b%cmd(i)%tex_id .or. a%cmd(i)%vtx_offset /= b%cmd(i)%vtx_offset .or. &
          a%cmd(i)%idx_offset /= b%cmd(i)%idx_offset .or. a%cmd(i)%elem_count /= b%cmd(i)%elem_count .or. &
          a%cmd(i)%callback /= b%cmd(i)%callback .or. a%cmd(i)%cb_data /= b%cmd(i)%cb_data .or. &
          a%cmd(i)%cb_size /= b%cmd(i)%cb_size .or. a%cmd(i)%cb_offset /= b%cmd(i)%cb_offset) then
         write(output_unit, '(A,I0,A,A,A,I0,A)') 'frame ', k, ': ', name, ' command ', i, ' differs'
         write(output_unit, '(A,4(1X,G0.9),5(1X,I0))') '  C++    ', a%cmd(i)%clip, a%cmd(i)%tex_id, &
            a%cmd(i)%vtx_offset, a%cmd(i)%idx_offset, a%cmd(i)%elem_count, merge(1, 0, a%cmd(i)%callback /= 0)
         write(output_unit, '(A,4(1X,G0.9),5(1X,I0))') '  Fortran', b%cmd(i)%clip, b%cmd(i)%tex_id, &
            b%cmd(i)%vtx_offset, b%cmd(i)%idx_offset, b%cmd(i)%elem_count, merge(1, 0, b%cmd(i)%callback /= 0)
         return
      endif
   enddo
   nvtx_cmp = nvtx_cmp + size(a%vtx, kind=int64)
   ok = .true.
   endfunction lists_equal

   function exercised() result(ok)
   !< The C++ run went where the scenario means to go (so that equal runs compare something): each button clicked
   !< and released on A, a double click, a drag, the wheels, each modifier, B held out of it and released there, the
   !< invisible button clicked, the mouse invalid once, C clicked with the right button, the three lists drawn, the
   !< extents found, callbacks on every list (the images' samplers).
   logical        :: ok   !< Exercised.
   integer(int32) :: k, n !< Frame, list.
   logical        :: seen(17) !< What was seen.

   seen = .false.
   do k = 1_int32, NF
      associate(ea => run(k, 1)%ev(1), eb => run(k, 1)%ev(2), ec => run(k, 1)%ev(3))
         seen(1) = seen(1) .or. (ea%clicked(1) == 1 .and. ea%ctrl == 1)
         seen(2) = seen(2) .or. (ea%clicked(2) == 1 .and. ea%shift == 1)
         seen(3) = seen(3) .or. ea%clicked(3) == 1
         seen(4) = seen(4) .or. ea%double_clicked(1) == 1
         seen(5) = seen(5) .or. (ea%down(1) == 1 .and. ea%drag(1) /= 0.0_c_double .and. ea%delta(1) /= 0.0_c_double)
         seen(6) = seen(6) .or. (ea%released(1) == 1 .and. ea%drag(1) /= 0.0_c_double)
         seen(7) = seen(7) .or. (ea%wheel /= 0.0_c_double .and. ea%wheel_h /= 0.0_c_double)
         seen(8) = seen(8) .or. (eb%active == 1 .and. eb%hovered == 0 .and. eb%alt == 1 .and. eb%super == 1 .and. &
                                 eb%mouse(2) > eb%size(2))
         seen(9) = seen(9) .or. (eb%released(1) == 1 .and. eb%hovered == 0)
         seen(10) = seen(10) .or. ec%released(2) == 1
         seen(11) = seen(11) .or. run(k, 1)%pressed == 1
         seen(12) = seen(12) .or. (ea%mouse(1) == 0.0_c_double .and. ea%mouse(2) == 0.0_c_double)
         seen(13) = seen(13) .or. all(run(k, 1)%ext_found == 1)
      endassociate
      seen(14) = seen(14) .or. all(run(k, 1)%st(1:run(k, 1)%nst) == 0_c_int)
      do n = 1_int32, 3_int32
         if (any(run(k, 1)%lists(n)%cmd%callback /= 0_c_intptr_t)) seen(14_int32 + n) = .true.
      enddo
   enddo
   ok = all(seen)
   if (.not. ok) write(output_unit, '(A,*(L2))') 'scenario not exercised as meant:', seen
   endfunction exercised

   subroutine after_context(side, st, msg)
   !< Each entry point without a context, through one side: statuses and messages.
   integer(int32),   intent(in)  :: side   !< Side.
   integer(c_int),   intent(out) :: st(5)  !< Statuses.
   character(len=*), intent(out) :: msg(5) !< Messages.
   type(fig_canvas_event)        :: ev     !< Event.
   integer(c_int)                :: p, fnd, nv !< Pressed, found, vertices.
   real(c_float)                 :: rect(4) !< Extent.
   real(c_double)                :: cx, cy  !< Cursor.

   rect = -1.0_c_float
   if (side == 1_int32) then
      st(1) = fig_canvas('x', 1_c_int, 10.0_c_double, 10.0_c_double, 0_c_long_long, ev)
      msg(1) = figure_last_error()
      st(2) = fig_draw(1_c_int, 1_c_int, [1.0_c_double, 2.0_c_double], [1.0_c_double, 2.0_c_double], 2_c_int, &
                       [1.0_c_double, 1.0_c_double, 1.0_c_double, 1.0_c_double], 1.0_c_double, 0.0_c_double, 0_c_int, &
                       '', 0_c_int, 0_c_long_long)
      msg(2) = figure_last_error()
      st(3) = fig_invisible_button('x', 1_c_int, 10.0_c_double, 10.0_c_double, p)
      msg(3) = figure_last_error()
      st(4) = fig_drawn_extent_layer([1.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float], 1_c_int, rect, fnd, nv)
      msg(4) = figure_last_error()
      call fig_cursor_screen_pos(cx, cy)
   else
      st(1) = cv_canvas('x', 10.0_c_double, 10.0_c_double, 0_c_long_long, ev)
      msg(1) = figure_last_error()
      st(2) = cv_draw(1_c_int, 1_c_int, [1.0_c_double, 2.0_c_double], [1.0_c_double, 2.0_c_double], 2_c_int, &
                      [1.0_c_double, 1.0_c_double, 1.0_c_double, 1.0_c_double], 1.0_c_double, 0.0_c_double, 0_c_int, &
                      '', 0_c_long_long)
      msg(2) = figure_last_error()
      st(3) = cv_invisible_button('x', 10.0_c_double, 10.0_c_double, p)
      msg(3) = figure_last_error()
      st(4) = cv_drawn_extent_layer([1.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float], 1_c_int, rect, fnd, nv)
      msg(4) = figure_last_error()
      call cv_cursor_screen_pos(cx, cy)
   endif
   st(5) = merge(0_c_int, 1_c_int, cx == 0.0_c_double .and. cy == 0.0_c_double .and. p == 0_c_int .and. &
                 fnd == 0_c_int .and. nv == 0_c_int .and. all(rect == -1.0_c_float))
   msg(5) = ''
   endsubroutine after_context

   pure function bits32(v) result(b)
   !< Single precision values as their bits.
   real(c_float), intent(in) :: v(:)       !< Values.
   integer(int32)            :: b(size(v)) !< Bits.

   b = transfer(v, 0_int32, size(v))
   endfunction bits32

   pure function bits64(v) result(b)
   !< Double precision values as their bits.
   real(c_double), intent(in) :: v(:)       !< Values.
   integer(int64)             :: b(size(v)) !< Bits.

   b = transfer(v, 0_int64, size(v))
   endfunction bits64

   pure function byte(v) result(b)
   !< 0-255 as a signed byte.
   integer, intent(in) :: v !< Value.
   integer(int8)       :: b !< Byte.

   b = int(merge(v - 256, v, v > 127), int8)
   endfunction byte
endprogram figure_test_canvas_paths
