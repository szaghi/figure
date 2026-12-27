!< figure_test_ui_drawlist_lib, figure_test_ui_drawlist's list (B's), the calls on it, the checks.
module figure_test_ui_drawlist_lib
!< figure_test_ui_drawlist_lib, figure_test_ui_drawlist's list (B's), the calls on it, the checks.
!<
!< szaghi/figure#15 P17, P27 (K12). B's list (figure_ui_drawlist) is reset for each case as Dear ImGui resets a
!< viewport's foreground list (`ui_dl_reset`, the pixel density, the font atlas pushed, the display's clip rectangle),
!< its flags then written, and given the case's calls. `finish` folds the list into its group's digests (a group: the
!< case's name, pixel density and flag set): the commands (count, clip rectangle to the bit, texture, vertex offset,
!< index offset, count, callback), `_VtxCurrentIdx`, the channels, the vertices (position and colour to the bit) and
!< the indices into one 64-bit digest (FNV-1a), the texture coordinates into another; each group's number of cases and
!< digests are checked against the values recorded where B's list equalled Dear ImGui's `ImDrawList` given the same
!< calls (figure_test_expect, src/tests/data/sbs), but for a filled ring counter-clockwise on the screen: B draws it as
!< its reverse, anti-aliased outward, where Dear ImGui turns the fringe inward (the PathArcTo cases' filled arcs,
!< recorded again 2026-12-26). The shared state is the headless application's context's
!< (`cs_ctx%draw_shared`: its texture coordinates, tessellation errors, flags), the shared tables B computes checked.
use, intrinsic :: iso_c_binding, only : c_associated, c_float, c_int, c_int32_t, c_int64_t, c_long_long, c_null_ptr, &
                                        c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure_core_state, only : cs_ctx
use figure_render, only : render_frame, render_texture, RENDER_DRAW, RENDER_RESET, RENDER_SAMPLER_FROM_TEXTURE, &
                          RENDER_SAMPLER_LINEAR, RENDER_SAMPLER_NEAREST, RENDER_CALLBACK
use figure_render_cpu, only : cpu_renderer
use figure_test_b_ui, only : B_CLEAR
use figure_test_expect, only : expect, expect_geo, expect_picture, LIBM_RECORDED
use figure_ui_drawlist, only : ui_draw_list, ui_draw_shared, ui_shared_init, ui_dl_reset, ui_dl_set_pixel_density,   &
                               ui_dl_set_flags, ui_dl_push_draw_flag, ui_dl_pop_draw_flag, ui_dl_push_clip_rect,    &
                               ui_dl_pop_clip_rect, ui_dl_push_texture, ui_dl_pop_texture, ui_dl_vtx_current,       &
                               ui_dl_channels_split, ui_dl_channels_set_current, ui_dl_channels_merge,             &
                               ui_dl_path_clear, ui_dl_path_line_to, ui_dl_path_line_to_merge_duplicate,           &
                               ui_dl_path_arc_to, ui_dl_path_arc_to_fast, ui_dl_path_elliptical_arc_to,            &
                               ui_dl_path_bezier_cubic_curve_to, ui_dl_path_bezier_quadratic_curve_to,             &
                               ui_dl_path_rect, ui_dl_path_fill_convex, ui_dl_path_fill_concave, ui_dl_path_stroke, &
                               ui_dl_add_line, ui_dl_add_line_h, ui_dl_add_line_v, ui_dl_add_polyline,             &
                               ui_dl_add_convex_poly_filled, ui_dl_add_concave_poly_filled, ui_dl_add_rect,        &
                               ui_dl_add_rect_filled, ui_dl_add_rect_filled_multicolor, ui_dl_add_quad,            &
                               ui_dl_add_quad_filled, ui_dl_add_triangle, ui_dl_add_triangle_filled,               &
                               ui_dl_add_circle, ui_dl_add_circle_filled, ui_dl_add_ngon, ui_dl_add_ngon_filled,   &
                               ui_dl_add_ellipse, ui_dl_add_ellipse_filled, ui_dl_add_bezier_cubic,                &
                               ui_dl_add_bezier_quadratic, ui_dl_add_image, ui_dl_add_image_quad,                  &
                               ui_dl_add_image_rounded, ui_draw_data, ui_dl_add_callback, UI_TEX_LINES, UI_TEX_CORNERS
use figure_ui_render, only : ui_texture_of
use figure_cimgui_enums, only : ImDrawFlags_AAFill, ImDrawFlags_AALineEnds, ImDrawFlags_AALines, ImDrawFlags_CapSquare, &
                                ImDrawFlags_Closed, ImDrawFlags_JoinMiter, ImDrawFlags_RoundNone, ImDrawFlags_StrokeCenter, &
                                ImDrawFlags_StrokeCenterBiased, ImDrawFlags_StrokeInside, ImDrawFlags_StrokeLegacy,     &
                                ImDrawFlags_StrokeOutside, ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_UseVtxOffset

implicit none
private
public :: setup, run_cases, compose, picture_ok, ncase, nshared_fail
public :: nvtx_total, nidx_total, ncmd_total
public :: W, H

integer(int32), parameter :: W = 480_int32  !< Display width [pixels].
integer(int32), parameter :: H = 360_int32  !< Display height [pixels].
integer(int32), parameter :: MAXG = 1024_int32 !< Groups of cases.
integer(c_long_long), parameter :: USER_TEX = 4242_c_long_long !< The user texture's id (this test's own).

type :: tex_pair
   !< A texture reference (`ImTextureRef`): the atlas' record, or a user texture's id.
   type(c_ptr)          :: TexData = c_null_ptr  !< `_TexData`.
   integer(c_long_long) :: TexID = 0_c_long_long !< `_TexID`.
endtype tex_pair

real(c_float),  parameter :: ARC_TOL = 1.0e-6_c_float !< The arcs' table's tolerance where the math library is not the
                                                      !< recordings' (values of magnitude 1, a last bit 6e-8).
real(c_float),  parameter :: D(3) = [1.0_c_float, 2.0_c_float, 1.5_c_float] !< Pixel densities.
real(c_float),  parameter :: T(7) = [0.003_c_float, 0.4_c_float, 1.0_c_float, 1.5_c_float, 2.0_c_float, &
                                     3.25_c_float, 8.0_c_float] !< Thicknesses.
integer(c_int), parameter :: SP(6) = [0_c_int, ImDrawFlags_StrokeInside, ImDrawFlags_StrokeCenter,           &
                                      ImDrawFlags_StrokeCenterBiased, ImDrawFlags_StrokeOutside,             &
                                      ImDrawFlags_StrokeLegacy] !< Stroke positions.
integer(c_int32_t), parameter :: COL1 = int(z'FF3C64DC', c_int32_t) !< An opaque colour (ABGR).
integer(c_int32_t), parameter :: COL2 = int(z'80E0A020', c_int32_t) !< A translucent one.
integer(c_int32_t), parameter :: COL0 = int(z'00FFFFFF', c_int32_t) !< A transparent one (nothing drawn).

type(ui_draw_list), target, save     :: bls(1)             !< B's list.
type(ui_draw_shared), save           :: sh                 !< B's shared state.
type(tex_pair), save                  :: atlas              !< The font atlas's texture.
integer(c_int)                       :: fs(5) = 0_c_int    !< Flag sets.
real(c_float), save                  :: px(64), py(64)     !< Points.
integer(int32)                       :: ncase = 0_int32    !< Cases checked.
integer(int32)                       :: nshared_fail = 0_int32 !< Shared state's own failures.
integer(int64)                       :: nvtx_total = 0_int64 !< Vertices checked.
integer(int64)                       :: nidx_total = 0_int64 !< Indices checked.
integer(int64)                       :: ncmd_total = 0_int64 !< Commands checked.
character(len=160)                   :: label = ''         !< The current case.
integer(int32)                       :: ngroup = 0_int32   !< Groups of cases.
integer(int32)                       :: gcur = 0_int32     !< The current case's group.
character(len=96)                    :: gkey(MAXG) = ''    !< Groups: name, density, flags.
integer(int32)                       :: gcount(MAXG) = 0_int32 !< ... cases.
integer(int64)                       :: ggeo(2, MAXG) = 0_int64 !< ... digests of the commands, vertices, indices.
integer(int64)                       :: guv(2, MAXG) = 0_int64  !< ... of the texture coordinates.
type(render_frame), save             :: fb                 !< B's frame.
type(cpu_renderer), save             :: cpu                !< The CPU renderer.
logical                              :: picture_ok = .false.     !< The composed frame's own checks passed.
integer(int32)                       :: ncallback_frame = 0_int32 !< ... the callback commands of its draw data.
integer(int8), target, save          :: user_rgba(4 * 4 * 3) !< The user texture's pixels (4 x 3, nearest).

contains
   subroutine setup()
   !< B's shared state from the headless application's context's (in a frame); the shared tables B computes checked.
   integer(int32) :: i !< Counter.

   if (.not. allocated(cs_ctx)) error stop 'figure_test_ui_drawlist: the application has no context'
   atlas%TexData = cs_ctx%atlas_ref
   atlas%TexID = 0_c_long_long
   associate(s => cs_ctx%draw_shared)
   call ui_shared_init(sh, s%circle_max_error, s%curve_max_error)
   sh%uv_white = s%uv_white
   sh%uv_lines = s%uv_lines
   sh%n_lines = UI_TEX_LINES
   sh%uv_corners = s%uv_corners
   sh%initial_flags = s%initial_flags
   sh%clip_fullscreen = s%clip_fullscreen
   call expect('shared: tessellation errors (circle, curve)', [s%circle_max_error, s%curve_max_error])
   endassociate
   call expect('shared: white pixel', sh%uv_white)
   call expect('shared: lines', reshape(sh%uv_lines, [4 * UI_TEX_LINES]))
   call expect('shared: corners', reshape(sh%uv_corners, [4 * UI_TEX_CORNERS]))
   call expect('shared: initial flags', int(sh%initial_flags, int32))
   call expect('shared: clip fullscreen', sh%clip_fullscreen)
   call shared_checks()
   if (iand(sh%initial_flags, ImDrawFlags_UseVtxOffset) == 0_c_int) then
      nshared_fail = nshared_fail + 1_int32
      write(output_unit, '(A)') 'InitialDrawFlags lacks ImDrawFlags_UseVtxOffset (RendererHasVtxOffset expected)'
   endif
   fs(1) = sh%initial_flags
   fs(2) = iand(sh%initial_flags, not(ior(ImDrawFlags_AAFill, ior(ImDrawFlags_AALines, ImDrawFlags_AALineEnds))))
   fs(3) = ior(sh%initial_flags, ImDrawFlags_AALineEnds)
   fs(4) = ior(sh%initial_flags, ImDrawFlags_StrokeLegacy)
   fs(5) = iand(sh%initial_flags, not(ImDrawFlags_UseTexForRoundCorners))
   do i = 0_int32, 11_int32
      user_rgba(4 * i + 1) = int(merge(230_int32, 20_int32, mod(i, 2_int32) == 0_int32) - 256_int32 * &
                                 merge(1_int32, 0_int32, mod(i, 2_int32) == 0_int32), int8)
      user_rgba(4 * i + 2) = int(20_int32 * i, int8)
      user_rgba(4 * i + 3) = int(merge(40_int32, 120_int32, mod(i, 3_int32) == 0_int32), int8)
      user_rgba(4 * i + 4) = -1_int8
   enddo
   endsubroutine setup

   subroutine shared_checks()
   !< The shared tables B computes (`ArcFastVtx`, `CircleSegmentCounts`, `ArcFastRadiusCutoff`) checked.

   ! the arcs' table is the single-precision cosine and sine of i/48 of a turn, the cutoff a radius from them: to the
   ! bit where the math library is the recordings' (LIBM_RECORDED), else within ARC_TOL (a few last bits)
   if (LIBM_RECORDED) then
      call expect('shared: ArcFastVtx', reshape(sh%arc_fast, [size(sh%arc_fast)]))
   else
      call expect('shared: ArcFastVtx', reshape(sh%arc_fast, [size(sh%arc_fast)]), ARC_TOL)
   endif
   call expect('shared: CircleSegmentCounts', sh%circle_counts)
   if (LIBM_RECORDED) then
      call expect('shared: ArcFastRadiusCutoff', sh%arc_fast_cutoff)
   else
      call expect('shared: ArcFastRadiusCutoff', sh%arc_fast_cutoff, ARC_TOL * max(1.0_c_float, sh%arc_fast_cutoff))
   endif
   endsubroutine shared_checks

   subroutine begin(density, flags, what)
   !< The list reset as a viewport's foreground list, its flags set; the case named (and its group found).
   real(c_float),    intent(in) :: density !< Pixel density.
   integer(c_int),   intent(in) :: flags   !< Flags.
   character(len=*), intent(in) :: what    !< Case.

   call ui_dl_reset(bls(1), sh)
   call ui_dl_set_pixel_density(bls(1), density)
   call ui_dl_push_texture(bls(1), atlas%TexData, atlas%TexID)
   call ui_dl_push_clip_rect(bls(1), 0.0_c_float, 0.0_c_float, real(W, c_float), real(H, c_float), .false.)
   call ui_dl_set_flags(bls(1), flags)
   write(label, '(A,A,F4.2,A,Z8)') trim(what), ' d=', density, ' f=', flags
   call group_of(label)
   endsubroutine begin

   subroutine param(text)
   !< The case's parameters appended to its label.
   character(len=*), intent(in) :: text !< Parameters.

   label = trim(label)//' '//text
   endsubroutine param

   subroutine finish()
   !< The list folded into its group's digests (`ncase` counted).
   integer(int32) :: k !< Counter.

   ncase = ncase + 1_int32
   associate(l => bls(1), cb => bls(1)%ch(1)%cmd, g => ggeo(:, gcur), u => guv(:, gcur))
   nvtx_total = nvtx_total + int(l%dl%nvtx, int64)
   nidx_total = nidx_total + int(l%dl%nidx, int64)
   ncmd_total = ncmd_total + int(cb%n, int64)
   gcount(gcur) = gcount(gcur) + 1_int32
   call fnv_word(g, cb%n)
   call fnv_word(g, l%dl%nvtx)
   call fnv_word(g, l%dl%nidx)
   call fnv_word(g, l%nch)
   call fnv_word(g, ui_dl_vtx_current(l))
   do k = 1_int32, cb%n
      call fnv_word(g, transfer(cb%clip(1, k), 0_int32))
      call fnv_word(g, transfer(cb%clip(2, k), 0_int32))
      call fnv_word(g, transfer(cb%clip(3, k), 0_int32))
      call fnv_word(g, transfer(cb%clip(4, k), 0_int32))
      call fnv_tex(g, cb%tex_data(k), cb%tex_id(k))
      call fnv_word(g, cb%vtx_offset(k))
      call fnv_word(g, cb%idx_offset(k))
      call fnv_word(g, cb%count(k))
      call fnv_word(g, cb%callback(k))
   enddo
   do k = 1_int32, l%dl%nidx
      call fnv_word(g, int(l%dl%idx(k), int32))
   enddo
   do k = 1_int32, l%dl%nvtx
      call fnv_word(g, transfer(l%dl%vtx(k)%x, 0_int32))
      call fnv_word(g, transfer(l%dl%vtx(k)%y, 0_int32))
      call fnv_word(g, l%dl%vtx(k)%col)
      call fnv_word(u, transfer(l%dl%vtx(k)%u, 0_int32))
      call fnv_word(u, transfer(l%dl%vtx(k)%v, 0_int32))
   enddo
   endassociate
   endsubroutine finish

   subroutine group_of(key)
   !< The group of a case (its name, density and flags), made at its first case.
   character(len=*), intent(in) :: key !< Group.
   integer(int32)               :: g   !< Counter.

   do g = ngroup, 1_int32, -1_int32
      if (gkey(g) == key) then
         gcur = g
         return
      endif
   enddo
   if (ngroup >= MAXG) error stop 'figure_test_ui_drawlist: too many groups of cases'
   ngroup = ngroup + 1_int32
   gkey(ngroup) = key
   ggeo(:, ngroup) = fnv_start()
   guv(:, ngroup) = fnv_start()
   gcur = ngroup
   endsubroutine group_of

   subroutine expect_groups()
   !< Each group's number of cases and digests checked (`cases: <group>`).
   integer(int32)    :: g !< Group.
   character(len=16) :: n !< Text.

   ! the positions' digest (`geo`) compared only where the math library is the recordings' (expect_geo,
   ! LIBM_RECORDED): circles, ellipses, arcs, n-gons and rounded corners place their vertices with the single-precision
   ! sine and cosine (the arcs' table among them), whose last bit differs from glibc's in Intel's, Apple's and MinGW's
   ! math libraries for some arguments; the recording holds gfortran's (glibc's) vertices. The cases' count and the
   ! texture coordinates' digest are still compared, and the composed frame's picture checks the vertices
   do g = 1_int32, ngroup
      write(n, '(I0)') gcount(g)
      call expect_geo('cases: ' // trim(gkey(g)), 'n ' // trim(n) // ' geo ' // fnv_hex(ggeo(:, g)) // ' uv ' // &
                      fnv_hex(guv(:, g)))
   enddo
   endsubroutine expect_groups

   subroutine fnv_tex(h, tex_data, tex_id)
   !< A command's texture folded into a digest: the atlas (1), another record (2), or no record and its id (0, the id;
   !< the user texture's: 3).
   integer(int64),       intent(inout) :: h(2)     !< Digest.
   type(c_ptr),          intent(in)    :: tex_data !< Record.
   integer(c_long_long), intent(in)    :: tex_id   !< Id.

   if (c_associated(tex_data)) then
      if (c_associated(tex_data, atlas%TexData)) then
         call fnv_word(h, 1_int32)
      else
         call fnv_word(h, 2_int32)
      endif
   elseif (tex_id == user_tex_id()) then
      call fnv_word(h, 3_int32)
   else
      call fnv_word(h, 0_int32)
      call fnv_word(h, int(iand(int(tex_id, int64), 4294967295_int64), int32))
      call fnv_word(h, int(ishft(int(tex_id, int64), -32), int32))
   endif
   endsubroutine fnv_tex

   function user_tex_id() result(id)
   !< The user texture's id.
   integer(c_long_long) :: id !< Id.

   id = USER_TEX
   endfunction user_tex_id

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

   subroutine set_points(n, x, y)
   !< The points of a polyline or polygon.
   integer(int32), intent(in) :: n          !< Points.
   real(c_float),  intent(in) :: x(n), y(n) !< Coordinates.
   integer(int32)             :: i          !< Point.

   do i = 1_int32, n
      px(i) = x(i)
      py(i) = y(i)
   enddo
   endsubroutine set_points

   subroutine run_cases()
   !< Every primitive over its grid of parameters.
   call cases_lines()
   call cases_polylines()
   call cases_fills()
   call cases_rects()
   call cases_round()
   call cases_shapes()
   call cases_paths()
   call cases_images()
   call cases_state()
   call cases_callbacks()
   call cases_big()
   call expect_groups()
   endsubroutine run_cases

   subroutine cases_lines()
   !< `AddLine`, `AddLineH`, `AddLineV`.
   real(c_float), parameter :: LX(4, 4) = reshape([10.0_c_float, 10.0_c_float, 50.0_c_float, 30.0_c_float,     &
                                                    10.5_c_float, 20.25_c_float, 10.5_c_float, 60.75_c_float,  &
                                                    30.0_c_float, 30.0_c_float, 30.0_c_float, 30.0_c_float,    &
                                                    5.0_c_float, 5.0_c_float, 105.0_c_float, 5.0_c_float], [4, 4]) !< Lines.
   integer(c_int) :: lf(8)  !< Per-call flags.
   integer(int32) :: id, ifs, ip, it, ik, ic !< Counters.
   integer(c_int32_t) :: col !< Colour.
   character(len=64) :: s !< Parameters.

   lf = [SP, ImDrawFlags_CapSquare, ior(ImDrawFlags_CapSquare, ImDrawFlags_StrokeCenter)]
   do id = 1, 3
      do ifs = 1, 5
         do ip = 1, 4
            do it = 1, 7
               do ik = 1, 8
                  do ic = 1, 2
                     col = merge(COL1, COL2, ic == 1)
                     call begin(D(id), fs(ifs), 'AddLine')
                     write(s, '(A,I0,A,F6.3,A,Z8)') 'p', ip, ' t', T(it), ' fl', lf(ik)
                     call param(s)
                     call ui_dl_add_line(bls(1), LX(1, ip), LX(2, ip), LX(3, ip), LX(4, ip), col, T(it), lf(ik))
                     call finish()
                     call begin(D(id), fs(ifs), 'AddLineH/V')
                     call param(s)
                     call ui_dl_add_line_h(bls(1), LX(1, ip), LX(3, ip), LX(2, ip), col, T(it), lf(ik))
                     call ui_dl_add_line_v(bls(1), LX(2, ip), LX(1, ip), LX(4, ip) + 3.0_c_float, col, T(it), lf(ik))
                     call finish()
                  enddo
               enddo
            enddo
         enddo
      enddo
   enddo
   call begin(1.0_c_float, fs(1), 'AddLine transparent')
   call ui_dl_add_line(bls(1), 1.0_c_float, 1.0_c_float, 9.0_c_float, 9.0_c_float, COL0, 1.0_c_float, 0_c_int)
   call finish()
   endsubroutine cases_lines

   subroutine polyline_set(k, n)
   !< Polyline k's points (set for both lists).
   integer(int32), intent(in)  :: k !< Polyline.
   integer(int32), intent(out) :: n !< Points.

   select case (k)
   case (1) ! two points
      n = 2
      call set_points(n, [10.0_c_float, 80.5_c_float], [20.0_c_float, 45.25_c_float])
   case (2) ! a zigzag, sharp angles
      n = 6
      call set_points(n, [10.0_c_float, 60.0_c_float, 15.0_c_float, 70.0_c_float, 65.0_c_float, 20.0_c_float], &
                         [10.0_c_float, 12.0_c_float, 20.0_c_float, 40.0_c_float, 41.0_c_float, 80.0_c_float])
   case (3) ! a square
      n = 4
      call set_points(n, [20.0_c_float, 120.0_c_float, 120.0_c_float, 20.0_c_float], &
                         [20.0_c_float, 20.0_c_float, 120.0_c_float, 120.0_c_float])
   case (4) ! repeated points
      n = 5
      call set_points(n, [10.0_c_float, 10.0_c_float, 40.0_c_float, 80.0_c_float, 80.0_c_float], &
                         [10.0_c_float, 10.0_c_float, 40.0_c_float, 10.0_c_float, 10.0_c_float])
   case (5) ! a reversal (180 degrees)
      n = 3
      call set_points(n, [10.0_c_float, 50.0_c_float, 20.0_c_float], [10.0_c_float, 10.0_c_float, 10.0_c_float])
   case (7) ! an arrow (a concave polygon)
      n = 7
      call set_points(n, [10.0_c_float, 40.0_c_float, 40.0_c_float, 60.0_c_float, 40.0_c_float, 40.0_c_float, &
                          10.0_c_float], &
                         [15.0_c_float, 15.0_c_float, 8.0_c_float, 25.0_c_float, 42.0_c_float, 35.0_c_float, &
                          35.0_c_float])
   case default ! a fractional wavy line
      n = 12
      call set_points(n, [5.3_c_float, 18.7_c_float, 31.1_c_float, 44.9_c_float, 58.2_c_float, 70.6_c_float, &
                          83.4_c_float, 96.8_c_float, 109.1_c_float, 122.5_c_float, 135.9_c_float, 148.2_c_float], &
                         [40.1_c_float, 52.3_c_float, 38.8_c_float, 61.2_c_float, 33.4_c_float, 70.9_c_float, &
                          28.6_c_float, 75.5_c_float, 30.2_c_float, 68.1_c_float, 41.7_c_float, 55.0_c_float])
   endselect
   endsubroutine polyline_set

   subroutine cases_polylines()
   !< `AddPolyline`: open and closed, the joins, the caps, the stroke positions, the thicknesses.
   integer(int32) :: id, ifs, ip, it, ij, isp, n, ic !< Counters, points.
   integer(c_int) :: fl, joins(3) !< Flags.
   integer(c_int32_t) :: col !< Colour.
   character(len=64) :: s !< Parameters.

   joins = [0_c_int, ImDrawFlags_JoinMiter, ImDrawFlags_CapSquare]
   do id = 1, 3
      do ifs = 1, 5
         do ip = 1, 6
            call polyline_set(ip, n)
            do it = 1, 7
               do ij = 1, 6
                  do isp = 1, 6
                     fl = ior(joins(mod(ij - 1, 3) + 1), SP(isp))
                     if (ij > 3) fl = ior(fl, ImDrawFlags_Closed)
                     ic = 1 + mod(ip + it + ij, 2)
                     col = merge(COL1, COL2, ic == 1)
                     call begin(D(id), fs(ifs), 'AddPolyline')
                     write(s, '(A,I0,A,F6.3,A,Z8)') 'set', ip, ' t', T(it), ' fl', fl
                     call param(s)
                     call ui_dl_add_polyline(bls(1), px(1:n), py(1:n), col, T(it), fl)
                     call finish()
                  enddo
               enddo
            enddo
         enddo
      enddo
   enddo
   endsubroutine cases_polylines

   subroutine cases_fills()
   !< `AddConvexPolyFilled`, `AddConcavePolyFilled`, `AddTriangleFilled`, `AddQuadFilled`, `AddRectFilledMultiColor`.
   integer(int32) :: id, ifs, k, n, ic, ij !< Counters.
   integer(c_int32_t) :: col, cols(3) !< Colours.
   integer(c_int) :: fl !< Flags.
   character(len=64) :: s !< Parameters.

   cols = [COL1, COL2, COL0]
   do id = 1, 3
      do ifs = 1, 5
         do k = 1, 7
            select case (k)
            case (1) ! a hexagon, clockwise
               n = 6
               call set_points(n, [50.0_c_float, 80.0_c_float, 95.0_c_float, 80.0_c_float, 50.0_c_float, 35.0_c_float], &
                                  [20.0_c_float, 20.0_c_float, 46.0_c_float, 72.0_c_float, 72.0_c_float, 46.0_c_float])
            case (2) ! a sliver (sharp corners: bevels)
               n = 3
               call set_points(n, [10.0_c_float, 200.0_c_float, 12.0_c_float], [10.0_c_float, 14.0_c_float, 16.5_c_float])
            case (3) ! a fractional triangle
               n = 3
               call set_points(n, [10.25_c_float, 70.5_c_float, 30.75_c_float], [80.1_c_float, 95.3_c_float, 140.9_c_float])
            case (4) ! two points (nothing drawn)
               n = 2
               call set_points(n, [10.0_c_float, 70.0_c_float], [80.0_c_float, 95.0_c_float])
            case (5) ! repeated points
               n = 5
               call set_points(n, [10.0_c_float, 60.0_c_float, 60.0_c_float, 60.0_c_float, 10.0_c_float], &
                                  [10.0_c_float, 10.0_c_float, 10.0_c_float, 60.0_c_float, 60.0_c_float])
            case (6) ! an arrow (concave)
               n = 7
               call set_points(n, [10.0_c_float, 40.0_c_float, 40.0_c_float, 60.0_c_float, 40.0_c_float, 40.0_c_float, &
                                   10.0_c_float], &
                                  [15.0_c_float, 15.0_c_float, 8.0_c_float, 25.0_c_float, 42.0_c_float, 35.0_c_float, &
                                   35.0_c_float])
            case default ! a star (concave), fractional
               n = 10
               call set_points(n, [100.0_c_float, 111.8_c_float, 147.6_c_float, 119.1_c_float, 129.4_c_float, &
                                   100.0_c_float, 70.6_c_float, 80.9_c_float, 52.4_c_float, 88.2_c_float], &
                                  [50.0_c_float, 83.8_c_float, 84.5_c_float, 106.2_c_float, 140.5_c_float, &
                                   120.0_c_float, 140.5_c_float, 106.2_c_float, 84.5_c_float, 83.8_c_float])
            endselect
            do ic = 1, 3
               col = cols(ic)
               do ij = 1, 2
                  fl = merge(0_c_int, ImDrawFlags_JoinMiter, ij == 1)
                  call begin(D(id), fs(ifs), 'AddConvexPolyFilled')
                  write(s, '(A,I0,A,I0,A,Z8)') 'set', k, ' col', ic, ' fl', fl
                  call param(s)
                  call ui_dl_add_convex_poly_filled(bls(1), px(1:n), py(1:n), col, fl)
                  call finish()
               enddo
               call begin(D(id), fs(ifs), 'AddConcavePolyFilled')
               write(s, '(A,I0,A,I0)') 'set', k, ' col', ic
               call param(s)
               call ui_dl_add_concave_poly_filled(bls(1), px(1:n), py(1:n), col)
               call finish()
            enddo
         enddo
         ! a collinear polygon (the ear clipping's degenerate case)
         call begin(D(id), fs(ifs), 'AddConcavePolyFilled collinear')
         n = 4
         call set_points(n, [10.0_c_float, 20.0_c_float, 30.0_c_float, 40.0_c_float], &
                            [10.0_c_float, 20.0_c_float, 30.0_c_float, 40.0_c_float])
         call ui_dl_add_concave_poly_filled(bls(1), px(1:n), py(1:n), COL1)
         call finish()
         call begin(D(id), fs(ifs), 'AddTriangleFilled/AddQuadFilled/MultiColor')
         call ui_dl_add_triangle_filled(bls(1), 10.0_c_float, 10.0_c_float, 50.5_c_float, 12.0_c_float, 20.0_c_float, &
                                        44.25_c_float, COL1)
         call ui_dl_add_quad_filled(bls(1), 60.0_c_float, 10.0_c_float, 90.0_c_float, 10.0_c_float, 95.5_c_float, &
                                    40.0_c_float, 58.0_c_float, 42.0_c_float, COL2)
         call ui_dl_add_rect_filled_multicolor(bls(1), 5.0_c_float, 50.0_c_float, 70.5_c_float, 90.0_c_float, &
                                               COL1, COL2, COL0, COL1)
         call ui_dl_add_rect_filled_multicolor(bls(1), 5.0_c_float, 50.0_c_float, 70.5_c_float, 90.0_c_float, &
                                               COL0, COL0, COL0, COL0)
         call finish()
      enddo
   enddo
   endsubroutine cases_fills

   subroutine rect_geometry(k, x0, y0, x1, y1)
   !< Rectangle k.
   integer(int32), intent(in)  :: k              !< Rectangle.
   real(c_float),  intent(out) :: x0, y0, x1, y1 !< Corners.

   select case (k)
   case (1) ! integer
      x0 = 10.0_c_float; y0 = 10.0_c_float; x1 = 60.0_c_float; y1 = 40.0_c_float
   case (2) ! fractional
      x0 = 10.5_c_float; y0 = 10.25_c_float; x1 = 70.75_c_float; y1 = 50.5_c_float
   case (3) ! thin
      x0 = 20.0_c_float; y0 = 20.0_c_float; x1 = 23.0_c_float; y1 = 60.0_c_float
   case (4) ! large
      x0 = 5.0_c_float; y0 = 5.0_c_float; x1 = 205.0_c_float; y1 = 155.0_c_float
   case (5) ! narrower than a pixel
      x0 = 30.0_c_float; y0 = 30.0_c_float; x1 = 30.5_c_float; y1 = 40.0_c_float
   case default ! flat, fractional
      x0 = 40.25_c_float; y0 = 70.0_c_float; x1 = 90.0_c_float; y1 = 70.75_c_float
   endselect
   endsubroutine rect_geometry

   subroutine cases_rects()
   !< `AddRect` and `AddRectFilled`: sizes, roundings (0 to more than half the size), every corner combination,
   !< thicknesses and stroke positions.
   real(c_float),  parameter :: R(7) = [0.0_c_float, 0.1_c_float, 1.0_c_float, 3.0_c_float, 5.5_c_float, 12.0_c_float, &
                                        100.0_c_float] !< Roundings.
   real(c_float),  parameter :: TR(6) = [0.5_c_float, 1.0_c_float, 1.5_c_float, 2.0_c_float, 3.0_c_float, 10.0_c_float] !<
   integer(int32) :: id, ifs, ig, ir, it, icr, isp, ncr !< Counters.
   integer(c_int) :: cr(17), fl !< Corners, flags.
   real(c_float)  :: x0, y0, x1, y1 !< Rectangle.
   character(len=96) :: s !< Parameters.

   cr(1) = 0_c_int
   cr(2) = ImDrawFlags_RoundNone
   do icr = 3, 17
      cr(icr) = int(16 * (icr - 2), c_int)
   enddo
   do id = 1, 3
      do ifs = 1, 5
         do ig = 1, 6
            call rect_geometry(ig, x0, y0, x1, y1)
            do ir = 1, 7
               ncr = merge(1, 17, ir == 1)
               do icr = 1, ncr
                  call begin(D(id), fs(ifs), 'AddRectFilled')
                  write(s, '(A,I0,A,F7.3,A,Z8)') 'rect', ig, ' r', R(ir), ' corners', cr(icr)
                  call param(s)
                  call ui_dl_add_rect_filled(bls(1), x0, y0, x1, y1, COL1, R(ir), cr(icr))
                  call ui_dl_add_rect_filled(bls(1), x0, y0, x1, y1, COL2, R(ir), cr(icr))
                  call finish()
                  do it = 1, 6
                     do isp = 1, 6
                        fl = ior(cr(icr), SP(isp))
                        call begin(D(id), fs(ifs), 'AddRect')
                        write(s, '(A,I0,A,F7.3,A,F6.3,A,Z8)') 'rect', ig, ' r', R(ir), ' t', TR(it), ' fl', fl
                        call param(s)
                        call ui_dl_add_rect(bls(1), x0, y0, x1, y1, COL1, R(ir), TR(it), fl)
                        call finish()
                     enddo
                  enddo
               enddo
            enddo
         enddo
      enddo
   enddo
   endsubroutine cases_rects

   subroutine cases_round()
   !< `AddCircle`, `AddCircleFilled`, `AddNgon`, `AddNgonFilled`, `AddEllipse`, `AddEllipseFilled`.
   real(c_float),  parameter :: RAD(7) = [0.2_c_float, 0.9_c_float, 2.5_c_float, 10.0_c_float, 33.3_c_float, &
                                          120.0_c_float, 300.0_c_float] !< Radii.
   integer(int32), parameter :: SEG(6) = [0_int32, 3_int32, 7_int32, 12_int32, 64_int32, 600_int32] !< Segments.
   integer(int32), parameter :: NG(5) = [2_int32, 3_int32, 5_int32, 8_int32, 33_int32] !< Sides.
   real(c_float),  parameter :: ER(2, 4) = reshape([20.0_c_float, 10.0_c_float, 0.3_c_float, 15.0_c_float, &
                                                    50.0_c_float, 49.5_c_float, 0.2_c_float, 0.4_c_float], [2, 4]) !<
   real(c_float),  parameter :: ROT(2) = [0.0_c_float, 0.7_c_float] !< Rotations.
   integer(int32) :: id, ifs, ir, is, it, isp, k, ie !< Counters.
   real(c_float)  :: cx, cy !< Centre.
   character(len=96) :: s !< Parameters.

   cx = 160.25_c_float
   cy = 150.0_c_float
   do id = 1, 3
      do ifs = 1, 5
         do ir = 1, 7
            do is = 1, 6
               call begin(D(id), fs(ifs), 'AddCircleFilled')
               write(s, '(A,F7.2,A,I0)') 'r', RAD(ir), ' seg', SEG(is)
               call param(s)
               call ui_dl_add_circle_filled(bls(1), cx, cy, RAD(ir), COL1, SEG(is))
               call finish()
               do it = 1, 7
                  do isp = 1, 6
                     call begin(D(id), fs(ifs), 'AddCircle')
                     write(s, '(A,F7.2,A,I0,A,F6.3,A,Z8)') 'r', RAD(ir), ' seg', SEG(is), ' t', T(it), ' fl', SP(isp)
                     call param(s)
                     call ui_dl_add_circle(bls(1), cx, cy, RAD(ir), COL2, SEG(is), T(it), SP(isp))
                     call finish()
                  enddo
               enddo
            enddo
            do k = 1, 5
               call begin(D(id), fs(ifs), 'AddNgonFilled')
               write(s, '(A,F7.2,A,I0)') 'r', RAD(ir), ' n', NG(k)
               call param(s)
               call ui_dl_add_ngon_filled(bls(1), cx, cy, RAD(ir), COL1, NG(k))
               call finish()
               do it = 1, 7
                  do isp = 1, 6
                     call begin(D(id), fs(ifs), 'AddNgon')
                     write(s, '(A,F7.2,A,I0,A,F6.3,A,Z8)') 'r', RAD(ir), ' n', NG(k), ' t', T(it), ' fl', SP(isp)
                     call param(s)
                     call ui_dl_add_ngon(bls(1), cx, cy, RAD(ir), COL1, NG(k), T(it), SP(isp))
                     call finish()
                  enddo
               enddo
            enddo
         enddo
         do ie = 1, 4
            do k = 1, 2
               do is = 1, 3
                  call begin(D(id), fs(ifs), 'AddEllipseFilled')
                  write(s, '(A,I0,A,F4.1,A,I0)') 'e', ie, ' rot', ROT(k), ' seg', SEG(is)
                  call param(s)
                  call ui_dl_add_ellipse_filled(bls(1), cx, cy, ER(1, ie), ER(2, ie), COL2, ROT(k), SEG(is))
                  call finish()
                  do it = 1, 7
                     do isp = 1, 6
                        call begin(D(id), fs(ifs), 'AddEllipse')
                        write(s, '(A,I0,A,F4.1,A,I0,A,F6.3,A,Z8)') 'e', ie, ' rot', ROT(k), ' seg', SEG(is), ' t', T(it), &
                                                                   ' fl', SP(isp)
                        call param(s)
                        call ui_dl_add_ellipse(bls(1), cx, cy, ER(1, ie), ER(2, ie), COL1, ROT(k), SEG(is), T(it), SP(isp))
                        call finish()
                     enddo
                  enddo
               enddo
            enddo
         enddo
      enddo
   enddo
   endsubroutine cases_round

   subroutine cases_shapes()
   !< `AddTriangle`, `AddQuad`, `AddBezierCubic`, `AddBezierQuadratic`.
   integer(int32), parameter :: SEG(3) = [0_int32, 1_int32, 10_int32] !< Segments.
   integer(int32) :: id, ifs, it, isp, is, k !< Counters.
   integer(c_int) :: fl !< Flags.
   character(len=96) :: s !< Parameters.

   do id = 1, 3
      do ifs = 1, 5
         do it = 1, 7
            do isp = 1, 6
               call begin(D(id), fs(ifs), 'AddTriangle/AddQuad')
               write(s, '(A,F6.3,A,Z8)') 't', T(it), ' fl', SP(isp)
               call param(s)
               call ui_dl_add_triangle(bls(1), 10.0_c_float, 10.0_c_float, 80.5_c_float, 14.0_c_float, 30.0_c_float, &
                                       70.25_c_float, COL1, T(it), SP(isp))
               call ui_dl_add_quad(bls(1), 100.0_c_float, 10.0_c_float, 180.0_c_float, 10.0_c_float, 185.5_c_float, &
                                   60.0_c_float, 95.0_c_float, 62.0_c_float, COL2, T(it), SP(isp))
               call finish()
               do is = 1, 3
                  do k = 1, 3
                     fl = SP(isp)
                     if (k == 2) fl = ior(fl, ImDrawFlags_CapSquare)
                     if (k == 3) fl = ior(fl, ImDrawFlags_JoinMiter)
                     call begin(D(id), fs(ifs), 'AddBezierCubic/Quadratic')
                     write(s, '(A,F6.3,A,Z8,A,I0)') 't', T(it), ' fl', fl, ' seg', SEG(is)
                     call param(s)
                     call ui_dl_add_bezier_cubic(bls(1), 10.0_c_float, 100.0_c_float, 60.5_c_float, 20.0_c_float, &
                                                 120.0_c_float, 190.25_c_float, 200.0_c_float, 110.0_c_float, COL1, T(it), &
                                                 SEG(is), fl)
                     call ui_dl_add_bezier_quadratic(bls(1), 10.0_c_float, 200.0_c_float, 150.5_c_float, 120.0_c_float, &
                                                     220.0_c_float, 260.75_c_float, COL2, T(it), SEG(is), fl)
                     call finish()
                  enddo
               enddo
            enddo
         enddo
      enddo
   enddo
   endsubroutine cases_shapes

   subroutine cases_paths()
   !< The path API: arcs (automatic and explicit segments, reversed, beyond a turn, below and above the table's
   !< radius cutoff), the table's arcs in twelfths, elliptical arcs, rectangles with corners, merged duplicates, the
   !< Bezier curves from the path, the fills and the stroke.
   real(c_float),  parameter :: RAD(5) = [0.1_c_float, 5.0_c_float, 20.0_c_float, 80.0_c_float, 200.0_c_float] !< Radii.
   real(c_float),  parameter :: AA(2, 8) = reshape([0.0_c_float, 1.5_c_float, 0.3_c_float, 4.0_c_float,      &
                                                    -1.0_c_float, 2.0_c_float, 3.0_c_float, 0.5_c_float,      &
                                                    0.0_c_float, 6.2831855_c_float, 1.0_c_float, 1.0_c_float, &
                                                    -7.0_c_float, 7.0_c_float, 2.0_c_float, -4.5_c_float], [2, 8]) !<
   integer(int32), parameter :: A12(2, 8) = reshape([0, 3, 3, 6, 0, 12, -3, 9, 9, -3, 5, 27, -14, -2, 6, 6], [2, 8]) !<
   real(c_float),  parameter :: R(5) = [0.0_c_float, 0.2_c_float, 3.0_c_float, 7.5_c_float, 100.0_c_float] !< Roundings.
   integer(int32) :: id, ifs, ir, ia, is, k, ig, icr !< Counters.
   integer(c_int) :: cr !< Corners.
   real(c_float)  :: x0, y0, x1, y1 !< Rectangle.
   character(len=96) :: s !< Parameters.

   do id = 1, 3
      do ifs = 1, 5
         do ir = 1, 5
            do ia = 1, 8
               do is = 1, 2
                  do k = 1, 2
                     call begin(D(id), fs(ifs), 'PathArcTo')
                     write(s, '(A,F7.2,A,2F8.3,A,I0,A,I0)') 'r', RAD(ir), ' a', AA(:, ia), ' seg', 5 * (is - 1), ' end', k
                     call param(s)
                     call ui_dl_path_line_to(bls(1), 240.0_c_float, 180.0_c_float)
                     call ui_dl_path_arc_to(bls(1), 240.5_c_float, 180.25_c_float, RAD(ir), AA(1, ia), AA(2, ia), &
                                            5_int32 * (is - 1_int32))
                     if (k == 1) then
                        call ui_dl_path_stroke(bls(1), COL1, 1.5_c_float, 0_c_int)
                     else
                        call ui_dl_path_fill_convex(bls(1), COL2, 0_c_int)
                     endif
                     call finish()
                  enddo
               enddo
               call begin(D(id), fs(ifs), 'PathArcToFast')
               write(s, '(A,F7.2,A,2(1X,I0))') 'r', RAD(ir), ' a12', A12(:, ia)
               call param(s)
               call ui_dl_path_arc_to_fast(bls(1), 200.0_c_float, 150.0_c_float, RAD(ir), A12(1, ia), A12(2, ia))
               call ui_dl_path_stroke(bls(1), COL1, 2.0_c_float, ImDrawFlags_Closed)
               call finish()
               call begin(D(id), fs(ifs), 'PathEllipticalArcTo')
               write(s, '(A,F7.2,A,2F8.3)') 'r', RAD(ir), ' a', AA(:, ia)
               call param(s)
               call ui_dl_path_elliptical_arc_to(bls(1), 200.0_c_float, 150.0_c_float, RAD(ir), 0.5_c_float * RAD(ir), &
                                                 0.3_c_float, AA(1, ia), AA(2, ia), 0_int32)
               call ui_dl_path_stroke(bls(1), COL2, 1.0_c_float, 0_c_int)
               call finish()
            enddo
         enddo
         do ig = 1, 6
            call rect_geometry(ig, x0, y0, x1, y1)
            do ir = 1, 5
               do icr = 1, 17
                  cr = int(16 * (icr - 2), c_int)
                  if (icr == 1) cr = ImDrawFlags_RoundNone
                  call begin(D(id), fs(ifs), 'PathRect')
                  write(s, '(A,I0,A,F7.2,A,Z8)') 'rect', ig, ' r', R(ir), ' corners', cr
                  call param(s)
                  call ui_dl_path_rect(bls(1), x0, y0, x1, y1, R(ir), cr)
                  call ui_dl_path_fill_convex(bls(1), COL1, ImDrawFlags_JoinMiter)
                  call ui_dl_path_rect(bls(1), x0, y0, x1, y1, R(ir), cr)
                  call ui_dl_path_stroke(bls(1), COL2, 1.25_c_float, ImDrawFlags_Closed)
                  call finish()
               enddo
            enddo
         enddo
         call begin(D(id), fs(ifs), 'PathLineToMergeDuplicate/Bezier/FillConcave/Clear')
         call ui_dl_path_line_to_merge_duplicate(bls(1), 10.0_c_float, 10.0_c_float)
         call ui_dl_path_line_to_merge_duplicate(bls(1), 10.0_c_float, 10.0_c_float)
         call ui_dl_path_line_to_merge_duplicate(bls(1), 40.5_c_float, 12.0_c_float)
         call ui_dl_path_bezier_cubic_curve_to(bls(1), 80.0_c_float, 90.0_c_float, 120.0_c_float, -20.0_c_float, &
                                               160.0_c_float, 50.0_c_float, 0_int32)
         call ui_dl_path_bezier_quadratic_curve_to(bls(1), 200.0_c_float, 120.0_c_float, 100.0_c_float, 150.0_c_float, &
                                                   0_int32)
         call ui_dl_path_stroke(bls(1), COL1, 2.5_c_float, ior(ImDrawFlags_Closed, ImDrawFlags_StrokeCenter))
         call ui_dl_path_line_to(bls(1), 10.0_c_float, 15.0_c_float)
         call ui_dl_path_line_to(bls(1), 40.0_c_float, 15.0_c_float)
         call ui_dl_path_line_to(bls(1), 40.0_c_float, 8.0_c_float)
         call ui_dl_path_line_to(bls(1), 60.0_c_float, 25.0_c_float)
         call ui_dl_path_line_to(bls(1), 40.0_c_float, 42.0_c_float)
         call ui_dl_path_line_to(bls(1), 40.0_c_float, 35.0_c_float)
         call ui_dl_path_line_to(bls(1), 10.0_c_float, 35.0_c_float)
         call ui_dl_path_fill_concave(bls(1), COL2)
         call ui_dl_path_line_to(bls(1), 1.0_c_float, 1.0_c_float)
         call ui_dl_path_clear(bls(1))
         call ui_dl_path_line_to(bls(1), 5.0_c_float, 5.0_c_float)
         call ui_dl_path_line_to(bls(1), 5.0_c_float, 5.0_c_float)
         call ui_dl_path_stroke(bls(1), COL1, 1.0_c_float, 0_c_int)
         call finish()
      enddo
   enddo
   endsubroutine cases_paths

   subroutine cases_images()
   !< `AddImage`, `AddImageQuad`, `AddImageRounded`: the current texture and another one (pushed and popped).
   real(c_float),  parameter :: R(5) = [0.0_c_float, 0.3_c_float, 4.0_c_float, 9.5_c_float, 30.0_c_float] !< Roundings.
   type(tex_pair)        :: other !< Another texture.
   integer(int32) :: id, ifs, ir, icr, k !< Counters.
   integer(c_int) :: cr !< Corners.
   type(c_ptr)    :: td !< Texture data.
   integer(c_long_long) :: ti !< Texture id.
   character(len=96) :: s !< Parameters.

   other%TexData = c_null_ptr
   other%TexID = 77_c_long_long
   do id = 1, 3
      do ifs = 1, 5
         do k = 1, 2
            td = merge(atlas%TexData, other%TexData, k == 1)
            ti = merge(atlas%TexID, other%TexID, k == 1)
            call begin(D(id), fs(ifs), 'AddImage/AddImageQuad')
            write(s, '(A,I0)') 'tex', k
            call param(s)
            call ui_dl_add_image(bls(1), td, ti, 10.0_c_float, 10.0_c_float, 74.5_c_float, 58.0_c_float, 0.1_c_float, &
                                 0.2_c_float, 0.9_c_float, 0.7_c_float, COL1)
            call ui_dl_add_image_quad(bls(1), td, ti, [100.0_c_float, 150.0_c_float, 140.0_c_float, 95.0_c_float], &
                                      [10.0_c_float, 20.0_c_float, 80.0_c_float, 60.0_c_float], &
                                      [0.0_c_float, 1.0_c_float, 1.0_c_float, 0.0_c_float], &
                                      [0.0_c_float, 0.0_c_float, 1.0_c_float, 1.0_c_float], COL2)
            call ui_dl_add_image(bls(1), td, ti, 10.0_c_float, 10.0_c_float, 74.5_c_float, 58.0_c_float, 0.0_c_float, &
                                 0.0_c_float, 1.0_c_float, 1.0_c_float, COL0)
            call finish()
            do ir = 1, 5
               do icr = 1, 17
                  cr = int(16 * (icr - 2), c_int)
                  if (icr == 1) cr = ImDrawFlags_RoundNone
                  call begin(D(id), fs(ifs), 'AddImageRounded')
                  write(s, '(A,I0,A,F6.2,A,Z8)') 'tex', k, ' r', R(ir), ' corners', cr
                  call param(s)
                  call ui_dl_add_image_rounded(bls(1), td, ti, 20.5_c_float, 30.0_c_float, 120.0_c_float, 101.25_c_float, &
                                               0.25_c_float, 0.75_c_float, 0.75_c_float, 0.25_c_float, COL1, R(ir), cr)
                  call finish()
               enddo
            enddo
         enddo
      enddo
   enddo
   endsubroutine cases_images

   subroutine cases_state()
   !< The clip rectangles' stack (intersected, merged back), the textures', the draw flags', and the channels.
   integer(int32) :: id, ifs, k !< Counters.

   do id = 1, 3
      do ifs = 1, 5
         call begin(D(id), fs(ifs), 'clip stack')
         call draw_both(1)
         call ui_dl_push_clip_rect(bls(1), 10.0_c_float, 10.0_c_float, 100.0_c_float, 100.0_c_float, .false.)
         call draw_both(2)
         call ui_dl_push_clip_rect(bls(1), 50.0_c_float, 50.5_c_float, 200.0_c_float, 200.0_c_float, .true.)
         call draw_both(3)
         call ui_dl_pop_clip_rect(bls(1))
         call draw_both(4)
         call ui_dl_push_clip_rect(bls(1), 300.0_c_float, 300.0_c_float, 200.0_c_float, 200.0_c_float, .true.)
         call ui_dl_pop_clip_rect(bls(1))
         call draw_both(5)
         call ui_dl_pop_clip_rect(bls(1))
         call ui_dl_push_clip_rect(bls(1), 0.0_c_float, 0.0_c_float, real(W, c_float), real(H, c_float), .false.)
         call draw_both(6)
         call finish()
         call begin(D(id), fs(ifs), 'texture stack, draw flags')
         call ui_dl_push_texture(bls(1), c_null_ptr, 5_c_long_long)
         call draw_both(1)
         call ui_dl_push_draw_flag(bls(1), ImDrawFlags_AALines, .false.)
         call draw_both(2)
         call ui_dl_push_draw_flag(bls(1), ImDrawFlags_StrokeLegacy, .true.)
         call draw_both(3)
         call ui_dl_pop_draw_flag(bls(1))
         call ui_dl_pop_texture(bls(1))
         call draw_both(4)
         call ui_dl_pop_draw_flag(bls(1))
         call ui_dl_push_texture(bls(1), c_null_ptr, 6_c_long_long)
         call ui_dl_pop_texture(bls(1))
         call draw_both(5)
         call finish()
         do k = 1, 3
            call begin(D(id), fs(ifs), 'channels')
            call draw_both(1)
            call ui_dl_channels_split(bls(1), 4_int32)
            if (k == 3) then ! split and merged with nothing drawn
               call ui_dl_channels_merge(bls(1))
               call draw_both(2)
               call finish()
               cycle
            endif
            call set_channel(1)
            call draw_both(2)
            call set_channel(3)
            call ui_dl_push_clip_rect(bls(1), 20.0_c_float, 20.0_c_float, 220.0_c_float, 120.0_c_float, .true.)
            call draw_both(3)
            call set_channel(0)
            call draw_both(4)
            call set_channel(1)
            call draw_both(5)
            if (k == 2) then
               call ui_dl_pop_clip_rect(bls(1))
               call set_channel(2)
               call draw_both(6)
            endif
            call ui_dl_channels_merge(bls(1))
            call draw_both(1)
            call finish()
         enddo
      enddo
   enddo
   endsubroutine cases_state

   subroutine set_channel(k)
   !< Channel k current on both lists.
   integer(int32), intent(in) :: k !< Channel.

   call ui_dl_channels_set_current(bls(1), k)
   endsubroutine set_channel

   subroutine draw_both(k)
   !< A few primitives (k selects them) on both lists.
   integer(int32), intent(in) :: k !< Selection.
   real(c_float)              :: o !< Offset.

   o = 7.0_c_float * real(k, c_float)
   call ui_dl_add_rect_filled(bls(1), o, o, o + 40.5_c_float, o + 30.0_c_float, COL1, 4.0_c_float, 0_c_int)
   call ui_dl_add_circle(bls(1), o + 60.0_c_float, o + 20.0_c_float, 12.0_c_float, COL2, 0_int32, 1.5_c_float, 0_c_int)
   call ui_dl_add_line(bls(1), o, o + 50.0_c_float, o + 90.0_c_float, o + 70.0_c_float, COL1, 1.0_c_float, 0_c_int)
   endsubroutine draw_both

   subroutine cases_callbacks()
   !< `AddCallback` (G3, H7: the samplers' callbacks FIGURE puts around a user image): on an empty and on a used
   !< command, twice in a row, last, before a clip rectangle and a texture change (the empty command after it not merged
   !< back into the callback), inside channels (a channel's first and last command a callback: never merged, never
   !< popped, a draw command after the merge), at each pixel density and flag set.
   integer(int32) :: id, ifs, k !< Counters.

   do id = 1, 3
      do ifs = 1, 5
         do k = 1, 5
            call begin(D(id), fs(ifs), 'AddCallback')
            write(label, '(A,A,I0)') trim(label), ' kind ', k
            call both_callback(k)
            call draw_both(1)
            call both_callback(mod(k, 5_int32) + 1_int32)
            call both_callback(k)
            call draw_both(2)
            call both_callback(k)
            call finish()
         enddo
         call begin(D(id), fs(ifs), 'AddCallback around the clip and texture stacks')
         call draw_both(1)
         call both_callback(2)
         call ui_dl_push_clip_rect(bls(1), 10.0_c_float, 10.0_c_float, 100.0_c_float, 100.0_c_float, .true.)
         call both_callback(1)
         call draw_both(2)
         call ui_dl_pop_clip_rect(bls(1))
         call both_callback(3)
         call ui_dl_push_texture(bls(1), c_null_ptr, 77_c_long_long)
         call both_callback(4)
         call draw_both(3)
         call ui_dl_pop_texture(bls(1))
         call both_callback(1)
         call ui_dl_push_clip_rect(bls(1), 0.0_c_float, 0.0_c_float, 50.0_c_float, 50.0_c_float, .false.)
         call ui_dl_pop_clip_rect(bls(1))
         call draw_both(4)
         call finish()
         do k = 1, 4
            call begin(D(id), fs(ifs), 'AddCallback in channels')
            write(label, '(A,A,I0)') trim(label), ' layout ', k
            call draw_both(1)
            call ui_dl_channels_split(bls(1), 3_int32)
            call set_channel(1)
            if (k == 1 .or. k == 3) call both_callback(2)
            call draw_both(2)
            if (k >= 2) call both_callback(1)
            call set_channel(2)
            if (k /= 2) call both_callback(5)
            if (k <= 2) call draw_both(3)
            if (k == 4) call both_callback(3)
            call set_channel(0)
            if (k == 3) call both_callback(4)
            call draw_both(4)
            call ui_dl_channels_merge(bls(1))
            if (k == 4) call draw_both(5)
            call finish()
         enddo
      enddo
   enddo
   endsubroutine cases_callbacks

   subroutine both_callback(k)
   !< A callback on the list: B's k-th kind.
   integer(int32), intent(in) :: k !< 1 to 5: reset, from the texture, linear, nearest, a program's own.

   select case (k)
   case (1)
      call ui_dl_add_callback(bls(1), RENDER_RESET)
   case (2)
      call ui_dl_add_callback(bls(1), RENDER_SAMPLER_FROM_TEXTURE)
   case (3)
      call ui_dl_add_callback(bls(1), RENDER_SAMPLER_LINEAR)
   case (4)
      call ui_dl_add_callback(bls(1), RENDER_SAMPLER_NEAREST)
   case default
      call ui_dl_add_callback(bls(1), RENDER_CALLBACK)
   endselect
   endsubroutine both_callback

   subroutine cases_big()
   !< More than 65535 vertices: the vertex offsets (`ImDrawFlags_UseVtxOffset`), with and without channels; the 16-bit
   !< wrap reached by discs (figure_drawlist's fill), by polylines and by pixel-aligned rounded rectangles (reserved
   !< here) and by concave fills.
   integer(int32) :: id, k, i, j, n, m !< Counters, points.
   real(c_float)  :: x, y !< A shape's place.

   do id = 1, 2
      do k = 1, 5
         call begin(D(id), fs(1), 'more than 65535 vertices')
         write(label, '(A,A,I0)') trim(label), ' kind ', k
         if (k == 2 .or. k == 5) then
            call ui_dl_channels_split(bls(1), 2_int32)
         endif
         m = 30
         if (k >= 3) m = 60
         do j = 1, m
            do i = 1, m
               x = 4.0_c_float * real(i, c_float) + 0.25_c_float
               y = 4.0_c_float * real(j, c_float) + 0.5_c_float
               if (k == 2 .or. k == 5) call set_channel(mod(i + j, 2))
               select case (k)
               case (1, 2)
                  call ui_dl_add_circle_filled(bls(1), x, y, 30.0_c_float, COL1, 64_int32)
                  if (mod(i, 7) == 0) then
                     call ui_dl_add_rect(bls(1), x, y, x + 20.0_c_float, y + 9.0_c_float, COL2, 3.0_c_float, 1.0_c_float, &
                                         0_c_int)
                  endif
               case (3, 5)
                  call polyline_set(6, n)
                  call ui_dl_add_polyline(bls(1), px(1:n), py(1:n), COL1, 1.0_c_float + real(mod(i, 3), c_float), &
                                          int(mod(i + j, 2), c_int) * ImDrawFlags_Closed)
                  call ui_dl_add_rect(bls(1), real(i, c_float), real(j, c_float), real(i + 30, c_float), &
                                      real(j + 20, c_float), COL2, 4.0_c_float, 1.0_c_float, 0_c_int)
               case default
                  call polyline_set(7, n)
                  call ui_dl_add_concave_poly_filled(bls(1), px(1:n), py(1:n), COL1)
                  call ui_dl_add_rect(bls(1), x, y, x + 30.0_c_float, y + 20.0_c_float, COL2, 1.5_c_float, 2.0_c_float, &
                                      ImDrawFlags_StrokeCenter)
               endselect
            enddo
         enddo
         if (k == 2 .or. k == 5) then
            call ui_dl_channels_merge(bls(1))
         endif
         call finish()
      enddo
   enddo
   endsubroutine cases_big

   ! the composed frame

   subroutine compose()
   !< One frame's drawing on B's list, its draw data and picture checked.
   integer(int32) :: n, i !< Points, counter.

   call ui_dl_reset(bls(1), sh)
   call ui_dl_set_pixel_density(bls(1), 1.0_c_float)
   call ui_dl_push_texture(bls(1), atlas%TexData, atlas%TexID)
   call ui_dl_push_clip_rect(bls(1), 0.0_c_float, 0.0_c_float, real(W, c_float), real(H, c_float), .false.)
   call both_rect_filled(10.0_c_float, 10.0_c_float, 110.0_c_float, 60.0_c_float, COL1, 8.0_c_float, 0_c_int)
   call both_rect_filled(120.5_c_float, 10.25_c_float, 230.0_c_float, 60.0_c_float, COL2, 5.5_c_float, 0_c_int)
   call both_rect(240.0_c_float, 10.0_c_float, 340.0_c_float, 60.0_c_float, COL1, 6.0_c_float, 2.0_c_float, 0_c_int)
   call both_rect(350.5_c_float, 10.5_c_float, 460.0_c_float, 60.0_c_float, COL2, 12.0_c_float, 3.5_c_float, &
                  ImDrawFlags_StrokeCenter)
   do i = 1, 6
      call ui_dl_add_circle(bls(1), 40.0_c_float * real(i, c_float), 100.0_c_float, 4.0_c_float * real(i, c_float), COL1, &
                            0_int32, 0.5_c_float * real(i, c_float), 0_c_int)
      call ui_dl_add_circle_filled(bls(1), 40.0_c_float * real(i, c_float) + 240.0_c_float, 100.0_c_float, &
                                   3.0_c_float * real(i, c_float), COL2, 0_int32)
   enddo
   call polyline_set(6, n)
   do i = 1, n
      py(i) = py(i) + 100.0_c_float
   enddo
   call ui_dl_add_polyline(bls(1), px(1:n), py(1:n), COL1, 2.5_c_float, 0_c_int)
   call ui_dl_add_bezier_cubic(bls(1), 170.0_c_float, 140.0_c_float, 220.0_c_float, 220.0_c_float, 300.0_c_float, &
                               120.0_c_float, 350.0_c_float, 200.0_c_float, COL2, 4.0_c_float, 0_int32, 0_c_int)
   call ui_dl_add_ellipse_filled(bls(1), 410.0_c_float, 170.0_c_float, 50.0_c_float, 25.0_c_float, COL1, 0.4_c_float, &
                                 0_int32)
   call ui_dl_add_ngon(bls(1), 60.0_c_float, 290.0_c_float, 40.0_c_float, COL2, 6_int32, 3.0_c_float, 0_c_int)
   call ui_dl_channels_split(bls(1), 2_int32)
   call set_channel(1)
   call ui_dl_push_clip_rect(bls(1), 120.0_c_float, 240.0_c_float, 300.0_c_float, 340.0_c_float, .true.)
   call both_rect_filled(100.0_c_float, 230.0_c_float, 330.0_c_float, 350.0_c_float, COL2, 0.0_c_float, 0_c_int)
   call ui_dl_pop_clip_rect(bls(1))
   call set_channel(0)
   call ui_dl_add_triangle_filled(bls(1), 140.0_c_float, 330.0_c_float, 200.0_c_float, 250.0_c_float, 260.0_c_float, &
                                  330.0_c_float, COL1)
   call ui_dl_channels_merge(bls(1))
   call polyline_set(6, n)
   do i = 1, n
      px(i) = px(i) + 300.0_c_float
      py(i) = py(i) + 240.0_c_float
   enddo
   call ui_dl_add_concave_poly_filled(bls(1), px(1:n), py(1:n), COL1)
   call ui_dl_add_image_rounded(bls(1), atlas%TexData, atlas%TexID, 320.0_c_float, 220.0_c_float, 470.0_c_float, &
                                260.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float, 1.0_c_float, int(z'FFFFFFFF', c_int32_t), &
                                10.0_c_float, 0_c_int)
   call ui_dl_add_callback(bls(1), RENDER_SAMPLER_FROM_TEXTURE)
   call ui_dl_add_image(bls(1), c_null_ptr, USER_TEX, 10.0_c_float, 300.0_c_float, 90.0_c_float, 360.0_c_float, &
                        0.0_c_float, 0.0_c_float, 1.0_c_float, 1.0_c_float, int(z'FFFFFFFF', c_int32_t))
   call ui_dl_add_callback(bls(1), RENDER_RESET)
   call ui_draw_data(fb, bls, 1_int32, [0.0_c_float, 0.0_c_float], [real(W, c_float), real(H, c_float)], &
                     [1.0_c_float, 1.0_c_float])
   call check_composed()
   endsubroutine compose

   subroutine both_rect_filled(x0, y0, x1, y1, col, r, fl)
   !< `AddRectFilled`.
   real(c_float),      intent(in) :: x0, y0, x1, y1 !< Corners.
   integer(c_int32_t), intent(in) :: col            !< Colour.
   real(c_float),      intent(in) :: r              !< Rounding.
   integer(c_int),     intent(in) :: fl             !< Flags.

   call ui_dl_add_rect_filled(bls(1), x0, y0, x1, y1, col, r, fl)
   endsubroutine both_rect_filled

   subroutine both_rect(x0, y0, x1, y1, col, r, t, fl)
   !< `AddRect`.
   real(c_float),      intent(in) :: x0, y0, x1, y1 !< Corners.
   integer(c_int32_t), intent(in) :: col            !< Colour.
   real(c_float),      intent(in) :: r, t           !< Rounding, thickness.
   integer(c_int),     intent(in) :: fl             !< Flags.

   call ui_dl_add_rect(bls(1), x0, y0, x1, y1, col, r, t, fl)
   endsubroutine both_rect

   subroutine check_composed()
   !< The composed frame's draw data (`composed frame: draw data`, the digests of `finish` over its list, with its
   !< commands' kinds) and its picture by figure_render_cpu (`composed frame`) checked; drawn pixels and two sampler
   !< callbacks expected.
   integer(int8), allocatable :: rgb(:)   !< Picture.
   integer(int64)             :: g(2), u(2) !< Digests.
   integer(int32)             :: k, l, c, nvar !< Counters.
   character(len=16)          :: n        !< Text.

   fb%texture_of => test_texture_of
   g = fnv_start()
   u = fnv_start()
   call fnv_word(g, fb%nlists)
   do l = 1_int32, fb%nlists
      associate(b => fb%lists(l))
      call fnv_word(g, b%ncmd)
      call fnv_word(g, size(b%vtx, kind=int32))
      call fnv_word(g, size(b%idx, kind=int32))
      do c = 1_int32, b%ncmd
         do k = 1_int32, 4_int32
            call fnv_word(g, transfer(b%clip(k, c), 0_int32))
         enddo
         call fnv_word(g, b%vtx_offset(c))
         call fnv_word(g, b%idx_offset(c))
         call fnv_word(g, b%count(c))
         call fnv_word(g, b%kind(c))
         call fnv_tex(g, b%tex_data(c), b%tex_id(c))
         if (b%kind(c) /= RENDER_DRAW) ncallback_frame = ncallback_frame + 1_int32
      enddo
      do k = 1_int32, size(b%idx, kind=int32)
         call fnv_word(g, iand(int(b%idx(k), int32), 65535_int32))
      enddo
      do k = 1_int32, size(b%vtx, kind=int32)
         call fnv_word(g, transfer(b%vtx(k)%x, 0_int32))
         call fnv_word(g, transfer(b%vtx(k)%y, 0_int32))
         call fnv_word(g, b%vtx(k)%col)
         call fnv_word(u, transfer(b%vtx(k)%u, 0_int32))
         call fnv_word(u, transfer(b%vtx(k)%v, 0_int32))
      enddo
      endassociate
   enddo
   write(n, '(I0)') fb%nlists
   call expect('composed frame: draw data', 'lists ' // trim(n) // ' geo ' // fnv_hex(g) // ' uv ' // fnv_hex(u))
   allocate(rgb(3 * W * H))
   call cpu%render(fb, W, H, B_CLEAR, rgb)
   call expect_picture('composed frame', rgb, W, H)
   nvar = 0_int32
   do k = 1_int32, W * H
      if (any(rgb(3 * k - 2:3 * k) /= rgb(1:3))) nvar = nvar + 1_int32
   enddo
   write(output_unit, '(A,I0,A,I0)') 'composed frame: pixels drawn: ', nvar, ', sampler callbacks: ', ncallback_frame
   picture_ok = nvar > 1000_int32 .and. ncallback_frame == 2_int32
   endsubroutine check_composed

   function test_texture_of(tex_data, tex_id, t) result(found)
   !< The composed frame's textures: the user texture (4 x 3, nearest), or the core's atlas.
   type(c_ptr),          intent(in)  :: tex_data !< The atlas' record, or null.
   integer(c_long_long), intent(in)  :: tex_id   !< A user texture's id.
   type(render_texture), intent(out) :: t        !< Its pixels.
   logical                           :: found    !< It has pixels.

   if (tex_id == USER_TEX) then
      t%width = 4_int32
      t%height = 3_int32
      t%channels = 4_int32
      t%pixels => user_rgba
      t%smooth = .false.
      found = .true.
   else
      found = ui_texture_of(tex_data, tex_id, t)
   endif
   endfunction test_texture_of
endmodule figure_test_ui_drawlist_lib

!< figure_test_ui_drawlist, Implementation B's draw lists, call by call, checked to the bit against values recorded.
program figure_test_ui_drawlist
!< figure_test_ui_drawlist, Implementation B's draw lists, call by call, checked to the bit against values recorded.
!<
!< szaghi/figure#15 P17 (figure_ui_drawlist), P27 (K12): checked against the values recorded from B where it equalled
!< Dear ImGui's ImDrawList given the same calls (figure_test_expect, src/tests/data/sbs). Headless, one frame open:
!< B's shared tables (`ArcFastVtx`, `CircleSegmentCounts`, `ArcFastRadiusCutoff`); then every primitive over a grid of
!< parameters (pixel densities 1, 2 and 1.5; five flag sets: the context's, without anti-aliasing, with anti-aliased
!< line ends, legacy strokes, no baked corners; sizes, thicknesses below 1, 1, fractional and above, roundings 0 to
!< more than half the size, every corner combination, segment counts automatic and explicit, open and closed paths,
!< every stroke position, caps and joins, degenerate inputs, transparent colours), drawn into B's list: the commands,
!< vertices and indices to the bit, as digests per group of cases (the clip and texture stacks, the draw flags'
!< stack, the channels and lists past 65535 vertices included). Last, one composed frame drawn on B's list: its draw
!< data and its picture by figure_render_cpu (no pixel more than 2 apart), with pixels drawn and two sampler callbacks.
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object
use figure_testing, only : test_mouse_move
use figure_test_expect, only : expect_done, expect_init
use figure_test_ui_drawlist_lib, only : setup, run_cases, compose, picture_ok, ncase, nshared_fail, nvtx_total, &
                                        nidx_total, ncmd_total, W, H

implicit none
type(app_object) :: app            !< Application.
logical          :: test_passed(4) !< Shared tables, cases, composed frame, the recorded checks.

! the data recorded again (2026-12-26) once a counter-clockwise filled polygon is drawn as its reverse (the draw list's
! winding rule): the projected quads that arrive counter-clockwise are anti-aliased now; a new name, the old data removed
! (none overwritten)
call expect_init('figure_test_ui_drawlist_winding')
call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
if (.not. app%next_frame()) error stop 'figure_test_ui_drawlist: next_frame returned false in headless mode'
call setup()
call run_cases()
write(output_unit, '(A,I0,A,3(1X,I0))') 'cases checked: ', ncase, '; vertices, indices, commands:', nvtx_total, &
                                        nidx_total, ncmd_total
call compose()
call app%destroy()
call expect_done(test_passed(4))

test_passed(1) = nshared_fail == 0_int32
test_passed(2) = ncase > 0_int32
test_passed(3) = picture_ok
write(output_unit, '(A,*(L2))') 'figure_test_ui_drawlist checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1
endprogram figure_test_ui_drawlist
