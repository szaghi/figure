!< figure_test_core, an item and primitives drawn through figure_core, checked against values recorded, headless.
program figure_test_core
!< figure_test_core, an item and primitives drawn through figure_core, checked against values recorded, headless.
!<
!< szaghi/figure#15 P8's gate, P27 (K12): figure_core's items and primitives, checked against the values recorded where
!< they equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs; the side-by-side test drew the same scene by Dear
!< ImGui's ImDrawList on alternate frames and compared). One scene in one window: a button (`ig_button` on three frames,
!< then rebuilt from its items' calls, `core_item_size`, `core_item_add`, `core_button_behavior`, the style read
!< through the core, its frame and label drawn by `core_draw_*`), and the primitives by `core_draw_*`: filled rectangles
!< on whole pixels and between them, one thinner than a pixel, lines 1, 2.5 and 6 pixels thick at several angles,
!< filled triangles (a sharp corner beveled), a convex polygon, a rounded rectangle, an outline, a circle, a polyline, a
!< text. The capture of the sixth frame is checked as a picture (`scene: core`, |d| <= 2).
!<
!< Then behaviour: the core button under a click is hovered, held on the press, pressed once on the release; its ID and
!< two colours packed by `core_color` checked against the recording (`button id`, `core_color`).
!<
!< Then the textured quads and the batch interface (szaghi/figure#16 S2), checked as draw data, to the bit: in a window
!< of their own, 20000 quads one by one (`core_draw_quad_uv`), a text, then 30000 quads in runs as ImPlot's
!< `RenderPrimitivesEx` makes them, one in seven culled (`core_prim_reserve`, `dl_put_quad_uv` into `core_prim_list()`,
!< `core_prim_unreserve`, the runs sized by `core_prim_vtx_current`), then a run whose last reservation opens a draw
!< command and keeps two quads only (the rest culled): the window's list in the frame's draw data, its numbers of
!< vertices, indices and commands and the digests (64-bit FNV-1a) of its vertices' bits, its indices and its commands'
!< vertex and index offsets and counts (`quads: counts`, `quads: digests`), past 65535 vertices.
!< The capture is `figure_test_core.core.png.tmp`, removed at the end (FIGURE_TEST_KEEP=1 keeps it).
! oracle: click
use, intrinsic :: iso_c_binding, only : c_float, c_int32_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64, output_unit
use figure, only : app_object, figure_last_error, ig_begin, ig_button, ig_end, ig_set_next_window, &
                   ImGuiWindowFlags_NoDecoration, FIG_OK
use figure_cimgui_enums, only : ImGuiCol_Button, ImGuiCol_ButtonActive, ImGuiCol_ButtonHovered, ImGuiCol_Text
use figure_core, only : core_button_behavior, core_color, core_cursor_screen_pos, core_draw_begin, core_draw_circle,     &
                        core_draw_convex_poly_filled, core_draw_end, core_draw_line, core_draw_polyline, core_draw_rect, &
                        core_draw_rect_filled, core_draw_text, core_draw_triangle_filled, core_get_id, core_item_add,     &
                        core_item_size, core_style_color, core_style_var, core_text_size
use figure_core, only : core_draw_quad_uv, core_prim_list, core_prim_reserve, core_prim_unreserve, core_prim_vtx_current, &
                        core_white_pixel
use figure_core_state, only : cs_frame
use figure_drawlist, only : draw_list, dl_put_quad_uv
use figure_test_expect, only : expect, expect_done, expect_picture
use figure_testing, only : test_capture, test_click, test_mouse_move
use figure_texture, only : fig_read_image

implicit none
character(len=*), parameter :: NEW_SHOT = 'figure_test_core.core.png.tmp'  !< The scene through figure_core.
character(len=*), parameter :: LABEL = 'Press me##core'                    !< The button's label.
integer(int32),   parameter :: W = 400_int32                               !< Display width [pixels].
integer(int32),   parameter :: H = 300_int32                               !< Display height [pixels].
type(app_object)            :: app                                         !< Application.
logical                     :: test_passed(6)                              !< Per-check outcome.
logical                     :: ok_e                                        !< The recorded checks passed.
integer(int32)              :: s2, s                                       !< Statuses.
integer(int32)              :: f                                           !< Frame.
logical                     :: pressed, hovered, held                      !< The core button, this frame.
logical                     :: clicked                                     !< `ig_button` (never clicked here).
integer(int32)              :: n_pressed                                   !< Frames it was pressed.
logical                     :: seen_hovered, seen_held                     !< ... hovered, held, on some frame.
real(real64)                :: bx0, by0, bx1, by1                          !< Its rectangle.
integer(int32)              :: id_core                                     !< Its ID.
character(len=16)           :: keep                                        !< FIGURE_TEST_KEEP.
integer(int8),  allocatable :: rgba(:,:,:)                                 !< The capture.
integer(int32), allocatable :: new_vtx(:), new_idx(:), new_cmd(:)          !< The quads' window: vertices' bits,
                                                                           !< indices, commands (offsets and counts).

call app%init_headless(W, H)
s2 = -1_int32
call test_mouse_move(-100.0_real64, -100.0_real64) ! nothing hovered
do f = 1_int32, 6_int32
   if (.not. app%next_frame()) error stop 'figure_test_core: next_frame returned false in headless mode'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('core', flags=ImGuiWindowFlags_NoDecoration)) then
      if (f <= 3_int32) then
         clicked = ig_button(LABEL)
         call core_draw_begin()
         call primitives()
         call core_draw_end()
      else
         call scene_core(pressed, hovered, held)
      endif
   endif
   call ig_end()
   if (f == 6_int32) call test_capture(NEW_SHOT, s2)
enddo
if (.not. app%next_frame()) error stop 'figure_test_core: next_frame returned false in headless mode' ! writes the capture
test_passed(1) = s2 == FIG_OK
if (test_passed(1)) then
   call fig_read_image(NEW_SHOT, rgba, s)
   test_passed(1) = s == FIG_OK
endif
if (test_passed(1)) then
   call expect_picture('scene: core', reshape(rgba, [size(rgba)]), size(rgba, 2, kind=int32), &
                       size(rgba, 3, kind=int32), channels=4_int32)
else
   write(output_unit, '(A,I0,2A)') 'picture: status ', s2, ': ', figure_last_error()
endif

! behaviour: the core button clicked
n_pressed = 0_int32
seen_hovered = .false.
seen_held = .false.
id_core = 0_int32
call test_click(0.5_real64 * (bx0 + bx1), 0.5_real64 * (by0 + by1))
do f = 1_int32, 6_int32
   if (.not. app%next_frame()) error stop 'figure_test_core: next_frame returned false in headless mode'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('core', flags=ImGuiWindowFlags_NoDecoration)) then
      call scene_core(pressed, hovered, held)
      id_core = core_get_id(LABEL)
      if (pressed) n_pressed = n_pressed + 1_int32
      seen_hovered = seen_hovered .or. hovered
      seen_held = seen_held .or. (held .and. hovered)
   endif
   call ig_end()
enddo
test_passed(2) = n_pressed == 1_int32
test_passed(3) = seen_hovered .and. seen_held
test_passed(4) = id_core /= 0_int32
test_passed(5) = .true.
call expect('behaviour: frames pressed', n_pressed)
call expect('behaviour: hovered, held', [seen_hovered, seen_held])
call expect('button id', id_core)
call expect('core_color', [core_color(0.2_real64, 0.4_real64, 0.6_real64, 0.8_real64), &
                           core_color(1.5_real64, -0.5_real64, 0.5_real64, 1.0_real64)])
if (.not. all(test_passed(2:4))) write(output_unit, '(A,I0,2L2,1X,I0)') 'behaviour: pressed ', n_pressed, &
                                                                       seen_hovered, seen_held, id_core

! the quads and the batch interface, as draw data
do f = 1_int32, 3_int32
   if (.not. app%next_frame()) error stop 'figure_test_core: next_frame returned false in headless mode'
   call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('quads', flags=ImGuiWindowFlags_NoDecoration)) call quads_core()
   call ig_end()
enddo
if (.not. app%next_frame()) error stop 'figure_test_core: next_frame returned false in headless mode' ! renders frame 3
call snapshot(new_vtx, new_idx, new_cmd)
test_passed(6) = size(new_vtx) > 5 * 65536
call expect_quads(new_vtx, new_idx, new_cmd)
if (.not. test_passed(6)) write(output_unit, '(A,3(1X,I0))') 'quads: vertices, indices, commands', &
                             size(new_vtx) / 5, size(new_idx), size(new_cmd) / 3
call app%destroy()
call get_environment_variable('FIGURE_TEST_KEEP', keep)
if (len_trim(keep) == 0) call remove_files()

call expect_done(ok_e)
write(output_unit, '(A,*(L2))') 'figure_test_core checks:', test_passed, ok_e
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed) .and. ok_e
if (.not. (all(test_passed) .and. ok_e)) error stop 1

contains
   subroutine scene_core(pressed, hovered, held)
   !< The scene through figure_core: the button from its items' calls, then the primitives.
   logical, intent(out) :: pressed, hovered, held !< The button.
   real(real64)         :: pad(2), rounding(2), align(2), border(2) !< Style.
   integer(int32)       :: n                       !< Values read.
   integer(int32)       :: id                      !< Button's ID.
   integer(int32)       :: col                     !< Its colour.
   real(real64)         :: tw, th                  !< Label's size.
   real(c_float)        :: px, py, sx, sy, x, y    !< Position, size, the label's position: in C float, as ButtonEx.

   ! the button, as Dear ImGui's ButtonEx builds it
   pressed = .false.
   hovered = .false.
   held = .false.
   call core_style_var('FramePadding', pad, n)
   call core_style_var('FrameRounding', rounding, n)
   call core_style_var('ButtonTextAlign', align, n)
   call core_style_var('FrameBorderSize', border, n)
   id = core_get_id(LABEL)
   call core_text_size(LABEL, tw, th, hide_after_hash=.true.)
   call core_cursor_screen_pos(bx0, by0)
   px = real(bx0, c_float)
   py = real(by0, c_float)
   sx = real(tw, c_float) + real(pad(1), c_float) * 2.0_c_float
   sy = real(th, c_float) + real(pad(2), c_float) * 2.0_c_float
   bx1 = real(px + sx, real64)
   by1 = real(py + sy, real64)
   call core_item_size(bx1 - bx0, by1 - by0, pad(2))
   call core_draw_begin()
   if (core_item_add(bx0, by0, bx1, by1, id)) then
      pressed = core_button_behavior(bx0, by0, bx1, by1, id, hovered, held)
      if (held .and. hovered) then
         col = core_style_color(ImGuiCol_ButtonActive)
      elseif (hovered) then
         col = core_style_color(ImGuiCol_ButtonHovered)
      else
         col = core_style_color(ImGuiCol_Button)
      endif
      call core_draw_rect_filled(bx0, by0, bx1, by1, col, rounding(1))
      if (border(1) > 0.0_real64) error stop 'figure_test_core: a frame border is not drawn by this test'
      x = px + real(pad(1), c_float) ! RenderTextClippedEx: the text's block aligned in the frame less its padding
      y = py + real(pad(2), c_float)
      x = max(x, x + ((real(bx1, c_float) - real(pad(1), c_float)) - x - real(tw, c_float)) * real(align(1), c_float))
      y = max(y, y + ((real(by1, c_float) - real(pad(2), c_float)) - y - real(th, c_float)) * real(align(2), c_float))
      call core_draw_text(real(x, real64), real(y, real64), core_style_color(ImGuiCol_Text), LABEL(1:index(LABEL, '##') - 1))
   endif
   call primitives()
   call core_draw_end()
   endsubroutine scene_core

   subroutine primitives()
   !< The scene's primitives (between `core_draw_begin` and `core_draw_end`).

   call core_draw_rect_filled(20d0, 60d0, 120d0, 100d0, core_color(0.9d0, 0.3d0, 0.2d0, 1.0d0))
   call core_draw_rect_filled(f4(130.3), f4(60.6), f4(200.7), f4(99.2), core_color(0.2d0, 0.8d0, 0.3d0, 0.8d0))
   call core_draw_rect_filled(210d0, 60d0, f4(210.4), 100d0, core_color(1.0d0, 1.0d0, 0.2d0, 1.0d0))
   call core_draw_rect_filled(300d0, 60d0, 380d0, 100d0, core_color(0.3d0, 0.5d0, 0.9d0, 1.0d0), rounding=8.0_real64)
   call core_draw_rect(220d0, 60d0, 290d0, 100d0, core_color(0.9d0, 0.9d0, 0.9d0, 1.0d0))
   call core_draw_line(20d0, 120d0, 180d0, 170d0, core_color(1.0d0, 1.0d0, 1.0d0, 1.0d0))
   call core_draw_line(20d0, 180d0, 180d0, 150d0, core_color(0.9d0, 0.6d0, 0.1d0, 1.0d0), thickness=2.5_real64)
   call core_draw_line(200d0, 120d0, 380d0, 200d0, core_color(0.5d0, 0.9d0, 0.9d0, 0.7d0), thickness=6.0_real64)
   call core_draw_line(20d0, 205d0, 380d0, 205d0, core_color(0.8d0, 0.8d0, 0.8d0, 1.0d0))
   call core_draw_line(190.5d0, 110d0, 190.5d0, 200d0, core_color(0.8d0, 0.2d0, 0.8d0, 1.0d0), thickness=f4(0.6))
   call core_draw_triangle_filled(220d0, 215d0, 380d0, 235d0, 240d0, 290d0, core_color(0.6d0, 0.2d0, 0.9d0, 1.0d0))
   call core_draw_triangle_filled(20d0, 220d0, 200d0, 232d0, 20d0, 228d0, core_color(0.9d0, 0.9d0, 0.3d0, 1.0d0))
   call core_draw_convex_poly_filled([60d0, 100d0, 110d0, 70d0, 40d0], [240d0, 250d0, 280d0, 295d0, 270d0], &
                                     core_color(0.3d0, 0.9d0, 0.5d0, 0.9d0))
   call core_draw_circle(160d0, 260d0, 25d0, core_color(1.0d0, 0.5d0, 0.5d0, 1.0d0), thickness=2.0_real64)
   call core_draw_polyline([300d0, 330d0, 360d0, 390d0, 395d0], [140d0, 120d0, 160d0, 130d0, 190d0], &
                           core_color(0.9d0, 0.9d0, 0.5d0, 1.0d0), thickness=1.5_real64)
   call core_draw_text(250d0, 15d0, core_color(1.0d0, 1.0d0, 1.0d0, 1.0d0), 'core text')
   endsubroutine primitives

   subroutine quad(k, x, y, col)
   !< The k-th quad of the draw data check: its corners a, b, c, d (a convex quad, not pixel-aligned) and colour.
   integer(int32), intent(in)  :: k          !< Quad.
   real(c_float),  intent(out) :: x(4), y(4) !< Corners [pixels].
   integer(int32), intent(out) :: col        !< Colour.
   real(c_float)               :: x0, y0     !< Its first corner.

   x0 = real(mod(k * 7_int32, 380_int32), c_float) + 0.25_c_float * real(mod(k, 4_int32), c_float)
   y0 = real(mod(k * 13_int32, 280_int32), c_float) + 0.125_c_float * real(mod(k, 8_int32), c_float)
   x = [x0, x0 + 9.5_c_float, x0 + 11.0_c_float, x0 + 0.5_c_float]
   y = [y0, y0 + 1.5_c_float, y0 + 7.75_c_float, y0 + 6.0_c_float]
   col = core_color(real(mod(k, 5_int32), real64) / 4.0_real64, 0.5_real64, real(mod(k, 3_int32), real64) / 2.0_real64, &
                    1.0_real64)
   endsubroutine quad

   subroutine quads_core()
   !< The quads through figure_core: `core_draw_quad_uv`, a text, then the runs through the batch interface.
   integer(int32), parameter  :: N1 = 20000_int32, N2 = 30000_int32 !< Quads one by one, in runs.
   real(c_float)              :: x(4), y(4) !< A quad.
   real(real64)               :: wu, wv     !< White pixel.
   integer(int32)             :: k, col     !< Counter, colour.

   call core_draw_begin()
   call core_white_pixel(wu, wv)
   do k = 1_int32, N1
      call quad(k, x, y, col)
      call core_draw_quad_uv(real(x, real64), real(y, real64), [wu, wu, wu, wu], [wv, wv, wv, wv], col)
   enddo
   call core_draw_text(20d0, 15d0, core_color(1.0d0, 1.0d0, 1.0d0, 1.0d0), 'quads')
   call runs_core(real(wu, c_float), real(wv, c_float), N1, N2, .false.)
   call runs_core(real(wu, c_float), real(wv, c_float), N1 + N2, 0_int32, .true.)
   call core_draw_end()
   endsubroutine quads_core

   subroutine runs_core(wu, wv, first, n, tail)
   !< ImPlot's `RenderPrimitivesEx` of n quads (from quad first + 1) through figure_core's batch interface
   !< (`core_prim_reserve`, `dl_put_quad_uv` into `core_prim_list()`, `core_prim_unreserve`, the runs sized by
   !< `core_prim_vtx_current`): one in seven culled; or (`tail`) as many quads as the open command has room for plus
   !< 100, the 50 before that room's end culled (so the next run finds room for fewer than 64 and opens a new command)
   !< and all but two of the last 100.
   real(c_float),  intent(in) :: wu, wv     !< White pixel.
   integer(int32), intent(in) :: first      !< Quads before.
   integer(int32), intent(in) :: n          !< Quads (not with `tail`).
   logical,        intent(in) :: tail       !< The run that ends in a new, nearly empty command.
   type(draw_list), pointer   :: dl         !< The Fortran list.
   real(c_float)              :: x(4), y(4) !< A quad.
   real(c_float)              :: uu(4), vv(4) !< Its texture coordinates.
   integer(int32)             :: k, col, prims, culled, cnt, j, c1 !< Counters, colour, runs, the room.
   integer(int32)             :: iv, ii, b  !< The write cursor: vertex, index, first vertex in the batch.
   integer(int32)             :: riv, rii, rb !< A reservation's.

   dl => core_prim_list()
   uu = wu
   vv = wv
   c1 = (65535_int32 - core_prim_vtx_current()) / 4_int32
   prims = merge(c1 + 100_int32, n, tail)
   culled = 0_int32
   j = 0_int32
   iv = 0_int32
   ii = 0_int32
   b = 0_int32
   do while (prims > 0_int32)
      cnt = min(prims, (65535_int32 - (core_prim_vtx_current() - culled * 4_int32)) / 4_int32)
      if (cnt >= min(64_int32, prims)) then
         if (culled >= cnt) then
            culled = culled - cnt
         else
            call core_prim_reserve((cnt - culled) * 4_int32, (cnt - culled) * 6_int32, riv, rii, rb)
            if (culled == 0_int32) then ! nothing pending: the cursor at the reservation
               iv = riv
               ii = rii
               b = rb
            endif
            culled = 0_int32
         endif
      else
         if (culled > 0_int32) call core_prim_unreserve(culled * 4_int32, culled * 6_int32)
         culled = 0_int32
         cnt = min(prims, 65535_int32 / 4_int32)
         call core_prim_reserve(cnt * 4_int32, cnt * 6_int32, iv, ii, b)
      endif
      prims = prims - cnt
      do k = j + 1_int32, j + cnt
         if (is_culled(k, tail, c1)) then
            culled = culled + 1_int32
         else
            call quad(first + k, x, y, col)
            call dl_put_quad_uv(dl, iv, ii, b, x, y, uu, vv, int(col, c_int32_t))
            iv = iv + 4_int32
            ii = ii + 6_int32
            b = b + 4_int32
         endif
      enddo
      j = j + cnt
   enddo
   if (culled > 0_int32) call core_prim_unreserve(culled * 4_int32, culled * 6_int32)
   endsubroutine runs_core

   pure function is_culled(k, tail, c1) result(yes)
   !< The runs' culling: one quad in seven; or (`tail`) the 50 before the room's end (c1) and all but two after it.
   integer(int32), intent(in) :: k    !< Quad of the run (1-based).
   logical,        intent(in) :: tail !< The tail run.
   integer(int32), intent(in) :: c1   !< Quads the open command had room for.
   logical                    :: yes  !< Culled.

   if (tail) then
      yes = (k > c1 - 50_int32 .and. k <= c1) .or. k > c1 + 2_int32
   else
      yes = mod(k, 7_int32) == 3_int32
   endif
   endfunction is_culled

   subroutine snapshot(vtx, idx, cmd)
   !< The quads' window's list in the last frame's draw data (figure_core_state's `cs_frame`: its list with the most
   !< vertices): its vertices' bits (five words each), indices, and commands (vertex offset, index offset, element count
   !< each; trailing commands with no element left out).
   integer(int32), allocatable, intent(out) :: vtx(:), idx(:), cmd(:) !< Draw data.
   integer(int32)                           :: l, best, nv, k, nc     !< List, the largest, vertices, counter, commands.

   best = 0_int32
   nv = -1_int32
   do l = 1_int32, cs_frame%nlists
      if (.not. associated(cs_frame%lists(l)%vtx)) cycle
      if (size(cs_frame%lists(l)%vtx, kind=int32) > nv) then
         nv = size(cs_frame%lists(l)%vtx, kind=int32)
         best = l
      endif
   enddo
   if (best == 0_int32) then
      allocate(vtx(0), idx(0), cmd(0))
      return
   endif
   associate(a => cs_frame%lists(best))
   nc = a%ncmd
   do while (nc > 0_int32)
      if (a%count(nc) /= 0_int32) exit
      nc = nc - 1_int32
   enddo
   allocate(vtx(5 * nv), idx(size(a%idx)), cmd(3 * nc))
   do k = 1_int32, nv
      vtx(5 * k - 4) = transfer(a%vtx(k)%x, 0_int32)
      vtx(5 * k - 3) = transfer(a%vtx(k)%y, 0_int32)
      vtx(5 * k - 2) = transfer(a%vtx(k)%u, 0_int32)
      vtx(5 * k - 1) = transfer(a%vtx(k)%v, 0_int32)
      vtx(5 * k) = a%vtx(k)%col
   enddo
   idx = int(a%idx, int32)
   do k = 1_int32, nc
      cmd(3 * k - 2) = a%vtx_offset(k)
      cmd(3 * k - 1) = a%idx_offset(k)
      cmd(3 * k) = a%count(k)
   enddo
   endassociate
   endsubroutine snapshot

   subroutine expect_quads(vtx, idx, cmd)
   !< The quads' draw data checked: their numbers, and the digests of the vertices' words, the indices (16-bit) and the
   !< commands' words.
   integer(int32), intent(in) :: vtx(:), idx(:), cmd(:) !< Draw data.
   integer(int64)             :: hv(2), hi(2), hc(2)    !< Digests.
   integer(int32)             :: k, nc                  !< Counter, commands (trailing ones with no element left out).

   hv = fnv_start()
   hi = fnv_start()
   hc = fnv_start()
   do k = 1_int32, size(vtx, kind=int32)
      call fnv_word(hv, vtx(k))
   enddo
   do k = 1_int32, size(idx, kind=int32)
      call fnv_word(hi, iand(idx(k), 65535_int32))
   enddo
   nc = size(cmd, kind=int32) / 3_int32
   do while (nc > 0_int32)
      if (cmd(3 * nc) /= 0_int32) exit
      nc = nc - 1_int32
   enddo
   do k = 1_int32, 3_int32 * nc
      call fnv_word(hc, cmd(k))
   enddo
   call expect('quads: counts', [size(vtx, kind=int32) / 5_int32, size(idx, kind=int32), nc])
   call expect('quads: digests', 'vtx ' // fnv_hex(hv) // ' idx ' // fnv_hex(hi) // ' cmd ' // fnv_hex(hc))
   endsubroutine expect_quads

   pure function fnv_start() result(h)
   !< FNV-1a's 64-bit offset basis, as two 32-bit halves (high, low) in int64s.
   integer(int64) :: h(2) !< State.

   h = [3421674724_int64, 2216829733_int64] ! 0xCBF29CE4, 0x84222325
   endfunction fnv_start

   pure subroutine fnv_word(h, w)
   !< FNV-1a's step over a 32-bit word: h = (h xor w) * 0x100000001B3 mod 2**64, in 32-bit halves (no overflow).
   integer(int64), intent(inout) :: h(2) !< State (high, low), each in [0, 2**32).
   integer(int32), intent(in)    :: w    !< Word.
   integer(int64), parameter     :: M32 = 4294967295_int64 !< 2**32 - 1.
   integer(int64), parameter     :: P = 435_int64          !< 0x1B3, the prime's low part (its high part: 2**40).
   integer(int64)                :: lo, hi, plo           !< Halves, a product.

   lo = ieor(h(2), iand(int(w, int64), M32))
   hi = h(1)
   plo = lo * P
   hi = iand(hi * P + ishft(plo, -32) + ishft(iand(lo, 16777215_int64), 8), M32)
   h = [hi, iand(plo, M32)]
   endsubroutine fnv_word

   pure function fnv_hex(h) result(s)
   !< A digest as 16 hexadecimal digits.
   integer(int64), intent(in) :: h(2) !< State.
   character(len=16)          :: s    !< Digits.

   write(s, '(Z8.8,Z8.8)') h(1), h(2)
   endfunction fnv_hex

   pure function f4(x) result(v)
   !< A default real as the C float the side-by-side scene passed, widened (the same coordinate both ways).
   real, intent(in) :: x !< Value.
   real(real64)     :: v !< Value.

   v = real(real(x, c_float), real64)
   endfunction f4

   subroutine remove_files()
   !< The capture (the .new.png, .diff.png a mismatch writes are left for inspection).
   integer(int32) :: unit, ios !< Unit, status.

   open(newunit=unit, file=NEW_SHOT, status='old', iostat=ios)
   if (ios == 0) close(unit, status='delete')
   endsubroutine remove_files
endprogram figure_test_core
