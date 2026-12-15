!< figure_test_canvas_paths, the canvas on the Fortran path (figure_canvas_layer), checked against recorded values.
program figure_test_canvas_paths
!< figure_test_canvas_paths, the canvas on the Fortran path (figure_canvas_layer), checked against recorded values.
!<
!< szaghi/figure#15 G3, the canvas's seam (src/paths/fortran/canvas/), and P27 (K12). Once a side-by-side test of the
!< seam's `cv_*` against native/figure_canvas.cpp's `fig_*` over Dear ImGui, to the bit; since K12 the Fortran
!< implementation runs alone and its values are checked against those recorded from it where it equalled the C++
!< (figure_test_expect, src/tests/data/sbs). One headless program runs the same scripted scenario of NF frames three
!< times through the seam, SETTLE frames apart (the mouse away, the buttons and keys up), as the side-by-side test ran
!< it (a warm-up, the C++'s run, the Fortran's: the glyphs baked, the IDs seen, the time as it was); the last run is
!< checked frame by frame (labels `f<frame> ...`):
!<
!< - every canvas event (three canvases: one 200 x 120 with a texture drawn over it, one of the space left minus 20
!<   pixels, one of all the space left), with synthetic input: hover, the wheels, a left drag with Ctrl held, right
!<   and middle clicks with Shift, a single and a double click, a drag that leaves the canvas with Alt and Super held,
!<   the wheel turned outside it, the mouse away and invalid: flags, and the positions to the bit;
!< - an invisible button of the space left (clicked), the cursor before and after the items, every call's status;
!< - every primitive on the window, foreground and background layers (segments, rectangles, circles, polylines open
!<   and closed, polygons outlined and filled, one of 80 points, a polyline of 300, a text, an image tinted), on odd
!<   frames under a style Alpha of 0.5: the frame's draw data (`expect_drawdata`: per list its sizes and digests of
!<   vertices, indices and commands), taken after the frame's Render;
!< - the drawn extents of three colours on each layer (`test_drawn_extent`'s query).
!<
!< After the context is gone (`app%destroy`), each entry point's status and message. The test also checks that the
!< scenario does what it means to (each button, the drag, the wheels, the modifiers, ... seen).
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int, c_long_long
use, intrinsic :: iso_fortran_env, only : int8, int32, real64, output_unit
use figure, only : app_object, figure_last_error, ig_begin, ig_end, ig_set_next_window, ig_push_style_var, &
                   ig_pop_style_var, texture_object, ImGuiWindowFlags_NoDecoration
use figure_testing, only : test_key, test_mouse_button, test_mouse_move, test_wheel
use figure_c_native, only : fig_canvas_event
use figure_canvas_layer, only : cv_canvas, cv_cursor_screen_pos, cv_draw, cv_drawn_extent_layer, cv_invisible_button
use figure_core_render, only : core_render_frame
use figure_render, only : RENDER_DRAW, render_frame
use figure_core_state, only : cs_ctx
use figure_test_b_ui, only : b_ui_linux_keys
use figure_test_expect, only : expect, expect_done, expect_drawdata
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
endtype frame_rec

type(app_object)     :: app            !< Application.
type(texture_object) :: tex            !< An image.
integer(c_long_long) :: tex_id         !< Its id.
integer(int8)        :: pixels(4, 4, 3) !< Its pixels.
type(frame_rec)      :: run(NF)        !< The checked run.
type(frame_rec)      :: other(NF)      !< The runs before it (not checked).
type(render_frame)   :: drawn          !< A frame's draw data.
integer(int32)       :: pending = 0_int32 !< The frame of the checked run the next `next_frame` renders (0: none).
logical              :: callbacks(NF)  !< A frame's draw data hold samplers' callbacks on 3 lists or more.
real(real64)         :: ax(7), ay(7)   !< An arrow (a concave polygon).
real(real64)         :: sx(80), sy(80) !< A star of 40 branches (80 points, concave).
real(real64)         :: lx(300), ly(300) !< A long polyline.
logical              :: exercised_ok   !< The scenario exercised.
integer(int32)       :: i, j, f        !< Counters.
integer(c_int)       :: dead_st(5)     !< Statuses after the context.
character(len=96)    :: dead_msg(5)    !< Messages after the context.
character(len=8)     :: fk             !< A frame's label prefix.

call app%init_headless(W, H)
if (.not. allocated(cs_ctx)) error stop 'figure_test_canvas_paths: the application has no context'
call b_ui_linux_keys(cs_ctx) ! the recordings' (Linux) keyboard, on every platform: figure_test_b_ui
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
associate(r => texture_ref(tex))
   tex_id = r%TexID
endassociate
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

callbacks = .false.
call scenario(other, .false.)  ! the warm-up (once Dear ImGui's, through the C++)
call settle_frames()
call scenario(other, .false.)  ! once the C++'s run
call settle_frames()
call scenario(run, .true.)     ! the checked run
call settle_frames()

do f = 1_int32, NF
   write(fk, '(A,I0,A)') 'f', f, ' '
   call record_frame(trim(fk) // ' ', run(f))
enddo
exercised_ok = exercised()
call tex%destroy()
call app%destroy()
call after_context(dead_st, dead_msg)
do i = 1_int32, 5_int32
   write(fk, '(I0)') i
   call expect('after the context: call ' // trim(fk) // ' status', int(dead_st(i), int32))
   call expect('after the context: call ' // trim(fk) // ' message', trim(dead_msg(i)))
enddo
write(output_unit, '(A,L1)') 'figure_test_canvas_paths: scenario exercised ', exercised_ok
if (.not. exercised_ok) error stop 'figure_test_canvas_paths: the scenario was not exercised as meant'
call expect_done()

contains
   subroutine scenario(rec, checked)
   !< The scenario's frames, recorded; the checked run's draw data checked after each frame's Render.
   type(frame_rec), intent(inout) :: rec(:)  !< Records.
   logical,         intent(in)    :: checked !< The checked run.
   integer(int32)                 :: k       !< Frame.

   do k = 1_int32, NF
      call input(k)
      call advance()
      if (checked) pending = k
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('canvas paths', flags=ImGuiWindowFlags_NoDecoration)) call frame(k, rec(k))
      call ig_end()
   enddo
   endsubroutine scenario

   subroutine settle_frames()
   !< Frames apart: the mouse away, nothing held.
   integer(int32) :: k !< Frame.

   call test_mouse_move(-100.0_real64, -100.0_real64)
   do k = 1_int32, SETTLE
      call advance()
   enddo
   endsubroutine settle_frames

   subroutine advance()
   !< The next frame; the draw data of the checked run's frame it rendered checked.
   integer(int32)    :: l  !< List.
   integer(int32)    :: nl !< Lists with a sampler's callback.
   character(len=12) :: fp !< Label prefix.

   if (.not. app%next_frame()) error stop 'figure_test_canvas_paths: next_frame returned false headless'
   if (pending <= 0_int32) return
   call core_render_frame(drawn)
   write(fp, '(A,I0)') 'f', pending
   call expect_drawdata(trim(fp) // ' frame', drawn)
   nl = 0_int32
   do l = 1_int32, drawn%nlists
      if (any(drawn%lists(l)%kind(1:drawn%lists(l)%ncmd) /= RENDER_DRAW)) nl = nl + 1_int32
   enddo
   callbacks(pending) = nl >= 3_int32
   pending = 0_int32
   endsubroutine advance

   subroutine record_frame(p, r)
   !< A frame's values checked (labels `f<frame> ...`).
   character(len=*), intent(in) :: p !< Label prefix.
   type(frame_rec),  intent(in) :: r !< Record.
   integer(int32)               :: e !< Canvas.
   character(len=1)             :: c !< Its number.

   do e = 1_int32, 3_int32
      write(c, '(I1)') e
      associate(v => r%ev(e))
         call expect(p // 'canvas ' // c // ' flags', int([v%hovered, v%active, v%clicked, v%double_clicked, v%down, &
                                                          v%released, v%ctrl, v%shift, v%alt, v%super], int32))
         call expect(p // 'canvas ' // c // ' positions', real([v%mouse, v%drag, v%delta, v%wheel, v%wheel_h, &
                                                                v%origin, v%size], real64))
      endassociate
   enddo
   call expect(p // 'statuses', int(r%st(1:min(r%nst, NST)), int32))
   call expect(p // 'invisible button', int(r%pressed, int32))
   call expect(p // 'cursor', real(r%cursor, real64))
   call expect(p // 'extents: rect', reshape(r%ext_rect, [4 * NEXT]))
   call expect(p // 'extents: found', int(r%ext_found, int32))
   call expect(p // 'extents: vertices', int(r%ext_nv, int32))
   endsubroutine record_frame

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

   subroutine frame(k, r)
   !< A frame's items, primitives and queries, recorded.
   integer(int32),  intent(in)    :: k    !< Frame.
   type(frame_rec), intent(inout) :: r    !< Record.
   real(real64)                   :: d    !< The primitives' offset this frame.
   integer(c_int)                 :: l    !< Layer.
   integer(int32)                 :: q    !< Query.

   r%nst = 0_int32
   call cv_cursor_screen_pos(r%cursor(1), r%cursor(2))
   call canvas('cva', 200.0_c_double, 120.0_c_double, tex_id, 1_int32, r)
   call canvas('cvb', -20.0_c_double, 80.0_c_double, 0_c_long_long, 2_int32, r)
   call keep(r, cv_invisible_button('ib', 0.0_c_double, 30.0_c_double, r%pressed))
   call cv_cursor_screen_pos(r%cursor(3), r%cursor(4))
   call canvas('cvc', 0.0_c_double, 0.0_c_double, 0_c_long_long, 3_int32, r)
   d = real(3_int32 * k, real64)
   if (mod(k, 2_int32) == 1_int32) call ig_push_style_var('Alpha', 0.5_real64)
   do l = 1_c_int, 3_c_int
      call prim(1_c_int, l, [20.0_real64 + d, 300.0_real64], [260.0_real64, 280.0_real64 + d], RED, r)
      call prim(1_c_int, l, [25.0_real64, 310.5_real64], [300.0_real64 - d, 250.25_real64], BLUE, r, t=2.5_real64)
      call prim(2_c_int, l, [330.0_real64 + d, 250.0_real64], [260.0_real64, 300.0_real64], GREEN, r, t=2.0_real64)
      call prim(2_c_int, l, [340.0_real64, 380.5_real64 + d], [310.0_real64, 350.0_real64], RED, r, filled=.true.)
      call prim(3_c_int, l, [500.0_real64 + d], [280.0_real64], BLUE, r, t=1.5_real64, radius=20.0_real64)
      call prim(3_c_int, l, [560.0_real64], [300.0_real64 - d], GREEN, r, radius=14.5_real64, filled=.true.)
      call prim(3_c_int, l, [600.0_real64], [300.0_real64], RED, r, radius=0.0_real64)
      call prim(4_c_int, l, [30.0_real64, 60.0_real64 + d, 90.0_real64, 120.0_real64, 150.0_real64], &
                [360.0_real64, 380.0_real64, 355.0_real64 + d, 390.0_real64, 362.0_real64], BLUE, r, t=3.0_real64)
      call prim(4_c_int, l, [170.0_real64, 220.0_real64, 195.0_real64 + d], &
                [360.0_real64, 360.0_real64, 395.0_real64], RED, r, t=1.5_real64, filled=.true.)
      call prim(5_c_int, l, ax + 220.0_real64, ay + 340.0_real64 + d, GREEN, r, t=2.0_real64)
      call prim(5_c_int, l, ax + 300.0_real64 + d, ay + 340.0_real64, BLUE, r, filled=.true.)
      call prim(5_c_int, l, sx, sy, RED, r, filled=.true.)
      call prim(6_c_int, l, [400.0_real64 + d], [440.0_real64], GREEN, r, text='canvas: 1.5e+03')
      call prim(7_c_int, l, [620.0_real64, 560.0_real64 + d], [470.0_real64, 430.0_real64], TINT, r, image=.true.)
   enddo
   call prim(4_c_int, 1_c_int, lx, ly + d, GREEN, r, t=1.25_real64)
   if (mod(k, 2_int32) == 1_int32) call ig_pop_style_var()
   q = 0_int32
   do l = 1_c_int, 3_c_int
      call extent(RED, l, r, q)
      call extent(BLUE, l, r, q)
      call extent([GREEN, 1.0_real64], l, r, q)
   enddo
   endsubroutine frame

   subroutine keep(r, s)
   !< A status kept.
   type(frame_rec), intent(inout) :: r !< Record.
   integer(c_int),  intent(in)    :: s !< Status.

   r%nst = r%nst + 1_int32
   if (r%nst <= NST) r%st(r%nst) = s
   endsubroutine keep

   subroutine canvas(id, wd, ht, texture, e, r)
   !< A canvas, its event kept as the record's `e`-th.
   character(len=*),     intent(in)    :: id      !< Id.
   real(c_double),       intent(in)    :: wd, ht  !< Size.
   integer(c_long_long), intent(in)    :: texture !< Texture (0: none).
   integer(int32),       intent(in)    :: e       !< Which canvas.
   type(frame_rec),      intent(inout) :: r       !< Record.
   type(fig_canvas_event)              :: ev      !< Event.

   call keep(r, cv_canvas(id, wd, ht, texture, ev))
   r%ev(e) = ev
   endsubroutine canvas

   subroutine prim(kind, layer, x, y, col, r, t, radius, filled, text, image)
   !< A primitive, with figure_canvas's defaults (thickness 1, radius 0, not filled, alpha 1).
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
   if (present(image)) tx = tex_id
   if (present(text)) then
      call keep(r, cv_draw(kind, layer, x, y, size(x, kind=c_int), rgba, th, rr, fl, text, tx))
   else
      call keep(r, cv_draw(kind, layer, x, y, size(x, kind=c_int), rgba, th, rr, fl, '', tx))
   endif
   endsubroutine prim

   subroutine extent(col, layer, r, q)
   !< A drawn extent query.
   real(real64),    intent(in)    :: col(4) !< Colour.
   integer(c_int),  intent(in)    :: layer  !< Layer.
   type(frame_rec), intent(inout) :: r      !< Record.
   integer(int32),  intent(inout) :: q      !< Query.
   real(c_float)                  :: c(4)   !< Colour, C kind.

   q = q + 1_int32
   c = real(col, c_float)
   call keep(r, cv_drawn_extent_layer(c, layer, r%ext_rect(:, q), r%ext_found(q), r%ext_nv(q)))
   endsubroutine extent

   function exercised() result(ok)
   !< The checked run went where the scenario means to go (so that its values check something): each button clicked
   !< and released on A, a double click, a drag, the wheels, each modifier, B held out of it and released there, the
   !< invisible button clicked, the mouse invalid once, C clicked with the right button, the extents found, a frame
   !< with every status FIG_OK, callbacks on three lists (the images' samplers).
   logical        :: ok   !< Exercised.
   integer(int32) :: k    !< Frame.
   logical        :: seen(15) !< What was seen.

   seen = .false.
   do k = 1_int32, NF
      associate(ea => run(k)%ev(1), eb => run(k)%ev(2), ec => run(k)%ev(3))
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
         seen(11) = seen(11) .or. run(k)%pressed == 1
         seen(12) = seen(12) .or. (ea%mouse(1) == 0.0_c_double .and. ea%mouse(2) == 0.0_c_double)
         seen(13) = seen(13) .or. all(run(k)%ext_found == 1)
      endassociate
      seen(14) = seen(14) .or. all(run(k)%st(1:run(k)%nst) == 0_c_int)
      seen(15) = seen(15) .or. callbacks(k)
   enddo
   ok = all(seen)
   if (.not. ok) write(output_unit, '(A,*(L2))') 'scenario not exercised as meant:', seen
   endfunction exercised

   subroutine after_context(st, msg)
   !< Each entry point without a context: statuses and messages.
   integer(c_int),   intent(out) :: st(5)  !< Statuses.
   character(len=*), intent(out) :: msg(5) !< Messages.
   type(fig_canvas_event)        :: ev     !< Event.
   integer(c_int)                :: p, fnd, nv !< Pressed, found, vertices.
   real(c_float)                 :: rect(4) !< Extent.
   real(c_double)                :: cx, cy  !< Cursor.

   rect = -1.0_c_float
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
   st(5) = merge(0_c_int, 1_c_int, cx == 0.0_c_double .and. cy == 0.0_c_double .and. p == 0_c_int .and. &
                 fnd == 0_c_int .and. nv == 0_c_int .and. all(rect == -1.0_c_float))
   msg(5) = ''
   endsubroutine after_context

   pure function byte(v) result(b)
   !< 0-255 as a signed byte.
   integer, intent(in) :: v !< Value.
   integer(int8)       :: b !< Byte.

   b = int(merge(v - 256, v, v > 127), int8)
   endfunction byte
endprogram figure_test_canvas_paths
