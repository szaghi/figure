!< figure_ui_pop_harness, the side-by-side harness of the P22 tests (menus, tooltips, modals, drag and drop).
module figure_ui_pop_harness
!< figure_ui_pop_harness, the side-by-side harness of the P22 tests (menus, tooltips, modals, drag and drop).
!<
!< szaghi/figure#15 P22, Implementation B against Dear ImGui, the harness of figure_test_ui_menu, figure_test_ui_tooltip,
!< figure_test_ui_modal and figure_test_ui_dragdrop (figure_test_ui_popup's, shared). A headless application runs `nf`
!< frames at Dear ImGui's headless time step (1/60 s, read from its IO and given to B's `ui_new_frame`, so the hover
!< delays elapse alike); before each frame the test's `inject` queues the same mouse events to Dear ImGui's IO and to
!< B's context, then its `script` builds the same UI on both sides and compares what the frame returns. After each
!< frame's `Render` (the native layer's frame hook) Dear ImGui's draw data is compared with B's frame (`ui_render`), list
!< by list (commands, indices, vertices to the bit, texture coordinates mapped through each atlas's rectangles to 1e-3
!< texel), then the two pictures drawn by figure_render_cpu, pixel by pixel (no channel may differ by more than 2).
!<
!< The glyphs are loaded in an order (`GLYPHS`) that puts at either atlas's left border (x = 0: Dear ImGui's without a
!< padding column there) characters the UIs never show (`^=@$]<`, reported on the first frame): the CPU renderer's
!< bilinear sampling of such a glyph's left edge differs by a few levels, an atlas layout residual unrelated to what is
!< tested (figure_test_ui_popup's note).
!<
!< The helpers compare as they go (each difference counted and the first ones printed): `h_status` (the last item's
!< queries and rect, recorded by label for `h_aim`), `h_window_cmp` (the current window's position, size, scroll and
!< `Appearing`), `h_check_l`, `h_check_any_popup`, `h_pressed`; `h_both_*` make the same call on both sides.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_int, c_int16_t, &
                                        c_int32_t, c_int64_t, c_int8_t, c_loc, c_long_long, c_null_char, c_null_funptr, &
                                        c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real64
use figure, only : app_object
use figure_c_native, only : fig_set_frame_hook, fig_image_write
use figure_cimgui, only : im_vec2, igBegin, igEnd, igButton, igCalcTextSize, igGetDrawListSharedData, igGetFont,       &
                          igGetFontSize, igGetIO_Nil, igGetStyleColorVec4, igGetStyle, igSameLine, igSetNextWindowPos, &
                          igSetNextWindowSize, igTextUnformatted, igSelectable_Bool, igIsItemHovered, igIsItemActive,  &
                          igIsItemActivated, igIsItemDeactivated, igIsItemDeactivatedAfterEdit, igIsItemEdited,        &
                          igIsItemToggledOpen, igIsItemClicked, igIsItemVisible, igIsItemFocused, igGetItemRectMin,    &
                          igGetItemRectMax, igIsPopupOpen_Str, igGetWindowPos, igGetWindowSize, igGetScrollY,         &
                          igIsWindowAppearing, igSeparator
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiCol_COUNT, &
                                ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel
use figure_render, only : render_frame, render_texture
use figure_render_cpu, only : cpu_renderer
use figure_render_imgui, only : render_frame_from_imgui
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line, ui_get_window_pos, ui_get_window_size, ui_get_scroll_y
use figure_ui_popup, only : ui_is_popup_open
use figure_ui_render, only : ui_render, ui_set_font, ui_texture_of
use figure_ui_style, only : style_default_theme
use figure_ui_widgets, only : ui_text, ui_button, ui_separator
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_window, only : ui_new_frame, ui_end_frame, ui_begin, ui_end, ui_set_next_window_pos, ui_set_next_window_size

implicit none
private
public :: ctx, app, io_ptr, nfail, frame_now, nrec, h_frame_proc, bframe, owners
public :: h_run, h_fail, h_check_l, h_check_i, h_check_f, h_status, h_record, h_aim, h_has, h_rect, h_pos, h_btn, h_wheel
public :: h_window_cmp, h_check_any_popup, h_pressed, h_both_window, h_both_end, h_both_text, h_both_button
public :: h_both_same_line, h_both_separator, h_both_sel, h_wnd, itoa, ftoa, cstr_buf, h_summary_line
public :: QNAME, NQ, qtrue, npressed, nitems, nwin_cmp, nappearing, nopen_frames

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

abstract interface
   subroutine h_frame_proc(f)
   !< A test's per-frame procedure (its events, or its UI).
   import :: int32
   implicit none
   integer(int32), intent(in) :: f !< Frame.
   endsubroutine h_frame_proc
endinterface

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: MAXREC = 256_int32      !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 1024_int32    !< Texture rectangle pairs.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of the mapped texture coordinates.
integer(int32), parameter :: PIX_THRESHOLD = 2_int32 !< A pixel differs when a channel differs by more.
integer(int32), parameter :: OI_DISPLAY = 8_int32, OI_DT = 24_int32, OI_WANT_TEXT = 202_int32 !< ImGuiIO offsets.
integer(int32), parameter :: OI_RESIZE_EDGES = 101_int32, OI_MOVE_TITLE = 102_int32, OI_BY_PAGE = 104_int32 !< ...
integer(int32), parameter :: IO_SIZE = 3080_int32    !< sizeof(ImGuiIO).
integer(int32), parameter :: NQ = 10_int32           !< Item queries compared.
integer(int32), parameter :: ANY_POPUP = ior(ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel) !< Any popup.
character(len=*), parameter :: GLYPHS = 'abcdefg{i^|l]nopqrstuvwxyzABCDEFGH=J[LMN}PQRSTUV>~Y_@123/<67m9 .,;:!?''"#%&()k+-K5IW$0Z' &
                                        //'h4OX8*j' !< The characters the UIs use, loaded before the frames (ordered so
                                                    !< that those at either atlas's left border are never shown).
character(len=*), parameter :: QNAME(NQ) = [character(len=20) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'deactivated-edit', 'edited', 'toggled-open', 'clicked', 'visible', &
                                            'focused'] !< The queries' names.

type(app_object)           :: app               !< Application.
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: dframe            !< Dear ImGui's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
type(c_ptr)                :: io_ptr            !< Dear ImGui's IO.
integer(c_int8_t), pointer :: io_raw(:)         !< IO bytes.
type(c_ptr)                :: dfont             !< Dear ImGui's font.
character(len=40)          :: tag = 'figure_test_ui'  !< The test's name (messages' prefix).
logical                    :: armed = .false.   !< The hook compares this frame.
integer(int32)             :: nfail = 0_int32   !< Failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames compared.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
integer(int64)             :: nlists = 0_int64  !< Lists compared.
integer(int64)             :: ncmds = 0_int64   !< Commands compared.
integer(int64)             :: nvtx = 0_int64    !< Vertices compared.
integer(int64)             :: nidx = 0_int64    !< Indices compared.
integer(int64)             :: nglyphv = 0_int64 !< Vertices mapped through a glyph's rectangle.
integer(int64)             :: npix_bad = 0_int64 !< Pixels over the threshold, all frames.
integer(int64)             :: npix_diff = 0_int64 !< Pixels differing at all, all frames.
integer(int32)             :: max_pix = 0_int32 !< Largest channel difference.
real(c_float)              :: max_tex = 0.0_c_float !< Largest texel difference.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects (B's).
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npairs = 0_int32  !< Texture rectangle pairs.
real(c_float)              :: pd(4, MAXPAIR)    !< Dear ImGui's rectangles [texels].
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
real(c_float)              :: dtw, dth          !< Dear ImGui's texture size.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were compared.
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true (both agreeing).
integer(int32)             :: npressed = 0_int32 !< Widgets returning true (both agreeing).
integer(int32)             :: nwin_cmp = 0_int32 !< Windows compared (position, size, scroll, appearing).
integer(int32)             :: nappearing = 0_int32 !< Windows appearing (both agreeing).
integer(int32)             :: nopen_frames = 0_int32 !< Frames with a popup open (both agreeing).
character(kind=c_char), target :: cstr_buf(256) !< A C string.

contains
   subroutine h_run(name, nf, inject, script, rendered)
   !< The test's frames: the headless application, B's context set up as Dear ImGui's, `nf` frames of events and UI.
   character(len=*),        intent(in) :: name   !< Test's name.
   integer(int32),          intent(in) :: nf     !< Frames.
   procedure(h_frame_proc)             :: inject !< Events before a frame.
   procedure(h_frame_proc)             :: script !< UI of a frame.
   procedure(h_frame_proc), optional   :: rendered !< After B's `Render` of a frame (its draw data `bframe`, `owners`).
   integer(int32)                      :: f, s   !< Frame, status.

   tag = name
   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_ui_pop_harness: next_frame returned false headless'
   enddo
   io_ptr = igGetIO_Nil()
   call c_f_pointer(io_ptr, io_raw, [IO_SIZE])
   call setup()
   s = int(fig_set_frame_hook(c_funloc(hook)), int32)
   do f = 1_int32, nf
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => ui_texture_of
         if (present(rendered)) call rendered(f - 1_int32)
         armed = .true.
      endif
      if (.not. app%next_frame()) error stop 'figure_ui_pop_harness: next_frame returned false headless'
      armed = .false.
      call ui_new_frame(ctx, rd_f32(io_raw, OI_DT), rd_bool(io_raw, OI_WANT_TEXT))
      frame_now = f
      call script(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   armed = .true.
   if (.not. app%next_frame()) error stop 'figure_ui_pop_harness: next_frame returned false headless'
   armed = .false.
   s = int(fig_set_frame_hook(c_null_funptr), int32)
   call app%destroy()
   write(output_unit, '(2A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') trim(tag), ': frames compared ', nframes, ', lists ', nlists, &
      ', commands ', ncmds, ', vertices ', nvtx, ' (glyphs ', nglyphv, '), indices ', nidx
   write(output_unit, '(2A,ES10.3,A,I0,A,I0,A,I0,A,I0)') trim(tag), ': largest texel difference ', max_tex, &
      ', pixels differing ', npix_diff, ', over ', PIX_THRESHOLD, ': ', npix_bad, ', largest channel difference ', max_pix
   write(output_unit, '(2A,I0,A,I0,A,I0,A,I0,A,I0)') trim(tag), ': items queried ', nitems, ', pressed ', npressed, &
      ', windows compared ', nwin_cmp, ' (appearing ', nappearing, '), frames with a popup open ', nopen_frames
   do s = 1_int32, NQ
      write(output_unit, '(4A,I0)') trim(tag), ': query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   endsubroutine h_run

   function h_summary_line(nf) result(ok)
   !< The harness's own pass conditions: no failure, every frame compared, no pixel over the threshold, glyphs mapped.
   integer(int32), intent(in) :: nf !< Frames run.
   logical                    :: ok !< Passed.

   ok = nfail == 0_int32 .and. nframes >= nf - 2_int32 .and. npix_bad == 0_int64 .and. nglyphv > 0_int64
   write(output_unit, '(2A,I0)') trim(tag), ': failures ', nfail
   endfunction h_summary_line

   ! setup

   subroutine setup()
   !< B's context as Dear ImGui's: style (checked), fonts (Dear ImGui's current font's sources), display, configuration;
   !< the characters the UI uses loaded in both atlases.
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
   do k = 0_int32, int(ImGuiCol_COUNT, int32) - 1_int32
      call c_f_pointer(igGetStyleColorVec4(int(k, c_int)), col, [4])
      if (any(col /= ctx%style%colors(:, k))) call h_fail('style colour differs: ' // itoa(k))
   enddo
   ctx%display_size = [rd_f32(io_raw, OI_DISPLAY), rd_f32(io_raw, OI_DISPLAY + 4_int32)]
   ctx%config_windows_resize_from_edges = rd_bool(io_raw, OI_RESIZE_EDGES)
   ctx%config_windows_move_from_title_bar_only = rd_bool(io_raw, OI_MOVE_TITLE)
   ctx%config_scrollbar_scroll_by_page = rd_bool(io_raw, OI_BY_PAGE)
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
   enddo
   call atlas_set_density(ctx%atlas, bf, fp%density)
   call ui_set_font(ctx, bf, igGetFontSize())
   v = igCalcTextSize(GLYPHS // c_null_char, c_null_ptr, .false._c_bool, -1.0_c_float)
   ts = ui_calc_text_size(ctx, GLYPHS)
   if (v%x /= ts(1) .or. v%y /= ts(2)) call h_fail('the glyphs'' text size differs')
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
   if (nframes == 1_int32) call report_left_column()
   call compare_lists()
   call compare_pictures(int(width, int32), int(height, int32), clear)
   endsubroutine hook

   subroutine make_pairs()
   !< The texture rectangles of both atlases, paired: the white pixels and cursors, the lines', the corners', each
   !< glyph of B's bake at the font size with Dear ImGui's same glyph.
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

   subroutine report_left_column()
   !< The glyphs at either atlas's left border (x = 0: Dear ImGui's without a padding column there): their left edges
   !< are sampled differently by the CPU renderer, so `GLYPHS` is ordered for them to be characters the UIs never show.
   !< With FIGURE_TEST_UI_POP_PROBE set the run stops here (the order's search).
   integer(int32)    :: p      !< Pair.
   integer(int32)    :: nd, nb !< Characters found.
   integer(int32)    :: n      !< Environment variable's length.
   character(len=32) :: sd, sb !< Dear ImGui's, B's.

   sd = ''
   sb = ''
   nd = 0_int32
   nb = 0_int32
   do p = 1_int32, npairs
      if (pk(p) <= 32_int32 .or. pk(p) >= 127_int32) cycle
      if (pd(1, p) < 0.5_c_float .and. nd < 32_int32) then
         nd = nd + 1_int32
         sd(nd:nd) = achar(pk(p))
      endif
      if (pb(1, p) < 0.5_c_float .and. nb < 32_int32) then
         nb = nb + 1_int32
         sb(nb:nb) = achar(pk(p))
      endif
   enddo
   write(output_unit, '(4A)') trim(tag), ': glyphs at the left border of Dear ImGui''s atlas "', sd(1:nd), '"'
   write(output_unit, '(4A)') trim(tag), ': glyphs at the left border of B''s atlas "', sb(1:nb), '"'
   call get_environment_variable('FIGURE_TEST_UI_POP_PROBE', length=n)
   if (n > 0_int32) stop 'figure_ui_pop_harness: probe done'
   endsubroutine report_left_column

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
   integer(int32)       :: l, c, j, p, q !< List, command, counters, pairs.
   real(c_float)        :: dt(2), bt(2), e  !< Texels, difference.
   character(len=64)    :: who              !< The list's window.

   if (dframe%nlists /= bframe%nlists) then
      call h_fail('frame ' // itoa(nframes) // ': lists (Dear, B) ' // itoa(dframe%nlists) // ' ' // itoa(bframe%nlists))
      do l = 1_int32, bframe%nlists
         if (nprint < 60_int32) write(output_unit, '(2A)') '   B list: ', trim(owner_name(owners(l)))
      enddo
      return
   endif
   do l = 1_int32, dframe%nlists
      nlists = nlists + 1_int32
      who = 'frame ' // itoa(nframes) // ' ' // owner_name(owners(l))
      associate(a => dframe%lists(l), b => bframe%lists(l))
      if (a%ncmd /= b%ncmd .or. size(a%vtx) /= size(b%vtx) .or. size(a%idx) /= size(b%idx)) then
         call h_fail(trim(who) // ': commands, vertices, indices (Dear, B) ' // itoa(a%ncmd) // ' ' // itoa(b%ncmd) // ' ' // &
                     itoa(size(a%vtx, kind=int32)) // ' ' // itoa(size(b%vtx, kind=int32)) // ' ' // &
                     itoa(size(a%idx, kind=int32)) // ' ' // itoa(size(b%idx, kind=int32)))
         call dump_cmds(a, b)
         cycle
      endif
      do c = 1_int32, a%ncmd
         ncmds = ncmds + 1_int32
         if (any(a%clip(:, c) /= b%clip(:, c)) .or. a%vtx_offset(c) /= b%vtx_offset(c) .or. &
             a%idx_offset(c) /= b%idx_offset(c) .or. a%count(c) /= b%count(c)) then
            call h_fail(trim(who) // ': command ' // itoa(c))
            call dump_cmds(a, b)
            exit
         endif
         if (.not. c_associated(a%tex_data(c)) .or. .not. c_associated(b%tex_data(c), ctx%atlas_ref)) &
            call h_fail(trim(who) // ': the texture of command ' // itoa(c))
      enddo
      do j = 1_int32, size(a%idx, kind=int32)
         nidx = nidx + 1_int64
         if (a%idx(j) /= b%idx(j)) then
            call h_fail(trim(who) // ': index ' // itoa(j))
            exit
         endif
      enddo
      do j = 1_int32, size(a%vtx, kind=int32)
         nvtx = nvtx + 1_int64
         if (a%vtx(j)%x /= b%vtx(j)%x .or. a%vtx(j)%y /= b%vtx(j)%y .or. a%vtx(j)%col /= b%vtx(j)%col) then
            call h_fail(trim(who) // ': vertex ' // itoa(j) // ' ' // ftoa(a%vtx(j)%x) // ' ' // ftoa(a%vtx(j)%y) // ' ' // &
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
            call h_fail(trim(who) // ': vertex ' // itoa(j) // ': B''s texture coordinates in no rectangle')
            exit
         endif
         if (pk(q) /= 0_int32) nglyphv = nglyphv + 1_int64
         e = max(abs((dt(1) - pd(1, q)) - (bt(1) - pb(1, q))), abs((dt(2) - pd(2, q)) - (bt(2) - pb(2, q))))
         max_tex = max(max_tex, e)
         if (e > TOL) then
            call h_fail(trim(who) // ': vertex ' // itoa(j) // ': texture coordinates differ by ' // ftoa(e) // &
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
      if (c <= a%ncmd) write(output_unit, '(A,I3,4F9.2,3(1X,I0))') '   Dear', c, a%clip(:, c), a%vtx_offset(c), &
         a%idx_offset(c), a%count(c)
      if (c <= b%ncmd) write(output_unit, '(A,I3,4F9.2,3(1X,I0))') '   B   ', c, b%clip(:, c), b%vtx_offset(c), &
         b%idx_offset(c), b%count(c)
   enddo
   endsubroutine dump_cmds

   subroutine compare_pictures(width, height, clear)
   !< Both frames drawn by the CPU renderer; the pixels compared (dumped with FIGURE_TEST_UI_POP_DUMP set).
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
   if (nbad > 0_int32) call h_fail('frame ' // itoa(nframes) // ': pixels over the threshold ' // itoa(nbad))
   call get_environment_variable('FIGURE_TEST_UI_POP_DUMP', dir, dl)
   if (dl > 0_int32 .and. (nbad > 0_int32 .or. mod(nframes, 10_int32) == 1_int32)) then
      path = dir(1:dl) // '/' // trim(tag) // '_frame' // itoa(nframes) // '_dear.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rd), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
      path = dir(1:dl) // '/' // trim(tag) // '_frame' // itoa(nframes) // '_b.png'
      st = int(fig_image_write(path, len(path, kind=c_int), c_loc(rb), 3_c_int, int(width, c_int), int(height, c_int), &
                               0_c_int), int32)
   endif
   endsubroutine compare_pictures

   function owner_name(w) result(s)
   !< A list's owner.
   integer(int32), intent(in) :: w !< Window (0: background, -1: foreground).
   character(len=64)          :: s !< Name.

   if (w == 0_int32) then
      s = 'background'
   elseif (w < 0_int32) then
      s = 'foreground'
   else
      s = ctx%windows(w)%name
   endif
   endfunction owner_name

   ! events

   subroutine h_pos(x, y)
   !< A mouse move to both.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call ImGuiIO_AddMousePosEvent(io_ptr, x, y)
   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine h_pos

   subroutine h_btn(button, down)
   !< A button event (0 left, 1 right) to both.
   integer(int32), intent(in) :: button !< Button.
   logical,        intent(in) :: down   !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(io_ptr, int(button, c_int), logical(down, c_bool))
   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine h_btn

   subroutine h_wheel(x, y)
   !< A wheel event to both.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call ImGuiIO_AddMouseWheelEvent(io_ptr, x, y)
   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine h_wheel

   function h_has(label) result(yes)
   !< An item of a label recorded.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: yes   !< Recorded.
   integer(int32)               :: i     !< Counter.

   yes = .false.
   do i = 1_int32, nrec
      if (rec_label(i) == label) yes = .true.
   enddo
   endfunction h_has

   function h_rect(label) result(r)
   !< The rect recorded for a label (zeros: none).
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   endfunction h_rect

   subroutine h_aim(label, fx, fy, dx, dy)
   !< The mouse to a recorded item (at fractions of its rect, or offsets from its upper-left corner).
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: fx    !< Fraction of the width (default 0.5).
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height (default 0.5).
   real(c_float),    intent(in), optional :: dx    !< Offset from the left [pixels] (instead of `fx`).
   real(c_float),    intent(in), optional :: dy    !< Offset from the top [pixels] (instead of `fy`).
   real(c_float)                          :: r(4), p(2) !< Rect, position.

   r = h_rect(label)
   if (all(r == 0.0_c_float)) call h_fail('the script aims at an item never recorded: ' // label)
   p = [r(1) + (r(3) - r(1)) * 0.5_c_float, r(2) + (r(4) - r(2)) * 0.5_c_float]
   if (present(fx)) p(1) = r(1) + (r(3) - r(1)) * fx
   if (present(fy)) p(2) = r(2) + (r(4) - r(2)) * fy
   if (present(dx)) p(1) = r(1) + dx
   if (present(dy)) p(2) = r(2) + dy
   call h_pos(p(1), p(2))
   endsubroutine h_aim

   function h_wnd(name) result(w)
   !< B's window of a name (0: none).
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   endfunction h_wnd

   ! the same calls on both sides

   subroutine h_both_window(name, x, y, sx, sy, vg, vb, flags)
   !< `Begin` of a window placed and sized once.
   character(len=*), intent(in)           :: name   !< Name.
   real(c_float),    intent(in)           :: x, y   !< Position.
   real(c_float),    intent(in)           :: sx, sy !< Size.
   logical,          intent(out)          :: vg     !< Dear ImGui's result.
   logical,          intent(out)          :: vb     !< B's result.
   integer(int32),   intent(in), optional :: flags  !< Window flags added (`NoDocking` always).
   integer(int32)                         :: f      !< Flags.

   f = ImGuiWindowFlags_NoDocking
   if (present(flags)) f = ior(f, flags)
   call igSetNextWindowPos(im_vec2(x, y), ImGuiCond_FirstUseEver, im_vec2(0.0_c_float, 0.0_c_float))
   call ui_set_next_window_pos(ctx, x, y, ImGuiCond_FirstUseEver)
   call igSetNextWindowSize(im_vec2(sx, sy), ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, sx, sy, ImGuiCond_FirstUseEver)
   vg = logical(igBegin(name // c_null_char, c_null_ptr, int(f, c_int)))
   vb = ui_begin(ctx, name, f)
   call h_check_l(name // ' Begin', vg, vb)
   endsubroutine h_both_window

   subroutine h_both_end()
   !< `End` on both sides.

   call igEnd()
   call ui_end(ctx)
   endsubroutine h_both_end

   subroutine h_both_text(text)
   !< `TextUnformatted(text)` (its rect recorded).
   character(len=*), intent(in) :: text !< Text.

   call igTextUnformatted(text // c_null_char, c_null_ptr)
   call ui_text(ctx, text)
   call h_record(text, ctx%last_item_rect)
   endsubroutine h_both_text

   function h_both_button(label) result(res)
   !< `Button(label)`, compared; its result.
   character(len=*), intent(in) :: label  !< Label.
   logical                      :: res    !< Pressed (both).
   logical                      :: pg, pb !< Results.

   pg = logical(igButton(label // c_null_char, im_vec2(0.0_c_float, 0.0_c_float)))
   pb = ui_button(ctx, label)
   call h_pressed(label, pg, pb)
   call h_status(label)
   res = pg .and. pb
   endfunction h_both_button

   function h_both_sel(label, selected) result(res)
   !< `Selectable(label, selected)`, compared; its result.
   character(len=*), intent(in)           :: label    !< Label.
   logical,          intent(in), optional :: selected !< Selected.
   logical                                :: res      !< Pressed (both).
   logical                                :: pg, pb   !< Results.
   logical                                :: sel      !< Selected.

   sel = .false.
   if (present(selected)) sel = selected
   pg = logical(igSelectable_Bool(label // c_null_char, logical(sel, c_bool), 0_c_int, im_vec2(0.0_c_float, 0.0_c_float)))
   pb = ui_selectable(ctx, label, sel)
   call h_pressed(label, pg, pb)
   call h_status(label)
   res = pg .and. pb
   endfunction h_both_sel

   subroutine h_both_same_line(offset)
   !< `SameLine(offset)` on both sides.
   real(c_float), intent(in), optional :: offset !< Offset from the window's left (default 0: after the item).
   real(c_float)                       :: o      !< Offset.

   o = 0.0_c_float
   if (present(offset)) o = offset
   call igSameLine(o, -1.0_c_float)
   call ui_same_line(ctx, o)
   endsubroutine h_both_same_line

   subroutine h_both_separator()
   !< `Separator()` on both sides.

   call igSeparator()
   call ui_separator(ctx)
   endsubroutine h_both_separator

   ! checks

   subroutine h_check_any_popup(where, count)
   !< `IsPopupOpen("", AnyPopupId | AnyPopupLevel)` on both sides.
   character(len=*), intent(in) :: where !< Where.
   logical,          intent(in) :: count !< Count the frame when open.
   logical                      :: pg, pb !< Results.

   pg = logical(igIsPopupOpen_Str(c_null_char, int(ANY_POPUP, c_int)))
   pb = ui_is_popup_open(ctx, '', ANY_POPUP)
   if (pg .neqv. pb) then
      call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': IsPopupOpen(any) differs (Dear ' // merge('T', 'F', pg) // &
                  ')')
   elseif (pb .and. count) then
      nopen_frames = nopen_frames + 1_int32
   endif
   endsubroutine h_check_any_popup

   subroutine h_window_cmp(label)
   !< The current window's position, size, scroll and `Appearing` compared; its rect recorded.
   character(len=*), intent(in) :: label !< Label.
   type(im_vec2)                :: p, s  !< Dear ImGui's position, size.
   real(c_float)                :: bp(2), bs(2) !< B's.
   logical                      :: ag    !< Dear ImGui's Appearing.

   p = igGetWindowPos()
   s = igGetWindowSize()
   bp = ui_get_window_pos(ctx)
   bs = ui_get_window_size(ctx)
   nwin_cmp = nwin_cmp + 1_int32
   if (p%x /= bp(1) .or. p%y /= bp(2) .or. s%x /= bs(1) .or. s%y /= bs(2)) &
      call h_fail('frame ' // itoa(frame_now) // ' ' // label // ': position, size (Dear) ' // ftoa(p%x) // ' ' // &
                  ftoa(p%y) // ' ' // ftoa(s%x) // ' ' // ftoa(s%y) // ' (B) ' // ftoa(bp(1)) // ' ' // ftoa(bp(2)) // ' ' // &
                  ftoa(bs(1)) // ' ' // ftoa(bs(2)))
   if (igGetScrollY() /= ui_get_scroll_y(ctx)) call h_fail('frame ' // itoa(frame_now) // ' ' // label // &
                                                           ': scroll differs')
   ag = logical(igIsWindowAppearing())
   if (ag .neqv. ctx%windows(ctx%current_window)%appearing) then
      call h_fail('frame ' // itoa(frame_now) // ' ' // label // ': Appearing differs')
   elseif (ag) then
      nappearing = nappearing + 1_int32
   endif
   call h_record(label, ui_window_rect(ctx%windows(ctx%current_window)))
   endsubroutine h_window_cmp

   subroutine h_status(label)
   !< The last item's queries and rect compared; the rect recorded for the script.
   character(len=*), intent(in) :: label !< The item.
   logical                      :: qg(NQ), qb(NQ) !< Dear ImGui's and B's answers.
   type(im_vec2)                :: vmin, vmax     !< Dear ImGui's rect.
   integer(int32)               :: k              !< Query.

   qg(1) = logical(igIsItemHovered(0_c_int))
   qb(1) = ui_is_item_hovered(ctx)
   qg(2) = logical(igIsItemActive())
   qb(2) = ui_is_item_active(ctx)
   qg(3) = logical(igIsItemActivated())
   qb(3) = ui_is_item_activated(ctx)
   qg(4) = logical(igIsItemDeactivated())
   qb(4) = ui_is_item_deactivated(ctx)
   qg(5) = logical(igIsItemDeactivatedAfterEdit())
   qb(5) = ui_is_item_deactivated_after_edit(ctx)
   qg(6) = logical(igIsItemEdited())
   qb(6) = ui_is_item_edited(ctx)
   qg(7) = logical(igIsItemToggledOpen())
   qb(7) = ui_is_item_toggled_open(ctx)
   qg(8) = logical(igIsItemClicked(0_c_int))
   qb(8) = ui_is_item_clicked(ctx, 0_int32)
   qg(9) = logical(igIsItemVisible())
   qb(9) = ui_is_item_visible(ctx)
   qg(10) = logical(igIsItemFocused())
   qb(10) = ui_is_item_focused(ctx)
   nitems = nitems + 1_int64
   do k = 1_int32, NQ
      if (qg(k) .neqv. qb(k)) then
         call h_fail('frame ' // itoa(frame_now) // ' ' // label // ': ' // trim(QNAME(k)) // ' differs (Dear ' // &
                     merge('T', 'F', qg(k)) // ')')
      elseif (qb(k)) then
         qtrue(k) = qtrue(k) + 1_int32
      endif
   enddo
   vmin = igGetItemRectMin()
   vmax = igGetItemRectMax()
   if (vmin%x /= ctx%last_item_rect(1) .or. vmin%y /= ctx%last_item_rect(2) .or. vmax%x /= ctx%last_item_rect(3) .or. &
       vmax%y /= ctx%last_item_rect(4)) call h_fail('frame ' // itoa(frame_now) // ' ' // label // ': item rect differs ' // &
       ftoa(vmin%x) // ' ' // ftoa(vmin%y) // ' ' // ftoa(vmax%x) // ' ' // ftoa(vmax%y) // ' B ' // &
       ftoa(ctx%last_item_rect(1)) // ' ' // ftoa(ctx%last_item_rect(2)) // ' ' // ftoa(ctx%last_item_rect(3)) // ' ' // &
       ftoa(ctx%last_item_rect(4)))
   call h_record(label, ctx%last_item_rect)
   endsubroutine h_status

   subroutine h_pressed(label, pg, pb)
   !< A widget's results compared; counted when true.
   character(len=*), intent(in) :: label !< The widget.
   logical,          intent(in) :: pg    !< Dear ImGui's.
   logical,          intent(in) :: pb    !< B's.

   if (pg .neqv. pb) then
      call h_fail('frame ' // itoa(frame_now) // ' ' // label // ': the result differs (Dear ' // merge('T', 'F', pg) // ')')
   elseif (pb) then
      npressed = npressed + 1_int32
   endif
   endsubroutine h_pressed

   subroutine h_record(label, r)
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
   endsubroutine h_record

   subroutine h_check_l(label, a, b)
   !< Two logicals equal.
   character(len=*), intent(in) :: label !< What.
   logical,          intent(in) :: a     !< Dear ImGui's.
   logical,          intent(in) :: b     !< B's.

   if (a .neqv. b) call h_fail('frame ' // itoa(frame_now) // ' ' // label // ' differs (Dear ' // merge('T', 'F', a) // ')')
   endsubroutine h_check_l

   subroutine h_check_i(label, a, b)
   !< Two integers equal.
   character(len=*), intent(in) :: label !< What.
   integer(int32),   intent(in) :: a     !< Dear ImGui's.
   integer(int32),   intent(in) :: b     !< B's.

   if (a /= b) call h_fail('frame ' // itoa(frame_now) // ' ' // label // ' differs (Dear, B) ' // itoa(a) // ' ' // itoa(b))
   endsubroutine h_check_i

   subroutine h_check_f(label, a, b)
   !< Two floats equal to the bit.
   character(len=*), intent(in) :: label !< What.
   real(c_float),    intent(in) :: a     !< Dear ImGui's.
   real(c_float),    intent(in) :: b     !< B's.

   if (a /= b) call h_fail('frame ' // itoa(frame_now) // ' ' // label // ' differs (Dear, B) ' // ftoa(a) // ' ' // ftoa(b))
   endsubroutine h_check_f

   subroutine h_fail(msg)
   !< A failure (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(3A)') trim(tag), ': FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine h_fail

   ! helpers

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
endmodule figure_ui_pop_harness
