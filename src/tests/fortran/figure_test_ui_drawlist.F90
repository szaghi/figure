!< figure_test_ui_drawlist_lib, figure_test_ui_drawlist's two lists (Dear ImGui's, B's), the calls on both, the checks.
module figure_test_ui_drawlist_lib
!< figure_test_ui_drawlist_lib, figure_test_ui_drawlist's two lists (Dear ImGui's, B's), the calls on both, the checks.
!<
!< Dear ImGui's list is a standalone `ImDrawList` on the context's shared data (`ImDrawList_ImDrawList`), reset for each
!< case as Dear ImGui resets a viewport's foreground list (`_ResetForNewFrame`, `_SetPixelDensity`, the font atlas
!< pushed, the display's clip rectangle), its `Flags` then written; B's list (figure_ui_drawlist) is given the same
!< calls. Each `both_*` draws the same call into both. `finish` compares them: the commands (count, clip rectangle to
!< the bit, texture, vertex offset, index offset, count, callback), `_VtxCurrentIdx`, the vertices (position and
!< texture coordinates to the bit, colour) and the indices; a mismatch prints the case, its parameters and the largest
!< difference. Dear ImGui's callbacks (`AddCallback`) are five functions of this module, one per figure_render kind B
!< writes (`ui_dl_add_callback`): the samplers' four and a program's own (G3, H7). The `ImTextureRef` by value of
!< `AddImageQuad`/`AddImageRounded` (no glue for them) is passed as its two members, which the x86-64 System V ABI
!< passes in the same two integer registers as the 16-byte struct.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_f_pointer, c_float, c_funloc, c_funptr, c_int, &
                                        c_int8_t, c_int16_t, c_int32_t, c_int64_t, c_intptr_t, c_long_long, c_loc, &
                                        c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure_c_native, only : fig_texture_create, fig_texture_update
use figure_cimgui, only : im_vec2, im_texture_ref
use figure_cimgui_core, only : ImDrawList_AddCircle, ImDrawList_AddCircleFilled, ImDrawList_AddConcavePolyFilled, &
                               ImDrawList_AddConvexPolyFilled, ImDrawList_AddImage, ImDrawList_AddLine,            &
                               ImDrawList_AddPolyline, ImDrawList_AddRect, ImDrawList_AddRectFilled,               &
                               ImDrawList_AddRectFilledMultiColor, ImDrawList_AddTriangleFilled,                   &
                               ImDrawList_PopClipRect, ImDrawList_PopTexture, ImDrawList_PushClipRect,             &
                               ImDrawList_PushTexture, ImDrawList_AddCallback, figure_ImDrawList_sampler
use figure_drawlist, only : draw_vert
use figure_render, only : render_frame, RENDER_DRAW, RENDER_RESET, RENDER_SAMPLER_FROM_TEXTURE, RENDER_SAMPLER_LINEAR, &
                          RENDER_SAMPLER_NEAREST, RENDER_CALLBACK
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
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
use figure_cimgui_enums, only : ImDrawFlags_AAFill, ImDrawFlags_AALineEnds, ImDrawFlags_AALines, ImDrawFlags_CapSquare, &
                                ImDrawFlags_Closed, ImDrawFlags_JoinMiter, ImDrawFlags_RoundNone, ImDrawFlags_StrokeCenter, &
                                ImDrawFlags_StrokeCenterBiased, ImDrawFlags_StrokeInside, ImDrawFlags_StrokeLegacy,     &
                                ImDrawFlags_StrokeOutside, ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_UseVtxOffset

implicit none
private
public :: setup, teardown, run_cases, compose, frame_hook, picture_checked, picture_ok, ncase, nfail, nshared_fail
public :: nvtx_total, nidx_total, ncmd_total
public :: W, H

integer(int32), parameter :: W = 480_int32  !< Display width [pixels].
integer(int32), parameter :: H = 360_int32  !< Display height [pixels].
integer(int32), parameter :: NPRINT = 25_int32 !< Failures printed at most.

type, bind(C) :: im_vector
   !< `ImVector<T>`.
   integer(c_int) :: size     !< Size.
   integer(c_int) :: capacity !< Capacity.
   type(c_ptr)    :: data     !< Data.
endtype im_vector

type, bind(C) :: im_list_head
   !< `ImDrawList`'s first members (imgui.h, 1.93) up to `_CmdHeader`.
   type(im_vector)    :: cmd            !< CmdBuffer.
   type(im_vector)    :: idx            !< IdxBuffer.
   type(im_vector)    :: vtx            !< VtxBuffer.
   integer(c_int)     :: flags          !< Flags.
   integer(c_int)     :: vtx_current    !< _VtxCurrentIdx.
   type(c_ptr)        :: data           !< _Data.
   type(c_ptr)        :: vtx_write      !< _VtxWritePtr.
   type(c_ptr)        :: idx_write      !< _IdxWritePtr.
   type(im_vector)    :: path           !< _Path.
   real(c_float)      :: hdr_clip(4)    !< _CmdHeader.ClipRect.
   type(c_ptr)        :: hdr_tex_data   !< _CmdHeader.TexRef._TexData.
   integer(c_int64_t) :: hdr_tex_id     !< _CmdHeader.TexRef._TexID.
   integer(c_int)     :: hdr_vtx_offset !< _CmdHeader.VtxOffset.
endtype im_list_head

type, bind(C) :: im_cmd
   !< `ImDrawCmd` (imgui.h, 1.93).
   real(c_float)      :: clip(4)    !< ClipRect.
   type(c_ptr)        :: tex_data   !< TexRef._TexData.
   integer(c_int64_t) :: tex_id     !< TexRef._TexID.
   integer(c_int)     :: vtx_offset !< VtxOffset.
   integer(c_int)     :: idx_offset !< IdxOffset.
   integer(c_int)     :: elem_count !< ElemCount.
   type(c_funptr)     :: callback   !< UserCallback.
   type(c_ptr)        :: cb_data    !< UserCallbackData.
   integer(c_int)     :: cb_size    !< UserCallbackDataSize.
   integer(c_int)     :: cb_offset  !< UserCallbackDataOffset.
endtype im_cmd

type, bind(C) :: im_shared
   !< `ImDrawListSharedData` (imgui_internal.h, 1.93).
   real(c_float)       :: uv_white(2)        !< TexUvWhitePixel.
   type(c_ptr)         :: uv_lines           !< TexUvLines.
   type(c_ptr)         :: uv_corners         !< TexUvCorners.
   type(c_ptr)         :: atlas              !< FontAtlas.
   type(c_ptr)         :: font               !< Font.
   real(c_float)       :: font_size          !< FontSize.
   real(c_float)       :: font_scale         !< FontScale.
   real(c_float)       :: curve_max_error    !< CurveTessellationMaxError.
   real(c_float)       :: circle_max_error   !< CircleTessellationMaxError.
   integer(c_int)      :: initial_flags      !< InitialDrawFlags.
   real(c_float)       :: clip_fullscreen(4) !< ClipRectFullscreen.
   type(im_vector)     :: temp               !< TempBuffer.
   type(im_vector)     :: lists              !< DrawLists.
   type(c_ptr)         :: context            !< Context.
   real(c_float)       :: arc_fast(2, 48)    !< ArcFastVtx.
   real(c_float)       :: arc_fast_cutoff    !< ArcFastRadiusCutoff.
   integer(c_int8_t)   :: circle_counts(64)  !< CircleSegmentCounts.
endtype im_shared

interface
   function igGetDrawListSharedData() result(res) bind(C, name='igGetDrawListSharedData')
   !< ImGui::GetDrawListSharedData().
   import :: c_ptr
   implicit none
   type(c_ptr) :: res !< Shared data.
   endfunction igGetDrawListSharedData

   function igGetMainViewport() result(res) bind(C, name='igGetMainViewport')
   !< ImGui::GetMainViewport().
   import :: c_ptr
   implicit none
   type(c_ptr) :: res !< Viewport.
   endfunction igGetMainViewport

   function igGetForegroundDrawList_ViewportPtr(viewport) result(res) bind(C, name='igGetForegroundDrawList_ViewportPtr')
   !< ImGui::GetForegroundDrawList(ImGuiViewport*).
   import :: c_ptr
   implicit none
   type(c_ptr), value :: viewport !< Viewport.
   type(c_ptr)        :: res      !< List.
   endfunction igGetForegroundDrawList_ViewportPtr

   function ImDrawList_ImDrawList(shared) result(res) bind(C, name='ImDrawList_ImDrawList')
   !< ImDrawList::ImDrawList(ImDrawListSharedData*).
   import :: c_ptr
   implicit none
   type(c_ptr), value :: shared !< Shared data.
   type(c_ptr)        :: res    !< List.
   endfunction ImDrawList_ImDrawList

   subroutine ImDrawList_destroy(self) bind(C, name='ImDrawList_destroy')
   !< delete ImDrawList.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< List.
   endsubroutine ImDrawList_destroy

   subroutine ImDrawList__ResetForNewFrame(self) bind(C, name='ImDrawList__ResetForNewFrame')
   !< ImDrawList::_ResetForNewFrame().
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< List.
   endsubroutine ImDrawList__ResetForNewFrame

   subroutine ImDrawList__SetPixelDensity(self, d) bind(C, name='ImDrawList__SetPixelDensity')
   !< ImDrawList::_SetPixelDensity(float).
   import :: c_float, c_ptr
   implicit none
   type(c_ptr),   value :: self !< List.
   real(c_float), value :: d    !< Density.
   endsubroutine ImDrawList__SetPixelDensity

   subroutine ImDrawList_PushDrawFlag(self, flags, enabled) bind(C, name='ImDrawList_PushDrawFlag')
   !< ImDrawList::PushDrawFlag(ImDrawFlags,bool).
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self    !< List.
   integer(c_int),  value :: flags   !< Flags.
   logical(c_bool), value :: enabled !< Set.
   endsubroutine ImDrawList_PushDrawFlag

   subroutine ImDrawList_PopDrawFlag(self) bind(C, name='ImDrawList_PopDrawFlag')
   !< ImDrawList::PopDrawFlag().
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< List.
   endsubroutine ImDrawList_PopDrawFlag

   subroutine ImDrawList_AddLineH(self, x0, x1, y, col, t, flags) bind(C, name='ImDrawList_AddLineH')
   !< ImDrawList::AddLineH.
   import :: c_float, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self      !< List.
   real(c_float),  value :: x0, x1, y !< Line.
   integer(c_int), value :: col       !< Colour.
   real(c_float),  value :: t         !< Thickness.
   integer(c_int), value :: flags     !< Flags.
   endsubroutine ImDrawList_AddLineH

   subroutine ImDrawList_AddLineV(self, x, y0, y1, col, t, flags) bind(C, name='ImDrawList_AddLineV')
   !< ImDrawList::AddLineV.
   import :: c_float, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self      !< List.
   real(c_float),  value :: x, y0, y1 !< Line.
   integer(c_int), value :: col       !< Colour.
   real(c_float),  value :: t         !< Thickness.
   integer(c_int), value :: flags     !< Flags.
   endsubroutine ImDrawList_AddLineV

   subroutine ImDrawList_AddQuad(self, p1, p2, p3, p4, col, t, flags) bind(C, name='ImDrawList_AddQuad')
   !< ImDrawList::AddQuad.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self           !< List.
   type(im_vec2),  value :: p1, p2, p3, p4 !< Corners.
   integer(c_int), value :: col            !< Colour.
   real(c_float),  value :: t              !< Thickness.
   integer(c_int), value :: flags          !< Flags.
   endsubroutine ImDrawList_AddQuad

   subroutine ImDrawList_AddQuadFilled(self, p1, p2, p3, p4, col) bind(C, name='ImDrawList_AddQuadFilled')
   !< ImDrawList::AddQuadFilled.
   import :: c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self           !< List.
   type(im_vec2),  value :: p1, p2, p3, p4 !< Corners.
   integer(c_int), value :: col            !< Colour.
   endsubroutine ImDrawList_AddQuadFilled

   subroutine ImDrawList_AddTriangle(self, p1, p2, p3, col, t, flags) bind(C, name='ImDrawList_AddTriangle')
   !< ImDrawList::AddTriangle.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self       !< List.
   type(im_vec2),  value :: p1, p2, p3 !< Corners.
   integer(c_int), value :: col        !< Colour.
   real(c_float),  value :: t          !< Thickness.
   integer(c_int), value :: flags      !< Flags.
   endsubroutine ImDrawList_AddTriangle

   subroutine ImDrawList_AddNgon(self, c, r, col, n, t, flags) bind(C, name='ImDrawList_AddNgon')
   !< ImDrawList::AddNgon.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self  !< List.
   type(im_vec2),  value :: c     !< Centre.
   real(c_float),  value :: r     !< Radius.
   integer(c_int), value :: col   !< Colour.
   integer(c_int), value :: n     !< Sides.
   real(c_float),  value :: t     !< Thickness.
   integer(c_int), value :: flags !< Flags.
   endsubroutine ImDrawList_AddNgon

   subroutine ImDrawList_AddNgonFilled(self, c, r, col, n) bind(C, name='ImDrawList_AddNgonFilled')
   !< ImDrawList::AddNgonFilled.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self !< List.
   type(im_vec2),  value :: c    !< Centre.
   real(c_float),  value :: r    !< Radius.
   integer(c_int), value :: col  !< Colour.
   integer(c_int), value :: n    !< Sides.
   endsubroutine ImDrawList_AddNgonFilled

   subroutine ImDrawList_AddEllipse(self, c, r, col, rot, n, t, flags) bind(C, name='ImDrawList_AddEllipse')
   !< ImDrawList::AddEllipse.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self  !< List.
   type(im_vec2),  value :: c, r  !< Centre, radii.
   integer(c_int), value :: col   !< Colour.
   real(c_float),  value :: rot   !< Rotation.
   integer(c_int), value :: n     !< Segments.
   real(c_float),  value :: t     !< Thickness.
   integer(c_int), value :: flags !< Flags.
   endsubroutine ImDrawList_AddEllipse

   subroutine ImDrawList_AddEllipseFilled(self, c, r, col, rot, n) bind(C, name='ImDrawList_AddEllipseFilled')
   !< ImDrawList::AddEllipseFilled.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self !< List.
   type(im_vec2),  value :: c, r !< Centre, radii.
   integer(c_int), value :: col  !< Colour.
   real(c_float),  value :: rot  !< Rotation.
   integer(c_int), value :: n    !< Segments.
   endsubroutine ImDrawList_AddEllipseFilled

   subroutine ImDrawList_AddBezierCubic(self, p1, p2, p3, p4, col, t, n, flags) bind(C, name='ImDrawList_AddBezierCubic')
   !< ImDrawList::AddBezierCubic.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self           !< List.
   type(im_vec2),  value :: p1, p2, p3, p4 !< Control points.
   integer(c_int), value :: col            !< Colour.
   real(c_float),  value :: t              !< Thickness.
   integer(c_int), value :: n              !< Segments.
   integer(c_int), value :: flags          !< Flags.
   endsubroutine ImDrawList_AddBezierCubic

   subroutine ImDrawList_AddBezierQuadratic(self, p1, p2, p3, col, t, n, flags) bind(C, name='ImDrawList_AddBezierQuadratic')
   !< ImDrawList::AddBezierQuadratic.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self       !< List.
   type(im_vec2),  value :: p1, p2, p3 !< Control points.
   integer(c_int), value :: col        !< Colour.
   real(c_float),  value :: t          !< Thickness.
   integer(c_int), value :: n          !< Segments.
   integer(c_int), value :: flags      !< Flags.
   endsubroutine ImDrawList_AddBezierQuadratic

   subroutine ImDrawList_AddImageQuad(self, tex_data, tex_id, p1, p2, p3, p4, uv1, uv2, uv3, uv4, col) &
      bind(C, name='ImDrawList_AddImageQuad')
   !< ImDrawList::AddImageQuad, its ImTextureRef as its two members (the same registers, x86-64 System V).
   import :: c_int, c_long_long, c_ptr, im_vec2
   implicit none
   type(c_ptr),          value :: self                   !< List.
   type(c_ptr),          value :: tex_data               !< TexRef._TexData.
   integer(c_long_long), value :: tex_id                 !< TexRef._TexID.
   type(im_vec2),        value :: p1, p2, p3, p4         !< Corners.
   type(im_vec2),        value :: uv1, uv2, uv3, uv4     !< Texture coordinates.
   integer(c_int),       value :: col                    !< Tint.
   endsubroutine ImDrawList_AddImageQuad

   subroutine ImDrawList_AddImageRounded(self, tex_data, tex_id, p0, p1, uv0, uv1, col, r, flags) &
      bind(C, name='ImDrawList_AddImageRounded')
   !< ImDrawList::AddImageRounded, its ImTextureRef as its two members (the same registers, x86-64 System V).
   import :: c_float, c_int, c_long_long, c_ptr, im_vec2
   implicit none
   type(c_ptr),          value :: self     !< List.
   type(c_ptr),          value :: tex_data !< TexRef._TexData.
   integer(c_long_long), value :: tex_id   !< TexRef._TexID.
   type(im_vec2),        value :: p0, p1   !< Corners.
   type(im_vec2),        value :: uv0, uv1 !< Texture coordinates.
   integer(c_int),       value :: col      !< Tint.
   real(c_float),        value :: r        !< Rounding.
   integer(c_int),       value :: flags    !< Flags.
   endsubroutine ImDrawList_AddImageRounded

   subroutine ImDrawList_PathClear(self) bind(C, name='ImDrawList_PathClear')
   !< ImDrawList::PathClear.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< List.
   endsubroutine ImDrawList_PathClear

   subroutine ImDrawList_PathLineTo(self, p) bind(C, name='ImDrawList_PathLineTo')
   !< ImDrawList::PathLineTo.
   import :: c_ptr, im_vec2
   implicit none
   type(c_ptr),   value :: self !< List.
   type(im_vec2), value :: p    !< Point.
   endsubroutine ImDrawList_PathLineTo

   subroutine ImDrawList_PathLineToMergeDuplicate(self, p) bind(C, name='ImDrawList_PathLineToMergeDuplicate')
   !< ImDrawList::PathLineToMergeDuplicate.
   import :: c_ptr, im_vec2
   implicit none
   type(c_ptr),   value :: self !< List.
   type(im_vec2), value :: p    !< Point.
   endsubroutine ImDrawList_PathLineToMergeDuplicate

   subroutine ImDrawList_PathFillConvex(self, col, flags) bind(C, name='ImDrawList_PathFillConvex')
   !< ImDrawList::PathFillConvex.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self  !< List.
   integer(c_int), value :: col   !< Colour.
   integer(c_int), value :: flags !< Flags.
   endsubroutine ImDrawList_PathFillConvex

   subroutine ImDrawList_PathFillConcave(self, col) bind(C, name='ImDrawList_PathFillConcave')
   !< ImDrawList::PathFillConcave.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self !< List.
   integer(c_int), value :: col  !< Colour.
   endsubroutine ImDrawList_PathFillConcave

   subroutine ImDrawList_PathStroke(self, col, t, flags) bind(C, name='ImDrawList_PathStroke')
   !< ImDrawList::PathStroke.
   import :: c_float, c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self  !< List.
   integer(c_int), value :: col   !< Colour.
   real(c_float),  value :: t     !< Thickness.
   integer(c_int), value :: flags !< Flags.
   endsubroutine ImDrawList_PathStroke

   subroutine ImDrawList_PathArcTo(self, c, r, a0, a1, n) bind(C, name='ImDrawList_PathArcTo')
   !< ImDrawList::PathArcTo.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self   !< List.
   type(im_vec2),  value :: c      !< Centre.
   real(c_float),  value :: r      !< Radius.
   real(c_float),  value :: a0, a1 !< Angles.
   integer(c_int), value :: n      !< Segments.
   endsubroutine ImDrawList_PathArcTo

   subroutine ImDrawList_PathArcToFast(self, c, r, a0, a1) bind(C, name='ImDrawList_PathArcToFast')
   !< ImDrawList::PathArcToFast.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self   !< List.
   type(im_vec2),  value :: c      !< Centre.
   real(c_float),  value :: r      !< Radius.
   integer(c_int), value :: a0, a1 !< Angles [turns/12].
   endsubroutine ImDrawList_PathArcToFast

   subroutine ImDrawList_PathEllipticalArcTo(self, c, r, rot, a0, a1, n) bind(C, name='ImDrawList_PathEllipticalArcTo')
   !< ImDrawList::PathEllipticalArcTo.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self   !< List.
   type(im_vec2),  value :: c, r   !< Centre, radii.
   real(c_float),  value :: rot    !< Rotation.
   real(c_float),  value :: a0, a1 !< Angles.
   integer(c_int), value :: n      !< Segments.
   endsubroutine ImDrawList_PathEllipticalArcTo

   subroutine ImDrawList_PathBezierCubicCurveTo(self, p2, p3, p4, n) bind(C, name='ImDrawList_PathBezierCubicCurveTo')
   !< ImDrawList::PathBezierCubicCurveTo.
   import :: c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self       !< List.
   type(im_vec2),  value :: p2, p3, p4 !< Control points.
   integer(c_int), value :: n          !< Segments.
   endsubroutine ImDrawList_PathBezierCubicCurveTo

   subroutine ImDrawList_PathBezierQuadraticCurveTo(self, p2, p3, n) bind(C, name='ImDrawList_PathBezierQuadraticCurveTo')
   !< ImDrawList::PathBezierQuadraticCurveTo.
   import :: c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self   !< List.
   type(im_vec2),  value :: p2, p3 !< Control points.
   integer(c_int), value :: n      !< Segments.
   endsubroutine ImDrawList_PathBezierQuadraticCurveTo

   subroutine ImDrawList_PathRect(self, a, b, r, flags) bind(C, name='ImDrawList_PathRect')
   !< ImDrawList::PathRect.
   import :: c_float, c_int, c_ptr, im_vec2
   implicit none
   type(c_ptr),    value :: self  !< List.
   type(im_vec2),  value :: a, b  !< Corners.
   real(c_float),  value :: r     !< Rounding.
   integer(c_int), value :: flags !< Flags.
   endsubroutine ImDrawList_PathRect

   subroutine ImDrawList_ChannelsSplit(self, n) bind(C, name='ImDrawList_ChannelsSplit')
   !< ImDrawList::ChannelsSplit.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self !< List.
   integer(c_int), value :: n    !< Channels.
   endsubroutine ImDrawList_ChannelsSplit

   subroutine ImDrawList_ChannelsMerge(self) bind(C, name='ImDrawList_ChannelsMerge')
   !< ImDrawList::ChannelsMerge.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: self !< List.
   endsubroutine ImDrawList_ChannelsMerge

   subroutine ImDrawList_ChannelsSetCurrent(self, n) bind(C, name='ImDrawList_ChannelsSetCurrent')
   !< ImDrawList::ChannelsSetCurrent.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self !< List.
   integer(c_int), value :: n    !< Channel.
   endsubroutine ImDrawList_ChannelsSetCurrent
endinterface

real(c_float),  parameter :: D(3) = [1.0_c_float, 2.0_c_float, 1.5_c_float] !< Pixel densities.
real(c_float),  parameter :: T(7) = [0.003_c_float, 0.4_c_float, 1.0_c_float, 1.5_c_float, 2.0_c_float, &
                                     3.25_c_float, 8.0_c_float] !< Thicknesses.
integer(c_int), parameter :: SP(6) = [0_c_int, ImDrawFlags_StrokeInside, ImDrawFlags_StrokeCenter,           &
                                      ImDrawFlags_StrokeCenterBiased, ImDrawFlags_StrokeOutside,             &
                                      ImDrawFlags_StrokeLegacy] !< Stroke positions.
integer(c_int32_t), parameter :: COL1 = int(z'FF3C64DC', c_int32_t) !< An opaque colour (ABGR).
integer(c_int32_t), parameter :: COL2 = int(z'80E0A020', c_int32_t) !< A translucent one.
integer(c_int32_t), parameter :: COL0 = int(z'00FFFFFF', c_int32_t) !< A transparent one (nothing drawn).

type(c_ptr)                          :: imdl = c_null_ptr  !< Dear ImGui's list.
type(c_ptr)                          :: imref = c_null_ptr !< Dear ImGui's list the cases draw into.
type(ui_draw_list), target, save     :: bls(1)             !< B's list.
type(ui_draw_shared), save           :: sh                 !< B's shared state.
type(im_texture_ref), save           :: atlas              !< The font atlas's texture.
integer(c_int)                       :: fs(5) = 0_c_int    !< Flag sets.
type(im_vec2), target, save          :: pts(64)            !< Points for Dear ImGui.
real(c_float), save                  :: px(64), py(64)     !< ... for B.
integer(int32)                       :: ncase = 0_int32    !< Cases compared.
integer(int32)                       :: nfail = 0_int32    !< Cases that differ.
integer(int32)                       :: nshared_fail = 0_int32 !< Shared tables that differ.
integer(int64)                       :: nvtx_total = 0_int64 !< Vertices compared.
integer(int64)                       :: nidx_total = 0_int64 !< Indices compared.
integer(int64)                       :: ncmd_total = 0_int64 !< Commands compared.
character(len=160)                   :: label = ''         !< The current case.
type(render_frame), save             :: fi, fb             !< Dear ImGui's frame, B's.
type(cpu_renderer), save             :: cpu                !< The CPU renderer.
logical                              :: picture_wanted = .false. !< The hook compares this frame.
logical                              :: picture_checked = .false. !< ... it did.
logical                              :: picture_ok = .false.     !< ... the pictures and draw data are equal.
integer(int32)                       :: ncallback_frame = 0_int32 !< ... the callback commands of its draw data.
integer(c_long_long), save           :: user_tex = 0_c_long_long !< A user texture (4 x 3, nearest), headless mode's.

contains
   subroutine setup()
   !< The lists and B's shared state from Dear ImGui's (in a frame); the shared tables B computes compared.
   type(im_shared),    pointer :: s          !< Dear ImGui's shared data.
   type(im_list_head), pointer :: fg         !< The foreground list.
   real(c_float),      pointer :: lines(:,:) !< Its lines' textures.
   real(c_float),      pointer :: corners(:,:) !< Its corners'.
   integer(int32)              :: i          !< Counter.

   call c_f_pointer(igGetDrawListSharedData(), s)
   call c_f_pointer(igGetForegroundDrawList_ViewportPtr(igGetMainViewport()), fg)
   atlas%TexData = fg%hdr_tex_data
   atlas%TexID = fg%hdr_tex_id
   call ui_shared_init(sh, s%circle_max_error, s%curve_max_error)
   sh%uv_white = s%uv_white
   call c_f_pointer(s%uv_lines, lines, [4, UI_TEX_LINES])
   sh%uv_lines = lines
   sh%n_lines = UI_TEX_LINES
   call c_f_pointer(s%uv_corners, corners, [4, UI_TEX_CORNERS])
   sh%uv_corners = corners
   sh%initial_flags = s%initial_flags
   sh%clip_fullscreen = s%clip_fullscreen
   do i = 1_int32, 48_int32
      if (transfer(sh%arc_fast(1, i - 1), 0_int32) /= transfer(s%arc_fast(1, i), 0_int32) .or. &
          transfer(sh%arc_fast(2, i - 1), 0_int32) /= transfer(s%arc_fast(2, i), 0_int32)) then
         nshared_fail = nshared_fail + 1_int32
         write(output_unit, '(A,I0,4(1X,ES16.9))') 'ArcFastVtx differs at ', i - 1, sh%arc_fast(:, i - 1), s%arc_fast(:, i)
      endif
   enddo
   do i = 1_int32, 64_int32
      if (sh%circle_counts(i - 1) /= iand(int(s%circle_counts(i), int32), 255_int32)) then
         nshared_fail = nshared_fail + 1_int32
         write(output_unit, '(A,I0,2(1X,I0))') 'CircleSegmentCounts differs at ', i - 1, sh%circle_counts(i - 1), &
                                                iand(int(s%circle_counts(i), int32), 255_int32)
      endif
   enddo
   if (transfer(sh%arc_fast_cutoff, 0_int32) /= transfer(s%arc_fast_cutoff, 0_int32)) then
      nshared_fail = nshared_fail + 1_int32
      write(output_unit, '(A,2(1X,ES16.9))') 'ArcFastRadiusCutoff differs', sh%arc_fast_cutoff, s%arc_fast_cutoff
   endif
   if (iand(sh%initial_flags, ImDrawFlags_UseVtxOffset) == 0_c_int) then
      nshared_fail = nshared_fail + 1_int32
      write(output_unit, '(A)') 'InitialDrawFlags lacks ImDrawFlags_UseVtxOffset (RendererHasVtxOffset expected)'
   endif
   fs(1) = sh%initial_flags
   fs(2) = iand(sh%initial_flags, not(ior(ImDrawFlags_AAFill, ior(ImDrawFlags_AALines, ImDrawFlags_AALineEnds))))
   fs(3) = ior(sh%initial_flags, ImDrawFlags_AALineEnds)
   fs(4) = ior(sh%initial_flags, ImDrawFlags_StrokeLegacy)
   fs(5) = iand(sh%initial_flags, not(ImDrawFlags_UseTexForRoundCorners))
   imdl = ImDrawList_ImDrawList(igGetDrawListSharedData())
   imref = imdl
   endsubroutine setup

   subroutine teardown()
   !< Dear ImGui's standalone list destroyed (before the context).
   call ImDrawList_destroy(imdl)
   imdl = c_null_ptr
   endsubroutine teardown

   pure function v2(x, y) result(v)
   !< An `ImVec2`.
   real(c_float), intent(in) :: x, y !< Components.
   type(im_vec2)             :: v    !< Vector.

   v%x = x
   v%y = y
   endfunction v2

   ! the cases

   subroutine begin(density, flags, what)
   !< Both lists reset as a viewport's foreground list, their flags set; the case named.
   real(c_float),    intent(in) :: density !< Pixel density.
   integer(c_int),   intent(in) :: flags   !< Flags.
   character(len=*), intent(in) :: what    !< Case.
   type(im_list_head), pointer  :: hd      !< Dear ImGui's list.

   call ImDrawList__ResetForNewFrame(imref)
   call ImDrawList__SetPixelDensity(imref, density)
   call ImDrawList_PushTexture(imref, atlas)
   call ImDrawList_PushClipRect(imref, v2(0.0_c_float, 0.0_c_float), v2(real(W, c_float), real(H, c_float)), &
                                logical(.false., c_bool))
   call c_f_pointer(imref, hd)
   hd%flags = flags
   call ui_dl_reset(bls(1), sh)
   call ui_dl_set_pixel_density(bls(1), density)
   call ui_dl_push_texture(bls(1), atlas%TexData, atlas%TexID)
   call ui_dl_push_clip_rect(bls(1), 0.0_c_float, 0.0_c_float, real(W, c_float), real(H, c_float), .false.)
   call ui_dl_set_flags(bls(1), flags)
   write(label, '(A,A,F4.2,A,Z8)') trim(what), ' d=', density, ' f=', flags
   endsubroutine begin

   subroutine param(text)
   !< The case's parameters appended to its label.
   character(len=*), intent(in) :: text !< Parameters.

   label = trim(label)//' '//text
   endsubroutine param

   subroutine finish()
   !< The two lists compared (`ncase`, `nfail` counted; the first failures printed).
   type(im_list_head), pointer :: hd         !< Dear ImGui's list.
   type(im_cmd),       pointer :: c(:)       !< Its commands.
   integer(c_int16_t), pointer :: ix(:)      !< Its indices.
   type(draw_vert),    pointer :: vx(:)      !< Its vertices.
   integer(int32)              :: k, nc, nv, ni, bad_cmd, bad_idx, bad_vtx !< Counters, first differences.
   real(c_float)               :: dmax       !< Largest difference.
   logical                     :: ok         !< Equal.

   ncase = ncase + 1_int32
   call c_f_pointer(imref, hd)
   nc = int(hd%cmd%size, int32)
   nv = int(hd%vtx%size, int32)
   ni = int(hd%idx%size, int32)
   nvtx_total = nvtx_total + int(nv, int64)
   nidx_total = nidx_total + int(ni, int64)
   ncmd_total = ncmd_total + int(nc, int64)
   bad_cmd = 0_int32
   bad_idx = 0_int32
   bad_vtx = 0_int32
   dmax = 0.0_c_float
   associate(l => bls(1), cb => bls(1)%ch(1)%cmd)
      ok = nc == cb%n .and. nv == l%dl%nvtx .and. ni == l%dl%nidx .and. l%nch == 1_int32 .and. &
           int(hd%vtx_current, int32) == ui_dl_vtx_current(l)
      if (ok .and. nc > 0_int32) then
         call c_f_pointer(hd%cmd%data, c, [nc])
         do k = 1_int32, nc
            if (any(transfer(c(k)%clip, [0_int32]) /= transfer(cb%clip(:, k), [0_int32])) .or. &
                c(k)%tex_id /= cb%tex_id(k) .or. c(k)%vtx_offset /= cb%vtx_offset(k) .or. &
                c(k)%idx_offset /= cb%idx_offset(k) .or. c(k)%elem_count /= cb%count(k) .or. &
                callback_kind(c(k)%callback) /= cb%callback(k) .or. &
                (c_associated(c(k)%tex_data) .neqv. c_associated(cb%tex_data(k)))) then
               bad_cmd = k
               exit
            endif
            if (c_associated(c(k)%tex_data)) then
               if (.not. c_associated(c(k)%tex_data, cb%tex_data(k))) then
                  bad_cmd = k
                  exit
               endif
            endif
         enddo
      endif
      if (ok .and. ni > 0_int32) then
         call c_f_pointer(hd%idx%data, ix, [ni])
         do k = 1_int32, ni
            if (iand(int(ix(k), int32), 65535_int32) /= int(l%dl%idx(k), int32)) then
               bad_idx = k
               exit
            endif
         enddo
      endif
      if (ok .and. nv > 0_int32) then
         call c_f_pointer(hd%vtx%data, vx, [nv])
         do k = 1_int32, nv
            dmax = max(dmax, abs(vx(k)%x - l%dl%vtx(k)%x), abs(vx(k)%y - l%dl%vtx(k)%y), &
                       abs(vx(k)%u - l%dl%vtx(k)%u), abs(vx(k)%v - l%dl%vtx(k)%v))
            if (bad_vtx == 0_int32) then
               if (transfer(vx(k)%x, 0_int32) /= transfer(l%dl%vtx(k)%x, 0_int32) .or. &
                   transfer(vx(k)%y, 0_int32) /= transfer(l%dl%vtx(k)%y, 0_int32) .or. &
                   transfer(vx(k)%u, 0_int32) /= transfer(l%dl%vtx(k)%u, 0_int32) .or. &
                   transfer(vx(k)%v, 0_int32) /= transfer(l%dl%vtx(k)%v, 0_int32) .or. &
                   vx(k)%col /= l%dl%vtx(k)%col) bad_vtx = k
            endif
         enddo
      endif
      ok = ok .and. bad_cmd == 0_int32 .and. bad_idx == 0_int32 .and. bad_vtx == 0_int32
      if (ok) return
      nfail = nfail + 1_int32
      if (nfail > NPRINT) return
      write(output_unit, '(A)') 'DIFFER: '//trim(label)
      write(output_unit, '(A,5(1X,I0),A,5(1X,I0))') '  cmds vtx idx vtxcur nch, ImGui:', nc, nv, ni, &
         int(hd%vtx_current, int32), 1, ' B:', cb%n, l%dl%nvtx, l%dl%nidx, ui_dl_vtx_current(l), l%nch
      if (bad_cmd > 0_int32) then
         write(output_unit, '(A,I0,A,4(1X,I0),4(1X,ES12.5),A,4(1X,I0),4(1X,ES12.5))') '  command ', bad_cmd, &
            ' ImGui:', c(bad_cmd)%vtx_offset, c(bad_cmd)%idx_offset, c(bad_cmd)%elem_count, &
            callback_kind(c(bad_cmd)%callback), c(bad_cmd)%clip, ' B:', cb%vtx_offset(bad_cmd), &
            cb%idx_offset(bad_cmd), cb%count(bad_cmd), cb%callback(bad_cmd), cb%clip(:, bad_cmd)
      endif
      if (bad_idx > 0_int32) write(output_unit, '(A,I0,A,I0,A,I0)') '  index ', bad_idx, ' ImGui ', &
         iand(int(ix(bad_idx), int32), 65535_int32), ' B ', l%dl%idx(bad_idx)
      if (bad_vtx > 0_int32) then
         write(output_unit, '(A,I0,A,4(1X,ES16.9),1X,Z8)') '  vertex ', bad_vtx, ' ImGui', vx(bad_vtx)%x, vx(bad_vtx)%y, &
            vx(bad_vtx)%u, vx(bad_vtx)%v, vx(bad_vtx)%col
         write(output_unit, '(A,I0,A,4(1X,ES16.9),1X,Z8)') '  vertex ', bad_vtx, ' B    ', l%dl%vtx(bad_vtx)%x, &
            l%dl%vtx(bad_vtx)%y, l%dl%vtx(bad_vtx)%u, l%dl%vtx(bad_vtx)%v, l%dl%vtx(bad_vtx)%col
         write(output_unit, '(A,ES12.5)') '  largest position/uv difference ', dmax
      endif
   endassociate
   endsubroutine finish

   subroutine set_points(n, x, y)
   !< The points of a polyline or polygon, for both lists.
   integer(int32), intent(in) :: n          !< Points.
   real(c_float),  intent(in) :: x(n), y(n) !< Coordinates.
   integer(int32)             :: i          !< Point.

   do i = 1_int32, n
      px(i) = x(i)
      py(i) = y(i)
      pts(i) = v2(x(i), y(i))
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
                     call ImDrawList_AddLine(imref, v2(LX(1, ip), LX(2, ip)), v2(LX(3, ip), LX(4, ip)), col, T(it), lf(ik))
                     call ui_dl_add_line(bls(1), LX(1, ip), LX(2, ip), LX(3, ip), LX(4, ip), col, T(it), lf(ik))
                     call finish()
                     call begin(D(id), fs(ifs), 'AddLineH/V')
                     call param(s)
                     call ImDrawList_AddLineH(imref, LX(1, ip), LX(3, ip), LX(2, ip), col, T(it), lf(ik))
                     call ImDrawList_AddLineV(imref, LX(2, ip), LX(1, ip), LX(4, ip) + 3.0_c_float, col, T(it), lf(ik))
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
   call ImDrawList_AddLine(imref, v2(1.0_c_float, 1.0_c_float), v2(9.0_c_float, 9.0_c_float), COL0, 1.0_c_float, 0_c_int)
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
                     call ImDrawList_AddPolyline(imref, c_loc(pts), int(n, c_int), col, T(it), fl)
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
                  call ImDrawList_AddConvexPolyFilled(imref, c_loc(pts), int(n, c_int), col, fl)
                  call ui_dl_add_convex_poly_filled(bls(1), px(1:n), py(1:n), col, fl)
                  call finish()
               enddo
               call begin(D(id), fs(ifs), 'AddConcavePolyFilled')
               write(s, '(A,I0,A,I0)') 'set', k, ' col', ic
               call param(s)
               call ImDrawList_AddConcavePolyFilled(imref, c_loc(pts), int(n, c_int), col)
               call ui_dl_add_concave_poly_filled(bls(1), px(1:n), py(1:n), col)
               call finish()
            enddo
         enddo
         ! a collinear polygon (the ear clipping's degenerate case)
         call begin(D(id), fs(ifs), 'AddConcavePolyFilled collinear')
         n = 4
         call set_points(n, [10.0_c_float, 20.0_c_float, 30.0_c_float, 40.0_c_float], &
                            [10.0_c_float, 20.0_c_float, 30.0_c_float, 40.0_c_float])
         call ImDrawList_AddConcavePolyFilled(imref, c_loc(pts), int(n, c_int), COL1)
         call ui_dl_add_concave_poly_filled(bls(1), px(1:n), py(1:n), COL1)
         call finish()
         call begin(D(id), fs(ifs), 'AddTriangleFilled/AddQuadFilled/MultiColor')
         call ImDrawList_AddTriangleFilled(imref, v2(10.0_c_float, 10.0_c_float), v2(50.5_c_float, 12.0_c_float), &
                                           v2(20.0_c_float, 44.25_c_float), COL1)
         call ImDrawList_AddQuadFilled(imref, v2(60.0_c_float, 10.0_c_float), v2(90.0_c_float, 10.0_c_float), &
                                       v2(95.5_c_float, 40.0_c_float), v2(58.0_c_float, 42.0_c_float), COL2)
         call ImDrawList_AddRectFilledMultiColor(imref, v2(5.0_c_float, 50.0_c_float), v2(70.5_c_float, 90.0_c_float), &
                                                 COL1, COL2, COL0, COL1)
         call ImDrawList_AddRectFilledMultiColor(imref, v2(5.0_c_float, 50.0_c_float), v2(70.5_c_float, 90.0_c_float), &
                                                 COL0, COL0, COL0, COL0)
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
                  call ImDrawList_AddRectFilled(imref, v2(x0, y0), v2(x1, y1), COL1, R(ir), cr(icr))
                  call ui_dl_add_rect_filled(bls(1), x0, y0, x1, y1, COL1, R(ir), cr(icr))
                  call ImDrawList_AddRectFilled(imref, v2(x0, y0), v2(x1, y1), COL2, R(ir), cr(icr))
                  call ui_dl_add_rect_filled(bls(1), x0, y0, x1, y1, COL2, R(ir), cr(icr))
                  call finish()
                  do it = 1, 6
                     do isp = 1, 6
                        fl = ior(cr(icr), SP(isp))
                        call begin(D(id), fs(ifs), 'AddRect')
                        write(s, '(A,I0,A,F7.3,A,F6.3,A,Z8)') 'rect', ig, ' r', R(ir), ' t', TR(it), ' fl', fl
                        call param(s)
                        call ImDrawList_AddRect(imref, v2(x0, y0), v2(x1, y1), COL1, R(ir), TR(it), fl)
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
               call ImDrawList_AddCircleFilled(imref, v2(cx, cy), RAD(ir), COL1, int(SEG(is), c_int))
               call ui_dl_add_circle_filled(bls(1), cx, cy, RAD(ir), COL1, SEG(is))
               call finish()
               do it = 1, 7
                  do isp = 1, 6
                     call begin(D(id), fs(ifs), 'AddCircle')
                     write(s, '(A,F7.2,A,I0,A,F6.3,A,Z8)') 'r', RAD(ir), ' seg', SEG(is), ' t', T(it), ' fl', SP(isp)
                     call param(s)
                     call ImDrawList_AddCircle(imref, v2(cx, cy), RAD(ir), COL2, int(SEG(is), c_int), T(it), SP(isp))
                     call ui_dl_add_circle(bls(1), cx, cy, RAD(ir), COL2, SEG(is), T(it), SP(isp))
                     call finish()
                  enddo
               enddo
            enddo
            do k = 1, 5
               call begin(D(id), fs(ifs), 'AddNgonFilled')
               write(s, '(A,F7.2,A,I0)') 'r', RAD(ir), ' n', NG(k)
               call param(s)
               call ImDrawList_AddNgonFilled(imref, v2(cx, cy), RAD(ir), COL1, int(NG(k), c_int))
               call ui_dl_add_ngon_filled(bls(1), cx, cy, RAD(ir), COL1, NG(k))
               call finish()
               do it = 1, 7
                  do isp = 1, 6
                     call begin(D(id), fs(ifs), 'AddNgon')
                     write(s, '(A,F7.2,A,I0,A,F6.3,A,Z8)') 'r', RAD(ir), ' n', NG(k), ' t', T(it), ' fl', SP(isp)
                     call param(s)
                     call ImDrawList_AddNgon(imref, v2(cx, cy), RAD(ir), COL1, int(NG(k), c_int), T(it), SP(isp))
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
                  call ImDrawList_AddEllipseFilled(imref, v2(cx, cy), v2(ER(1, ie), ER(2, ie)), COL2, ROT(k), &
                                                   int(SEG(is), c_int))
                  call ui_dl_add_ellipse_filled(bls(1), cx, cy, ER(1, ie), ER(2, ie), COL2, ROT(k), SEG(is))
                  call finish()
                  do it = 1, 7
                     do isp = 1, 6
                        call begin(D(id), fs(ifs), 'AddEllipse')
                        write(s, '(A,I0,A,F4.1,A,I0,A,F6.3,A,Z8)') 'e', ie, ' rot', ROT(k), ' seg', SEG(is), ' t', T(it), &
                                                                   ' fl', SP(isp)
                        call param(s)
                        call ImDrawList_AddEllipse(imref, v2(cx, cy), v2(ER(1, ie), ER(2, ie)), COL1, ROT(k), &
                                                   int(SEG(is), c_int), T(it), SP(isp))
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
               call ImDrawList_AddTriangle(imref, v2(10.0_c_float, 10.0_c_float), v2(80.5_c_float, 14.0_c_float), &
                                           v2(30.0_c_float, 70.25_c_float), COL1, T(it), SP(isp))
               call ImDrawList_AddQuad(imref, v2(100.0_c_float, 10.0_c_float), v2(180.0_c_float, 10.0_c_float), &
                                       v2(185.5_c_float, 60.0_c_float), v2(95.0_c_float, 62.0_c_float), COL2, T(it), SP(isp))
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
                     call ImDrawList_AddBezierCubic(imref, v2(10.0_c_float, 100.0_c_float), v2(60.5_c_float, 20.0_c_float), &
                                                    v2(120.0_c_float, 190.25_c_float), v2(200.0_c_float, 110.0_c_float), &
                                                    COL1, T(it), int(SEG(is), c_int), fl)
                     call ImDrawList_AddBezierQuadratic(imref, v2(10.0_c_float, 200.0_c_float), &
                                                        v2(150.5_c_float, 120.0_c_float), &
                                                        v2(220.0_c_float, 260.75_c_float), COL2, T(it), int(SEG(is), c_int), fl)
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
                     call ImDrawList_PathLineTo(imref, v2(240.0_c_float, 180.0_c_float))
                     call ImDrawList_PathArcTo(imref, v2(240.5_c_float, 180.25_c_float), RAD(ir), AA(1, ia), AA(2, ia), &
                                               int(5 * (is - 1), c_int))
                     call ui_dl_path_line_to(bls(1), 240.0_c_float, 180.0_c_float)
                     call ui_dl_path_arc_to(bls(1), 240.5_c_float, 180.25_c_float, RAD(ir), AA(1, ia), AA(2, ia), &
                                            5_int32 * (is - 1_int32))
                     if (k == 1) then
                        call ImDrawList_PathStroke(imref, COL1, 1.5_c_float, 0_c_int)
                        call ui_dl_path_stroke(bls(1), COL1, 1.5_c_float, 0_c_int)
                     else
                        call ImDrawList_PathFillConvex(imref, COL2, 0_c_int)
                        call ui_dl_path_fill_convex(bls(1), COL2, 0_c_int)
                     endif
                     call finish()
                  enddo
               enddo
               call begin(D(id), fs(ifs), 'PathArcToFast')
               write(s, '(A,F7.2,A,2(1X,I0))') 'r', RAD(ir), ' a12', A12(:, ia)
               call param(s)
               call ImDrawList_PathArcToFast(imref, v2(200.0_c_float, 150.0_c_float), RAD(ir), int(A12(1, ia), c_int), &
                                             int(A12(2, ia), c_int))
               call ImDrawList_PathStroke(imref, COL1, 2.0_c_float, ImDrawFlags_Closed)
               call ui_dl_path_arc_to_fast(bls(1), 200.0_c_float, 150.0_c_float, RAD(ir), A12(1, ia), A12(2, ia))
               call ui_dl_path_stroke(bls(1), COL1, 2.0_c_float, ImDrawFlags_Closed)
               call finish()
               call begin(D(id), fs(ifs), 'PathEllipticalArcTo')
               write(s, '(A,F7.2,A,2F8.3)') 'r', RAD(ir), ' a', AA(:, ia)
               call param(s)
               call ImDrawList_PathEllipticalArcTo(imref, v2(200.0_c_float, 150.0_c_float), &
                                                   v2(RAD(ir), 0.5_c_float * RAD(ir)), 0.3_c_float, AA(1, ia), &
                                                   AA(2, ia), 0_c_int)
               call ImDrawList_PathStroke(imref, COL2, 1.0_c_float, 0_c_int)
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
                  call ImDrawList_PathRect(imref, v2(x0, y0), v2(x1, y1), R(ir), cr)
                  call ImDrawList_PathFillConvex(imref, COL1, ImDrawFlags_JoinMiter)
                  call ImDrawList_PathRect(imref, v2(x0, y0), v2(x1, y1), R(ir), cr)
                  call ImDrawList_PathStroke(imref, COL2, 1.25_c_float, ImDrawFlags_Closed)
                  call ui_dl_path_rect(bls(1), x0, y0, x1, y1, R(ir), cr)
                  call ui_dl_path_fill_convex(bls(1), COL1, ImDrawFlags_JoinMiter)
                  call ui_dl_path_rect(bls(1), x0, y0, x1, y1, R(ir), cr)
                  call ui_dl_path_stroke(bls(1), COL2, 1.25_c_float, ImDrawFlags_Closed)
                  call finish()
               enddo
            enddo
         enddo
         call begin(D(id), fs(ifs), 'PathLineToMergeDuplicate/Bezier/FillConcave/Clear')
         call ImDrawList_PathLineToMergeDuplicate(imref, v2(10.0_c_float, 10.0_c_float))
         call ImDrawList_PathLineToMergeDuplicate(imref, v2(10.0_c_float, 10.0_c_float))
         call ImDrawList_PathLineToMergeDuplicate(imref, v2(40.5_c_float, 12.0_c_float))
         call ImDrawList_PathBezierCubicCurveTo(imref, v2(80.0_c_float, 90.0_c_float), v2(120.0_c_float, -20.0_c_float), &
                                                v2(160.0_c_float, 50.0_c_float), 0_c_int)
         call ImDrawList_PathBezierQuadraticCurveTo(imref, v2(200.0_c_float, 120.0_c_float), &
                                                    v2(100.0_c_float, 150.0_c_float), 0_c_int)
         call ImDrawList_PathStroke(imref, COL1, 2.5_c_float, ior(ImDrawFlags_Closed, ImDrawFlags_StrokeCenter))
         call ui_dl_path_line_to_merge_duplicate(bls(1), 10.0_c_float, 10.0_c_float)
         call ui_dl_path_line_to_merge_duplicate(bls(1), 10.0_c_float, 10.0_c_float)
         call ui_dl_path_line_to_merge_duplicate(bls(1), 40.5_c_float, 12.0_c_float)
         call ui_dl_path_bezier_cubic_curve_to(bls(1), 80.0_c_float, 90.0_c_float, 120.0_c_float, -20.0_c_float, &
                                               160.0_c_float, 50.0_c_float, 0_int32)
         call ui_dl_path_bezier_quadratic_curve_to(bls(1), 200.0_c_float, 120.0_c_float, 100.0_c_float, 150.0_c_float, &
                                                   0_int32)
         call ui_dl_path_stroke(bls(1), COL1, 2.5_c_float, ior(ImDrawFlags_Closed, ImDrawFlags_StrokeCenter))
         call ImDrawList_PathLineTo(imref, v2(10.0_c_float, 15.0_c_float))
         call ImDrawList_PathLineTo(imref, v2(40.0_c_float, 15.0_c_float))
         call ImDrawList_PathLineTo(imref, v2(40.0_c_float, 8.0_c_float))
         call ImDrawList_PathLineTo(imref, v2(60.0_c_float, 25.0_c_float))
         call ImDrawList_PathLineTo(imref, v2(40.0_c_float, 42.0_c_float))
         call ImDrawList_PathLineTo(imref, v2(40.0_c_float, 35.0_c_float))
         call ImDrawList_PathLineTo(imref, v2(10.0_c_float, 35.0_c_float))
         call ImDrawList_PathFillConcave(imref, COL2)
         call ImDrawList_PathLineTo(imref, v2(1.0_c_float, 1.0_c_float))
         call ImDrawList_PathClear(imref)
         call ImDrawList_PathLineTo(imref, v2(5.0_c_float, 5.0_c_float))
         call ImDrawList_PathLineTo(imref, v2(5.0_c_float, 5.0_c_float))
         call ImDrawList_PathStroke(imref, COL1, 1.0_c_float, 0_c_int)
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
   type(im_texture_ref) :: other !< Another texture.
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
            call ImDrawList_AddImage(imref, merge(atlas, other, k == 1), v2(10.0_c_float, 10.0_c_float), &
                                     v2(74.5_c_float, 58.0_c_float), v2(0.1_c_float, 0.2_c_float), &
                                     v2(0.9_c_float, 0.7_c_float), COL1)
            call ImDrawList_AddImageQuad(imref, td, ti, v2(100.0_c_float, 10.0_c_float), v2(150.0_c_float, 20.0_c_float), &
                                         v2(140.0_c_float, 80.0_c_float), v2(95.0_c_float, 60.0_c_float), &
                                         v2(0.0_c_float, 0.0_c_float), v2(1.0_c_float, 0.0_c_float), &
                                         v2(1.0_c_float, 1.0_c_float), v2(0.0_c_float, 1.0_c_float), COL2)
            call ImDrawList_AddImage(imref, merge(atlas, other, k == 1), v2(10.0_c_float, 10.0_c_float), &
                                     v2(74.5_c_float, 58.0_c_float), v2(0.0_c_float, 0.0_c_float), &
                                     v2(1.0_c_float, 1.0_c_float), COL0)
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
                  call ImDrawList_AddImageRounded(imref, td, ti, v2(20.5_c_float, 30.0_c_float), &
                                                  v2(120.0_c_float, 101.25_c_float), v2(0.25_c_float, 0.75_c_float), &
                                                  v2(0.75_c_float, 0.25_c_float), COL1, R(ir), cr)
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
         call ImDrawList_PushClipRect(imref, v2(10.0_c_float, 10.0_c_float), v2(100.0_c_float, 100.0_c_float), &
                                      logical(.false., c_bool))
         call ui_dl_push_clip_rect(bls(1), 10.0_c_float, 10.0_c_float, 100.0_c_float, 100.0_c_float, .false.)
         call draw_both(2)
         call ImDrawList_PushClipRect(imref, v2(50.0_c_float, 50.5_c_float), v2(200.0_c_float, 200.0_c_float), &
                                      logical(.true., c_bool))
         call ui_dl_push_clip_rect(bls(1), 50.0_c_float, 50.5_c_float, 200.0_c_float, 200.0_c_float, .true.)
         call draw_both(3)
         call ImDrawList_PopClipRect(imref)
         call ui_dl_pop_clip_rect(bls(1))
         call draw_both(4)
         call ImDrawList_PushClipRect(imref, v2(300.0_c_float, 300.0_c_float), v2(200.0_c_float, 200.0_c_float), &
                                      logical(.true., c_bool)) ! empty after the intersection
         call ui_dl_push_clip_rect(bls(1), 300.0_c_float, 300.0_c_float, 200.0_c_float, 200.0_c_float, .true.)
         call ImDrawList_PopClipRect(imref) ! nothing drawn: the command merged back
         call ui_dl_pop_clip_rect(bls(1))
         call draw_both(5)
         call ImDrawList_PopClipRect(imref)
         call ui_dl_pop_clip_rect(bls(1))
         call ImDrawList_PushClipRect(imref, v2(0.0_c_float, 0.0_c_float), v2(real(W, c_float), real(H, c_float)), &
                                      logical(.false., c_bool))
         call ui_dl_push_clip_rect(bls(1), 0.0_c_float, 0.0_c_float, real(W, c_float), real(H, c_float), .false.)
         call draw_both(6)
         call finish()
         call begin(D(id), fs(ifs), 'texture stack, draw flags')
         call ImDrawList_PushTexture(imref, im_texture_ref(c_null_ptr, 5_c_long_long))
         call ui_dl_push_texture(bls(1), c_null_ptr, 5_c_long_long)
         call draw_both(1)
         call ImDrawList_PushDrawFlag(imref, ImDrawFlags_AALines, logical(.false., c_bool))
         call ui_dl_push_draw_flag(bls(1), ImDrawFlags_AALines, .false.)
         call draw_both(2)
         call ImDrawList_PushDrawFlag(imref, ImDrawFlags_StrokeLegacy, logical(.true., c_bool))
         call ui_dl_push_draw_flag(bls(1), ImDrawFlags_StrokeLegacy, .true.)
         call draw_both(3)
         call ImDrawList_PopDrawFlag(imref)
         call ui_dl_pop_draw_flag(bls(1))
         call ImDrawList_PopTexture(imref)
         call ui_dl_pop_texture(bls(1))
         call draw_both(4)
         call ImDrawList_PopDrawFlag(imref)
         call ui_dl_pop_draw_flag(bls(1))
         call ImDrawList_PushTexture(imref, im_texture_ref(c_null_ptr, 6_c_long_long))
         call ui_dl_push_texture(bls(1), c_null_ptr, 6_c_long_long)
         call ImDrawList_PopTexture(imref) ! nothing drawn: merged back
         call ui_dl_pop_texture(bls(1))
         call draw_both(5)
         call finish()
         do k = 1, 3
            call begin(D(id), fs(ifs), 'channels')
            call draw_both(1)
            call ImDrawList_ChannelsSplit(imref, 4_c_int)
            call ui_dl_channels_split(bls(1), 4_int32)
            if (k == 3) then ! split and merged with nothing drawn
               call ImDrawList_ChannelsMerge(imref)
               call ui_dl_channels_merge(bls(1))
               call draw_both(2)
               call finish()
               cycle
            endif
            call set_channel(1)
            call draw_both(2)
            call set_channel(3)
            call ImDrawList_PushClipRect(imref, v2(20.0_c_float, 20.0_c_float), v2(220.0_c_float, 120.0_c_float), &
                                         logical(.true., c_bool))
            call ui_dl_push_clip_rect(bls(1), 20.0_c_float, 20.0_c_float, 220.0_c_float, 120.0_c_float, .true.)
            call draw_both(3)
            call set_channel(0)
            call draw_both(4)
            call set_channel(1)
            call draw_both(5)
            if (k == 2) then
               call ImDrawList_PopClipRect(imref)
               call ui_dl_pop_clip_rect(bls(1))
               call set_channel(2)
               call draw_both(6)
            endif
            call ImDrawList_ChannelsMerge(imref)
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

   call ImDrawList_ChannelsSetCurrent(imref, int(k, c_int))
   call ui_dl_channels_set_current(bls(1), k)
   endsubroutine set_channel

   subroutine draw_both(k)
   !< A few primitives (k selects them) on both lists.
   integer(int32), intent(in) :: k !< Selection.
   real(c_float)              :: o !< Offset.

   o = 7.0_c_float * real(k, c_float)
   call ImDrawList_AddRectFilled(imref, v2(o, o), v2(o + 40.5_c_float, o + 30.0_c_float), COL1, 4.0_c_float, 0_c_int)
   call ImDrawList_AddCircle(imref, v2(o + 60.0_c_float, o + 20.0_c_float), 12.0_c_float, COL2, 0_c_int, 1.5_c_float, &
                             0_c_int)
   call ImDrawList_AddLine(imref, v2(o, o + 50.0_c_float), v2(o + 90.0_c_float, o + 70.0_c_float), COL1, 1.0_c_float, &
                           0_c_int)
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
         call ImDrawList_PushClipRect(imref, v2(10.0_c_float, 10.0_c_float), v2(100.0_c_float, 100.0_c_float), &
                                      logical(.true., c_bool))
         call ui_dl_push_clip_rect(bls(1), 10.0_c_float, 10.0_c_float, 100.0_c_float, 100.0_c_float, .true.)
         call both_callback(1)
         call draw_both(2)
         call ImDrawList_PopClipRect(imref)
         call ui_dl_pop_clip_rect(bls(1))
         call both_callback(3)
         call ImDrawList_PushTexture(imref, im_texture_ref(c_null_ptr, 77_c_long_long))
         call ui_dl_push_texture(bls(1), c_null_ptr, 77_c_long_long)
         call both_callback(4)
         call draw_both(3)
         call ImDrawList_PopTexture(imref)
         call ui_dl_pop_texture(bls(1))
         call both_callback(1)
         call ImDrawList_PushClipRect(imref, v2(0.0_c_float, 0.0_c_float), v2(50.0_c_float, 50.0_c_float), &
                                      logical(.false., c_bool))
         call ui_dl_push_clip_rect(bls(1), 0.0_c_float, 0.0_c_float, 50.0_c_float, 50.0_c_float, .false.)
         call ImDrawList_PopClipRect(imref)
         call ui_dl_pop_clip_rect(bls(1))
         call draw_both(4)
         call finish()
         do k = 1, 4
            call begin(D(id), fs(ifs), 'AddCallback in channels')
            write(label, '(A,A,I0)') trim(label), ' layout ', k
            call draw_both(1)
            call ImDrawList_ChannelsSplit(imref, 3_c_int)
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
            call ImDrawList_ChannelsMerge(imref)
            call ui_dl_channels_merge(bls(1))
            if (k == 4) call draw_both(5)
            call finish()
         enddo
      enddo
   enddo
   endsubroutine cases_callbacks

   subroutine both_callback(k)
   !< A callback on both lists: Dear ImGui's k-th function of this module, B's k-th kind.
   integer(int32), intent(in) :: k !< 1 to 5: reset, from the texture, linear, nearest, a program's own.

   select case (k)
   case (1)
      call ImDrawList_AddCallback(imref, c_funloc(dlt_cb_reset), c_null_ptr, 0_c_size_t)
      call ui_dl_add_callback(bls(1), RENDER_RESET)
   case (2)
      call ImDrawList_AddCallback(imref, c_funloc(dlt_cb_from_texture), c_null_ptr, 0_c_size_t)
      call ui_dl_add_callback(bls(1), RENDER_SAMPLER_FROM_TEXTURE)
   case (3)
      call ImDrawList_AddCallback(imref, c_funloc(dlt_cb_linear), c_null_ptr, 0_c_size_t)
      call ui_dl_add_callback(bls(1), RENDER_SAMPLER_LINEAR)
   case (4)
      call ImDrawList_AddCallback(imref, c_funloc(dlt_cb_nearest), c_null_ptr, 0_c_size_t)
      call ui_dl_add_callback(bls(1), RENDER_SAMPLER_NEAREST)
   case default
      call ImDrawList_AddCallback(imref, c_funloc(dlt_cb_own), c_null_ptr, 0_c_size_t)
      call ui_dl_add_callback(bls(1), RENDER_CALLBACK)
   endselect
   endsubroutine both_callback

   function callback_kind(f) result(k)
   !< A Dear ImGui command's callback as B's kind (RENDER_DRAW: none; -1: unknown).
   type(c_funptr), intent(in) :: f !< `UserCallback`.
   integer(int32)             :: k !< Kind.
   integer(c_intptr_t)        :: a !< Its address.

   a = transfer(f, a)
   k = -1_int32
   if (a == 0_c_intptr_t) then
      k = RENDER_DRAW
   elseif (a == transfer(c_funloc(dlt_cb_reset), a)) then
      k = RENDER_RESET
   elseif (a == transfer(c_funloc(dlt_cb_from_texture), a)) then
      k = RENDER_SAMPLER_FROM_TEXTURE
   elseif (a == transfer(c_funloc(dlt_cb_linear), a)) then
      k = RENDER_SAMPLER_LINEAR
   elseif (a == transfer(c_funloc(dlt_cb_nearest), a)) then
      k = RENDER_SAMPLER_NEAREST
   elseif (a == transfer(c_funloc(dlt_cb_own), a)) then
      k = RENDER_CALLBACK
   endif
   endfunction callback_kind

   subroutine dlt_cb_reset(dl, cmd) bind(C)
   !< A callback standing for the platform io's `DrawCallback_ResetRenderState` (never called).
   type(c_ptr), value :: dl  !< List.
   type(c_ptr), value :: cmd !< Command.

   if (c_associated(dl, cmd)) write(output_unit, '(A)') 'dlt_cb_reset'
   endsubroutine dlt_cb_reset

   subroutine dlt_cb_from_texture(dl, cmd) bind(C)
   !< A callback standing for `DrawCallback_SetSamplerFromTex` (never called).
   type(c_ptr), value :: dl  !< List.
   type(c_ptr), value :: cmd !< Command.

   if (c_associated(dl, cmd)) write(output_unit, '(A)') 'dlt_cb_from_texture'
   endsubroutine dlt_cb_from_texture

   subroutine dlt_cb_linear(dl, cmd) bind(C)
   !< A callback standing for `DrawCallback_SetSamplerLinear` (never called).
   type(c_ptr), value :: dl  !< List.
   type(c_ptr), value :: cmd !< Command.

   if (c_associated(dl, cmd)) write(output_unit, '(A)') 'dlt_cb_linear'
   endsubroutine dlt_cb_linear

   subroutine dlt_cb_nearest(dl, cmd) bind(C)
   !< A callback standing for `DrawCallback_SetSamplerNearest` (never called).
   type(c_ptr), value :: dl  !< List.
   type(c_ptr), value :: cmd !< Command.

   if (c_associated(dl, cmd)) write(output_unit, '(A)') 'dlt_cb_nearest'
   endsubroutine dlt_cb_nearest

   subroutine dlt_cb_own(dl, cmd) bind(C)
   !< A program's own callback (never called).
   type(c_ptr), value :: dl  !< List.
   type(c_ptr), value :: cmd !< Command.

   if (c_associated(dl, cmd)) write(output_unit, '(A)') 'dlt_cb_own'
   endsubroutine dlt_cb_own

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
            call ImDrawList_ChannelsSplit(imref, 2_c_int)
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
                  call ImDrawList_AddCircleFilled(imref, v2(x, y), 30.0_c_float, COL1, 64_c_int)
                  call ui_dl_add_circle_filled(bls(1), x, y, 30.0_c_float, COL1, 64_int32)
                  if (mod(i, 7) == 0) then
                     call ImDrawList_AddRect(imref, v2(x, y), v2(x + 20.0_c_float, y + 9.0_c_float), COL2, 3.0_c_float, &
                                             1.0_c_float, 0_c_int)
                     call ui_dl_add_rect(bls(1), x, y, x + 20.0_c_float, y + 9.0_c_float, COL2, 3.0_c_float, 1.0_c_float, &
                                         0_c_int)
                  endif
               case (3, 5)
                  call polyline_set(6, n)
                  call ImDrawList_AddPolyline(imref, c_loc(pts), int(n, c_int), COL1, 1.0_c_float + real(mod(i, 3), c_float), &
                                              int(mod(i + j, 2), c_int) * ImDrawFlags_Closed)
                  call ui_dl_add_polyline(bls(1), px(1:n), py(1:n), COL1, 1.0_c_float + real(mod(i, 3), c_float), &
                                          int(mod(i + j, 2), c_int) * ImDrawFlags_Closed)
                  call ImDrawList_AddRect(imref, v2(real(i, c_float), real(j, c_float)), &
                                          v2(real(i + 30, c_float), real(j + 20, c_float)), COL2, 4.0_c_float, 1.0_c_float, &
                                          0_c_int)
                  call ui_dl_add_rect(bls(1), real(i, c_float), real(j, c_float), real(i + 30, c_float), &
                                      real(j + 20, c_float), COL2, 4.0_c_float, 1.0_c_float, 0_c_int)
               case default
                  call polyline_set(7, n)
                  call ImDrawList_AddConcavePolyFilled(imref, c_loc(pts), int(n, c_int), COL1)
                  call ui_dl_add_concave_poly_filled(bls(1), px(1:n), py(1:n), COL1)
                  call ImDrawList_AddRect(imref, v2(x, y), v2(x + 30.0_c_float, y + 20.0_c_float), COL2, 1.5_c_float, &
                                          2.0_c_float, ImDrawFlags_StrokeCenter)
                  call ui_dl_add_rect(bls(1), x, y, x + 30.0_c_float, y + 20.0_c_float, COL2, 1.5_c_float, 2.0_c_float, &
                                      ImDrawFlags_StrokeCenter)
               endselect
            enddo
         enddo
         if (k == 2 .or. k == 5) then
            call ImDrawList_ChannelsMerge(imref)
            call ui_dl_channels_merge(bls(1))
         endif
         call finish()
      enddo
   enddo
   endsubroutine cases_big

   ! the composed frame

   subroutine compose()
   !< One frame's drawing, the same on Dear ImGui's foreground list (its draw data) and on B's list (B's draw data).
   integer(int32) :: n, i !< Points, counter.

   imref = igGetForegroundDrawList_ViewportPtr(igGetMainViewport())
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
      call ImDrawList_AddCircle(imref, v2(40.0_c_float * real(i, c_float), 100.0_c_float), 4.0_c_float * real(i, c_float), &
                                COL1, 0_c_int, 0.5_c_float * real(i, c_float), 0_c_int)
      call ui_dl_add_circle(bls(1), 40.0_c_float * real(i, c_float), 100.0_c_float, 4.0_c_float * real(i, c_float), COL1, &
                            0_int32, 0.5_c_float * real(i, c_float), 0_c_int)
      call ImDrawList_AddCircleFilled(imref, v2(40.0_c_float * real(i, c_float) + 240.0_c_float, 100.0_c_float), &
                                      3.0_c_float * real(i, c_float), COL2, 0_c_int)
      call ui_dl_add_circle_filled(bls(1), 40.0_c_float * real(i, c_float) + 240.0_c_float, 100.0_c_float, &
                                   3.0_c_float * real(i, c_float), COL2, 0_int32)
   enddo
   call polyline_set(6, n)
   do i = 1, n
      py(i) = py(i) + 100.0_c_float
      pts(i)%y = py(i)
   enddo
   call ImDrawList_AddPolyline(imref, c_loc(pts), int(n, c_int), COL1, 2.5_c_float, 0_c_int)
   call ui_dl_add_polyline(bls(1), px(1:n), py(1:n), COL1, 2.5_c_float, 0_c_int)
   call ImDrawList_AddBezierCubic(imref, v2(170.0_c_float, 140.0_c_float), v2(220.0_c_float, 220.0_c_float), &
                                  v2(300.0_c_float, 120.0_c_float), v2(350.0_c_float, 200.0_c_float), COL2, 4.0_c_float, &
                                  0_c_int, 0_c_int)
   call ui_dl_add_bezier_cubic(bls(1), 170.0_c_float, 140.0_c_float, 220.0_c_float, 220.0_c_float, 300.0_c_float, &
                               120.0_c_float, 350.0_c_float, 200.0_c_float, COL2, 4.0_c_float, 0_int32, 0_c_int)
   call ImDrawList_AddEllipseFilled(imref, v2(410.0_c_float, 170.0_c_float), v2(50.0_c_float, 25.0_c_float), COL1, &
                                    0.4_c_float, 0_c_int)
   call ui_dl_add_ellipse_filled(bls(1), 410.0_c_float, 170.0_c_float, 50.0_c_float, 25.0_c_float, COL1, 0.4_c_float, &
                                 0_int32)
   call ImDrawList_AddNgon(imref, v2(60.0_c_float, 290.0_c_float), 40.0_c_float, COL2, 6_c_int, 3.0_c_float, 0_c_int)
   call ui_dl_add_ngon(bls(1), 60.0_c_float, 290.0_c_float, 40.0_c_float, COL2, 6_int32, 3.0_c_float, 0_c_int)
   call ImDrawList_ChannelsSplit(imref, 2_c_int)
   call ui_dl_channels_split(bls(1), 2_int32)
   call set_channel(1)
   call ImDrawList_PushClipRect(imref, v2(120.0_c_float, 240.0_c_float), v2(300.0_c_float, 340.0_c_float), &
                                logical(.true., c_bool))
   call ui_dl_push_clip_rect(bls(1), 120.0_c_float, 240.0_c_float, 300.0_c_float, 340.0_c_float, .true.)
   call both_rect_filled(100.0_c_float, 230.0_c_float, 330.0_c_float, 350.0_c_float, COL2, 0.0_c_float, 0_c_int)
   call ImDrawList_PopClipRect(imref)
   call ui_dl_pop_clip_rect(bls(1))
   call set_channel(0)
   call ImDrawList_AddTriangleFilled(imref, v2(140.0_c_float, 330.0_c_float), v2(200.0_c_float, 250.0_c_float), &
                                     v2(260.0_c_float, 330.0_c_float), COL1)
   call ui_dl_add_triangle_filled(bls(1), 140.0_c_float, 330.0_c_float, 200.0_c_float, 250.0_c_float, 260.0_c_float, &
                                  330.0_c_float, COL1)
   call ImDrawList_ChannelsMerge(imref)
   call ui_dl_channels_merge(bls(1))
   call polyline_set(6, n)
   do i = 1, n
      px(i) = px(i) + 300.0_c_float
      py(i) = py(i) + 240.0_c_float
      pts(i) = v2(px(i), py(i))
   enddo
   call ImDrawList_AddConcavePolyFilled(imref, c_loc(pts), int(n, c_int), COL1)
   call ui_dl_add_concave_poly_filled(bls(1), px(1:n), py(1:n), COL1)
   call ImDrawList_AddImageRounded(imref, atlas%TexData, atlas%TexID, v2(320.0_c_float, 220.0_c_float), &
                                   v2(470.0_c_float, 260.0_c_float), v2(0.0_c_float, 0.0_c_float), &
                                   v2(1.0_c_float, 1.0_c_float), int(z'FFFFFFFF', c_int), 10.0_c_float, 0_c_int)
   call ui_dl_add_image_rounded(bls(1), atlas%TexData, atlas%TexID, 320.0_c_float, 220.0_c_float, 470.0_c_float, &
                                260.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float, 1.0_c_float, int(z'FFFFFFFF', c_int32_t), &
                                10.0_c_float, 0_c_int)
   call user_texture()
   call figure_ImDrawList_sampler(imref, 1_c_int) ! the platform io's (headless mode registers them)
   call ui_dl_add_callback(bls(1), RENDER_SAMPLER_FROM_TEXTURE)
   call ImDrawList_AddImage(imref, im_texture_ref(c_null_ptr, user_tex), v2(10.0_c_float, 300.0_c_float), &
                            v2(90.0_c_float, 360.0_c_float), v2(0.0_c_float, 0.0_c_float), &
                            v2(1.0_c_float, 1.0_c_float), int(z'FFFFFFFF', c_int))
   call ui_dl_add_image(bls(1), c_null_ptr, user_tex, 10.0_c_float, 300.0_c_float, 90.0_c_float, 360.0_c_float, &
                        0.0_c_float, 0.0_c_float, 1.0_c_float, 1.0_c_float, int(z'FFFFFFFF', c_int32_t))
   call figure_ImDrawList_sampler(imref, 0_c_int)
   call ui_dl_add_callback(bls(1), RENDER_RESET)
   call ui_draw_data(fb, bls, 1_int32, [0.0_c_float, 0.0_c_float], [real(W, c_float), real(H, c_float)], &
                     [1.0_c_float, 1.0_c_float])
   picture_wanted = .true.
   endsubroutine compose

   subroutine user_texture()
   !< A 4 x 3 user texture of nearest filtering (headless mode's copy, which figure_render_cpu reads), drawn scaled up
   !< between the samplers' callbacks: its texels sharp only when the renderer follows them.
   integer(int8), target :: rgba(4 * 4 * 3) !< Pixels.
   integer(int32)        :: k, s            !< Texel, status.

   do k = 0_int32, 11_int32
      rgba(4 * k + 1) = int(merge(230_int32, 20_int32, mod(k, 2_int32) == 0_int32) - 256_int32 * &
                            merge(1_int32, 0_int32, mod(k, 2_int32) == 0_int32), int8)
      rgba(4 * k + 2) = int(20_int32 * k, int8)
      rgba(4 * k + 3) = int(merge(40_int32, 120_int32, mod(k, 3_int32) == 0_int32), int8)
      rgba(4 * k + 4) = -1_int8
   enddo
   s = int(fig_texture_create(4_c_int, 3_c_int, 0_c_int, user_tex), int32)
   if (s == 0_int32) s = int(fig_texture_update(user_tex, 4_c_int, 3_c_int, c_loc(rgba)), int32)
   if (s /= 0_int32) write(output_unit, '(A,I0)') 'the user texture failed: ', s
   endsubroutine user_texture

   subroutine both_rect_filled(x0, y0, x1, y1, col, r, fl)
   !< `AddRectFilled` on both lists.
   real(c_float),      intent(in) :: x0, y0, x1, y1 !< Corners.
   integer(c_int32_t), intent(in) :: col            !< Colour.
   real(c_float),      intent(in) :: r              !< Rounding.
   integer(c_int),     intent(in) :: fl             !< Flags.

   call ImDrawList_AddRectFilled(imref, v2(x0, y0), v2(x1, y1), col, r, fl)
   call ui_dl_add_rect_filled(bls(1), x0, y0, x1, y1, col, r, fl)
   endsubroutine both_rect_filled

   subroutine both_rect(x0, y0, x1, y1, col, r, t, fl)
   !< `AddRect` on both lists.
   real(c_float),      intent(in) :: x0, y0, x1, y1 !< Corners.
   integer(c_int32_t), intent(in) :: col            !< Colour.
   real(c_float),      intent(in) :: r, t           !< Rounding, thickness.
   integer(c_int),     intent(in) :: fl             !< Flags.

   call ImDrawList_AddRect(imref, v2(x0, y0), v2(x1, y1), col, r, t, fl)
   call ui_dl_add_rect(bls(1), x0, y0, x1, y1, col, r, t, fl)
   endsubroutine both_rect

   subroutine frame_hook(width, height, clear) bind(C)
   !< After the composed frame's Render: Dear ImGui's draw data and B's, both drawn by figure_render_cpu, compared
   !< (draw data equal, no byte of the pictures more than 2 apart).
   integer(c_int), value      :: width    !< Picture's width [pixels].
   integer(c_int), value      :: height   !< Picture's height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.
   integer(int8), allocatable :: rgb_i(:), rgb_b(:) !< Pictures.
   integer(int32)             :: k, l, c, nbad, ndiff, nvar !< Counters.
   logical                    :: same     !< Draw data equal.

   if (.not. picture_wanted) return
   picture_wanted = .false.
   picture_checked = .true.
   call render_frame_from_imgui(fi)
   fb%texture_of => fi%texture_of
   same = fi%nlists == fb%nlists
   if (.not. same) write(output_unit, '(A,2(1X,I0))') 'draw data lists, ImGui and B:', fi%nlists, fb%nlists
   if (same) then
      do l = 1_int32, fi%nlists
         associate(a => fi%lists(l), b => fb%lists(l))
            if (a%ncmd /= b%ncmd .or. size(a%vtx) /= size(b%vtx) .or. size(a%idx) /= size(b%idx)) then
               same = .false.
               write(output_unit, '(A,I0,6(1X,I0))') 'draw data list ', l, a%ncmd, size(a%vtx), size(a%idx), b%ncmd, &
                                                     size(b%vtx), size(b%idx)
               cycle
            endif
            do c = 1_int32, a%ncmd
               if (any(a%clip(:, c) /= b%clip(:, c)) .or. a%vtx_offset(c) /= b%vtx_offset(c) .or. &
                   a%idx_offset(c) /= b%idx_offset(c) .or. a%count(c) /= b%count(c) .or. &
                   a%tex_id(c) /= b%tex_id(c) .or. a%kind(c) /= b%kind(c)) then
                  same = .false.
                  write(output_unit, '(A,I0,2(1X,I0))') 'draw data command differs (kinds): ', c, a%kind(c), b%kind(c)
               endif
               if (a%kind(c) /= RENDER_DRAW) ncallback_frame = ncallback_frame + 1_int32
            enddo
            ndiff = 0_int32
            do k = 1_int32, size(a%idx)
               if (a%idx(k) /= b%idx(k)) ndiff = ndiff + 1_int32
            enddo
            do k = 1_int32, size(a%vtx)
               if (transfer(a%vtx(k)%x, 0_int32) /= transfer(b%vtx(k)%x, 0_int32) .or. &
                   transfer(a%vtx(k)%y, 0_int32) /= transfer(b%vtx(k)%y, 0_int32) .or. &
                   transfer(a%vtx(k)%u, 0_int32) /= transfer(b%vtx(k)%u, 0_int32) .or. &
                   transfer(a%vtx(k)%v, 0_int32) /= transfer(b%vtx(k)%v, 0_int32) .or. &
                   a%vtx(k)%col /= b%vtx(k)%col) ndiff = ndiff + 1_int32
            enddo
            if (ndiff > 0_int32) then
               same = .false.
               write(output_unit, '(A,I0)') 'draw data vertices/indices differing: ', ndiff
            endif
         endassociate
      enddo
   endif
   allocate(rgb_i(3 * int(width, int32) * int(height, int32)), rgb_b(3 * int(width, int32) * int(height, int32)))
   call cpu%render(fi, int(width, int32), int(height, int32), clear, rgb_i)
   call cpu%render(fb, int(width, int32), int(height, int32), clear, rgb_b)
   nbad = 0_int32
   nvar = 0_int32
   do k = 1_int32, int(width, int32) * int(height, int32)
      if (any(abs(int(rgb_i(3 * k - 2:3 * k), int32) - int(rgb_b(3 * k - 2:3 * k), int32)) > 2_int32)) nbad = nbad + 1_int32
      if (any(rgb_i(3 * k - 2:3 * k) /= rgb_i(1:3))) nvar = nvar + 1_int32
   enddo
   write(output_unit, '(A,I0,A,I0,A,L1,A,I0)') 'composed frame: pixels over threshold 2: ', nbad, &
      ', pixels drawn: ', nvar, ', draw data equal: ', same, ', sampler callbacks: ', ncallback_frame
   picture_ok = same .and. nbad == 0_int32 .and. nvar > 1000_int32 .and. ncallback_frame == 2_int32
   endsubroutine frame_hook
endmodule figure_test_ui_drawlist_lib

!< figure_test_ui_drawlist, Implementation B's draw lists against Dear ImGui's ImDrawList, call by call, to the bit.
program figure_test_ui_drawlist
!< figure_test_ui_drawlist, Implementation B's draw lists against Dear ImGui's ImDrawList, call by call, to the bit.
!<
!< szaghi/figure#15 P17 (figure_ui_drawlist). Headless, one frame open: B's shared tables (`ArcFastVtx`,
!< `CircleSegmentCounts`, `ArcFastRadiusCutoff`) equal Dear ImGui's to the bit; then every primitive over a grid of
!< parameters (pixel densities 1, 2 and 1.5; five flag sets: the context's, without anti-aliasing, with anti-aliased
!< line ends, legacy strokes, no baked corners; sizes, thicknesses below 1, 1, fractional and above, roundings 0 to
!< more than half the size, every corner combination, segment counts automatic and explicit, open and closed paths,
!< every stroke position, caps and joins, degenerate inputs, transparent colours), drawn into a Dear ImGui
!< `ImDrawList` and into B's list, gives the same commands, vertices and indices to the bit (the clip and texture
!< stacks, the draw flags' stack, the channels and lists past 65535 vertices included). Last, one composed frame
!< drawn on Dear ImGui's foreground list and on B's list: the two draw data equal and their pictures by
!< figure_render_cpu equal at the defaults (no pixel more than 2 apart).
use, intrinsic :: iso_c_binding, only : c_funloc, c_null_funptr
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook
use figure_testing, only : test_mouse_move
use figure_test_ui_drawlist_lib, only : setup, teardown, run_cases, compose, frame_hook, picture_checked, picture_ok, &
                                        ncase, nfail, nshared_fail, nvtx_total, nidx_total, ncmd_total, W, H

implicit none
type(app_object) :: app            !< Application.
logical          :: test_passed(3) !< Shared tables, cases, composed frame.
integer(int32)   :: s              !< Status.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
if (.not. app%next_frame()) error stop 'figure_test_ui_drawlist: next_frame returned false in headless mode'
call setup()
call run_cases()
call teardown()
write(output_unit, '(A,I0,A,I0,A,3(1X,I0))') 'cases compared: ', ncase, ', differing: ', nfail, &
                                             '; Dear ImGui vertices, indices, commands compared:', nvtx_total, nidx_total, &
                                             ncmd_total
s = fig_set_frame_hook(c_funloc(frame_hook))
call compose()
if (.not. app%next_frame()) error stop 'figure_test_ui_drawlist: next_frame returned false in headless mode'
s = fig_set_frame_hook(c_null_funptr)
call app%destroy()

test_passed(1) = nshared_fail == 0_int32
test_passed(2) = nfail == 0_int32 .and. ncase > 0_int32
test_passed(3) = picture_checked .and. picture_ok
write(output_unit, '(A,*(L2))') 'figure_test_ui_drawlist checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1
endprogram figure_test_ui_drawlist
