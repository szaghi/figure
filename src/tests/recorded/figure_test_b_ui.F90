!< figure_test_b_ui, the common setup and frame checks of the recorded tests of implementation B's core.
module figure_test_b_ui
!< figure_test_b_ui, the common setup and frame checks of the recorded tests of implementation B's core.
!<
!< szaghi/figure#15 P27 (K12). The side-by-side tests of B's core set B's context up from Dear ImGui's (its IO's
!< configuration, its current font's sources) and compared each frame's draw data and picture with Dear ImGui's. Without
!< that oracle the recorded tests set B's context up as Dear ImGui's was, from the headless application (its context's
!< default font, with the sources and the configuration Dear ImGui's had), and check the frames with figure_test_expect:
!< - `b_ui_setup`: the dark style, the display, Dear ImGui's default IO configuration on Linux (the recordings' platform:
!<   `ConfigMacOSXBehaviors` off on every platform), the default font, the characters the test's UI uses loaded in that
!<   order (the atlas layout the recordings' texture coordinates keep) and their text size checked
!<   (`glyphs: text size`), the ellipsis loaded;
!< - `b_ui_linux_keys`: a context's keyboard as Dear ImGui's on Linux (the recordings' platform), on every platform:
!<   `ConfigMacOSXBehaviors` off (no Cmd/Ctrl swap, no Ctrl+click as a right click, Ctrl chords typing no character
!<   on their own) and Ctrl+Tab, Ctrl+Shift+Tab the window list's keys (Dear ImGui sets them from the flag when the
!<   context is made: Super+Tab on macOS, which the flag off would leave unreachable). The tests that drive Ctrl call it
!<   on their context (B's, or the application's `cs_ctx`); macOS's own behaviour is figure_test_ui_macos's;
!< - `b_ui_drawdata`: a frame's draw data checked (`expect_drawdata`, label `f<n> frame`);
!< - `b_ui_picture`: a frame drawn by figure_render_cpu (the headless application's clear colour) and checked
!<   (`expect_picture`).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int8, int32
use figure_cimgui_enums, only : ImGuiKey_Tab, ImGuiMod_Ctrl, ImGuiMod_Shift
use figure_core_state, only : cs_ctx, cs_font_default
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_test_expect, only : expect, expect_drawdata, expect_picture
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_find_glyph
use figure_ui_context, only : ui_context, ui_calc_text_size
use figure_ui_render, only : ui_set_font
use figure_ui_style, only : style_default_theme

implicit none
private
public :: B_DT, B_CLEAR, b_ui_setup, b_ui_linux_keys, b_ui_drawdata, b_ui_picture, b_itoa

real(c_float), parameter :: B_DT = 1.0_c_float / 60.0_c_float !< The headless time step [s] (Dear ImGui's io.DeltaTime).
real(c_float), parameter :: B_CLEAR(3) = [20.0_c_float, 18.0_c_float, 15.0_c_float] / 255.0_c_float !< The pictures'
                                                                   !< clear colour (the headless application's).

contains
   subroutine b_ui_setup(ctx, width, height, glyphs)
   !< B's context as Dear ImGui's was: the dark style, the display, the IO configuration, the application's default font
   !< (its sources' bytes and configuration), the characters `glyphs` loaded in that order (their text size checked),
   !< then the ellipsis. The headless application must be running (its context gives the font).
   type(ui_context), intent(inout) :: ctx    !< B's context.
   integer(int32),   intent(in)    :: width  !< Display width [pixels].
   integer(int32),   intent(in)    :: height !< Display height [pixels].
   character(len=*), intent(in)    :: glyphs !< The characters the UI uses.
   type(font_config)               :: cfg    !< Configuration.
   real(c_float)                   :: ts(2)  !< Size.
   integer(int32)                  :: df     !< The application's default font.
   integer(int32)                  :: j, s, g, bf, bk !< Counters, source, font, bake.

   if (.not. allocated(cs_ctx)) error stop 'figure_test_b_ui: the application has no context'
   call style_default_theme(ctx%style, 1.0_c_float)
   ctx%display_size = [real(width, c_float), real(height, c_float)]
   ctx%config_windows_resize_from_edges = .true.
   ctx%config_windows_move_from_title_bar_only = .false.
   ctx%config_scrollbar_scroll_by_page = .true.
   ctx%config_input_text_cursor_blink = .true.
   ctx%config_input_text_enter_keep_active = .false.
   call b_ui_linux_keys(ctx)
   df = max(cs_font_default, 1_int32)
   call atlas_init(ctx%atlas)
   bf = 0_int32
   associate(at => cs_ctx%atlas)
   do j = 1_int32, at%font(df)%nsrc
      s = at%font(df)%src(j)
      associate(c => at%src(s)%cfg)
      cfg = font_config()
      cfg%name = c%name
      cfg%merge_mode = c%merge_mode
      cfg%pixel_snap_h = c%pixel_snap_h
      cfg%oversample_h = c%oversample_h
      cfg%oversample_v = c%oversample_v
      cfg%ellipsis_char = c%ellipsis_char
      cfg%size_pixels = c%size_pixels
      cfg%glyph_offset = c%glyph_offset
      cfg%glyph_min_advance_x = c%glyph_min_advance_x
      cfg%glyph_max_advance_x = c%glyph_max_advance_x
      cfg%glyph_extra_advance_x = c%glyph_extra_advance_x
      cfg%font_no = c%font_no
      cfg%rasterizer_multiply = c%rasterizer_multiply
      cfg%rasterizer_density = c%rasterizer_density
      cfg%extra_size_scale = c%extra_size_scale
      cfg%flags = c%flags
      endassociate
      if (cfg%merge_mode) cfg%dst_font = bf
      g = atlas_add_font(ctx%atlas, at%src(s)%data, 0.0_c_float, cfg)
      if (j == 1_int32) bf = g
   enddo
   call atlas_set_density(ctx%atlas, bf, at%font(df)%density)
   endassociate
   call ui_set_font(ctx, bf, cs_ctx%font_size)
   ts = ui_calc_text_size(ctx, glyphs)
   call expect('glyphs: text size', ts)
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   endsubroutine b_ui_setup

   subroutine b_ui_linux_keys(ctx)
   !< A context's keyboard as Dear ImGui's on Linux, the recordings' platform: `ConfigMacOSXBehaviors` off, Ctrl+Tab and
   !< Ctrl+Shift+Tab the window list's keys.
   type(ui_context), intent(inout) :: ctx !< B's context.

   ctx%io%config_mac_osx_behaviors = .false.
   ctx%config_nav_windowing_key_next = ior(int(ImGuiMod_Ctrl, int32), int(ImGuiKey_Tab, int32))
   ctx%config_nav_windowing_key_prev = ior(ior(int(ImGuiMod_Ctrl, int32), int(ImGuiMod_Shift, int32)), &
                                           int(ImGuiKey_Tab, int32))
   endsubroutine b_ui_linux_keys

   subroutine b_ui_drawdata(n, frame)
   !< Frame `n`'s draw data checked (label `f<n> frame`).
   integer(int32),     intent(in) :: n     !< Frame.
   type(render_frame), intent(in) :: frame !< Draw data.

   call expect_drawdata('f' // b_itoa(n) // ' frame', frame)
   endsubroutine b_ui_drawdata

   subroutine b_ui_picture(label, frame, width, height, clear)
   !< A frame drawn by the CPU renderer and checked as a picture.
   character(len=*),   intent(in)           :: label    !< Label.
   type(render_frame), intent(in)           :: frame    !< Draw data (its `texture_of` set).
   integer(int32),     intent(in)           :: width    !< Width [pixels].
   integer(int32),     intent(in)           :: height   !< Height [pixels].
   real(c_float),      intent(in), optional :: clear(3) !< Clear colour (default `B_CLEAR`).
   type(cpu_renderer)                       :: cpu      !< The CPU renderer.
   integer(int8), allocatable               :: rb(:)    !< Picture.
   real(c_float)                            :: cc(3)    !< Clear colour.

   cc = B_CLEAR
   if (present(clear)) cc = clear
   allocate(rb(3 * width * height))
   call cpu%render(frame, width, height, cc, rb)
   call expect_picture(label, rb, width, height)
   endsubroutine b_ui_picture

   pure function b_itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction b_itoa
endmodule figure_test_b_ui
