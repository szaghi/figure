!< figure_ui_render, the core's render helpers and its frame's draw data: colours, frames, texts, arrows, bullets, marks.
module figure_ui_render
!< figure_ui_render, the core's render helpers and its frame's draw data: colours, frames, texts, arrows, bullets, marks.
!<
!< szaghi/figure#15 P17-P18, Implementation B of the core, over figure_ui_context. Dear ImGui 1.93's render helpers
!< (imgui.cpp section RENDER HELPERS and imgui_draw.cpp's "ImGui Internal Render Helpers"), drawing into the current
!< window's draw list (`ctx%windows(w)%dl_window`'s, Dear ImGui's `window->DrawList`) with figure_ui_drawlist's
!< primitives and figure_ui_font's text, the same vertices as Dear ImGui's for the same state:
!<
!< - colours: `ui_color_u32` (`GetColorU32(idx, alpha_mul)`: the style's colour, its alpha times the style's alpha),
!<   `ui_color_vec_u32` (`GetColorU32(ImVec4)`), `ui_color_convert_u32` (`ColorConvertFloat4ToU32`);
!< - frames: `ui_render_frame` (`RenderFrame`), `ui_render_frame_border` (`RenderFrameBorder`);
!< - texts with the context's font (`ctx%font`, at `ctx%font_size`; nothing drawn without one): `ui_render_text`
!<   (`RenderText`), `ui_render_text_wrapped` (`RenderTextWrapped`), `ui_render_text_clipped_ex` and
!<   `ui_render_text_clipped` (`RenderTextClippedEx`, `RenderTextClipped`), `ui_render_text_ellipsis`
!<   (`RenderTextEllipsis`, with `ImFont::RenderChar` for the ellipsis), `ui_add_text` (`ImDrawList::AddText` of the
!<   window's list at a colour and a font size);
!< - symbols: `ui_render_arrow` (`RenderArrow`, `RenderArrowEx`), `ui_render_bullet` (`RenderBullet`),
!<   `ui_render_check_mark` (`RenderCheckMark`), `ui_render_rect_filled_in_range_h` (`RenderRectFilledInRangeH`),
!<   `ui_render_color_rect_with_alpha_checkerboard` (`RenderColorRectWithAlphaCheckerboard`, with
!<   `ImAlphaBlendColors`), `ui_render_nav_cursor` (`RenderNavCursor`: drawn only for the focused ID while the
!<   navigation cursor is visible), `ui_calc_rounding_flags_for_rect_in_rect` (`CalcRoundingFlagsForRectInRect`);
!< - the frame's lists: `ui_setup_draw_shared` (`SetupDrawListSharedData` and the atlas' coordinates,
!<   `ImFontAtlasUpdateDrawListsSharedData`), `ui_sync_atlas` (figure_ui_context's `ui_atlas_sync`: the lists moved to
!<   the atlas' new texture and the coordinates refreshed in the shared data and in every list when the atlas replaced
!<   its texture), `ui_set_font` (`SetCurrentFont`), `ui_background_draw_list` and
!<   `ui_foreground_draw_list` (`GetBackgroundDrawList`, `GetForegroundDrawList`: the main viewport's lists set up
!<   once a frame), and `ui_render` (`Render`): the background list, the windows back to front (each root window
!<   followed by its children, as `AddWindowToDrawData`), the foreground list, into a figure_render `render_frame`
!<   whose `texture_of` (`ui_texture_of`) finds the atlas' pixels.
!<
!< The atlas' textures are referenced by the draw commands as their records' addresses (`ctx%atlas_ref`, the current
!< one, the command's texture data): a texture replaced in a frame (the atlas grown or repacked) stays to the next
!< frame, the commands written before sampling it, and `ui_texture_of` reads either back (figure_ui_atlas's
!< `atlas_texture_from_ref`). A text whose glyphs make the atlas replace its texture while it is drawn gets Dear
!< ImGui's commands (`RenderText`'s retry: a new command with the new texture). `ui_render` draws the modal's dim of
!< `RenderDimmedBackgrounds` (P22: behind the top-most visible modal, its command first in the list of the bottom-most
!< window of the modal's begin stack) and puts the tooltips after the other windows (their display layer); the keyboard's
!< window list's dim is P23's.
!<
!< G3 (H7) adds the software mouse cursor, `ui_render_mouse_cursor` (`RenderMouseCursor`, from the atlas' cursor pixels
!< on the foreground list), drawn by `ui_render` when `ctx%mouse_draw_cursor` is set (`io.MouseDrawCursor`), and the
!< samplers' callbacks around a user image (`ui_fig_texture_sampling`, FIGURE's `fig_texture_sampling` on the current
!< window's list; `ui_sampler_callback`, the callback's kind for any list): the platform io's
!< `DrawCallback_SetSamplerFromTex` and `DrawCallback_ResetRenderState`, when registered (`ctx%draw_callbacks`).
use, intrinsic :: iso_c_binding, only : c_associated, c_float, c_int, c_int32_t, c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_cimgui_enums, only : ImGuiCol_Text, ImGuiCol_Border, ImGuiCol_BorderShadow, ImGuiCol_NavCursor,          &
                                ImDrawFlags_AAFill, ImDrawFlags_AALines, ImDrawFlags_AALineEnds,                     &
                                ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_AllowTexForRoundCorners_,             &
                                ImDrawFlags_UseVtxOffset, ImDrawFlags_StrokeInside, ImDrawFlags_JoinMiter,           &
                                ImDrawFlags_RoundAll, ImDrawFlags_RoundMask_, ImDrawFlags_RoundNone,                 &
                                ImDrawFlags_RoundTopLeft, ImDrawFlags_RoundTopRight, ImDrawFlags_RoundBottomLeft,    &
                                ImDrawFlags_RoundBottomRight, ImGuiItemFlags_NoNav, ImGuiWindowFlags_ChildWindow,    &
                                ImGuiWindowFlags_Tooltip
use figure_cimgui_enums, only : ImGuiCol_NavWindowingDimBg, ImGuiCol_NavWindowingHighlight, &
                                ImGuiWindowFlags_NoBringToFrontOnFocus
use figure_cimgui_enums, only : ImGuiMouseCursor_None, ImGuiMouseCursor_Arrow, ImGuiMouseCursor_Wait, &
                                ImGuiMouseCursor_Progress, ImGuiMouseCursor_COUNT
use figure_render, only : render_frame, render_texture, RENDER_DRAW, RENDER_RESET, RENDER_SAMPLER_FROM_TEXTURE
use figure_ui_atlas, only : atlas_baked, atlas_char_advance, atlas_find_glyph, atlas_bind_refs, atlas_texture_from_ref, &
                            atlas_mouse_cursor_tex_data, ATLAS_NO_BAKED_CORNERS, ATLAS_NO_BAKED_LINES,             &
                            ATLAS_MAX_TEXTURES, GLYPH_NOT_FOUND, GLYPH_UNUSED
use figure_ui_context
use figure_ui_drawlist, only : ui_draw_list, ui_draw_shared, ui_shared_init, ui_shared_set_circle_max_error, ui_dl_reset,          &
                               ui_dl_set_pixel_density, ui_dl_push_texture, ui_dl_push_clip_rect, ui_dl_pop_clip_rect, &
                               ui_dl_add_rect, ui_dl_add_rect_filled, ui_dl_add_circle_filled,                      &
                               ui_dl_add_convex_poly_filled, ui_dl_add_polyline, ui_dl_path_line_to,                &
                               ui_dl_path_arc_to, ui_dl_path_arc_to_fast, ui_dl_path_fill_convex, ui_dl_path_stroke, &
                               ui_dl_prim_done, ui_dl_prim_rect_uv, ui_draw_data_begin, ui_draw_data_add,           &
                               ui_dl_channels_merge, ui_dl_add_draw_cmd, ui_cmd_buffer, ui_dl_pop_texture,          &
                               ui_dl_add_image, ui_dl_add_callback
use figure_ui_font, only : text_add, text_render, text_size, TEXT_NO_PIXEL_SNAP
use figure_drawlist, only : draw_vert, dl_reserve, dl_unreserve, dl_vtx_current, DL_BATCH_VERTICES

implicit none
private
public :: ui_color_u32, ui_color_vec_u32, ui_color_convert_u32
public :: ui_render_frame, ui_render_frame_border, ui_render_text, ui_render_text_wrapped, ui_render_text_clipped_ex
public :: ui_render_text_clipped, ui_render_text_ellipsis, ui_render_char, ui_render_chars, ui_render_arrow
public :: ui_render_bullet
public :: ui_render_check_mark, ui_render_rect_filled_in_range_h, ui_render_color_rect_with_alpha_checkerboard
public :: ui_render_nav_cursor, ui_calc_rounding_flags_for_rect_in_rect
public :: ui_setup_draw_shared, ui_sync_atlas, ui_set_font, ui_background_draw_list, ui_foreground_draw_list
public :: ui_render, ui_texture_of, ui_add_text
public :: ui_render_mouse_cursor, ui_fig_texture_sampling, ui_sampler_callback
public :: UI_CURSOR_WHITE, UI_CURSOR_BLACK, UI_CURSOR_SHADOW
public :: UI_NAV_CURSOR_COMPACT, UI_NAV_CURSOR_ALWAYS_DRAW

integer(int32), parameter :: UI_NAV_CURSOR_COMPACT = 2_int32     !< ImGuiNavRenderCursorFlags_Compact.
integer(int32), parameter :: UI_NAV_CURSOR_ALWAYS_DRAW = 4_int32 !< ImGuiNavRenderCursorFlags_AlwaysDraw.
integer(c_int32_t), parameter :: UI_CURSOR_WHITE = -1_c_int32_t          !< IM_COL32_WHITE, the cursor's fill.
integer(c_int32_t), parameter :: UI_CURSOR_BLACK = -16777216_c_int32_t   !< IM_COL32_BLACK, its border.
integer(c_int32_t), parameter :: UI_CURSOR_SHADOW = 805306368_c_int32_t  !< IM_COL32(0, 0, 0, 48), its shadow.
real(c_float),  parameter :: IM_PI = 3.14159265358979323846_c_float !< IM_PI, as a float.
real(c_float),  parameter :: FLT_EPSILON = epsilon(1.0_c_float)  !< FLT_EPSILON.
real(c_float),  parameter :: DIR_COS_SIN(2, 0:3) = reshape([-1.0_c_float, 0.0_c_float, 1.0_c_float, 0.0_c_float, &
                                                            0.0_c_float, -1.0_c_float, 0.0_c_float, 1.0_c_float], &
                                                           [2, 4]) !< `g_ImGuiDirCosSin`: left, right, up, down.

interface
   pure function c_acosf(x) result(r) bind(C, name='acosf')
   !< C's `acosf`.
   import :: c_float
   implicit none
   real(c_float), value :: x !< Cosine.
   real(c_float)        :: r !< Angle [radians].
   endfunction c_acosf

   pure function c_fmodf(x, y) result(r) bind(C, name='fmodf')
   !< C's `fmodf` (`ImFmod`).
   import :: c_float
   implicit none
   real(c_float), value :: x, y !< Dividend, divisor.
   real(c_float)        :: r    !< Remainder.
   endfunction c_fmodf
endinterface

contains
   ! colours

   pure function ui_color_convert_u32(c) result(col)
   !< `ColorConvertFloat4ToU32`: each component saturated, times 255 plus a half, truncated (`IM_F32_TO_INT8_SAT`),
   !< packed as `IM_COL32` (r in the low byte, a in the high one), the bits in an `int32`. Written out component by
   !< component (no call, constant shifts: nvfortran calls its runtime for an `int64` shift by a variable).
   real(c_float), intent(in) :: c(4) !< r, g, b, a in [0, 1].
   integer(c_int32_t)        :: col  !< Packed colour.
   integer(int64)            :: v    !< Packed, unsigned.

   v = ior(ior(int(byte_sat(c(1)), int64), ishft(int(byte_sat(c(2)), int64), 8)), &
           ior(ishft(int(byte_sat(c(3)), int64), 16), ishft(int(byte_sat(c(4)), int64), 24)))
   if (v > 2147483647_int64) v = v - 4294967296_int64
   col = int(v, c_int32_t)
   endfunction ui_color_convert_u32

   pure function byte_sat(x) result(k)
   !< `IM_F32_TO_INT8_SAT`: `(int)(ImSaturate(x) * 255.0f + 0.5f)` (ImClamp(x, 0, 1): a NaN kept).
   real(c_float), intent(in) :: x !< Component.
   integer(int32)            :: k !< Byte.
   real(c_float)             :: s !< Saturated.

   s = x
   if (s < 0.0_c_float) then
      s = 0.0_c_float
   elseif (s > 1.0_c_float) then
      s = 1.0_c_float
   endif
   k = int(s * 255.0_c_float + 0.5_c_float, int32)
   endfunction byte_sat

   pure function ui_color_u32(ctx, idx, alpha_mul) result(col)
   !< `GetColorU32(idx, alpha_mul)`: the style's colour `idx`, its alpha times the style's alpha times `alpha_mul`.
   type(ui_context), intent(in)           :: ctx       !< Context.
   integer(c_int),   intent(in)           :: idx       !< `ImGuiCol_` value.
   real(c_float),    intent(in), optional :: alpha_mul !< Alpha factor (default 1).
   integer(c_int32_t)                     :: col       !< Packed colour.
   real(c_float)                          :: c(4)      !< Colour.
   real(c_float)                          :: am        !< Alpha factor.

   am = 1.0_c_float
   if (present(alpha_mul)) am = alpha_mul
   c = ctx%style%colors(:, idx)
   c(4) = c(4) * (ctx%style%alpha * am)
   col = ui_color_convert_u32(c)
   endfunction ui_color_u32

   pure function ui_color_vec_u32(ctx, c_in) result(col)
   !< `GetColorU32(const ImVec4&)`: a colour, its alpha times the style's alpha.
   type(ui_context), intent(in) :: ctx     !< Context.
   real(c_float),    intent(in) :: c_in(4) !< r, g, b, a.
   integer(c_int32_t)           :: col     !< Packed colour.
   real(c_float)                :: c(4)    !< Colour.

   c = c_in
   c(4) = c(4) * ctx%style%alpha
   col = ui_color_convert_u32(c)
   endfunction ui_color_vec_u32

   pure function alpha_of(col) result(a)
   !< A packed colour's alpha byte (`(col & IM_COL32_A_MASK) >> IM_COL32_A_SHIFT`).
   integer(c_int32_t), intent(in) :: col !< Packed colour.
   integer(int32)                 :: a   !< Alpha, 0 to 255.

   a = int(iand(ishft(iand(int(col, int64), 4294967295_int64), -24), 255_int64), int32)
   endfunction alpha_of

   pure function pack_u32(v) result(col)
   !< An unsigned 32-bit value (in an `int64`) as a packed colour's bits.
   integer(int64), intent(in) :: v   !< Value, 0 to 2**32 - 1.
   integer(c_int32_t)         :: col !< Bits.

   if (v > 2147483647_int64) then
      col = int(v - 4294967296_int64, c_int32_t)
   else
      col = int(v, c_int32_t)
   endif
   endfunction pack_u32

   ! the frame's lists

   subroutine ui_set_font(ctx, f, size)
   !< `SetCurrentFont(font, size)`: the font texts are measured and drawn with (an atlas font, 0: none) and its size;
   !< the atlas' textures referenced by address (`atlas_bind_refs`), its current one the draw commands' texture.
   type(ui_context), target, intent(inout) :: ctx  !< Context (its atlas referenced by address).
   integer(int32),           intent(in)    :: f    !< Font (figure_ui_atlas handle, 0: none).
   real(c_float),            intent(in)    :: size !< Font size [pixels].

   ctx%font = f
   ctx%font_size = size
   call atlas_bind_refs(ctx%atlas)
   if (.not. c_associated(ctx%atlas_ref) .and. ctx%atlas%tex_cur > 0_int32) &
      ctx%atlas_ref = ctx%atlas%tex_ref(ctx%atlas%tex_cur)
   ctx%atlas_version = -1_int64
   call ui_setup_draw_shared(ctx)
   endsubroutine ui_set_font

   subroutine ui_setup_draw_shared(ctx)
   !< `SetupDrawListSharedData()` and the atlas' coordinates (`ImFontAtlasUpdateDrawListsSharedData`): the full-screen
   !< clip rectangle (the main viewport), the tessellation errors, the lists' initial flags (anti-aliasing as the
   !< style asks, the baked round corners unless the atlas has none, `UseVtxOffset` as FIGURE's renderers declare
   !< `RendererHasVtxOffset`), the white pixel's, lines' and corners' texture coordinates.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(c_int)                  :: fl   !< Initial flags.
   logical                         :: aal  !< Anti-aliased lines.

   associate(sh => ctx%draw_shared, st => ctx%style)
   if (sh%arc_fast(1, 0) /= 1.0_c_float) &
      call ui_shared_init(sh, st%circle_tessellation_max_error, st%curve_tessellation_max_error)
   sh%clip_fullscreen = [0.0_c_float, 0.0_c_float, ctx%display_size(1), ctx%display_size(2)]
   sh%curve_max_error = st%curve_tessellation_max_error
   call ui_shared_set_circle_max_error(sh, st%circle_tessellation_max_error)
   aal = st%anti_aliased_lines
   if (ctx%font > 0_int32) then
      if (iand(ctx%atlas%flags, ATLAS_NO_BAKED_LINES) /= 0_int32) then
         st%anti_aliased_lines = .false.
         st%anti_aliased_line_ends = .false.
         aal = .false.
      endif
   endif
   fl = 0_c_int
   if (st%anti_aliased_fill) fl = ior(fl, ImDrawFlags_AAFill)
   if (aal) fl = ior(fl, ImDrawFlags_AALines)
   if (st%anti_aliased_line_ends) fl = ior(fl, ImDrawFlags_AALineEnds)
   if (ctx%font <= 0_int32) then
      fl = ior(fl, ior(ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_AllowTexForRoundCorners_))
   elseif (iand(ctx%atlas%flags, ATLAS_NO_BAKED_CORNERS) == 0_int32) then
      fl = ior(fl, ior(ImDrawFlags_UseTexForRoundCorners, ImDrawFlags_AllowTexForRoundCorners_))
   endif
   fl = ior(fl, ImDrawFlags_UseVtxOffset)
   sh%initial_flags = fl
   endassociate
   call ui_sync_atlas(ctx)
   endsubroutine ui_setup_draw_shared

   subroutine ui_sync_atlas(ctx)
   !< When the atlas replaced its texture since the last call (grown or repacked by glyphs loaded): the lists moved to
   !< the new one and the texture coordinates (white pixel, lines, corners) refreshed in the shared data and every
   !< list's copy (figure_ui_context's `ui_atlas_sync`). The vertices already written keep their coordinates and their
   !< commands the old texture (kept by the atlas to the next frame, as Dear ImGui keeps it).
   type(ui_context), intent(inout) :: ctx !< Context.

   call ui_atlas_sync(ctx)
   endsubroutine ui_sync_atlas

   subroutine ui_background_draw_list(ctx)
   !< `GetBackgroundDrawList()`: `ctx%bg_list` set up for this frame (reset, the atlas' texture and the viewport's
   !< clip rectangle pushed) the first time it is asked for in a frame; it is then drawn first.
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%bg_frame == ctx%frame_count) return
   call setup_viewport_list(ctx%bg_list, ctx%draw_shared, ctx%fb_scale(1), ctx%atlas_ref, ctx%display_size)
   ctx%bg_frame = ctx%frame_count
   endsubroutine ui_background_draw_list

   subroutine ui_foreground_draw_list(ctx)
   !< `GetForegroundDrawList()`: `ctx%fg_list` set up for this frame; it is then drawn last.
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%fg_frame == ctx%frame_count) return
   call setup_viewport_list(ctx%fg_list, ctx%draw_shared, ctx%fb_scale(1), ctx%atlas_ref, ctx%display_size)
   ctx%fg_frame = ctx%frame_count
   endsubroutine ui_foreground_draw_list

   subroutine ui_render_mouse_cursor(ctx, base_pos, base_scale, cursor, col_fill, col_border, col_shadow)
   !< `RenderMouseCursor(base_pos, base_scale, cursor, col_fill, col_border, col_shadow)`: the software cursor's shape
   !< (`ImGuiMouseCursor_`, out of range: the arrow) from the atlas' cursor pixels, its hot spot at `base_pos`, scaled
   !< by `base_scale` times the viewport's DPI scale, on the foreground list: two shadows (one and two pixels right),
   !< the border, the fill; the wait and progress cursors' arc after it, turning with the time (`g.Time`). Nothing when
   !< the atlas has no cursors or the cursor's box is outside the viewport.
   type(ui_context),   intent(inout) :: ctx         !< Context.
   real(c_float),      intent(in)    :: base_pos(2) !< The hot spot [pixels].
   real(c_float),      intent(in)    :: base_scale  !< Scale (the style's `MouseCursorScale`).
   integer(int32),     intent(in)    :: cursor      !< Shape (`ImGuiMouseCursor_`).
   integer(c_int32_t), intent(in)    :: col_fill    !< Fill colour.
   integer(c_int32_t), intent(in)    :: col_border  !< Border colour.
   integer(c_int32_t), intent(in)    :: col_shadow  !< Shadow colour.
   real(c_float)                     :: offset(2), sz(2) !< The cursor's hot spot and size [pixels].
   real(c_float)                     :: uv_b(4), uv_f(4) !< Its texture coordinates: `uv[0..1]`, `uv[2..3]`.
   real(c_float)                     :: pos(2)      !< Its upper-left corner [pixels].
   real(c_float)                     :: scale       !< Scale.
   real(c_float)                     :: a_min, a_max !< The arc's angles [radians].
   integer(int32)                    :: mc          !< Shape.

   mc = cursor
   if (mc <= ImGuiMouseCursor_None .or. mc >= ImGuiMouseCursor_COUNT) mc = ImGuiMouseCursor_Arrow
   if (.not. atlas_mouse_cursor_tex_data(ctx%atlas, mc, offset, sz, uv_b, uv_f)) return
   pos = base_pos - offset
   scale = base_scale * ctx%current_dpi_scale
   if (.not. (pos(2) < ctx%display_size(2) .and. pos(2) + (sz(2) + 2.0_c_float) * scale > 0.0_c_float .and. &
              pos(1) < ctx%display_size(1) .and. pos(1) + (sz(1) + 2.0_c_float) * scale > 0.0_c_float)) return
   call ui_foreground_draw_list(ctx)
   associate(l => ctx%fg_list)
   call ui_dl_push_texture(l, ctx%atlas_ref, 0_c_long_long)
   call ui_dl_add_image(l, ctx%atlas_ref, 0_c_long_long, pos(1) + 1.0_c_float * scale, pos(2) + 0.0_c_float * scale, &
                        pos(1) + (1.0_c_float + sz(1)) * scale, pos(2) + (0.0_c_float + sz(2)) * scale, &
                        uv_f(1), uv_f(2), uv_f(3), uv_f(4), col_shadow)
   call ui_dl_add_image(l, ctx%atlas_ref, 0_c_long_long, pos(1) + 2.0_c_float * scale, pos(2) + 0.0_c_float * scale, &
                        pos(1) + (2.0_c_float + sz(1)) * scale, pos(2) + (0.0_c_float + sz(2)) * scale, &
                        uv_f(1), uv_f(2), uv_f(3), uv_f(4), col_shadow)
   call ui_dl_add_image(l, ctx%atlas_ref, 0_c_long_long, pos(1), pos(2), pos(1) + sz(1) * scale, &
                        pos(2) + sz(2) * scale, uv_f(1), uv_f(2), uv_f(3), uv_f(4), col_border)
   call ui_dl_add_image(l, ctx%atlas_ref, 0_c_long_long, pos(1), pos(2), pos(1) + sz(1) * scale, &
                        pos(2) + sz(2) * scale, uv_b(1), uv_b(2), uv_b(3), uv_b(4), col_fill)
   if (mc == ImGuiMouseCursor_Wait .or. mc == ImGuiMouseCursor_Progress) then
      a_min = c_fmodf(real(ctx%io%time, c_float) * 5.0_c_float, 2.0_c_float * IM_PI)
      a_max = a_min + IM_PI * 1.65_c_float
      call ui_dl_path_arc_to(l, pos(1) + 14.0_c_float * scale, pos(2) + (-1.0_c_float) * scale, 6.0_c_float * scale, &
                             a_min, a_max, 0_int32)
      call ui_dl_path_stroke(l, col_fill, 3.0_c_float * scale, 0_c_int)
   endif
   call ui_dl_pop_texture(l)
   endassociate
   endsubroutine ui_render_mouse_cursor

   pure function ui_sampler_callback(ctx, from_texture) result(kind)
   !< The sampler callback FIGURE puts around a user image (`fig_texture_sampling`): the platform io's
   !< `DrawCallback_SetSamplerFromTex` (`from_texture`: the texture's own filter) or `DrawCallback_ResetRenderState`,
   !< as figure_render's command kind; `RENDER_DRAW` (none) when the renderer registered none (`ctx%draw_callbacks`).
   type(ui_context), intent(in) :: ctx          !< Context.
   logical,          intent(in) :: from_texture !< The texture's own filter (else the renderer's state reset).
   integer(int32)               :: kind         !< `RENDER_SAMPLER_FROM_TEXTURE`, `RENDER_RESET` or `RENDER_DRAW`.

   kind = merge(RENDER_SAMPLER_FROM_TEXTURE, RENDER_RESET, from_texture)
   if (.not. ctx%draw_callbacks(kind)) kind = RENDER_DRAW
   endfunction ui_sampler_callback

   subroutine ui_fig_texture_sampling(ctx, from_texture)
   !< FIGURE's `fig_texture_sampling(0, from_texture)` (native/figure_native.cpp): around a user image, the sampler
   !< callback (`ui_sampler_callback`) added to the current window's list (`AddCallback`); nothing without a window or
   !< a registered callback.
   type(ui_context), intent(inout) :: ctx          !< Context.
   logical,          intent(in)    :: from_texture !< The texture's own filter (else the renderer's state reset).
   integer(int32)                  :: kind         !< The callback's kind.

   if (ctx%current_window <= 0_int32) return
   kind = ui_sampler_callback(ctx, from_texture)
   if (kind == RENDER_DRAW) return
   call ui_dl_add_callback(ctx%windows(ctx%windows(ctx%current_window)%dl_window)%draw_list, kind)
   endsubroutine ui_fig_texture_sampling

   subroutine setup_viewport_list(l, sh, density, tex, display)
   !< `GetViewportBgFgDrawList`'s set-up: reset, pixel density, the atlas' texture, the viewport's clip rectangle.
   type(ui_draw_list),   intent(inout) :: l          !< List.
   type(ui_draw_shared), intent(in)    :: sh         !< Shared data.
   real(c_float),        intent(in)    :: density    !< Pixel density.
   type(c_ptr),          intent(in)    :: tex        !< The atlas' texture.
   real(c_float),        intent(in)    :: display(2) !< Viewport's size [pixels].

   call ui_dl_reset(l, sh)
   call ui_dl_set_pixel_density(l, density)
   call ui_dl_push_texture(l, tex, 0_c_long_long)
   call ui_dl_push_clip_rect(l, 0.0_c_float, 0.0_c_float, display(1), display(2), .false.)
   endsubroutine setup_viewport_list

   subroutine ui_render(ctx, frame, owners)
   !< `Render()` after `EndFrame`: the frame's draw data (an empty list left out): the background list if used this
   !< frame, the root windows active and visible in display order each followed by its children (`AddWindowToDrawData`,
   !< recursively, those active and visible), the software mouse cursor (`io.MouseDrawCursor`), the foreground list if
   !< used; `frame%texture_of` is `ui_texture_of`.
   type(ui_context),   target, intent(inout)         :: ctx       !< Context (the frame reads its lists in place).
   type(render_frame),         intent(inout)         :: frame     !< Frame.
   integer(int32),             intent(out), optional :: owners(:) !< Each list's window (0: background, -1:
                                                                  !< foreground), as many as `frame%nlists`.
   integer(int32)                                    :: i, w, n0  !< Counter, window, lists before.
   integer(int32)                                    :: layer     !< Display layer.
   integer(int32)                                    :: top(2)    !< Ctrl+Tab's target and list (P23; 0: none).
   real(c_float)                                     :: mpos(2)   !< The mouse's position [pixels].

   call ui_draw_data_begin(frame, ctx%n_windows + 2_int32, [0.0_c_float, 0.0_c_float], ctx%display_size, ctx%fb_scale)
   frame%texture_of => ui_texture_of
   if (ctx%bg_frame == ctx%frame_count) then
      n0 = frame%nlists
      call ui_draw_data_add(frame, ctx%bg_list)
      if (present(owners) .and. frame%nlists > n0) owners(frame%nlists) = 0_int32
   endif
   call render_dimmed_backgrounds(ctx)
   top = 0_int32 ! P23: Ctrl+Tab's target and its list drawn over the other windows of their layer
   if (ctx%nav_windowing_target > 0_int32) then
      if (iand(ctx%windows(ctx%nav_windowing_target)%flags, ImGuiWindowFlags_NoBringToFrontOnFocus) == 0_int32) &
         top(1) = root_dock_tree(ctx, ctx%nav_windowing_target)
      top(2) = ctx%nav_windowing_list_window
   endif
   do layer = 0_int32, 1_int32 ! the tooltips' layer after the others (FlattenDrawDataIntoSingleLayer)
      do i = 1_int32, ctx%n_windows
         w = ctx%order(i)
         if (.not. ctx%windows(w)%active .or. ctx%windows(w)%hidden) cycle
         if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32) cycle
         if (display_layer(ctx, w) /= layer) cycle
         if (w == top(1) .or. w == top(2)) cycle
         call add_window(ctx, frame, w, owners)
      enddo
      do i = 1_int32, 2_int32
         w = top(i)
         if (w == 0_int32) cycle
         if (.not. ctx%windows(w)%active .or. ctx%windows(w)%hidden) cycle
         if (display_layer(ctx, w) /= layer) cycle
         call add_window(ctx, frame, w, owners)
      enddo
   enddo
   if (ctx%mouse_draw_cursor .and. ctx%mouse_cursor /= ImGuiMouseCursor_None) then ! the software cursor
      mpos = ctx%io%mouse_pos
      call ui_render_mouse_cursor(ctx, mpos, ctx%style%mouse_cursor_scale, ctx%mouse_cursor, UI_CURSOR_WHITE, &
                                  UI_CURSOR_BLACK, UI_CURSOR_SHADOW)
   endif
   if (ctx%fg_frame == ctx%frame_count) then
      n0 = frame%nlists
      call ui_draw_data_add(frame, ctx%fg_list)
      if (present(owners) .and. frame%nlists > n0) owners(frame%nlists) = -1_int32
   endif
   endsubroutine ui_render

   recursive subroutine add_window(ctx, frame, w, owners)
   !< `AddWindowToDrawData(window)`: its list, then its children's, those active and visible.
   type(ui_context),   target, intent(inout)           :: ctx       !< Context.
   type(render_frame),         intent(inout)           :: frame     !< Frame.
   integer(int32),             intent(in)              :: w         !< Window.
   integer(int32),             intent(inout), optional :: owners(:) !< Each list's window.
   integer(int32)                                      :: k, c, n0  !< Counter, child, lists before.

   n0 = frame%nlists
   call ui_draw_data_add(frame, ctx%windows(w)%draw_list)
   if (present(owners) .and. frame%nlists > n0) owners(frame%nlists) = w
   do k = 1_int32, ctx%windows(w)%n_child_windows
      c = ctx%windows(w)%child_windows(k)
      if (ctx%windows(c)%active .and. .not. ctx%windows(c)%hidden) call add_window(ctx, frame, c, owners)
   enddo
   endsubroutine add_window

   pure function display_layer(ctx, w) result(layer)
   !< `GetWindowDisplayLayer(window)`: 1 for a tooltip, else 0.
   type(ui_context), intent(in) :: ctx   !< Context.
   integer(int32),   intent(in) :: w     !< Window.
   integer(int32)               :: layer !< Layer.

   layer = 0_int32
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_Tooltip) /= 0_int32) layer = 1_int32
   endfunction display_layer

   subroutine render_dimmed_backgrounds(ctx)
   !< `RenderDimmedBackgrounds()`: behind the top-most visible modal (or the bottom-most window of its begin stack) the
   !< viewport dimmed by `ModalWindowDimBg` at the dim's ratio, a rectangle whose command goes first in that window's
   !< root's list (`RenderDimmedBackgroundBehindWindow`). The keyboard's window list's dim is P23's.
   type(ui_context), target, intent(inout) :: ctx    !< Context.
   integer(int32)                          :: modal  !< Top-most visible modal.
   integer(int32)                          :: dim_w  !< Window dimmed behind.
   integer(int32)                          :: i, w   !< Counter, window.
   integer(c_int32_t)                      :: col    !< Dim colour.

   if (ctx%dim_bg_ratio <= 0.0_c_float .and. ctx%nav_windowing_highlight_alpha <= 0.0_c_float) return
   modal = ui_get_top_most_and_visible_popup_modal(ctx)
   if (modal == 0_int32) then ! P23: behind Ctrl+Tab's target (and its list), the target's border
      if (ctx%nav_windowing_target_anim > 0_int32) then
         if (ctx%windows(ctx%nav_windowing_target_anim)%active) call render_dimmed_window_list(ctx)
      endif
      return
   endif
   dim_w = modal ! FindBottomMostVisibleWindowWithinBeginStack(modal)
   do i = ui_find_window_display_index(ctx, modal), 1_int32, -1_int32
      w = ctx%order(i)
      if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32) cycle
      if (.not. ui_is_window_within_begin_stack_of(ctx, w, modal)) exit
      if (ctx%windows(w)%active .and. .not. ctx%windows(w)%hidden .and. &
          display_layer(ctx, w) <= display_layer(ctx, modal)) dim_w = w
   enddo
   col = color_u32_mul(ctx%windows(modal)%modal_dim_bg_color, ctx%style%alpha * ctx%dim_bg_ratio)
   if (alpha_of(col) == 0_int32) return
   associate(l => ctx%windows(ctx%windows(dim_w)%root)%draw_list)
   if (l%nch > 1_int32) call ui_dl_channels_merge(l)
   if (l%ch(l%cur)%cmd%n == 0_int32) call ui_dl_add_draw_cmd(l)
   call ui_dl_push_clip_rect(l, -1.0_c_float, -1.0_c_float, ctx%display_size(1) + 1.0_c_float, &
                             ctx%display_size(2) + 1.0_c_float, .false.)
   call ui_dl_add_rect_filled(l, 0.0_c_float, 0.0_c_float, ctx%display_size(1), ctx%display_size(2), col, 0.0_c_float, &
                              0_c_int)
   call cmd_last_to_front(l%ch(l%cur)%cmd)
   call ui_dl_add_draw_cmd(l)
   call ui_dl_pop_clip_rect(l)
   endassociate
   endsubroutine render_dimmed_backgrounds

   subroutine dim_behind(ctx, w, col)
   !< `RenderDimmedBackgroundBehindWindow(window, col)`: the viewport filled with `col` by a command put first in the
   !< window's root's list.
   type(ui_context), target, intent(inout) :: ctx !< Context.
   integer(int32),           intent(in)    :: w   !< Window.
   integer(c_int32_t),       intent(in)    :: col !< Colour.

   if (alpha_of(col) == 0_int32) return
   associate(l => ctx%windows(root_dock_tree(ctx, w))%draw_list)
   if (l%nch > 1_int32) call ui_dl_channels_merge(l)
   if (l%ch(l%cur)%cmd%n == 0_int32) call ui_dl_add_draw_cmd(l)
   call ui_dl_push_clip_rect(l, -1.0_c_float, -1.0_c_float, ctx%display_size(1) + 1.0_c_float, &
                             ctx%display_size(2) + 1.0_c_float, .false.)
   call ui_dl_add_rect_filled(l, 0.0_c_float, 0.0_c_float, ctx%display_size(1), ctx%display_size(2), col, 0.0_c_float, &
                              0_c_int)
   call cmd_last_to_front(l%ch(l%cur)%cmd)
   call ui_dl_add_draw_cmd(l)
   call ui_dl_pop_clip_rect(l)
   endassociate
   endsubroutine dim_behind

   subroutine render_dimmed_window_list(ctx)
   !< `RenderDimmedBackgrounds`' Ctrl+Tab part (P23): the viewport dimmed behind the target by `NavWindowingDimBg` at
   !< the dim's ratio, the target's border in `NavWindowingHighlight` at the highlight's alpha (a font size outside it,
   !< inside when it fills the viewport).
   type(ui_context), target, intent(inout) :: ctx  !< Context.
   integer(int32)                          :: w    !< The target.
   real(c_float)                           :: bb(4) !< Its border.
   real(c_float)                           :: d    !< Distance.

   w = ctx%nav_windowing_target_anim
   call dim_behind(ctx, w, ui_color_u32(ctx, ImGuiCol_NavWindowingDimBg, ctx%dim_bg_ratio))
   d = ctx%font_size
   bb = ui_window_rect(ctx%windows(w))
   bb = [bb(1) - d, bb(2) - d, bb(3) + d, bb(4) + d]
   if (bb(3) - bb(1) >= ctx%display_size(1) .and. bb(4) - bb(2) >= ctx%display_size(2)) &
      bb = [bb(1) + (d + 1.0_c_float), bb(2) + (d + 1.0_c_float), bb(3) - (d + 1.0_c_float), bb(4) - (d + 1.0_c_float)]
   associate(l => ctx%windows(w)%draw_list)
   if (l%nch > 1_int32) call ui_dl_channels_merge(l)
   if (l%ch(l%cur)%cmd%n == 0_int32) call ui_dl_add_draw_cmd(l)
   call ui_dl_push_clip_rect(l, 0.0_c_float, 0.0_c_float, ctx%display_size(1), ctx%display_size(2), .false.)
   call ui_dl_add_rect(l, bb(1), bb(2), bb(3), bb(4), &
                       ui_color_u32(ctx, ImGuiCol_NavWindowingHighlight, ctx%nav_windowing_highlight_alpha), &
                       ctx%windows(w)%window_rounding, 3.0_c_float, 0_c_int)
   call ui_dl_pop_clip_rect(l)
   endassociate
   endsubroutine render_dimmed_window_list

   pure subroutine cmd_last_to_front(c)
   !< `CmdBuffer.pop_back()` then `CmdBuffer.push_front()` of that command.
   type(ui_cmd_buffer), intent(inout) :: c   !< Commands.
   real(c_float)                      :: clip(4) !< The last command's fields.
   type(c_ptr)                        :: td
   integer(c_long_long)               :: ti
   integer(int32)                     :: vo, io, ec, cb
   integer(int32)                     :: k   !< Counter.

   if (c%n < 2_int32) return
   clip = c%clip(:, c%n)
   td = c%tex_data(c%n)
   ti = c%tex_id(c%n)
   vo = c%vtx_offset(c%n)
   io = c%idx_offset(c%n)
   ec = c%count(c%n)
   cb = c%callback(c%n)
   do k = c%n, 2_int32, -1_int32
      c%clip(:, k) = c%clip(:, k - 1_int32)
      c%tex_data(k) = c%tex_data(k - 1_int32)
      c%tex_id(k) = c%tex_id(k - 1_int32)
      c%vtx_offset(k) = c%vtx_offset(k - 1_int32)
      c%idx_offset(k) = c%idx_offset(k - 1_int32)
      c%count(k) = c%count(k - 1_int32)
      c%callback(k) = c%callback(k - 1_int32)
   enddo
   c%clip(:, 1) = clip
   c%tex_data(1) = td
   c%tex_id(1) = ti
   c%vtx_offset(1) = vo
   c%idx_offset(1) = io
   c%count(1) = ec
   c%callback(1) = cb
   endsubroutine cmd_last_to_front

   pure function color_u32_mul(col, alpha_mul) result(r)
   !< `GetColorU32(ImU32 col, alpha_mul)` with the style's alpha folded in `alpha_mul`: the alpha byte scaled
   !< (truncated) unless the factor is 1 or more.
   integer(c_int32_t), intent(in) :: col       !< Colour.
   real(c_float),      intent(in) :: alpha_mul !< Alpha factor (style alpha times the caller's).
   integer(c_int32_t)             :: r         !< Colour.
   integer(int64)                 :: a         !< Alpha byte.

   r = col
   if (alpha_mul >= 1.0_c_float) return
   a = iand(ishft(iand(int(col, int64), 4294967295_int64), -24), 255_int64)
   a = int(real(a, c_float) * alpha_mul, int64)
   r = pack_u32(ior(iand(int(col, int64), 16777215_int64), ishft(a, 24_int32)))
   endfunction color_u32_mul

   function ui_texture_of(tex_data, tex_id, tex) result(found)
   !< The pixels of a command's texture (figure_render's `texture_lookup`): one of the core's atlas' textures, referenced
   !< by its record's address (`atlas_texture_from_ref`; a texture replaced in the frame is still there).
   type(c_ptr),          intent(in)  :: tex_data !< The texture's record's address, or null.
   integer(c_long_long), intent(in)  :: tex_id   !< A user texture's id (none known here).
   type(render_texture), intent(out) :: tex      !< Its pixels.
   logical                           :: found    !< It has pixels.

   found = .false.
   if (tex_id /= 0_c_long_long) return
   found = atlas_texture_from_ref(tex_data, tex)
   endfunction ui_texture_of

   ! frames

   subroutine ui_render_frame(ctx, x0, y0, x1, y1, fill_col, borders, rounding)
   !< `RenderFrame(p_min, p_max, fill_col, borders, rounding)`: a filled rectangle, its border (`FrameBorderSize`, with
   !< its shadow one pixel down and right) if asked.
   type(ui_context),   intent(inout) :: ctx      !< Context.
   real(c_float),      intent(in)    :: x0, y0   !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: x1, y1   !< Lower-right corner [pixels].
   integer(c_int32_t), intent(in)    :: fill_col !< Fill colour.
   logical,            intent(in)    :: borders  !< With the border.
   real(c_float),      intent(in)    :: rounding !< Corners' radius [pixels].
   integer(c_int32_t)                :: cs, cb   !< Shadow, border colours.
   real(c_float)                     :: bs       !< Border size.
   integer(int32)                    :: lw       !< Window drawn into.

   lw = ctx%windows(ctx%current_window)%dl_window
   bs = ctx%style%frame_border_size
   associate(l => ctx%windows(lw)%draw_list)
   call ui_dl_add_rect_filled(l, x0, y0, x1, y1, fill_col, rounding, 0_c_int)
   if (borders .and. bs > 0.0_c_float) then ! the colours read only when drawn, as Dear ImGui's
      cs = ui_color_u32(ctx, ImGuiCol_BorderShadow)
      cb = ui_color_u32(ctx, ImGuiCol_Border)
      call ui_dl_add_rect(l, x0 + 1.0_c_float, y0 + 1.0_c_float, x1 + 1.0_c_float, y1 + 1.0_c_float, cs, rounding, bs, 0_c_int)
      call ui_dl_add_rect(l, x0, y0, x1, y1, cb, rounding, bs, 0_c_int)
   endif
   endassociate
   endsubroutine ui_render_frame

   subroutine ui_render_frame_border(ctx, x0, y0, x1, y1, rounding)
   !< `RenderFrameBorder(p_min, p_max, rounding)`: the frame's border alone.
   type(ui_context), intent(inout) :: ctx      !< Context.
   real(c_float),    intent(in)    :: x0, y0   !< Upper-left corner [pixels].
   real(c_float),    intent(in)    :: x1, y1   !< Lower-right corner [pixels].
   real(c_float),    intent(in)    :: rounding !< Corners' radius [pixels].
   integer(c_int32_t)              :: cs, cb   !< Shadow, border colours.
   real(c_float)                   :: bs       !< Border size.
   integer(int32)                  :: lw       !< Window drawn into.

   lw = ctx%windows(ctx%current_window)%dl_window
   bs = ctx%style%frame_border_size
   if (bs <= 0.0_c_float) return
   cs = ui_color_u32(ctx, ImGuiCol_BorderShadow)
   cb = ui_color_u32(ctx, ImGuiCol_Border)
   associate(l => ctx%windows(lw)%draw_list)
   call ui_dl_add_rect(l, x0 + 1.0_c_float, y0 + 1.0_c_float, x1 + 1.0_c_float, y1 + 1.0_c_float, cs, rounding, bs, 0_c_int)
   call ui_dl_add_rect(l, x0, y0, x1, y1, cb, rounding, bs, 0_c_int)
   endassociate
   endsubroutine ui_render_frame_border

   ! texts

   subroutine add_text(ctx, lw, x, y, col, text, wrap_width, fine_clip)
   !< `ImDrawList::AddText(font, size, pos, col, text, end, wrap_width, cpu_fine_clip)` with the context's font and
   !< size into window `lw`'s list (nothing without a font), the indices counted in its command.
   type(ui_context),   intent(inout)        :: ctx          !< Context.
   integer(int32),     intent(in)           :: lw           !< Window whose list is drawn into.
   real(c_float),      intent(in)           :: x, y         !< Position [pixels].
   integer(c_int32_t), intent(in)           :: col          !< Colour.
   character(len=*),   intent(in)           :: text         !< Text.
   real(c_float),      intent(in)           :: wrap_width   !< Wrap width [pixels] (0: none).
   real(c_float),      intent(in), optional :: fine_clip(4) !< CPU fine clip rectangle.
   integer(int32)                           :: nb, ni       !< Batches, indices before.
   integer(int32)                           :: tr, nr, k    !< Texture at the reservation, passes drawn again, counter.
   integer(int32)                           :: rt(ATLAS_MAX_TEXTURES) !< The texture after each pass drawn again.

   if (ctx%font <= 0_int32) return
   associate(l => ctx%windows(lw)%draw_list)
   nb = l%dl%nbatch
   ni = l%dl%nidx
   if (present(fine_clip)) then
      call text_add(ctx%atlas, l%dl, ctx%font, ctx%font_size, x, y, col, text, l%hdr_clip, wrap_width, fine_clip, &
                    tex_at_reserve=tr, restart_tex=rt, n_restart=nr)
   else ! text_add without a fine clip rectangle, its checks written out (one call a text fewer)
      tr = -1_int32
      nr = 0_int32
      if (iand(ishft(iand(int(col, int64), 4294967295_int64), -24), 255_int64) /= 0_int64 .and. len(text) > 0) then
         if (text(1:1) /= achar(0)) call text_render(ctx%atlas, l%dl, ctx%font, ctx%font_size, x, y, col, l%hdr_clip, &
                                                     text, wrap_width, 0_c_int, tr, rt, nr)
      endif
   endif
   endassociate
   ! the atlas' texture replaced by the text's glyphs: the lists moved as Dear ImGui moves them, this list's new
   ! commands starting before the text: once before its room was reserved (any glyph loading), then once per pass
   ! drawn again (`RenderText`'s retry: the command its texture change opened dropped, a new one added)
   if (tr > 0_int32) call ui_atlas_retarget(ctx, tr, lw, ni)
   do k = 1_int32, min(nr, ATLAS_MAX_TEXTURES)
      call ui_atlas_retarget(ctx, rt(k), lw, ni, restart=.true.)
   enddo
   associate(l => ctx%windows(lw)%draw_list)
   call ui_dl_prim_done(l, nb, ni)
   endassociate
   if (ctx%atlas%tex_version /= ctx%atlas_version) call ui_atlas_sync(ctx) ! ui_sync_atlas's test first: no call a text
   endsubroutine add_text

   subroutine ui_render_text(ctx, x, y, text, hide_text_after_hash)
   !< `RenderText(pos, text, NULL, hide_text_after_hash)`: the text (cut at `##` if asked) in the `Text` colour.
   type(ui_context), intent(inout)        :: ctx                  !< Context.
   real(c_float),    intent(in)           :: x, y                 !< Position [pixels].
   character(len=*), intent(in)           :: text                 !< Text.
   logical,          intent(in), optional :: hide_text_after_hash !< Cut at `##` (default true).
   integer(int32)                         :: n                    !< Bytes shown.
   logical                                :: hide                 !< Cut at `##`.

   hide = .true.
   if (present(hide_text_after_hash)) hide = hide_text_after_hash
   n = len(text, kind=int32)
   if (hide) n = ui_find_rendered_text_end(text)
   if (n <= 0_int32) return
   call add_text(ctx, ctx%windows(ctx%current_window)%dl_window, x, y, ui_color_u32(ctx, ImGuiCol_Text), text(1:n), &
                 0.0_c_float)
   endsubroutine ui_render_text

   subroutine ui_add_text(ctx, x, y, col, text, size, fine_clip)
   !< `GetWindowDrawList()->AddText(GetFont(), size, pos, col, text, NULL, 0, cpu_fine_clip_rect)`: the whole text in a
   !< colour, at a font size (default: the context's), into the current window's list, clipped exactly to `fine_clip`
   !< when given (nothing without a font, for a transparent colour or an empty text).
   type(ui_context),   intent(inout)        :: ctx          !< Context.
   real(c_float),      intent(in)           :: x, y         !< Position [pixels].
   integer(c_int32_t), intent(in)           :: col          !< Colour (packed `ImU32`).
   character(len=*),   intent(in)           :: text         !< Text.
   real(c_float),      intent(in), optional :: size         !< Font size [pixels].
   real(c_float),      intent(in), optional :: fine_clip(4) !< CPU fine clip rectangle x0, y0, x1, y1 [pixels].
   real(c_float)                            :: kept         !< The context's font size kept.

   if (len(text) == 0) return
   kept = ctx%font_size
   if (present(size)) ctx%font_size = size
   if (present(fine_clip)) then
      call add_text(ctx, ctx%windows(ctx%current_window)%dl_window, x, y, col, text, 0.0_c_float, fine_clip)
   else
      call add_text(ctx, ctx%windows(ctx%current_window)%dl_window, x, y, col, text, 0.0_c_float)
   endif
   ctx%font_size = kept
   endsubroutine ui_add_text

   subroutine ui_render_text_wrapped(ctx, x, y, text, wrap_width)
   !< `RenderTextWrapped(pos, text, NULL, wrap_width)`: the whole text, wrapped at `wrap_width` (0: not wrapped).
   type(ui_context), intent(inout) :: ctx        !< Context.
   real(c_float),    intent(in)    :: x, y       !< Position [pixels].
   character(len=*), intent(in)    :: text       !< Text.
   real(c_float),    intent(in)    :: wrap_width !< Wrap width [pixels].

   if (len(text) == 0) return
   call add_text(ctx, ctx%windows(ctx%current_window)%dl_window, x, y, ui_color_u32(ctx, ImGuiCol_Text), text, wrap_width)
   endsubroutine ui_render_text_wrapped

   subroutine ui_render_text_clipped_ex(ctx, lw, pmin, pmax, text, text_size_known, align, clip)
   !< `RenderTextClippedEx(draw_list, pos_min, pos_max, text, end, text_size_if_known, align, clip_rect)`: the text
   !< aligned in (pos_min, pos_max), clipped on the CPU to `clip` (default: pos_min to pos_max) when it reaches out.
   type(ui_context), intent(inout)        :: ctx                !< Context.
   integer(int32),   intent(in)           :: lw                 !< Window whose list is drawn into.
   real(c_float),    intent(in)           :: pmin(2)            !< Layout rectangle's upper-left corner [pixels].
   real(c_float),    intent(in)           :: pmax(2)            !< ... lower-right corner.
   character(len=*), intent(in)           :: text               !< Text shown (already cut).
   real(c_float),    intent(in), optional :: text_size_known(2) !< Its size, if known.
   real(c_float),    intent(in), optional :: align(2)           !< Alignment (default 0, 0).
   real(c_float),    intent(in), optional :: clip(4)            !< Clip rectangle.
   real(c_float)                          :: pos(2), ts(2), cmin(2), cmax(2), al(2), fine(4) !< Geometry.
   logical                                :: need               !< Clipped.
   integer(c_int32_t)                     :: col                !< Colour.

   pos = pmin
   if (present(text_size_known)) then
      ts = text_size_known
   else
      ts = ui_calc_text_size(ctx, text, wrap_width=0.0_c_float)
   endif
   if (present(clip)) then
      cmin = clip(1:2)
      cmax = clip(3:4)
   else
      cmin = pmin
      cmax = pmax
   endif
   need = pos(1) + ts(1) >= cmax(1) .or. pos(2) + ts(2) >= cmax(2)
   if (present(clip)) need = need .or. pos(1) < cmin(1) .or. pos(2) < cmin(2)
   al = 0.0_c_float
   if (present(align)) al = align
   if (al(1) > 0.0_c_float) pos(1) = im_max(pos(1), pos(1) + (pmax(1) - pos(1) - ts(1)) * al(1))
   if (al(2) > 0.0_c_float) pos(2) = im_max(pos(2), pos(2) + (pmax(2) - pos(2) - ts(2)) * al(2))
   col = ui_color_u32(ctx, ImGuiCol_Text)
   if (need) then
      fine = [cmin(1), cmin(2), cmax(1), cmax(2)]
      call add_text(ctx, lw, pos(1), pos(2), col, text, 0.0_c_float, fine)
   else
      call add_text(ctx, lw, pos(1), pos(2), col, text, 0.0_c_float)
   endif
   endsubroutine ui_render_text_clipped_ex

   subroutine ui_render_text_clipped(ctx, pmin, pmax, text, text_size_known, align, clip)
   !< `RenderTextClipped(pos_min, pos_max, text, NULL, text_size_if_known, align, clip_rect)`: cut at `##`, nothing for
   !< an empty text, drawn into the current window's list.
   type(ui_context), intent(inout)        :: ctx                !< Context.
   real(c_float),    intent(in)           :: pmin(2)            !< Layout rectangle's upper-left corner [pixels].
   real(c_float),    intent(in)           :: pmax(2)            !< ... lower-right corner.
   character(len=*), intent(in)           :: text               !< Text.
   real(c_float),    intent(in), optional :: text_size_known(2) !< Its size, if known.
   real(c_float),    intent(in), optional :: align(2)           !< Alignment (default 0, 0).
   real(c_float),    intent(in), optional :: clip(4)            !< Clip rectangle.
   integer(int32)                         :: n                  !< Bytes shown.

   n = ui_find_rendered_text_end(text)
   if (n == 0_int32) return
   call ui_render_text_clipped_ex(ctx, ctx%windows(ctx%current_window)%dl_window, pmin, pmax, text(1:n), &
                                  text_size_known, align, clip)
   endsubroutine ui_render_text_clipped

   subroutine ui_render_text_ellipsis(ctx, pmin, pmax, ellipsis_max_x, text, text_size_known)
   !< `RenderTextEllipsis(draw_list, pos_min, pos_max, ellipsis_max_x, text, text_end_full, text_size_if_known)`: the
   !< text clipped to (pos_min, pos_max) and, when it does not fit, cut where an ellipsis (the font's) fits before
   !< `max(pos_max.x, ellipsis_max_x)` and the ellipsis drawn after it; into the current window's list.
   type(ui_context), intent(inout)        :: ctx                !< Context.
   real(c_float),    intent(in)           :: pmin(2)            !< Layout rectangle's upper-left corner [pixels].
   real(c_float),    intent(in)           :: pmax(2)            !< ... lower-right corner.
   real(c_float),    intent(in)           :: ellipsis_max_x     !< Rightmost end of the ellipsis [pixels].
   character(len=*), intent(in)           :: text               !< Text (already cut at `##`).
   real(c_float),    intent(in), optional :: text_size_known(2) !< Its size, if known.
   real(c_float)                          :: ts(2), cs(2), ew, avail, fine(4), ex, ey, fscale !< Geometry.
   integer(int32)                         :: lw, bk, rem        !< List's window, bake, first byte not drawn.

   lw = ctx%windows(ctx%current_window)%dl_window
   if (present(text_size_known)) then
      ts = text_size_known
   else
      ts = ui_calc_text_size(ctx, text, wrap_width=0.0_c_float)
   endif
   if (ts(1) > pmax(1) - pmin(1) .and. ctx%font > 0_int32) then
      bk = atlas_baked(ctx%atlas, ctx%font, ctx%font_size)
      fscale = ctx%font_size / ctx%atlas%baked(bk)%size
      ew = atlas_char_advance(ctx%atlas, bk, ctx%atlas%font(ctx%font)%ellipsis_char) * fscale
      avail = im_max((im_max(pmax(1), ellipsis_max_x) - ew) - pmin(1), 1.0_c_float)
      cs = text_size(ctx%atlas, ctx%font, ctx%font_size, avail, 0.0_c_float, text, rem)
      call ui_sync_atlas(ctx)
      call ui_render_text_clipped_ex(ctx, lw, pmin, pmax, text(1:rem - 1_int32), ts)
      fine = [pmin(1), pmin(2), pmax(1), pmax(2)]
      ex = im_trunc(pmin(1) + cs(1))
      ey = im_trunc(pmin(2))
      call ui_render_char(ctx, lw, ctx%font_size, ex, ey, ui_color_u32(ctx, ImGuiCol_Text), &
                          ctx%atlas%font(ctx%font)%ellipsis_char, fine)
   else
      call ui_render_text_clipped_ex(ctx, lw, pmin, pmax, text, ts)
   endif
   endsubroutine ui_render_text_ellipsis

   subroutine ui_render_char(ctx, lw, size, x_in, y_in, col, c, fine_clip)
   !< `ImFont::RenderChar(draw_list, size, pos, col, c, cpu_fine_clip)`: one glyph of the context's font, culled
   !< horizontally and clipped exactly by `fine_clip` if given; nothing for an invisible glyph.
   type(ui_context),   intent(inout)        :: ctx          !< Context.
   integer(int32),     intent(in)           :: lw           !< Window whose list is drawn into.
   real(c_float),      intent(in)           :: size         !< Font size [pixels].
   real(c_float),      intent(in)           :: x_in, y_in   !< Position [pixels].
   integer(c_int32_t), intent(in)           :: col          !< Colour.
   integer(int32),     intent(in)           :: c            !< Code point.
   real(c_float),      intent(in), optional :: fine_clip(4) !< CPU fine clip rectangle.
   integer(int32)                           :: bk, g        !< Bake, glyph.
   real(c_float)                            :: scale, x, y, x1, x2, y1, y2, u1, v1, u2, v2 !< Geometry.

   if (ctx%font <= 0_int32) return
   bk = atlas_baked(ctx%atlas, ctx%font, size)
   g = atlas_find_glyph(ctx%atlas, bk, c)
   call ui_sync_atlas(ctx)
   if (g <= 0_int32) return
   if (.not. ctx%atlas%baked(bk)%g_visible(g)) return
   scale = 1.0_c_float
   if (size >= 0.0_c_float) scale = size / ctx%atlas%baked(bk)%size
   x = x_in
   y = y_in
   if (iand(ctx%windows(lw)%draw_list%flags, TEXT_NO_PIXEL_SNAP) == 0_c_int) then
      x = im_trunc(x)
      y = im_trunc(y)
   endif
   associate(bb => ctx%atlas%baked(bk))
   x1 = x + bb%g_box(1, g) * scale
   x2 = x + bb%g_box(3, g) * scale
   if (present(fine_clip)) then
      if (x1 > fine_clip(3) .or. x2 < fine_clip(1)) return
   endif
   y1 = y + bb%g_box(2, g) * scale
   y2 = y + bb%g_box(4, g) * scale
   u1 = bb%g_uv(1, g)
   v1 = bb%g_uv(2, g)
   u2 = bb%g_uv(3, g)
   v2 = bb%g_uv(4, g)
   endassociate
   if (present(fine_clip)) then
      if (x1 < fine_clip(1)) then
         u1 = u1 + (1.0_c_float - (x2 - fine_clip(1)) / (x2 - x1)) * (u2 - u1)
         x1 = fine_clip(1)
      endif
      if (y1 < fine_clip(2)) then
         v1 = v1 + (1.0_c_float - (y2 - fine_clip(2)) / (y2 - y1)) * (v2 - v1)
         y1 = fine_clip(2)
      endif
      if (x2 > fine_clip(3)) then
         u2 = u1 + ((fine_clip(3) - x1) / (x2 - x1)) * (u2 - u1)
         x2 = fine_clip(3)
      endif
      if (y2 > fine_clip(4)) then
         v2 = v1 + ((fine_clip(4) - y1) / (y2 - y1)) * (v2 - v1)
         y2 = fine_clip(4)
      endif
      if (y1 >= y2) return
   endif
   call ui_dl_prim_rect_uv(ctx%windows(lw)%draw_list, x1, y1, x2, y2, u1, v1, u2, v2, col)
   endsubroutine ui_render_char

   subroutine ui_render_chars(ctx, lw, size, n, x, y, col, cp)
   !< n glyphs of one row at y, in order, each `ui_render_char(ctx, lw, size, x(k), y, col(k), cp(k))` (no fine clip),
   !< to the bit: the bake is looked up again only after a glyph was loaded (`atlas_baked` hits its cache, changing
   !< nothing, until then), a glyph already loaded is read from the bake's lookup without a call, the atlas synced after
   !< a load as `ui_render_char` does. A run of glyphs already loaded whose quads the open vertex batch holds whole is
   !< written in one reservation by a loop free of calls (`put_char_run`), the room left given back: the vertices,
   !< indices and command of one reservation a glyph (no batch wraps within the run).
   type(ui_context),   intent(inout) :: ctx    !< Context.
   integer(int32),     intent(in)    :: lw     !< Window whose list is drawn into.
   real(c_float),      intent(in)    :: size   !< Font size [pixels].
   integer(int32),     intent(in)    :: n      !< Glyphs.
   real(c_float),      intent(in)    :: x(*)   !< Their x [pixels].
   real(c_float),      intent(in)    :: y      !< The row's y [pixels].
   integer(c_int32_t), intent(in)    :: col(*) !< Their colours.
   integer(int32),     intent(in)    :: cp(*)  !< Their code points.
   integer(int32)                    :: k, bk, g, c !< Glyph, bake, its glyph, code point.
   integer(int32)                    :: m, j, nb, ni, b, nq !< Run, counter, batches and indices before, room, quads.
   logical                           :: have_bk, snap !< The bake known; pixel snapping.
   real(c_float)                     :: scale, xs, ys, x1, x2, y1, y2 !< Geometry.

   if (ctx%font <= 0_int32) return
   snap = iand(ctx%windows(lw)%draw_list%flags, TEXT_NO_PIXEL_SNAP) == 0_c_int
   ys = y
   if (snap) ys = im_trunc(y)
   have_bk = .false.
   bk = 0_int32
   scale = 1.0_c_float
   k = 1_int32
   do while (k <= n)
      c = cp(k)
      if (.not. have_bk) then
         bk = atlas_baked(ctx%atlas, ctx%font, size)
         have_bk = .true.
         scale = 1.0_c_float
         if (size >= 0.0_c_float) scale = size / ctx%atlas%baked(bk)%size
      endif
      if (ctx%atlas%tex_version == ctx%atlas_version .and. ctx%atlas%baked(bk)%n_index > 0_int32 .and. &
          ctx%atlas%baked(bk)%glyph_cap > 0_int32) then
         associate(bf => ctx%atlas%baked(bk))
         m = 0_int32 ! the run: glyphs already loaded (or known missing: the fallback) from k on
         do j = k, n
            if (cp(j) < 0_int32 .or. cp(j) >= bf%n_index) exit
            if (bf%index_lookup(cp(j)) == GLYPH_UNUSED) exit
            m = m + 1_int32
         enddo
         endassociate
         if (m > 0_int32) then
            associate(l => ctx%windows(lw)%draw_list)
            nb = l%dl%nbatch
            if (nb > 0_int32) then
               if (dl_vtx_current(l%dl) + 4_int32 * m <= DL_BATCH_VERTICES) then ! no wrap within the run
                  ni = l%dl%nidx
                  call dl_reserve(l%dl, 4_int32 * m, 6_int32 * m, b)
                  call put_char_run(m, x(k), ys, col(k), cp(k), snap, ctx%atlas%baked(bk)%index_lookup, &
                                    ctx%atlas%baked(bk)%fallback_glyph, ctx%atlas%baked(bk)%g_visible,    &
                                    ctx%atlas%baked(bk)%g_box, ctx%atlas%baked(bk)%g_uv, scale, l%dl%vtx,  &
                                    l%dl%nvtx - 4_int32 * m + 1_int32, l%dl%idx, ni + 1_int32, b, nq)
                  call dl_unreserve(l%dl, 4_int32 * (m - nq), 6_int32 * (m - nq), ni + 1_int32) ! from the run on
                  call ui_dl_prim_done(l, nb, ni)
                  k = k + m
                  cycle
               endif
            endif
            endassociate
         endif
      endif
      ! one glyph
      g = GLYPH_UNUSED
      if (ctx%atlas%tex_version == ctx%atlas_version .and. c >= 0_int32) then
         if (c < ctx%atlas%baked(bk)%n_index) g = ctx%atlas%baked(bk)%index_lookup(c)
      endif
      if (g == GLYPH_NOT_FOUND) then ! atlas_find_glyph's fallback
         g = ctx%atlas%baked(bk)%fallback_glyph
      elseif (g == GLYPH_UNUSED) then ! ui_render_char's way: maybe a load, then the sync
         g = atlas_find_glyph(ctx%atlas, bk, c)
         call ui_sync_atlas(ctx)
         have_bk = .false.
         scale = 1.0_c_float
         if (size >= 0.0_c_float) scale = size / ctx%atlas%baked(bk)%size
      endif
      k = k + 1_int32
      if (g <= 0_int32) cycle
      if (.not. ctx%atlas%baked(bk)%g_visible(g)) cycle
      xs = x(k - 1_int32)
      if (snap) xs = im_trunc(xs)
      x1 = xs + ctx%atlas%baked(bk)%g_box(1, g) * scale
      x2 = xs + ctx%atlas%baked(bk)%g_box(3, g) * scale
      y1 = ys + ctx%atlas%baked(bk)%g_box(2, g) * scale
      y2 = ys + ctx%atlas%baked(bk)%g_box(4, g) * scale
      call ui_dl_prim_rect_uv(ctx%windows(lw)%draw_list, x1, y1, x2, y2, ctx%atlas%baked(bk)%g_uv(1, g), &
                              ctx%atlas%baked(bk)%g_uv(2, g), ctx%atlas%baked(bk)%g_uv(3, g),         &
                              ctx%atlas%baked(bk)%g_uv(4, g), col(k - 1_int32))
   enddo
   endsubroutine ui_render_chars

   pure subroutine put_char_run(m, x, y, col, cp, snap, lk, fallback, vis, box, uv, scale, vtx, iv, idx, ii, b, nq)
   !< `ui_render_chars`' run of m glyphs already loaded: each visible one's quad (`PrimRectUV`) written into the room
   !< reserved from vertex iv and index ii on (b the first vertex in its batch), in order, over plain arrays and locals
   !< with no call; nq quads written.
   integer(int32),     intent(in)    :: m         !< Glyphs.
   real(c_float),      intent(in)    :: x(m)      !< Their x [pixels].
   real(c_float),      intent(in)    :: y         !< The row's y, snapped if asked [pixels].
   integer(c_int32_t), intent(in)    :: col(m)    !< Their colours.
   integer(int32),     intent(in)    :: cp(m)     !< Their code points (each indexed, its lookup set).
   logical,            intent(in)    :: snap      !< Pixel snapping.
   integer(int32),     intent(in)    :: lk(0:*)   !< The bake's glyphs by code point.
   integer(int32),     intent(in)    :: fallback  !< Its fallback glyph.
   logical,            intent(in)    :: vis(*)    !< Its glyphs' visibility.
   real(c_float),      intent(in)    :: box(4, *) !< ... boxes.
   real(c_float),      intent(in)    :: uv(4, *)  !< ... texture coordinates.
   real(c_float),      intent(in)    :: scale     !< Scale.
   type(draw_vert),    intent(inout) :: vtx(*)    !< The list's vertices.
   integer(int32),     intent(in)    :: iv        !< The room's first vertex.
   integer(c_int),     intent(inout) :: idx(*)    !< The list's indices.
   integer(int32),     intent(in)    :: ii        !< The room's first index.
   integer(int32),     intent(in)    :: b         !< The room's first vertex in its batch.
   integer(int32),     intent(out)   :: nq        !< Quads written.
   integer(int32)                    :: j, g, jv, ji, bb !< Glyph, its glyph, places, vertex.
   real(c_float)                     :: xs, x1, x2, y1, y2 !< Geometry.
   real(c_float)                     :: yy, sc    !< y and scale (locals: not read again after each vertex's store).

   yy = y
   sc = scale
   nq = 0_int32
   jv = iv
   ji = ii
   bb = b
   do j = 1_int32, m
      g = lk(cp(j))
      if (g == GLYPH_NOT_FOUND) g = fallback
      if (g <= 0_int32) cycle
      if (.not. vis(g)) cycle
      xs = x(j)
      if (snap) xs = real(int(xs, int32), c_float) ! im_trunc
      x1 = xs + box(1, g) * sc
      x2 = xs + box(3, g) * sc
      y1 = yy + box(2, g) * sc
      y2 = yy + box(4, g) * sc
      idx(ji) = int(bb, c_int)
      idx(ji + 1_int32) = int(bb + 1_int32, c_int)
      idx(ji + 2_int32) = int(bb + 2_int32, c_int)
      idx(ji + 3_int32) = int(bb, c_int)
      idx(ji + 4_int32) = int(bb + 2_int32, c_int)
      idx(ji + 5_int32) = int(bb + 3_int32, c_int)
      vtx(jv)%x = x1
      vtx(jv)%y = y1
      vtx(jv)%u = uv(1, g)
      vtx(jv)%v = uv(2, g)
      vtx(jv)%col = col(j)
      vtx(jv + 1_int32)%x = x2
      vtx(jv + 1_int32)%y = y1
      vtx(jv + 1_int32)%u = uv(3, g)
      vtx(jv + 1_int32)%v = uv(2, g)
      vtx(jv + 1_int32)%col = col(j)
      vtx(jv + 2_int32)%x = x2
      vtx(jv + 2_int32)%y = y2
      vtx(jv + 2_int32)%u = uv(3, g)
      vtx(jv + 2_int32)%v = uv(4, g)
      vtx(jv + 2_int32)%col = col(j)
      vtx(jv + 3_int32)%x = x1
      vtx(jv + 3_int32)%y = y2
      vtx(jv + 3_int32)%u = uv(1, g)
      vtx(jv + 3_int32)%v = uv(4, g)
      vtx(jv + 3_int32)%col = col(j)
      jv = jv + 4_int32
      ji = ji + 6_int32
      bb = bb + 4_int32
      nq = nq + 1_int32
   enddo
   endsubroutine put_char_run

   ! symbols

   subroutine ui_render_arrow(ctx, x, y, col, dir, scale)
   !< `RenderArrow(window->DrawList, pos, col, dir, scale)` (`RenderArrowEx`): an arrow a font size wide pointing
   !< `dir` (`ImGuiDir_Left` to `_Down`), filled or stroked as the style's `SymbolArrowThicknessFactor` says.
   type(ui_context),   intent(inout)        :: ctx    !< Context.
   real(c_float),      intent(in)           :: x, y   !< Upper-left corner [pixels].
   integer(c_int32_t), intent(in)           :: col    !< Colour.
   integer(int32),     intent(in)           :: dir    !< Direction (`ImGuiDir`).
   real(c_float),      intent(in), optional :: scale  !< Scale (default 1).
   real(c_float)                            :: sc, ca, sa, r, th, bias, cx, cy, ah, aw, cs, ath !< Geometry.
   real(c_float)                            :: px(3), py(3) !< Points.
   integer(int32)                           :: lw, k  !< Window drawn into, point.
   logical                                  :: fill   !< Filled.

   sc = 1.0_c_float
   if (present(scale)) sc = scale
   lw = ctx%windows(ctx%current_window)%dl_window
   ca = DIR_COS_SIN(1, dir)
   sa = DIR_COS_SIN(2, dir)
   ath = ctx%style%symbol_arrow_thickness_factor
   fill = ath <= 0.0_c_float
   r = ctx%font_size * 0.50_c_float * sc
   th = 0.0_c_float
   if (.not. fill) th = real(int(im_clamp(r * ath, 1.0_c_float, r * 0.5_c_float) + 0.5_c_float, int32), c_float)
   if (fill) then
      bias = r * 0.05_c_float
   else
      bias = th * 0.8_c_float * 0.7071_c_float
   endif
   cx = x + r + bias * ca
   cy = y + r + bias * sa
   ah = ctx%style%symbol_arrow_size_factor(2) * r
   aw = ctx%style%symbol_arrow_size_factor(1) * r
   px(1) = cx - ah * ca - aw * (-sa)
   py(1) = cy - ah * sa - aw * ca
   px(2) = cx + ah * ca
   py(2) = cy + ah * sa
   px(3) = cx - ah * ca + aw * (-sa)
   py(3) = cy - ah * sa + aw * ca
   cs = ca * sa
   if (fill .and. cs >= -FLT_EPSILON .and. cs <= FLT_EPSILON) then
      do k = 1_int32, 3_int32
         px(k) = round_signed(px(k))
         py(k) = round_signed(py(k))
      enddo
   endif
   if (fill) then
      call ui_dl_add_convex_poly_filled(ctx%windows(lw)%draw_list, px, py, col, 0_c_int)
   else
      call ui_dl_add_polyline(ctx%windows(lw)%draw_list, px, py, col, th, ior(ImDrawFlags_StrokeInside, ImDrawFlags_AALineEnds))
   endif
   endsubroutine ui_render_arrow

   elemental function round_signed(f) result(r)
   !< `ImRoundSigned`.
   real(c_float), intent(in) :: f !< Value.
   real(c_float)             :: r !< Rounded half away from zero.

   if (f >= 0.0_c_float) then
      r = real(int(f + 0.5_c_float, int32), c_float)
   else
      r = real(int(f - 0.5_c_float, int32), c_float)
   endif
   endfunction round_signed

   subroutine ui_render_bullet(ctx, x, y, col)
   !< `RenderBullet(window->DrawList, pos, col)`: a disc of a fifth of the font size centred at (x, y).
   type(ui_context),   intent(inout) :: ctx  !< Context.
   real(c_float),      intent(in)    :: x, y !< Centre [pixels].
   integer(c_int32_t), intent(in)    :: col  !< Colour.
   integer(int32)                    :: lw   !< Window drawn into.
   integer(int32)                    :: ns   !< Segments.

   lw = ctx%windows(ctx%current_window)%dl_window
   if (ctx%font_size < 22.0_c_float) then
      ns = 8_int32
   elseif (ctx%font_size < 40.0_c_float) then
      ns = 12_int32
   else
      ns = 0_int32
   endif
   call ui_dl_add_circle_filled(ctx%windows(lw)%draw_list, x, y, ctx%font_size * 0.20_c_float, col, ns)
   endsubroutine ui_render_bullet

   subroutine ui_render_check_mark(ctx, x_in, y_in, col, sz_in)
   !< `RenderCheckMark(window->DrawList, pos, col, sz)`: a check mark stroked in a square of side `sz`.
   type(ui_context),   intent(inout) :: ctx        !< Context.
   real(c_float),      intent(in)    :: x_in, y_in !< Upper-left corner [pixels].
   integer(c_int32_t), intent(in)    :: col        !< Colour.
   real(c_float),      intent(in)    :: sz_in      !< Side [pixels].
   real(c_float)                     :: th, sz, x, y, third, bx, by !< Geometry.
   integer(int32)                    :: lw         !< Window drawn into.

   lw = ctx%windows(ctx%current_window)%dl_window
   th = im_max(sz_in / 5.0_c_float, 1.0_c_float)
   sz = sz_in - th * 0.5_c_float
   x = x_in + th * 0.25_c_float
   y = y_in + th * 0.25_c_float
   third = sz / 3.0_c_float
   bx = x + third
   by = y + sz - third * 0.5_c_float
   associate(l => ctx%windows(lw)%draw_list)
   call ui_dl_path_line_to(l, bx - third, by - third)
   call ui_dl_path_line_to(l, bx, by)
   call ui_dl_path_line_to(l, bx + third * 2.0_c_float, by - third * 2.0_c_float)
   call ui_dl_path_stroke(l, col, th, ImDrawFlags_AALineEnds)
   endassociate
   endsubroutine ui_render_check_mark

   subroutine ui_render_rect_filled_in_range_h(ctx, rect, col, fill_x0, fill_x1, rounding_in)
   !< `RenderRectFilledInRangeH(window->DrawList, rect, col, fill_x0, fill_x1, rounding)`: the part of a rounded
   !< rectangle between two abscissae filled (progress bars).
   type(ui_context),   intent(inout) :: ctx         !< Context.
   real(c_float),      intent(in)    :: rect(4)     !< Rectangle x0, y0, x1, y1 [pixels].
   integer(c_int32_t), intent(in)    :: col         !< Colour.
   real(c_float),      intent(in)    :: fill_x0     !< Filled from [pixels].
   real(c_float),      intent(in)    :: fill_x1     !< Filled to [pixels].
   real(c_float),      intent(in)    :: rounding_in !< Corners' radius [pixels].
   real(c_float), parameter          :: HALF_PI = IM_PI * 0.5_c_float !< A quarter turn.
   real(c_float)                     :: p0(2), p1(2), rounding, inv, a0b, a0e, a1b, a1e, x0, x1 !< Geometry.
   integer(int32)                    :: lw          !< Window drawn into.

   if (fill_x0 > fill_x1) return
   lw = ctx%windows(ctx%current_window)%dl_window
   p0 = [fill_x0, rect(2)]
   p1 = [fill_x1, rect(4)]
   associate(l => ctx%windows(lw)%draw_list)
   if (rounding_in == 0.0_c_float) then
      call ui_dl_add_rect_filled(l, p0(1), p0(2), p1(1), p1(2), col, 0.0_c_float, 0_c_int)
   else
      rounding = im_clamp(im_min((rect(3) - rect(1)) * 0.5_c_float, (rect(4) - rect(2)) * 0.5_c_float) - 1.0_c_float, &
                          0.0_c_float, rounding_in)
      inv = 1.0_c_float / rounding
      a0b = acos01(1.0_c_float - (p0(1) - rect(1)) * inv)
      a0e = acos01(1.0_c_float - (p1(1) - rect(1)) * inv)
      x0 = im_max(p0(1), rect(1) + rounding)
      if (a0b == a0e) then
         call ui_dl_path_line_to(l, x0, p1(2))
         call ui_dl_path_line_to(l, x0, p0(2))
      elseif (a0b == 0.0_c_float .and. a0e == HALF_PI) then
         call ui_dl_path_arc_to_fast(l, x0, p1(2) - rounding, rounding, 3_int32, 6_int32)
         call ui_dl_path_arc_to_fast(l, x0, p0(2) + rounding, rounding, 6_int32, 9_int32)
      else
         call ui_dl_path_arc_to(l, x0, p1(2) - rounding, rounding, IM_PI - a0e, IM_PI - a0b, 0_int32)
         call ui_dl_path_arc_to(l, x0, p0(2) + rounding, rounding, IM_PI + a0b, IM_PI + a0e, 0_int32)
      endif
      if (p1(1) > rect(1) + rounding) then
         a1b = acos01(1.0_c_float - (rect(3) - p1(1)) * inv)
         a1e = acos01(1.0_c_float - (rect(3) - p0(1)) * inv)
         x1 = im_min(p1(1), rect(3) - rounding)
         if (a1b == a1e) then
            call ui_dl_path_line_to(l, x1, p0(2))
            call ui_dl_path_line_to(l, x1, p1(2))
         elseif (a1b == 0.0_c_float .and. a1e == HALF_PI) then
            call ui_dl_path_arc_to_fast(l, x1, p0(2) + rounding, rounding, 9_int32, 12_int32)
            call ui_dl_path_arc_to_fast(l, x1, p1(2) - rounding, rounding, 0_int32, 3_int32)
         else
            call ui_dl_path_arc_to(l, x1, p0(2) + rounding, rounding, -a1e, -a1b, 0_int32)
            call ui_dl_path_arc_to(l, x1, p1(2) - rounding, rounding, a1b, a1e, 0_int32)
         endif
      endif
      call ui_dl_path_fill_convex(l, col, ImDrawFlags_JoinMiter)
   endif
   endassociate
   endsubroutine ui_render_rect_filled_in_range_h

   pure function acos01(x) result(a)
   !< `ImAcos01`: `acosf` with its argument clamped to [0, 1].
   real(c_float), intent(in) :: x !< Cosine.
   real(c_float)             :: a !< Angle [radians].

   if (x <= 0.0_c_float) then
      a = IM_PI * 0.5_c_float
   elseif (x >= 1.0_c_float) then
      a = 0.0_c_float
   else
      a = c_acosf(x)
   endif
   endfunction acos01

   pure function alpha_blend_colors(col_a, col_b) result(col)
   !< `ImAlphaBlendColors(col_a, col_b)`: b over a by b's alpha (`ImLerp<int>` per channel), opaque.
   integer(c_int32_t), intent(in) :: col_a !< Below.
   integer(c_int32_t), intent(in) :: col_b !< Above.
   integer(c_int32_t)             :: col   !< Blend.
   integer(int64)                 :: a, b, v !< Unsigned values, result.
   integer(int32)                 :: k, ca, cb !< Channel, its values.
   real(c_float)                  :: t     !< Factor.

   a = iand(int(col_a, int64), 4294967295_int64)
   b = iand(int(col_b, int64), 4294967295_int64)
   t = real(iand(ishft(b, -24), 255_int64), c_float) / 255.0_c_float
   v = ishft(255_int64, 24)
   do k = 0_int32, 2_int32
      ca = int(iand(ishft(a, -8_int32 * k), 255_int64), int32)
      cb = int(iand(ishft(b, -8_int32 * k), 255_int64), int32)
      v = ior(v, ishft(int(int(real(ca, c_float) + real(cb - ca, c_float) * t, int32), int64), 8_int32 * k))
   enddo
   col = pack_u32(v)
   endfunction alpha_blend_colors

   subroutine ui_render_color_rect_with_alpha_checkerboard(ctx, pmin, pmax, col, alpha, grid_step, grid_off, rounding, &
                                                           flags_in)
   !< `RenderColorRectWithAlphaCheckerboard(window->DrawList, p_min, p_max, col, alpha, grid_step, grid_off, rounding,
   !< flags)`: a colour over a grey checkerboard when it is not opaque, else the colour alone.
   type(ui_context),   intent(inout) :: ctx         !< Context.
   real(c_float),      intent(in)    :: pmin(2)     !< Upper-left corner [pixels].
   real(c_float),      intent(in)    :: pmax(2)     !< Lower-right corner [pixels].
   integer(c_int32_t), intent(in)    :: col         !< Colour.
   real(c_float),      intent(in)    :: alpha       !< The cells' alpha, [0, 1].
   real(c_float),      intent(in)    :: grid_step   !< Cell size [pixels].
   real(c_float),      intent(in)    :: grid_off(2) !< Grid offset [pixels].
   real(c_float),      intent(in)    :: rounding    !< Corners' radius [pixels].
   integer(c_int),     intent(in)    :: flags_in    !< `ImDrawFlags` (corners rounded).
   integer(c_int)                    :: flags, cf   !< Flags, a cell's.
   integer(c_int32_t)                :: bg1, bg2, cbg, amask !< Cell colours, alpha bits.
   integer(int64)                    :: am          !< Alpha bits, unsigned.
   real(c_float)                     :: x, y, x1, x2, y1, y2, xs, xstep !< Geometry.
   integer(int32)                    :: lw, xi, yi  !< Window drawn into, cells.
   logical                           :: dual        !< Two layers.

   lw = ctx%windows(ctx%current_window)%dl_window
   flags = flags_in
   if (iand(flags, ImDrawFlags_RoundMask_) == 0_c_int) flags = ImDrawFlags_RoundAll
   associate(l => ctx%windows(lw)%draw_list)
   if (alpha_of(col) < 255_int32) then
      am = ishft(int(int(alpha * 255.0_c_float, int32), int64), 24)
      amask = pack_u32(am)
      bg1 = alpha_blend_colors(pack_u32(4286611584_int64), col) ! IM_COL32(128, 128, 128, 255)
      bg1 = ior(iand(bg1, int(z'00FFFFFF', c_int32_t)), amask)
      bg2 = alpha_blend_colors(pack_u32(4291611852_int64), col) ! IM_COL32(204, 204, 204, 255)
      bg2 = ior(iand(bg2, int(z'00FFFFFF', c_int32_t)), amask)
      dual = alpha == 1.0_c_float
      if (dual) call ui_dl_add_rect_filled(l, pmin(1), pmin(2), pmax(1), pmax(2), bg1, rounding, flags)
      yi = 0_int32
      y = pmin(2) + grid_off(2)
      do while (y < pmax(2))
         y1 = im_clamp(real(int(y, int32), c_float), pmin(2), pmax(2))
         y2 = im_min(real(int(y + grid_step, int32), c_float), pmax(2))
         if (y2 > y1) then
            xs = 0.0_c_float
            if (dual) xs = real(iand(ieor(yi, 1_int32), 1_int32), c_float) * grid_step
            xstep = grid_step
            if (dual) xstep = grid_step * 2.0_c_float
            xi = 0_int32
            x = pmin(1) + grid_off(1) + xs
            do while (x < pmax(1))
               x1 = im_clamp(real(int(x, int32), c_float), pmin(1), pmax(1))
               x2 = im_min(real(int(x + grid_step, int32), c_float), pmax(1))
               if (x2 > x1) then
                  cf = ImDrawFlags_RoundNone
                  if (y1 <= pmin(2)) then
                     if (x1 <= pmin(1)) cf = ior(cf, ImDrawFlags_RoundTopLeft)
                     if (x2 >= pmax(1)) cf = ior(cf, ImDrawFlags_RoundTopRight)
                  endif
                  if (y2 >= pmax(2)) then
                     if (x1 <= pmin(1)) cf = ior(cf, ImDrawFlags_RoundBottomLeft)
                     if (x2 >= pmax(1)) cf = ior(cf, ImDrawFlags_RoundBottomRight)
                  endif
                  if (flags == ImDrawFlags_RoundNone .or. cf == ImDrawFlags_RoundNone) then
                     cf = ImDrawFlags_RoundNone
                  else
                     cf = iand(cf, flags)
                  endif
                  if (dual) then
                     cbg = bg2
                  elseif (iand(yi + xi, 1_int32) /= 0_int32) then
                     cbg = bg2
                  else
                     cbg = bg1
                  endif
                  call ui_dl_add_rect_filled(l, x1, y1, x2, y2, cbg, rounding, cf)
               endif
               x = x + xstep
               xi = xi + 1_int32
            enddo
         endif
         y = y + grid_step
         yi = yi + 1_int32
      enddo
   else
      call ui_dl_add_rect_filled(l, pmin(1), pmin(2), pmax(1), pmax(2), col, rounding, flags)
   endif
   endassociate
   endsubroutine ui_render_color_rect_with_alpha_checkerboard

   subroutine ui_render_nav_cursor(ctx, bb, id, flags, rounding)
   !< `RenderNavCursor(bb, id, flags, rounding)`: the keyboard navigation's highlight around the focused item, drawn
   !< only for `g.NavId` while the cursor is visible (or with `AlwaysDraw`), not for an item that has `NoNav`.
   type(ui_context), intent(inout)        :: ctx      !< Context.
   real(c_float),    intent(in)           :: bb(4)    !< Item rectangle [pixels].
   integer(int32),   intent(in)           :: id       !< Item ID.
   integer(int32),   intent(in), optional :: flags    !< `UI_NAV_CURSOR_*` flags (default none).
   real(c_float),    intent(in), optional :: rounding !< Corners' radius (default: the frames').
   integer(int32)                         :: fl, lw, w !< Flags, window drawn into, window.
   real(c_float)                          :: r, th, d, dr(4) !< Radius, thickness, distance, rectangle.
   integer(c_int32_t)                     :: col      !< Colour.
   logical                                :: inside   !< Fully visible.

   fl = 0_int32
   if (present(flags)) fl = flags
   if (id /= ctx%nav_id) return
   if (.not. ctx%nav_cursor_visible .and. iand(fl, UI_NAV_CURSOR_ALWAYS_DRAW) == 0_int32) return
   if (id == ctx%last_item_id .and. iand(ctx%last_item_flags, ImGuiItemFlags_NoNav) /= 0_int32) return
   w = ctx%current_window
   if (ctx%windows(w)%nav_hide_highlight_one_frame) return ! P23
   lw = ctx%windows(w)%dl_window
   r = -1.0_c_float
   if (present(rounding)) r = rounding
   if (r < 0.0_c_float) r = ctx%style%frame_rounding
   dr = bb
   call rect_clip_with(dr, ctx%windows(w)%clip_rect)
   th = real(int(im_max(2.0_c_float, 1.5_c_float * ctx%style%main_scale), int32), c_float)
   col = ui_color_u32(ctx, ImGuiCol_NavCursor)
   associate(l => ctx%windows(lw)%draw_list, cr => ctx%windows(w)%clip_rect)
   if (iand(fl, UI_NAV_CURSOR_COMPACT) /= 0_int32) then
      call ui_dl_add_rect(l, dr(1), dr(2), dr(3), dr(4), col, r, th, 0_c_int)
   else
      d = real(int(3.0_c_float + th * 0.5_c_float, int32), c_float)
      dr = [dr(1) - d, dr(2) - d, dr(3) + d, dr(4) + d]
      inside = dr(1) >= cr(1) .and. dr(2) >= cr(2) .and. dr(3) <= cr(3) .and. dr(4) <= cr(4)
      if (.not. inside) call ui_dl_push_clip_rect(l, dr(1), dr(2), dr(3), dr(4), .false.)
      call ui_dl_add_rect(l, dr(1), dr(2), dr(3), dr(4), col, r, th, 0_c_int)
      if (.not. inside) call ui_dl_pop_clip_rect(l)
   endif
   endassociate
   endsubroutine ui_render_nav_cursor

   pure function ui_calc_rounding_flags_for_rect_in_rect(r_in, r_outer, threshold) result(flags)
   !< `CalcRoundingFlagsForRectInRect(r_in, r_outer, threshold)`: the corners of `r_in` that touch `r_outer`'s.
   real(c_float), intent(in) :: r_in(4)    !< Inner rectangle.
   real(c_float), intent(in) :: r_outer(4) !< Outer rectangle.
   real(c_float), intent(in) :: threshold  !< Distance counted as touching [pixels].
   integer(c_int)            :: flags      !< `ImDrawFlags_Round*`.
   logical                   :: rl, rr, rt, rb !< Touching left, right, top, bottom.

   rl = r_in(1) <= r_outer(1) + threshold
   rr = r_in(3) >= r_outer(3) - threshold
   rt = r_in(2) <= r_outer(2) + threshold
   rb = r_in(4) >= r_outer(4) - threshold
   flags = ImDrawFlags_RoundNone
   if (rt .and. rl) flags = ior(flags, ImDrawFlags_RoundTopLeft)
   if (rt .and. rr) flags = ior(flags, ImDrawFlags_RoundTopRight)
   if (rb .and. rl) flags = ior(flags, ImDrawFlags_RoundBottomLeft)
   if (rb .and. rr) flags = ior(flags, ImDrawFlags_RoundBottomRight)
   endfunction ui_calc_rounding_flags_for_rect_in_rect
endmodule figure_ui_render
