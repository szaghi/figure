!< figure_test_ui_frame_state, figure_test_ui_frame's state and checks (its frame hook is a module procedure).
module figure_test_ui_frame_state
!< figure_test_ui_frame_state, figure_test_ui_frame's state and checks (its frame hook is a module procedure).
!<
!< szaghi/figure#15 P17-P18, Implementation B draws its own frames. A headless application runs NF frames; before each
!< frame the same scripted mouse events are queued to Dear ImGui's IO and to B's context, and the same UI is built on
!< both sides: a titled window with a menu bar (texts: plain, coloured, disabled, wrapped, label + value, bullet text,
!< bullets, separators and separator texts, one cut with an ellipsis, an aligned text cut with an ellipsis; buttons,
!< small and arrow buttons, an invisible button, a dummy; a child window with a border and a scrollbar), a scrolled
!< window with both scrollbars, a collapsed window, a window with a close button. The mouse hovers and holds the
!< buttons (their hovered and active colours), the collapse and close buttons, the resize grip and a resize border,
!< the scrollbars (dragged, wheeled), and finally closes a window. A fifth window calls the render helpers directly
!< (frames with and without borders and rounding, arrows, a bullet, a check mark, progress fills through the rounded
!< corners, alpha checkerboards, clipped, cut, hidden and wrapped texts, the navigation cursor of the focused item),
!< and the background and foreground lists are drawn on some frames. B's fonts are Dear ImGui's current font's sources
!< (FIGURE's fonts as the app loads them), its style FIGURE's `seal` theme (checked colour by colour).
!<
!< After each frame's `Render` (the native layer's frame hook) Dear ImGui's draw data are compared with B's frame
!< (`ui_render`), list by list in drawing order: the number of lists; per list its commands (clip rectangle to the bit,
!< texture: the atlas on both sides, vertex offset, index offset, count), its indices, and every vertex's position and
!< colour to the bit and its texture coordinates mapped to texels through each atlas's rectangles (each glyph's, the
!< white pixel and cursors', the lines' and the corners': the two atlases pack differently), to 1e-3 texel. Then the
!< two frames are drawn by figure_render_cpu and compared pixel by pixel: no pixel's channel may differ by more than 2.
!<
!< G3 (H7) adds NCUR frames after the script: the software mouse cursor (`io.MouseDrawCursor` on both sides, B's
!< `ctx%mouse_draw_cursor`) of each shape in turn (`SetMouseCursor`, `ImGuiMouseCursor_None` included) at mouse
!< positions inside, on the edges of and outside the display, and `RenderMouseCursor` called directly with each shape
!< at scales 0.5 to 3, culled and out-of-range shapes included (the wait and progress cursors' arc at Dear ImGui's
!< `g.Time`, B's time set to it at the start); and the samplers' callbacks FIGURE puts around a user image
!< (`fig_texture_sampling`: the platform io's, registered by the headless mode, on Dear ImGui's side; B's
!< `ui_fig_texture_sampling` with `ctx%draw_callbacks` set) inside a scrolled window. The commands' kinds (a draw or a
!< callback) are compared with the rest.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_int, c_int16_t, &
                                        c_int32_t, &
                                        c_int64_t, c_int8_t, c_loc, c_null_char, c_null_funptr, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real64
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : igGetTime, igSetMouseCursor
use figure_cimgui, only : im_vec2, im_vec4, igBegin, igBeginChild_Str, igBullet, igButton, igCalcTextSize, igDummy,    &
                          igEnd, igEndChild, igGetCurrentContext, igGetDrawListSharedData, igGetFont, igGetFontSize,   &
                          igGetIO_Nil, igGetStyleColorVec4, igInvisibleButton, igPopStyleColor, igPopTextWrapPos,     &
                          igPushStyleColor_Vec4, igPushTextWrapPos, igSameLine, igSeparator, igSeparatorText,         &
                          igSetNextWindowCollapsed, igSetNextWindowPos, igSetNextWindowSize, igSmallButton,           &
                          igTextUnformatted, igArrowButton, igGetWindowDrawList, igGetBackgroundDrawList,              &
                          igGetForegroundDrawList_ViewportPtr
use figure_cimgui_enums, only : ImGuiDir_Up, ImGuiDir_Down, ImDrawFlags_RoundTopLeft, ImGuiWindowFlags_MenuBar,        &
                                ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_NoDocking,                    &
                                ImGuiChildFlags_Borders, ImGuiCond_FirstUseEver, ImGuiCol_Text, ImGuiCol_TextDisabled, &
                                ImGuiCol_COUNT, ImGuiDir_Left, ImGuiDir_Right
use figure_cimgui_core, only : figure_ImDrawList_sampler
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line, ui_dummy, ui_invisible_button, ui_push_text_wrap_pos, ui_pop_text_wrap_pos
use figure_ui_render, only : ui_render, ui_set_font, ui_render_frame, ui_render_frame_border, ui_render_arrow,        &
                             ui_render_bullet, ui_render_check_mark, ui_render_rect_filled_in_range_h,                  &
                             ui_render_color_rect_with_alpha_checkerboard, ui_render_nav_cursor, ui_render_text_clipped, &
                             ui_render_text_ellipsis, ui_render_text, ui_render_text_wrapped, ui_background_draw_list,  &
                             ui_foreground_draw_list, UI_NAV_CURSOR_COMPACT, UI_NAV_CURSOR_ALWAYS_DRAW,              &
                             ui_render_mouse_cursor, ui_fig_texture_sampling, UI_CURSOR_WHITE, UI_CURSOR_BLACK,      &
                             UI_CURSOR_SHADOW
use figure_ui_drawlist, only : ui_dl_add_rect_filled
use figure_ui_style, only : style_default_theme
use figure_ui_widgets
use figure_ui_window

implicit none
private
public :: run

type, bind(C) :: im_vector
   !< `ImVector`: size, capacity, data.
   integer(c_int) :: size = 0_c_int     !< Size.
   integer(c_int) :: capacity = 0_c_int !< Capacity.
   type(c_ptr)    :: data               !< Data.
endtype im_vector

type, bind(C) :: dear_atlas
   !< `ImFontAtlas`'s first members (imgui.h, 1.93).
   integer(c_int)     :: flags, tex_desired_format, tex_glyph_padding !< Flags, format, padding.
   integer(c_int)     :: tex_min_w, tex_min_h, tex_max_w, tex_max_h  !< Texture limits.
   type(c_ptr)        :: user_data                                   !< UserData.
   type(c_ptr)        :: texref_data                                 !< TexRef._TexData.
   integer(c_int64_t) :: texref_id                                   !< TexRef._TexID.
   type(c_ptr)        :: tex_data                                    !< TexData.
endtype dear_atlas

type, bind(C) :: dear_font
   !< `ImFont`'s first members.
   type(c_ptr)        :: last_baked, owner_atlas  !< LastBaked, OwnerAtlas.
   integer(c_int)     :: flags                    !< Flags.
   real(c_float)      :: density                  !< CurrentRasterizerDensity.
   integer(c_int)     :: font_id                  !< FontId.
   real(c_float)      :: legacy_size              !< LegacySize.
   type(im_vector)    :: sources                  !< Sources.
endtype dear_font

type, bind(C) :: dear_config
   !< `ImFontConfig`.
   character(kind=c_char) :: name(40)                       !< Name.
   type(c_ptr)            :: font_data                      !< FontData.
   integer(c_int)         :: font_data_size                 !< FontDataSize.
   logical(c_bool)        :: owned, merge_mode, pixel_snap_h !< FontDataOwnedByAtlas, MergeMode, PixelSnapH.
   integer(c_int8_t)      :: oversample_h, oversample_v     !< OversampleH, OversampleV.
   integer(c_int16_t)     :: ellipsis_char                  !< EllipsisChar.
   real(c_float)          :: size_pixels                    !< SizePixels.
   type(c_ptr)            :: glyph_ranges, exclude_ranges   !< GlyphRanges, GlyphExcludeRanges.
   real(c_float)          :: glyph_offset(2)                !< GlyphOffset.
   real(c_float)          :: min_adv, max_adv, extra_adv    !< GlyphMin/Max/ExtraAdvanceX.
   integer(c_int)         :: font_no, loader_flags          !< FontNo, FontLoaderFlags.
   real(c_float)          :: multiply, density, extra_scale !< RasterizerMultiply, RasterizerDensity, ExtraSizeScale.
   integer(c_int)         :: flags                          !< Flags.
endtype dear_config

type, bind(C) :: dear_glyph
   !< `ImFontGlyph`.
   integer(c_int) :: bits                   !< Colored:1, Visible:1, SourceIdx:4, Codepoint:26.
   real(c_float)  :: adv, x0, y0, x1, y1    !< AdvanceX, X0, Y0, X1, Y1.
   real(c_float)  :: u0, v0, u1, v1         !< U0, V0, U1, V1.
   integer(c_int) :: pack_id                !< PackId.
endtype dear_glyph

type, bind(C) :: dear_texture
   !< `ImTextureData`'s first members.
   integer(c_int)     :: unique_id, status         !< UniqueID, Status.
   type(c_ptr)        :: backend_data, queue_data  !< BackendUserData, QueueUserData.
   integer(c_int64_t) :: tex_id                    !< TexID.
   integer(c_int)     :: format, width, height, bpp !< Format, Width, Height, BytesPerPixel.
   type(c_ptr)        :: pixels                    !< Pixels.
endtype dear_texture

type, bind(C) :: im_rect
   !< `ImRect`, by value.
   real(c_float) :: x0, y0, x1, y1 !< Min, max.
endtype im_rect

type, bind(C) :: dear_shared
   !< `ImDrawListSharedData`'s first members.
   real(c_float) :: uv_white(2)           !< TexUvWhitePixel.
   type(c_ptr)   :: uv_lines, uv_corners  !< TexUvLines, TexUvCorners.
endtype dear_shared

interface
   subroutine ImGuiIO_AddMousePosEvent(self, x, y) bind(C, name='ImGuiIO_AddMousePosEvent')
   !< ImGuiIO::AddMousePosEvent, imgui.h.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr),   value :: self !< C `ImGuiIO*`.
   real(c_float), value :: x    !< C `float`.
   real(c_float), value :: y    !< C `float`.
   endsubroutine ImGuiIO_AddMousePosEvent

   subroutine ImGuiIO_AddMouseButtonEvent(self, button, down) bind(C, name='ImGuiIO_AddMouseButtonEvent')
   !< ImGuiIO::AddMouseButtonEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self   !< C `ImGuiIO*`.
   integer(c_int),  value :: button !< C `int`.
   logical(c_bool), value :: down   !< C `bool`.
   endsubroutine ImGuiIO_AddMouseButtonEvent

   subroutine ImGuiIO_AddMouseWheelEvent(self, wheel_x, wheel_y) bind(C, name='ImGuiIO_AddMouseWheelEvent')
   !< ImGuiIO::AddMouseWheelEvent, imgui.h.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr),   value :: self    !< C `ImGuiIO*`.
   real(c_float), value :: wheel_x !< C `float`.
   real(c_float), value :: wheel_y !< C `float`.
   endsubroutine ImGuiIO_AddMouseWheelEvent

   subroutine igLabelText(label, fmt, s) bind(C, name='igLabelText')
   !< ImGui::LabelText(label, "%s", s) (a variadic C function called with its one argument, a pointer).
   import :: c_char
   implicit none
   character(kind=c_char), intent(in) :: label(*) !< C `const char*`.
   character(kind=c_char), intent(in) :: fmt(*)   !< C `const char*`: "%s".
   character(kind=c_char), intent(in) :: s(*)     !< The string.
   endsubroutine igLabelText

   subroutine igBulletText(fmt, s) bind(C, name='igBulletText')
   !< ImGui::BulletText("%s", s).
   import :: c_char
   implicit none
   character(kind=c_char), intent(in) :: fmt(*) !< C `const char*`: "%s".
   character(kind=c_char), intent(in) :: s(*)   !< The string.
   endsubroutine igBulletText

   subroutine igTextAligned(align_x, size_x, fmt, s) bind(C, name='igTextAligned')
   !< ImGui::TextAligned(align_x, size_x, "%s", s).
   import :: c_char, c_float
   implicit none
   real(c_float), value               :: align_x !< C `float`.
   real(c_float), value               :: size_x  !< C `float`.
   character(kind=c_char), intent(in) :: fmt(*)  !< C `const char*`: "%s".
   character(kind=c_char), intent(in) :: s(*)    !< The string.
   endsubroutine igTextAligned

   subroutine igRenderFrame(p_min, p_max, fill_col, borders, rounding) bind(C, name='igRenderFrame')
   !< ImGui::RenderFrame.
   import :: c_bool, c_float, c_int32_t, im_vec2
   implicit none
   type(im_vec2),      value :: p_min, p_max !< Corners.
   integer(c_int32_t), value :: fill_col     !< Colour.
   logical(c_bool),    value :: borders      !< Borders.
   real(c_float),      value :: rounding     !< Rounding.
   endsubroutine igRenderFrame

   subroutine igRenderFrameBorder(p_min, p_max, rounding) bind(C, name='igRenderFrameBorder')
   !< ImGui::RenderFrameBorder.
   import :: c_float, im_vec2
   implicit none
   type(im_vec2), value :: p_min, p_max !< Corners.
   real(c_float), value :: rounding     !< Rounding.
   endsubroutine igRenderFrameBorder

   subroutine igRenderArrow(dl, pos, col, dir, scale) bind(C, name='igRenderArrow')
   !< ImGui::RenderArrow.
   import :: c_float, c_int, c_int32_t, c_ptr, im_vec2
   implicit none
   type(c_ptr),        value :: dl    !< Draw list.
   type(im_vec2),      value :: pos   !< Position.
   integer(c_int32_t), value :: col   !< Colour.
   integer(c_int),     value :: dir   !< Direction.
   real(c_float),      value :: scale !< Scale.
   endsubroutine igRenderArrow

   subroutine igRenderBullet(dl, pos, col) bind(C, name='igRenderBullet')
   !< ImGui::RenderBullet.
   import :: c_int32_t, c_ptr, im_vec2
   implicit none
   type(c_ptr),        value :: dl  !< Draw list.
   type(im_vec2),      value :: pos !< Centre.
   integer(c_int32_t), value :: col !< Colour.
   endsubroutine igRenderBullet

   subroutine igRenderCheckMark(dl, pos, col, sz) bind(C, name='igRenderCheckMark')
   !< ImGui::RenderCheckMark.
   import :: c_float, c_int32_t, c_ptr, im_vec2
   implicit none
   type(c_ptr),        value :: dl  !< Draw list.
   type(im_vec2),      value :: pos !< Position.
   integer(c_int32_t), value :: col !< Colour.
   real(c_float),      value :: sz  !< Size.
   endsubroutine igRenderCheckMark

   subroutine igRenderRectFilledInRangeH(dl, rect, col, x0, x1, rounding) bind(C, name='igRenderRectFilledInRangeH')
   !< ImGui::RenderRectFilledInRangeH.
   import :: c_float, c_int32_t, c_ptr, im_rect
   implicit none
   type(c_ptr),        value :: dl       !< Draw list.
   type(im_rect),      value :: rect     !< Rectangle.
   integer(c_int32_t), value :: col      !< Colour.
   real(c_float),      value :: x0, x1   !< Range.
   real(c_float),      value :: rounding !< Rounding.
   endsubroutine igRenderRectFilledInRangeH

   subroutine igRenderColorRectWithAlphaCheckerboard(dl, p_min, p_max, col, alpha, grid_step, grid_off, rounding, flags) &
      bind(C, name='igRenderColorRectWithAlphaCheckerboard')
   !< ImGui::RenderColorRectWithAlphaCheckerboard.
   import :: c_float, c_int, c_int32_t, c_ptr, im_vec2
   implicit none
   type(c_ptr),        value :: dl           !< Draw list.
   type(im_vec2),      value :: p_min, p_max !< Corners.
   integer(c_int32_t), value :: col          !< Colour.
   real(c_float),      value :: alpha        !< Cells' alpha.
   real(c_float),      value :: grid_step    !< Cell size.
   type(im_vec2),      value :: grid_off     !< Grid offset.
   real(c_float),      value :: rounding     !< Rounding.
   integer(c_int),     value :: flags        !< Flags.
   endsubroutine igRenderColorRectWithAlphaCheckerboard

   subroutine igRenderNavCursor(bb, id, flags, rounding) bind(C, name='igRenderNavCursor')
   !< ImGui::RenderNavCursor.
   import :: c_float, c_int, im_rect
   implicit none
   type(im_rect),  value :: bb       !< Item rectangle.
   integer(c_int), value :: id       !< ID.
   integer(c_int), value :: flags    !< Flags.
   real(c_float),  value :: rounding !< Rounding.
   endsubroutine igRenderNavCursor

   subroutine igRenderTextClipped(p_min, p_max, text, text_end, ts, align, clip) bind(C, name='igRenderTextClipped')
   !< ImGui::RenderTextClipped.
   import :: c_char, c_ptr, im_vec2
   implicit none
   type(im_vec2),          value      :: p_min, p_max !< Layout rectangle.
   character(kind=c_char), intent(in) :: text(*)      !< Text.
   type(c_ptr),            value      :: text_end     !< End (null).
   type(c_ptr),            value      :: ts           !< Known size (null).
   type(im_vec2),          value      :: align        !< Alignment.
   type(c_ptr),            value      :: clip         !< `const ImRect*`.
   endsubroutine igRenderTextClipped

   subroutine igRenderTextEllipsis(dl, p_min, p_max, ellipsis_max_x, text, text_end, ts) bind(C, name='igRenderTextEllipsis')
   !< ImGui::RenderTextEllipsis.
   import :: c_char, c_float, c_ptr, im_vec2
   implicit none
   type(c_ptr),            value      :: dl             !< Draw list.
   type(im_vec2),          value      :: p_min, p_max   !< Layout rectangle.
   real(c_float),          value      :: ellipsis_max_x !< Ellipsis limit.
   character(kind=c_char), intent(in) :: text(*)        !< Text.
   type(c_ptr),            value      :: text_end       !< End (null).
   type(c_ptr),            value      :: ts             !< Known size (null).
   endsubroutine igRenderTextEllipsis

   subroutine igRenderText(pos, text, text_end, hide) bind(C, name='igRenderText')
   !< ImGui::RenderText.
   import :: c_bool, c_char, c_ptr, im_vec2
   implicit none
   type(im_vec2),          value      :: pos      !< Position.
   character(kind=c_char), intent(in) :: text(*)  !< Text.
   type(c_ptr),            value      :: text_end !< End (null).
   logical(c_bool),        value      :: hide     !< Hide after `##`.
   endsubroutine igRenderText

   subroutine igRenderTextWrapped(pos, text, text_end, wrap_width) bind(C, name='igRenderTextWrapped')
   !< ImGui::RenderTextWrapped.
   import :: c_char, c_float, c_ptr, im_vec2
   implicit none
   type(im_vec2),          value      :: pos        !< Position.
   character(kind=c_char), intent(in) :: text(*)    !< Text.
   type(c_ptr),            value      :: text_end   !< End (null).
   real(c_float),          value      :: wrap_width !< Wrap width.
   endsubroutine igRenderTextWrapped

   subroutine ImDrawList_AddRectFilled(dl, p_min, p_max, col, rounding, flags) bind(C, name='ImDrawList_AddRectFilled')
   !< ImDrawList::AddRectFilled.
   import :: c_float, c_int, c_int32_t, c_ptr, im_vec2
   implicit none
   type(c_ptr),        value :: dl           !< Draw list.
   type(im_vec2),      value :: p_min, p_max !< Corners.
   integer(c_int32_t), value :: col          !< Colour.
   real(c_float),      value :: rounding     !< Rounding.
   integer(c_int),     value :: flags        !< Flags.
   endsubroutine ImDrawList_AddRectFilled

   subroutine igRenderMouseCursor(pos, scale, cursor, col_fill, col_border, col_shadow) &
      bind(C, name='igRenderMouseCursor')
   !< ImGui::RenderMouseCursor(ImVec2, float, ImGuiMouseCursor, ImU32, ImU32, ImU32), imgui_internal.h.
   import :: c_float, c_int, c_int32_t, im_vec2
   implicit none
   type(im_vec2),      value :: pos                              !< Hot spot.
   real(c_float),      value :: scale                            !< Scale.
   integer(c_int),     value :: cursor                           !< Shape.
   integer(c_int32_t), value :: col_fill, col_border, col_shadow !< Colours.
   endsubroutine igRenderMouseCursor

   function ImFont_GetFontBaked(self, size, density) result(res) bind(C, name='ImFont_GetFontBaked')
   !< `ImFont::GetFontBaked`.
   import :: c_float, c_ptr
   implicit none
   type(c_ptr), value   :: self    !< Font.
   real(c_float), value :: size    !< Size.
   real(c_float), value :: density !< Density (-1: the font's).
   type(c_ptr)          :: res     !< `ImFontBaked*`.
   endfunction ImFont_GetFontBaked

   function ImFontBaked_FindGlyph(self, c) result(res) bind(C, name='ImFontBaked_FindGlyph')
   !< `ImFontBaked::FindGlyph`.
   import :: c_int16_t, c_ptr
   implicit none
   type(c_ptr), value        :: self !< Baked size.
   integer(c_int16_t), value :: c    !< Code point (`ImWchar`).
   type(c_ptr)               :: res  !< `ImFontGlyph*`.
   endfunction ImFontBaked_FindGlyph

   function ImFontBaked_IsGlyphLoaded(self, c) result(res) bind(C, name='ImFontBaked_IsGlyphLoaded')
   !< `ImFontBaked::IsGlyphLoaded`.
   import :: c_bool, c_int16_t, c_ptr
   implicit none
   type(c_ptr), value        :: self !< Baked size.
   integer(c_int16_t), value :: c    !< Code point (`ImWchar`).
   logical(c_bool)           :: res  !< Loaded.
   endfunction ImFontBaked_IsGlyphLoaded
endinterface

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF0 = 68_int32          !< The script's frames.
integer(int32), parameter :: NCUR = 24_int32         !< Frames after it: the software cursor, the samplers' callbacks.
integer(int32), parameter :: NF = NF0 + NCUR         !< Frames.
integer(int32), parameter :: O_DRAW_CURSOR = 113_int32 !< ImGuiIO's MouseDrawCursor offset.
real(c_float),  parameter :: CUR_POS(2, NCUR) = reshape([ & !< The mouse in those frames.
   100.0_c_float, 100.0_c_float, 400.5_c_float, 300.25_c_float, 2.0_c_float, 2.0_c_float, &
   797.0_c_float, 597.0_c_float, -5.0_c_float, 300.0_c_float, 300.0_c_float, -8.0_c_float, &
   -100.0_c_float, -100.0_c_float, 650.75_c_float, 120.5_c_float, 20.0_c_float, 580.0_c_float, &
   790.0_c_float, 10.0_c_float, 500.0_c_float, 500.0_c_float, 123.4_c_float, 456.7_c_float, &
   60.0_c_float, 60.0_c_float, 700.0_c_float, 300.0_c_float, 30.0_c_float, 200.0_c_float, &
   250.0_c_float, 250.0_c_float, 799.5_c_float, 599.5_c_float, 0.0_c_float, 0.0_c_float, &
   410.0_c_float, 40.0_c_float, 380.0_c_float, 420.0_c_float, 555.0_c_float, 333.0_c_float, &
   90.0_c_float, 590.0_c_float, -13.0_c_float, 612.0_c_float, 812.0_c_float, 300.0_c_float], [2, NCUR])
real(c_float),  parameter :: CUR_SCALE(5) = [0.5_c_float, 1.0_c_float, 1.25_c_float, 2.0_c_float, 3.0_c_float] !< Scales
                                                     !< of the direct `RenderMouseCursor` calls.
integer(int32), parameter :: MAXREC = 64_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters the UI uses, loaded before the frames.

type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
type(c_ptr)                :: io_ptr            !< Dear ImGui's IO.
integer(c_int8_t), pointer :: io_raw(:)         !< IO bytes.
type(c_ptr)                :: dfont             !< Dear ImGui's font.
logical                    :: armed = .false.   !< The hook compares this frame.
integer(int32)             :: nfail = 0_int32   !< Failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames compared.
integer(int64)             :: nlists = 0_int64  !< Lists compared.
integer(int64)             :: ncmds = 0_int64   !< Commands compared.
integer(int64)             :: nvtx = 0_int64    !< Vertices compared.
integer(int64)             :: nidx = 0_int64    !< Indices compared.
integer(int64)             :: nglyphv = 0_int64 !< Vertices mapped through a glyph's rectangle.
integer(int64)             :: ncallbacks = 0_int64 !< Callback commands compared.
integer(int32)             :: ncursor_frames = 0_int32 !< Frames after the script with B's foreground list used.
integer(int64)             :: npix_bad = 0_int64 !< Pixels over the threshold, all frames.
integer(int64)             :: npix_diff = 0_int64 !< Pixels differing at all, all frames.
integer(int32)             :: max_pix = 0_int32 !< Largest channel difference.
real(c_float)              :: max_tex = 0.0_c_float !< Largest texel difference.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's).
integer(int32)             :: nrec = 0_int32    !< Items recorded.
logical(c_bool), target    :: open_g = .true.   !< Dear ImGui's close flag.
logical                    :: open_b = .true.   !< B's close flag.
integer(int32)             :: npressed = 0_int32 !< Buttons pressed (both agreeing).
integer(int32)             :: nhover_frames = 0_int32 !< Frames with an item hovered (B).
integer(int32)             :: nactive_frames = 0_int32 !< Frames with an item active (B).
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   logical        :: ok   !< Passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_frame: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call setup()
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_test_ui_frame: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT), rd_bool(io_raw, OI_WANT_TEXT))
      call script(f)
      if (f > NF0) call cursors(f - NF0)
      if (ctx%hovered_id /= 0_int32) nhover_frames = nhover_frames + 1_int32
      if (ctx%active_id /= 0_int32) nactive_frames = nactive_frames + 1_int32
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   armed = .true.
   if (.not. app%next_frame()) error stop 'figure_test_ui_frame: next_frame returned false headless'
   armed = .false.
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_frame: frames compared ', nframes, ', lists ', &
      nlists, ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(A,ES10.3,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_frame: largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(A,I0,A,I0,A,I0,A,L1)') 'figure_test_ui_frame: pressed ', npressed, ', frames hovered ', &
      nhover_frames, ', frames active ', nactive_frames, ', closed ', .not. open_b
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_frame: callback commands compared ', ncallbacks, &
      ', frames with the software cursor ', ncursor_frames
   ok = nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. npressed >= 2_int32 .and. nhover_frames >= 15_int32 .and. &
        nactive_frames >= 8_int32 .and. .not. open_b .and. npix_bad == 0_int64 .and. nglyphv > 0_int64 .and. &
        ncallbacks >= int(2_int32 * (NCUR - 1_int32), int64)
   write(output_unit, '(A,I0)') 'figure_test_ui_frame: failures ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! setup

   subroutine setup()
   !< B's context as Dear ImGui's: style (checked), fonts (Dear ImGui's current font's sources), display, configuration,
   !< time, frame; the characters the UI uses loaded in both atlases.
   type(dear_font),   pointer :: fp       !< Dear ImGui's font.
   type(dear_config), pointer :: cp       !< A source.
   type(c_ptr),       pointer :: sl(:)    !< Sources.
   integer(c_int8_t), pointer :: bytes(:) !< A source's bytes.
   real(c_float),     pointer :: col(:)   !< A colour.
   type(font_config)          :: cfg      !< Configuration.
   type(dear_glyph),  pointer :: gp       !< A glyph (looked up to load it).
   type(im_vec2)              :: v        !< Size.
   real(c_float)              :: ts(2)    !< Size.
   integer(int32)             :: j, g, bf, k, bk !< Counters, font, bake.

   call style_default_theme(ctx%style, 1.0_c_float)
   ctx%io%time = igGetTime() ! G3: the time as Dear ImGui's (the wait cursor's arc turns with it)
   ctx%draw_callbacks = .true. ! the headless mode registers the four samplers' callbacks in the platform io
   do k = 0_int32, int(ImGuiCol_COUNT, int32) - 1_int32
      call c_f_pointer(igGetStyleColorVec4(int(k, c_int)), col, [4])
      if (any(col /= ctx%style%colors(:, k))) call fail('style colour differs: ' // itoa(k))
   enddo
   ctx%display_size = [rd_f32(io_raw, OI_DISPLAY), rd_f32(io_raw, OI_DISPLAY + 4_int32)]
   ctx%config_windows_resize_from_edges = rd_bool(io_raw, OI_RESIZE_EDGES)
   ctx%config_windows_move_from_title_bar_only = rd_bool(io_raw, OI_MOVE_TITLE)
   ctx%config_scrollbar_scroll_by_page = rd_bool(io_raw, OI_BY_PAGE)
   ! fonts
   dfont = igGetFont()
   call c_f_pointer(dfont, fp)
   call c_f_pointer(fp%sources%data, sl, [fp%sources%size])
   call atlas_init(ctx%atlas)
   bf = 0_int32
   do j = 1_int32, int(fp%sources%size, int32)
      call c_f_pointer(sl(j), cp)
      call c_f_pointer(cp%font_data, bytes, [cp%font_data_size])
      cfg = font_config()
      cfg%name = cname(cp%name)
      cfg%merge_mode = logical(cp%merge_mode)
      cfg%pixel_snap_h = logical(cp%pixel_snap_h)
      cfg%oversample_h = int(cp%oversample_h, int32)
      cfg%oversample_v = int(cp%oversample_v, int32)
      cfg%ellipsis_char = iand(int(cp%ellipsis_char, int32), 65535_int32)
      cfg%size_pixels = cp%size_pixels
      cfg%glyph_offset = cp%glyph_offset
      cfg%glyph_min_advance_x = cp%min_adv
      cfg%glyph_max_advance_x = cp%max_adv
      cfg%glyph_extra_advance_x = cp%extra_adv
      cfg%font_no = int(cp%font_no, int32)
      cfg%rasterizer_multiply = cp%multiply
      cfg%rasterizer_density = cp%density
      cfg%extra_size_scale = cp%extra_scale
      cfg%flags = int(cp%flags, int32)
      if (cfg%merge_mode) cfg%dst_font = bf
      g = atlas_add_font(ctx%atlas, bytes, 0.0_c_float, cfg)
      if (j == 1_int32) bf = g
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_frame: font source ', j, ': ', cfg%name
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   write(output_unit, '(A,F6.2)') 'figure_test_ui_frame: font size ', ctx%font_size
   ! the glyphs, then the ellipsis, loaded on both sides
   v = igCalcTextSize(GLYPHS // c_null_char, c_null_ptr, .false._c_bool, -1.0_c_float)
   ts = ui_calc_text_size(ctx, GLYPHS)
   if (v%x /= ts(1) .or. v%y /= ts(2)) call fail('the glyphs'' text size differs')
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   call c_f_pointer(ImFontBaked_FindGlyph(ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float), &
                                          wchar(ctx%atlas%font(bf)%ellipsis_char)), gp)
   endsubroutine setup

   ! the hook: Dear ImGui's frame against B's

   subroutine hook(width, height, clear) bind(C)
   !< After Dear ImGui's Render: its draw data against B's frame, the lists then the pictures.
   integer(c_int), value      :: width    !< Picture's width [pixels].
   integer(c_int), value      :: height   !< Picture's height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.

   if (.not. armed) return
   nframes = nframes + 1_int32
   call render_frame_from_imgui(dframe)
   call make_pairs()
   call compare_lists()
   call compare_pictures(int(width, int32), int(height, int32), clear)
   endsubroutine hook

   subroutine make_pairs()
   !< The texture rectangles of both atlases, paired: the white pixels and cursors, the lines', the corners', each
   !< glyph of B's bake at the font size with Dear ImGui's same glyph (if loaded: none is loaded here).
   type(dear_font),    pointer :: fp      !< Dear ImGui's font.
   type(dear_atlas),   pointer :: ap      !< Its atlas.
   type(dear_texture), pointer :: tp      !< Its texture.
   type(dear_shared),  pointer :: sp      !< Its shared data.
   type(dear_glyph),   pointer :: gp      !< A glyph.
   real(c_float),      pointer :: ld(:,:), cd(:,:) !< Lines' and corners' coordinates.
   type(c_ptr)                 :: baked   !< Dear ImGui's bake.
   integer(int32)              :: bx, by, bw, bh, bk, g, c !< B's rectangle, bake, glyph, code point.
   real(c_float)               :: btw, bth !< B's texture size.
   logical                     :: found   !< Found.

   call c_f_pointer(dfont, fp)
   call c_f_pointer(fp%owner_atlas, ap)
   call c_f_pointer(ap%tex_data, tp)
   call c_f_pointer(igGetDrawListSharedData(), sp)
   call c_f_pointer(sp%uv_lines, ld, [4, 46])
   call c_f_pointer(sp%uv_corners, cd, [4, 64])
   dtw = real(tp%width, c_float)
   dth = real(tp%height, c_float)
   btw = real(ctx%atlas%tex_w, c_float)
   bth = real(ctx%atlas%tex_h, c_float)
   npairs = 0_int32
   call atlas_rect(ctx%atlas, ctx%atlas%pack_cursors, bx, by, bw, bh, found)
   call add_pair(real(nint(sp%uv_white(1) * dtw - 0.5_c_float), c_float), real(nint(sp%uv_white(2) * dth - 0.5_c_float), &
                 c_float), real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float), 0_int32)
   call atlas_rect(ctx%atlas, ctx%atlas%pack_lines, bx, by, bw, bh, found)
   call add_pair(real(nint(ld(1, 1) * dtw + 0.5_c_float) - 17_int32, c_float), real(nint(ld(3, 1) * dth - 0.5_c_float), &
                 c_float), real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float), 0_int32)
   call atlas_rect(ctx%atlas, ctx%atlas%pack_corners, bx, by, bw, bh, found)
   call add_pair(real(nint(cd(1, 1) * dtw) - 1_int32, c_float), real(nint(cd(2, 1) * dth) - 1_int32, c_float), &
                 real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float), 0_int32)
   bk = atlas_baked(ctx%atlas, ctx%font, ctx%font_size)
   baked = ImFont_GetFontBaked(dfont, ctx%font_size, -1.0_c_float)
   associate(bb => ctx%atlas%baked(bk))
   do g = 1_int32, bb%nglyph
      if (.not. bb%g_visible(g)) cycle
      c = bb%g_cp(g)
      if (.not. logical(ImFontBaked_IsGlyphLoaded(baked, wchar(c)))) cycle
      call c_f_pointer(ImFontBaked_FindGlyph(baked, wchar(c)), gp)
      if (npairs >= MAXPAIR) exit
      npairs = npairs + 1_int32
      pd(:, npairs) = [gp%u0 * dtw, gp%v0 * dth, gp%u1 * dtw, gp%v1 * dth]
      pb(:, npairs) = [bb%g_uv(1, g) * btw, bb%g_uv(2, g) * bth, bb%g_uv(3, g) * btw, bb%g_uv(4, g) * bth]
      pk(npairs) = c
   enddo
   endassociate
   endsubroutine make_pairs

   subroutine add_pair(dx, dy, bx, by, bw, bh, k)
   !< A pair of rectangles of the same size [texels].
   real(c_float),  intent(in) :: dx, dy !< Dear ImGui's upper-left corner.
   real(c_float),  intent(in) :: bx, by !< B's.
   real(c_float),  intent(in) :: bw, bh !< Size.
   integer(int32), intent(in) :: k      !< Kind.

   npairs = npairs + 1_int32
   pd(:, npairs) = [dx, dy, dx + bw, dy + bh]
   pb(:, npairs) = [bx, by, bx + bw, by + bh]
   pk(npairs) = k
   endsubroutine add_pair

   subroutine compare_lists()
   !< The two frames' lists: count, commands, indices, vertices.
   integer(int32) :: l, c, j, p, q !< List, command, counter, pairs.
   real(c_float)  :: dt(2), bt(2), e !< Texels, difference.
   character(len=64) :: who        !< The list's window.

   if (dframe%nlists /= bframe%nlists) then
      call fail('frame ' // itoa(nframes) // ': lists (Dear, B) ' // itoa(dframe%nlists) // ' ' // itoa(bframe%nlists))
      do l = 1_int32, bframe%nlists
         write(output_unit, '(2A)') '   B list: ', trim(owner_name(owners(l)))
      enddo
      return
   endif
   do l = 1_int32, dframe%nlists
      nlists = nlists + 1_int32
      who = 'frame ' // itoa(nframes) // ' ' // owner_name(owners(l))
      associate(a => dframe%lists(l), b => bframe%lists(l))
      if (a%ncmd /= b%ncmd .or. size(a%vtx) /= size(b%vtx) .or. size(a%idx) /= size(b%idx)) then
         call fail(trim(who) // ': commands, vertices, indices (Dear, B) ' // itoa(a%ncmd) // ' ' // itoa(b%ncmd) // ' ' // &
                   itoa(size(a%vtx, kind=int32)) // ' ' // itoa(size(b%vtx, kind=int32)) // ' ' // &
                   itoa(size(a%idx, kind=int32)) // ' ' // itoa(size(b%idx, kind=int32)))
         call dump_cmds(a, b)
         cycle
      endif
      do c = 1_int32, a%ncmd
         ncmds = ncmds + 1_int32
         if (any(a%clip(:, c) /= b%clip(:, c)) .or. a%vtx_offset(c) /= b%vtx_offset(c) .or. &
             a%idx_offset(c) /= b%idx_offset(c) .or. a%count(c) /= b%count(c) .or. a%kind(c) /= b%kind(c)) then
            call fail(trim(who) // ': command ' // itoa(c))
            call dump_cmds(a, b)
            exit
         endif
         if (a%kind(c) /= 0_int32) ncallbacks = ncallbacks + 1_int64
         if (.not. c_associated(a%tex_data(c)) .or. .not. c_associated(b%tex_data(c), ctx%atlas_ref)) &
            call fail(trim(who) // ': the texture of command ' // itoa(c))
      enddo
      do j = 1_int32, size(a%idx, kind=int32)
         nidx = nidx + 1_int64
         if (a%idx(j) /= b%idx(j)) then
            call fail(trim(who) // ': index ' // itoa(j))
            exit
         endif
      enddo
      do j = 1_int32, size(a%vtx, kind=int32)
         nvtx = nvtx + 1_int64
         if (a%vtx(j)%x /= b%vtx(j)%x .or. a%vtx(j)%y /= b%vtx(j)%y .or. a%vtx(j)%col /= b%vtx(j)%col) then
            call fail(trim(who) // ': vertex ' // itoa(j) // ' ' // ftoa(a%vtx(j)%x) // ' ' // ftoa(a%vtx(j)%y) // ' ' // &
                      ftoa(b%vtx(j)%x) // ' ' // ftoa(b%vtx(j)%y) // ' col ' // itoa(a%vtx(j)%col) // ' ' // &
                      itoa(b%vtx(j)%col))
            exit
         endif
         dt = [a%vtx(j)%u * dtw, a%vtx(j)%v * dth]
         bt = [b%vtx(j)%u * real(ctx%atlas%tex_w, c_float), b%vtx(j)%v * real(ctx%atlas%tex_h, c_float)]
         q = 0_int32
         do p = 1_int32, npairs
            if (bt(1) >= pb(1, p) - TOL .and. bt(1) <= pb(3, p) + TOL .and. bt(2) >= pb(2, p) - TOL .and. &
                bt(2) <= pb(4, p) + TOL) then
               q = p
               exit
            endif
         enddo
         if (q == 0_int32) then
            call fail(trim(who) // ': vertex ' // itoa(j) // ': B''s texture coordinates in no rectangle')
            exit
         endif
         if (pk(q) /= 0_int32) nglyphv = nglyphv + 1_int64
         e = max(abs((dt(1) - pd(1, q)) - (bt(1) - pb(1, q))), abs((dt(2) - pd(2, q)) - (bt(2) - pb(2, q))))
         max_tex = max(max_tex, e)
         if (e > TOL) then
            call fail(trim(who) // ': vertex ' // itoa(j) // ': texture coordinates differ by ' // ftoa(e) // &
                      ' texels (code point ' // itoa(pk(q)) // ')')
            exit
         endif
      enddo
      endassociate
   enddo
   endsubroutine compare_lists

   subroutine dump_cmds(a, b)
   !< Both lists' commands printed (the first failures only).
   use figure_render, only : render_list
   type(render_list), intent(in) :: a, b !< Dear ImGui's, B's.
   integer(int32)                :: c    !< Command.

   if (nprint > 12_int32) return
   do c = 1_int32, max(a%ncmd, b%ncmd)
      if (c <= a%ncmd) write(output_unit, '(A,I3,4F9.2,4(1X,I0))') '   Dear', c, a%clip(:, c), a%vtx_offset(c), &
         a%idx_offset(c), a%count(c), a%kind(c)
      if (c <= b%ncmd) write(output_unit, '(A,I3,4F9.2,4(1X,I0))') '   B   ', c, b%clip(:, c), b%vtx_offset(c), &
         b%idx_offset(c), b%count(c), b%kind(c)
   enddo
   endsubroutine dump_cmds

   subroutine compare_pictures(width, height, clear)
   !< Both frames drawn by the CPU renderer; the pixels compared.
   integer(int32), intent(in) :: width    !< Width [pixels].
   integer(int32), intent(in) :: height   !< Height [pixels].
   real(c_float),  intent(in) :: clear(3) !< Clear colour.
   integer(int8), allocatable, target :: rd(:), rb(:) !< Pictures.
   integer(int32)             :: k, d, m, nbad, st    !< Counter, difference, largest, pixels over, status.
   character(len=256)         :: dir                  !< Dump directory.
   character(len=:), allocatable :: path              !< Picture path.
   integer(int32)             :: dl                   !< Its length.

   allocate(rd(3 * width * height), rb(3 * width * height))
   call cpu%render(dframe, width, height, clear, rd)
   call cpu%render(bframe, width, height, clear, rb)
   nbad = 0_int32
   do k = 1_int32, width * height
      m = 0_int32
      d = abs(iand(int(rd(3 * k - 2), int32), 255_int32) - iand(int(rb(3 * k - 2), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k - 1), int32), 255_int32) - iand(int(rb(3 * k - 1), int32), 255_int32))
      m = max(m, d)
      d = abs(iand(int(rd(3 * k), int32), 255_int32) - iand(int(rb(3 * k), int32), 255_int32))
      m = max(m, d)
      if (m > 0_int32) npix_diff = npix_diff + 1_int64
      if (m > PIX_THRESHOLD) nbad = nbad + 1_int32
      max_pix = max(max_pix, m)
   enddo
   npix_bad = npix_bad + int(nbad, int64)
   if (nbad > 0_int32) call fail('frame ' // itoa(nframes) // ': pixels over the threshold ' // itoa(nbad))
   call get_environment_variable('FIGURE_TEST_UI_FRAME_DUMP', dir, dl)
   if (dl > 0_int32 .and. (nbad > 0_int32 .or. mod(nframes, 10_int32) == 1_int32)) then
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_dear.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rd), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
      path = dir(1:dl) // '/frame' // itoa(nframes) // '_b.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rb), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
   endif
   endsubroutine compare_pictures

   function owner_name(w) result(s)
   !< A list's owner.
   integer(int32), intent(in)    :: w !< Window (0: background, -1: foreground).
   character(len=64)             :: s !< Name.

   if (w == 0_int32) then
      s = 'background'
   elseif (w < 0_int32) then
      s = 'foreground'
   else
      s = ctx%windows(w)%name
   endif
   endfunction owner_name

   ! events

   subroutine e_pos(x, y)
   !< A mouse move to both.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call ImGuiIO_AddMousePosEvent(io_ptr, x, y)
   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_btn(down)
   !< A left button event to both.
   logical, intent(in) :: down !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, 0_c_int, logical(down, c_bool))
   call io_add_mouse_button(ctx%io, 0_int32, down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel event to both.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call ImGuiIO_AddMouseWheelEvent(io_ptr, x, y)
   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine e_wheel

   subroutine aim(label, fx, fy)
   !< The mouse to a recorded item (at fractions of its rect).
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: fx    !< Fraction of the width (default 0.5).
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height (default 0.5).
   real(c_float)                          :: r(4), ax, ay !< Rect, fractions.
   integer(int32)                         :: i     !< Counter.

   ax = 0.5_c_float
   ay = 0.5_c_float
   if (present(fx)) ax = fx
   if (present(fy)) ay = fy
   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   if (all(r == 0.0_c_float)) call fail('the script aims at an item never recorded: ' // label)
   call e_pos(r(1) + (r(3) - r(1)) * ax, r(2) + (r(4) - r(2)) * ay)
   endsubroutine aim

   function wnd(name) result(w)
   !< B's window of a name.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   if (w == 0_int32) error stop 'figure_test_ui_frame: a window of the script is missing'
   endfunction wnd

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: m(2) !< Mouse.
   integer(int32)             :: w    !< Window.

   m = ctx%io%mouse_pos
   select case (f)
   case (4) ! hover a button
      call aim('Hover me')
   case (7) ! press and hold another, release: pressed
      call aim('Press me')
   case (9)
      call e_btn(.true.)
   case (12)
      call e_btn(.false.)
   case (14) ! hover the close button, hold it, leave it, release
      call aim('#CLOSE')
   case (16)
      call e_btn(.true.)
   case (18)
      call e_pos(m(1) - 60.0_c_float, m(2) + 40.0_c_float)
   case (20)
      call e_btn(.false.)
   case (22) ! hover the collapse button
      call aim('#COLLAPSE')
   case (24) ! the resize grip: hover, hold, drag, release
      w = wnd('Titled')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 4.0_c_float, &
                 ctx%windows(w)%pos(2) + ctx%windows(w)%size(2) - 4.0_c_float)
   case (26)
      call e_btn(.true.)
   case (27, 28)
      call e_pos(m(1) + 6.0_c_float, m(2) + 5.0_c_float)
   case (30)
      call e_btn(.false.)
   case (32) ! the vertical scrollbar of Scrolled: hover its grab, drag it
      w = wnd('Scrolled')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) - 0.5_c_float * ctx%style%scrollbar_size, &
                 ctx%windows(w)%inner_rect(2) + 12.0_c_float)
   case (34)
      call e_btn(.true.)
   case (35, 36)
      call e_pos(m(1), m(2) + 9.0_c_float)
   case (38)
      call e_btn(.false.)
   case (40) ! wheel over Scrolled
      w = wnd('Scrolled')
      call e_pos(ctx%windows(w)%pos(1) + 40.0_c_float, ctx%windows(w)%pos(2) + 60.0_c_float)
   case (41)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (43) ! the horizontal scrollbar of Scrolled: a click in its track pages
      w = wnd('Scrolled')
      call e_pos(ctx%windows(w)%inner_rect(3) - 6.0_c_float, &
                 ctx%windows(w)%pos(2) + ctx%windows(w)%size(2) - 0.5_c_float * ctx%style%scrollbar_size)
   case (44)
      call e_btn(.true.)
   case (45)
      call e_btn(.false.)
   case (47) ! the right border of Closable, hovered long enough to light up
      w = wnd('Closable')
      call e_pos(ctx%windows(w)%pos(1) + ctx%windows(w)%size(1) + 1.0_c_float, &
                 ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%size(2))
   case (51) ! a wheel over the child
      call aim('child')
   case (52)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (54) ! close Closable
      call aim('#CLOSE')
   case (55)
      call e_btn(.true.)
   case (56)
      call e_btn(.false.)
   case (58) ! click an arrow button, hover the small one
      call aim('##right')
   case (60)
      call e_btn(.true.)
   case (61)
      call e_btn(.false.)
   case (63)
      call aim('Small')
   case (66)
      call e_pos(5.0_c_float, 590.0_c_float)
   case (NF0 + 1_int32:NF)
      call e_pos(CUR_POS(1, f - NF0), CUR_POS(2, f - NF0))
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.
   logical(c_bool)            :: vg !< Dear ImGui's Begin result.
   logical                    :: vb !< B's Begin result.
   integer(int32)             :: i  !< Counter.

   ! Titled: a title bar, a menu bar, every text and button kind, a child
   call igSetNextWindowPos(im_vec2(20.0_c_float, 20.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 20.0_c_float, 20.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(330.0_c_float, 430.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 330.0_c_float, 430.0_c_float, ImGuiCond_FirstUseEver)
   vg = igBegin('Titled' // c_null_char, c_null_ptr, int(ior(ImGuiWindowFlags_MenuBar, ImGuiWindowFlags_NoDocking), c_int))
   vb = ui_begin(ctx, 'Titled', ior(ImGuiWindowFlags_MenuBar, ImGuiWindowFlags_NoDocking))
   call check_l('Titled Begin', logical(vg), vb)
   call record_collapse()
   if (vb) then
      call igTextUnformatted('Plain text' // c_null_char, c_null_ptr)
      call ui_text(ctx, 'Plain text')
      call igPushStyleColor_Vec4(ImGuiCol_Text, im_vec4(1.0_c_float, 0.5_c_float, 0.25_c_float, 1.0_c_float))
      call igTextUnformatted('Coloured text' // c_null_char, c_null_ptr)
      call igPopStyleColor(1_c_int)
      call ui_text_colored(ctx, [1.0_c_float, 0.5_c_float, 0.25_c_float, 1.0_c_float], 'Coloured text')
      call igPushStyleColor_Vec4(ImGuiCol_Text, style_vec4(ImGuiCol_TextDisabled))
      call igTextUnformatted('Disabled text' // c_null_char, c_null_ptr)
      call igPopStyleColor(1_c_int)
      call ui_text_disabled(ctx, 'Disabled text')
      call igPushTextWrapPos(0.0_c_float)
      call igTextUnformatted('A wrapped text that goes on and on across the window, line after line, until it ends.' // &
                             c_null_char, c_null_ptr)
      call igPopTextWrapPos()
      call ui_text_wrapped(ctx, 'A wrapped text that goes on and on across the window, line after line, until it ends.')
      call igLabelText('Label' // c_null_char, '%s' // c_null_char, 'Value' // c_null_char)
      call ui_label_text(ctx, 'Label', 'Value')
      call igBulletText('%s' // c_null_char, 'Bullet text' // c_null_char)
      call ui_bullet_text(ctx, 'Bullet text')
      call igBullet()
      call ui_bullet(ctx)
      call igTextUnformatted('after a bullet' // c_null_char, c_null_ptr)
      call ui_text(ctx, 'after a bullet')
      call igSeparator()
      call ui_separator(ctx)
      call igSeparatorText('Section' // c_null_char)
      call ui_separator_text(ctx, 'Section')
      call igSeparatorText('A separator text label far too long for the narrow window it is drawn in##long' // c_null_char)
      call ui_separator_text(ctx, 'A separator text label far too long for the narrow window it is drawn in##long')
      call both_button('Normal')
      call both_same_line()
      call both_button('Hover me')
      call both_same_line()
      call both_button('Press me')
      call both_small('Small')
      call both_same_line()
      call both_arrow('##left', int(ImGuiDir_Left, int32))
      call both_same_line()
      call both_arrow('##right', int(ImGuiDir_Right, int32))
      call both_button('Wide##w', 120.0_c_float, 30.0_c_float)
      call both_invisible('inv', 60.0_c_float, 20.0_c_float)
      call both_same_line()
      call igDummy(im_vec2(40.0_c_float, 20.0_c_float))
      call ui_dummy(ctx, 40.0_c_float, 20.0_c_float)
      call igTextAligned(0.0_c_float, 120.0_c_float, '%s' // c_null_char, &
                         'An aligned text much longer than its width' // c_null_char)
      call ui_text_aligned(ctx, 0.0_c_float, 120.0_c_float, 'An aligned text much longer than its width')
      call igTextAligned(0.5_c_float, 200.0_c_float, '%s' // c_null_char, 'Centred' // c_null_char)
      call ui_text_aligned(ctx, 0.5_c_float, 200.0_c_float, 'Centred')
      ! a child with a border, scrolled by the wheel
      vg = igBeginChild_Str('child' // c_null_char, im_vec2(0.0_c_float, 80.0_c_float), int(ImGuiChildFlags_Borders, c_int), &
                            0_c_int)
      vb = ui_begin_child(ctx, 'child', 0.0_c_float, 80.0_c_float, ImGuiChildFlags_Borders)
      call check_l('child BeginChild', logical(vg), vb)
      call record('child', ui_window_rect(ctx%windows(ctx%current_window)))
      if (vb) then
         do i = 1_int32, 7_int32
            call igTextUnformatted('Child line ' // itoa(i) // c_null_char, c_null_ptr)
            call ui_text(ctx, 'Child line ' // itoa(i))
         enddo
      endif
      call igEndChild()
      call ui_end_child(ctx)
   endif
   call igEnd()
   call ui_end(ctx)
   ! Scrolled: both scrollbars
   call igSetNextWindowPos(im_vec2(370.0_c_float, 20.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 370.0_c_float, 20.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(220.0_c_float, 170.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 220.0_c_float, 170.0_c_float, ImGuiCond_FirstUseEver)
   vg = igBegin('Scrolled' // c_null_char, c_null_ptr, int(ior(ImGuiWindowFlags_HorizontalScrollbar, &
                ImGuiWindowFlags_NoDocking), c_int))
   vb = ui_begin(ctx, 'Scrolled', ior(ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_NoDocking))
   call check_l('Scrolled Begin', logical(vg), vb)
   if (vb) then
      do i = 1_int32, 16_int32
         if (f > NF0 .and. (i == 3_int32 .or. i == 7_int32)) call both_sampling(i == 3_int32)
         call igTextUnformatted('Line ' // itoa(i) // ' of a content wider than its window, to scroll' // c_null_char, &
                                c_null_ptr)
         call ui_text(ctx, 'Line ' // itoa(i) // ' of a content wider than its window, to scroll')
      enddo
   endif
   call igEnd()
   call ui_end(ctx)
   ! Collapsed
   call igSetNextWindowPos(im_vec2(370.0_c_float, 210.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 370.0_c_float, 210.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(200.0_c_float, 100.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 200.0_c_float, 100.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowCollapsed(.true._c_bool, ImGuiCond_FirstUseEver)
   call ui_set_next_window_collapsed(ctx, .true., ImGuiCond_FirstUseEver)
   vg = igBegin('Collapsed' // c_null_char, c_null_ptr, int(ImGuiWindowFlags_NoDocking, c_int))
   vb = ui_begin(ctx, 'Collapsed', ImGuiWindowFlags_NoDocking)
   call check_l('Collapsed Begin', logical(vg), vb)
   if (vb) then
      call igTextUnformatted('Hidden' // c_null_char, c_null_ptr)
      call ui_text(ctx, 'Hidden')
   endif
   call igEnd()
   call ui_end(ctx)
   ! Helpers: the render helpers called directly, the background and foreground lists on some frames
   call igSetNextWindowPos(im_vec2(370.0_c_float, 400.0_c_float), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, 370.0_c_float, 400.0_c_float, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(420.0_c_float, 190.0_c_float), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, 420.0_c_float, 190.0_c_float, ImGuiCond_FirstUseEver)
   vg = igBegin('Helpers' // c_null_char, c_null_ptr, int(ImGuiWindowFlags_NoDocking, c_int))
   vb = ui_begin(ctx, 'Helpers', ImGuiWindowFlags_NoDocking)
   call check_l('Helpers Begin', logical(vg), vb)
   if (vb) call helpers(f)
   call igEnd()
   call ui_end(ctx)
   ! Closable: a close button, closed at last
   if (open_b) then
      call igSetNextWindowPos(im_vec2(370.0_c_float, 260.0_c_float), ImGuiCond_FirstUseEver, &
                              im_vec2(0.0_c_float, 0.0_c_float))
      call ui_set_next_window_pos(ctx, 370.0_c_float, 260.0_c_float, ImGuiCond_FirstUseEver)
      call igSetNextWindowSize(im_vec2(230.0_c_float, 120.0_c_float), ImGuiCond_FirstUseEver)
      call ui_set_next_window_size(ctx, 230.0_c_float, 120.0_c_float, ImGuiCond_FirstUseEver)
      vg = igBegin('Closable' // c_null_char, c_loc(open_g), int(ImGuiWindowFlags_NoDocking, c_int))
      vb = ui_begin(ctx, 'Closable', ImGuiWindowFlags_NoDocking, open_b)
      call check_l('Closable Begin', logical(vg), vb)
      call record_close()
      if (vb) then
         call igTextUnformatted('A window with a close button' // c_null_char, c_null_ptr)
         call ui_text(ctx, 'A window with a close button')
         call both_button('Inside')
      endif
      call igEnd()
      call ui_end(ctx)
      call check_l('Closable open', logical(open_g), open_b)
   endif
   if (f < 0_int32) write(output_unit, '(A)') 'unreachable'
   endsubroutine script

   subroutine both_sampling(from_texture)
   !< FIGURE's sampler callback around a user image (`fig_texture_sampling(0, from_texture)`) on both sides.
   logical, intent(in) :: from_texture !< The texture's own filter (else the reset).

   call figure_ImDrawList_sampler(igGetWindowDrawList(), merge(1_c_int, 0_c_int, from_texture))
   call ui_fig_texture_sampling(ctx, from_texture)
   endsubroutine both_sampling

   subroutine cursors(k)
   !< The k-th frame after the script: the software cursor on both sides, its shape the k-th (from
   !< `ImGuiMouseCursor_None`, -1, to `ImGuiMouseCursor_NotAllowed`, 10, then again); two direct `RenderMouseCursor`
   !< calls, at a scale of CUR_SCALE and another shape (k = 3 and 5: culled outside the display; 7: an out-of-range
   !< shape, drawn as the arrow; 9: other colours).
   integer(int32), intent(in) :: k     !< Frame after the script, from 1.
   integer(int32)             :: shape !< Shape.
   real(c_float)              :: p(2)  !< A direct call's hot spot.
   real(c_float)              :: s     !< Its scale.
   integer(c_int32_t)         :: cf, cb, cs !< Its colours.

   io_raw(O_DRAW_CURSOR + 1_int32) = 1_c_int8_t
   ctx%mouse_draw_cursor = .true.
   shape = mod(k - 1_int32, 12_int32) - 1_int32
   call igSetMouseCursor(int(shape, c_int))
   call ui_set_mouse_cursor(ctx, shape)
   s = CUR_SCALE(mod(k - 1_int32, 5_int32) + 1_int32)
   p = [30.0_c_float + 33.0_c_float * real(k, c_float), 470.5_c_float + 15.25_c_float * real(mod(k, 3_int32), c_float)]
   if (k == 3_int32) p = [-100.0_c_float, -100.0_c_float]
   if (k == 5_int32) p = [real(W, c_float) + 3.0_c_float, 10.0_c_float]
   shape = mod(k + 4_int32, 11_int32)
   if (k == 7_int32) shape = 42_int32
   cf = UI_CURSOR_WHITE
   cb = UI_CURSOR_BLACK
   cs = UI_CURSOR_SHADOW
   if (k == 9_int32) then
      cf = rgba(250_int32, 200_int32, 40_int32, 255_int32)
      cb = rgba(20_int32, 40_int32, 160_int32, 200_int32)
      cs = rgba(200_int32, 0_int32, 0_int32, 90_int32)
   endif
   call igRenderMouseCursor(im_vec2(p(1), p(2)), s, int(shape, c_int), cf, cb, cs)
   call ui_render_mouse_cursor(ctx, p, s, shape, cf, cb, cs)
   shape = mod(k + 7_int32, 11_int32)
   p = [p(1) + 17.5_c_float, 150.25_c_float + 9.0_c_float * real(k, c_float)]
   call igRenderMouseCursor(im_vec2(p(1), p(2)), 1.5_c_float, int(shape, c_int), UI_CURSOR_WHITE, UI_CURSOR_BLACK, &
                            UI_CURSOR_SHADOW)
   call ui_render_mouse_cursor(ctx, p, 1.5_c_float, shape, UI_CURSOR_WHITE, UI_CURSOR_BLACK, UI_CURSOR_SHADOW)
   if (ctx%fg_frame == ctx%frame_count) ncursor_frames = ncursor_frames + 1_int32
   endsubroutine cursors

   subroutine helpers(f)
   !< The render helpers on both sides into the current window's list (Dear ImGui's at B's cursor, the same place).
   integer(int32), intent(in) :: f       !< Frame.
   type(c_ptr)                :: dl      !< Dear ImGui's list.
   real(c_float)              :: p(2)    !< Origin.
   real(c_float), target      :: cr(4)   !< A clip rect.
   integer(c_int32_t)         :: c1, c2, c3 !< Colours.
   integer(int32)             :: k       !< Counter.
   real(c_float)              :: x       !< Abscissa.

   dl = igGetWindowDrawList()
   p = ctx%windows(ctx%current_window)%cursor_pos
   c1 = rgba(220_int32, 90_int32, 40_int32, 255_int32)
   c2 = rgba(60_int32, 160_int32, 220_int32, 128_int32)
   c3 = rgba(240_int32, 240_int32, 200_int32, 200_int32)
   call igRenderFrame(im_vec2(p(1), p(2)), im_vec2(p(1) + 40.0_c_float, p(2) + 20.0_c_float), c1, .true._c_bool, &
                      0.0_c_float)
   call ui_render_frame(ctx, p(1), p(2), p(1) + 40.0_c_float, p(2) + 20.0_c_float, c1, .true., 0.0_c_float)
   call igRenderFrame(im_vec2(p(1) + 50.0_c_float, p(2)), im_vec2(p(1) + 90.0_c_float, p(2) + 20.0_c_float), c2, &
                      .false._c_bool, 5.0_c_float)
   call ui_render_frame(ctx, p(1) + 50.0_c_float, p(2), p(1) + 90.0_c_float, p(2) + 20.0_c_float, c2, .false., 5.0_c_float)
   call igRenderFrameBorder(im_vec2(p(1) + 100.0_c_float, p(2)), im_vec2(p(1) + 140.0_c_float, p(2) + 20.0_c_float), &
                            3.0_c_float)
   call ui_render_frame_border(ctx, p(1) + 100.0_c_float, p(2), p(1) + 140.0_c_float, p(2) + 20.0_c_float, 3.0_c_float)
   call igRenderArrow(dl, im_vec2(p(1) + 150.0_c_float, p(2)), c3, int(ImGuiDir_Up, c_int), 0.7_c_float)
   call ui_render_arrow(ctx, p(1) + 150.0_c_float, p(2), c3, int(ImGuiDir_Up, int32), 0.7_c_float)
   call igRenderArrow(dl, im_vec2(p(1) + 170.5_c_float, p(2) + 0.25_c_float), c1, int(ImGuiDir_Down, c_int), 1.3_c_float)
   call ui_render_arrow(ctx, p(1) + 170.5_c_float, p(2) + 0.25_c_float, c1, int(ImGuiDir_Down, int32), 1.3_c_float)
   call igRenderBullet(dl, im_vec2(p(1) + 200.0_c_float, p(2) + 10.0_c_float), c3)
   call ui_render_bullet(ctx, p(1) + 200.0_c_float, p(2) + 10.0_c_float, c3)
   call igRenderCheckMark(dl, im_vec2(p(1) + 210.0_c_float, p(2) + 2.0_c_float), c1, 14.0_c_float)
   call ui_render_check_mark(ctx, p(1) + 210.0_c_float, p(2) + 2.0_c_float, c1, 14.0_c_float)
   ! the progress bar's fill, square and rounded, at fills through the corners
   cr = [p(1) + 240.0_c_float, p(2), p(1) + 360.0_c_float, p(2) + 18.0_c_float]
   call igRenderRectFilledInRangeH(dl, im_rect(cr(1), cr(2), cr(3), cr(4)), c2, cr(1), cr(1) + 50.0_c_float, 0.0_c_float)
   call ui_render_rect_filled_in_range_h(ctx, cr, c2, cr(1), cr(1) + 50.0_c_float, 0.0_c_float)
   cr = [p(1), p(2) + 26.0_c_float, p(1) + 120.0_c_float, p(2) + 44.0_c_float]
   do k = 0_int32, 3_int32
      x = real(k, c_float) * 37.5_c_float + 2.0_c_float
      call igRenderRectFilledInRangeH(dl, im_rect(cr(1), cr(2), cr(3), cr(4)), c1, cr(1) + x * 0.1_c_float, &
                                      cr(1) + x, 6.0_c_float)
      call ui_render_rect_filled_in_range_h(ctx, cr, c1, cr(1) + x * 0.1_c_float, cr(1) + x, 6.0_c_float)
   enddo
   call igRenderRectFilledInRangeH(dl, im_rect(cr(1), cr(2), cr(3), cr(4)), c3, cr(1), cr(3), 6.0_c_float)
   call ui_render_rect_filled_in_range_h(ctx, cr, c3, cr(1), cr(3), 6.0_c_float)
   call igRenderRectFilledInRangeH(dl, im_rect(cr(1), cr(2), cr(3), cr(4)), c2, cr(1) + 100.0_c_float, cr(3) - 1.0_c_float, &
                                   6.0_c_float)
   call ui_render_rect_filled_in_range_h(ctx, cr, c2, cr(1) + 100.0_c_float, cr(3) - 1.0_c_float, 6.0_c_float)
   call igRenderColorRectWithAlphaCheckerboard(dl, im_vec2(p(1) + 130.0_c_float, p(2) + 26.0_c_float), &
                                               im_vec2(p(1) + 190.0_c_float, p(2) + 50.0_c_float), c2, 1.0_c_float, &
                                               6.0_c_float, im_vec2(0.0_c_float, 0.0_c_float), 0.0_c_float, 0_c_int)
   call ui_render_color_rect_with_alpha_checkerboard(ctx, [p(1) + 130.0_c_float, p(2) + 26.0_c_float], &
                                                     [p(1) + 190.0_c_float, p(2) + 50.0_c_float], c2, 1.0_c_float, &
                                                     6.0_c_float, [0.0_c_float, 0.0_c_float], 0.0_c_float, 0_c_int)
   call igRenderColorRectWithAlphaCheckerboard(dl, im_vec2(p(1) + 200.0_c_float, p(2) + 26.0_c_float), &
                                               im_vec2(p(1) + 263.0_c_float, p(2) + 51.0_c_float), c2, 0.5_c_float, &
                                               5.0_c_float, im_vec2(1.5_c_float, 2.0_c_float), 3.0_c_float, &
                                               int(ImDrawFlags_RoundTopLeft, c_int))
   call ui_render_color_rect_with_alpha_checkerboard(ctx, [p(1) + 200.0_c_float, p(2) + 26.0_c_float], &
                                                     [p(1) + 263.0_c_float, p(2) + 51.0_c_float], c2, 0.5_c_float, &
                                                     5.0_c_float, [1.5_c_float, 2.0_c_float], 3.0_c_float, &
                                                     int(ImDrawFlags_RoundTopLeft, c_int))
   call igRenderColorRectWithAlphaCheckerboard(dl, im_vec2(p(1) + 270.0_c_float, p(2) + 26.0_c_float), &
                                               im_vec2(p(1) + 300.0_c_float, p(2) + 50.0_c_float), c1, 1.0_c_float, &
                                               6.0_c_float, im_vec2(0.0_c_float, 0.0_c_float), 0.0_c_float, 0_c_int)
   call ui_render_color_rect_with_alpha_checkerboard(ctx, [p(1) + 270.0_c_float, p(2) + 26.0_c_float], &
                                                     [p(1) + 300.0_c_float, p(2) + 50.0_c_float], c1, 1.0_c_float, &
                                                     6.0_c_float, [0.0_c_float, 0.0_c_float], 0.0_c_float, 0_c_int)
   ! texts: clipped (fine clip), ellipsis, plain, hidden after ##, wrapped
   cr = [p(1) + 10.0_c_float, p(2) + 58.0_c_float, p(1) + 90.0_c_float, p(2) + 70.0_c_float]
   call igRenderTextClipped(im_vec2(p(1), p(2) + 56.0_c_float), im_vec2(p(1) + 120.0_c_float, p(2) + 76.0_c_float), &
                            'Clipped text that overflows' // c_null_char, c_null_ptr, c_null_ptr, &
                            im_vec2(0.5_c_float, 0.5_c_float), c_loc(cr))
   call ui_render_text_clipped(ctx, [p(1), p(2) + 56.0_c_float], [p(1) + 120.0_c_float, p(2) + 76.0_c_float], &
                               'Clipped text that overflows', align=[0.5_c_float, 0.5_c_float], clip=cr)
   call igRenderTextEllipsis(dl, im_vec2(p(1) + 130.0_c_float, p(2) + 58.0_c_float), &
                             im_vec2(p(1) + 230.0_c_float, p(2) + 76.0_c_float), p(1) + 250.0_c_float, &
                             'An ellipsis after a few words' // c_null_char, c_null_ptr, c_null_ptr)
   call ui_render_text_ellipsis(ctx, [p(1) + 130.0_c_float, p(2) + 58.0_c_float], &
                                [p(1) + 230.0_c_float, p(2) + 76.0_c_float], p(1) + 250.0_c_float, &
                                'An ellipsis after a few words')
   call igRenderText(im_vec2(p(1) + 260.0_c_float, p(2) + 58.0_c_float), 'Shown##hidden' // c_null_char, c_null_ptr, &
                     .true._c_bool)
   call ui_render_text(ctx, p(1) + 260.0_c_float, p(2) + 58.0_c_float, 'Shown##hidden', .true.)
   call igRenderText(im_vec2(p(1) + 320.0_c_float, p(2) + 58.0_c_float), 'All##of it' // c_null_char, c_null_ptr, &
                     .false._c_bool)
   call ui_render_text(ctx, p(1) + 320.0_c_float, p(2) + 58.0_c_float, 'All##of it', .false.)
   call igRenderTextWrapped(im_vec2(p(1), p(2) + 80.0_c_float), &
                            'Wrapped by the helper at a hundred and fifty pixels, three lines or so.' // c_null_char, &
                            c_null_ptr, 150.0_c_float)
   call ui_render_text_wrapped(ctx, p(1), p(2) + 80.0_c_float, &
                               'Wrapped by the helper at a hundred and fifty pixels, three lines or so.', 150.0_c_float)
   ! the navigation cursor (drawn for the focused ID only), around the last button clicked
   if (ctx%nav_id /= 0_int32) then
      cr = [p(1) + 170.0_c_float, p(2) + 84.0_c_float, p(1) + 230.0_c_float, p(2) + 104.0_c_float]
      call igRenderNavCursor(im_rect(cr(1), cr(2), cr(3), cr(4)), int(ctx%nav_id, c_int), &
                             int(UI_NAV_CURSOR_ALWAYS_DRAW, c_int), -1.0_c_float)
      call ui_render_nav_cursor(ctx, cr, ctx%nav_id, UI_NAV_CURSOR_ALWAYS_DRAW)
      cr = [p(1) + 250.0_c_float, p(2) + 84.0_c_float, p(1) + 300.0_c_float, p(2) + 104.0_c_float]
      call igRenderNavCursor(im_rect(cr(1), cr(2), cr(3), cr(4)), int(ctx%nav_id, c_int), &
                             int(ior(UI_NAV_CURSOR_ALWAYS_DRAW, UI_NAV_CURSOR_COMPACT), c_int), 2.0_c_float)
      call ui_render_nav_cursor(ctx, cr, ctx%nav_id, ior(UI_NAV_CURSOR_ALWAYS_DRAW, UI_NAV_CURSOR_COMPACT), 2.0_c_float)
      cr = [p(1) - 3.0_c_float, p(2) + 110.0_c_float, p(1) + 400.0_c_float, p(2) + 130.0_c_float]
      call igRenderNavCursor(im_rect(cr(1), cr(2), cr(3), cr(4)), int(ctx%nav_id, c_int), &
                             int(UI_NAV_CURSOR_ALWAYS_DRAW, c_int), 0.0_c_float)
      call ui_render_nav_cursor(ctx, cr, ctx%nav_id, UI_NAV_CURSOR_ALWAYS_DRAW, 0.0_c_float)
   endif
   ! the background list (frames 3 to 20) and the foreground one (frames 6 to 12)
   if (f >= 3_int32 .and. f <= 20_int32) then
      call ImDrawList_AddRectFilled(igGetBackgroundDrawList(c_null_ptr), im_vec2(5.0_c_float, 470.0_c_float), &
                                    im_vec2(300.0_c_float, 590.0_c_float), c2, 0.0_c_float, 0_c_int)
      call ui_background_draw_list(ctx)
      call ui_dl_add_rect_filled(ctx%bg_list, 5.0_c_float, 470.0_c_float, 300.0_c_float, 590.0_c_float, c2, 0.0_c_float, 0_c_int)
   endif
   if (f >= 6_int32 .and. f <= 12_int32) then
      call ImDrawList_AddRectFilled(igGetForegroundDrawList_ViewportPtr(c_null_ptr), im_vec2(300.0_c_float, 300.0_c_float), &
                                    im_vec2(420.0_c_float, 340.0_c_float), c3, 4.0_c_float, 0_c_int)
      call ui_foreground_draw_list(ctx)
      call ui_dl_add_rect_filled(ctx%fg_list, 300.0_c_float, 300.0_c_float, 420.0_c_float, 340.0_c_float, c3, 4.0_c_float, &
                                 0_c_int)
   endif
   call igDummy(im_vec2(400.0_c_float, 132.0_c_float))
   call ui_dummy(ctx, 400.0_c_float, 132.0_c_float)
   endsubroutine helpers

   pure function rgba(r, g, b, a) result(col)
   !< `IM_COL32(r, g, b, a)` as an `ImU32`'s bits.
   integer(int32), intent(in) :: r, g, b, a !< Components, 0 to 255.
   integer(c_int32_t)         :: col        !< Packed colour.
   integer(int64)             :: v          !< Unsigned value.

   v = int(r, int64) + 256_int64 * (int(g, int64) + 256_int64 * (int(b, int64) + 256_int64 * int(a, int64)))
   if (v > 2147483647_int64) v = v - 4294967296_int64
   col = int(v, c_int32_t)
   endfunction rgba

   subroutine record_collapse()
   !< The current window's collapse button recorded (B).
   real(c_float)  :: r(4) !< Rect.
   integer(int32) :: w    !< Window.

   w = ctx%current_window
   r(1) = ctx%windows(w)%pos(1) + ctx%windows(w)%window_border_size + ctx%style%frame_padding(1)
   r(2) = ctx%windows(w)%pos(2) + ctx%style%frame_padding(2)
   r(3) = r(1) + ctx%font_size
   r(4) = r(2) + ctx%font_size
   call record('#COLLAPSE', r)
   endsubroutine record_collapse

   subroutine record_close()
   !< The current window's close button recorded (B), as `CloseButton` places it.
   real(c_float)  :: r(4) !< Rect.
   real(c_float)  :: x1   !< Title bar's right inside the border.
   integer(int32) :: w    !< Window.

   w = ctx%current_window
   x1 = ctx%windows(w)%pos(1) + ctx%windows(w)%size_full(1) - ctx%windows(w)%window_border_size
   r(1) = x1 - ctx%style%frame_padding(1) - ctx%font_size
   r(2) = ctx%windows(w)%pos(2) + ctx%style%frame_padding(2)
   r(3) = r(1) + ctx%font_size
   r(4) = r(2) + ctx%font_size
   call record('#CLOSE', r)
   endsubroutine record_close

   subroutine record(label, r)
   !< Keep B's rect of an item by label.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         rec_rect(:, i) = r
         return
      endif
   enddo
   if (nrec >= MAXREC) return
   nrec = nrec + 1_int32
   rec_label(nrec) = label
   rec_rect(:, nrec) = r
   endsubroutine record

   subroutine both_button(label, sx, sy)
   !< Button on both sides.
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: sx    !< Width.
   real(c_float),    intent(in), optional :: sy    !< Height.
   real(c_float)                          :: s(2)  !< Size.
   logical(c_bool)                        :: pg    !< Dear ImGui's result.
   logical                                :: pb    !< B's result.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   pg = igButton(label // c_null_char, im_vec2(s(1), s(2)))
   pb = ui_button(ctx, label, s(1), s(2))
   call check_l(label // ' pressed', logical(pg), pb)
   if (pb) npressed = npressed + 1_int32
   call record(label, ctx%last_item_rect)
   endsubroutine both_button

   subroutine both_small(label)
   !< SmallButton on both sides.
   character(len=*), intent(in) :: label !< Label.
   logical(c_bool)              :: pg    !< Dear ImGui's result.
   logical                      :: pb    !< B's result.

   pg = igSmallButton(label // c_null_char)
   pb = ui_small_button(ctx, label)
   call check_l(label // ' pressed', logical(pg), pb)
   call record(label, ctx%last_item_rect)
   endsubroutine both_small

   subroutine both_arrow(label, dir)
   !< ArrowButton on both sides.
   character(len=*), intent(in) :: label !< Identifier.
   integer(int32),   intent(in) :: dir   !< Direction.
   logical(c_bool)              :: pg    !< Dear ImGui's result.
   logical                      :: pb    !< B's result.

   pg = igArrowButton(label // c_null_char, int(dir, c_int))
   pb = ui_arrow_button(ctx, label, dir)
   call check_l(label // ' pressed', logical(pg), pb)
   if (pb) npressed = npressed + 1_int32
   call record(label, ctx%last_item_rect)
   endsubroutine both_arrow

   subroutine both_invisible(label, sx, sy)
   !< InvisibleButton on both sides.
   character(len=*), intent(in) :: label !< Identifier.
   real(c_float),    intent(in) :: sx    !< Width.
   real(c_float),    intent(in) :: sy    !< Height.
   logical(c_bool)              :: pg    !< Dear ImGui's result.
   logical                      :: pb    !< B's result.

   pg = igInvisibleButton(label // c_null_char, im_vec2(sx, sy), 0_c_int)
   pb = ui_invisible_button(ctx, label, sx, sy)
   call check_l(label // ' pressed', logical(pg), pb)
   call record(label, ctx%last_item_rect)
   endsubroutine both_invisible

   subroutine both_same_line()
   !< SameLine() on both sides.

   call igSameLine(0.0_c_float, -1.0_c_float)
   call ui_same_line(ctx)
   endsubroutine both_same_line

   ! helpers

   function style_vec4(idx) result(v)
   !< Dear ImGui's style colour.
   integer(c_int), intent(in) :: idx !< `ImGuiCol_`.
   type(im_vec4)              :: v   !< Colour.
   type(im_vec4), pointer     :: p   !< Its storage.

   call c_f_pointer(igGetStyleColorVec4(idx), p)
   v = p
   endfunction style_vec4

   subroutine check_l(label, a, b)
   !< Two logicals equal.
   character(len=*), intent(in) :: label !< What.
   logical,          intent(in) :: a     !< Dear ImGui's.
   logical,          intent(in) :: b     !< B's.

   if (a .neqv. b) call fail(label // ' differs')
   endsubroutine check_l

   subroutine fail(msg)
   !< A failure (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_frame: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   pure function ftoa(x) result(s)
   !< A float as text.
   real(c_float), intent(in)     :: x !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=24)             :: b !< Buffer.

   write(b, '(ES15.8)') x
   s = trim(adjustl(b))
   endfunction ftoa

   function cname(name) result(s)
   !< A C string of a fixed buffer as a Fortran string.
   character(kind=c_char), intent(in) :: name(:) !< Buffer.
   character(len=:), allocatable      :: s       !< String.
   integer(int32)                     :: n       !< Length.

   n = 0_int32
   do while (n < size(name, kind=int32))
      if (name(n + 1_int32) == c_null_char) exit
      n = n + 1_int32
   enddo
   allocate(character(len=n) :: s)
   do n = 1_int32, len(s, kind=int32)
      s(n:n) = name(n)
   enddo
   endfunction cname

   function wchar(c) result(wc)
   !< A code point as `ImWchar` (unsigned 16 bits in a signed integer).
   integer(int32), intent(in) :: c  !< Code point.
   integer(c_int16_t)         :: wc !< `ImWchar`.

   wc = int(iand(c, 65535_int32) - 65536_int32 * (iand(c, 65535_int32) / 32768_int32), c_int16_t)
   endfunction wchar

   function rd_f32(raw, off) result(v)
   !< A float at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   real(c_float)                 :: v      !< Value.

   v = transfer(raw(off + 1:off + 4), v)
   endfunction rd_f32

   function rd_bool(raw, off) result(v)
   !< A bool at a byte offset.
   integer(c_int8_t), intent(in) :: raw(:) !< Bytes.
   integer(int32),    intent(in) :: off    !< Offset.
   logical                       :: v      !< Value.

   v = raw(off + 1) /= 0_c_int8_t
   endfunction rd_bool
endmodule figure_test_ui_frame_state

program figure_test_ui_frame
!< figure_test_ui_frame, the Fortran core draws its own frames: its draw lists and pictures against Dear ImGui's.
!<
!< szaghi/figure#15 P17-P18: see figure_test_ui_frame_state.
use figure_test_ui_frame_state, only : run

implicit none

call run()
endprogram figure_test_ui_frame
