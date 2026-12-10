!< figure_ui_atlas_data, the fixed pictures of the font atlas: white pixel and mouse cursors, line and corner textures.
module figure_ui_atlas_data
!< figure_ui_atlas_data, the fixed pictures of the font atlas: white pixel and mouse cursors, line and corner textures.
!<
!< szaghi/figure#15 P17. The texture of Dear ImGui 1.93's font atlas holds, besides the glyphs, three pictures drawn
!< once when their rectangles are packed (imgui_draw.cpp: `ImFontAtlasBuildUpdateTexDataBasic`, `...Lines`,
!< `...Corners`), and texture coordinates recomputed each time the texture is repacked:
!<
!< - the white pixels and the software mouse cursors (`FONT_ATLAS_DEFAULT_TEX_DATA_PIXELS`, 122 by 27 characters, drawn
!<   twice side by side: white where `.`, black where `X`), or a 2 by 2 white block without cursors; `TexUvWhitePixel`
!<   is the centre of the first pixel; each `ImGuiMouseCursor_`'s place (x, y), size (w, h) and hot spot (x, y) in
!<   the picture [pixels] (`CURSOR_DATA`, `FONT_ATLAS_DEFAULT_TEX_CURSOR_DATA`: the wait and progress cursors are the
!<   arrow's, their arc drawn apart);
!< - the anti-aliased lines' rows (33 rows of 0 to 32 opaque pixels, then 13 super-sampled rows of widths 1 to 4),
!<   `TexUvLines` (u0, u1, v, 1/width);
!< - the rounded corners' quarter discs (radii 1 to 16, filled, then stroked 1 to 3 pixels thick), each pixel the
!<   coverage of the tessellated arc Dear ImGui draws (`InitCornerGeometry`, `SampleCornerFillOrStroke`),
!<   `TexUvCorners` (u0, v0, u1, v1).
!<
!< The routines write into a texture's bytes as the atlas holds them (`pixels`, `tex_w` pixels a row, `bpp` 1 for alpha
!< only or 4 for RGBA, rows from the top, 0-based pixel coordinates) and give the coordinates for a texture scale
!< (`uv_scale`, 1 / width and 1 / height). The arithmetic is Dear ImGui's in `real(c_float)`, in its order; the arc's
!< `cosf`, `sinf` and `acosf` are the C library's (bound below), so a corner is the same bytes as Dear ImGui's.
use, intrinsic :: iso_c_binding, only : c_float, c_int8_t
use, intrinsic :: iso_fortran_env, only : int32

implicit none
private
public :: CURSOR_W, CURSOR_H, LINES_WIDTH_MAX, LINES_SAMPLES, LINES_DETAILED, N_LINES, CORNERS_ROUNDING_MAX
public :: CORNERS_THICKNESS_MAX, N_CORNERS, N_CURSORS, CURSOR_DATA
public :: cursors_draw, lines_size, lines_draw, corners_size, corners_draw

integer(int32), parameter :: CURSOR_W = 122_int32 !< FONT_ATLAS_DEFAULT_TEX_DATA_W.
integer(int32), parameter :: CURSOR_H = 27_int32  !< FONT_ATLAS_DEFAULT_TEX_DATA_H.
integer(int32), parameter :: N_CURSORS = 11_int32 !< ImGuiMouseCursor_COUNT.
real(c_float),  parameter :: CURSOR_DATA(6, 0:N_CURSORS - 1) = reshape([ & !< FONT_ATLAS_DEFAULT_TEX_CURSOR_DATA.
   0.0_c_float, 3.0_c_float, 12.0_c_float, 19.0_c_float, 0.0_c_float, 0.0_c_float,     & ! arrow
   13.0_c_float, 0.0_c_float, 7.0_c_float, 16.0_c_float, 1.0_c_float, 8.0_c_float,     & ! text input
   31.0_c_float, 0.0_c_float, 23.0_c_float, 23.0_c_float, 11.0_c_float, 11.0_c_float,  & ! resize all
   21.0_c_float, 0.0_c_float, 9.0_c_float, 23.0_c_float, 4.0_c_float, 11.0_c_float,    & ! resize NS
   55.0_c_float, 18.0_c_float, 23.0_c_float, 9.0_c_float, 11.0_c_float, 4.0_c_float,   & ! resize EW
   73.0_c_float, 0.0_c_float, 17.0_c_float, 17.0_c_float, 8.0_c_float, 8.0_c_float,    & ! resize NESW
   55.0_c_float, 0.0_c_float, 17.0_c_float, 17.0_c_float, 8.0_c_float, 8.0_c_float,    & ! resize NWSE
   91.0_c_float, 0.0_c_float, 17.0_c_float, 22.0_c_float, 5.0_c_float, 0.0_c_float,    & ! hand
   0.0_c_float, 3.0_c_float, 12.0_c_float, 19.0_c_float, 0.0_c_float, 0.0_c_float,     & ! wait
   0.0_c_float, 3.0_c_float, 12.0_c_float, 19.0_c_float, 0.0_c_float, 0.0_c_float,     & ! progress
   109.0_c_float, 0.0_c_float, 13.0_c_float, 15.0_c_float, 6.0_c_float, 7.0_c_float],  & ! not allowed
   [6, N_CURSORS])
integer(int32), parameter :: LINES_WIDTH_MAX = 32_int32 !< IM_DRAWLIST_TEX_LINES_WIDTH_MAX.
integer(int32), parameter :: LINES_SAMPLES = 4_int32    !< IM_DRAWLIST_TEX_LINES_SAMPLE_COUNT.
integer(int32), parameter :: LINES_DETAILED = 13_int32  !< IM_DRAWLIST_TEX_LINES_DETAILED_WIDTH_COUNT, (4 - 1) * 4 + 1.
integer(int32), parameter :: N_LINES = LINES_WIDTH_MAX + 1_int32 + LINES_DETAILED !< Lines' textures (46).
integer(int32), parameter :: CORNERS_ROUNDING_MAX = 16_int32 !< IM_DRAWLIST_TEX_CORNERS_ROUNDING_MAX.
integer(int32), parameter :: CORNERS_THICKNESS_MAX = 4_int32 !< IM_DRAWLIST_TEX_CORNERS_THICKNESS_MAX (0: fill).
integer(int32), parameter :: N_CORNERS = CORNERS_ROUNDING_MAX * CORNERS_THICKNESS_MAX !< Corners' textures (64).
integer(int32), parameter :: ARCFAST_TABLE_SIZE = 48_int32 !< IM_DRAWLIST_ARCFAST_TABLE_SIZE.
integer(int32), parameter :: CORNER_POINTS_MAX = ARCFAST_TABLE_SIZE / 4_int32 + 3_int32 !< IM_DRAWLIST_CORNER_POINTS_MAX.
real(c_float),  parameter :: IM_PI = 3.14159265358979323846_c_float !< IM_PI.
real(c_float),  parameter :: CIRCLE_MAX_ERROR = 0.30_c_float !< The corners' tessellation error (ImGuiStyle's default).
integer(c_int8_t), parameter :: OPAQUE = -1_c_int8_t !< The byte 0xFF.

character(len=CURSOR_W), parameter :: CURSOR_PIXELS(CURSOR_H) = [character(len=CURSOR_W) :: & !< The cursors' picture.
   "..-         -XXXXXXX-    X    -           X           -XXXXXXX          -          XXXXXXX-     XX          - XX       XX ", &
   "..-         -X.....X-   X.X   -          X.X          -X.....X          -          X.....X-    X..X         -X..X     X..X", &
   "---         -XXX.XXX-  X...X  -         X...X         -X....X           -           X....X-    X..X         -X...X   X...X", &
   "X           -  X.X  - X.....X -        X.....X        -X...X            -            X...X-    X..X         - X...X X...X ", &
   "XX          -  X.X  -X.......X-       X.......X       -X..X.X           -           X.X..X-    X..X         -  X...X...X  ", &
   "X.X         -  X.X  -XXXX.XXXX-       XXXX.XXXX       -X.X X.X          -          X.X X.X-    X..XXX       -   X.....X   ", &
   "X..X        -  X.X  -   X.X   -          X.X          -XX   X.X         -         X.X   XX-    X..X..XXX    -    X...X    ", &
   "X...X       -  X.X  -   X.X   -    XX    X.X    XX    -      X.X        -        X.X      -    X..X..X..XX  -     X.X     ", &
   "X....X      -  X.X  -   X.X   -   X.X    X.X    X.X   -       X.X       -       X.X       -    X..X..X..X.X -    X...X    ", &
   "X.....X     -  X.X  -   X.X   -  X..X    X.X    X..X  -        X.X      -      X.X        -XXX X..X..X..X..X-   X.....X   ", &
   "X......X    -  X.X  -   X.X   - X...XXXXXX.XXXXXX...X -         X.X   XX-XX   X.X         -X..XX........X..X-  X...X...X  ", &
   "X.......X   -  X.X  -   X.X   -X.....................X-          X.X X.X-X.X X.X          -X...X...........X- X...X X...X ", &
   "X........X  -  X.X  -   X.X   - X...XXXXXX.XXXXXX...X -           X.X..X-X..X.X           - X..............X-X...X   X...X", &
   "X.........X -XXX.XXX-   X.X   -  X..X    X.X    X..X  -            X...X-X...X            -  X.............X-X..X     X..X", &
   "X..........X-X.....X-   X.X   -   X.X    X.X    X.X   -           X....X-X....X           -  X.............X- XX       XX ", &
   "X......XXXXX-XXXXXXX-   X.X   -    XX    X.X    XX    -          X.....X-X.....X          -   X............X--------------", &
   "X...X..X    ---------   X.X   -          X.X          -          XXXXXXX-XXXXXXX          -   X...........X -             ", &
   "X..X X..X   -       -XXXX.XXXX-       XXXX.XXXX       -------------------------------------    X..........X -             ", &
   "X.X  X..X   -       -X.......X-       X.......X       -    XX           XX    -           -    X..........X -             ", &
   "XX    X..X  -       - X.....X -        X.....X        -   X.X           X.X   -           -     X........X  -             ", &
   "      X..X  -       -  X...X  -         X...X         -  X..X           X..X  -           -     X........X  -             ", &
   "       XX   -       -   X.X   -          X.X          - X...XXXXXXXXXXXXX...X -           -     XXXXXXXXXX  -             ", &
   "-------------       -    X    -           X           -X.....................X-           -------------------             ", &
   "                    ----------------------------------- X...XXXXXXXXXXXXX...X -                                           ", &
   "                                                      -  X..X           X..X  -                                           ", &
   "                                                      -   X.X           X.X   -                                           ", &
   "                                                      -    XX           XX    -                                           "]

interface
   function c_cosf(x) result(y) bind(C, name='cosf')
   !< The C library's `cosf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Angle [radians].
   real(c_float)        :: y !< Cosine.
   endfunction c_cosf

   function c_sinf(x) result(y) bind(C, name='sinf')
   !< The C library's `sinf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Angle [radians].
   real(c_float)        :: y !< Sine.
   endfunction c_sinf

   function c_acosf(x) result(y) bind(C, name='acosf')
   !< The C library's `acosf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Cosine.
   real(c_float)        :: y !< Angle [radians].
   endfunction c_acosf
endinterface

contains
   subroutine cursors_draw(pixels, tex_w, bpp, x, y, with_cursors)
   !< The white pixels and the cursors (`ImFontAtlasBuildUpdateTexDataBasic`'s drawing): with cursors the picture twice
   !< (white where `.` at x, black where `X` at x + 123), else a 2 by 2 white block.
   integer(c_int8_t), intent(inout) :: pixels(0:)   !< Texture bytes.
   integer(int32),    intent(in)    :: tex_w        !< Texture width [pixels].
   integer(int32),    intent(in)    :: bpp          !< Bytes per pixel (1 or 4).
   integer(int32),    intent(in)    :: x, y         !< The rectangle's upper-left pixel.
   logical,           intent(in)    :: with_cursors !< The cursors drawn.
   integer(int32)                   :: i, j         !< Counters.

   if (.not. with_cursors) then
      do j = 0_int32, 1_int32
         do i = 0_int32, 1_int32
            call put(pixels, tex_w, bpp, x + i, y + j, .true.)
         enddo
      enddo
      return
   endif
   do j = 0_int32, CURSOR_H - 1_int32
      do i = 0_int32, CURSOR_W - 1_int32
         call put(pixels, tex_w, bpp, x + i, y + j, CURSOR_PIXELS(j + 1_int32)(i + 1:i + 1) == '.')
         call put(pixels, tex_w, bpp, x + CURSOR_W + 1_int32 + i, y + j, CURSOR_PIXELS(j + 1_int32)(i + 1:i + 1) == 'X')
      enddo
   enddo
   endsubroutine cursors_draw

   pure subroutine lines_size(w, h)
   !< The lines' rectangle: 34 by 46 pixels.
   integer(int32), intent(out) :: w, h !< Size [pixels].

   w = LINES_WIDTH_MAX + 2_int32
   h = LINES_WIDTH_MAX + 1_int32 + LINES_DETAILED
   endsubroutine lines_size

   subroutine lines_draw(pixels, tex_w, bpp, rx, ry, rw, uv_scale, draw, uv_lines)
   !< The lines' rows (`ImFontAtlasBuildUpdateTexDataLines`): drawn if `draw`, their coordinates always.
   integer(c_int8_t), intent(inout) :: pixels(0:)       !< Texture bytes.
   integer(int32),    intent(in)    :: tex_w            !< Texture width [pixels].
   integer(int32),    intent(in)    :: bpp              !< Bytes per pixel (1 or 4).
   integer(int32),    intent(in)    :: rx, ry, rw       !< The rectangle's upper-left pixel, its width.
   real(c_float),     intent(in)    :: uv_scale(2)      !< 1 / texture width, 1 / texture height.
   logical,           intent(in)    :: draw             !< Write the pixels (the rectangle is new).
   real(c_float),     intent(inout) :: uv_lines(:,:)    !< (4, N_LINES): u0, u1, v, 1 / width.
   integer(int32)                   :: n, i, k, lw, pl, pr !< Row, counters, line width, paddings.
   integer(int32)                   :: ramp(0:LINES_SAMPLES - 1) !< The super-sampled edge.
   real(c_float)                    :: u0, v0, u1, v1   !< Coordinates.

   do n = 0_int32, LINES_WIDTH_MAX
      lw = n
      pl = (rw - lw) / 2_int32
      pr = rw - (pl + lw)
      if (draw) then
         do i = 0_int32, pl - 1_int32
            call put_white(pixels, tex_w, bpp, rx + i, ry + n, 0_int32)
         enddo
         do i = 0_int32, lw - 1_int32
            call put_white(pixels, tex_w, bpp, rx + pl + i, ry + n, 255_int32)
         enddo
         do i = 0_int32, pr - 1_int32
            call put_white(pixels, tex_w, bpp, rx + pl + lw + i, ry + n, 0_int32)
         enddo
      endif
      u0 = (real(rx + pl, c_float) - 0.5_c_float) * uv_scale(1)
      v0 = real(ry + n, c_float) * uv_scale(2)
      u1 = (real(rx + pl + lw, c_float) + 0.5_c_float) * uv_scale(1)
      v1 = real(ry + n + 1_int32, c_float) * uv_scale(2)
      uv_lines(1, n + 1_int32) = u0
      uv_lines(2, n + 1_int32) = u1
      uv_lines(3, n + 1_int32) = (v0 + v1) * 0.5_c_float
      uv_lines(4, n + 1_int32) = 0.0_c_float
      if (lw > 0_int32) uv_lines(4, n + 1_int32) = 1.0_c_float / real(lw, c_float)
   enddo
   do n = 0_int32, LINES_SAMPLES - 1_int32
      ramp(n) = int((real(n, c_float) / real(LINES_SAMPLES, c_float)) * 255.0_c_float, int32)
   enddo
   do n = 0_int32, LINES_DETAILED - 1_int32
      k = LINES_WIDTH_MAX + 1_int32 + n ! the row
      lw = 1_int32 + n
      if (draw) then
         i = 0_int32
         do pl = 0_int32, LINES_SAMPLES - 1_int32
            call put_white(pixels, tex_w, bpp, rx + i, ry + k, ramp(pl))
            i = i + 1_int32
         enddo
         do pl = 1_int32, lw
            call put_white(pixels, tex_w, bpp, rx + i, ry + k, 255_int32)
            i = i + 1_int32
         enddo
         do pl = LINES_SAMPLES - 1_int32, 0_int32, -1_int32
            call put_white(pixels, tex_w, bpp, rx + i, ry + k, ramp(pl))
            i = i + 1_int32
         enddo
         do while (i < rw)
            call put_white(pixels, tex_w, bpp, rx + i, ry + k, 0_int32)
            i = i + 1_int32
         enddo
      endif
      u0 = (real(rx, c_float) + 0.5_c_float) * uv_scale(1)
      v0 = real(ry + k, c_float) * uv_scale(2)
      u1 = (((real(rx, c_float) - 0.5_c_float) + real(LINES_SAMPLES * 2_int32, c_float)) + real(lw, c_float)) &
           * uv_scale(1)
      v1 = real(ry + k + 1_int32, c_float) * uv_scale(2)
      uv_lines(1, k + 1_int32) = u0
      uv_lines(2, k + 1_int32) = u1
      uv_lines(3, k + 1_int32) = (v0 + v1) * 0.5_c_float
      uv_lines(4, k + 1_int32) = 1.0_c_float / (1.0_c_float + real(n, c_float) / real(LINES_SAMPLES, c_float))
   enddo
   endsubroutine lines_draw

   pure subroutine corners_size(w, h)
   !< The corners' rectangle (184 by 73 pixels): a row per thickness, a square per radius, a pixel of margin around.
   integer(int32), intent(out) :: w, h    !< Size [pixels].
   integer(int32)              :: t, n    !< Thickness, radius - 1.
   integer(int32)              :: rw, rh  !< A row's size.
   integer(int32)              :: s       !< A square's side.

   w = 0_int32
   h = 0_int32
   do t = 0_int32, CORNERS_THICKNESS_MAX - 1_int32
      rw = 0_int32
      rh = 0_int32
      do n = 0_int32, CORNERS_ROUNDING_MAX - 1_int32
         s = corner_side(t, n)
         rw = rw + s + 2_int32
         rh = max(rh, s + 2_int32)
      enddo
      w = max(w, rw)
      h = h + rh
   enddo
   endsubroutine corners_size

   subroutine corners_draw(pixels, tex_w, bpp, rx, ry, rw, rh, uv_scale, draw, uv_corners)
   !< The corners (`ImFontAtlasBuildUpdateTexDataCorners`): drawn if `draw`, their coordinates always.
   integer(c_int8_t), intent(inout) :: pixels(0:)       !< Texture bytes.
   integer(int32),    intent(in)    :: tex_w            !< Texture width [pixels].
   integer(int32),    intent(in)    :: bpp              !< Bytes per pixel (1 or 4).
   integer(int32),    intent(in)    :: rx, ry, rw, rh   !< The rectangle.
   real(c_float),     intent(in)    :: uv_scale(2)      !< 1 / texture width, 1 / texture height.
   logical,           intent(in)    :: draw             !< Write the pixels (the rectangle is new).
   real(c_float),     intent(inout) :: uv_corners(:,:)  !< (4, N_CORNERS): u0, v0, u1, v1.
   real(c_float)                    :: nrm(2, CORNER_POINTS_MAX) !< The arc's edges' outward normals.
   real(c_float)                    :: dist(CORNER_POINTS_MAX)   !< ... their distances.
   integer(int32)                   :: t, n, s, w, x, y, lx, ly, nl, row_h, k !< Counters, sizes.
   real(c_float)                    :: c                !< The corner's centre.

   y = ry
   do t = 0_int32, CORNERS_THICKNESS_MAX - 1_int32
      x = rx
      row_h = 0_int32
      do n = 0_int32, CORNERS_ROUNDING_MAX - 1_int32
         s = corner_side(t, n)
         w = s + 2_int32
         if (x + w > rx + rw .or. y + w > ry + rh) error stop 'figure_ui_atlas_data: corner outside its rectangle'
         c = 1.0_c_float + real(n + 1_int32, c_float)
         nl = corner_geometry(c, c, real(n + 1_int32, c_float), CIRCLE_MAX_ERROR, nrm, dist)
         if (draw) then
            do ly = 0_int32, w - 1_int32
               do lx = 0_int32, w - 1_int32
                  call put_white(pixels, tex_w, bpp, x + lx, y + ly,                                              &
                                 corner_sample(real(lx, c_float) + 0.5_c_float, real(ly, c_float) + 0.5_c_float,  &
                                               real(t, c_float), nrm, dist, nl))
               enddo
            enddo
         endif
         k = n + t * CORNERS_ROUNDING_MAX + 1_int32
         uv_corners(1, k) = real(x + 1_int32, c_float) * uv_scale(1)
         uv_corners(2, k) = real(y + 1_int32, c_float) * uv_scale(2)
         uv_corners(3, k) = real(x + 1_int32 + s, c_float) * uv_scale(1)
         uv_corners(4, k) = real(y + 1_int32 + s, c_float) * uv_scale(2)
         x = x + w
         row_h = max(row_h, w)
      enddo
      y = y + row_h
   enddo
   endsubroutine corners_draw

   ! private

   pure function corner_side(t, n) result(s)
   !< A corner's square side without margin: radius + 1 filled, the larger of radius and thickness stroked.
   integer(int32), intent(in) :: t !< Thickness (0: filled).
   integer(int32), intent(in) :: n !< Radius - 1.
   integer(int32)             :: s !< Side [pixels].

   if (t == 0_int32) then
      s = n + 2_int32
   else
      s = max(n + 1_int32, t)
   endif
   endfunction corner_side

   function corner_geometry(cx, cy, rounding, max_error, nrm, dist) result(nl)
   !< `InitCornerGeometry`: the arc Dear ImGui tessellates for a corner of radius `rounding` (a straight segment at each
   !< end), as half planes; the number of edges.
   real(c_float), intent(in)  :: cx, cy        !< Centre.
   real(c_float), intent(in)  :: rounding      !< Radius.
   real(c_float), intent(in)  :: max_error     !< Tessellation error.
   real(c_float), intent(out) :: nrm(:,:)      !< (2, :) outward normals.
   real(c_float), intent(out) :: dist(:)       !< Distances.
   integer(int32)             :: nl            !< Edges.
   real(c_float)              :: px(CORNER_POINTS_MAX), py(CORNER_POINTS_MAX) !< Points.
   integer(int32)             :: seg, step, cnt, np, i !< Segments, arc step and count, points, counter.
   real(c_float)              :: a, da, dx, dy, d2, inv !< Angle, its step, an edge.

   seg = int(ceiling_f(IM_PI / c_acosf(1.0_c_float - min(max_error, rounding) / rounding)), int32)
   seg = ((seg + 1_int32) / 2_int32) * 2_int32
   seg = min(max(seg, 4_int32), 512_int32)
   step = min(max(ARCFAST_TABLE_SIZE / seg, 1_int32), ARCFAST_TABLE_SIZE / 4_int32)
   cnt = (ARCFAST_TABLE_SIZE / 4_int32) / step
   if (step * cnt /= ARCFAST_TABLE_SIZE / 4_int32) step = (ARCFAST_TABLE_SIZE / 4_int32) / cnt
   np = 1_int32
   px(np) = cx - rounding
   py(np) = cy + 1.0_c_float
   da = ((real(step, c_float) / real(ARCFAST_TABLE_SIZE, c_float)) * IM_PI) * 2.0_c_float
   a = IM_PI
   do i = 0_int32, cnt
      np = np + 1_int32
      px(np) = cx + c_cosf(a) * rounding
      py(np) = cy + c_sinf(a) * rounding
      a = a + da
   enddo
   np = np + 1_int32
   px(np) = cx + 1.0_c_float
   py(np) = cy - rounding
   do i = 1_int32, np - 1_int32
      dx = px(i + 1_int32) - px(i)
      dy = py(i + 1_int32) - py(i)
      d2 = dx * dx + dy * dy
      inv = 1.0_c_float / sqrt(d2)
      nrm(1, i) = dy * inv
      nrm(2, i) = -dx * inv
      dist(i) = -(px(i) * nrm(1, i) + py(i) * nrm(2, i))
   enddo
   nl = np - 1_int32
   endfunction corner_geometry

   pure function corner_sample(x, y, thickness, nrm, dist, nl) result(a)
   !< `SampleCornerFillOrStroke`: a pixel's coverage, 0 to 255.
   real(c_float),  intent(in) :: x, y      !< The pixel's centre.
   real(c_float),  intent(in) :: thickness !< Thickness (0: filled).
   real(c_float),  intent(in) :: nrm(:,:)  !< Normals.
   real(c_float),  intent(in) :: dist(:)   !< Distances.
   integer(int32), intent(in) :: nl        !< Edges.
   integer(int32)             :: a         !< Coverage.
   real(c_float)              :: d, e, outer, inner, v !< Distance, an edge's, the stroke's sides, the value.
   integer(int32)             :: i         !< Edge.

   d = -huge(1.0_c_float)
   do i = 1_int32, nl
      e = nrm(1, i) * x + nrm(2, i) * y + dist(i)
      if (e > d) d = e
   enddo
   if (thickness == 0.0_c_float) then
      v = 1.0_c_float - (d + 1.0_c_float * 0.5_c_float) / 1.0_c_float
   else
      outer = 1.0_c_float - (d + 1.0_c_float * 0.5_c_float) / 1.0_c_float
      inner = ((d + thickness) + 1.0_c_float * 0.5_c_float) / 1.0_c_float
      v = inner
      if (.not. inner < outer) v = outer
   endif
   if (v < 0.0_c_float) then
      v = 0.0_c_float
   elseif (v > 1.0_c_float) then
      v = 1.0_c_float
   endif
   a = int(v * 255.0_c_float, int32)
   endfunction corner_sample

   pure function ceiling_f(x) result(y)
   !< `ceilf`.
   real(c_float), intent(in) :: x !< Value.
   real(c_float)             :: y !< Its ceiling.

   y = aint(x)
   if (y < x) y = y + 1.0_c_float
   endfunction ceiling_f

   subroutine put(pixels, tex_w, bpp, x, y, white)
   !< A pixel white opaque, or black transparent (`IM_COL32_WHITE`, `IM_COL32_BLACK_TRANS`).
   integer(c_int8_t), intent(inout) :: pixels(0:) !< Texture bytes.
   integer(int32),    intent(in)    :: tex_w      !< Texture width [pixels].
   integer(int32),    intent(in)    :: bpp        !< Bytes per pixel.
   integer(int32),    intent(in)    :: x, y       !< Pixel.
   logical,           intent(in)    :: white      !< White, else black transparent.
   integer(int32)                   :: o, k       !< Offset, channel.
   integer(c_int8_t)                :: b          !< Byte.

   o = (y * tex_w + x) * bpp
   b = 0_c_int8_t
   if (white) b = OPAQUE
   do k = 0_int32, bpp - 1_int32
      pixels(o + k) = b
   enddo
   endsubroutine put

   subroutine put_white(pixels, tex_w, bpp, x, y, alpha)
   !< A pixel white of the given alpha (`IM_COL32(255, 255, 255, alpha)`), or the alpha alone.
   integer(c_int8_t), intent(inout) :: pixels(0:) !< Texture bytes.
   integer(int32),    intent(in)    :: tex_w      !< Texture width [pixels].
   integer(int32),    intent(in)    :: bpp        !< Bytes per pixel.
   integer(int32),    intent(in)    :: x, y       !< Pixel.
   integer(int32),    intent(in)    :: alpha      !< Alpha, 0 to 255.
   integer(int32)                   :: o          !< Offset.

   o = (y * tex_w + x) * bpp
   if (bpp == 1_int32) then
      pixels(o) = int(alpha - 256_int32 * (alpha / 128_int32), c_int8_t)
   else
      pixels(o) = OPAQUE
      pixels(o + 1_int32) = OPAQUE
      pixels(o + 2_int32) = OPAQUE
      pixels(o + 3_int32) = int(alpha - 256_int32 * (alpha / 128_int32), c_int8_t)
   endif
   endsubroutine put_white
endmodule figure_ui_atlas_data
