!< figure_core_loop, what the headless frame loop asks of the core: the context, its io, its input, its frame, its textures.
module figure_core_loop
!< figure_core_loop, what the headless frame loop asks of the core: the context, its io, its input, its frame, its textures.
!<
!< szaghi/figure#15 G3 H4, implementation A (over Dear ImGui: cimgui, the glue of scripts/gen_bindings.py's "H4 loop"
!< block and three entries of native/figure_native.cpp, with no behaviour of its own): what the Fortran path's frame loop
!< (src/paths/fortran/hub/figure_hub_loop.F90) does to Dear ImGui's context where native/figure_native.cpp's loop does
!< it in C++. Kept beside figure_core (one module per subject, as figure_core_scope); implementation B of the core
!< provides the same names when the Fortran path moves to it (H9), each procedure's B counterpart named in its comment:
!<
!< - the context (`core_context_create`, `core_context_destroy`, `core_context_exists`), a new context's io and style
!<   (`core_io_config_defaults`: keyboard navigation and docking on, no ini file, the dark colours;
!<   `core_font_size_base`), the display (`core_io_display_size`, `core_io_view`), a headless back end
!<   (`core_io_backend_headless`, `core_platform_headless`: the clipboard, the links' opener, the samplers' callbacks);
!< - the frame's time and Dear ImGui's cursor (`core_io_delta_time`, `core_io_mouse_draw_cursor`), the input events
!<   (`core_io_add_mouse_pos`, `_mouse_button`, `_wheel`, `_key`, `_chars`; `core_io_queued`, those not yet handled);
!< - the frame (`core_new_frame`, `core_render`, `core_end_frame`), the textures' requests acknowledged without a GPU
!<   (`core_textures_ack_headless`) and the font atlas' pages (`core_texture_pages`, `core_texture_page`: the capture's
!<   atlas pictures);
!< - the items of the last frame (`core_items_frame_begin`, `core_items_reset`, `core_item_find`: figure_items.cpp,
!<   through native/figure_native.cpp's and figure_items.cpp's C entries) and the layout a `fig_load_layout` left
!<   pending (`core_apply_layout`);
!< - a remote loop's back end (`core_io_backend_remote`, H6): its platform functions are a headless loop's
!<   (`core_platform_headless`), its input the events above and the display's size (figure_remote_server).
!< - a window's (H5): Dear ImGui's SDL3 platform back end over the window and the GL context the loop made
!<   (`core_platform_window_init`, `core_platform_window_event`, `core_platform_window_new_frame`,
!<   `core_platform_window_shutdown`: the "H5 window" glue), the links' opener the loop puts after the back end's
!<   (`core_platform_open_in_shell`), the frame buffer's scale a capture sets (`core_io_framebuffer_scale`), the style
!<   scaled to the display (`core_style_scale_dpi`).
!<
!< The context's ImPlot side is not made here: the Fortran path links no ImPlot (G2). Main thread only, as Dear ImGui.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funptr, c_int, &
                                        c_null_char, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_c_native, only : fig_item_find, fig_items_record
use figure_cimgui, only : igCreateContext, igDestroyContext, igEndFrame, igGetCurrentContext, igGetIO_Nil, igNewFrame, &
                          igRender
use figure_cimgui_core, only : ImGuiIO_AddInputCharactersUTF8, ImGuiIO_AddKeyEvent, ImGuiIO_AddMouseButtonEvent,  &
                               ImGuiIO_AddMousePosEvent, ImGuiIO_AddMouseWheelEvent, figure_ImDrawData_texture,    &
                               figure_ImDrawData_textures, figure_ImTextureData_pixels, figure_loop_font_size_base, &
                               figure_loop_io_backend_headless, figure_loop_io_defaults, figure_loop_io_delta_time,  &
                               figure_loop_io_display_size, figure_loop_io_mouse_draw_cursor, figure_loop_io_queued, &
                               figure_loop_io_view, figure_loop_platform, figure_loop_textures_ack,                  &
                               figure_loop_io_framebuffer_scale, figure_loop_open_in_shell, figure_loop_sdl3_event,  &
                               figure_loop_sdl3_init, figure_loop_sdl3_new_frame, figure_loop_sdl3_shutdown,         &
                               figure_loop_style_scale_dpi
use figure_cimgui_core, only : figure_loop_io_backend_remote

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

interface
   ! ---- native/figure_native.cpp (H4's temporary entries) -------------------------------------------------------------
   subroutine fig_apply_layout() bind(C, name='fig_apply_layout')
   !< The layout a `fig_load_layout` (or the application layer's `fig_layout_text`) left pending, applied: Dear
   !< ImGui's settings cleared, then read (`apply_layout`).
   endsubroutine fig_apply_layout

   subroutine fig_items_frame_begin() bind(C, name='fig_items_frame_begin')
   !< `figure_items::frame_begin`: the frame that ended becomes the last frame, the one paths find.
   endsubroutine fig_items_frame_begin

   subroutine fig_items_reset() bind(C, name='fig_items_reset')
   !< `figure_items::reset`: a new context, both tables of items emptied.
   endsubroutine fig_items_reset
endinterface

contains
   ! ---- the context ----------------------------------------------------------------------------------------------------
   recursive subroutine core_context_create()
   !< A new Dear ImGui context, made current (`ImGui::CreateContext`). B: a new `ui_context`.
   type(c_ptr) :: ctx !< The context.

   ctx = igCreateContext(c_null_ptr)
   endsubroutine core_context_create

   recursive subroutine core_context_destroy()
   !< The current context destroyed, if any (`ImGui::DestroyContext`). B: the context finalized.

   if (c_associated(igGetCurrentContext())) call igDestroyContext(c_null_ptr)
   endsubroutine core_context_destroy

   recursive function core_context_exists() result(yes)
   !< A context is current (`ImGui::GetCurrentContext() != NULL`). B: the context is initialized.
   logical :: yes !< Current.

   yes = c_associated(igGetCurrentContext())
   endfunction core_context_exists

   ! ---- a new context's io, the display, the back end -------------------------------------------------------------
   recursive subroutine core_io_config_defaults()
   !< A new context's io as FIGURE wants it: keyboard navigation and docking on, no ini file (`IniFilename` NULL), the
   !< dark colours (`StyleColorsDark`). B: the context's config flags, no ini file, `ui_style_colors_dark`.

   call figure_loop_io_defaults()
   endsubroutine core_io_config_defaults

   recursive subroutine core_font_size_base(size)
   !< The style's base font size (`ImGuiStyle::FontSizeBase`) [pixels]. B: `ctx%style%font_size_base`.
   real(c_float), intent(in) :: size !< Size [pixels].

   call figure_loop_font_size_base(size)
   endsubroutine core_font_size_base

   recursive subroutine core_io_display_size(width, height)
   !< The display's size (`io.DisplaySize`) [pixels]. B: `io%display_size`.
   real(c_float), intent(in) :: width  !< Width [pixels].
   real(c_float), intent(in) :: height !< Height [pixels].

   call figure_loop_io_display_size(width, height)
   endsubroutine core_io_display_size

   recursive subroutine core_io_view(width, height, scale_x, scale_y)
   !< The display's size [pixels] and its frame buffer's scale (`io.DisplaySize`, `io.DisplayFramebufferScale`). B:
   !< `io%display_size`, `io%display_framebuffer_scale`.
   real(c_float), intent(out) :: width   !< Width [pixels].
   real(c_float), intent(out) :: height  !< Height [pixels].
   real(c_float), intent(out) :: scale_x !< Frame buffer pixels per pixel, x.
   real(c_float), intent(out) :: scale_y !< Frame buffer pixels per pixel, y.
   real(c_float)              :: view(4) !< The glue's answer.

   call figure_loop_io_view(view)
   width = view(1)
   height = view(2)
   scale_x = view(3)
   scale_y = view(4)
   endsubroutine core_io_view

   recursive subroutine core_io_backend_headless()
   !< A headless back end's flags: it creates and updates the textures (`RendererHasTextures`; their requests answered by
   !< `core_textures_ack_headless`) and takes draw lists over 65536 vertices in ranges (`RendererHasVtxOffset`). B: the
   !< back end flags of the context's io.

   call figure_loop_io_backend_headless()
   endsubroutine core_io_backend_headless

   recursive subroutine core_platform_headless(set_clipboard, get_clipboard, open_in_shell, from_texture, reset, linear, &
                                               nearest)
   !< The platform's functions of a headless loop: the clipboard's two (`Platform_SetClipboardTextFn`,
   !< `Platform_GetClipboardTextFn`), the links' opener (`Platform_OpenInShellFn`) and the samplers' callbacks
   !< (`DrawCallback_SetSamplerFromTex`, `_ResetRenderState`, `_SetSamplerLinear`, `_SetSamplerNearest`: a renderer
   !< knows them by these pointers). B: the context's clipboard functions, its URL hook, `ctx%draw_callbacks`.
   type(c_funptr), intent(in) :: set_clipboard !< `void (*)(ImGuiContext*, const char*)`.
   type(c_funptr), intent(in) :: get_clipboard !< `const char *(*)(ImGuiContext*)`.
   type(c_funptr), intent(in) :: open_in_shell !< `bool (*)(ImGuiContext*, const char*)`.
   type(c_funptr), intent(in) :: from_texture  !< `ImDrawCallback`: the texture's own filter.
   type(c_funptr), intent(in) :: reset         !< `ImDrawCallback`: the render state reset.
   type(c_funptr), intent(in) :: linear        !< `ImDrawCallback`: linear filtering.
   type(c_funptr), intent(in) :: nearest       !< `ImDrawCallback`: nearest filtering.

   call figure_loop_platform(set_clipboard, get_clipboard, open_in_shell, from_texture, reset, linear, nearest)
   endsubroutine core_platform_headless

   ! ---- the frame's time, the cursor, the input events ------------------------------------------------------------
   recursive subroutine core_io_delta_time(dt)
   !< The frame's time (`io.DeltaTime`) [s]. B: `io%delta_time`.
   real(c_float), intent(in) :: dt !< Time [s].

   call figure_loop_io_delta_time(dt)
   endsubroutine core_io_delta_time

   recursive subroutine core_io_mouse_draw_cursor(on)
   !< Dear ImGui draws its own mouse cursor (`io.MouseDrawCursor`). B: `ctx%mouse_draw_cursor`.
   logical, intent(in) :: on !< Drawn.

   call figure_loop_io_mouse_draw_cursor(merge(1_c_int, 0_c_int, on))
   endsubroutine core_io_mouse_draw_cursor

   recursive subroutine core_io_add_mouse_pos(x, y)
   !< The mouse moved to (`x`, `y`) [pixels] (`io.AddMousePosEvent`). B: figure_ui_io's `io_add_mouse_pos`.
   real(c_float), intent(in) :: x !< Abscissa [pixels].
   real(c_float), intent(in) :: y !< Ordinate [pixels].

   call ImGuiIO_AddMousePosEvent(igGetIO_Nil(), x, y)
   endsubroutine core_io_add_mouse_pos

   recursive subroutine core_io_add_mouse_button(button, down)
   !< A mouse button pressed or released (`io.AddMouseButtonEvent`). B: figure_ui_io's `io_add_mouse_button`.
   integer(c_int), intent(in) :: button !< 0 left, 1 right, 2 middle.
   logical,        intent(in) :: down   !< Pressed.

   call ImGuiIO_AddMouseButtonEvent(igGetIO_Nil(), button, logical(down, c_bool))
   endsubroutine core_io_add_mouse_button

   recursive subroutine core_io_add_wheel(dx, dy)
   !< The wheel turned (`io.AddMouseWheelEvent`; positive `dy`: away from the user). B: figure_ui_io's `io_add_wheel`.
   real(c_float), intent(in) :: dx !< Horizontal.
   real(c_float), intent(in) :: dy !< Vertical.

   call ImGuiIO_AddMouseWheelEvent(igGetIO_Nil(), dx, dy)
   endsubroutine core_io_add_wheel

   recursive subroutine core_io_add_key(key, down)
   !< A key pressed or released (`io.AddKeyEvent`). B: figure_ui_io's `io_add_key`.
   integer(c_int), intent(in) :: key  !< ImGuiKey (a key or a modifier, `ImGuiMod_*`).
   logical,        intent(in) :: down !< Pressed.

   call ImGuiIO_AddKeyEvent(igGetIO_Nil(), key, logical(down, c_bool))
   endsubroutine core_io_add_key

   recursive subroutine core_io_add_chars(text)
   !< Characters typed, UTF-8, up to a NUL byte (`io.AddInputCharactersUTF8`). B: figure_ui_io's `io_add_chars`.
   character(len=*), intent(in) :: text !< Text.

   call ImGuiIO_AddInputCharactersUTF8(igGetIO_Nil(), text//c_null_char)
   endsubroutine core_io_add_chars

   recursive function core_io_queued() result(n)
   !< The input events queued and not yet handled (`InputEventsQueue.Size`; 0 without a context). B: `io%n_events`.
   integer(c_int) :: n !< Events.

   n = figure_loop_io_queued()
   endfunction core_io_queued

   ! ---- the frame, the textures --------------------------------------------------------------------------------------
   recursive subroutine core_new_frame()
   !< A frame begins (`ImGui::NewFrame`). B: `ui_new_frame`.

   call igNewFrame()
   endsubroutine core_new_frame

   recursive subroutine core_render()
   !< The frame ends and its draw data are made (`ImGui::Render`). B: `ui_render`.

   call igRender()
   endsubroutine core_render

   recursive subroutine core_end_frame()
   !< A frame ended without its draw data (`ImGui::EndFrame`: a shutdown inside a frame). B: `ui_end_frame`.

   call igEndFrame()
   endsubroutine core_end_frame

   recursive subroutine core_textures_ack_headless()
   !< The textures' requests acknowledged without a GPU, as a back end would: a page to create or update gets its id
   !< (its `UniqueID` with the top bit set, never a user texture's id) and is OK; a page to destroy is destroyed. The
   !< CPU renderer reads the pages' pixels from Dear ImGui's own data. B: `atlas_take_update`.

   call figure_loop_textures_ack()
   endsubroutine core_textures_ack_headless

   recursive function core_texture_pages() result(n)
   !< Dear ImGui's own textures (the font atlas' pages: `PlatformIO.Textures`). B: the atlas' pages.
   integer(int32) :: n !< Textures.

   n = int(figure_ImDrawData_textures(c_null_ptr), int32)
   endfunction core_texture_pages

   recursive function core_texture_page(k, pixels, width, height, channels) result(found)
   !< Texture `k` (from 1) of `core_texture_pages`, its pixels (rows from the top) when it has some: `channels` 1
   !< (Alpha8) or 4 (RGBA32). B: the atlas' page `k`.
   integer(int32), intent(in)  :: k        !< Texture, from 1.
   type(c_ptr),    intent(out) :: pixels   !< Its pixels.
   integer(c_int), intent(out) :: width    !< Width [pixels].
   integer(c_int), intent(out) :: height   !< Height [pixels].
   integer(c_int), intent(out) :: channels !< Bytes a pixel.
   logical                     :: found    !< It has pixels.

   pixels = c_null_ptr
   width = 0_c_int
   height = 0_c_int
   channels = 0_c_int
   found = figure_ImTextureData_pixels(figure_ImDrawData_texture(c_null_ptr, int(k - 1_int32, c_int)), pixels, width, &
                                       height, channels) == 1_c_int
   if (found) found = c_associated(pixels) .and. width > 0_c_int .and. height > 0_c_int
   endfunction core_texture_page

   ! ---- the items of the last frame, the pending layout ---------------------------------------------------------------
   recursive subroutine core_items_frame_begin()
   !< Before NewFrame: the frame that ended becomes the last frame, the one paths find (`figure_items::frame_begin`).
   !< B: `ui_items_frame_begin`.

   call fig_items_frame_begin()
   endsubroutine core_items_frame_begin

   recursive subroutine core_items_reset()
   !< A new context (or none): both tables of items emptied (`figure_items::reset`). B: `ui_items_reset`.

   call fig_items_reset()
   endsubroutine core_items_reset

   recursive subroutine core_items_record(on)
   !< The items recorded from the next frame on, or not (`figure_items::record`: Dear ImGui's test-engine hooks). B:
   !< `ui_items_record`.
   logical, intent(in) :: on     !< Record.
   integer(c_int)      :: status !< Status (always FIG_OK).

   status = fig_items_record(merge(1_c_int, 0_c_int, on))
   endsubroutine core_items_record

   recursive function core_item_find(path, must, found, rect, state, full_path) result(status)
   !< The item `path` names in the last frame (`fig_item_find`): `found` 1, its rectangle and where to click (`rect`:
   !< xmin, ymin, xmax, ymax, cx, cy [pixels]), its state (figure_items' S_* bits, its role from bit 16) and its full
   !< path; with `must` 0 a path that names no item (`found` 0) or several (`found` 2) is not an error, the message
   !< (the nearest match, or the items named) in the last error all the same. Recording is turned on if it was off.
   !< B: `ui_item_find`.
   character(len=*),              intent(in)  :: path      !< Path.
   integer(c_int),                intent(in)  :: must      !< 1: none, or several, is an error.
   integer(c_int),                intent(out) :: found     !< 0 none, 1 one, 2 several.
   real(c_float),                 intent(out) :: rect(6)   !< Rectangle and click point [pixels].
   integer(c_int),                intent(out) :: state     !< S_* bits, role << 16.
   character(len=:), allocatable, intent(out) :: full_path !< Its full path, as the messages write it.
   integer(c_int)                             :: status    !< Status.
   character(kind=c_char, len=256)            :: buf       !< The path's first bytes.
   character(kind=c_char, len=:), allocatable :: big       !< A longer path.
   integer(c_int)                             :: n         !< Its length.

   rect = 0.0_c_float
   n = 0_c_int
   status = fig_item_find(path, len(path, c_int), must, found, rect, state, buf, len(buf, c_int), n)
   if (n <= len(buf, c_int)) then
      full_path = buf(1:max(n, 0_c_int))
      return
   endif
   allocate(character(kind=c_char, len=n) :: big)
   status = fig_item_find(path, len(path, c_int), must, found, rect, state, big, n, n)
   full_path = big(1:min(n, len(big, c_int)))
   endfunction core_item_find

   recursive subroutine core_apply_layout()
   !< The layout a `load_layout` left pending, applied before NewFrame: Dear ImGui's settings cleared, then read (the
   !< dock nodes rebuilt). B: `ui_fig_apply_layout`.

   call fig_apply_layout()
   endsubroutine core_apply_layout

   ! ---- H6: the remote loop ---------------------------------------------------------------------------------------------
   recursive subroutine core_io_backend_remote()
   !< A remote loop's back end: a headless one's flags (`RendererHasTextures`, the server answering the textures'
   !< requests; `RendererHasVtxOffset`) and the platform's name, `BackendPlatformName` "figure_remote". B: the back end
   !< flags of the context's io and its platform's name.

   call figure_loop_io_backend_remote()
   endsubroutine core_io_backend_remote

   ! ---- a window's back end, its io and style (H5) ------------------------------------------------------------------
   recursive function core_platform_window_init(window, gl) result(ok)
   !< Dear ImGui's SDL3 platform back end over the window `window` and its GL context `gl`, current
   !< (`ImGui_ImplSDL3_InitForOpenGL`: the clipboard, the IME, the links' opener `SDL_OpenURL`, the cursors). B:
   !< figure_ui_sdl3's `sdl3_init_for_window`, and the context's clipboard and IME functions.
   type(c_ptr), intent(in) :: window !< `SDL_Window*`.
   type(c_ptr), intent(in) :: gl     !< `SDL_GLContext`.
   logical                 :: ok     !< Started.

   ok = figure_loop_sdl3_init(window, gl) /= 0_c_int
   endfunction core_platform_window_init

   recursive function core_platform_window_event(event) result(used)
   !< An SDL event given to the platform back end (`ImGui_ImplSDL3_ProcessEvent`: the io's input, the focus, the
   !< display's changes). B: `sdl3_process_event(bd, ctx%io, event, frame_count)`.
   type(c_ptr), intent(in) :: event !< `const SDL_Event*`.
   logical                 :: used  !< The back end used it.

   used = figure_loop_sdl3_event(event) /= 0_c_int
   endfunction core_platform_window_event

   recursive subroutine core_platform_window_new_frame()
   !< The platform back end's new frame (`ImGui_ImplSDL3_NewFrame`: the display's size and scale, the frame's time,
   !< the mouse, the cursor, the IME, the gamepads). B: `sdl3_query_frame` and `sdl3_new_frame` into `io%display_size`,
   !< `io%display_framebuffer_scale` and `io%delta_time`, `sdl3_update_mouse_cursor`, `sdl3_update_ime`.

   call figure_loop_sdl3_new_frame()
   endsubroutine core_platform_window_new_frame

   recursive subroutine core_platform_window_shutdown()
   !< The platform back end shut down (`ImGui_ImplSDL3_Shutdown`: its cursors, its platform functions). B:
   !< `sdl3_shutdown`.

   call figure_loop_sdl3_shutdown()
   endsubroutine core_platform_window_shutdown

   recursive subroutine core_platform_open_in_shell(open_in_shell)
   !< The links' opener (`Platform_OpenInShellFn`), the loop's after the back end's. B: the context's URL hook (not
   !< modelled yet: figure_ui_widgets_figure's text link keeps the link).
   type(c_funptr), intent(in) :: open_in_shell !< `bool (*)(ImGuiContext*, const char*)`.

   call figure_loop_open_in_shell(open_in_shell)
   endsubroutine core_platform_open_in_shell

   recursive subroutine core_io_framebuffer_scale(scale_x, scale_y)
   !< The frame buffer's scale (`io.DisplayFramebufferScale`): frame buffer pixels per pixel. B:
   !< `io%display_framebuffer_scale`.
   real(c_float), intent(in) :: scale_x !< x.
   real(c_float), intent(in) :: scale_y !< y.

   call figure_loop_io_framebuffer_scale(scale_x, scale_y)
   endsubroutine core_io_framebuffer_scale

   recursive subroutine core_style_scale_dpi(scale)
   !< The style scaled to the display's content scale, before the initial style (`ImGuiStyle::ScaleAllSizes`,
   !< `FontScaleDpi`). B: `style_scale_all_sizes` and `font_scale_dpi` on `ctx%style`.
   real(c_float), intent(in) :: scale !< Content scale.

   call figure_loop_style_scale_dpi(scale)
   endsubroutine core_style_scale_dpi
endmodule figure_core_loop
