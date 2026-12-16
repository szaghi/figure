!< figure_core_loop, what the frame loop asks of the core: the context, its io, its input, its frame, its textures.
module figure_core_loop
!< figure_core_loop, what the frame loop asks of the core: the context, its io, its input, its frame, its textures.
!<
!< szaghi/figure#15 G3 H9, implementation B of the seam (src/paths/fortran/core/seam/): A's public interface
!< (src/paths/imgui/core/figure_core_loop.F90), over B's core (src/paths/fortran/core/) and the one context of
!< figure_core_state (`cs_ctx`):
!<
!< - the context made and destroyed (`core_context_create`: a new `ui_context`, its atlas empty until the first font;
!<   `core_context_destroy`: the atlas freed, the context deallocated), its io's defaults as FIGURE sets Dear ImGui's
!<   (`core_io_config_defaults`: keyboard navigation and docking on, `ui_dock_enable`, no settings file, the dark
!<   colours), the style's base font size, the display, a headless back end's functions (`core_platform_headless`:
!<   the C clipboard and link opener behind the context's Fortran platform functions, figure_core_state's adapters;
!<   the samplers' callbacks registered: `ctx%draw_callbacks`);
!< - the input events into the context's io queue (figure_ui_io's `io_add_*`), the frame's time kept for the next
!<   frame (`cs_dt`);
!< - the frame: `core_new_frame` is Dear ImGui's `UpdateFontsNewFrame` (the default font, `cs_font_default` or the
!<   atlas' first, Dear ImGui's bitmap font added when the atlas has none, at the style's base size times its scales,
!<   rounded) then `ui_new_frame`; `core_render` is `ui_end_frame` (as `Render` calls `EndFrame`), a window's IME and
!<   requests handed to the back end, then `ui_render` into figure_core_state's frame and lists' owners;
!< - the atlas' textures: their requests answered without a GPU (`core_textures_ack_headless`: figure_ui_atlas'
!<   `atlas_textures_ack`, ids with the top bit set), the pages (`core_texture_pages`, `core_texture_page`: the atlas'
!<   textures by creation, as `PlatformIO.Textures`);
!< - the items (figure_ui_items over the frame `ui_render` filled), the pending layout (`ui_fig_apply_layout` over
!<   the application layer's pending text, figure_app_link);
!< - a window's SDL3 platform back end (figure_ui_sdl3 over figure_core_state's `cs_sdl3`): init with the context's
!<   clipboard (SDL's), events, new frame (the display, its scale, the frame's time, the cursor, the IME), shut down.
!<
!< Without a context the procedures do nothing and return defined values (A would reach a null `GImGui`). Main thread
!< only, as the core.
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_float, c_funptr, c_int, c_int8_t, c_loc, &
                                        c_null_char, c_null_funptr, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_app_link, only : app_link_layout_take
use figure_core_state, only : cs_clipboard_get, cs_clipboard_set, cs_ctx, cs_dt, cs_error_callback, cs_font_default, &
                              cs_frame, cs_get_clipboard, cs_layer, cs_open_in_shell, cs_owners, cs_sdl3,          &
                              cs_set_clipboard, cs_shell_open, cs_want_text_input, cs_window
use figure_hub_error, only : hub_last_error_set
use figure_render, only : RENDER_RESET, RENDER_SAMPLER_FROM_TEXTURE, RENDER_SAMPLER_LINEAR, RENDER_SAMPLER_NEAREST
use figure_ui_atlas, only : ATLAS_MAX_TEXTURES, atlas_add_font_default_bitmap, atlas_destroy, atlas_textures_ack
use figure_ui_context, only : im_round
use figure_ui_dock, only : ui_dock_enable
use figure_ui_hub, only : ui_fig_apply_layout
use figure_ui_io, only : io_add_chars_utf8, io_add_key, io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_items, only : ui_item_find, ui_items_frame_begin, ui_items_record, ui_items_reset
use figure_ui_render, only : ui_render, ui_set_font
use figure_ui_sdl3, only : sdl3_event, sdl3_frame_input, sdl3_get_clipboard_text, sdl3_init_for_window, &
                           sdl3_new_frame, sdl3_end_frame, sdl3_process_event, sdl3_query_frame,       &
                           sdl3_set_clipboard_text, sdl3_set_ime_data, sdl3_shutdown, sdl3_update_ime,  &
                           sdl3_update_mouse_cursor
use figure_ui_style, only : style_colors_dark, style_scale_all_sizes
use figure_ui_window, only : ui_end_frame, ui_new_frame

implicit none
private
public :: core_context_create, core_context_destroy, core_context_exists
public :: core_io_config_defaults, core_font_size_base, core_io_display_size, core_io_view, core_io_backend_headless
public :: core_platform_headless
public :: core_io_delta_time, core_io_mouse_draw_cursor
public :: core_io_add_mouse_pos, core_io_add_mouse_button, core_io_add_wheel, core_io_add_key, core_io_add_chars
public :: core_io_queued
public :: core_new_frame, core_render, core_end_frame
public :: core_textures_ack_headless, core_texture_pages, core_texture_page
public :: core_items_frame_begin, core_items_reset, core_items_record, core_item_find
public :: core_apply_layout
public :: core_io_backend_remote
public :: core_platform_window_init, core_platform_window_event, core_platform_window_new_frame
public :: core_platform_window_shutdown, core_platform_open_in_shell, core_io_framebuffer_scale, core_style_scale_dpi

real(c_float),  parameter :: FONT_SIZE_MAX = 512.0_c_float    !< IMGUI_FONT_SIZE_MAX.
real(c_float),  parameter :: FONT_DEFAULT_SIZE = 13.0_c_float !< FONT_DEFAULT_SIZE (imgui.cpp).
logical,        save      :: items_want = .true.              !< Recording asked for (figure_items' `want`).

contains
   ! ---- the context -----------------------------------------------------------------------------------------------------
   recursive subroutine core_context_create()
   !< A new Dear ImGui context, made current (`ImGui::CreateContext`). B: a new `ui_context` (a former one destroyed),
   !< the seam's state back to its start.

   call core_context_destroy()
   allocate(cs_ctx)
   cs_font_default = 0_int32
   cs_dt = 1.0_c_float / 60.0_c_float
   cs_want_text_input = .false.
   cs_layer = 1_int32
   cs_frame%nlists = -1_int32
   cs_window = .false.
   cs_set_clipboard = c_null_funptr
   cs_get_clipboard = c_null_funptr
   cs_open_in_shell = c_null_funptr
   cs_error_callback = c_null_funptr
   endsubroutine core_context_create

   recursive subroutine core_context_destroy()
   !< The current context destroyed, if any (`ImGui::DestroyContext`). B: the context finalized.

   if (.not. allocated(cs_ctx)) return
   call atlas_destroy(cs_ctx%atlas)
   deallocate(cs_ctx)
   cs_frame%nlists = -1_int32
   endsubroutine core_context_destroy

   recursive function core_context_exists() result(yes)
   !< A context is current (`ImGui::GetCurrentContext() != NULL`). B: the context is initialized.
   logical :: yes !< Current.

   yes = allocated(cs_ctx)
   endfunction core_context_exists

   recursive subroutine core_io_config_defaults()
   !< A new context's io as FIGURE wants it: keyboard navigation and docking on, no ini file (`IniFilename` NULL), the
   !< dark colours (`StyleColorsDark`). B: the context's config flags, no ini file, `ui_style_colors_dark`.

   if (.not. allocated(cs_ctx)) return
   cs_ctx%config_nav_enabled = .true.
   call ui_dock_enable(cs_ctx, .true.)
   if (allocated(cs_ctx%settings_file)) deallocate(cs_ctx%settings_file)
   call style_colors_dark(cs_ctx%style)
   endsubroutine core_io_config_defaults

   recursive subroutine core_font_size_base(size)
   !< The style's base font size (`ImGuiStyle::FontSizeBase`) [pixels]. B: `ctx%style%font_size_base`.
   real(c_float), intent(in) :: size !< Size [pixels].

   if (.not. allocated(cs_ctx)) return
   cs_ctx%style%font_size_base = size
   endsubroutine core_font_size_base

   recursive subroutine core_io_display_size(width, height)
   !< The display's size (`io.DisplaySize`) [pixels]. B: `ctx%display_size`.
   real(c_float), intent(in) :: width  !< Width [pixels].
   real(c_float), intent(in) :: height !< Height [pixels].

   if (.not. allocated(cs_ctx)) return
   cs_ctx%display_size = [width, height]
   endsubroutine core_io_display_size

   recursive subroutine core_io_view(width, height, scale_x, scale_y)
   !< The display's size [pixels] and its frame buffer's scale (`io.DisplaySize`, `io.DisplayFramebufferScale`). B:
   !< `ctx%display_size`, `ctx%fb_scale`; zero without a context.
   real(c_float), intent(out) :: width   !< Width [pixels].
   real(c_float), intent(out) :: height  !< Height [pixels].
   real(c_float), intent(out) :: scale_x !< Frame buffer pixels per pixel, x.
   real(c_float), intent(out) :: scale_y !< Frame buffer pixels per pixel, y.

   width = 0.0_c_float
   height = 0.0_c_float
   scale_x = 0.0_c_float
   scale_y = 0.0_c_float
   if (.not. allocated(cs_ctx)) return
   width = cs_ctx%display_size(1)
   height = cs_ctx%display_size(2)
   scale_x = cs_ctx%fb_scale(1)
   scale_y = cs_ctx%fb_scale(2)
   endsubroutine core_io_view

   recursive subroutine core_io_backend_headless()
   !< A headless back end's flags: it creates and updates the textures (`RendererHasTextures`; their requests answered by
   !< `core_textures_ack_headless`) and takes draw lists over 65536 vertices in ranges (`RendererHasVtxOffset`). B:
   !< nothing to set (B's atlas always speaks the textures' protocol, its lists always use vertex offsets).
   endsubroutine core_io_backend_headless

   recursive subroutine core_platform_headless(set_clipboard, get_clipboard, open_in_shell, from_texture, reset, linear, &
                                               nearest)
   !< The platform's functions of a headless loop: the clipboard's two (`Platform_SetClipboardTextFn`,
   !< `Platform_GetClipboardTextFn`), the links' opener (`Platform_OpenInShellFn`) and the samplers' callbacks
   !< (`DrawCallback_SetSamplerFromTex`, `_ResetRenderState`, `_SetSamplerLinear`, `_SetSamplerNearest`: a renderer
   !< knows them by these pointers). B: the C functions behind the context's platform functions (figure_core_state's
   !< adapters, called with a null context), the callbacks registered as `ctx%draw_callbacks` (the commands carry
   !< their kinds, RENDER_*).
   type(c_funptr), intent(in) :: set_clipboard !< `void (*)(ImGuiContext*, const char*)`.
   type(c_funptr), intent(in) :: get_clipboard !< `const char *(*)(ImGuiContext*)`.
   type(c_funptr), intent(in) :: open_in_shell !< `bool (*)(ImGuiContext*, const char*)`.
   type(c_funptr), intent(in) :: from_texture  !< `ImDrawCallback`: the texture's own filter.
   type(c_funptr), intent(in) :: reset         !< `ImDrawCallback`: the render state reset.
   type(c_funptr), intent(in) :: linear        !< `ImDrawCallback`: linear filtering.
   type(c_funptr), intent(in) :: nearest       !< `ImDrawCallback`: nearest filtering.

   if (.not. allocated(cs_ctx)) return
   cs_set_clipboard = set_clipboard
   cs_get_clipboard = get_clipboard
   cs_open_in_shell = open_in_shell
   cs_ctx%set_clipboard_text => cs_clipboard_set
   cs_ctx%get_clipboard_text => cs_clipboard_get
   cs_ctx%open_in_shell => cs_shell_open
   cs_ctx%draw_callbacks(RENDER_SAMPLER_FROM_TEXTURE) = c_associated(from_texture)
   cs_ctx%draw_callbacks(RENDER_RESET) = c_associated(reset)
   cs_ctx%draw_callbacks(RENDER_SAMPLER_LINEAR) = c_associated(linear)
   cs_ctx%draw_callbacks(RENDER_SAMPLER_NEAREST) = c_associated(nearest)
   endsubroutine core_platform_headless

   ! ---- the frame's time, the input -------------------------------------------------------------------------------------
   recursive subroutine core_io_delta_time(dt)
   !< The frame's time (`io.DeltaTime`) [s]. B: kept for `ui_new_frame` (`cs_dt`).
   real(c_float), intent(in) :: dt !< Time [s].

   cs_dt = dt
   endsubroutine core_io_delta_time

   recursive subroutine core_io_mouse_draw_cursor(on)
   !< Dear ImGui draws its own mouse cursor (`io.MouseDrawCursor`). B: `ctx%mouse_draw_cursor`.
   logical, intent(in) :: on !< Drawn.

   if (.not. allocated(cs_ctx)) return
   cs_ctx%mouse_draw_cursor = on
   endsubroutine core_io_mouse_draw_cursor

   recursive subroutine core_io_add_mouse_pos(x, y)
   !< The mouse moved to (`x`, `y`) [pixels] (`io.AddMousePosEvent`). B: figure_ui_io's `io_add_mouse_pos`.
   real(c_float), intent(in) :: x !< Abscissa [pixels].
   real(c_float), intent(in) :: y !< Ordinate [pixels].

   if (.not. allocated(cs_ctx)) return
   call io_add_mouse_pos(cs_ctx%io, x, y)
   endsubroutine core_io_add_mouse_pos

   recursive subroutine core_io_add_mouse_button(button, down)
   !< A mouse button pressed or released (`io.AddMouseButtonEvent`). B: figure_ui_io's `io_add_mouse_button`.
   integer(c_int), intent(in) :: button !< 0 left, 1 right, 2 middle.
   logical,        intent(in) :: down   !< Pressed.

   if (.not. allocated(cs_ctx)) return
   call io_add_mouse_button(cs_ctx%io, int(button, int32), down)
   endsubroutine core_io_add_mouse_button

   recursive subroutine core_io_add_wheel(dx, dy)
   !< The wheel turned (`io.AddMouseWheelEvent`; positive `dy`: away from the user). B: figure_ui_io's
   !< `io_add_mouse_wheel`.
   real(c_float), intent(in) :: dx !< Horizontal.
   real(c_float), intent(in) :: dy !< Vertical.

   if (.not. allocated(cs_ctx)) return
   call io_add_mouse_wheel(cs_ctx%io, dx, dy)
   endsubroutine core_io_add_wheel

   recursive subroutine core_io_add_key(key, down)
   !< A key pressed or released (`io.AddKeyEvent`). B: figure_ui_io's `io_add_key`.
   integer(c_int), intent(in) :: key  !< ImGuiKey (a key or a modifier, `ImGuiMod_*`).
   logical,        intent(in) :: down !< Pressed.

   if (.not. allocated(cs_ctx)) return
   call io_add_key(cs_ctx%io, int(key, int32), down)
   endsubroutine core_io_add_key

   recursive subroutine core_io_add_chars(text)
   !< Characters typed, UTF-8, up to a NUL byte (`io.AddInputCharactersUTF8`). B: figure_ui_io's `io_add_chars_utf8`.
   character(len=*), intent(in) :: text !< Text.
   integer                      :: n    !< Its bytes before a NUL.

   if (.not. allocated(cs_ctx)) return
   n = index(text, c_null_char) - 1
   if (n < 0) n = len(text)
   call io_add_chars_utf8(cs_ctx%io, text(1:n))
   endsubroutine core_io_add_chars

   recursive function core_io_queued() result(n)
   !< The input events queued and not yet handled (`InputEventsQueue.Size`; 0 without a context). B: `io%n_events`.
   integer(c_int) :: n !< Events.

   n = 0_c_int
   if (.not. allocated(cs_ctx)) return
   n = int(cs_ctx%io%n_events, c_int)
   endfunction core_io_queued

   ! ---- the frame -------------------------------------------------------------------------------------------------------
   recursive subroutine core_new_frame()
   !< A frame begins (`ImGui::NewFrame`). B: `UpdateFontsNewFrame` (the default font at the style's base size times its
   !< scales: `ui_set_font`), then `ui_new_frame` with the kept time step.
   integer(int32) :: f    !< The default font.
   real(c_float)  :: size !< Its size [pixels].

   if (.not. allocated(cs_ctx)) return
   associate(st => cs_ctx%style)
   if (st%next_frame_font_size_base /= 0.0_c_float) then
      st%font_size_base = st%next_frame_font_size_base
      st%next_frame_font_size_base = 0.0_c_float
   endif
   if (cs_ctx%atlas%nfont == 0_int32) f = atlas_add_font_default_bitmap(cs_ctx%atlas) ! GetDefaultFont's AddFontDefault
   f = cs_font_default
   if (f <= 0_int32 .or. f > cs_ctx%atlas%nfont) f = 1_int32
   if (st%font_size_base <= 0.0_c_float) then
      st%font_size_base = cs_ctx%atlas%font(f)%legacy_size
      if (st%font_size_base <= 0.0_c_float) st%font_size_base = FONT_DEFAULT_SIZE
   endif
   size = st%font_size_base * st%font_scale_main
   size = size * st%font_scale_dpi
   size = min(max(im_round(size), 1.0_c_float), FONT_SIZE_MAX)
   endassociate
   call ui_set_font(cs_ctx, f, size)
   call ui_new_frame(cs_ctx, cs_dt)
   endsubroutine core_new_frame

   recursive subroutine core_render()
   !< The frame ends and its draw data are made (`ImGui::Render`). B: `ui_end_frame` (a window's IME data and requests
   !< handed to the back end), then `ui_render` into figure_core_state's frame, its lists' windows kept.
   integer(int32) :: n !< Lists at most.

   if (.not. allocated(cs_ctx)) return
   call end_frame()
   n = cs_ctx%n_windows + 2_int32
   if (allocated(cs_owners)) then
      if (size(cs_owners, kind=int32) < n) deallocate(cs_owners)
   endif
   if (.not. allocated(cs_owners)) allocate(cs_owners(max(n, 64_int32)))
   call ui_render(cs_ctx, cs_frame, cs_owners)
   endsubroutine core_render

   recursive subroutine core_end_frame()
   !< A frame ended without its draw data (`ImGui::EndFrame`: a shutdown inside a frame). B: `ui_end_frame`.

   if (.not. allocated(cs_ctx)) return
   call end_frame()
   endsubroutine core_end_frame

   ! ---- the textures ----------------------------------------------------------------------------------------------------
   recursive subroutine core_textures_ack_headless()
   !< The textures' requests acknowledged without a GPU, as a back end would: a page to create or update gets its id
   !< (its `UniqueID` with the top bit set, never a user texture's id) and is OK; a page to destroy is destroyed. The
   !< CPU renderer reads the pages' pixels from Dear ImGui's own data. B: figure_ui_atlas' `atlas_textures_ack`.

   if (.not. allocated(cs_ctx)) return
   call atlas_textures_ack(cs_ctx%atlas)
   endsubroutine core_textures_ack_headless

   recursive function core_texture_pages() result(n)
   !< Dear ImGui's own textures (the font atlas' pages: `PlatformIO.Textures`). B: the atlas' textures held.
   integer(int32) :: n !< Textures.
   integer(int32) :: k !< Slot.

   n = 0_int32
   if (.not. allocated(cs_ctx)) return
   do k = 1_int32, ATLAS_MAX_TEXTURES
      if (cs_ctx%atlas%tex(k)%unique_id > 0_int32) n = n + 1_int32
   enddo
   endfunction core_texture_pages

   recursive function core_texture_page(k, pixels, width, height, channels) result(found)
   !< Texture `k` (from 1) of `core_texture_pages`, its pixels (rows from the top) when it has some: `channels` 1
   !< (Alpha8) or 4 (RGBA32). B: the atlas' texture `k` by creation (`UniqueID` order, as `PlatformIO.Textures`).
   integer(int32), intent(in)  :: k        !< Texture, from 1.
   type(c_ptr),    intent(out) :: pixels   !< Its pixels.
   integer(c_int), intent(out) :: width    !< Width [pixels].
   integer(c_int), intent(out) :: height   !< Height [pixels].
   integer(c_int), intent(out) :: channels !< Bytes a pixel.
   logical                     :: found    !< It has pixels.
   integer(int32)              :: t        !< Slot.

   pixels = c_null_ptr
   width = 0_c_int
   height = 0_c_int
   channels = 0_c_int
   found = .false.
   if (.not. allocated(cs_ctx)) return
   t = texture_by_order(k)
   if (t == 0_int32) return
   associate(td => cs_ctx%atlas%tex(t))
   if (.not. allocated(td%pixels)) return
   if (size(td%pixels) == 0) return
   pixels = c_loc_i8(td%pixels)
   width = int(td%width, c_int)
   height = int(td%height, c_int)
   channels = int(td%bpp, c_int)
   found = .true.
   endassociate
   endfunction core_texture_page

   ! ---- the items of the last frame, the pending layout -----------------------------------------------------------------
   recursive subroutine core_items_frame_begin()
   !< Before NewFrame: the frame that ended becomes the last frame, the one paths find (`figure_items::frame_begin`).
   !< B: `ui_items_frame_begin` over the frame `ui_render` filled.
   integer(int32) :: no_owners(0) !< No list.

   if (.not. allocated(cs_ctx)) return
   if (allocated(cs_owners) .and. cs_frame%nlists > 0_int32) then
      call ui_items_frame_begin(cs_ctx, cs_frame, cs_owners(1:cs_frame%nlists))
   else
      call ui_items_frame_begin(cs_ctx, cs_frame, no_owners)
   endif
   endsubroutine core_items_frame_begin

   recursive subroutine core_items_reset()
   !< A new context (or none): both tables of items emptied (`figure_items::reset`). B: `ui_items_reset` (with a
   !< context; without one the tables wait for the next context's reset), recording as last asked.

   if (.not. allocated(cs_ctx)) return
   call ui_items_record(cs_ctx, items_want)
   call ui_items_reset(cs_ctx)
   endsubroutine core_items_reset

   recursive subroutine core_items_record(on)
   !< The items recorded from the next frame on, or not (`figure_items::record`: Dear ImGui's test-engine hooks). B:
   !< `ui_items_record` (kept for the next context without one).
   logical, intent(in) :: on !< Record.

   items_want = on
   if (.not. allocated(cs_ctx)) return
   call ui_items_record(cs_ctx, on)
   endsubroutine core_items_record

   recursive function core_item_find(path, must, found, rect, state, full_path) result(status)
   !< The item `path` names in the last frame (`fig_item_find`): `found` 1, its rectangle and where to click (`rect`:
   !< xmin, ymin, xmax, ymax, cx, cy [pixels]), its state (figure_items' S_* bits, its role from bit 16) and its full
   !< path; with `must` 0 a path that names no item (`found` 0) or several (`found` 2) is not an error, the message
   !< (the nearest match, or the items named) in the last error all the same. Recording is turned on if it was off.
   !< B: `ui_item_find`, its message the last error as `fig_item_find` sets it.
   character(len=*),              intent(in)  :: path      !< Path.
   integer(c_int),                intent(in)  :: must      !< 1: none, or several, is an error.
   integer(c_int),                intent(out) :: found     !< 0 none, 1 one, 2 several.
   real(c_float),                 intent(out) :: rect(6)   !< Rectangle and click point [pixels].
   integer(c_int),                intent(out) :: state     !< S_* bits, role << 16.
   character(len=:), allocatable, intent(out) :: full_path !< Its full path, as the messages write it.
   integer(c_int)                             :: status    !< Status.
   character(len=:), allocatable              :: err       !< The message.
   integer(int32)                             :: f, s      !< Found, state.

   found = 0_c_int
   rect = 0.0_c_float
   state = 0_c_int
   full_path = ''
   if (.not. allocated(cs_ctx)) then
      call hub_last_error_set('figure is not initialized')
      status = 1_c_int ! FIG_ERR_STATE
      return
   endif
   status = int(ui_item_find(cs_ctx, path, must /= 0_c_int, f, rect, s, full_path, err), c_int)
   found = int(f, c_int)
   state = int(s, c_int)
   if (found /= 1_c_int .and. allocated(err)) call hub_last_error_set(err)
   endfunction core_item_find

   recursive subroutine core_apply_layout()
   !< The layout a `load_layout` left pending, applied before NewFrame: Dear ImGui's settings cleared, then read (the
   !< dock nodes rebuilt). B: `ui_fig_apply_layout` over the application layer's pending text (figure_app_link).
   character(len=:), allocatable :: text !< The pending layout.

   if (.not. allocated(cs_ctx)) return
   if (.not. app_link_layout_take(text)) return
   call ui_fig_apply_layout(cs_ctx, text)
   endsubroutine core_apply_layout

   ! ---- H6: the remote loop ---------------------------------------------------------------------------------------------
   recursive subroutine core_io_backend_remote()
   !< A remote loop's back end: a headless one's flags (`RendererHasTextures`, the server answering the textures'
   !< requests; `RendererHasVtxOffset`) and the platform's name, `BackendPlatformName` "figure_remote". B: nothing to
   !< set (as `core_io_backend_headless`; B keeps no platform name).
   endsubroutine core_io_backend_remote

   ! ---- a window's back end, its io and style (H5) ------------------------------------------------------------------
   recursive function core_platform_window_init(window, gl) result(ok)
   !< Dear ImGui's SDL3 platform back end over the window `window` and its GL context `gl`, current
   !< (`ImGui_ImplSDL3_InitForOpenGL`: the clipboard, the IME, the links' opener `SDL_OpenURL`, the cursors). B:
   !< figure_ui_sdl3's `sdl3_init_for_window`, and the context's clipboard functions (SDL's); the links' opener is the
   !< loop's (`core_platform_open_in_shell`, which opens with `SDL_OpenURL`).
   type(c_ptr), intent(in) :: window !< `SDL_Window*`.
   type(c_ptr), intent(in) :: gl     !< `SDL_GLContext`.
   logical                 :: ok     !< Started.

   ok = .false.
   if (.not. allocated(cs_ctx) .or. .not. c_associated(window)) return
   call sdl3_init_for_window(cs_sdl3, window)
   cs_ctx%get_clipboard_text => sdl3_get_clipboard_text
   cs_ctx%set_clipboard_text => sdl3_set_clipboard_text
   cs_window = .true.
   ok = .true.
   endfunction core_platform_window_init

   recursive function core_platform_window_event(event) result(used)
   !< An SDL event given to the platform back end (`ImGui_ImplSDL3_ProcessEvent`: the io's input, the focus, the
   !< display's changes). B: `sdl3_process_event(bd, ctx%io, event, frame_count)`.
   type(c_ptr), intent(in)   :: event !< `const SDL_Event*`.
   logical                   :: used  !< The back end used it.
   type(sdl3_event), pointer :: ev    !< The event.

   used = .false.
   if (.not. allocated(cs_ctx) .or. .not. cs_window .or. .not. c_associated(event)) return
   call c_f_pointer(event, ev)
   used = sdl3_process_event(cs_sdl3, cs_ctx%io, ev, cs_ctx%frame_count)
   endfunction core_platform_window_event

   recursive subroutine core_platform_window_new_frame()
   !< The platform back end's new frame (`ImGui_ImplSDL3_NewFrame`: the display's size and scale, the frame's time,
   !< the mouse, the cursor, the IME, the gamepads). B: `sdl3_query_frame` and `sdl3_new_frame` into
   !< `ctx%display_size`, `ctx%fb_scale` and the kept time step, `sdl3_update_mouse_cursor`, `sdl3_update_ime`.
   type(sdl3_frame_input) :: fin             !< The window's state.
   real(c_float)          :: display_size(2) !< Display [points].
   real(c_float)          :: fb_scale(2)     !< Frame buffer scale.
   real(c_float)          :: dt              !< Time step [s].

   if (.not. allocated(cs_ctx) .or. .not. cs_window) return
   call sdl3_query_frame(cs_sdl3, fin)
   call sdl3_new_frame(cs_sdl3, cs_ctx%io, fin, cs_ctx%frame_count, display_size, fb_scale, dt)
   cs_ctx%display_size = display_size
   cs_ctx%fb_scale = fb_scale
   cs_dt = dt
   call sdl3_update_mouse_cursor(cs_sdl3, cs_ctx%mouse_cursor, cs_ctx%mouse_draw_cursor, .false.)
   call sdl3_update_ime(cs_sdl3)
   endsubroutine core_platform_window_new_frame

   recursive subroutine core_platform_window_shutdown()
   !< The platform back end shut down (`ImGui_ImplSDL3_Shutdown`: its cursors, its platform functions). B:
   !< `sdl3_shutdown`, the context's platform functions cleared.

   if (.not. cs_window) return
   call sdl3_shutdown(cs_sdl3)
   cs_window = .false.
   if (.not. allocated(cs_ctx)) return
   cs_ctx%get_clipboard_text => null()
   cs_ctx%set_clipboard_text => null()
   cs_ctx%open_in_shell => null()
   endsubroutine core_platform_window_shutdown

   recursive subroutine core_platform_open_in_shell(open_in_shell)
   !< The links' opener (`Platform_OpenInShellFn`), the loop's after the back end's. B: the C function behind the
   !< context's `open_in_shell` (figure_core_state's adapter).
   type(c_funptr), intent(in) :: open_in_shell !< `bool (*)(ImGuiContext*, const char*)`.

   if (.not. allocated(cs_ctx)) return
   cs_open_in_shell = open_in_shell
   cs_ctx%open_in_shell => cs_shell_open
   endsubroutine core_platform_open_in_shell

   recursive subroutine core_io_framebuffer_scale(scale_x, scale_y)
   !< The frame buffer's scale (`io.DisplayFramebufferScale`): frame buffer pixels per pixel. B: `ctx%fb_scale`.
   real(c_float), intent(in) :: scale_x !< x.
   real(c_float), intent(in) :: scale_y !< y.

   if (.not. allocated(cs_ctx)) return
   cs_ctx%fb_scale = [scale_x, scale_y]
   endsubroutine core_io_framebuffer_scale

   recursive subroutine core_style_scale_dpi(scale)
   !< The style scaled to the display's content scale, before the initial style (`ImGuiStyle::ScaleAllSizes`,
   !< `FontScaleDpi`). B: `style_scale_all_sizes` and `font_scale_dpi` on `ctx%style`.
   real(c_float), intent(in) :: scale !< Content scale.

   if (.not. allocated(cs_ctx)) return
   call style_scale_all_sizes(cs_ctx%style, scale)
   cs_ctx%style%font_scale_dpi = scale
   endsubroutine core_style_scale_dpi

   ! ---- private ---------------------------------------------------------------------------------------------------------
   recursive subroutine end_frame()
   !< `EndFrame`: `ui_end_frame`, then a window's back end told (`PlatformSetImeDataFn` when the IME data changed,
   !< `UpdateViewportsEndFrame`'s requests cleared).

   call ui_end_frame(cs_ctx)
   if (.not. cs_window) return
   if (cs_ctx%ime_changed) then
      call sdl3_set_ime_data(cs_sdl3, cs_ctx%ime_want_visible, cs_ctx%ime_want_text_input, cs_ctx%ime_input_pos, &
                             cs_ctx%ime_input_line_height)
      call sdl3_update_ime(cs_sdl3)
      cs_ctx%ime_changed = .false.
   endif
   call sdl3_end_frame(cs_sdl3)
   endsubroutine end_frame

   recursive function texture_by_order(k) result(t)
   !< The atlas' texture `k` (from 1) by creation: the slot of the `k`-th smallest `UniqueID` held (0: none).
   integer(int32), intent(in) :: k    !< Rank, from 1.
   integer(int32)             :: t    !< Slot.
   integer(int32)             :: j, r !< Slot, rank.

   t = 0_int32
   do j = 1_int32, ATLAS_MAX_TEXTURES
      if (cs_ctx%atlas%tex(j)%unique_id <= 0_int32) cycle
      r = count(cs_ctx%atlas%tex(:)%unique_id > 0_int32 .and. &
                cs_ctx%atlas%tex(:)%unique_id <= cs_ctx%atlas%tex(j)%unique_id)
      if (r == k) then
         t = j
         return
      endif
   enddo
   endfunction texture_by_order

   function c_loc_i8(a) result(p)
   !< The address of an atlas texture's pixels.
   integer(c_int8_t), intent(in), target :: a(:) !< Pixels.
   type(c_ptr)                           :: p    !< Address.

   p = c_loc(a(1))
   endfunction c_loc_i8
endmodule figure_core_loop
