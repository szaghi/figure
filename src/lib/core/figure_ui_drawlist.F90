!< figure_ui_drawlist, Implementation B's draw lists: Dear ImGui's `ImDrawList` (paths, shapes, commands) built in Fortran.
module figure_ui_drawlist
!< figure_ui_drawlist, Implementation B's draw lists: Dear ImGui's `ImDrawList` (paths, shapes, commands) built in Fortran.
!<
!< szaghi/figure#15 P17, Implementation B of the core. A `ui_draw_list` is what Dear ImGui 1.93's `ImDrawList` is to a
!< window: its vertices and indices, its draw commands (clip rectangle, texture, vertex offset, index offset, count),
!< the stacks of clip rectangles, textures and draw flags, the path being built and the channels (`ChannelsSplit`,
!< `ChannelsSetCurrent`, `ChannelsMerge`: what tables and plots draw out of order; a `ui_draw_splitter` is an
!< `ImDrawListSplitter` of its own, `ui_splitter_split`, `ui_splitter_set_current`, `ui_splitter_merge`,
!< `ui_splitter_reorder`: a table's; every channel is a slot of the list's, so that tables nest).
!< It builds on figure_drawlist's `draw_list` (src/lib, shared with the plot path): its vertices (`draw_vert`,
!< `ImDrawVert`'s layout), its indices
!< (0-based in their batch), its batches (a batch is a run of vertices whose 16-bit indices count from one
!< `VtxOffset`: a new batch is Dear ImGui's `PrimReserve` past 65535 vertices with `ImDrawFlags_UseVtxOffset`, which
!< FIGURE always sets as its renderers declare `ImGuiBackendFlags_RendererHasVtxOffset`) and its bit-exact primitives
!< (`AddLine`, `AddConvexPolyFilled`, `AddTriangleFilled`, `AddRectFilledMultiColor`, `PrimRect`, `PrimQuadUV`).
!<
!< Every primitive gives the vertices, the indices and the draw commands Dear ImGui gives for the same call from the
!< same state (imgui_draw.cpp: `_AddPolyline`, `AddRect` with its pixel-aligned, baked-corner and tiny-rounding forms,
!< `AddRectFilled` with rounding, `AddCircle`, `AddNgon`, `AddEllipse`, the Bezier curves, the images,
!< `AddConcavePolyFilled`'s ear clipping, the path API with `_PathArcToFastEx`'s table, `PathArcTo`'s automatic segment
!< count, the curves' tessellation tolerance and `PathRect`'s corners), in `real(c_float)` arithmetic in the C++'s
!< order (no fused multiply-add: the `-fortran` modes build without it, as the native layer); `cosf`, `sinf` and
!< `acosf` are libm's, bound from C, as the C++ calls them. A primitive reserves its room once and writes the
!< vertices and indices in place (#16 D2), giving back what it did not use, as `PrimReserve`/`PrimUnreserve`.
!<
!< The state a list reads is a `ui_draw_shared` (Dear ImGui's `ImDrawListSharedData`: the white pixel's and the lines'
!< and the baked corners' texture coordinates, the tessellation errors, the arc table `ArcFastVtx`, the circle segment
!< counts, the initial flags, the full-screen clip rectangle), copied into the list by `ui_dl_reset`
!< (`_ResetForNewFrame`); `ui_dl_set_pixel_density` is `_SetPixelDensity`. Textures are referenced as Dear ImGui's
!< `ImTextureRef`: a texture's data (an opaque `c_ptr`, null for a plain id) and its id.
!<
!< `ui_draw_data` gathers a frame's lists, in drawing order, into a `render_frame` (figure_render) as Dear ImGui's
!< `ImDrawData` holds them: each list's vertices and indices in place (the indices converted once to 16 bits), its
!< commands, the display position and size and the framebuffer scale; `ui_draw_data_begin` and `ui_draw_data_add` do
!< it a list at a time (the lists of a context's windows). The lists must have the `target` attribute. Primitives
!< written into `l%dl` outside this module (figure_ui_font's text) are counted by `ui_dl_prim_done`, the room reserved
!< there and not written (figure_core's runs) given back by `ui_dl_prim_unreserve`; `ui_dl_prim_rect_uv` is
!< `PrimRectUV` (a glyph's quad). Indices written as 16-bit patterns straight into `l%idx16`
!< (figure_core's runs of plot primitives, szaghi/figure#16 D2: `ui_dl_idx16_room`) are claimed with `ui_dl_idx16_mark`:
!< their places are skipped by the conversion (`l%dl%idx` holds nothing there) until the list's indices move (a channel
!< or a splitter's channel set, which copies them into `l%dl%idx` first) or the list is reset; `ui_dl_idx16_cut` drops
!< the claims past the places given back.
!<
!< A command may be a callback (`AddCallback`, `ui_dl_add_callback`): no indices, its kind in `callback`
!< (figure_render's `RENDER_RESET`, `RENDER_SAMPLER_FROM_TEXTURE`, `RENDER_SAMPLER_LINEAR`, `RENDER_SAMPLER_NEAREST`:
!< the platform io's `DrawCallback_*` a renderer registers; `RENDER_DRAW` for none), handed to the renderer as the
!< frame's command kind. Callbacks split commands and are never merged, popped as unused or given a texture, as Dear
!< ImGui's.
use, intrinsic :: iso_c_binding, only : c_associated, c_float, c_int, c_int16_t, c_int32_t, c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_cimgui_enums, only : ImDrawFlags_AAFill, ImDrawFlags_AALineEnds, ImDrawFlags_AALines,                        &
                                ImDrawFlags_AllowTexForRoundCorners_, ImDrawFlags_CapSquare, ImDrawFlags_Closed,         &
                                ImDrawFlags_InvalidMask_, ImDrawFlags_JoinMiter, ImDrawFlags_RoundAll,                   &
                                ImDrawFlags_RoundBottom, ImDrawFlags_RoundBottomLeft, ImDrawFlags_RoundBottomRight,      &
                                ImDrawFlags_RoundLeft, ImDrawFlags_RoundMask_, ImDrawFlags_RoundNone,                    &
                                ImDrawFlags_RoundRight, ImDrawFlags_RoundTop, ImDrawFlags_RoundTopLeft,                  &
                                ImDrawFlags_RoundTopRight, ImDrawFlags_StrokeCenter, ImDrawFlags_StrokeCenterBiased,     &
                                ImDrawFlags_StrokeInside, ImDrawFlags_StrokeLegacy, ImDrawFlags_StrokeMask_,             &
                                ImDrawFlags_StrokeOutside, ImDrawFlags_UseTexForRoundCorners
use figure_drawlist, only : draw_list, draw_vert, dl_convex_poly_filled, dl_line, dl_open, dl_prim_rect, dl_quad_uv, &
                            dl_rect_filled_multicolor, dl_reserve, dl_reset, dl_ring_area2, dl_unreserve,         &
                            dl_vtx_current, DL_LINE_TEXTURES, DL_BATCH_VERTICES
use figure_render, only : render_frame, render_list, RENDER_DRAW

implicit none
private
public :: ui_draw_shared, ui_draw_list, ui_cmd_buffer, ui_channel
public :: ui_shared_init, ui_shared_set_circle_max_error
public :: ui_dl_reset, ui_dl_set_pixel_density, ui_dl_set_flags, ui_dl_push_draw_flag, ui_dl_pop_draw_flag
public :: ui_dl_push_clip_rect, ui_dl_push_clip_rect_fullscreen, ui_dl_pop_clip_rect
public :: ui_dl_push_texture, ui_dl_pop_texture, ui_dl_set_texture, ui_dl_add_draw_cmd, ui_dl_pop_unused_draw_cmd
public :: ui_dl_add_callback
public :: ui_dl_vtx_current, ui_dl_calc_circle_auto_segment_count
public :: ui_dl_channels_split, ui_dl_channels_set_current, ui_dl_channels_merge
public :: ui_draw_splitter, ui_splitter_clear, ui_splitter_split, ui_splitter_set_current, ui_splitter_merge
public :: ui_splitter_reorder
public :: ui_dl_path_clear, ui_dl_path_line_to, ui_dl_path_line_to_merge_duplicate, ui_dl_path_arc_to
public :: ui_dl_path_arc_to_fast, ui_dl_path_elliptical_arc_to, ui_dl_path_bezier_cubic_curve_to
public :: ui_dl_path_bezier_quadratic_curve_to, ui_dl_path_rect, ui_dl_path_fill_convex, ui_dl_path_fill_concave
public :: ui_dl_path_stroke
public :: ui_dl_add_line, ui_dl_add_line_h, ui_dl_add_line_v, ui_dl_add_polyline, ui_dl_add_convex_poly_filled
public :: ui_dl_add_concave_poly_filled, ui_dl_add_rect, ui_dl_add_rect_filled, ui_dl_add_rect_filled_multicolor
public :: ui_dl_add_quad, ui_dl_add_quad_filled, ui_dl_add_triangle, ui_dl_add_triangle_filled
public :: ui_dl_add_circle, ui_dl_add_circle_filled, ui_dl_add_ngon, ui_dl_add_ngon_filled
public :: ui_dl_add_ellipse, ui_dl_add_ellipse_filled, ui_dl_add_bezier_cubic, ui_dl_add_bezier_quadratic
public :: ui_dl_add_image, ui_dl_add_image_quad, ui_dl_add_image_rounded
public :: ui_draw_data, ui_draw_data_begin, ui_draw_data_add, ui_dl_prim_done, ui_dl_prim_unreserve, ui_dl_prim_rect_uv
public :: ui_dl_idx16_room, ui_dl_idx16_mark, ui_dl_idx16_cut
public :: UI_ARCFAST_SIZE, UI_CIRCLE_COUNTS, UI_TEX_LINES, UI_TEX_CORNERS

integer(int32), parameter :: UI_ARCFAST_SIZE = 48_int32  !< IM_DRAWLIST_ARCFAST_TABLE_SIZE (= _SAMPLE_MAX).
integer(int32), parameter :: UI_CIRCLE_COUNTS = 64_int32 !< `CircleSegmentCounts`' size.
integer(int32), parameter :: UI_TEX_LINES = 46_int32     !< `TexUvLines`' size: widths 0 to 32, 13 detailed ones.
integer(int32), parameter :: UI_TEX_CORNERS = 64_int32   !< `TexUvCorners`' size: 16 roundings by 4 thicknesses.
integer(int32), parameter :: ARC_Q = 12_int32            !< A quarter of the arc table.
integer(int32), parameter :: SEG_MIN = 4_int32           !< IM_DRAWLIST_CIRCLE_AUTO_SEGMENT_MIN.
integer(int32), parameter :: SEG_MAX = 512_int32         !< IM_DRAWLIST_CIRCLE_AUTO_SEGMENT_MAX.
integer(int32), parameter :: CORNERS_ROUNDING_MAX = 16_int32 !< IM_DRAWLIST_TEX_CORNERS_ROUNDING_MAX.
integer(int32), parameter :: CORNERS_THICKNESS_MAX = 4_int32 !< IM_DRAWLIST_TEX_CORNERS_THICKNESS_MAX.
integer(int32), parameter :: TEX_LINES_WIDTH_MAX = 32_int32  !< IM_DRAWLIST_TEX_LINES_WIDTH_MAX.
integer(int32), parameter :: TEX_LINES_DETAILED_WIDTH = 4_int32 !< IM_DRAWLIST_TEX_LINES_DETAILED_WIDTH.
integer(int32), parameter :: TEX_LINES_SAMPLE_COUNT = 4_int32   !< IM_DRAWLIST_TEX_LINES_SAMPLE_COUNT.
integer(int32), parameter :: FLAG_STACK = 3_int32        !< `_DrawFlagsStack`'s depth.
real(c_float),  parameter :: IM_PI = 3.14159265358979323846_c_float !< IM_PI, as a float.
real(c_float),  parameter :: MITER_ANGLE_LIMIT = -0.9999619_c_float !< IM_POLYLINE_MITER_ANGLE_LIMIT.
real(c_float),  parameter :: MITER_LIMIT = 4.0_c_float   !< IM_POLYLINE_MITER_LIMIT.
real(c_float),  parameter :: FLT_MAX = huge(1.0_c_float) !< FLT_MAX.
integer(int64), parameter :: ALPHA_MASK = 4278190080_int64 !< IM_COL32_A_MASK, 0xFF000000.
integer(int64), parameter :: U32 = 4294967296_int64        !< 2**32.

type :: ui_draw_shared
   !< `ImDrawListSharedData`: the state the lists read (`ui_dl_reset` copies it into a list).
   real(c_float)  :: uv_white(2) = 0.0_c_float                     !< `TexUvWhitePixel`.
   real(c_float)  :: uv_lines(4, UI_TEX_LINES) = 0.0_c_float       !< `TexUvLines`: u0, u1, v, 1/thickness.
   integer(int32) :: n_lines = 0_int32                             !< Lines' textures known (0: none).
   real(c_float)  :: uv_corners(4, UI_TEX_CORNERS) = 0.0_c_float   !< `TexUvCorners`: u0, v0, u1, v1.
   real(c_float)  :: curve_max_error = 1.12_c_float                !< `CurveTessellationMaxError` [pixels].
   real(c_float)  :: circle_max_error = 0.0_c_float                !< `CircleTessellationMaxError` [pixels].
   real(c_float)  :: arc_fast(2, 0:UI_ARCFAST_SIZE - 1) = 0.0_c_float !< `ArcFastVtx`: cos, sin of i/48 of a turn.
   real(c_float)  :: arc_fast_cutoff = 0.0_c_float                 !< `ArcFastRadiusCutoff` [pixels].
   integer(int32) :: circle_counts(0:UI_CIRCLE_COUNTS - 1) = 0_int32 !< `CircleSegmentCounts`.
   integer(c_int) :: initial_flags = 0_c_int                       !< `InitialDrawFlags`.
   real(c_float)  :: clip_fullscreen(4) = 0.0_c_float              !< `ClipRectFullscreen`: x0, y0, x1, y1.
endtype ui_draw_shared

type :: ui_cmd_buffer
   !< A channel's draw commands (`ImDrawCmd`s), a structure of arrays.
   integer(int32)                    :: n = 0_int32       !< Commands.
   integer(int32)                    :: cap = 0_int32     !< Room.
   real(c_float),        allocatable :: clip(:,:)         !< (4, cap): `ClipRect`.
   type(c_ptr),          allocatable :: tex_data(:)       !< `TexRef._TexData`.
   integer(c_long_long), allocatable :: tex_id(:)         !< `TexRef._TexID`.
   integer(int32),       allocatable :: vtx_offset(:)     !< `VtxOffset`.
   integer(int32),       allocatable :: idx_offset(:)     !< `IdxOffset`.
   integer(int32),       allocatable :: count(:)          !< `ElemCount`.
   integer(int32),       allocatable :: callback(:)       !< `UserCallback`: RENDER_DRAW (none) or the callback's kind.
endtype ui_cmd_buffer

type :: ui_channel
   !< `ImDrawChannel`: one of a list's channel slots, its commands always and its indices saved (`ui_draw_list`'s `ch`).
   type(ui_cmd_buffer)         :: cmd               !< Commands (also while current: the list's current ones).
   integer(c_int), allocatable :: idx(:)            !< Indices saved: all of them while not current, the first
                                                    !< `l%saved` while current (the others in the list's `dl%idx`).
   integer(int32)              :: nidx = 0_int32    !< Indices (while not current).
   integer(int32)              :: idx_cap = 0_int32 !< `size(idx)` (0 not allocated yet).
endtype ui_channel

type :: ui_draw_list
   !< A draw list, `ImDrawList`.
   type(draw_list)                   :: dl                     !< Vertices, the current channel's indices, batches,
                                                               !< fringe, white pixel, lines' textures, flags.
   type(ui_draw_shared)              :: sh                     !< The shared state, as of the last reset.
   integer(c_int)                    :: flags = 0_c_int        !< `Flags`.
   real(c_float)                     :: hdr_clip(4) = 0.0_c_float !< `_CmdHeader.ClipRect`.
   type(c_ptr)                       :: hdr_tex_data = c_null_ptr !< `_CmdHeader.TexRef._TexData`.
   integer(c_long_long)              :: hdr_tex_id = 0_c_long_long !< `_CmdHeader.TexRef._TexID`.
   integer(int32)                    :: hdr_vtx_offset = 0_int32 !< `_CmdHeader.VtxOffset`.
   real(c_float),        allocatable :: clip_stack(:,:)        !< `_ClipRectStack`, (4, room).
   integer(int32)                    :: nclip = 0_int32        !< ... depth.
   type(c_ptr),          allocatable :: tex_stack_data(:)      !< `_TextureStack`: data.
   integer(c_long_long), allocatable :: tex_stack_id(:)        !< ... ids.
   integer(int32)                    :: ntex = 0_int32         !< ... depth.
   integer(c_int)                    :: flag_stack(FLAG_STACK) = 0_c_int !< `_DrawFlagsStack`.
   integer(int32)                    :: nflag = 0_int32        !< ... depth.
   real(c_float),        allocatable :: path_x(:)              !< `_Path`: abscissae.
   real(c_float),        allocatable :: path_y(:)              !< ... ordinates.
   integer(int32)                    :: npath = 0_int32        !< ... points.
   type(ui_channel),     allocatable :: ch(:)                  !< Channel slots: slot 1 the list's own, the others
                                                               !< taken by splits (`_Splitter`'s and splitters'
                                                               !< `_Channels`), as a stack.
   integer(int32)                    :: nslot = 1_int32        !< Slots in use.
   integer(int32)                    :: cur = 1_int32          !< The current slot (its commands `ch(cur)%cmd`, its
                                                               !< indices in `dl%idx`).
   integer(int32)                    :: saved = 0_int32        !< The current slot's first indices also in its `idx`,
                                                               !< which `dl%idx` may no longer hold.
   integer(int32)                    :: nch = 1_int32          !< `_Splitter._Count`.
   integer(int32)                    :: bcur = 1_int32         !< `_Splitter._Current` + 1.
   integer(int32)                    :: bslot0 = 1_int32       !< `_Splitter`'s channel 0: the slot current at the split.
   integer(int32)                    :: bnslot = 1_int32       !< Slots in use before the split (channel k > 0 is slot
                                                               !< bnslot + k).
   integer(int32),       allocatable :: mwk(:)                 !< Work: the slots merged, in order.
   real(c_float),        allocatable :: wk(:,:)                !< Work: a polyline's normals and squared lengths.
   integer(int32),       allocatable :: iwk(:)                 !< Work: the ear clipping's nodes and lists.
   integer(c_int16_t),   allocatable :: idx16(:)               !< The indices handed to a renderer (16 bits).
   integer(int32),       allocatable :: r16(:,:)               !< (2, room): places whose indices are in `idx16` only.
   integer(int32)                    :: n16 = 0_int32          !< ... ranges, in increasing order.
endtype ui_draw_list

type :: ui_draw_splitter
   !< An `ImDrawListSplitter` of its own (a table's `DrawSplitter`), apart from the list's built-in channels: its
   !< channels are slots of the list's (`ui_draw_list`'s `ch`), channel 0 the slot current at the split, the others
   !< taken on top of the slots in use, so that splitters nest (a table in a table's cell) as Dear ImGui's do. Setting a
   !< channel saves the indices written since the last set into the current slot and makes the new one current (its
   !< indices are written on in the list's `dl%idx`): no storage moved, allocated or freed.
   integer(int32), allocatable :: map(:)          !< `_Channels`: each channel's slot (map(1) is channel 0's).
   integer(int32), allocatable :: tmp(:)          !< Slots being reordered (`DrawChannelsTempMergeBuffer`).
   integer(int32)              :: nch = 1_int32   !< `_Count`.
   integer(int32)              :: cur = 1_int32   !< `_Current` + 1.
   integer(int32)              :: nslot = 1_int32 !< The list's slots in use before the split (given back by the merge).
endtype ui_draw_splitter

interface
   pure function c_cosf(x) result(r) bind(C, name='cosf')
   !< C's `cosf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Angle [radians].
   real(c_float)        :: r !< Cosine.
   endfunction c_cosf

   pure function c_sinf(x) result(r) bind(C, name='sinf')
   !< C's `sinf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Angle [radians].
   real(c_float)        :: r !< Sine.
   endfunction c_sinf

   pure function c_acosf(x) result(r) bind(C, name='acosf')
   !< C's `acosf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Cosine.
   real(c_float)        :: r !< Angle [radians].
   endfunction c_acosf
endinterface

contains
   ! the shared state

   subroutine ui_shared_init(sh, circle_max_error, curve_max_error)
   !< `ImDrawListSharedData()`: the arc table, then the circle tessellation (`SetCircleTessellationMaxError`) and the
   !< curves' (`CurveTessellationMaxError`); Dear ImGui's style defaults are 0.30 and 1.12 pixels.
   type(ui_draw_shared), intent(inout) :: sh               !< Shared state.
   real(c_float),        intent(in)    :: circle_max_error !< Circles' maximum error [pixels], > 0.
   real(c_float),        intent(in)    :: curve_max_error  !< Curves' maximum error [pixels], > 0.
   real(c_float)                       :: a                !< Angle.
   integer(int32)                      :: i                !< Sample.

   do i = 0_int32, UI_ARCFAST_SIZE - 1_int32
      a = ((real(i, c_float) * 2.0_c_float) * IM_PI) / real(UI_ARCFAST_SIZE, c_float)
      sh%arc_fast(1, i) = c_cosf(a)
      sh%arc_fast(2, i) = c_sinf(a)
   enddo
   sh%circle_max_error = 0.0_c_float
   call ui_shared_set_circle_max_error(sh, circle_max_error)
   sh%curve_max_error = curve_max_error
   endsubroutine ui_shared_init

   subroutine ui_shared_set_circle_max_error(sh, max_error)
   !< `SetCircleTessellationMaxError`: the segment counts of radii 0 to 63 and the arc table's radius cutoff.
   type(ui_draw_shared), intent(inout) :: sh        !< Shared state.
   real(c_float),        intent(in)    :: max_error !< Maximum error [pixels], > 0.
   integer(int32)                      :: i         !< Radius.

   if (sh%circle_max_error == max_error) return
   sh%circle_max_error = max_error
   do i = 0_int32, UI_CIRCLE_COUNTS - 1_int32
      if (i > 0_int32) then
         sh%circle_counts(i) = iand(circle_segments(real(i, c_float), max_error), 255_int32) ! (ImU8)
      else
         sh%circle_counts(i) = UI_ARCFAST_SIZE
      endif
   enddo
   sh%arc_fast_cutoff = max_error / (1.0_c_float - c_cosf(IM_PI / real(UI_ARCFAST_SIZE, c_float)))
   endsubroutine ui_shared_set_circle_max_error

   ! the list's state

   subroutine ui_dl_reset(l, sh)
   !< `_ResetForNewFrame`: the list emptied (its storage kept), one empty command, the stacks and the path cleared, the
   !< channels merged first if split; the shared state copied in and the flags set to its initial ones. The pixel
   !< density stays (`ui_dl_set_pixel_density`; a new list's is 1).
   type(ui_draw_list),   intent(inout) :: l  !< List.
   type(ui_draw_shared), intent(in)    :: sh !< Shared state.

   if (l%nch > 1_int32) call ui_dl_channels_merge(l)
   l%n16 = 0_int32
   l%sh = sh
   call dl_reset(l%dl)
   call dl_open(l%dl, 0_int32)
   l%flags = sh%initial_flags
   l%dl%flags = l%flags
   l%dl%uv_white = sh%uv_white
   l%dl%n_lines = min(sh%n_lines, DL_LINE_TEXTURES)
   if (l%dl%n_lines > 0_int32) l%dl%uv_lines(:, 1:l%dl%n_lines) = sh%uv_lines(:, 1:l%dl%n_lines)
   l%hdr_clip = 0.0_c_float
   l%hdr_tex_data = c_null_ptr
   l%hdr_tex_id = 0_c_long_long
   l%hdr_vtx_offset = 0_int32
   l%nclip = 0_int32
   l%ntex = 0_int32
   l%nflag = 0_int32
   l%npath = 0_int32
   if (.not. allocated(l%ch)) allocate(l%ch(4))
   l%nslot = 1_int32
   l%cur = 1_int32
   l%saved = 0_int32
   l%nch = 1_int32
   l%bcur = 1_int32
   l%ch(1)%cmd%n = 0_int32
   l%ch(1)%nidx = 0_int32
   call ui_dl_add_draw_cmd(l)
   endsubroutine ui_dl_reset

   subroutine ui_dl_set_pixel_density(l, density)
   !< `_SetPixelDensity`: the fringe is 1/density pixels.
   type(ui_draw_list), intent(inout) :: l       !< List.
   real(c_float),      intent(in)    :: density !< Pixel density (the framebuffer scale), > 0.

   l%dl%fringe = 1.0_c_float / density
   l%dl%inv_fringe = density
   l%dl%fringe_integer = truncated(density)
   endsubroutine ui_dl_set_pixel_density

   subroutine ui_dl_set_flags(l, flags)
   !< The list's `Flags` set (as writing `ImDrawList::Flags`).
   type(ui_draw_list), intent(inout) :: l     !< List.
   integer(c_int),     intent(in)    :: flags !< Flags.

   l%flags = flags
   l%dl%flags = flags
   endsubroutine ui_dl_set_flags

   subroutine ui_dl_push_draw_flag(l, flags, enabled)
   !< `PushDrawFlag`: the flags set or cleared until `ui_dl_pop_draw_flag` (3 deep at most; deeper is ignored).
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(c_int),     intent(in)    :: flags   !< Flags.
   logical,            intent(in)    :: enabled !< Set (true) or clear them.

   if (l%nflag >= FLAG_STACK) return
   l%nflag = l%nflag + 1_int32
   l%flag_stack(l%nflag) = l%flags
   if (enabled) then
      call ui_dl_set_flags(l, ior(l%flags, flags))
   else
      call ui_dl_set_flags(l, iand(l%flags, not(flags)))
   endif
   endsubroutine ui_dl_push_draw_flag

   subroutine ui_dl_pop_draw_flag(l)
   !< `PopDrawFlag`.
   type(ui_draw_list), intent(inout) :: l !< List.

   if (l%nflag <= 0_int32) return
   call ui_dl_set_flags(l, l%flag_stack(l%nflag))
   l%nflag = l%nflag - 1_int32
   endsubroutine ui_dl_pop_draw_flag

   subroutine ui_dl_push_clip_rect(l, x0, y0, x1, y1, intersect)
   !< `PushClipRect`: the clip rectangle (x0, y0)-(x1, y1), intersected with the current one if asked.
   type(ui_draw_list), intent(inout) :: l         !< List.
   real(c_float),      intent(in)    :: x0, y0    !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1    !< Lower-right corner [pixels].
   logical,            intent(in)    :: intersect !< Intersect with the current clip rectangle.
   real(c_float)                     :: cr(4)     !< Clip rectangle.

   cr = [x0, y0, x1, y1]
   if (intersect) then
      if (cr(1) < l%hdr_clip(1)) cr(1) = l%hdr_clip(1)
      if (cr(2) < l%hdr_clip(2)) cr(2) = l%hdr_clip(2)
      if (cr(3) > l%hdr_clip(3)) cr(3) = l%hdr_clip(3)
      if (cr(4) > l%hdr_clip(4)) cr(4) = l%hdr_clip(4)
   endif
   cr(3) = im_max(cr(1), cr(3))
   cr(4) = im_max(cr(2), cr(4))
   if (.not. allocated(l%clip_stack)) allocate(l%clip_stack(4, 16))
   if (l%nclip >= size(l%clip_stack, 2, kind=int32)) call grow_clip(l)
   l%nclip = l%nclip + 1_int32
   l%clip_stack(:, l%nclip) = cr
   l%hdr_clip = cr
   call on_changed_clip_rect(l)
   endsubroutine ui_dl_push_clip_rect

   subroutine ui_dl_push_clip_rect_fullscreen(l)
   !< `PushClipRectFullScreen`: the shared full-screen rectangle.
   type(ui_draw_list), intent(inout) :: l !< List.

   call ui_dl_push_clip_rect(l, l%sh%clip_fullscreen(1), l%sh%clip_fullscreen(2), l%sh%clip_fullscreen(3), &
                             l%sh%clip_fullscreen(4), .false.)
   endsubroutine ui_dl_push_clip_rect_fullscreen

   subroutine ui_dl_pop_clip_rect(l)
   !< `PopClipRect`: the previous clip rectangle (the full-screen one past the stack's bottom).
   type(ui_draw_list), intent(inout) :: l !< List.

   if (l%nclip <= 0_int32) return
   l%nclip = l%nclip - 1_int32
   if (l%nclip == 0_int32) then
      l%hdr_clip = l%sh%clip_fullscreen
   else
      l%hdr_clip = l%clip_stack(:, l%nclip)
   endif
   call on_changed_clip_rect(l)
   endsubroutine ui_dl_pop_clip_rect

   subroutine ui_dl_push_texture(l, tex_data, tex_id)
   !< `PushTexture`: the texture (its data, or null and its id) the next primitives sample.
   type(ui_draw_list),   intent(inout) :: l        !< List.
   type(c_ptr),          intent(in)    :: tex_data !< `ImTextureRef._TexData`.
   integer(c_long_long), intent(in)    :: tex_id   !< `ImTextureRef._TexID`.

   if (.not. allocated(l%tex_stack_id)) allocate(l%tex_stack_data(8), l%tex_stack_id(8))
   if (l%ntex >= size(l%tex_stack_id, kind=int32)) call grow_tex(l)
   l%ntex = l%ntex + 1_int32
   l%tex_stack_data(l%ntex) = tex_data
   l%tex_stack_id(l%ntex) = tex_id
   l%hdr_tex_data = tex_data
   l%hdr_tex_id = tex_id
   call on_changed_texture(l)
   endsubroutine ui_dl_push_texture

   subroutine ui_dl_pop_texture(l)
   !< `PopTexture`.
   type(ui_draw_list), intent(inout) :: l !< List.

   if (l%ntex <= 0_int32) return
   l%ntex = l%ntex - 1_int32
   if (l%ntex == 0_int32) then
      l%hdr_tex_data = c_null_ptr
      l%hdr_tex_id = 0_c_long_long
   else
      l%hdr_tex_data = l%tex_stack_data(l%ntex)
      l%hdr_tex_id = l%tex_stack_id(l%ntex)
   endif
   call on_changed_texture(l)
   endsubroutine ui_dl_pop_texture

   subroutine ui_dl_set_texture(l, tex_data, tex_id, idx_at)
   !< `_SetTexture`: the top of the texture stack replaced (what `PushFont` does, and the atlas when it replaces its
   !< texture). `idx_at`: where a new command starts (default the index count; less when indices were written that
   !< are not counted yet, a text being drawn).
   type(ui_draw_list),   intent(inout)        :: l        !< List.
   type(c_ptr),          intent(in)           :: tex_data !< `ImTextureRef._TexData`.
   integer(c_long_long), intent(in)           :: tex_id   !< `ImTextureRef._TexID`.
   integer(int32),       intent(in), optional :: idx_at   !< A new command's index offset.

   if (same_tex(l%hdr_tex_data, l%hdr_tex_id, tex_data, tex_id)) return
   l%hdr_tex_data = tex_data
   l%hdr_tex_id = tex_id
   if (l%ntex > 0_int32) then
      l%tex_stack_data(l%ntex) = tex_data
      l%tex_stack_id(l%ntex) = tex_id
   endif
   call on_changed_texture(l, idx_at)
   endsubroutine ui_dl_set_texture

   subroutine ui_dl_add_draw_cmd(l, idx_at)
   !< `AddDrawCmd`: a new command of the current header, starting at the current channel's index count (or `idx_at`).
   type(ui_draw_list), intent(inout)        :: l      !< List.
   integer(int32),     intent(in), optional :: idx_at !< Its index offset (default the index count).

   if (present(idx_at)) then
      call add_draw_cmd(l, idx_at)
   else
      call add_draw_cmd(l, l%dl%nidx)
   endif
   endsubroutine ui_dl_add_draw_cmd

   subroutine ui_dl_add_callback(l, kind)
   !< `AddCallback(callback, NULL)`: the current command made a callback of `kind` (figure_render's `RENDER_RESET`,
   !< `RENDER_SAMPLER_*`, `RENDER_CALLBACK`), a new one opened first if the current one has indices; a new draw
   !< command after it (the next primitives never merge into a callback).
   type(ui_draw_list), intent(inout) :: l    !< List.
   integer(int32),     intent(in)    :: kind !< The callback's kind (not RENDER_DRAW).

   associate(c => l%ch(l%cur)%cmd)
      if (c%count(c%n) /= 0_int32) call ui_dl_add_draw_cmd(l)
   endassociate
   associate(c => l%ch(l%cur)%cmd)
      c%callback(c%n) = kind
   endassociate
   call ui_dl_add_draw_cmd(l)
   endsubroutine ui_dl_add_callback

   subroutine ui_dl_pop_unused_draw_cmd(l)
   !< `_PopUnusedDrawCmd`: the trailing empty commands of the current channel removed (a callback is kept).
   type(ui_draw_list), intent(inout) :: l !< List.

   associate(c => l%ch(l%cur)%cmd)
      do while (c%n > 0_int32)
         if (c%count(c%n) /= 0_int32 .or. c%callback(c%n) /= RENDER_DRAW) return
         c%n = c%n - 1_int32
      enddo
   endassociate
   endsubroutine ui_dl_pop_unused_draw_cmd

   pure function ui_dl_vtx_current(l) result(n)
   !< `_VtxCurrentIdx`: the vertices since the current `VtxOffset`.
   type(ui_draw_list), intent(in) :: l !< List.
   integer(int32)                 :: n !< Vertices.

   n = dl_vtx_current(l%dl)
   endfunction ui_dl_vtx_current

   pure function ui_dl_calc_circle_auto_segment_count(l, radius) result(n)
   !< `_CalcCircleAutoSegmentCount`: the segments of a circle of that radius, from the table or computed.
   type(ui_draw_list), intent(in) :: l      !< List.
   real(c_float),      intent(in) :: radius !< Radius [pixels].
   integer(int32)                 :: n      !< Segments.
   real(c_float)                  :: r      !< Radius on screen.
   integer(int32)                 :: k      !< Table index.

   r = radius * l%dl%inv_fringe
   k = int(r + 0.999_c_float, int32)
   if (k >= 0_int32 .and. k < UI_CIRCLE_COUNTS) then
      n = l%sh%circle_counts(k)
   else
      n = circle_segments(r, l%sh%circle_max_error)
   endif
   endfunction ui_dl_calc_circle_auto_segment_count

   ! channels

   subroutine ui_dl_channels_split(l, count)
   !< `ChannelsSplit` (`ImDrawListSplitter::Split`): `count` channels, the current one is channel 0 (not nested): the
   !< current slot is channel 0, the others are slots taken on top of those in use.
   type(ui_draw_list), intent(inout) :: l     !< List.
   integer(int32),     intent(in)    :: count !< Channels.
   integer(int32)                    :: i, s  !< Channel, its slot.

   if (l%nch > 1_int32 .or. count <= 1_int32) return
   call slots_room(l, l%nslot + count - 1_int32)
   l%bslot0 = l%cur
   l%bnslot = l%nslot
   do i = 2_int32, count
      s = l%nslot + i - 1_int32
      l%ch(s)%cmd%n = 0_int32
      l%ch(s)%nidx = 0_int32
   enddo
   l%nslot = l%nslot + count - 1_int32
   l%nch = count
   l%bcur = 1_int32
   endsubroutine ui_dl_channels_split

   subroutine ui_dl_channels_set_current(l, channel)
   !< `ChannelsSetCurrent` (`SetCurrentChannel`): channel `channel` (0-based) receives the next primitives.
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(int32),     intent(in)    :: channel !< Channel, 0 to count - 1.
   integer(int32)                    :: k       !< Its place.

   k = channel + 1_int32
   if (k < 1_int32 .or. k > l%nch .or. k == l%bcur) return
   l%bcur = k
   if (k == 1_int32) then
      call slot_set(l, l%bslot0)
   else
      call slot_set(l, l%bnslot + k - 1_int32)
   endif
   endsubroutine ui_dl_channels_set_current

   subroutine ui_dl_channels_merge(l)
   !< `ChannelsMerge` (`ImDrawListSplitter::Merge`): the channels' commands and indices appended to channel 0's in
   !< order, a channel's first command merged into the previous one when their headers match; their slots given back.
   type(ui_draw_list), intent(inout) :: l !< List.
   integer(int32)                    :: i !< Channel.

   if (l%nch <= 1_int32) return
   l%bcur = 1_int32
   call slot_set(l, l%bslot0) ! ui_dl_channels_set_current(l, 0), channel 0's slot whatever the current one
   call ui_dl_pop_unused_draw_cmd(l)
   call mwk_room(l, l%nch)
   l%mwk(1) = l%cur
   do i = 2_int32, l%nch
      l%mwk(i) = l%bnslot + i - 1_int32
   enddo
   call merge_slots(l, l%nch)
   l%nslot = min(l%nslot, l%bnslot)
   l%nch = 1_int32
   l%bcur = 1_int32
   endsubroutine ui_dl_channels_merge

   ! a splitter of its own (ImDrawListSplitter)

   subroutine ui_splitter_clear(sp)
   !< `ImDrawListSplitter::Clear`: back to one channel, the storage kept.
   type(ui_draw_splitter), intent(inout) :: sp !< Splitter.

   sp%cur = 1_int32
   sp%nch = 1_int32
   endsubroutine ui_splitter_clear

   subroutine ui_splitter_split(sp, l, count)
   !< `ImDrawListSplitter::Split(draw_list, count)`: `count` channels, channel 0 current (the list's current slot, its
   !< commands and indices as they are), the others emptied slots of the list taken on top of those in use.
   type(ui_draw_splitter), intent(inout) :: sp      !< Splitter.
   type(ui_draw_list),     intent(inout) :: l       !< List.
   integer(int32),         intent(in)    :: count   !< Channels.
   integer(int32)                        :: i, s    !< Channel, its slot.

   sp%nch = max(count, 1_int32)
   sp%cur = 1_int32
   if (allocated(sp%map)) then
      if (size(sp%map, kind=int32) < sp%nch) deallocate(sp%map)
   endif
   if (.not. allocated(sp%map)) allocate(sp%map(max(sp%nch, 8_int32)))
   sp%map(1) = l%cur
   sp%nslot = l%nslot
   if (sp%nch == 1_int32) return
   call slots_room(l, l%nslot + sp%nch - 1_int32)
   do i = 2_int32, sp%nch
      s = l%nslot + i - 1_int32
      sp%map(i) = s
      l%ch(s)%cmd%n = 0_int32
      l%ch(s)%nidx = 0_int32
   enddo
   l%nslot = l%nslot + sp%nch - 1_int32
   endsubroutine ui_splitter_split

   subroutine ui_splitter_set_current(sp, l, channel)
   !< `ImDrawListSplitter::SetCurrentChannel(draw_list, idx)`: channel `channel` (0-based)'s slot made the list's current
   !< one; a new command when the header differs.
   type(ui_draw_splitter), intent(inout) :: sp      !< Splitter.
   type(ui_draw_list),     intent(inout) :: l       !< List.
   integer(int32),         intent(in)    :: channel !< Channel, 0 to count - 1.
   integer(int32)                        :: k       !< Its place.

   k = channel + 1_int32
   if (k < 1_int32 .or. k > sp%nch .or. k == sp%cur) return
   sp%cur = k
   call slot_set(l, sp%map(k))
   endsubroutine ui_splitter_set_current

   subroutine ui_splitter_merge(sp, l)
   !< `ImDrawListSplitter::Merge(draw_list)`: the channels' commands and indices appended to the list's in order, a
   !< channel's first command merged into the previous one when their headers match; one channel left, the slots given
   !< back to the list.
   type(ui_draw_splitter), intent(inout) :: sp !< Splitter.
   type(ui_draw_list),     intent(inout) :: l  !< List.
   integer(int32)                        :: i  !< Channel.

   if (sp%nch <= 1_int32) return
   sp%cur = 1_int32
   call slot_set(l, sp%map(1)) ! ui_splitter_set_current(sp, l, 0), channel 0's slot whatever the current one
   call ui_dl_pop_unused_draw_cmd(l)
   call mwk_room(l, sp%nch)
   do i = 1_int32, sp%nch
      l%mwk(i) = sp%map(i)
   enddo
   call merge_slots(l, sp%nch)
   l%nslot = min(l%nslot, sp%nslot)
   sp%nch = 1_int32
   endsubroutine ui_splitter_merge

   subroutine ui_splitter_reorder(sp, first, order)
   !< The channels from place `first` on put in the order `order` (places, 1-based: `order(j)` goes to place
   !< `first + j - 1`), as `TableMergeDrawChannels`' copies through `DrawChannelsTempMergeBuffer`: the slots reordered;
   !< the channels must not be current (channel 0 is).
   type(ui_draw_splitter), intent(inout) :: sp       !< Splitter.
   integer(int32),         intent(in)    :: first    !< First place reordered.
   integer(int32),         intent(in)    :: order(:) !< Places, in their new order.
   integer(int32)                        :: j, n     !< Counter, channels.

   n = size(order, kind=int32)
   if (allocated(sp%tmp)) then
      if (size(sp%tmp, kind=int32) < n) deallocate(sp%tmp)
   endif
   if (.not. allocated(sp%tmp)) allocate(sp%tmp(max(n, 2_int32 * n, 8_int32)))
   do j = 1_int32, n
      sp%tmp(j) = sp%map(order(j))
   enddo
   do j = 1_int32, n
      sp%map(first + j - 1_int32) = sp%tmp(j)
   enddo
   endsubroutine ui_splitter_reorder

   ! the path

   subroutine ui_dl_path_clear(l)
   !< `PathClear`.
   type(ui_draw_list), intent(inout) :: l !< List.

   l%npath = 0_int32
   endsubroutine ui_dl_path_clear

   subroutine ui_dl_path_line_to(l, x, y)
   !< `PathLineTo`: a point appended to the path.
   type(ui_draw_list), intent(inout) :: l    !< List.
   real(c_float),      intent(in)    :: x, y !< Point [pixels].

   call path_push(l, x, y)
   endsubroutine ui_dl_path_line_to

   subroutine ui_dl_path_line_to_merge_duplicate(l, x, y)
   !< `PathLineToMergeDuplicate`: a point appended unless it is the last one (to the bit).
   type(ui_draw_list), intent(inout) :: l    !< List.
   real(c_float),      intent(in)    :: x, y !< Point [pixels].

   if (l%npath > 0_int32) then
      if (same_bits(l%path_x(l%npath), x) .and. same_bits(l%path_y(l%npath), y)) return
   endif
   call path_push(l, x, y)
   endsubroutine ui_dl_path_line_to_merge_duplicate

   subroutine ui_dl_path_arc_to_fast(l, cx, cy, radius, a_min_of_12, a_max_of_12)
   !< `PathArcToFast`: an arc from the arc table, angles in twelfths of a turn (0 east, 3 south, 6 west, 9 north).
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: radius       !< Radius [pixels].
   integer(int32),     intent(in)    :: a_min_of_12  !< First angle [turns/12].
   integer(int32),     intent(in)    :: a_max_of_12  !< Last angle [turns/12].

   if (.not. has_rounding(l, radius)) then
      call path_push(l, cx, cy)
      return
   endif
   call arc_fast_ex(l, cx, cy, radius, (a_min_of_12 * UI_ARCFAST_SIZE) / 12_int32, &
                    (a_max_of_12 * UI_ARCFAST_SIZE) / 12_int32, 0_int32)
   endsubroutine ui_dl_path_arc_to_fast

   subroutine ui_dl_path_arc_to(l, cx, cy, radius, a_min, a_max, num_segments)
   !< `PathArcTo`: an arc from a_min to a_max [radians]; num_segments 0: automatic (the arc table's samples below the
   !< table's radius cutoff, with the arc's ends exact).
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: radius       !< Radius [pixels].
   real(c_float),      intent(in)    :: a_min, a_max !< Angles [radians].
   integer(int32),     intent(in)    :: num_segments !< Segments (0 or less: automatic).
   logical                           :: rev, emit_start, emit_end !< Reverse arc, exact ends.
   integer(int32)                    :: auto, step, cnt, seg !< Segments of a circle, step, steps, arc's segments.
   integer(int32)                    :: smin, smax, mid !< Table samples.
   real(c_float)                     :: fmin, fmax, amin_seg, amax_seg, arc_len !< Samples, angles.

   if (.not. has_rounding(l, radius)) then
      call path_push(l, cx, cy)
      return
   endif
   if (num_segments > 0_int32) then
      call arc_to_n(l, cx, cy, radius, a_min, a_max, num_segments)
      return
   endif
   if (radius <= l%sh%arc_fast_cutoff) then
      rev = a_max < a_min
      auto = ui_dl_calc_circle_auto_segment_count(l, radius)
      call corner_arc_step(auto, step, cnt)
      seg = cnt * 4_int32
      fmin = (real(seg, c_float) * a_min) / (IM_PI * 2.0_c_float)
      fmax = (real(seg, c_float) * a_max) / (IM_PI * 2.0_c_float)
      if (rev) then
         smin = int(im_floor(fmin), int32) * step
         smax = int(real(ceiling(fmax), c_float), int32) * step
         mid = max(smin - smax, 0_int32)
      else
         smin = int(real(ceiling(fmin), c_float), int32) * step
         smax = int(im_floor(fmax), int32) * step
         mid = max(smax - smin, 0_int32)
      endif
      amin_seg = ((real(smin, c_float) * IM_PI) * 2.0_c_float) / real(UI_ARCFAST_SIZE, c_float)
      amax_seg = ((real(smax, c_float) * IM_PI) * 2.0_c_float) / real(UI_ARCFAST_SIZE, c_float)
      emit_start = abs(amin_seg - a_min) >= 1.0e-5_c_float
      emit_end = abs(a_max - amax_seg) >= 1.0e-5_c_float
      if (emit_start) call path_push(l, cx + c_cosf(a_min) * radius, cy + c_sinf(a_min) * radius)
      if (mid > 0_int32) call arc_fast_ex(l, cx, cy, radius, smin, smax, step)
      if (emit_end) call path_push(l, cx + c_cosf(a_max) * radius, cy + c_sinf(a_max) * radius)
   else
      arc_len = abs(a_max - a_min)
      auto = ui_dl_calc_circle_auto_segment_count(l, radius)
      seg = max(int(real(ceiling((real(auto, c_float) * arc_len) / (IM_PI * 2.0_c_float)), c_float), int32), 1_int32)
      call arc_to_n(l, cx, cy, radius, a_min, a_max, seg)
   endif
   endsubroutine ui_dl_path_arc_to

   subroutine ui_dl_path_elliptical_arc_to(l, cx, cy, rx, ry, rot, a_min, a_max, num_segments)
   !< `PathEllipticalArcTo`: an arc of the ellipse of radii (rx, ry) rotated by rot.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: rx, ry       !< Radii [pixels].
   real(c_float),      intent(in)    :: rot          !< Rotation [radians].
   real(c_float),      intent(in)    :: a_min, a_max !< Angles [radians].
   integer(int32),     intent(in)    :: num_segments !< Segments (0 or less: automatic).
   integer(int32)                    :: n, i         !< Segments, point.
   real(c_float)                     :: cr, sr, a, px, py !< Rotation, angle, point.

   n = num_segments
   if (n <= 0_int32) n = ui_dl_calc_circle_auto_segment_count(l, im_max(rx, ry))
   call path_room(l, n + 1_int32)
   cr = c_cosf(rot)
   sr = c_sinf(rot)
   do i = 0_int32, n
      a = a_min + (real(i, c_float) / real(n, c_float)) * (a_max - a_min)
      px = c_cosf(a) * rx
      py = c_sinf(a) * ry
      call path_push(l, ((px * cr) - (py * sr)) + cx, ((px * sr) + (py * cr)) + cy)
   enddo
   endsubroutine ui_dl_path_elliptical_arc_to

   subroutine ui_dl_path_bezier_cubic_curve_to(l, x2, y2, x3, y3, x4, y4, num_segments)
   !< `PathBezierCubicCurveTo`: a cubic Bezier from the path's last point; num_segments 0: tessellated to the curve
   !< tolerance (de Casteljau).
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: x2, y2       !< Second control point [pixels].
   real(c_float),      intent(in)    :: x3, y3       !< Third control point [pixels].
   real(c_float),      intent(in)    :: x4, y4       !< End [pixels].
   integer(int32),     intent(in)    :: num_segments !< Segments (0: automatic).
   real(c_float)                     :: x1, y1, e, t_step, t, u, w1, w2, w3, w4 !< Start, tolerance, parameter, weights.
   integer(int32)                    :: i            !< Step.

   if (l%npath == 0_int32) return
   x1 = l%path_x(l%npath)
   y1 = l%path_y(l%npath)
   if (num_segments == 0_int32) then
      e = (l%sh%curve_max_error * l%dl%fringe) * (l%sh%curve_max_error * l%dl%fringe)
      call bezier_cubic_casteljau(l, x1, y1, x2, y2, x3, y3, x4, y4, e, 0_int32)
   else
      t_step = 1.0_c_float / real(num_segments, c_float)
      do i = 1_int32, num_segments
         t = t_step * real(i, c_float)
         u = 1.0_c_float - t
         w1 = (u * u) * u
         w2 = ((3.0_c_float * u) * u) * t
         w3 = ((3.0_c_float * u) * t) * t
         w4 = (t * t) * t
         call path_push(l, ((w1 * x1 + w2 * x2) + w3 * x3) + w4 * x4, ((w1 * y1 + w2 * y2) + w3 * y3) + w4 * y4)
      enddo
   endif
   endsubroutine ui_dl_path_bezier_cubic_curve_to

   subroutine ui_dl_path_bezier_quadratic_curve_to(l, x2, y2, x3, y3, num_segments)
   !< `PathBezierQuadraticCurveTo`: a quadratic Bezier from the path's last point; num_segments 0: tessellated.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: x2, y2       !< Control point [pixels].
   real(c_float),      intent(in)    :: x3, y3       !< End [pixels].
   integer(int32),     intent(in)    :: num_segments !< Segments (0: automatic).
   real(c_float)                     :: x1, y1, e, t_step, t, u, w1, w2, w3 !< Start, tolerance, parameter, weights.
   integer(int32)                    :: i            !< Step.

   if (l%npath == 0_int32) return
   x1 = l%path_x(l%npath)
   y1 = l%path_y(l%npath)
   if (num_segments == 0_int32) then
      e = (l%sh%curve_max_error * l%dl%fringe) * (l%sh%curve_max_error * l%dl%fringe)
      call bezier_quadratic_casteljau(l, x1, y1, x2, y2, x3, y3, e, 0_int32)
   else
      t_step = 1.0_c_float / real(num_segments, c_float)
      do i = 1_int32, num_segments
         t = t_step * real(i, c_float)
         u = 1.0_c_float - t
         w1 = u * u
         w2 = (2.0_c_float * u) * t
         w3 = t * t
         call path_push(l, (w1 * x1 + w2 * x2) + w3 * x3, (w1 * y1 + w2 * y2) + w3 * y3)
      enddo
   endif
   endsubroutine ui_dl_path_bezier_quadratic_curve_to

   subroutine ui_dl_path_rect(l, ax, ay, bx, by, rounding, flags)
   !< `PathRect`: the rectangle's outline, its corners rounded as the `ImDrawFlags_Round*` flags say (all by default).
   type(ui_draw_list), intent(inout) :: l        !< List.
   real(c_float),      intent(in)    :: ax, ay   !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: bx, by   !< Lower-right corner [pixels].
   real(c_float),      intent(in)    :: rounding !< Corners' radius [pixels].
   integer(c_int),     intent(in)    :: flags    !< `ImDrawFlags`.
   integer(c_int)                    :: f        !< Flags in effect.
   real(c_float)                     :: r, tl, tr, br, bl !< Radius, per corner.
   logical                           :: rnd      !< Rounded.

   f = flags
   r = rounding
   rnd = has_rounding(l, r)
   if (rnd) then
      if (iand(f, ImDrawFlags_RoundMask_) == 0_c_int) f = ior(f, ImDrawFlags_RoundAll)
      call clamp_rounding(f, bx - ax, by - ay, r)
   endif
   if (.not. rnd .or. iand(f, ImDrawFlags_RoundMask_) == ImDrawFlags_RoundNone) then
      call path_push(l, ax, ay)
      call path_push(l, bx, ay)
      call path_push(l, bx, by)
      call path_push(l, ax, by)
   else
      tl = merge(r, 0.0_c_float, iand(f, ImDrawFlags_RoundTopLeft) /= 0_c_int)
      tr = merge(r, 0.0_c_float, iand(f, ImDrawFlags_RoundTopRight) /= 0_c_int)
      br = merge(r, 0.0_c_float, iand(f, ImDrawFlags_RoundBottomRight) /= 0_c_int)
      bl = merge(r, 0.0_c_float, iand(f, ImDrawFlags_RoundBottomLeft) /= 0_c_int)
      call ui_dl_path_arc_to_fast(l, ax + tl, ay + tl, tl, 6_int32, 9_int32)
      call ui_dl_path_arc_to_fast(l, bx - tr, ay + tr, tr, 9_int32, 12_int32)
      call ui_dl_path_arc_to_fast(l, bx - br, by - br, br, 0_int32, 3_int32)
      call ui_dl_path_arc_to_fast(l, ax + bl, by - bl, bl, 3_int32, 6_int32)
   endif
   endsubroutine ui_dl_path_rect

   subroutine ui_dl_path_fill_convex(l, col, flags)
   !< `PathFillConvex`: the path filled as a convex polygon (clockwise), then cleared.
   type(ui_draw_list), intent(inout) :: l     !< List.
   integer(c_int32_t), intent(in)    :: col   !< Colour.
   integer(c_int),     intent(in)    :: flags !< `ImDrawFlags`.

   call convex_fill(l, l%npath, col, flags)
   l%npath = 0_int32
   endsubroutine ui_dl_path_fill_convex

   subroutine ui_dl_path_fill_concave(l, col)
   !< `PathFillConcave`: the path filled as a simple polygon (ear clipping), then cleared.
   type(ui_draw_list), intent(inout) :: l   !< List.
   integer(c_int32_t), intent(in)    :: col !< Colour.

   if (l%npath >= 3_int32) call concave_fill(l, l%path_x, l%path_y, l%npath, col)
   l%npath = 0_int32
   endsubroutine ui_dl_path_fill_concave

   subroutine ui_dl_path_stroke(l, col, thickness, flags)
   !< `PathStroke`: the path stroked (`ImDrawFlags_Closed` closes it), then cleared.
   type(ui_draw_list), intent(inout) :: l         !< List.
   integer(c_int32_t), intent(in)    :: col       !< Colour.
   real(c_float),      intent(in)    :: thickness !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags     !< `ImDrawFlags`.

   if (l%npath >= 2_int32) call polyline(l, l%path_x, l%path_y, l%npath, col, thickness, flags, FLT_MAX)
   l%npath = 0_int32
   endsubroutine ui_dl_path_stroke

   ! the primitives

   subroutine ui_dl_add_line(l, x1, y1, x2, y2, col, thickness, flags)
   !< `AddLine` (figure_drawlist's `dl_line`).
   type(ui_draw_list), intent(inout) :: l         !< List.
   real(c_float),      intent(in)    :: x1, y1    !< Start [pixels].
   real(c_float),      intent(in)    :: x2, y2    !< End [pixels].
   integer(c_int32_t), intent(in)    :: col       !< Colour.
   real(c_float),      intent(in)    :: thickness !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags     !< `ImDrawFlags`.
   integer(int32)                    :: nb, ni    !< Batches, indices before.

   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_line(l%dl, x1, y1, x2, y2, col, thickness, flags)
   call prim_done(l, nb, ni)
   endsubroutine ui_dl_add_line

   subroutine ui_dl_add_line_h(l, min_x, max_x, y, col, thickness, flags)
   !< `AddLineH`: a horizontal line at y, its thickness inside (below) by default; a rectangle when pixel-aligned.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: min_x, max_x !< Abscissae [pixels].
   real(c_float),      intent(in)    :: y            !< Ordinate [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   real(c_float),      intent(in)    :: thickness    !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags        !< `ImDrawFlags`.

   call line_hv(l, .true., min_x, max_x, y, col, thickness, flags)
   endsubroutine ui_dl_add_line_h

   subroutine ui_dl_add_line_v(l, x, min_y, max_y, col, thickness, flags)
   !< `AddLineV`: a vertical line at x, its thickness inside (right) by default; a rectangle when pixel-aligned.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: x            !< Abscissa [pixels].
   real(c_float),      intent(in)    :: min_y, max_y !< Ordinates [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   real(c_float),      intent(in)    :: thickness    !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags        !< `ImDrawFlags`.

   call line_hv(l, .false., min_y, max_y, x, col, thickness, flags)
   endsubroutine ui_dl_add_line_v

   subroutine ui_dl_add_polyline(l, px, py, col, thickness, flags)
   !< `AddPolyline`: the points stroked, open or closed (`ImDrawFlags_Closed`), anti-aliased by the lines' textures.
   type(ui_draw_list), intent(inout)          :: l         !< List.
   real(c_float),      intent(in), contiguous :: px(:)     !< Abscissae [pixels].
   real(c_float),      intent(in), contiguous :: py(:)     !< Ordinates [pixels].
   integer(c_int32_t), intent(in)             :: col       !< Colour.
   real(c_float),      intent(in)             :: thickness !< Thickness [pixels].
   integer(c_int),     intent(in)             :: flags     !< `ImDrawFlags`.

   call polyline(l, px, py, size(px, kind=int32), col, thickness, flags, FLT_MAX)
   endsubroutine ui_dl_add_polyline

   subroutine ui_dl_add_convex_poly_filled(l, px, py, col, flags)
   !< `AddConvexPolyFilled` (figure_drawlist's `dl_convex_poly_filled`): points in either winding, anti-aliased with
   !< `AAFill`.
   type(ui_draw_list), intent(inout) :: l     !< List.
   real(c_float),      intent(in)    :: px(:) !< Abscissae [pixels].
   real(c_float),      intent(in)    :: py(:) !< Ordinates [pixels].
   integer(c_int32_t), intent(in)    :: col   !< Colour.
   integer(c_int),     intent(in)    :: flags !< `ImDrawFlags`.
   integer(int32)                    :: nb, ni !< Batches, indices before.

   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_convex_poly_filled(l%dl, px, py, col, flags)
   call prim_done(l, nb, ni)
   endsubroutine ui_dl_add_convex_poly_filled

   subroutine ui_dl_add_concave_poly_filled(l, px, py, col)
   !< `AddConcavePolyFilled`: a simple polygon (no holes, no self-intersection) in either winding, by ear clipping,
   !< anti-aliased with the list's `AAFill`.
   type(ui_draw_list), intent(inout)          :: l     !< List.
   real(c_float),      intent(in), contiguous :: px(:) !< Abscissae [pixels].
   real(c_float),      intent(in), contiguous :: py(:) !< Ordinates [pixels].
   integer(c_int32_t), intent(in)             :: col   !< Colour.

   call concave_fill(l, px, py, size(px, kind=int32), col)
   endsubroutine ui_dl_add_concave_poly_filled

   subroutine ui_dl_add_rect_filled_multicolor(l, x0, y0, x1, y1, col_ul, col_ur, col_br, col_bl)
   !< `AddRectFilledMultiColor` (figure_drawlist's `dl_rect_filled_multicolor`).
   type(ui_draw_list), intent(inout) :: l      !< List.
   real(c_float),      intent(in)    :: x0, y0 !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1 !< Lower-right corner [pixels].
   integer(c_int32_t), intent(in)    :: col_ul, col_ur, col_br, col_bl !< Corners' colours.
   integer(int32)                    :: nb, ni !< Batches, indices before.

   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_rect_filled_multicolor(l%dl, x0, y0, x1, y1, col_ul, col_ur, col_br, col_bl)
   call prim_done(l, nb, ni)
   endsubroutine ui_dl_add_rect_filled_multicolor

   subroutine ui_dl_add_rect_filled(l, x0, y0, x1, y1, col, rounding, flags)
   !< `AddRectFilled`: a rectangle, its corners rounded (baked corner textures where pixel-aligned).
   type(ui_draw_list), intent(inout) :: l        !< List.
   real(c_float),      intent(in)    :: x0, y0   !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1   !< Lower-right corner [pixels].
   integer(c_int32_t), intent(in)    :: col      !< Colour.
   real(c_float),      intent(in)    :: rounding !< Corners' radius [pixels].
   integer(c_int),     intent(in)    :: flags    !< `ImDrawFlags`.
   integer(c_int32_t)                :: c        !< Colour drawn.
   integer(c_int)                    :: f        !< Flags in effect.
   real(c_float)                     :: w, h, md, r !< Width, height, smaller, radius.
   real(c_float)                     :: qx(4), qy(4) !< Corners.
   integer(int32)                    :: sr, cs   !< Radius on screen, corner's size.
   logical                           :: rnd      !< Rounded.

   if (alpha(col) == 0_int64) return
   c = col
   r = rounding
   w = x1 - x0
   h = y1 - y0
   md = im_min(w, h)
   f = ior(flags, l%flags)
   if (iand(f, ImDrawFlags_StrokeMask_) == ImDrawFlags_StrokeLegacy .and. r < 0.5_c_float) then
      call prim_rect(l, x0, y0, x1, y1, c)
      return
   endif
   if (md < l%dl%fringe) then
      if (md < (1.0_c_float / 255.0_c_float) * l%dl%fringe) return
      if (w < l%dl%fringe) then
         c = alpha_multiply(c, w * l%dl%inv_fringe)
         w = l%dl%fringe
      endif
      if (h < l%dl%fringe) then
         c = alpha_multiply(c, h * l%dl%inv_fringe)
         h = l%dl%fringe
      endif
      qx = [x0, x0 + w, x0 + w, x0]
      qy = [y0, y0, y0 + h, y0 + h]
      call ui_dl_add_convex_poly_filled(l, qx, qy, c, ImDrawFlags_JoinMiter)
      return
   endif
   rnd = iand(f, ImDrawFlags_RoundMask_) /= ImDrawFlags_RoundNone .and. has_rounding(l, r)
   if (l%dl%fringe_integer .and. truncated(x0) .and. truncated(y0) .and. truncated(x1) .and. truncated(y1) .and. &
       truncated(r)) then
      if (.not. rnd) then
         call prim_rect(l, x0, y0, x1, y1, c)
         return
      endif
      if (iand(f, ImDrawFlags_RoundMask_) == 0_c_int) f = ior(f, ImDrawFlags_RoundAll)
      call clamp_rounding(f, w, h, r)
      sr = int(r * l%dl%inv_fringe, int32)
      if (sr <= 0_int32) then
         call prim_rect(l, x0, y0, x1, y1, c)
         return
      endif
      if (iand(f, ior(ImDrawFlags_AAFill, ior(ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_AllowTexForRoundCorners_))) &
          == ior(ImDrawFlags_AAFill, ior(ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_AllowTexForRoundCorners_)) &
          .and. sr <= CORNERS_ROUNDING_MAX) then
         cs = sr + 1_int32
         if ((real(cs, c_float) * 2.0_c_float) * l%dl%fringe < md) then
            call rect_filled_baked(l, x0, y0, x1, y1, c, real(cs, c_float) * l%dl%fringe, sr, f)
            return
         endif
      endif
   endif
   if (.not. rnd) then
      qx = [x0, x1, x1, x0]
      qy = [y0, y0, y1, y1]
      call ui_dl_add_convex_poly_filled(l, qx, qy, c, ImDrawFlags_JoinMiter)
   else
      call ui_dl_path_rect(l, x0, y0, x1, y1, r, f)
      call ui_dl_path_fill_convex(l, c, ImDrawFlags_JoinMiter)
   endif
   endsubroutine ui_dl_add_rect_filled

   subroutine ui_dl_add_rect(l, x0, y0, x1, y1, col, rounding, thickness, flags)
   !< `AddRect`: a rectangle's outline, its thickness inside by default (`ImDrawFlags_Stroke*`), its corners rounded;
   !< pixel-aligned outlines as quads or baked corners, thick small roundings as `_AddRectTinyRounding`.
   type(ui_draw_list), intent(inout) :: l         !< List.
   real(c_float),      intent(in)    :: x0, y0    !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1    !< Lower-right corner [pixels].
   integer(c_int32_t), intent(in)    :: col       !< Colour.
   real(c_float),      intent(in)    :: rounding  !< Corners' radius [pixels].
   real(c_float),      intent(in)    :: thickness !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags     !< `ImDrawFlags`.
   integer(c_int)                    :: f, spos   !< Flags in effect, stroke position.
   real(c_float)                     :: ax, ay, bx, by, orr, off, w, h, hm, t !< Outer rectangle, radius, sizes.
   real(c_float)                     :: tl, tr, br, bl, qx(4), qy(4) !< Corners' radii, corners.
   integer(int32)                    :: sr, st, b, kv, ki, sz !< On screen: radius, thickness; reserved room, size.
   logical                           :: rnd       !< Rounded.

   if (iand(flags, ImDrawFlags_InvalidMask_) /= 0_c_int) return
   if (alpha(col) == 0_int64) return
   f = ior(flags, l%flags)
   spos = stroke_pos(f, ImDrawFlags_StrokeInside)
   if (spos == ImDrawFlags_StrokeLegacy) then
      if (iand(f, ImDrawFlags_AALines) /= 0_c_int) then
         call ui_dl_path_rect(l, x0 + 0.5_c_float, y0 + 0.5_c_float, x1 - 0.5_c_float, y1 - 0.5_c_float, rounding, f)
      else
         call ui_dl_path_rect(l, x0 + 0.5_c_float, y0 + 0.5_c_float, x1 - 0.49_c_float, y1 - 0.49_c_float, rounding, f)
      endif
      call ui_dl_path_stroke(l, col, thickness, ior(ior(ImDrawFlags_Closed, ImDrawFlags_JoinMiter), &
                             ior(ImDrawFlags_StrokeCenter, iand(f, not(ImDrawFlags_StrokeMask_)))))
      return
   endif
   rnd = has_rounding(l, rounding)
   off = 0.0_c_float
   if (spos == ImDrawFlags_StrokeCenter) then
      off = thickness * 0.5_c_float
   elseif (spos == ImDrawFlags_StrokeCenterBiased) then
      off = center_biased(l, thickness)
   elseif (spos == ImDrawFlags_StrokeOutside) then
      off = thickness
   endif
   ax = x0 - off
   ay = y0 - off
   bx = x1 + off
   by = y1 + off
   orr = rounding
   if (rnd) orr = orr + off
   w = bx - ax
   h = by - ay
   hm = im_min(w, h) * 0.5_c_float
   if (hm <= thickness) then
      call ui_dl_add_rect_filled(l, ax, ay, bx, by, col, orr, f)
      return
   endif
   if (iand(f, ImDrawFlags_RoundMask_) == 0_c_int) f = ior(f, ImDrawFlags_RoundAll)
   if (rnd) call clamp_rounding(f, w, h, orr)
   if (l%dl%fringe_integer .and. truncated(ax) .and. truncated(ay) .and. truncated(bx) .and. truncated(by) .and. &
       truncated(orr) .and. truncated(thickness)) then
      sr = int(orr * l%dl%inv_fringe, int32)
      st = int(thickness * l%dl%inv_fringe, int32)
      if (st <= 0_int32) return
      if (sr <= 0_int32 .or. iand(f, ImDrawFlags_RoundMask_) == ImDrawFlags_RoundNone) then ! pixel-aligned quads
         t = real(st, c_float) * l%dl%fringe
         call prim_reserve(l, 24_int32, 8_int32, b, kv, ki)
         call put(l, kv, ax, ay, l%dl%uv_white(1), l%dl%uv_white(2), col)
         call put(l, kv, ax + t, ay + t, l%dl%uv_white(1), l%dl%uv_white(2), col)
         call put(l, kv, bx, ay, l%dl%uv_white(1), l%dl%uv_white(2), col)
         call put(l, kv, bx - t, ay + t, l%dl%uv_white(1), l%dl%uv_white(2), col)
         call put(l, kv, bx, by, l%dl%uv_white(1), l%dl%uv_white(2), col)
         call put(l, kv, bx - t, by - t, l%dl%uv_white(1), l%dl%uv_white(2), col)
         call put(l, kv, ax, by, l%dl%uv_white(1), l%dl%uv_white(2), col)
         call put(l, kv, ax + t, by - t, l%dl%uv_white(1), l%dl%uv_white(2), col)
         call tri(l, ki, b, b + 3_int32, b + 1_int32)
         call tri(l, ki, b, b + 2_int32, b + 3_int32)
         call tri(l, ki, b + 2_int32, b + 5_int32, b + 3_int32)
         call tri(l, ki, b + 2_int32, b + 4_int32, b + 5_int32)
         call tri(l, ki, b + 4_int32, b + 7_int32, b + 5_int32)
         call tri(l, ki, b + 4_int32, b + 6_int32, b + 7_int32)
         call tri(l, ki, b + 6_int32, b + 1_int32, b + 7_int32)
         call tri(l, ki, b + 6_int32, b, b + 1_int32)
         return
      endif
      if (iand(f, ior(ImDrawFlags_AALines, ior(ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_AllowTexForRoundCorners_))) &
          == ior(ImDrawFlags_AALines, ior(ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_AllowTexForRoundCorners_)) &
          .and. st < CORNERS_THICKNESS_MAX .and. sr <= CORNERS_ROUNDING_MAX) then
         sz = max(sr, st)
         call rect_baked(l, ax, ay, bx, by, col, real(sz, c_float) * l%dl%fringe, thickness, &
                         st * CORNERS_ROUNDING_MAX + sr, f)
         return
      endif
   endif
   if (.not. rnd .or. iand(f, ImDrawFlags_RoundMask_) == ImDrawFlags_RoundNone) then
      qx = [ax, bx, bx, ax]
      qy = [ay, ay, by, by]
      call polyline(l, qx, qy, 4_int32, col, thickness, &
                    ior(ImDrawFlags_Closed, ior(ImDrawFlags_JoinMiter, ImDrawFlags_StrokeInside)), hm)
      l%npath = 0_int32
   else
      if (thickness + (0.75_c_float * l%dl%fringe) > orr) then
         call rect_tiny_rounding(l, ax, ay, bx, by, col, orr, thickness, f)
         return
      endif
      tl = merge(orr, 0.0_c_float, iand(f, ImDrawFlags_RoundTopLeft) /= 0_c_int)
      tr = merge(orr, 0.0_c_float, iand(f, ImDrawFlags_RoundTopRight) /= 0_c_int)
      br = merge(orr, 0.0_c_float, iand(f, ImDrawFlags_RoundBottomRight) /= 0_c_int)
      bl = merge(orr, 0.0_c_float, iand(f, ImDrawFlags_RoundBottomLeft) /= 0_c_int)
      call ui_dl_path_arc_to_fast(l, ax + tl, ay + tl, tl, 6_int32, 9_int32)
      call ui_dl_path_arc_to_fast(l, bx - tr, ay + tr, tr, 9_int32, 12_int32)
      call ui_dl_path_arc_to_fast(l, bx - br, by - br, br, 0_int32, 3_int32)
      call ui_dl_path_arc_to_fast(l, ax + bl, by - bl, bl, 3_int32, 6_int32)
      call polyline(l, l%path_x, l%path_y, l%npath, col, thickness, ior(ior(ImDrawFlags_Closed, ImDrawFlags_JoinMiter), &
                    ior(ImDrawFlags_StrokeInside, iand(f, not(ImDrawFlags_StrokeMask_)))), hm)
      l%npath = 0_int32
   endif
   endsubroutine ui_dl_add_rect

   subroutine ui_dl_add_quad(l, x1, y1, x2, y2, x3, y3, x4, y4, col, thickness, flags)
   !< `AddQuad`: a quadrilateral's outline, its thickness inside by default.
   type(ui_draw_list), intent(inout) :: l         !< List.
   real(c_float),      intent(in)    :: x1, y1, x2, y2, x3, y3, x4, y4 !< Corners [pixels].
   integer(c_int32_t), intent(in)    :: col       !< Colour.
   real(c_float),      intent(in)    :: thickness !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags     !< `ImDrawFlags`.
   real(c_float)                     :: qx(4), qy(4) !< Corners.
   integer(c_int)                    :: f         !< Flags.

   if (alpha(col) == 0_int64) return
   f = ior(iand(flags, not(ImDrawFlags_StrokeMask_)), stroke_pos(flags, ImDrawFlags_StrokeInside))
   qx = [x1, x2, x3, x4]
   qy = [y1, y2, y3, y4]
   call polyline(l, qx, qy, 4_int32, col, thickness, ior(f, ImDrawFlags_Closed), FLT_MAX)
   endsubroutine ui_dl_add_quad

   subroutine ui_dl_add_quad_filled(l, x1, y1, x2, y2, x3, y3, x4, y4, col)
   !< `AddQuadFilled`: a convex quadrilateral (clockwise).
   type(ui_draw_list), intent(inout) :: l   !< List.
   real(c_float),      intent(in)    :: x1, y1, x2, y2, x3, y3, x4, y4 !< Corners [pixels].
   integer(c_int32_t), intent(in)    :: col !< Colour.
   real(c_float)                     :: qx(4), qy(4) !< Corners.

   if (alpha(col) == 0_int64) return
   qx = [x1, x2, x3, x4]
   qy = [y1, y2, y3, y4]
   call ui_dl_add_convex_poly_filled(l, qx, qy, col, 0_c_int)
   endsubroutine ui_dl_add_quad_filled

   subroutine ui_dl_add_triangle(l, x1, y1, x2, y2, x3, y3, col, thickness, flags)
   !< `AddTriangle`: a triangle's outline, its thickness inside by default.
   type(ui_draw_list), intent(inout) :: l         !< List.
   real(c_float),      intent(in)    :: x1, y1, x2, y2, x3, y3 !< Corners [pixels].
   integer(c_int32_t), intent(in)    :: col       !< Colour.
   real(c_float),      intent(in)    :: thickness !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags     !< `ImDrawFlags`.
   real(c_float)                     :: qx(3), qy(3) !< Corners.
   integer(c_int)                    :: f         !< Flags.

   if (alpha(col) == 0_int64) return
   f = ior(iand(flags, not(ImDrawFlags_StrokeMask_)), stroke_pos(flags, ImDrawFlags_StrokeInside))
   qx = [x1, x2, x3]
   qy = [y1, y2, y3]
   call polyline(l, qx, qy, 3_int32, col, thickness, ior(f, ImDrawFlags_Closed), FLT_MAX)
   endsubroutine ui_dl_add_triangle

   subroutine ui_dl_add_triangle_filled(l, x1, y1, x2, y2, x3, y3, col)
   !< `AddTriangleFilled`.
   type(ui_draw_list), intent(inout) :: l   !< List.
   real(c_float),      intent(in)    :: x1, y1, x2, y2, x3, y3 !< Corners [pixels].
   integer(c_int32_t), intent(in)    :: col !< Colour.
   real(c_float)                     :: qx(3), qy(3) !< Corners.

   if (alpha(col) == 0_int64) return
   qx = [x1, x2, x3]
   qy = [y1, y2, y3]
   call ui_dl_add_convex_poly_filled(l, qx, qy, col, 0_c_int)
   endsubroutine ui_dl_add_triangle_filled

   subroutine ui_dl_add_circle(l, cx, cy, radius, col, num_segments, thickness, flags)
   !< `AddCircle`: a circle's outline, its thickness inside by default; num_segments 0: automatic (the arc table).
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: radius       !< Radius [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   integer(int32),     intent(in)    :: num_segments !< Segments (0 or less: automatic).
   real(c_float),      intent(in)    :: thickness    !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags        !< `ImDrawFlags`.
   integer(c_int)                    :: f, spos      !< Flags in effect, stroke position.
   real(c_float)                     :: r, outer, a_max !< Radius, outer radius, last angle.
   integer(int32)                    :: n            !< Segments.

   if (alpha(col) == 0_int64) return
   f = ior(flags, l%flags)
   spos = stroke_pos(f, ImDrawFlags_StrokeInside)
   r = radius
   if (spos == ImDrawFlags_StrokeLegacy) then
      r = r - 0.5_c_float
      spos = ImDrawFlags_StrokeCenter
   endif
   r = im_max(0.01_c_float, r)
   outer = r
   if (spos == ImDrawFlags_StrokeCenter) then
      outer = r + thickness * 0.5_c_float
   elseif (spos == ImDrawFlags_StrokeCenterBiased) then
      outer = r + center_biased(l, thickness)
   elseif (spos == ImDrawFlags_StrokeOutside) then
      outer = r + thickness
   endif
   if (outer <= thickness) then
      call ui_dl_add_circle_filled(l, cx, cy, outer, col, num_segments)
      return
   endif
   n = num_segments
   if (n <= 0_int32 .and. outer <= l%sh%arc_fast_cutoff) then
      call arc_fast_ex(l, cx, cy, r, 0_int32, UI_ARCFAST_SIZE, UI_ARCFAST_SIZE / ui_dl_calc_circle_auto_segment_count(l, outer))
      l%npath = l%npath - 1_int32
   else
      if (n <= 0_int32) n = ui_dl_calc_circle_auto_segment_count(l, outer)
      n = min(max(n, 3_int32), SEG_MAX)
      a_max = ((IM_PI * 2.0_c_float) * (real(n, c_float) - 1.0_c_float)) / real(n, c_float)
      call ui_dl_path_arc_to(l, cx, cy, r, 0.0_c_float, a_max, n - 1_int32)
   endif
   if (l%npath >= 3_int32) call polyline(l, l%path_x, l%path_y, l%npath, col, thickness, &
                                         ior(ior(ImDrawFlags_Closed, ImDrawFlags_JoinMiter), spos), &
                                         r * approx_apothem(l%npath))
   l%npath = 0_int32
   endsubroutine ui_dl_add_circle

   subroutine ui_dl_add_circle_filled(l, cx, cy, radius, col, num_segments)
   !< `AddCircleFilled`: a disc; num_segments 0: automatic (the arc table).
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: radius       !< Radius [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   integer(int32),     intent(in)    :: num_segments !< Segments (0 or less: automatic).
   integer(c_int32_t)                :: c            !< Colour drawn.
   real(c_float)                     :: r, rmin, a_max !< Radius, smallest, last angle.
   integer(int32)                    :: n            !< Segments.

   if (alpha(col) == 0_int64) return
   c = col
   r = radius
   rmin = (l%dl%fringe * 1.41421356_c_float) * 0.5_c_float
   if (r < rmin) then
      if (r < (1.0_c_float / 255.0_c_float) * rmin) return
      c = alpha_multiply(c, r / rmin)
      r = rmin
   endif
   n = num_segments
   if (n <= 0_int32 .and. r <= l%sh%arc_fast_cutoff) then
      call arc_fast_ex(l, cx, cy, r, 0_int32, UI_ARCFAST_SIZE, 0_int32)
      l%npath = l%npath - 1_int32
   else
      if (n <= 0_int32) n = ui_dl_calc_circle_auto_segment_count(l, r)
      n = min(max(n, 3_int32), SEG_MAX)
      a_max = ((IM_PI * 2.0_c_float) * (real(n, c_float) - 1.0_c_float)) / real(n, c_float)
      call ui_dl_path_arc_to(l, cx, cy, r, 0.0_c_float, a_max, n - 1_int32)
   endif
   call ui_dl_path_fill_convex(l, c, ImDrawFlags_JoinMiter)
   endsubroutine ui_dl_add_circle_filled

   subroutine ui_dl_add_ngon(l, cx, cy, radius, col, num_segments, thickness, flags)
   !< `AddNgon`: a regular polygon's outline of exactly num_segments sides, its thickness inside by default.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: radius       !< Radius [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   integer(int32),     intent(in)    :: num_segments !< Sides (3 or more).
   real(c_float),      intent(in)    :: thickness    !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags        !< `ImDrawFlags`.
   integer(c_int)                    :: f, spos      !< Flags in effect, stroke position.
   real(c_float)                     :: r, outer, ap, a_max !< Radius, outer radius, apothem, last angle.

   if (alpha(col) == 0_int64 .or. num_segments <= 2_int32) return
   f = ior(flags, l%flags)
   spos = stroke_pos(f, ImDrawFlags_StrokeInside)
   r = radius
   if (spos == ImDrawFlags_StrokeLegacy) then
      r = r - 0.5_c_float
      spos = ImDrawFlags_StrokeCenter
   endif
   r = im_max(0.01_c_float, r)
   ap = approx_apothem(num_segments)
   if (r < thickness * 2.0_c_float) then
      outer = r
      if (spos == ImDrawFlags_StrokeCenter) then
         outer = r + thickness * 0.5_c_float
      elseif (spos == ImDrawFlags_StrokeCenterBiased) then
         outer = r + center_biased(l, thickness)
      elseif (spos == ImDrawFlags_StrokeOutside) then
         outer = r + thickness
      endif
      if (outer * ap <= thickness) then
         call ui_dl_add_ngon_filled(l, cx, cy, outer, col, num_segments)
         return
      endif
   endif
   a_max = ((IM_PI * 2.0_c_float) * (real(num_segments, c_float) - 1.0_c_float)) / real(num_segments, c_float)
   call ui_dl_path_arc_to(l, cx, cy, r, 0.0_c_float, a_max, num_segments - 1_int32)
   call polyline(l, l%path_x, l%path_y, l%npath, col, thickness, ior(ior(ImDrawFlags_Closed, ImDrawFlags_JoinMiter), spos), &
                 r * ap)
   l%npath = 0_int32
   endsubroutine ui_dl_add_ngon

   subroutine ui_dl_add_ngon_filled(l, cx, cy, radius, col, num_segments)
   !< `AddNgonFilled`: a regular polygon of exactly num_segments sides, filled.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: radius       !< Radius [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   integer(int32),     intent(in)    :: num_segments !< Sides (3 or more).
   integer(c_int32_t)                :: c            !< Colour drawn.
   real(c_float)                     :: r, d, a_max  !< Radius, diameter, last angle.

   if (alpha(col) == 0_int64 .or. num_segments <= 2_int32) return
   c = col
   r = radius
   d = r * 2.0_c_float
   if (d < l%dl%fringe) then
      if (d < (1.0_c_float / 255.0_c_float) * l%dl%fringe) return
      c = alpha_multiply(c, d * l%dl%inv_fringe)
      r = l%dl%fringe * 0.5_c_float
   endif
   a_max = ((IM_PI * 2.0_c_float) * (real(num_segments, c_float) - 1.0_c_float)) / real(num_segments, c_float)
   call ui_dl_path_arc_to(l, cx, cy, r, 0.0_c_float, a_max, num_segments - 1_int32)
   call ui_dl_path_fill_convex(l, c, ImDrawFlags_JoinMiter)
   endsubroutine ui_dl_add_ngon_filled

   subroutine ui_dl_add_ellipse(l, cx, cy, rx, ry, col, rot, num_segments, thickness, flags)
   !< `AddEllipse`: an ellipse's outline, its thickness inside by default; num_segments 0: automatic.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: rx, ry       !< Radii [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   real(c_float),      intent(in)    :: rot          !< Rotation [radians].
   integer(int32),     intent(in)    :: num_segments !< Segments (0 or less: automatic).
   real(c_float),      intent(in)    :: thickness    !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags        !< `ImDrawFlags`.
   integer(c_int)                    :: spos         !< Stroke position.
   real(c_float)                     :: ex, ey, a_max !< Radii, last angle.
   integer(int32)                    :: n            !< Segments.

   if (alpha(col) == 0_int64) return
   spos = stroke_pos(flags, ImDrawFlags_StrokeInside)
   if (spos == ImDrawFlags_StrokeLegacy) spos = ImDrawFlags_StrokeCenter
   ex = im_max(0.01_c_float, rx)
   ey = im_max(0.01_c_float, ry)
   n = num_segments
   if (n <= 0_int32) n = ui_dl_calc_circle_auto_segment_count(l, im_max(ex, ey))
   a_max = ((IM_PI * 2.0_c_float) * (real(n, c_float) - 1.0_c_float)) / real(n, c_float)
   call ui_dl_path_elliptical_arc_to(l, cx, cy, ex, ey, rot, 0.0_c_float, a_max, n - 1_int32)
   call polyline(l, l%path_x, l%path_y, l%npath, col, thickness, ior(ior(ImDrawFlags_Closed, ImDrawFlags_JoinMiter), spos), &
                 im_min(ex, ey))
   l%npath = 0_int32
   endsubroutine ui_dl_add_ellipse

   subroutine ui_dl_add_ellipse_filled(l, cx, cy, rx, ry, col, rot, num_segments)
   !< `AddEllipseFilled`: an ellipse, filled; num_segments 0: automatic.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: rx, ry       !< Radii [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   real(c_float),      intent(in)    :: rot          !< Rotation [radians].
   integer(int32),     intent(in)    :: num_segments !< Segments (0 or less: automatic).
   integer(c_int32_t)                :: c            !< Colour drawn.
   real(c_float)                     :: dx, dy, md, a_max !< Diameters, smaller, last angle.
   integer(int32)                    :: n            !< Segments.

   if (alpha(col) == 0_int64) return
   c = col
   dx = rx * 2.0_c_float
   dy = ry * 2.0_c_float
   md = im_min(dx, dy)
   if (md < l%dl%fringe) then ! (Dear ImGui then draws the radii as given: its adjusted radii are not used)
      if (md < (1.0_c_float / 255.0_c_float) * l%dl%fringe) return
      if (dx < l%dl%fringe) c = alpha_multiply(c, dx * l%dl%inv_fringe)
      if (dy < l%dl%fringe) c = alpha_multiply(c, dy * l%dl%inv_fringe)
   endif
   n = num_segments
   if (n <= 0_int32) n = ui_dl_calc_circle_auto_segment_count(l, im_max(rx, ry))
   a_max = ((IM_PI * 2.0_c_float) * (real(n, c_float) - 1.0_c_float)) / real(n, c_float)
   call ui_dl_path_elliptical_arc_to(l, cx, cy, rx, ry, rot, 0.0_c_float, a_max, n - 1_int32)
   call ui_dl_path_fill_convex(l, c, 0_c_int)
   endsubroutine ui_dl_add_ellipse_filled

   subroutine ui_dl_add_bezier_cubic(l, x1, y1, x2, y2, x3, y3, x4, y4, col, thickness, num_segments, flags)
   !< `AddBezierCubic`: a cubic Bezier stroked; num_segments 0: tessellated to the curve tolerance.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: x1, y1, x2, y2, x3, y3, x4, y4 !< Control points [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   real(c_float),      intent(in)    :: thickness    !< Thickness [pixels].
   integer(int32),     intent(in)    :: num_segments !< Segments (0: automatic).
   integer(c_int),     intent(in)    :: flags        !< `ImDrawFlags`.

   if (alpha(col) == 0_int64) return
   call path_push(l, x1, y1)
   call ui_dl_path_bezier_cubic_curve_to(l, x2, y2, x3, y3, x4, y4, num_segments)
   call ui_dl_path_stroke(l, col, thickness, flags)
   endsubroutine ui_dl_add_bezier_cubic

   subroutine ui_dl_add_bezier_quadratic(l, x1, y1, x2, y2, x3, y3, col, thickness, num_segments, flags)
   !< `AddBezierQuadratic`: a quadratic Bezier stroked; num_segments 0: tessellated to the curve tolerance.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: x1, y1, x2, y2, x3, y3 !< Control points [pixels].
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   real(c_float),      intent(in)    :: thickness    !< Thickness [pixels].
   integer(int32),     intent(in)    :: num_segments !< Segments (0: automatic).
   integer(c_int),     intent(in)    :: flags        !< `ImDrawFlags`.

   if (alpha(col) == 0_int64) return
   call path_push(l, x1, y1)
   call ui_dl_path_bezier_quadratic_curve_to(l, x2, y2, x3, y3, num_segments)
   call ui_dl_path_stroke(l, col, thickness, flags)
   endsubroutine ui_dl_add_bezier_quadratic

   subroutine ui_dl_add_image(l, tex_data, tex_id, x0, y0, x1, y1, u0, v0, u1, v1, col)
   !< `AddImage`: a texture's rectangle (u0, v0)-(u1, v1) drawn on (x0, y0)-(x1, y1), tinted by col; the texture pushed
   !< for it when it is not the current one.
   type(ui_draw_list),   intent(inout) :: l        !< List.
   type(c_ptr),          intent(in)    :: tex_data !< `ImTextureRef._TexData`.
   integer(c_long_long), intent(in)    :: tex_id   !< `ImTextureRef._TexID`.
   real(c_float),        intent(in)    :: x0, y0, x1, y1 !< Corners [pixels].
   real(c_float),        intent(in)    :: u0, v0, u1, v1 !< Texture coordinates.
   integer(c_int32_t),   intent(in)    :: col      !< Tint.
   logical                             :: push     !< The texture pushed.

   if (alpha(col) == 0_int64) return
   push = .not. same_tex(tex_data, tex_id, l%hdr_tex_data, l%hdr_tex_id)
   if (push) call ui_dl_push_texture(l, tex_data, tex_id)
   call quad_uv(l, [x0, x1, x1, x0], [y0, y0, y1, y1], [u0, u1, u1, u0], [v0, v0, v1, v1], col)
   if (push) call ui_dl_pop_texture(l)
   endsubroutine ui_dl_add_image

   subroutine ui_dl_add_image_quad(l, tex_data, tex_id, x, y, u, v, col)
   !< `AddImageQuad`: a texture on the quadrilateral x(1:4), y(1:4) with the corners' texture coordinates u, v.
   type(ui_draw_list),   intent(inout) :: l          !< List.
   type(c_ptr),          intent(in)    :: tex_data   !< `ImTextureRef._TexData`.
   integer(c_long_long), intent(in)    :: tex_id     !< `ImTextureRef._TexID`.
   real(c_float),        intent(in)    :: x(4), y(4) !< Corners [pixels].
   real(c_float),        intent(in)    :: u(4), v(4) !< Their texture coordinates.
   integer(c_int32_t),   intent(in)    :: col        !< Tint.
   logical                             :: push       !< The texture pushed.

   if (alpha(col) == 0_int64) return
   push = .not. same_tex(tex_data, tex_id, l%hdr_tex_data, l%hdr_tex_id)
   if (push) call ui_dl_push_texture(l, tex_data, tex_id)
   call quad_uv(l, x, y, u, v, col)
   if (push) call ui_dl_pop_texture(l)
   endsubroutine ui_dl_add_image_quad

   subroutine ui_dl_add_image_rounded(l, tex_data, tex_id, x0, y0, x1, y1, u0, v0, u1, v1, col, rounding, flags)
   !< `AddImageRounded`: `AddImage` with rounded corners (the rounded rectangle filled, its texture coordinates spread
   !< linearly over the rectangle, clamped).
   type(ui_draw_list),   intent(inout) :: l        !< List.
   type(c_ptr),          intent(in)    :: tex_data !< `ImTextureRef._TexData`.
   integer(c_long_long), intent(in)    :: tex_id   !< `ImTextureRef._TexID`.
   real(c_float),        intent(in)    :: x0, y0, x1, y1 !< Corners [pixels].
   real(c_float),        intent(in)    :: u0, v0, u1, v1 !< Texture coordinates.
   integer(c_int32_t),   intent(in)    :: col      !< Tint.
   real(c_float),        intent(in)    :: rounding !< Corners' radius [pixels].
   integer(c_int),       intent(in)    :: flags    !< `ImDrawFlags` (corners).
   integer(c_int)                      :: f        !< Flags.
   logical                             :: push     !< The texture pushed.
   integer(int32)                      :: vs       !< First vertex drawn.

   if (alpha(col) == 0_int64) return
   f = flags
   if (iand(f, ImDrawFlags_RoundMask_) == 0_c_int) f = ior(f, ImDrawFlags_RoundAll)
   if (rounding < 0.5_c_float .or. iand(f, ImDrawFlags_RoundMask_) == ImDrawFlags_RoundNone) then
      call ui_dl_add_image(l, tex_data, tex_id, x0, y0, x1, y1, u0, v0, u1, v1, col)
      return
   endif
   push = .not. same_tex(tex_data, tex_id, l%hdr_tex_data, l%hdr_tex_id)
   if (push) call ui_dl_push_texture(l, tex_data, tex_id)
   vs = l%dl%nvtx
   call ui_dl_path_rect(l, x0, y0, x1, y1, rounding, f)
   call ui_dl_path_fill_convex(l, col, ImDrawFlags_JoinMiter)
   call shade_linear_uv(l, vs + 1_int32, l%dl%nvtx, x0, y0, x1, y1, u0, v0, u1, v1)
   if (push) call ui_dl_pop_texture(l)
   endsubroutine ui_dl_add_image_rounded

   ! the draw data

   subroutine ui_draw_data(frame, lists, n, pos, size_, fb_scale)
   !< A frame's draw data: `lists(1:n)` in drawing order (an empty list left out, the trailing empty commands of the
   !< others removed, as Dear ImGui's `Render`), the display position and size and the framebuffer scale, into
   !< `frame` (its vertices in place; `frame%texture_of` is left to the caller).
   type(render_frame),         intent(inout) :: frame       !< Frame.
   type(ui_draw_list), target, intent(inout) :: lists(:)    !< Lists (`target` in the caller too).
   integer(int32),             intent(in)    :: n           !< Lists to draw.
   real(c_float),              intent(in)    :: pos(2)      !< Display position [pixels].
   real(c_float),              intent(in)    :: size_(2)    !< Display size [pixels].
   real(c_float),              intent(in)    :: fb_scale(2) !< Framebuffer scale.
   integer(int32)                            :: k           !< List.

   call ui_draw_data_begin(frame, n, pos, size_, fb_scale)
   do k = 1_int32, n
      call ui_draw_data_add(frame, lists(k))
   enddo
   endsubroutine ui_draw_data

   subroutine ui_draw_data_begin(frame, n, pos, size_, fb_scale)
   !< A frame's draw data started (`InitViewportDrawData`): no list yet, room for `n` lists, the display position and
   !< size and the framebuffer scale; the lists are added in drawing order by `ui_draw_data_add`.
   type(render_frame), intent(inout) :: frame       !< Frame.
   integer(int32),     intent(in)    :: n           !< Lists expected at most.
   real(c_float),      intent(in)    :: pos(2)      !< Display position [pixels].
   real(c_float),      intent(in)    :: size_(2)    !< Display size [pixels].
   real(c_float),      intent(in)    :: fb_scale(2) !< Framebuffer scale.

   frame%pos = pos
   frame%size = size_
   frame%fb_scale = fb_scale
   if (allocated(frame%lists)) then
      if (size(frame%lists, kind=int32) < n) deallocate(frame%lists)
   endif
   if (.not. allocated(frame%lists)) allocate(frame%lists(max(n, 8_int32)))
   frame%nlists = 0_int32
   endsubroutine ui_draw_data_begin

   subroutine ui_draw_data_add(frame, l)
   !< A list added to the frame's draw data (`AddDrawListToDrawDataEx`, `_PopUnusedDrawCmd`): an empty list left out,
   !< the channels merged if split, the trailing empty commands removed, the indices converted to 16 bits; the frame
   !< reads the vertices in place (the list a `target` in the caller too). The frame must have room (`ui_draw_data_begin`).
   type(render_frame),         intent(inout) :: frame !< Frame.
   type(ui_draw_list), target, intent(inout) :: l     !< List.
   integer(int32)                            :: m, c, j !< Lists kept, command, index.
   integer(int32)                            :: k, a  !< A claim of places in idx16, the last place before it.
   type(render_list), allocatable            :: grown(:) !< Lists grown.

   if (l%nch > 1_int32) call ui_dl_channels_merge(l)
   if (l%ch(1)%cmd%n == 0_int32) return
   if (l%ch(1)%cmd%n == 1_int32 .and. l%ch(1)%cmd%count(1) == 0_int32) then
      if (l%ch(1)%cmd%callback(1) == RENDER_DRAW) return
   endif
   call ui_dl_pop_unused_draw_cmd(l)
   if (frame%nlists < 0_int32) frame%nlists = 0_int32
   m = frame%nlists + 1_int32
   if (.not. allocated(frame%lists)) allocate(frame%lists(8))
   if (m > size(frame%lists, kind=int32)) then
      allocate(grown(2_int32 * size(frame%lists, kind=int32)))
      do j = 1_int32, m - 1_int32
         call move_render_list(frame%lists(j), grown(j))
      enddo
      call move_alloc(grown, frame%lists)
   endif
   frame%nlists = m
   call ui_dl_idx16_room(l, l%dl%nidx)
   j = 1_int32 ! the indices converted to 16 bits, the places claimed in idx16 skipped
   do k = 1_int32, l%n16
      a = min(l%r16(1, k) - 1_int32, l%dl%nidx) ! the places before the claim
      if (a >= j) call idx_to16(j, a, l%dl%idx, l%idx16)
      j = max(j, l%r16(2, k) + 1_int32)
   enddo
   if (j <= l%dl%nidx) call idx_to16(j, l%dl%nidx, l%dl%idx, l%idx16)
   associate(r => frame%lists(m), cb => l%ch(1)%cmd)
      r%vtx => null()
      r%idx => null()
      if (l%dl%nvtx > 0_int32) r%vtx => l%dl%vtx(1:l%dl%nvtx)
      if (l%dl%nidx > 0_int32) r%idx => l%idx16(1:l%dl%nidx)
      r%ncmd = cb%n
      call render_list_room(r, cb%n)
      do c = 1_int32, cb%n
         r%clip(:, c) = cb%clip(:, c)
         r%tex_data(c) = cb%tex_data(c)
         r%tex_id(c) = cb%tex_id(c)
         r%vtx_offset(c) = cb%vtx_offset(c)
         r%idx_offset(c) = cb%idx_offset(c)
         r%count(c) = cb%count(c)
         r%kind(c) = cb%callback(c)
      enddo
   endassociate
   endsubroutine ui_draw_data_add

   subroutine ui_dl_idx16_room(l, n)
   !< The list's 16-bit indices (`l%idx16`) holding at least `n` places, their values kept (grown by half).
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(int32),     intent(in)    :: n       !< Places.
   integer(c_int16_t), allocatable   :: more(:) !< Grown.
   integer(int32)                    :: m       !< Places kept.

   if (.not. allocated(l%idx16)) then
      allocate(l%idx16(max(n, 1536_int32)))
      return
   endif
   if (size(l%idx16, kind=int32) >= n) return
   allocate(more(max(n, size(l%idx16, kind=int32) + size(l%idx16, kind=int32) / 2_int32)))
   m = size(l%idx16, kind=int32)
   more(1:m) = l%idx16(1:m)
   call move_alloc(more, l%idx16)
   endsubroutine ui_dl_idx16_room

   subroutine ui_dl_idx16_mark(l, from, to)
   !< The places `from:to` of the current channel's indices claimed as written in `l%idx16` (16-bit patterns) and not
   !< in `l%dl%idx`; earlier claims from `from` on dropped (those places were given back and written again).
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(int32),     intent(in)    :: from    !< First place.
   integer(int32),     intent(in)    :: to      !< Last place.
   integer(int32), allocatable       :: more(:,:) !< Grown ranges.

   call ui_dl_idx16_cut(l, from - 1_int32)
   if (to < from) return
   if (l%n16 > 0_int32) then
      if (l%r16(2, l%n16) == from - 1_int32) then ! contiguous with the last claim
         l%r16(2, l%n16) = to
         return
      endif
   endif
   if (.not. allocated(l%r16)) allocate(l%r16(2, 16))
   if (l%n16 == size(l%r16, 2)) then
      allocate(more(2, 2 * size(l%r16, 2)))
      more(:, 1:l%n16) = l%r16(:, 1:l%n16)
      call move_alloc(more, l%r16)
   endif
   l%n16 = l%n16 + 1_int32
   l%r16(1, l%n16) = from
   l%r16(2, l%n16) = to
   endsubroutine ui_dl_idx16_mark

   subroutine ui_dl_idx16_cut(l, n)
   !< The claims of `ui_dl_idx16_mark` past place `n` dropped (the places given back).
   type(ui_draw_list), intent(inout) :: l !< List.
   integer(int32),     intent(in)    :: n !< Last place kept.

   do while (l%n16 > 0_int32)
      if (l%r16(2, l%n16) <= n) exit
      if (l%r16(1, l%n16) <= n) then
         l%r16(2, l%n16) = n
         exit
      endif
      l%n16 = l%n16 - 1_int32
   enddo
   endsubroutine ui_dl_idx16_cut

   subroutine idx16_sync(l)
   !< The indices claimed in `l%idx16` copied into `l%dl%idx` (their unsigned values), the claims dropped: before the
   !< current channel's indices move.
   type(ui_draw_list), intent(inout) :: l    !< List.
   integer(int32)                    :: k, j !< Range, place.

   do k = 1_int32, l%n16
      do j = l%r16(1, k), min(l%r16(2, k), l%dl%nidx)
         l%dl%idx(j) = int(iand(int(l%idx16(j), int32), 65535_int32), c_int)
      enddo
   enddo
   l%n16 = 0_int32
   endsubroutine idx16_sync

   pure subroutine idx_to16(j0, j1, src, dst)
   !< Indices `j0:j1` (vertex numbers 0 to 65535) as their 16-bit patterns, branch-free (vectorized); the whole arrays
   !< passed (no section, no temporary). The narrowing is the assignment's (`int(x, c_int16_t)` is a library call per
   !< element with nvfortran 26.9).
   integer(int32),     intent(in)    :: j0, j1 !< Places.
   integer(c_int),     intent(in)    :: src(*) !< Values.
   integer(c_int16_t), intent(inout) :: dst(*) !< 16-bit patterns.
   integer(int32)                    :: j      !< Index.
   integer(c_int)                    :: v      !< A value.

   do j = j0, j1
      v = iand(src(j), 65535_c_int)
      dst(j) = v - ishft(iand(v, 32768_c_int), 1)
   enddo
   endsubroutine idx_to16

   subroutine move_render_list(a, b)
   !< A render list moved (its arrays moved, its buffers' pointers copied).
   type(render_list), intent(inout) :: a !< Moved from.
   type(render_list), intent(inout) :: b !< Moved to.

   b%vtx => a%vtx
   b%idx => a%idx
   b%ncmd = a%ncmd
   if (allocated(a%clip)) then
      call move_alloc(a%clip, b%clip)
      call move_alloc(a%tex_data, b%tex_data)
      call move_alloc(a%tex_id, b%tex_id)
      call move_alloc(a%vtx_offset, b%vtx_offset)
      call move_alloc(a%idx_offset, b%idx_offset)
      call move_alloc(a%count, b%count)
      call move_alloc(a%kind, b%kind)
   endif
   endsubroutine move_render_list

   subroutine ui_dl_prim_done(l, nb, ni)
   !< After vertices and indices written into `l%dl` by a primitive outside this module (figure_ui_font's text): a new
   !< batch is `_OnChangedVtxOffset`, the indices written are counted in the current command (`nb`, `ni`: the batches
   !< and indices before).
   type(ui_draw_list), intent(inout) :: l  !< List.
   integer(int32),     intent(in)    :: nb !< Batches before.
   integer(int32),     intent(in)    :: ni !< Indices before.

   call prim_done(l, nb, ni)
   endsubroutine ui_dl_prim_done

   subroutine ui_dl_prim_unreserve(l, nv, ni)
   !< `PrimUnreserve(ni, nv)` after a reservation made outside this module (figure_core's `core_prim_reserve`,
   !< `core_run_reserve`): the last nv vertices and ni indices reserved and not written given back (`dl_unreserve`),
   !< the indices no longer counted in the current command, the claims past them dropped (`ui_dl_idx16_cut`). The
   !< indices go back no further than the current command's first (`ElemCount -= idx_count` on the last command): the
   !< open batch's first index is a place in the indices of the channel current when it opened, not in the current
   !< channel's (each channel holds its own), and the culled room of a run is in its current command.
   type(ui_draw_list), intent(inout) :: l  !< List.
   integer(int32),     intent(in)    :: nv !< Vertices.
   integer(int32),     intent(in)    :: ni !< Indices.
   integer(int32)                    :: n0 !< Indices before.

   n0 = l%dl%nidx
   associate(c => l%ch(l%cur)%cmd)
      call dl_unreserve(l%dl, nv, ni, n0 - c%count(c%n) + 1_int32)
      c%count(c%n) = c%count(c%n) - (n0 - l%dl%nidx)
   endassociate
   l%saved = min(l%saved, l%dl%nidx)
   call ui_dl_idx16_cut(l, l%dl%nidx)
   endsubroutine ui_dl_prim_unreserve

   subroutine ui_dl_prim_rect_uv(l, x0, y0, x1, y1, u0, v0, u1, v1, col)
   !< `PrimReserve(6, 4)` and `PrimRectUV(a, c, uv_a, uv_c, col)`: an axis-aligned textured quad (a glyph's). The
   !< reservation written out where the open batch and the storage have room (figure_drawlist's `reserve` otherwise):
   !< one call a glyph fewer, the same vertices, indices and commands.
   type(ui_draw_list), intent(inout) :: l      !< List.
   real(c_float),      intent(in)    :: x0, y0 !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1 !< Lower-right corner [pixels].
   real(c_float),      intent(in)    :: u0, v0 !< Its texture coordinates.
   real(c_float),      intent(in)    :: u1, v1 !< The lower-right corner's.
   integer(c_int32_t), intent(in)    :: col    !< Colour.
   integer(int32)                    :: nb, ni, n, b, iv, ii !< Batches, indices before; open batch; first vertex.

   nb = l%dl%nbatch
   ni = l%dl%nidx
   n = 0_int32
   if (nb > 0_int32) then ! dl_vtx_current
      n = l%dl%nvtx - l%dl%batch_vtx(nb) + 1_int32
      if (nb == 1_int32) n = n + l%dl%seed
   endif
   if (nb > 0_int32 .and. (n <= 0_int32 .or. n + 4_int32 <= DL_BATCH_VERTICES) .and. &
       l%dl%vtx_cap >= l%dl%nvtx + 4_int32 .and. l%dl%idx_cap >= ni + 6_int32) then
      b = l%dl%nvtx - l%dl%batch_vtx(nb) + 1_int32
      l%dl%nvtx = l%dl%nvtx + 4_int32
      l%dl%nidx = ni + 6_int32
   else
      call dl_reserve(l%dl, 4_int32, 6_int32, b)
   endif
   iv = l%dl%nvtx - 3_int32
   ii = l%dl%nidx - 5_int32
   l%dl%idx(ii) = int(b, c_int)
   l%dl%idx(ii + 1_int32) = int(b + 1_int32, c_int)
   l%dl%idx(ii + 2_int32) = int(b + 2_int32, c_int)
   l%dl%idx(ii + 3_int32) = int(b, c_int)
   l%dl%idx(ii + 4_int32) = int(b + 2_int32, c_int)
   l%dl%idx(ii + 5_int32) = int(b + 3_int32, c_int)
   l%dl%vtx(iv)%x = x0
   l%dl%vtx(iv)%y = y0
   l%dl%vtx(iv)%u = u0
   l%dl%vtx(iv)%v = v0
   l%dl%vtx(iv)%col = col
   l%dl%vtx(iv + 1_int32)%x = x1
   l%dl%vtx(iv + 1_int32)%y = y0
   l%dl%vtx(iv + 1_int32)%u = u1
   l%dl%vtx(iv + 1_int32)%v = v0
   l%dl%vtx(iv + 1_int32)%col = col
   l%dl%vtx(iv + 2_int32)%x = x1
   l%dl%vtx(iv + 2_int32)%y = y1
   l%dl%vtx(iv + 2_int32)%u = u1
   l%dl%vtx(iv + 2_int32)%v = v1
   l%dl%vtx(iv + 2_int32)%col = col
   l%dl%vtx(iv + 3_int32)%x = x0
   l%dl%vtx(iv + 3_int32)%y = y1
   l%dl%vtx(iv + 3_int32)%u = u0
   l%dl%vtx(iv + 3_int32)%v = v1
   l%dl%vtx(iv + 3_int32)%col = col
   if (l%dl%nbatch /= nb) call on_changed_vtx_offset(l, ni) ! prim_done
   associate(c => l%ch(l%cur)%cmd)
      c%count(c%n) = c%count(c%n) + (l%dl%nidx - ni)
   endassociate
   endsubroutine ui_dl_prim_rect_uv

   ! private: commands

   subroutine add_draw_cmd(l, idx_at)
   !< `AddDrawCmd`, its index offset given (the index count before the reservation that makes it).
   type(ui_draw_list), intent(inout) :: l      !< List.
   integer(int32),     intent(in)    :: idx_at !< Index offset.

   associate(c => l%ch(l%cur)%cmd)
      call cmd_room(c, c%n + 1_int32)
      c%n = c%n + 1_int32
      c%clip(:, c%n) = l%hdr_clip
      c%tex_data(c%n) = l%hdr_tex_data
      c%tex_id(c%n) = l%hdr_tex_id
      c%vtx_offset(c%n) = l%hdr_vtx_offset
      c%idx_offset(c%n) = idx_at
      c%count(c%n) = 0_int32
      c%callback(c%n) = RENDER_DRAW
   endassociate
   endsubroutine add_draw_cmd

   subroutine on_changed_clip_rect(l)
   !< `_OnChangedClipRect`.
   type(ui_draw_list), intent(inout) :: l !< List.

   associate(c => l%ch(l%cur)%cmd)
      if (c%count(c%n) /= 0_int32 .and. .not. same_clip(c%clip(:, c%n), l%hdr_clip)) then
         call ui_dl_add_draw_cmd(l)
         return
      endif
      if (c%count(c%n) == 0_int32 .and. c%n > 1_int32) then
         if (header_equal(l, c, c%n - 1_int32) .and. c%callback(c%n - 1_int32) == RENDER_DRAW .and. &
             c%idx_offset(c%n - 1_int32) + c%count(c%n - 1_int32) == c%idx_offset(c%n)) then
            c%n = c%n - 1_int32
            return
         endif
      endif
      c%clip(:, c%n) = l%hdr_clip
   endassociate
   endsubroutine on_changed_clip_rect

   subroutine on_changed_texture(l, idx_at)
   !< `_OnChangedTexture` (`idx_at`: a new command's index offset, default the index count).
   type(ui_draw_list), intent(inout)        :: l      !< List.
   integer(int32),     intent(in), optional :: idx_at !< A new command's index offset.

   associate(c => l%ch(l%cur)%cmd)
      if (c%count(c%n) /= 0_int32 .and. .not. same_tex(c%tex_data(c%n), c%tex_id(c%n), l%hdr_tex_data, l%hdr_tex_id)) then
         call ui_dl_add_draw_cmd(l, idx_at)
         return
      endif
      if (c%callback(c%n) /= RENDER_DRAW) return ! a callback keeps its header
      if (c%count(c%n) == 0_int32 .and. c%n > 1_int32) then
         if (header_equal(l, c, c%n - 1_int32) .and. c%callback(c%n - 1_int32) == RENDER_DRAW .and. &
             c%idx_offset(c%n - 1_int32) + c%count(c%n - 1_int32) == c%idx_offset(c%n)) then
            c%n = c%n - 1_int32
            return
         endif
      endif
      c%tex_data(c%n) = l%hdr_tex_data
      c%tex_id(c%n) = l%hdr_tex_id
   endassociate
   endsubroutine on_changed_texture

   subroutine on_changed_vtx_offset(l, idx_at)
   !< `_OnChangedVtxOffset`: the vertex offset moved to the open batch's first vertex.
   type(ui_draw_list), intent(inout) :: l      !< List.
   integer(int32),     intent(in)    :: idx_at !< Index count before the reservation.

   l%hdr_vtx_offset = l%dl%batch_vtx(l%dl%nbatch) - 1_int32
   associate(c => l%ch(l%cur)%cmd)
      if (c%count(c%n) /= 0_int32) then
         call add_draw_cmd(l, idx_at)
         return
      endif
      c%vtx_offset(c%n) = l%hdr_vtx_offset
   endassociate
   endsubroutine on_changed_vtx_offset

   logical function header_equal(l, c, k)
   !< The header (clip rectangle, texture, vertex offset) equal to command k's, to the bit (`ImDrawCmd_HeaderCompare`).
   type(ui_draw_list),  intent(in) :: l !< List.
   type(ui_cmd_buffer), intent(in) :: c !< Commands.
   integer(int32),      intent(in) :: k !< Command.
   real(c_float)                   :: a1, a2, a3, a4 !< The command's clip rectangle.

   ! the cheap tests first (all are needed for true); same_clip written out for equal values, their signs compared
   ! only where a value is zero (+0 and -0 differ; other equal values have the same sign: transfer to compare the bits
   ! is a library call on nvfortran, and eight sign tests each time cost more than these), a call only for the others
   ! (differences, NaNs)
   header_equal = .false.
   if (c%vtx_offset(k) /= l%hdr_vtx_offset) return
   if (c%tex_id(k) /= l%hdr_tex_id) return
   a1 = c%clip(1, k)
   a2 = c%clip(2, k)
   a3 = c%clip(3, k)
   a4 = c%clip(4, k)
   if (a1 == l%hdr_clip(1) .and. a2 == l%hdr_clip(2) .and. a3 == l%hdr_clip(3) .and. a4 == l%hdr_clip(4)) then
      if (a1 == 0.0_c_float) then
         if (sign(1.0_c_float, a1) /= sign(1.0_c_float, l%hdr_clip(1))) return
      endif
      if (a2 == 0.0_c_float) then
         if (sign(1.0_c_float, a2) /= sign(1.0_c_float, l%hdr_clip(2))) return
      endif
      if (a3 == 0.0_c_float) then
         if (sign(1.0_c_float, a3) /= sign(1.0_c_float, l%hdr_clip(3))) return
      endif
      if (a4 == 0.0_c_float) then
         if (sign(1.0_c_float, a4) /= sign(1.0_c_float, l%hdr_clip(4))) return
      endif
   elseif (.not. same_clip(c%clip(:, k), l%hdr_clip)) then
      return
   endif
   header_equal = same_tex(c%tex_data(k), c%tex_id(k), l%hdr_tex_data, l%hdr_tex_id)
   endfunction header_equal

   logical function cmds_equal(a, i, b, j)
   !< Two commands' headers equal, to the bit.
   type(ui_cmd_buffer), intent(in) :: a, b !< Commands.
   integer(int32),      intent(in) :: i, j !< Which.

   cmds_equal = same_clip(a%clip(:, i), b%clip(:, j)) .and. same_tex(a%tex_data(i), a%tex_id(i), b%tex_data(j), &
                b%tex_id(j)) .and. a%vtx_offset(i) == b%vtx_offset(j)
   endfunction cmds_equal

   subroutine header_copy(l, ch, k)
   !< The header copied into command k of channel ch (`ImDrawCmd_HeaderCopy`): the commands by their channel, not as a
   !< second dummy, which would alias the part of `l` it changes.
   type(ui_draw_list), intent(inout) :: l  !< List.
   integer(int32),     intent(in)    :: ch !< Channel.
   integer(int32),     intent(in)    :: k  !< Command.

   l%ch(ch)%cmd%clip(:, k) = l%hdr_clip
   l%ch(ch)%cmd%tex_data(k) = l%hdr_tex_data
   l%ch(ch)%cmd%tex_id(k) = l%hdr_tex_id
   l%ch(ch)%cmd%vtx_offset(k) = l%hdr_vtx_offset
   endsubroutine header_copy

   subroutine cmd_move(a, i, b, j)
   !< Command i of a copied into command j of b.
   type(ui_cmd_buffer), intent(in)    :: a !< From.
   integer(int32),      intent(in)    :: i !< Its command.
   type(ui_cmd_buffer), intent(inout) :: b !< To.
   integer(int32),      intent(in)    :: j !< Its command.

   b%clip(1, j) = a%clip(1, i)
   b%clip(2, j) = a%clip(2, i)
   b%clip(3, j) = a%clip(3, i)
   b%clip(4, j) = a%clip(4, i)
   b%tex_data(j) = a%tex_data(i)
   b%tex_id(j) = a%tex_id(i)
   b%vtx_offset(j) = a%vtx_offset(i)
   b%idx_offset(j) = a%idx_offset(i)
   b%count(j) = a%count(i)
   b%callback(j) = a%callback(i)
   endsubroutine cmd_move

   subroutine cmd_shift(c, i, j)
   !< Command i of c copied into its command j (`cmd_move` within one buffer, which as both its dummies would alias).
   type(ui_cmd_buffer), intent(inout) :: c !< Commands.
   integer(int32),      intent(in)    :: i !< From.
   integer(int32),      intent(in)    :: j !< To.

   c%clip(1, j) = c%clip(1, i)
   c%clip(2, j) = c%clip(2, i)
   c%clip(3, j) = c%clip(3, i)
   c%clip(4, j) = c%clip(4, i)
   c%tex_data(j) = c%tex_data(i)
   c%tex_id(j) = c%tex_id(i)
   c%vtx_offset(j) = c%vtx_offset(i)
   c%idx_offset(j) = c%idx_offset(i)
   c%count(j) = c%count(i)
   c%callback(j) = c%callback(i)
   endsubroutine cmd_shift

   subroutine cmd_room(c, need)
   !< Room for `need` commands (grown by half again, the commands kept; apart from `cmd_grow`: a local with allocatable
   !< components costs every call its finalization on nvfortran).
   type(ui_cmd_buffer), intent(inout) :: c    !< Commands.
   integer(int32),      intent(in)    :: need !< Commands needed.

   if (c%cap < need) call cmd_grow(c, need)
   endsubroutine cmd_room

   subroutine cmd_grow(c, need)
   !< `cmd_room`'s growth.
   type(ui_cmd_buffer), intent(inout) :: c    !< Commands.
   integer(int32),      intent(in)    :: need !< Commands needed.
   type(ui_cmd_buffer)                :: t    !< Grown buffer.
   integer(int32)                     :: k    !< Command.

   t%cap = max(need, c%cap + c%cap / 2_int32, 16_int32)
   allocate(t%clip(4, t%cap), t%tex_data(t%cap), t%tex_id(t%cap), t%vtx_offset(t%cap), t%idx_offset(t%cap), &
            t%count(t%cap), t%callback(t%cap))
   do k = 1_int32, c%n
      call cmd_move(c, k, t, k)
   enddo
   call move_alloc(t%clip, c%clip)
   call move_alloc(t%tex_data, c%tex_data)
   call move_alloc(t%tex_id, c%tex_id)
   call move_alloc(t%vtx_offset, c%vtx_offset)
   call move_alloc(t%idx_offset, c%idx_offset)
   call move_alloc(t%count, c%count)
   call move_alloc(t%callback, c%callback)
   c%cap = t%cap
   endsubroutine cmd_grow

   subroutine render_list_room(r, n)
   !< Room for n commands in a render list's arrays (kept when large enough).
   type(render_list), intent(inout) :: r !< Render list.
   integer(int32),    intent(in)    :: n !< Commands.
   integer(int32)                   :: m !< Capacity.

   if (allocated(r%kind)) then
      if (size(r%kind, kind=int32) >= n) return
      deallocate(r%clip, r%tex_data, r%tex_id, r%vtx_offset, r%idx_offset, r%count, r%kind)
   endif
   m = max(n, 64_int32)
   allocate(r%clip(4, m), r%tex_data(m), r%tex_id(m), r%vtx_offset(m), r%idx_offset(m), r%count(m), r%kind(m))
   endsubroutine render_list_room

   ! private: channels' slots

   subroutine slot_set(l, t)
   !< `SetCurrentChannel`'s copies: slot t made the current one. The indices the current slot wrote since it became
   !< current are saved into its own (`ch(cur)%idx`, the claims in idx16 synced first); slot t's are written on in
   !< `dl%idx` from its count (the places before hold what other slots wrote: its own keep them). A new command when
   !< the header differs from t's last one, as Dear ImGui's.
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(int32),     intent(in)    :: t       !< Slot.
   integer(int32)                    :: s, n, m !< Current slot, its indices, those saved.

   s = l%cur
   if (t == s) return
   if (l%n16 > 0_int32) call idx16_sync(l)
   n = l%dl%nidx
   m = l%saved
   if (n > m) then
      if (l%ch(s)%idx_cap < n) call slot_idx_grow(l%ch(s), n, m)
      call copy_idx(n - m, l%dl%idx(m + 1_int32), l%ch(s)%idx(m + 1_int32))
   endif
   l%ch(s)%nidx = n
   l%cur = t
   l%dl%nidx = l%ch(t)%nidx
   l%saved = l%dl%nidx
   if (l%dl%idx_cap < l%dl%nidx) call grow_idx(l, l%dl%nidx)
   associate(c => l%ch(t)%cmd)
      if (c%n == 0_int32) then
         call ui_dl_add_draw_cmd(l)
      elseif (c%count(c%n) == 0_int32) then
         call header_copy(l, t, c%n)
      elseif (.not. header_equal(l, c, c%n)) then
         call ui_dl_add_draw_cmd(l)
      endif
   endassociate
   endsubroutine slot_set

   subroutine merge_slots(l, n)
   !< `ImDrawListSplitter::Merge`'s appending: the slots `l%mwk(2:n)` appended in order to slot `l%mwk(1)`, the current
   !< one, whose trailing unused commands are popped already: a slot's last empty command dropped, its first merged into
   !< the last one appended when their headers match, its index offsets made the list's; the indices other slots wrote
   !< over the current one's in `dl%idx` put back from its own, then the slots' appended.
   type(ui_draw_list), intent(inout) :: l          !< List.
   integer(int32),     intent(in)    :: n          !< Slots.
   integer(int32)                    :: s0, s      !< The current slot, a slot appended.
   integer(int32)                    :: lc, lk     !< Last command: its slot (0: none), its place.
   integer(int32)                    :: off        !< Index offset.
   integer(int32)                    :: ncmd, nidx !< Commands, indices appended.
   integer(int32)                    :: hi         !< Indices of the slots appended at most (the places they wrote).
   integer(int32)                    :: i, k, j    !< Slot's place, command, counter.

   s0 = l%mwk(1)
   lc = 0_int32
   lk = 0_int32
   off = 0_int32
   if (l%ch(s0)%cmd%n > 0_int32) then
      lc = s0
      lk = l%ch(s0)%cmd%n
      off = l%ch(s0)%cmd%idx_offset(lk) + l%ch(s0)%cmd%count(lk)
   endif
   ncmd = 0_int32
   nidx = 0_int32
   hi = 0_int32
   do i = 2_int32, n
      s = l%mwk(i)
      associate(c => l%ch(s)%cmd)
         if (c%n > 0_int32) then
            if (c%count(c%n) == 0_int32 .and. c%callback(c%n) == RENDER_DRAW) c%n = c%n - 1_int32
         endif
         if (c%n > 0_int32 .and. lc > 0_int32) then
            if (cmds_equal(l%ch(lc)%cmd, lk, c, 1_int32) .and. l%ch(lc)%cmd%callback(lk) == RENDER_DRAW .and. &
                c%callback(1) == RENDER_DRAW) then
               l%ch(lc)%cmd%count(lk) = l%ch(lc)%cmd%count(lk) + c%count(1)
               off = off + c%count(1)
               do k = 1_int32, c%n - 1_int32 ! the first command erased
                  call cmd_shift(c, k + 1_int32, k)
               enddo
               c%n = c%n - 1_int32
            endif
         endif
         if (c%n > 0_int32) then
            lc = s
            lk = c%n
         endif
         ncmd = ncmd + c%n
         nidx = nidx + l%ch(s)%nidx
         hi = max(hi, l%ch(s)%nidx)
         do k = 1_int32, c%n
            c%idx_offset(k) = off
            off = off + c%count(k)
         enddo
      endassociate
   enddo
   associate(c0 => l%ch(s0)%cmd)
      call cmd_room(c0, c0%n + ncmd)
      do i = 2_int32, n
         s = l%mwk(i)
         do k = 1_int32, l%ch(s)%cmd%n
            c0%n = c0%n + 1_int32
            call cmd_move(l%ch(s)%cmd, k, c0, c0%n) ! alias-ok: slot s /= s0
         enddo
      enddo
   endassociate
   j = min(l%saved, hi)
   if (j > 0_int32) call copy_idx(j, l%ch(s0)%idx(1), l%dl%idx(1))
   if (l%dl%idx_cap < l%dl%nidx + nidx) call grow_idx(l, l%dl%nidx + nidx)
   do i = 2_int32, n
      s = l%mwk(i)
      j = l%ch(s)%nidx
      if (j > 0_int32) call copy_idx(j, l%ch(s)%idx(1), l%dl%idx(l%dl%nidx + 1_int32))
      l%dl%nidx = l%dl%nidx + j
   enddo
   associate(c0 => l%ch(s0)%cmd)
      if (c0%n == 0_int32) then
         call ui_dl_add_draw_cmd(l)
      elseif (c0%callback(c0%n) /= RENDER_DRAW) then ! a draw command always last
         call ui_dl_add_draw_cmd(l)
      endif
      if (c0%count(c0%n) == 0_int32) then
         call header_copy(l, s0, c0%n)
      elseif (.not. header_equal(l, c0, c0%n)) then
         call ui_dl_add_draw_cmd(l)
      endif
   endassociate
   endsubroutine merge_slots

   subroutine slot_idx_grow(c, need, keep)
   !< Room for `need` indices in a slot's own, its first `keep` kept.
   type(ui_channel), intent(inout) :: c       !< Slot.
   integer(int32),   intent(in)    :: need    !< Indices needed.
   integer(int32),   intent(in)    :: keep    !< Indices kept.
   integer(c_int), allocatable     :: more(:) !< Grown array.

   allocate(more(max(need, c%idx_cap + c%idx_cap / 2_int32, 256_int32)))
   if (keep > 0_int32) call copy_idx(keep, c%idx(1), more(1))
   call move_alloc(more, c%idx)
   c%idx_cap = size(c%idx, kind=int32)
   endsubroutine slot_idx_grow

   subroutine slots_room(l, need)
   !< Room for `need` slots (grown by doubling, the slots' storage moved).
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(int32),     intent(in)    :: need    !< Slots needed.
   type(ui_channel), allocatable     :: more(:) !< Grown slots.
   integer(int32)                    :: i       !< Slot.

   if (.not. allocated(l%ch)) allocate(l%ch(4))
   if (size(l%ch, kind=int32) >= need) return
   allocate(more(max(need, 2_int32 * size(l%ch, kind=int32))))
   do i = 1_int32, size(l%ch, kind=int32)
      call slot_move(l%ch(i), more(i))
   enddo
   call move_alloc(more, l%ch)
   endsubroutine slots_room

   subroutine slot_move(a, b)
   !< Slot a's storage moved into b (a grown slot array).
   type(ui_channel), intent(inout) :: a !< From.
   type(ui_channel), intent(inout) :: b !< To.

   if (a%cmd%cap > 0_int32) then
      call move_alloc(a%cmd%clip, b%cmd%clip)
      call move_alloc(a%cmd%tex_data, b%cmd%tex_data)
      call move_alloc(a%cmd%tex_id, b%cmd%tex_id)
      call move_alloc(a%cmd%vtx_offset, b%cmd%vtx_offset)
      call move_alloc(a%cmd%idx_offset, b%cmd%idx_offset)
      call move_alloc(a%cmd%count, b%cmd%count)
      call move_alloc(a%cmd%callback, b%cmd%callback)
   endif
   b%cmd%n = a%cmd%n
   b%cmd%cap = a%cmd%cap
   if (a%idx_cap > 0_int32) call move_alloc(a%idx, b%idx)
   b%nidx = a%nidx
   b%idx_cap = a%idx_cap
   endsubroutine slot_move

   subroutine mwk_room(l, n)
   !< Room for n slots in the merge's work.
   type(ui_draw_list), intent(inout) :: l !< List.
   integer(int32),     intent(in)    :: n !< Slots.

   if (allocated(l%mwk)) then
      if (size(l%mwk, kind=int32) >= n) return
      deallocate(l%mwk)
   endif
   allocate(l%mwk(max(n, 16_int32)))
   endsubroutine mwk_room

   pure subroutine copy_idx(n, src, dst)
   !< n indices copied (a channel's appended to the list's) through explicit-shape dummies, which cannot overlap: one
   !< block copy (the section assignment between two components of the list compiled to an element loop).
   integer(int32), intent(in)    :: n      !< Indices.
   integer(c_int), intent(in)    :: src(n) !< From.
   integer(c_int), intent(inout) :: dst(n) !< To.

   dst = src
   endsubroutine copy_idx

   subroutine grow_idx(l, need)
   !< Room for `need` indices in the list's (the current channel's) index array, the indices kept.
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(int32),     intent(in)    :: need    !< Indices needed.
   integer(c_int), allocatable       :: more(:) !< Grown array.
   integer(int32)                    :: j       !< Index.

   allocate(more(max(need, l%dl%idx_cap + l%dl%idx_cap / 2_int32, 1536_int32)))
   do j = 1_int32, l%dl%nidx
      more(j) = l%dl%idx(j)
   enddo
   call move_alloc(more, l%dl%idx)
   l%dl%idx_cap = size(l%dl%idx, kind=int32)
   endsubroutine grow_idx

   subroutine grow_clip(l)
   !< The clip rectangles' stack doubled.
   type(ui_draw_list), intent(inout) :: l      !< List.
   real(c_float), allocatable        :: t(:,:) !< Grown stack.

   allocate(t(4, 2 * size(l%clip_stack, 2)))
   t(:, 1:l%nclip) = l%clip_stack(:, 1:l%nclip)
   call move_alloc(t, l%clip_stack)
   endsubroutine grow_clip

   subroutine grow_tex(l)
   !< The textures' stack doubled.
   type(ui_draw_list), intent(inout)  :: l    !< List.
   type(c_ptr), allocatable           :: d(:) !< Grown data.
   integer(c_long_long), allocatable  :: i(:) !< Grown ids.

   allocate(d(2 * size(l%tex_stack_id)), i(2 * size(l%tex_stack_id)))
   d(1:l%ntex) = l%tex_stack_data(1:l%ntex)
   i(1:l%ntex) = l%tex_stack_id(1:l%ntex)
   call move_alloc(d, l%tex_stack_data)
   call move_alloc(i, l%tex_stack_id)
   endsubroutine grow_tex

   ! private: reserving and writing

   subroutine prim_reserve(l, ni, nv, b, kv, ki)
   !< `PrimReserve(ni, nv)`: room for nv vertices and ni indices (a new batch, `_OnChangedVtxOffset`, past 65535
   !< vertices), counted in the current command; b is `_VtxCurrentIdx`, kv and ki the first places in `dl%vtx`,
   !< `dl%idx`.
   type(ui_draw_list), intent(inout) :: l  !< List.
   integer(int32),     intent(in)    :: ni !< Indices.
   integer(int32),     intent(in)    :: nv !< Vertices.
   integer(int32),     intent(out)   :: b  !< First vertex, 0-based in its batch.
   integer(int32),     intent(out)   :: kv !< First vertex's place.
   integer(int32),     intent(out)   :: ki !< First index's place.
   integer(int32)                    :: nb !< Batches before.

   nb = l%dl%nbatch
   call dl_reserve(l%dl, nv, ni, b)
   if (l%dl%nbatch /= nb) call on_changed_vtx_offset(l, l%dl%nidx - ni)
   associate(c => l%ch(l%cur)%cmd)
      c%count(c%n) = c%count(c%n) + ni
   endassociate
   kv = l%dl%nvtx - nv + 1_int32
   ki = l%dl%nidx - ni + 1_int32
   endsubroutine prim_reserve

   subroutine prim_unreserve_to(l, kv, ki)
   !< `PrimUnreserve`: the room past the next places to write (kv, ki) given back.
   type(ui_draw_list), intent(inout) :: l  !< List.
   integer(int32),     intent(in)    :: kv !< Next vertex's place.
   integer(int32),     intent(in)    :: ki !< Next index's place.

   associate(c => l%ch(l%cur)%cmd)
      c%count(c%n) = c%count(c%n) - (l%dl%nidx - (ki - 1_int32))
   endassociate
   l%dl%nvtx = kv - 1_int32
   l%dl%nidx = ki - 1_int32
   l%saved = min(l%saved, l%dl%nidx)
   if (l%n16 > 0_int32) call ui_dl_idx16_cut(l, l%dl%nidx)
   endsubroutine prim_unreserve_to

   subroutine prim_done(l, nb, ni)
   !< After one of figure_drawlist's primitives (one reservation each): a new batch is `_OnChangedVtxOffset`, the
   !< indices written are counted in the current command.
   type(ui_draw_list), intent(inout) :: l  !< List.
   integer(int32),     intent(in)    :: nb !< Batches before.
   integer(int32),     intent(in)    :: ni !< Indices before.

   if (l%dl%nbatch /= nb) call on_changed_vtx_offset(l, ni)
   associate(c => l%ch(l%cur)%cmd)
      c%count(c%n) = c%count(c%n) + (l%dl%nidx - ni)
   endassociate
   endsubroutine prim_done

   subroutine prim_rect(l, x0, y0, x1, y1, col)
   !< `PrimReserve(6, 4)` and `PrimRect`.
   type(ui_draw_list), intent(inout) :: l      !< List.
   real(c_float),      intent(in)    :: x0, y0 !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1 !< Lower-right corner [pixels].
   integer(c_int32_t), intent(in)    :: col    !< Colour.
   integer(int32)                    :: nb, ni !< Batches, indices before.

   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_prim_rect(l%dl, x0, y0, x1, y1, col)
   call prim_done(l, nb, ni)
   endsubroutine prim_rect

   subroutine quad_uv(l, x, y, u, v, col)
   !< `PrimReserve(6, 4)` and `PrimQuadUV` (`PrimRectUV` with its corners).
   type(ui_draw_list), intent(inout) :: l          !< List.
   real(c_float),      intent(in)    :: x(4), y(4) !< Corners [pixels].
   real(c_float),      intent(in)    :: u(4), v(4) !< Texture coordinates.
   integer(c_int32_t), intent(in)    :: col        !< Colour.
   integer(int32)                    :: nb, ni     !< Batches, indices before.

   nb = l%dl%nbatch
   ni = l%dl%nidx
   call dl_quad_uv(l%dl, x, y, u, v, col)
   call prim_done(l, nb, ni)
   endsubroutine quad_uv

   subroutine convex_fill(l, n, col, flags)
   !< `AddConvexPolyFilled` of the path's first n points.
   type(ui_draw_list), intent(inout) :: l     !< List.
   integer(int32),     intent(in)    :: n     !< Points.
   integer(c_int32_t), intent(in)    :: col   !< Colour.
   integer(c_int),     intent(in)    :: flags !< `ImDrawFlags`.

   if (n < 3_int32) return
   call ui_dl_add_convex_poly_filled(l, l%path_x(1:n), l%path_y(1:n), col, flags)
   endsubroutine convex_fill

   subroutine put(l, k, x, y, u, v, col)
   !< A vertex written at place k (k advanced).
   type(ui_draw_list), intent(inout) :: l          !< List.
   integer(int32),     intent(inout) :: k          !< Place.
   real(c_float),      intent(in)    :: x, y, u, v !< Position, texture coordinates.
   integer(c_int32_t), intent(in)    :: col        !< Colour.

   associate(vt => l%dl%vtx(k))
      vt%x = x
      vt%y = y
      vt%u = u
      vt%v = v
      vt%col = col
   endassociate
   k = k + 1_int32
   endsubroutine put

   subroutine tri(l, k, a, b, c)
   !< A triangle's indices written at place k (k advanced).
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(int32),     intent(inout) :: k       !< Place.
   integer(int32),     intent(in)    :: a, b, c !< Vertices, 0-based in the batch.

   l%dl%idx(k) = int(a, c_int)
   l%dl%idx(k + 1_int32) = int(b, c_int)
   l%dl%idx(k + 2_int32) = int(c, c_int)
   k = k + 3_int32
   endsubroutine tri

   ! private: the path

   subroutine path_push(l, x, y)
   !< A point appended to the path.
   type(ui_draw_list), intent(inout) :: l    !< List.
   real(c_float),      intent(in)    :: x, y !< Point [pixels].

   if (.not. allocated(l%path_x)) then
      call path_room(l, 1_int32)
   elseif (l%npath >= size(l%path_x, kind=int32)) then
      call path_room(l, 1_int32)
   endif
   l%npath = l%npath + 1_int32
   l%path_x(l%npath) = x
   l%path_y(l%npath) = y
   endsubroutine path_push

   subroutine path_room(l, extra)
   !< Room for `extra` more points in the path (grown by half again, the points kept).
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(int32),     intent(in)    :: extra   !< Points to add.
   real(c_float), allocatable        :: t(:)    !< Grown array.
   integer(int32)                    :: c, j    !< Capacity, point.

   c = 0_int32
   if (allocated(l%path_x)) c = size(l%path_x, kind=int32)
   if (c >= l%npath + extra) return
   c = max(l%npath + extra, c + c / 2_int32, 256_int32)
   allocate(t(c))
   do j = 1_int32, l%npath
      t(j) = l%path_x(j)
   enddo
   call move_alloc(t, l%path_x)
   allocate(t(c))
   do j = 1_int32, l%npath
      t(j) = l%path_y(j)
   enddo
   call move_alloc(t, l%path_y)
   endsubroutine path_room

   subroutine arc_to_n(l, cx, cy, radius, a_min, a_max, n)
   !< `_PathArcToN`: n segments, both ends included.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: radius       !< Radius [pixels].
   real(c_float),      intent(in)    :: a_min, a_max !< Angles [radians].
   integer(int32),     intent(in)    :: n            !< Segments.
   real(c_float)                     :: a            !< Angle.
   integer(int32)                    :: i            !< Point.

   if (.not. has_rounding(l, radius)) then
      call path_push(l, cx, cy)
      return
   endif
   call path_room(l, n + 1_int32)
   do i = 0_int32, n
      a = a_min + (real(i, c_float) / real(n, c_float)) * (a_max - a_min)
      call path_push(l, cx + c_cosf(a) * radius, cy + c_sinf(a) * radius)
   enddo
   endsubroutine arc_to_n

   subroutine arc_fast_ex(l, cx, cy, radius, a_min_sample, a_max_sample, a_step_in)
   !< `_PathArcToFastEx`: samples a_min_sample to a_max_sample of the arc table (48 a turn) every a_step (0: from the
   !< radius), the last one exact.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: cx, cy       !< Centre [pixels].
   real(c_float),      intent(in)    :: radius       !< Radius [pixels].
   integer(int32),     intent(in)    :: a_min_sample !< First sample.
   integer(int32),     intent(in)    :: a_max_sample !< Last sample.
   integer(int32),     intent(in)    :: a_step_in    !< Step (0 or less: automatic).
   integer(int32)                    :: a_step, next_step, cnt, range, samples, over, si, a, k, nm !< Steps, samples.
   logical                           :: extra        !< The last sample added after the steps.

   if (.not. has_rounding(l, radius)) then
      call path_push(l, cx, cy)
      return
   endif
   a_step = a_step_in
   if (a_step <= 0_int32) then
      call corner_arc_step(ui_dl_calc_circle_auto_segment_count(l, radius), a_step, cnt)
   else
      a_step = min(max(a_step, 1_int32), ARC_Q)
   endif
   range = abs(a_max_sample - a_min_sample)
   next_step = a_step
   samples = range + 1_int32
   extra = .false.
   if (a_step > 1_int32) then
      samples = range / a_step + 1_int32
      over = mod(range, a_step)
      if (over > 0_int32) then
         extra = .true.
         samples = samples + 1_int32
         if (range > 0_int32) a_step = a_step - (a_step - over) / 2_int32
      endif
   endif
   call path_room(l, samples)
   k = l%npath
   si = a_min_sample
   if (si < 0_int32 .or. si >= UI_ARCFAST_SIZE) then
      si = mod(si, UI_ARCFAST_SIZE)
      if (si < 0_int32) si = si + UI_ARCFAST_SIZE
   endif
   if (a_max_sample >= a_min_sample) then
      a = a_min_sample
      do while (a <= a_max_sample)
         if (si >= UI_ARCFAST_SIZE) si = si - UI_ARCFAST_SIZE
         k = k + 1_int32
         l%path_x(k) = cx + l%sh%arc_fast(1, si) * radius
         l%path_y(k) = cy + l%sh%arc_fast(2, si) * radius
         a = a + a_step
         si = si + a_step
         a_step = next_step
      enddo
   else
      a = a_min_sample
      do while (a >= a_max_sample)
         if (si < 0_int32) si = si + UI_ARCFAST_SIZE
         k = k + 1_int32
         l%path_x(k) = cx + l%sh%arc_fast(1, si) * radius
         l%path_y(k) = cy + l%sh%arc_fast(2, si) * radius
         a = a - a_step
         si = si - a_step
         a_step = next_step
      enddo
   endif
   if (extra) then
      nm = mod(a_max_sample, UI_ARCFAST_SIZE)
      if (nm < 0_int32) nm = nm + UI_ARCFAST_SIZE
      k = k + 1_int32
      l%path_x(k) = cx + l%sh%arc_fast(1, nm) * radius
      l%path_y(k) = cy + l%sh%arc_fast(2, nm) * radius
   endif
   l%npath = l%npath + samples
   endsubroutine arc_fast_ex

   recursive subroutine bezier_cubic_casteljau(l, x1, y1, x2, y2, x3, y3, x4, y4, tol2, level)
   !< `PathBezierCubicCurveToCasteljau`: the curve split until flat to the tolerance (10 levels at most).
   type(ui_draw_list), intent(inout) :: l       !< List.
   real(c_float),      intent(in)    :: x1, y1, x2, y2, x3, y3, x4, y4 !< Control points [pixels].
   real(c_float),      intent(in)    :: tol2    !< Squared tolerance.
   integer(int32),     intent(in)    :: level   !< Depth.
   real(c_float)                     :: dx, dy, d2, d3 !< Chord, distances.
   real(c_float)                     :: x12, y12, x23, y23, x34, y34, x123, y123, x234, y234, x1234, y1234 !< Splits.

   dx = x4 - x1
   dy = y4 - y1
   d2 = (x2 - x4) * dy - (y2 - y4) * dx
   d3 = (x3 - x4) * dy - (y3 - y4) * dx
   if (.not. (d2 >= 0.0_c_float)) d2 = -d2
   if (.not. (d3 >= 0.0_c_float)) d3 = -d3
   if ((d2 + d3) * (d2 + d3) < tol2 * (dx * dx + dy * dy)) then
      call path_push(l, x4, y4)
   elseif (level < 10_int32) then
      x12 = (x1 + x2) * 0.5_c_float
      y12 = (y1 + y2) * 0.5_c_float
      x23 = (x2 + x3) * 0.5_c_float
      y23 = (y2 + y3) * 0.5_c_float
      x34 = (x3 + x4) * 0.5_c_float
      y34 = (y3 + y4) * 0.5_c_float
      x123 = (x12 + x23) * 0.5_c_float
      y123 = (y12 + y23) * 0.5_c_float
      x234 = (x23 + x34) * 0.5_c_float
      y234 = (y23 + y34) * 0.5_c_float
      x1234 = (x123 + x234) * 0.5_c_float
      y1234 = (y123 + y234) * 0.5_c_float
      call bezier_cubic_casteljau(l, x1, y1, x12, y12, x123, y123, x1234, y1234, tol2, level + 1_int32)
      call bezier_cubic_casteljau(l, x1234, y1234, x234, y234, x34, y34, x4, y4, tol2, level + 1_int32)
   endif
   endsubroutine bezier_cubic_casteljau

   recursive subroutine bezier_quadratic_casteljau(l, x1, y1, x2, y2, x3, y3, tol2, level)
   !< `PathBezierQuadraticCurveToCasteljau`.
   type(ui_draw_list), intent(inout) :: l       !< List.
   real(c_float),      intent(in)    :: x1, y1, x2, y2, x3, y3 !< Control points [pixels].
   real(c_float),      intent(in)    :: tol2    !< Squared tolerance.
   integer(int32),     intent(in)    :: level   !< Depth.
   real(c_float)                     :: dx, dy, det, x12, y12, x23, y23, x123, y123 !< Chord, distance, splits.

   dx = x3 - x1
   dy = y3 - y1
   det = (x2 - x3) * dy - (y2 - y3) * dx
   if ((det * det) * 4.0_c_float < tol2 * (dx * dx + dy * dy)) then
      call path_push(l, x3, y3)
   elseif (level < 10_int32) then
      x12 = (x1 + x2) * 0.5_c_float
      y12 = (y1 + y2) * 0.5_c_float
      x23 = (x2 + x3) * 0.5_c_float
      y23 = (y2 + y3) * 0.5_c_float
      x123 = (x12 + x23) * 0.5_c_float
      y123 = (y12 + y23) * 0.5_c_float
      call bezier_quadratic_casteljau(l, x1, y1, x12, y12, x123, y123, tol2, level + 1_int32)
      call bezier_quadratic_casteljau(l, x123, y123, x23, y23, x3, y3, tol2, level + 1_int32)
   endif
   endsubroutine bezier_quadratic_casteljau

   ! private: the strokes

   subroutine select_line_texture(l, st, flags, u0, u1, v, fringe)
   !< `_SelectLineTexture`: the texture coordinates and the fringe of a line `st` screen pixels thick (at least 1).
   type(ui_draw_list), intent(in)  :: l      !< List.
   real(c_float),      intent(in)  :: st     !< Thickness on screen [pixels].
   integer(c_int),     intent(in)  :: flags  !< Flags in effect.
   real(c_float),      intent(out) :: u0, u1 !< Texture coordinates of the two sides (u).
   real(c_float),      intent(out) :: v(2)   !< ... (v: one side, the other).
   real(c_float),      intent(out) :: fringe !< Fringe [pixels].
   integer(int32)                  :: k      !< Texture, 0-based.

   if (iand(flags, ImDrawFlags_AALines) /= 0_c_int .and. l%sh%n_lines > 0_int32) then
      if (st <= real(TEX_LINES_DETAILED_WIDTH, c_float)) then
         k = int((st - 1.0_c_float) * real(TEX_LINES_SAMPLE_COUNT, c_float) + 0.5_c_float, int32) + &
             (TEX_LINES_WIDTH_MAX + 1_int32)
      elseif (st < real(TEX_LINES_WIDTH_MAX, c_float) - 1.5_c_float) then
         k = int(st + 0.5_c_float, int32)
      else
         k = TEX_LINES_WIDTH_MAX - 1_int32
      endif
      k = min(k, l%sh%n_lines - 1_int32)
      u0 = l%sh%uv_lines(1, k + 1_int32)
      u1 = l%sh%uv_lines(2, k + 1_int32)
      v(1) = l%sh%uv_lines(3, k + 1_int32)
      v(2) = v(1)
      fringe = (l%dl%fringe * st) * l%sh%uv_lines(4, k + 1_int32)
   else
      u0 = l%dl%uv_white(1)
      u1 = l%dl%uv_white(1)
      v(1) = l%dl%uv_white(2)
      v(2) = l%dl%uv_white(2)
      fringe = 0.0_c_float
   endif
   endsubroutine select_line_texture

   subroutine polyline(l, px, py, n, col_in, thickness_in, flags_in, max_inner_offset)
   !< `_AddPolyline`: n points stroked, open or closed, miter or clipped-bevel joins, the inner offset clamped.
   type(ui_draw_list), intent(inout) :: l                !< List.
   real(c_float),      intent(in)    :: px(*), py(*)     !< Points [pixels].
   integer(int32),     intent(in)    :: n                !< Points.
   integer(c_int32_t), intent(in)    :: col_in           !< Colour.
   real(c_float),      intent(in)    :: thickness_in     !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags_in         !< `ImDrawFlags`.
   real(c_float),      intent(in)    :: max_inner_offset !< Largest inner offset [pixels].
   integer(c_int32_t)                :: col, col_trans   !< Colour, transparent.
   integer(c_int)                    :: flags, spos      !< Flags, stroke position.
   real(c_float)                     :: thickness, st, fringe, t0, t1, ratio, s, du, half_aa !< Thicknesses.
   real(c_float)                     :: u0, u1, u2, vv(2), dx, dy, d2, inv !< Texture coordinates, an edge.
   real(c_float)                     :: p1x, p1y, n0x, n0y, n1x, n1y, len0, len1, dirx, diry !< A point, normals.
   real(c_float)                     :: pax, pay, pbx, pby, cos_t, sin_t, sc, mox, moy, mds !< Caps, a join.
   real(c_float)                     :: rt, rt2, lim, rmd, bnx, bny, side, sdx, sdy !< A bevel.
   integer(int32)                    :: nv, ni, b, kv, ki, kv0, base, nxt, pi, pend, i !< Room, places, points.
   logical                           :: closed, miters, aa_ends !< Closed, miters only, anti-aliased ends.

   if (n < 2_int32 .or. alpha(col_in) == 0_int64) return
   col = col_in
   thickness = thickness_in
   st = thickness * l%dl%inv_fringe
   if (st < 1.0_c_float) then
      if (st < 1.0_c_float / 255.0_c_float) return
      col = alpha_multiply(col, st)
      st = 1.0_c_float
      thickness = l%dl%fringe
   endif
   flags = ior(flags_in, l%flags)
   if (iand(flags, ImDrawFlags_InvalidMask_) /= 0_c_int) return
   call work(l, n)
   do i = 1_int32, n - 1_int32
      dx = px(i + 1_int32) - px(i)
      dy = py(i + 1_int32) - py(i)
      d2 = dx * dx + dy * dy
      inv = 0.0_c_float
      if (d2 > 0.0_c_float) inv = 1.0_c_float / sqrt(d2)
      l%wk(1, i) = -dy * inv
      l%wk(2, i) = dx * inv
      l%wk(3, i) = d2
   enddo
   if (iand(flags, ImDrawFlags_Closed) /= 0_c_int) then
      dx = px(1) - px(n)
      dy = py(1) - py(n)
      d2 = dx * dx + dy * dy
      inv = 0.0_c_float
      if (d2 > 0.0_c_float) inv = 1.0_c_float / sqrt(d2)
      l%wk(1, n) = -dy * inv
      l%wk(2, n) = dx * inv
      l%wk(3, n) = d2
   else
      l%wk(1, n) = l%wk(1, n - 1_int32)
      l%wk(2, n) = l%wk(2, n - 1_int32)
      l%wk(3, n) = 0.0_c_float
   endif
   call select_line_texture(l, st, flags, u0, u1, vv, fringe)
   col_trans = without_alpha(col)
   spos = stroke_pos(flags, ImDrawFlags_StrokeCenter)
   if (spos == ImDrawFlags_StrokeLegacy) flags = iand(ior(flags, ImDrawFlags_JoinMiter), not(ImDrawFlags_AALineEnds))
   closed = iand(flags, ImDrawFlags_Closed) /= 0_c_int
   miters = iand(flags, ImDrawFlags_JoinMiter) /= 0_c_int
   t0 = (thickness + fringe) * 0.5_c_float
   if (spos == ImDrawFlags_StrokeOutside) then
      t0 = thickness + fringe * 0.5_c_float
   elseif (spos == ImDrawFlags_StrokeCenterBiased) then
      t0 = center_biased(l, thickness) + fringe * 0.5_c_float
   elseif (spos == ImDrawFlags_StrokeInside) then
      t0 = fringe * 0.5_c_float
   endif
   t1 = (thickness + fringe) - t0
   if (closed) then
      nv = n * merge(2_int32, 4_int32, miters) + 2_int32
      ni = (n * merge(2_int32, 5_int32, miters) + 2_int32) * 3_int32
   else
      nv = (n - 2_int32) * merge(2_int32, 4_int32, miters) + 8_int32
      ni = ((n - 2_int32) * merge(2_int32, 5_int32, miters) + 6_int32) * 3_int32
   endif
   call prim_reserve(l, ni, nv, b, kv, ki)
   ratio = t0 / (t0 + t1)
   u2 = u0 + (u1 - u0) * ratio
   if (t1 > max_inner_offset) then
      t1 = max_inner_offset
      s = (t0 + t1) / (thickness + fringe)
      du = u1 - u0
      u1 = u0 + du * s
   endif
   half_aa = l%dl%fringe * 0.5_c_float
   aa_ends = iand(flags, ior(ImDrawFlags_AALines, ImDrawFlags_AALineEnds)) == ior(ImDrawFlags_AALines, ImDrawFlags_AALineEnds)
   kv0 = kv
   if (.not. closed) then ! start cap
      pi = 2_int32
      pend = n - 1_int32
      p1x = px(1)
      p1y = py(1)
      n1x = l%wk(1, 1)
      n1y = l%wk(2, 1)
      len1 = l%wk(3, 1)
      dirx = n1y
      diry = -n1x
      if (iand(flags, ImDrawFlags_CapSquare) /= 0_c_int) then
         p1x = p1x - (dirx * thickness) * 0.5_c_float
         p1y = p1y - (diry * thickness) * 0.5_c_float
      endif
      if (.not. aa_ends) then
         base = b + (kv - kv0)
         call put(l, kv, p1x - n1x * t0, p1y - n1y * t0, u0, vv(1), col)
         call put(l, kv, p1x + n1x * t1, p1y + n1y * t1, u1, vv(2), col)
      else
         pax = p1x - dirx * half_aa
         pay = p1y - diry * half_aa
         pbx = p1x + dirx * half_aa
         pby = p1y + diry * half_aa
         base = b + (kv - kv0)
         call put(l, kv, pax - n1x * t0, pay - n1y * t0, u0, vv(1), col_trans)
         call put(l, kv, pax + n1x * t1, pay + n1y * t1, u1, vv(2), col_trans)
         nxt = b + (kv - kv0)
         call put(l, kv, pbx - n1x * t0, pby - n1y * t0, u0, vv(1), col)
         call put(l, kv, pbx + n1x * t1, pby + n1y * t1, u1, vv(2), col)
         call tri(l, ki, base, base + 2_int32, base + 3_int32)
         call tri(l, ki, base, base + 3_int32, base + 1_int32)
         base = nxt
      endif
   else ! the wrap-around segment, its two vertices written at the end
      pi = 1_int32
      pend = n
      n1x = l%wk(1, n)
      n1y = l%wk(2, n)
      len1 = l%wk(3, n)
      base = b + (kv - kv0)
      call put(l, kv, 0.0_c_float, 0.0_c_float, u0, vv(1), col)
      call put(l, kv, 0.0_c_float, 0.0_c_float, u1, vv(2), col)
   endif
   if (miters) then
      do i = pi, pend
         n0x = n1x
         n0y = n1y
         p1x = px(i)
         p1y = py(i)
         n1x = l%wk(1, i)
         n1y = l%wk(2, i)
         cos_t = n0x * n1x + n0y * n1y
         sc = im_min(1000.0_c_float, 1.0_c_float / (1.0_c_float + im_max(MITER_ANGLE_LIMIT, cos_t)))
         mox = (n0x + n1x) * sc
         moy = (n0y + n1y) * sc
         nxt = b + (kv - kv0)
         call put(l, kv, p1x - mox * t0, p1y - moy * t0, u0, vv(1), col)
         call put(l, kv, p1x + mox * t1, p1y + moy * t1, u1, vv(2), col)
         call tri(l, ki, base, base + 2_int32, base + 3_int32)
         call tri(l, ki, base, base + 3_int32, base + 1_int32)
         base = nxt
      enddo
   else
      do i = pi, pend
         n0x = n1x
         n0y = n1y
         len0 = len1
         p1x = px(i)
         p1y = py(i)
         n1x = l%wk(1, i)
         n1y = l%wk(2, i)
         len1 = l%wk(3, i)
         cos_t = n0x * n1x + n0y * n1y
         sin_t = n0y * n1x - n0x * n1y
         sc = im_min(1000.0_c_float, 1.0_c_float / (1.0_c_float + im_max(MITER_ANGLE_LIMIT, cos_t)))
         mox = (n0x + n1x) * sc
         moy = (n0y + n1y) * sc
         mds = mox * mox + moy * moy
         if (mds > MITER_LIMIT * MITER_LIMIT) then ! clipped bevel
            rt = merge(t1, t0, sin_t < 0.0_c_float)
            rt2 = rt * rt
            lim = im_max(im_max(len0, len1), rt2)
            rmd = mds * rt2
            if (rmd > lim) then
               s = sqrt(lim / rmd)
               mox = mox * s
               moy = moy * s
            endif
            bnx = n0x + n1x
            bny = n0y + n1y
            d2 = bnx * bnx + bny * bny
            if (d2 > 0.0_c_float) then
               inv = 1.0_c_float / sqrt(d2)
               bnx = bnx * inv
               bny = bny * inv
            endif
            side = ((n0x * bnx + n0y * bny) - 1.0_c_float) / (n0y * bnx - n0x * bny)
            sdx = bny * side
            sdy = -bnx * side
            if (sin_t < 0.0_c_float) then
               call put(l, kv, p1x - (bnx + sdx) * t0, p1y - (bny + sdy) * t0, u0, vv(1), col)
               call put(l, kv, p1x, p1y, u2, vv(1), col)
               nxt = b + (kv - kv0)
               call put(l, kv, p1x - (bnx - sdx) * t0, p1y - (bny - sdy) * t0, u0, vv(1), col)
               call put(l, kv, p1x + mox * t1, p1y + moy * t1, u1, vv(2), col)
               call tri(l, ki, base, base + 2_int32, base + 5_int32)
               call tri(l, ki, base, base + 5_int32, base + 1_int32)
               call tri(l, ki, base + 3_int32, base + 5_int32, base + 2_int32)
               call tri(l, ki, base + 3_int32, base + 2_int32, base + 4_int32)
               call tri(l, ki, base + 3_int32, base + 4_int32, base + 5_int32)
            else
               call put(l, kv, p1x + (bnx + sdx) * t1, p1y + (bny + sdy) * t1, u1, vv(2), col)
               call put(l, kv, p1x, p1y, u2, vv(1), col)
               nxt = b + (kv - kv0)
               call put(l, kv, p1x - mox * t0, p1y - moy * t0, u0, vv(1), col)
               call put(l, kv, p1x + (bnx - sdx) * t1, p1y + (bny - sdy) * t1, u1, vv(2), col)
               call tri(l, ki, base, base + 4_int32, base + 2_int32)
               call tri(l, ki, base, base + 2_int32, base + 1_int32)
               call tri(l, ki, base + 3_int32, base + 2_int32, base + 4_int32)
               call tri(l, ki, base + 3_int32, base + 4_int32, base + 5_int32)
               call tri(l, ki, base + 3_int32, base + 5_int32, base + 2_int32)
            endif
            base = nxt
         else ! miter
            nxt = b + (kv - kv0)
            call put(l, kv, p1x - mox * t0, p1y - moy * t0, u0, vv(1), col)
            call put(l, kv, p1x + mox * t1, p1y + moy * t1, u1, vv(2), col)
            call tri(l, ki, base, base + 2_int32, base + 3_int32)
            call tri(l, ki, base, base + 3_int32, base + 1_int32)
            base = nxt
         endif
      enddo
   endif
   if (.not. closed) then ! end cap
      p1x = px(n)
      p1y = py(n)
      n1x = l%wk(1, n)
      n1y = l%wk(2, n)
      dirx = n1y
      diry = -n1x
      if (iand(flags, ImDrawFlags_CapSquare) /= 0_c_int) then
         p1x = p1x + (dirx * thickness) * 0.5_c_float
         p1y = p1y + (diry * thickness) * 0.5_c_float
      endif
      if (.not. aa_ends) then
         call put(l, kv, p1x - n1x * t0, p1y - n1y * t0, u0, vv(1), col)
         call put(l, kv, p1x + n1x * t1, p1y + n1y * t1, u1, vv(2), col)
         call tri(l, ki, base, base + 2_int32, base + 3_int32)
         call tri(l, ki, base, base + 3_int32, base + 1_int32)
      else
         pax = p1x - dirx * half_aa
         pay = p1y - diry * half_aa
         pbx = p1x + dirx * half_aa
         pby = p1y + diry * half_aa
         nxt = b + (kv - kv0)
         call put(l, kv, pax - n1x * t0, pay - n1y * t0, u0, vv(1), col)
         call put(l, kv, pax + n1x * t1, pay + n1y * t1, u1, vv(2), col)
         call put(l, kv, pbx - n1x * t0, pby - n1y * t0, u0, vv(1), col_trans)
         call put(l, kv, pbx + n1x * t1, pby + n1y * t1, u1, vv(2), col_trans)
         call tri(l, ki, base, base + 2_int32, base + 3_int32)
         call tri(l, ki, base, base + 3_int32, base + 1_int32)
         base = nxt
         call tri(l, ki, base, base + 2_int32, base + 3_int32)
         call tri(l, ki, base, base + 3_int32, base + 1_int32)
      endif
   else ! connect the path
      l%dl%vtx(kv0) = l%dl%vtx(l%hdr_vtx_offset + base + 1_int32)
      l%dl%vtx(kv0 + 1_int32) = l%dl%vtx(l%hdr_vtx_offset + base + 2_int32)
   endif
   call prim_unreserve_to(l, kv, ki)
   endsubroutine polyline

   subroutine line_hv(l, horizontal, a0, a1, c, col_in, thickness_in, flags_in)
   !< `AddLineH` (horizontal) and `AddLineV`: from a0 to a1 along the line, at c across it.
   type(ui_draw_list), intent(inout) :: l            !< List.
   logical,            intent(in)    :: horizontal   !< `AddLineH`.
   real(c_float),      intent(in)    :: a0, a1       !< Ends along the line [pixels].
   real(c_float),      intent(in)    :: c            !< Place across it [pixels].
   integer(c_int32_t), intent(in)    :: col_in       !< Colour.
   real(c_float),      intent(in)    :: thickness_in !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags_in     !< `ImDrawFlags`.
   integer(c_int32_t)                :: col          !< Colour drawn.
   integer(c_int)                    :: f, spos      !< Flags, stroke position.
   real(c_float)                     :: thickness, top !< Thickness, the near side.

   if (alpha(col_in) == 0_int64) return
   col = col_in
   thickness = thickness_in
   f = ior(flags_in, l%flags)
   spos = stroke_pos(f, ImDrawFlags_StrokeInside)
   if (spos == ImDrawFlags_StrokeLegacy) then ! dl_line adds the half pixel to the ends
      if (horizontal) then
         call ui_dl_add_line(l, a0, c, a1, c, col, thickness, f)
      else
         call ui_dl_add_line(l, c, a0, c, a1, col, thickness, f)
      endif
      return
   endif
   top = c
   if (spos == ImDrawFlags_StrokeCenter) then
      top = top - thickness * 0.5_c_float
   elseif (spos == ImDrawFlags_StrokeCenterBiased) then
      top = top - center_biased(l, thickness)
   elseif (spos == ImDrawFlags_StrokeOutside) then
      top = top - thickness
   endif
   if (l%dl%fringe_integer .and. truncated(a0) .and. truncated(a1) .and. truncated(top) .and. truncated(thickness) &
       .and. iand(f, ImDrawFlags_CapSquare) == 0_c_int) then
      if (thickness < l%dl%fringe) then
         if (thickness < (1.0_c_float / 255.0_c_float) * l%dl%fringe) return
         col = alpha_multiply(col, thickness * l%dl%inv_fringe)
         thickness = l%dl%fringe
      endif
      if (horizontal) then
         call prim_rect(l, a0, top, a1, top + thickness, col)
      else
         call prim_rect(l, top, a0, top + thickness, a1, col)
      endif
   else
      f = ior(iand(f, not(ImDrawFlags_StrokeMask_)), spos)
      if (horizontal) then
         call ui_dl_add_line(l, a0, c, a1, c, col, thickness, f)
      else
         call ui_dl_add_line(l, c, a1, c, a0, col, thickness, f)
      endif
   endif
   endsubroutine line_hv

   subroutine rect_filled_baked(l, x0, y0, x1, y1, col, r, k, flags)
   !< `_AddRectFilledBaked`: nine quads, the rounded corners from the baked corner texture k (1-based rounding).
   type(ui_draw_list), intent(inout) :: l      !< List.
   real(c_float),      intent(in)    :: x0, y0 !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1 !< Lower-right corner [pixels].
   integer(c_int32_t), intent(in)    :: col    !< Colour.
   real(c_float),      intent(in)    :: r      !< Corners' size [pixels].
   integer(int32),     intent(in)    :: k      !< Corner texture (`TexUvCorners[k - 1]`).
   integer(c_int),     intent(in)    :: flags  !< Flags (corners).
   real(c_float)                     :: tl, tr, br, bl, ua, va, ub, vb !< Corners' sizes, texture coordinates.
   integer(int32)                    :: b, kv, ki, i, j, idx !< Room, places, quads.

   ua = l%sh%uv_corners(1, k)
   va = l%sh%uv_corners(2, k)
   ub = l%sh%uv_corners(3, k)
   vb = l%sh%uv_corners(4, k)
   call prim_reserve(l, 54_int32, 16_int32, b, kv, ki)
   tl = merge(r, 0.0_c_float, iand(flags, ImDrawFlags_RoundTopLeft) /= 0_c_int)
   tr = merge(r, 0.0_c_float, iand(flags, ImDrawFlags_RoundTopRight) /= 0_c_int)
   br = merge(r, 0.0_c_float, iand(flags, ImDrawFlags_RoundBottomRight) /= 0_c_int)
   bl = merge(r, 0.0_c_float, iand(flags, ImDrawFlags_RoundBottomLeft) /= 0_c_int)
   call put(l, kv, x0, y0, ua, va, col)
   call put(l, kv, x0 + tl, y0, ub, va, col)
   call put(l, kv, x1 - tr, y0, ub, va, col)
   call put(l, kv, x1, y0, ua, va, col)
   call put(l, kv, x0, y0 + tl, ua, vb, col)
   call put(l, kv, x0 + tl, y0 + tl, ub, vb, col)
   call put(l, kv, x1 - tr, y0 + tr, ub, vb, col)
   call put(l, kv, x1, y0 + tr, ua, vb, col)
   call put(l, kv, x0, y1 - bl, ua, vb, col)
   call put(l, kv, x0 + bl, y1 - bl, ub, vb, col)
   call put(l, kv, x1 - br, y1 - br, ub, vb, col)
   call put(l, kv, x1, y1 - br, ua, vb, col)
   call put(l, kv, x0, y1, ua, va, col)
   call put(l, kv, x0 + bl, y1, ub, va, col)
   call put(l, kv, x1 - br, y1, ub, va, col)
   call put(l, kv, x1, y1, ua, va, col)
   idx = b
   do i = 1_int32, 3_int32
      do j = 1_int32, 3_int32
         call tri(l, ki, idx + 4_int32, idx, idx + 1_int32)
         call tri(l, ki, idx + 4_int32, idx + 1_int32, idx + 5_int32)
         idx = idx + 1_int32
      enddo
      idx = idx + 1_int32
   enddo
   endsubroutine rect_filled_baked

   subroutine rect_baked(l, x0, y0, x1, y1, col, r, t, k, flags)
   !< `_AddRectBaked`: the rounded corners from the baked corner texture k (1-based), the sides as quads.
   type(ui_draw_list), intent(inout) :: l      !< List.
   real(c_float),      intent(in)    :: x0, y0 !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1 !< Lower-right corner [pixels].
   integer(c_int32_t), intent(in)    :: col    !< Colour.
   real(c_float),      intent(in)    :: r      !< Corners' size [pixels].
   real(c_float),      intent(in)    :: t      !< Thickness [pixels].
   integer(int32),     intent(in)    :: k      !< Corner texture (`TexUvCorners[k - 1]`).
   integer(c_int),     intent(in)    :: flags  !< Flags (corners).
   real(c_float)                     :: tl, tr, br, bl, ua, va, ub, vb, wu, wv, a0, a1 !< Sizes, texture, sides.
   integer(int32)                    :: b, kv, ki, idx !< Room, places, a quad's first vertex.

   ua = l%sh%uv_corners(1, k)
   va = l%sh%uv_corners(2, k)
   ub = l%sh%uv_corners(3, k)
   vb = l%sh%uv_corners(4, k)
   call prim_reserve(l, 48_int32, 32_int32, b, kv, ki)
   idx = b
   if (iand(flags, ImDrawFlags_RoundTopLeft) /= 0_c_int) then
      call put(l, kv, x0, y0, ua, va, col)
      call put(l, kv, x0 + r, y0, ub, va, col)
      call put(l, kv, x0 + r, y0 + r, ub, vb, col)
      call put(l, kv, x0, y0 + r, ua, vb, col)
      call quad_tris(l, ki, idx)
   endif
   if (iand(flags, ImDrawFlags_RoundTopRight) /= 0_c_int) then
      call put(l, kv, x1 - r, y0, ub, va, col)
      call put(l, kv, x1, y0, ua, va, col)
      call put(l, kv, x1, y0 + r, ua, vb, col)
      call put(l, kv, x1 - r, y0 + r, ub, vb, col)
      call quad_tris(l, ki, idx)
   endif
   if (iand(flags, ImDrawFlags_RoundBottomRight) /= 0_c_int) then
      call put(l, kv, x1 - r, y1 - r, ub, vb, col)
      call put(l, kv, x1, y1 - r, ua, vb, col)
      call put(l, kv, x1, y1, ua, va, col)
      call put(l, kv, x1 - r, y1, ub, va, col)
      call quad_tris(l, ki, idx)
   endif
   if (iand(flags, ImDrawFlags_RoundBottomLeft) /= 0_c_int) then
      call put(l, kv, x0, y1 - r, ua, vb, col)
      call put(l, kv, x0 + r, y1 - r, ub, vb, col)
      call put(l, kv, x0 + r, y1, ub, va, col)
      call put(l, kv, x0, y1, ua, va, col)
      call quad_tris(l, ki, idx)
   endif
   tl = merge(r, 0.0_c_float, iand(flags, ImDrawFlags_RoundTopLeft) /= 0_c_int)
   tr = merge(r, 0.0_c_float, iand(flags, ImDrawFlags_RoundTopRight) /= 0_c_int)
   br = merge(r, 0.0_c_float, iand(flags, ImDrawFlags_RoundBottomRight) /= 0_c_int)
   bl = merge(r, 0.0_c_float, iand(flags, ImDrawFlags_RoundBottomLeft) /= 0_c_int)
   wu = l%dl%uv_white(1)
   wv = l%dl%uv_white(2)
   a0 = x0 + tl ! top
   a1 = x1 - tr
   call put(l, kv, a0, y0, wu, wv, col)
   call put(l, kv, a1, y0, wu, wv, col)
   call put(l, kv, a1, y0 + t, wu, wv, col)
   call put(l, kv, a0, y0 + t, wu, wv, col)
   call quad_tris(l, ki, idx)
   a0 = y0 + im_max(tl, t) ! left
   a1 = y1 - im_max(bl, t)
   call put(l, kv, x0, a0, wu, wv, col)
   call put(l, kv, x0 + t, a0, wu, wv, col)
   call put(l, kv, x0 + t, a1, wu, wv, col)
   call put(l, kv, x0, a1, wu, wv, col)
   call quad_tris(l, ki, idx)
   a0 = y0 + im_max(tr, t) ! right
   a1 = y1 - im_max(br, t)
   call put(l, kv, x1 - t, a0, wu, wv, col)
   call put(l, kv, x1, a0, wu, wv, col)
   call put(l, kv, x1, a1, wu, wv, col)
   call put(l, kv, x1 - t, a1, wu, wv, col)
   call quad_tris(l, ki, idx)
   a0 = x0 + bl ! bottom
   a1 = x1 - br
   call put(l, kv, a0, y1 - t, wu, wv, col)
   call put(l, kv, a1, y1 - t, wu, wv, col)
   call put(l, kv, a1, y1, wu, wv, col)
   call put(l, kv, a0, y1, wu, wv, col)
   call quad_tris(l, ki, idx)
   call prim_unreserve_to(l, kv, ki)
   endsubroutine rect_baked

   subroutine quad_tris(l, ki, idx)
   !< A quad's two triangles (idx, idx + 1, idx + 2), (idx, idx + 2, idx + 3); idx advanced by 4.
   type(ui_draw_list), intent(inout) :: l   !< List.
   integer(int32),     intent(inout) :: ki  !< Index place.
   integer(int32),     intent(inout) :: idx !< The quad's first vertex.

   call tri(l, ki, idx, idx + 1_int32, idx + 2_int32)
   call tri(l, ki, idx, idx + 2_int32, idx + 3_int32)
   idx = idx + 4_int32
   endsubroutine quad_tris

   subroutine rect_tiny_rounding(l, x0, y0, x1, y1, col_in, rounding_in, thickness_in, flags_in)
   !< `_AddRectTinyRounding`: a rounded outline thicker than its rounding, its stroke inside, without folds.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: x0, y0       !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1       !< Lower-right corner [pixels].
   integer(c_int32_t), intent(in)    :: col_in       !< Colour.
   real(c_float),      intent(in)    :: rounding_in  !< Corners' radius [pixels].
   real(c_float),      intent(in)    :: thickness_in !< Thickness [pixels].
   integer(c_int),     intent(in)    :: flags_in     !< Flags.
   real(c_float),      parameter     :: OFF(2, 4) = reshape([1.0_c_float, 1.0_c_float, -1.0_c_float, 1.0_c_float, &
                                                             -1.0_c_float, -1.0_c_float, 1.0_c_float, -1.0_c_float], &
                                                            [2, 4]) !< Corners' directions inward.
   integer(c_int),     parameter     :: CF(4) = [ImDrawFlags_RoundTopLeft, ImDrawFlags_RoundTopRight, &
                                                 ImDrawFlags_RoundBottomRight, ImDrawFlags_RoundBottomLeft] !< Corners.
   integer(c_int32_t)                :: col          !< Colour drawn.
   integer(c_int)                    :: flags        !< Flags.
   real(c_float)                     :: thickness, rounding, st, fringe, hf, stem, ratio !< Sizes.
   real(c_float)                     :: uo, ui, us, vv(2), cpx(4), cpy(4), ox, oy, sx, sy, ix, iy, cx, cy !< Corners.
   integer(int32)                    :: step, cnt, npt, nv, ni, b, kv, ki, kv0, base, corner, a, i, arc, stem_i, inner
   logical                           :: rounded      !< A rounded corner.

   col = col_in
   thickness = thickness_in
   rounding = rounding_in
   st = thickness * l%dl%inv_fringe
   if (st < 1.0_c_float) then
      if (st < 1.0_c_float / 255.0_c_float) return
      col = alpha_multiply(col, st)
      st = 1.0_c_float
      thickness = l%dl%fringe
   endif
   flags = ior(flags_in, l%flags)
   call select_line_texture(l, st, flags, uo, ui, vv, fringe)
   call corner_arc_step(ui_dl_calc_circle_auto_segment_count(l, rounding), step, cnt)
   npt = cnt + 1_int32
   nv = (2_int32 + npt) * 4_int32 + 3_int32
   ni = (4_int32 + npt - 1_int32) * 4_int32 * 3_int32
   call prim_reserve(l, ni, nv, b, kv, ki)
   hf = fringe * 0.5_c_float
   cpx = [x0 - hf, x1 + hf, x1 + hf, x0 - hf]
   cpy = [y0 - hf, y0 - hf, y1 + hf, y1 + hf]
   thickness = thickness + fringe
   rounding = rounding + hf
   stem = im_min(rounding, thickness)
   ratio = stem / thickness
   us = uo + (ui - uo) * ratio
   kv0 = kv
   base = b
   call put(l, kv, 0.0_c_float, 0.0_c_float, ui, vv(1), col)
   call put(l, kv, 0.0_c_float, 0.0_c_float, us, vv(1), col)
   call put(l, kv, 0.0_c_float, 0.0_c_float, uo, vv(1), col)
   do corner = 1_int32, 4_int32
      ox = cpx(corner)
      oy = cpy(corner)
      sx = ox + OFF(1, corner) * stem
      sy = oy + OFF(2, corner) * stem
      ix = ox + OFF(1, corner) * thickness
      iy = oy + OFF(2, corner) * thickness
      rounded = iand(flags, CF(corner)) /= 0_c_int
      arc = b + (kv - kv0)
      if (rounded) then
         cx = ox + OFF(1, corner) * rounding
         cy = oy + OFF(2, corner) * rounding
         a = ARC_Q * (corner - 1_int32)
         do i = 1_int32, npt
            call put(l, kv, cx - l%sh%arc_fast(1, a) * rounding, cy - l%sh%arc_fast(2, a) * rounding, uo, vv(1), col)
            a = mod(a + step, UI_ARCFAST_SIZE)
         enddo
      else
         call put(l, kv, ox, oy, uo, vv(1), col)
      endif
      stem_i = b + (kv - kv0)
      call put(l, kv, sx, sy, us, vv(1), col)
      inner = b + (kv - kv0)
      call put(l, kv, ix, iy, ui, vv(1), col)
      if (rounded) then
         do i = 0_int32, npt - 2_int32
            call tri(l, ki, stem_i, arc + i, arc + i + 1_int32)
         enddo
      endif
      call tri(l, ki, base, arc, stem_i)
      call tri(l, ki, base, stem_i, base + 1_int32)
      call tri(l, ki, base + 1_int32, stem_i, inner)
      call tri(l, ki, base + 1_int32, inner, base + 2_int32)
      base = stem_i - 1_int32
   enddo
   l%dl%vtx(kv0) = l%dl%vtx(l%hdr_vtx_offset + base + 1_int32)
   l%dl%vtx(kv0 + 1_int32) = l%dl%vtx(l%hdr_vtx_offset + base + 2_int32)
   l%dl%vtx(kv0 + 2_int32) = l%dl%vtx(l%hdr_vtx_offset + base + 3_int32)
   call prim_unreserve_to(l, kv, ki)
   endsubroutine rect_tiny_rounding

   subroutine shade_linear_uv(l, v0, v1, ax, ay, bx, by, uax, uay, ubx, uby)
   !< `ShadeVertsLinearUV` with clamping: vertices v0 to v1 (places) get the texture coordinates of their position in
   !< the rectangle (ax, ay)-(bx, by) mapped to (uax, uay)-(ubx, uby).
   type(ui_draw_list), intent(inout) :: l                  !< List.
   integer(int32),     intent(in)    :: v0, v1             !< First and last vertex's places.
   real(c_float),      intent(in)    :: ax, ay, bx, by     !< Rectangle [pixels].
   real(c_float),      intent(in)    :: uax, uay, ubx, uby !< Its texture coordinates.
   real(c_float)                     :: sx, sy, ux, uy, mnx, mny, mxx, mxy, u, v !< Scales, bounds, a vertex's.
   integer(int32)                    :: k                  !< Vertex.

   sx = 0.0_c_float
   sy = 0.0_c_float
   if (bx - ax /= 0.0_c_float) sx = (ubx - uax) / (bx - ax)
   if (by - ay /= 0.0_c_float) sy = (uby - uay) / (by - ay)
   mnx = merge(uax, ubx, uax < ubx)
   mny = merge(uay, uby, uay < uby)
   mxx = merge(uax, ubx, uax >= ubx)
   mxy = merge(uay, uby, uay >= uby)
   do k = v0, v1
      associate(vt => l%dl%vtx(k))
         u = uax + (vt%x - ax) * sx
         v = uay + (vt%y - ay) * sy
         if (u < mnx) then
            u = mnx
         elseif (u > mxx) then
            u = mxx
         endif
         if (v < mny) then
            v = mny
         elseif (v > mxy) then
            v = mxy
         endif
         vt%u = u
         vt%v = v
      endassociate
   enddo
   endsubroutine shade_linear_uv

   ! private: the concave fill (ear clipping, ImTriangulator)

   subroutine concave_fill(l, px, py, n, col)
   !< `AddConcavePolyFilled` of n points in either winding. Dear ImGui's ear clipping wants them clockwise on the screen
   !< (y down): it tells a convex corner by the turn of its two edges, so in a counter-clockwise ring a reflex corner
   !< passes for an ear and a triangle of the concavity is filled, and the fringe goes inward
   !< (szaghi/figure#23). A counter-clockwise ring (negative signed area) is triangulated reversed.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: px(*), py(*) !< Points [pixels].
   integer(int32),     intent(in)    :: n            !< Points.
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   integer(int32),     parameter     :: NFIX = 64_int32 !< Points reversed in fixed arrays (the canvas' own bound).
   real(c_float)                     :: fx(NFIX), fy(NFIX) !< The points reversed.
   real(c_float), allocatable        :: rx(:), ry(:) !< ... beyond NFIX.
   integer(int32)                    :: k            !< Counter.

   if (n < 3_int32) return
   if (dl_ring_area2(px, py, n) < 0.0_c_float) then ! copied by a loop: nvfortran 26.9 gives rx = px(n:1:-1) of an
      if (n <= NFIX) then                          ! assumed-size px the size 0
         do k = 1_int32, n
            fx(k) = px(n + 1_int32 - k)
            fy(k) = py(n + 1_int32 - k)
         enddo
         call concave_ring(l, fx, fy, n, col)
         return
      endif
      allocate(rx(n), ry(n))
      do k = 1_int32, n
         rx(k) = px(n + 1_int32 - k)
         ry(k) = py(n + 1_int32 - k)
      enddo
      call concave_ring(l, rx, ry, n, col)
      return
   endif
   call concave_ring(l, px, py, n, col)
   endsubroutine concave_fill

   subroutine concave_ring(l, px, py, n, col)
   !< `AddConcavePolyFilled` of n points, as Dear ImGui draws it: the points clockwise on the screen.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: px(*), py(*) !< Points [pixels].
   integer(int32),     intent(in)    :: n            !< Points.
   integer(c_int32_t), intent(in)    :: col          !< Colour.
   integer(c_int32_t)                :: col_trans    !< Transparent.
   real(c_float)                     :: u, v, aa, dx, dy, d2, inv, dmx, dmy !< White pixel, fringe, normals.
   integer(int32)                    :: b, kv, ki, t(3), tl, i0, i1, nv, ni !< Room, places, a triangle, counters.

   if (n < 3_int32 .or. alpha(col) == 0_int64) return
   u = l%dl%uv_white(1)
   v = l%dl%uv_white(2)
   if (iand(l%flags, ImDrawFlags_AAFill) /= 0_c_int) then
      aa = l%dl%fringe
      col_trans = without_alpha(col)
      ni = (n - 2_int32) * 3_int32 + n * 6_int32
      nv = n * 2_int32
      call prim_reserve(l, ni, nv, b, kv, ki)
      call ear_init(l, px, py, n, tl)
      do while (tl > 0_int32)
         call ear_next(l, px, py, n, tl, t)
         call tri(l, ki, b + 2_int32 * t(1), b + 2_int32 * t(2), b + 2_int32 * t(3))
      enddo
      call work(l, n)
      i0 = n
      do i1 = 1_int32, n
         dx = px(i1) - px(i0)
         dy = py(i1) - py(i0)
         d2 = dx * dx + dy * dy
         if (d2 > 0.0_c_float) then
            inv = 1.0_c_float / sqrt(d2)
            dx = dx * inv
            dy = dy * inv
         endif
         l%wk(1, i0) = dy
         l%wk(2, i0) = -dx
         i0 = i1
      enddo
      i0 = n
      do i1 = 1_int32, n
         dmx = (l%wk(1, i0) + l%wk(1, i1)) * 0.5_c_float
         dmy = (l%wk(2, i0) + l%wk(2, i1)) * 0.5_c_float
         d2 = dmx * dmx + dmy * dmy
         if (d2 > 0.000001_c_float) then
            inv = 1.0_c_float / d2
            if (inv > 100.0_c_float) inv = 100.0_c_float
            dmx = dmx * inv
            dmy = dmy * inv
         endif
         dmx = dmx * (aa * 0.5_c_float)
         dmy = dmy * (aa * 0.5_c_float)
         call put(l, kv, px(i1) - dmx, py(i1) - dmy, u, v, col)
         call put(l, kv, px(i1) + dmx, py(i1) + dmy, u, v, col_trans)
         call tri(l, ki, b + 2_int32 * (i1 - 1_int32), b + 2_int32 * (i0 - 1_int32), b + 1_int32 + 2_int32 * (i0 - 1_int32))
         call tri(l, ki, b + 1_int32 + 2_int32 * (i0 - 1_int32), b + 1_int32 + 2_int32 * (i1 - 1_int32), &
                  b + 2_int32 * (i1 - 1_int32))
         i0 = i1
      enddo
   else
      ni = (n - 2_int32) * 3_int32
      call prim_reserve(l, ni, n, b, kv, ki)
      do i1 = 1_int32, n
         call put(l, kv, px(i1), py(i1), u, v, col)
      enddo
      call ear_init(l, px, py, n, tl)
      do while (tl > 0_int32)
         call ear_next(l, px, py, n, tl, t)
         call tri(l, ki, b + t(1), b + t(2), b + t(3))
      enddo
   endif
   endsubroutine concave_ring

   subroutine ear_init(l, px, py, n, tl)
   !< `ImTriangulator::Init`: the nodes linked in a ring, the reflex vertices and the ears listed. The work array
   !< holds per node (1-based): its type (0 convex, 1 ear, 2 reflex), next, previous, then the ears' and the reflex
   !< vertices' lists, then the head and the lists' sizes.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: px(*), py(*) !< Points [pixels].
   integer(int32),     intent(in)    :: n            !< Points.
   integer(int32),     intent(out)   :: tl           !< Triangles left.
   integer(int32)                    :: i            !< Node.

   if (.not. allocated(l%iwk)) allocate(l%iwk(5_int32 * max(n, 64_int32) + 3_int32))
   if (size(l%iwk, kind=int32) < 5_int32 * n + 3_int32) then
      deallocate(l%iwk)
      allocate(l%iwk(5_int32 * n + 3_int32))
   endif
   tl = n - 2_int32
   do i = 1_int32, n
      l%iwk(i) = 0_int32
      l%iwk(n + i) = i + 1_int32
      l%iwk(2_int32 * n + i) = i - 1_int32
   enddo
   l%iwk(2_int32 * n + 1_int32) = n
   l%iwk(n + n) = 1_int32
   l%iwk(5_int32 * n + 1_int32) = 1_int32 ! head
   l%iwk(5_int32 * n + 2_int32) = 0_int32 ! ears
   l%iwk(5_int32 * n + 3_int32) = 0_int32 ! reflexes
   call ear_build_reflexes(l, px, py, n, tl)
   call ear_build_ears(l, px, py, n, tl)
   endsubroutine ear_init

   subroutine ear_build_reflexes(l, px, py, n, tl)
   !< `BuildReflexes`: the counter-clockwise corners listed (from the head, tl + 1 nodes).
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: px(*), py(*) !< Points [pixels].
   integer(int32),     intent(in)    :: n            !< Points.
   integer(int32),     intent(in)    :: tl           !< Triangles left.
   integer(int32)                    :: i, k, pv, nx !< Counter, node, neighbours.

   k = l%iwk(5_int32 * n + 1_int32)
   do i = tl, 0_int32, -1_int32
      pv = l%iwk(2_int32 * n + k)
      nx = l%iwk(n + k)
      if (.not. clockwise(px(pv), py(pv), px(k), py(k), px(nx), py(nx))) then
         l%iwk(k) = 2_int32
         l%iwk(5_int32 * n + 3_int32) = l%iwk(5_int32 * n + 3_int32) + 1_int32
         l%iwk(4_int32 * n + l%iwk(5_int32 * n + 3_int32)) = k
      endif
      k = nx
   enddo
   endsubroutine ear_build_reflexes

   subroutine ear_build_ears(l, px, py, n, tl)
   !< `BuildEars`: the convex corners no reflex vertex is inside of listed as ears.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: px(*), py(*) !< Points [pixels].
   integer(int32),     intent(in)    :: n            !< Points.
   integer(int32),     intent(in)    :: tl           !< Triangles left.
   integer(int32)                    :: i, k, pv, nx !< Counter, node, neighbours.

   k = l%iwk(5_int32 * n + 1_int32)
   do i = tl, 0_int32, -1_int32
      pv = l%iwk(2_int32 * n + k)
      nx = l%iwk(n + k)
      if (l%iwk(k) == 0_int32) then
         if (ear_is_ear(l, px, py, n, pv, k, nx)) then
            l%iwk(k) = 1_int32
            l%iwk(5_int32 * n + 2_int32) = l%iwk(5_int32 * n + 2_int32) + 1_int32
            l%iwk(3_int32 * n + l%iwk(5_int32 * n + 2_int32)) = k
         endif
      endif
      k = nx
   enddo
   endsubroutine ear_build_ears

   logical function ear_is_ear(l, px, py, n, i0, i1, i2)
   !< `IsEar`: no reflex vertex (other than the three) inside the triangle i0, i1, i2.
   type(ui_draw_list), intent(in) :: l            !< List.
   real(c_float),      intent(in) :: px(*), py(*) !< Points [pixels].
   integer(int32),     intent(in) :: n            !< Points.
   integer(int32),     intent(in) :: i0, i1, i2   !< Nodes.
   integer(int32)                 :: j, r         !< Reflex.

   ear_is_ear = .false.
   do j = 1_int32, l%iwk(5_int32 * n + 3_int32)
      r = l%iwk(4_int32 * n + j)
      if (r /= i0 .and. r /= i1 .and. r /= i2) then
         if (contains_point(px(i0), py(i0), px(i1), py(i1), px(i2), py(i2), px(r), py(r))) return
      endif
   enddo
   ear_is_ear = .true.
   endfunction ear_is_ear

   subroutine ear_next(l, px, py, n, tl, t)
   !< `GetNextTriangle`: the last ear clipped (the list rebuilt, the ring reversed, when there is none).
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: px(*), py(*) !< Points [pixels].
   integer(int32),     intent(in)    :: n            !< Points.
   integer(int32),     intent(inout) :: tl           !< Triangles left.
   integer(int32),     intent(out)   :: t(3)         !< The triangle's points, 0-based.
   integer(int32)                    :: e, pv, nx, i, k !< Ear, neighbours, counter, node.

   if (l%iwk(5_int32 * n + 2_int32) == 0_int32) then
      call ear_flip(l, n)
      k = l%iwk(5_int32 * n + 1_int32)
      do i = tl, 0_int32, -1_int32
         l%iwk(k) = 0_int32
         k = l%iwk(n + k)
      enddo
      l%iwk(5_int32 * n + 3_int32) = 0_int32
      call ear_build_reflexes(l, px, py, n, tl)
      call ear_build_ears(l, px, py, n, tl)
      if (l%iwk(5_int32 * n + 2_int32) == 0_int32) then ! degenerate: the first triangle
         l%iwk(3_int32 * n + 1_int32) = l%iwk(5_int32 * n + 1_int32)
         l%iwk(5_int32 * n + 2_int32) = 1_int32
      endif
   endif
   e = l%iwk(3_int32 * n + l%iwk(5_int32 * n + 2_int32))
   l%iwk(5_int32 * n + 2_int32) = l%iwk(5_int32 * n + 2_int32) - 1_int32
   pv = l%iwk(2_int32 * n + e)
   nx = l%iwk(n + e)
   t = [pv - 1_int32, e - 1_int32, nx - 1_int32]
   l%iwk(2_int32 * n + nx) = pv ! unlink
   l%iwk(n + pv) = nx
   if (e == l%iwk(5_int32 * n + 1_int32)) l%iwk(5_int32 * n + 1_int32) = nx
   call ear_reclassify(l, px, py, n, pv)
   call ear_reclassify(l, px, py, n, nx)
   tl = tl - 1_int32
   endsubroutine ear_next

   subroutine ear_flip(l, n)
   !< `FlipNodeList`: the ring reversed.
   type(ui_draw_list), intent(inout) :: l                  !< List.
   integer(int32),     intent(in)    :: n                  !< Points.
   integer(int32)                    :: h, prv, cur, tmp   !< Head, nodes.

   h = l%iwk(5_int32 * n + 1_int32)
   prv = h
   cur = l%iwk(n + h)
   l%iwk(n + prv) = prv
   l%iwk(2_int32 * n + prv) = prv
   do while (cur /= h)
      tmp = l%iwk(n + cur)
      l%iwk(n + cur) = prv
      l%iwk(2_int32 * n + prv) = cur
      l%iwk(n + h) = cur
      l%iwk(2_int32 * n + cur) = h
      prv = cur
      cur = tmp
   enddo
   l%iwk(5_int32 * n + 1_int32) = prv
   endsubroutine ear_flip

   subroutine ear_reclassify(l, px, py, n, k)
   !< `ReclassifyNode`: node k's type from its neighbours, the lists updated.
   type(ui_draw_list), intent(inout) :: l            !< List.
   real(c_float),      intent(in)    :: px(*), py(*) !< Points [pixels].
   integer(int32),     intent(in)    :: n            !< Points.
   integer(int32),     intent(in)    :: k            !< Node.
   integer(int32)                    :: pv, nx, ty   !< Neighbours, type.

   pv = l%iwk(2_int32 * n + k)
   nx = l%iwk(n + k)
   if (.not. clockwise(px(pv), py(pv), px(k), py(k), px(nx), py(nx))) then
      ty = 2_int32
   elseif (ear_is_ear(l, px, py, n, pv, k, nx)) then
      ty = 1_int32
   else
      ty = 0_int32
   endif
   if (ty == l%iwk(k)) return
   if (l%iwk(k) == 2_int32) then
      call ear_erase(l, 4_int32 * n, 5_int32 * n + 3_int32, k)
   elseif (l%iwk(k) == 1_int32) then
      call ear_erase(l, 3_int32 * n, 5_int32 * n + 2_int32, k)
   endif
   if (ty == 2_int32) then
      l%iwk(5_int32 * n + 3_int32) = l%iwk(5_int32 * n + 3_int32) + 1_int32
      l%iwk(4_int32 * n + l%iwk(5_int32 * n + 3_int32)) = k
   elseif (ty == 1_int32) then
      l%iwk(5_int32 * n + 2_int32) = l%iwk(5_int32 * n + 2_int32) + 1_int32
      l%iwk(3_int32 * n + l%iwk(5_int32 * n + 2_int32)) = k
   endif
   l%iwk(k) = ty
   endsubroutine ear_reclassify

   subroutine ear_erase(l, base, size_at, k)
   !< `find_erase_unsorted`: node k removed from a list (the last one moved in its place), searched from the end.
   type(ui_draw_list), intent(inout) :: l       !< List.
   integer(int32),     intent(in)    :: base    !< The list's place in the work array.
   integer(int32),     intent(in)    :: size_at !< Its size's place.
   integer(int32),     intent(in)    :: k       !< Node.
   integer(int32)                    :: j       !< Entry.

   do j = l%iwk(size_at), 1_int32, -1_int32
      if (l%iwk(base + j) == k) then
         l%iwk(base + j) = l%iwk(base + l%iwk(size_at))
         l%iwk(size_at) = l%iwk(size_at) - 1_int32
         return
      endif
   enddo
   endsubroutine ear_erase

   pure logical function clockwise(ax, ay, bx, by, cx, cy)
   !< `ImTriangleIsClockwise`.
   real(c_float), intent(in) :: ax, ay, bx, by, cx, cy !< Corners.

   clockwise = ((bx - ax) * (cy - by)) - ((cx - bx) * (by - ay)) > 0.0_c_float
   endfunction clockwise

   pure logical function contains_point(ax, ay, bx, by, cx, cy, x, y)
   !< `ImTriangleContainsPoint`.
   real(c_float), intent(in) :: ax, ay, bx, by, cx, cy !< Corners.
   real(c_float), intent(in) :: x, y                   !< Point.
   logical                   :: b1, b2, b3             !< Sides.

   b1 = ((x - bx) * (ay - by) - (y - by) * (ax - bx)) < 0.0_c_float
   b2 = ((x - cx) * (by - cy) - (y - cy) * (bx - cx)) < 0.0_c_float
   b3 = ((x - ax) * (cy - ay) - (y - ay) * (cx - ax)) < 0.0_c_float
   contains_point = (b1 .eqv. b2) .and. (b2 .eqv. b3)
   endfunction contains_point

   ! private: helpers

   subroutine work(l, n)
   !< Work room for n points.
   type(ui_draw_list), intent(inout) :: l !< List.
   integer(int32),     intent(in)    :: n !< Points.

   if (allocated(l%wk)) then
      if (size(l%wk, 2, kind=int32) >= n) return
      deallocate(l%wk)
   endif
   allocate(l%wk(3, max(n, 256_int32)))
   endsubroutine work

   pure subroutine corner_arc_step(segments, step, cnt)
   !< `CalcCornerArcStepAndCount`: the step through the arc table and the steps of a quarter turn.
   integer(int32), intent(in)  :: segments !< Segments of a circle.
   integer(int32), intent(out) :: step     !< Step.
   integer(int32), intent(out) :: cnt      !< Steps.

   step = min(max(UI_ARCFAST_SIZE / segments, 1_int32), ARC_Q)
   cnt = ARC_Q / step
   if (step * cnt /= ARC_Q) step = ARC_Q / cnt
   endsubroutine corner_arc_step

   pure function circle_segments(radius, max_error) result(n)
   !< IM_DRAWLIST_CIRCLE_AUTO_SEGMENT_CALC: the segments of a circle within the error, even, 4 to 512.
   real(c_float), intent(in) :: radius    !< Radius [pixels].
   real(c_float), intent(in) :: max_error !< Error [pixels].
   integer(int32)            :: n         !< Segments.

   n = ceiling(IM_PI / c_acosf(1.0_c_float - im_min(max_error, radius) / radius), int32)
   n = ((n + 1_int32) / 2_int32) * 2_int32
   n = min(max(n, SEG_MIN), SEG_MAX)
   endfunction circle_segments

   pure function approx_apothem(n) result(a)
   !< `ApproxApothem`: cos(pi / n) within 0.001%.
   integer(int32), intent(in) :: n !< Sides.
   real(c_float)              :: a !< Apothem of a unit circle.
   real(c_float)              :: u !< 1/n.

   u = 1.0_c_float / real(n, c_float)
   a = (((4.058712_c_float * u) * u - 4.934802_c_float) * u) * u + 1.0_c_float
   endfunction approx_apothem

   pure subroutine clamp_rounding(flags, w, h, r)
   !< A radius kept within the rectangle: half a side where two corners on it are rounded, the side else, less 1.
   integer(c_int), intent(in)    :: flags !< Flags (corners).
   real(c_float),  intent(in)    :: w, h  !< Width, height [pixels].
   real(c_float),  intent(inout) :: r     !< Radius [pixels].
   real(c_float)                 :: fac   !< Factor.

   fac = 1.0_c_float
   if (iand(flags, ImDrawFlags_RoundTop) == ImDrawFlags_RoundTop .or. &
       iand(flags, ImDrawFlags_RoundBottom) == ImDrawFlags_RoundBottom) fac = 0.5_c_float
   r = im_min(r, abs(w) * fac - 1.0_c_float)
   fac = 1.0_c_float
   if (iand(flags, ImDrawFlags_RoundLeft) == ImDrawFlags_RoundLeft .or. &
       iand(flags, ImDrawFlags_RoundRight) == ImDrawFlags_RoundRight) fac = 0.5_c_float
   r = im_min(r, abs(h) * fac - 1.0_c_float)
   endsubroutine clamp_rounding

   pure logical function has_rounding(l, r)
   !< IM_HAS_ROUNDING: a radius worth rounding (a quarter of the fringe at least).
   type(ui_draw_list), intent(in) :: l !< List.
   real(c_float),      intent(in) :: r !< Radius [pixels].

   has_rounding = r >= 0.25_c_float * l%dl%fringe
   endfunction has_rounding

   pure function center_biased(l, thickness) result(o)
   !< `_CalculateCenterBiasedOffset`: one side of the stroke on a pixel's edge.
   type(ui_draw_list), intent(in) :: l         !< List.
   real(c_float),      intent(in) :: thickness !< Thickness [pixels].
   real(c_float)                  :: o         !< Outside offset [pixels].
   real(c_float)                  :: st        !< On screen.
   integer(int32)                 :: s         !< ... truncated.

   st = thickness * l%dl%inv_fringe
   s = int(st, int32)
   o = (real(s / 2_int32, c_float) + real(iand(s, 1_int32), c_float) * (st - real(s, c_float))) * l%dl%fringe
   endfunction center_biased

   pure function stroke_pos(flags, default) result(p)
   !< `_GetStrokePos`: the flags' stroke position, else the default.
   integer(c_int), intent(in) :: flags   !< Flags.
   integer(c_int), intent(in) :: default !< Default position.
   integer(c_int)             :: p       !< Position.

   p = iand(flags, ImDrawFlags_StrokeMask_)
   if (p == 0_c_int) p = default
   endfunction stroke_pos

   pure elemental function im_min(a, b) result(m)
   !< `ImMin`: `a < b ? a : b`.
   real(c_float), intent(in) :: a, b !< Values.
   real(c_float)             :: m    !< Smaller.

   m = b
   if (a < b) m = a
   endfunction im_min

   pure elemental function im_max(a, b) result(m)
   !< `ImMax`: `a >= b ? a : b`.
   real(c_float), intent(in) :: a, b !< Values.
   real(c_float)             :: m    !< Larger.

   m = b
   if (a >= b) m = a
   endfunction im_max

   pure function im_floor(f) result(r)
   !< `ImFloor`: `(float)((f >= 0 || (float)(int)f == f) ? (int)f : (int)f - 1)`.
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Floor.

   if (f >= 0.0_c_float .or. real(int(f, int32), c_float) == f) then
      r = real(int(f, int32), c_float)
   else
      r = real(int(f, int32) - 1_int32, c_float)
   endif
   endfunction im_floor

   pure logical function truncated(a)
   !< `ImIsTruncated`: a has no fractional part (as `(float)(int)a == a`).
   real(c_float), intent(in) :: a !< Value.

   truncated = abs(a) < 2.0e9_c_float
   if (truncated) truncated = real(int(a, int32), c_float) == a
   endfunction truncated

   pure logical function same_bits(a, b)
   !< Two floats equal to the bit (as `memcmp`): equal values of the same sign (+0 and -0 differ), or two NaNs of the
   !< same bits. `transfer` only for NaNs: nvfortran calls its runtime for every `transfer`.
   real(c_float), intent(in) :: a, b !< Values.

   if (a == b) then
      same_bits = sign(1.0_c_float, a) == sign(1.0_c_float, b)
   elseif (a /= a .and. b /= b) then
      same_bits = transfer(a, 0_int32) == transfer(b, 0_int32)
   else
      same_bits = .false.
   endif
   endfunction same_bits

   pure logical function same_clip(a, b)
   !< Two clip rectangles equal to the bit, side by side: equal values of the same sign, or two NaNs of the same bits
   !< (`same_bits`); the first side that differs ends it (no call but for NaNs).
   real(c_float), intent(in) :: a(4), b(4) !< Rectangles.
   integer(int32)            :: k          !< Side.

   same_clip = .false.
   do k = 1_int32, 4_int32
      if (a(k) == b(k)) then
         if (a(k) == 0.0_c_float) then ! +0 and -0 differ
            if (sign(1.0_c_float, a(k)) /= sign(1.0_c_float, b(k))) return
         endif
      elseif (a(k) == a(k) .or. b(k) == b(k)) then ! different values, not two NaNs
         return
      elseif (.not. same_bits(a(k), b(k))) then ! two NaNs
         return
      endif
   enddo
   same_clip = .true.
   endfunction same_clip

   logical function same_tex(da, ia, db, ib)
   !< Two texture references equal (`ImTextureRef`'s `==`).
   type(c_ptr),          intent(in) :: da, db !< Data.
   integer(c_long_long), intent(in) :: ia, ib !< Ids.

   same_tex = ia == ib
   if (.not. same_tex) return
   if (c_associated(da, db)) return ! the usual case first: one test (a call on ifx)
   same_tex = .not. (c_associated(da) .or. c_associated(db)) ! both null
   endfunction same_tex

   pure function alpha(col) result(a)
   !< The alpha of a packed colour, 0-255.
   integer(c_int32_t), intent(in) :: col !< Colour.
   integer(int64)                 :: a   !< Alpha.

   a = ishft(iand(as_u32(col), ALPHA_MASK), -24)
   endfunction alpha

   pure function without_alpha(col) result(c)
   !< The colour, transparent (`col & ~IM_COL32_A_MASK`).
   integer(c_int32_t), intent(in) :: col !< Colour.
   integer(c_int32_t)             :: c   !< Transparent.

   c = packed(iand(as_u32(col), U32 - 1_int64 - ALPHA_MASK))
   endfunction without_alpha

   pure function alpha_multiply(col, mul) result(c)
   !< `ImAlphaMultiply`: the alpha times mul (in [0, 1), truncated).
   integer(c_int32_t), intent(in) :: col !< Colour.
   real(c_float),      intent(in) :: mul !< Factor.
   integer(c_int32_t)             :: c   !< Colour.
   integer(int64)                 :: a   !< Alpha.

   a = int(real(alpha(col), c_float) * mul, int64)
   c = packed(ior(iand(as_u32(col), U32 - 1_int64 - ALPHA_MASK), ishft(a, 24)))
   endfunction alpha_multiply

   pure function as_u32(col) result(u)
   !< A packed colour as the unsigned 32-bit value it is, in 64 bits.
   integer(c_int32_t), intent(in) :: col !< Colour.
   integer(int64)                 :: u   !< 0 to 2**32 - 1.

   u = int(col, int64)
   if (u < 0_int64) u = u + U32
   endfunction as_u32

   pure function packed(u) result(col)
   !< An unsigned 32-bit value (in 64 bits) as the packed colour's `c_int32_t`.
   integer(int64), intent(in) :: u   !< 0 to 2**32 - 1.
   integer(c_int32_t)         :: col !< Colour.

   if (u >= U32 / 2_int64) then
      col = int(u - U32, c_int32_t)
   else
      col = int(u, c_int32_t)
   endif
   endfunction packed
endmodule figure_ui_drawlist
