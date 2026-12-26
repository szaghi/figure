!< figure_app_impl, the procedures of figure_app: a submodule, so that a `use figure_app` reads
submodule (figure_app) figure_app_impl
!< figure_app_impl, the procedures of figure_app: a submodule, so that a `use figure_app` reads
!< the interfaces only (szaghi/figure#18; nvfortran reads every module a module uses, its private uses too).
use figure_base, only : figure_check, figure_draw_refused, figure_fail, figure_last_error, figure_refused
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_core_dock, only : core_load_layout, core_save_layout, core_set_docking, core_set_ini_file
use figure_app_layer, only : ap_attach, ap_layout_add, ap_layout_current, ap_layout_reset, ap_layout_switch, &
                             ap_message_box, ap_pref_get, ap_pref_set, ap_prefs_file, ap_prefs_open,          &
                             ap_set_size_limits, ap_view_menu, ap_window_add, ap_window_set_visible,          &
                             ap_window_visible
use figure_icons, only : ICON_CIRCLE_CHECK, ICON_CIRCLE_X, ICON_INFO, ICON_TRIANGLE_ALERT
use figure_os_browser, only : os_file_browser, os_file_dialog, os_file_dialog_result
use figure_plot_hooks, only : plot_native_install
use figure_plot_capture, only : cap_cancel, cap_request, cap_result, cap_set_notifier, cap_set_writer, cap_writer_set
use figure_foresight_export, only : foresight_capture_save
use figure_core, only : core_frame_count
use figure_font_registry, only : font_add_fallback, font_attach, font_set
use figure_hub_loop, only : loop_app_wake, loop_begin_frame, loop_content_scale, loop_dropped, loop_dropped_path, &
                            loop_end_frame, loop_frame_options, loop_image_result, loop_init, loop_init_headless,    &
                            loop_init_remote, loop_quit, loop_quit_requested, loop_remote_token,                     &
                            loop_request_frames, loop_save_image, loop_set_confirm_quit, loop_set_lazy,               &
                            loop_set_remote_compress, loop_set_remote_fps, loop_set_remote_lossy,                     &
                            loop_set_remote_token, loop_set_title, loop_shutdown, loop_title
use figure_hub_leaves, only : hub_attach
use figure_hub_frame, only : frame_set_icon_glyph, frame_set_icon_rgba, hub_notify => notify, notification_count, &
                             notification_get
use figure_style_engine, only : style_attach, style_load, style_palette_color, style_save, style_set_parts
use figure_scope_record, only : sc_attach, sc_report, sc_set_checks
use figure_renderer, only : renderer_install

implicit none

contains
   module recursive subroutine app_init(self, title, width, height, vsync, stat, ini_file, decorations, buttons)
   !< Open the window (`width` x `height` logical pixels) and create the ImGui/ImPlot contexts.
   !<
   !< Window positions and sizes are not saved by default: with `ini_file`, Dear ImGui keeps them in that file, read
   !< at the first frame and written while the program runs (its `imgui.ini`); not while `FIGURE_CAPTURE` records.
   !<
   !< `decorations='figure'` opens the window without the system's frame and draws one: a title bar with the icon
   !< (`set_icon`), the program's main menu bar (`ig_begin_main_menu_bar`) inside it, the title centred, and the
   !< minimize, maximize (restore) and close buttons, in the colours of the palette's roles. The bar drags the window,
   !< its edges resize it, a double-click on it maximizes; close takes the quit path of the system's close button
   !< (`set_confirm_quit`). `buttons` puts them on the `'right'` (the default) or the `'left'` (the default on macOS).
   class(app_object), intent(inout)         :: self        !< Application.
   character(len=*),  intent(in)            :: title       !< Window title.
   integer(int32),    intent(in)            :: width       !< Width [logical pixels].
   integer(int32),    intent(in)            :: height      !< Height [logical pixels].
   logical,           intent(in),  optional :: vsync       !< Synchronize with the display (default true).
   integer(int32),    intent(out), optional :: stat        !< Status: `FIG_ERR_FAILED` without a display or OpenGL 3,
                                                           !< `FIG_ERR_ARGUMENT` for a wrong size or option.
   character(len=*),  intent(in),  optional :: ini_file    !< File keeping the window layout (default: none).
   character(len=*),  intent(in),  optional :: decorations !< The window's frame: `'native'` (default) or `'figure'`.
   character(len=*),  intent(in),  optional :: buttons     !< With `'figure'`: `'right'` or `'left'` (default: the
                                                           !< platform's side, left on macOS).
   integer(c_int)                           :: status      !< Native status.
   integer(c_int)                           :: v           !< vsync flag.

   if (figure_refused('app%init', stat)) return ! a task does not draw
   status = frame_options(decorations, buttons)
   if (status /= FIG_OK) then
      call figure_check(status, stat)
      return
   endif
   v = 1_c_int
   if (present(vsync)) v = merge(1_c_int, 0_c_int, vsync)
   call renderer_install() ! the path's renderers (szaghi/figure#15 §2: the build mode picks the implementation)
   call plot_native_install() ! the path's plot hooks (the 3-D views' colormaps on the Fortran path)
   call plot_save_install() ! the plots' saves as foresight figures (szaghi/figure#17 3.3)
   call sc_attach() ! the path's scope record attached to the frames (the Fortran path: szaghi/figure#15 G3)
   call hub_attach() ! the path's hub leaves: themes, last error, clock, frame, keys (szaghi/figure#15 G3)
   call style_attach() ! the path's style engine: the initial style, the system's theme (szaghi/figure#15 G3)
   call font_attach() ! the path's font registry: the hub's fonts by name (szaghi/figure#15 G3)
   call ap_attach() ! the path's application layer attached to the hub (the Fortran path: szaghi/figure#15 G3)
   status = loop_init(title, int(width, c_int), int(height, c_int), v)
   if (status == FIG_OK .and. present(ini_file)) status = core_set_ini_file(ini_file)
   call figure_check(status, stat)
   endsubroutine app_init

   module recursive subroutine app_init_headless(self, width, height, stat, decorations, buttons)
   !< Create the contexts on a virtual `width` x `height` display, without window or GPU.
   !<
   !< `decorations='figure'` draws the title bar of `init`'s `decorations='figure'` as in a window, for tests: its
   !< buttons' actions are recorded as state (`test_frame_state`), close takes the quit path.
   class(app_object), intent(inout)         :: self        !< Application.
   integer(int32),    intent(in)            :: width       !< Width [pixels].
   integer(int32),    intent(in)            :: height      !< Height [pixels].
   integer(int32),    intent(out), optional :: stat        !< Status: `FIG_ERR_ARGUMENT` for a wrong size or option.
   character(len=*),  intent(in),  optional :: decorations !< `'native'` (default: no bar) or `'figure'`.
   character(len=*),  intent(in),  optional :: buttons     !< With `'figure'`: `'right'` or `'left'`.
   integer(c_int)                           :: status      !< Native status.

   if (figure_refused('app%init_headless', stat)) return ! a task does not draw
   status = frame_options(decorations, buttons)
   call renderer_install() ! the path's renderers (szaghi/figure#15 §2: the build mode picks the implementation)
   call plot_native_install() ! the path's plot hooks (the 3-D views' colormaps on the Fortran path)
   call plot_save_install() ! the plots' saves as foresight figures (szaghi/figure#17 3.3)
   call sc_attach() ! the path's scope record attached to the frames (the Fortran path: szaghi/figure#15 G3)
   call hub_attach() ! the path's hub leaves: themes, last error, clock, frame, keys (szaghi/figure#15 G3)
   call style_attach() ! the path's style engine: the initial style, the system's theme (szaghi/figure#15 G3)
   call font_attach() ! the path's font registry: the hub's fonts by name (szaghi/figure#15 G3)
   call ap_attach() ! the path's application layer attached to the hub (the Fortran path: szaghi/figure#15 G3)
   if (status == FIG_OK) status = loop_init_headless(int(width, c_int), int(height, c_int))
   call figure_check(status, stat)
   endsubroutine app_init_headless

   function frame_options(decorations, buttons) result(status)
   !< Give the frame options to the native layer, before init: `FIG_ERR_ARGUMENT` for an unknown value.
   character(len=*), intent(in), optional :: decorations !< `'native'` or `'figure'`.
   character(len=*), intent(in), optional :: buttons     !< `'right'` or `'left'`.
   integer(c_int)                         :: status      !< Native status.
   integer(c_int)                         :: d           !< Decorations code.
   integer(c_int)                         :: b           !< Buttons code.

   d = 0_c_int
   b = 0_c_int
   if (present(decorations)) then
      select case (decorations)
      case ('native')
         d = 0_c_int
      case ('figure')
         d = 1_c_int
      case default
         d = -1_c_int
      endselect
   endif
   if (present(buttons)) then
      select case (buttons)
      case ('right')
         b = 1_c_int
      case ('left')
         b = 2_c_int
      case default
         b = -1_c_int
      endselect
   endif
   status = loop_frame_options(d, b)
   endfunction frame_options

   module recursive subroutine app_set_icon_image(self, image, stat)
   !< The window's icon (task bar, dock, the title bar of `decorations='figure'`) from an image, `image(4, width,
   !< height)`: `image(:, i, j)` = R, G, B, A of pixel (i, j), j = 1 the top row. Window mode only (and a window's
   !< program captured headless, `FIGURE_CAPTURE_HEADLESS`: the title bar's icon); 1 to 1024 pixels a side (64 x 64 or
   !< 256 x 256 are usual).
   class(app_object), intent(inout)                     :: self        !< Application.
   integer(int8),     intent(in), contiguous, target    :: image(:,:,:) !< Pixels.
   integer(int32),    intent(out), optional             :: stat        !< Status: `FIG_ERR_STATE` in headless and remote
                                                                       !< modes, `FIG_ERR_ARGUMENT` for a wrong shape,
                                                                       !< `FIG_ERR_FAILED` where the system has no
                                                                       !< window icons (the title bar's is set).

   if (figure_refused('app%set_icon', stat)) return ! a task does not draw
   if (size(image, 1) /= 4) then
      call figure_fail(FIG_ERR_ARGUMENT, 'set_icon: the image is rgba(4, width, height)', stat)
      return
   endif
   call figure_check(frame_set_icon_rgba(c_loc(image), int(size(image, 2), c_int), int(size(image, 3), c_int)), stat)
   endsubroutine app_set_icon_image

   module recursive subroutine app_set_icon_glyph(self, icon, stat)
   !< The window's icon from one of the bundled icons, `ICON_*`: rendered at 64 x 64 pixels in the palette's text on
   !< accent colour on a rounded square of its accent; the title bar of `decorations='figure'` shows the glyph in the
   !< accent colour. Window mode only (and a window's program captured headless, `FIGURE_CAPTURE_HEADLESS`: the title
   !< bar's icon).
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: icon !< One `ICON_*` constant.
   integer(int32),    intent(out), optional :: stat !< Status: `FIG_ERR_STATE` in headless and remote modes,
                                                    !< `FIG_ERR_ARGUMENT` if `icon` is not one icon, `FIG_ERR_FAILED`
                                                    !< where the system has no window icons (the title bar's is set).

   if (figure_refused('app%set_icon', stat)) return ! a task does not draw
   call figure_check(frame_set_icon_glyph(icon), stat)
   endsubroutine app_set_icon_glyph

   module recursive subroutine app_init_remote(self, port, host, width, height, port_used, quiet, max_fps, compress, lossy, &
          token, url, stat)
   !< Create the contexts and serve the UI to a web browser on `http://host:port/` instead of opening a window: the
   !< program needs no display or GPU (a cluster node will do). One browser at a time, which can come and go while the
   !< program runs. The page and its connection need an access token in the address (`http://localhost:8080/?token=...`,
   !< printed at start, returned in `url`): 32 random hex digits, or `token` (`token=''` disables it: anyone who reaches
   !< the port then controls the program). Keep the default host (127.0.0.1) and reach a remote machine through an SSH
   !< tunnel (`ssh -L 8080:localhost:8080 node`).
   !<
   !< A browser has no vsync to pace the program, so frames are capped at `max_fps` per second (default 60), and a
   !< frame is sent only once the previous one has left: with a slow client the newest frame goes, the ones in between
   !< are skipped. A frame equal to the last one sent is not sent again. Vertices travel in 12 bytes instead of 20, and
   !< `compress` deflates frames and textures: `'auto'` (default) while the client is the bottleneck (frames are being
   !< skipped), `'always'`, or `'never'`; deflate costs about 7 ms of CPU per MB and shrinks frames 2.5 to 3.5 times.
   !< With `lossy` (default true) an image updated in consecutive frames (a 3-D view while the camera moves) travels as
   !< JPEG at quality 75 while it changes, 30 to 190 times smaller than raw, and exact once it has not changed for
   !< 150 ms; `lossy=.false.` always sends exact pixels. Images with transparent pixels always go exact.
   class(app_object), intent(inout)         :: self      !< Application.
   integer(int32),    intent(in),  optional :: port      !< Port (default 8080; 0: any free port).
   character(len=*),  intent(in),  optional :: host      !< Address to listen on (default 127.0.0.1).
   integer(int32),    intent(in),  optional :: width     !< Display width until the browser's [pixels] (default 1280).
   integer(int32),    intent(in),  optional :: height    !< Display height until the browser's [pixels] (default 800).
   integer(int32),    intent(out), optional :: port_used !< The port listened on (useful with port 0).
   logical,           intent(in),  optional :: quiet     !< Do not print the address to open (default false).
   real(real64),      intent(in),  optional :: max_fps   !< Most frames per second (default 60; 0: no cap).
   character(len=*),  intent(in),  optional :: compress  !< Deflate frames and textures: 'auto', 'always', 'never'.
   logical,           intent(in),  optional :: lossy     !< Changing images as JPEG, exact when still (default true).
   character(len=*),  intent(in),  optional :: token     !< Access token (default: random; '': none).
   character(len=*),  intent(out), optional :: url       !< The address to open, with the token (blank-padded).
   integer(int32),    intent(out), optional :: stat      !< Status.
   integer(c_int)                           :: p         !< Requested port.
   integer(c_int)                           :: bound     !< Port listened on.
   integer(c_int)                           :: w         !< Display width.
   integer(c_int)                           :: h         !< Display height.
   integer(c_int)                           :: status    !< Native status.
   logical                                  :: talk      !< Print the address.
   integer(c_int)                           :: zmode     !< Compression: 0 auto, 1 always, 2 never.
   character(len=256)                       :: tok       !< The token in effect (at most 256 characters).
   character(len=8)                         :: port_text !< The port, as text.
   integer(c_int)                           :: ntok      !< Its length.
   character(len=:), allocatable            :: address   !< The address to open.

   if (present(port_used)) port_used = 0_int32
   if (present(url)) url = ''
   if (figure_refused('app%init_remote', stat)) return ! a task does not draw
   if (present(token)) then
      if (len(token) > len(tok) .or. verify(token, &
          'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~') /= 0) then ! safe in an address as it is
         call figure_fail(FIG_ERR_ARGUMENT, 'init_remote: token is at most 256 letters, digits or -._~', stat)
         return
      endif
   endif
   address = ''
   zmode = 0_c_int
   if (present(compress)) then ! checked before anything starts
      select case (compress)
      case ('auto')
         zmode = 0_c_int
      case ('always')
         zmode = 1_c_int
      case ('never')
         zmode = 2_c_int
      case default
         call figure_fail(FIG_ERR_ARGUMENT, "init_remote: compress is 'auto', 'always' or 'never'", stat)
         return
      endselect
   endif
   p = 8080_c_int
   if (present(port)) p = int(port, c_int)
   w = 1280_c_int
   if (present(width)) w = int(width, c_int)
   h = 800_c_int
   if (present(height)) h = int(height, c_int)
   call renderer_install() ! the path's renderers (szaghi/figure#15 §2: the build mode picks the implementation)
   call plot_native_install() ! the path's plot hooks (the 3-D views' colormaps on the Fortran path)
   call plot_save_install() ! the plots' saves as foresight figures (szaghi/figure#17 3.3)
   call sc_attach() ! the path's scope record attached to the frames (the Fortran path: szaghi/figure#15 G3)
   call hub_attach() ! the path's hub leaves: themes, last error, clock, frame, keys (szaghi/figure#15 G3)
   call style_attach() ! the path's style engine: the initial style, the system's theme (szaghi/figure#15 G3)
   call font_attach() ! the path's font registry: the hub's fonts by name (szaghi/figure#15 G3)
   call ap_attach() ! the path's application layer attached to the hub (the Fortran path: szaghi/figure#15 G3)
   if (present(host)) then
      status = loop_init_remote(w, h, host, p, bound)
   else
      status = loop_init_remote(w, h, '', p, bound)
   endif
   if (present(port_used)) port_used = int(bound, int32)
   if (status == FIG_OK) then
      if (present(max_fps)) then
         call loop_set_remote_fps(real(max_fps, c_double))
      else
         call loop_set_remote_fps(60.0_c_double)
      endif
      call loop_set_remote_compress(zmode)
      call loop_set_remote_lossy(.true.)
      if (present(lossy)) call loop_set_remote_lossy(lossy)
      if (present(token)) call loop_set_remote_token(token)
      ntok = loop_remote_token(tok)
      if (present(host)) then
         address = 'http://'//trim(host)
      else
         address = 'http://localhost'
      endif
      write(port_text, '(I0)') bound
      address = address//':'//trim(port_text)//'/'
      if (ntok > 0_c_int) address = address//'?token='//tok(1:ntok)
      if (present(url)) url = address
   endif
   talk = .true.
   if (present(quiet)) talk = .not. quiet
   if (status == FIG_OK .and. talk) then
      write(output_unit, '(A)') 'FIGURE: open '//address//' in a web browser'
      flush(output_unit)
   endif
   call figure_check(status, stat)
   endsubroutine app_init_remote

   module recursive function app_next_frame(self, stat) result(running)
   !< Render the open frame (if any), then process input and open the next; `.false.` when the user quits. The usage
   !< errors of the frame just ended (a wrong end, a scope left open, a drawing call with no frame open: `set_checks`)
   !< are reported here: `FIG_ERR_STATE` with every message, one per line, in `figure_last_error`; the scopes left
   !< open have been closed and the next frame is open, so the loop can go on. In mode 'recover' they are shown in a
   !< notification instead and the status is `FIG_OK`. See errors.md, "Pairing and frames".
   class(app_object), intent(inout)        :: self    !< Application.
   integer(int32),    intent(out), optional :: stat   !< Status.
   logical                                 :: running !< Keep looping.
   integer(c_int)                          :: status  !< Native status.
   integer(c_int)                          :: r       !< Running flag.
   integer(c_int)                          :: show    !< 1: notify the usage errors ('recover').

   running = .false.
   if (figure_refused('app%next_frame', stat)) return ! a task does not draw
   running = .false.
   if (self%in_frame) then
      self%in_frame = .false.
      status = loop_end_frame()
      if (status /= FIG_OK) then
         call figure_check(status, stat)
         return
      endif
   endif
   status = loop_begin_frame(r)
   running = status == FIG_OK .and. r /= 0_c_int
   self%in_frame = running
   if (status == FIG_OK) then
      status = sc_report(show) ! the usage errors of the frame ended (and of calls between frames)
      if (show == 1_c_int) call self%notify(figure_last_error(), 'error', 10.0_real64)
   endif
   call figure_check(status, stat)
   endfunction app_next_frame

   module recursive subroutine app_set_checks(self, mode, stat)
   !< What a usage error does: a wrong end (one that does not close the innermost open scope, or follows a begin that
   !< returned false where the rule is "end only after a true begin"), a scope left open at the end of the frame, a
   !< drawing procedure called with no frame open. FIGURE keeps a record of the scopes open in the frame (every
   !< begin/end and push/pop pair it wraps) and checks each end against it before Dear ImGui sees it; the messages
   !< name the Fortran calls (`ig_end_table: the open scope is ig_tree_node('Blocks') (close it with ig_tree_pop
   !< before ig_end_table)`). `mode`:
   !<
   !< - `'abort'`: the program stops (`error stop`, the message on standard error) at the call that breaks the rule,
   !<   or at `next_frame` for a scope left open; calls outside FIGURE (raw bindings) meet Dear ImGui's own assertions;
   !< - `'report'` (the default): the wrong call is refused (it does nothing), the frame goes on, the scopes left open
   !<   are closed, and the next `next_frame` returns `FIG_ERR_STATE` with every message (without its `stat`: `error
   !<   stop`, as any failure);
   !< - `'recover'`: as `'report'`, but an end whose scope is open further down first closes the scopes opened after
   !<   it, and `next_frame` shows the messages in a notification (`figure_last_error` has them) and returns `FIG_OK`.
   !<
   !< A call with a `stat` of its own (`ig_pop_style_color(stat=s)`) gets its usage error there, in every mode.
   !< Callable before `init*`; `destroy` restores the default. Statuses: `FIG_ERR_ARGUMENT` for another mode,
   !< `FIG_ERR_STATE` from a task. The same in every mode (window, headless, remote).
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: mode !< 'abort', 'report' or 'recover'.
   integer(int32),    intent(out), optional :: stat !< Status.
   integer(c_int)                           :: m    !< Mode code.

   if (figure_refused('app%set_checks', stat)) return ! the loop's thread only
   select case (mode)
   case ('abort')
      m = 0_c_int
   case ('report')
      m = 1_c_int
   case ('recover')
      m = 2_c_int
   case default
      call figure_fail(FIG_ERR_ARGUMENT, "app%set_checks: mode is 'abort', 'report' or 'recover', not '"//mode//"'", stat)
      return
   endselect
   call figure_check(sc_set_checks(m), stat)
   endsubroutine app_set_checks

   module recursive subroutine app_set_lazy(self, enabled, max_wait)
   !< Lazy redraw (default on): once the UI settles, sleep until input or `max_wait` seconds (default 0.5). Callable
   !< from any thread (a task included).
   class(app_object), intent(inout)      :: self     !< Application.
   logical,           intent(in)         :: enabled  !< Lazy redraw on.
   real(real64),      intent(in), optional :: max_wait !< Longest sleep [s]: the refresh period of live data.
   real(c_double)                        :: w        !< Longest sleep [s].

   w = 0.5_c_double
   if (present(max_wait)) w = real(max_wait, c_double)
   call loop_set_lazy(enabled, w)
   endsubroutine app_set_lazy

   module recursive subroutine app_set_style(self, name, lines, stat, look, palette, auto_dark, auto_light)
   !< The style of the interface, the plots and the window's background, after `init*`: by name, or by its two parts,
   !< a look (the geometry) and a palette (the colours). Changing one part keeps the other.
   !<
   !< Names (each a theme file, `themes/<name>.toml`, embedded):
   !<
   !< - `'seal'` (the default), `'seal-light'`: FIGURE's, from its mark: ink (or paper) and one vermilion, spent on
   !<   what the user touches and on the first plotted line; square corners;
   !< - `'paper'`: for publication, black on white, thin borders, line colours that survive greyscale printing;
   !< - `'high-contrast'`: white on black with yellow accents, text at 7:1 or more (WCAG AAA);
   !< - `'dark'`, `'light'`, `'classic'`: Dear ImGui's own styles, with ImPlot's default line colours.
   !<
   !< Looks: `'seal'`, `'fusion'`, `'adwaita'`, `'fluent'`. Palettes: `'seal'`, `'seal-light'`, `'paper'`,
   !< `'high-contrast'`, `'nord'`, `'solarized-dark'`, `'solarized-light'`, `'gruvbox-dark'`, `'gruvbox-light'`,
   !< `'dracula'`, `'catppuccin-mocha'`, `'catppuccin-latte'`, `'tokyo-night'`, `'one-dark'`, and `'auto'`, which
   !< follows the system's light or dark setting (`auto_dark`, default `'seal'`; `auto_light`, default `'seal-light'`)
   !< and changes with it while the program runs; in headless and remote modes the setting is unknown and counts as
   !< dark. A palette's colours are derived from twelve roles and checked for contrast (docs, Styles, Palettes).
   !<
   !< The parts are applied in order, all or none: `name`, then `look`, then `palette`, then `lines` (`'okabe-ito'`
   !< replaces the line colours with Okabe and Ito's colour-blind-safe set). The environment variable `FIGURE_STYLE`
   !< picks the style at initialisation; this call overrides it. The font and its size are kept; colours and variables
   !< changed by name are reset by the part that sets them.
   class(app_object), intent(inout)         :: self       !< Application.
   character(len=*),  intent(in),  optional :: name       !< Style name.
   character(len=*),  intent(in),  optional :: lines      !< Line palette: `'okabe-ito'` (default: the style's own).
   integer(int32),    intent(out), optional :: stat       !< Status: `FIG_ERR_ARGUMENT` for an unknown name, look or
                                                          !< palette, a palette below the contrast rule, or no argument.
   character(len=*),  intent(in),  optional :: look       !< Look: the geometry (rounding, padding, spacing, borders).
   character(len=*),  intent(in),  optional :: palette    !< Palette: the colours, or `'auto'`.
   character(len=*),  intent(in),  optional :: auto_dark  !< Palette of `'auto'` on a dark system (default `'seal'`).
   character(len=*),  intent(in),  optional :: auto_light !< Palette of `'auto'` on a light system (default
                                                          !< `'seal-light'`).

   if (figure_refused('app%set_style', stat)) return ! a task does not draw
   call figure_check(style_set_parts(opt_trim(name), opt_trim(look), opt_trim(palette), opt_trim(auto_dark), &
                                     opt_trim(auto_light), opt_trim(lines)), stat)
   endsubroutine app_set_style

   module recursive subroutine app_palette_color(self, role, rgba, stat)
   !< The colour of a palette role in effect, as `[r, g, b, a]` in [0, 1]: `'background'`, `'surface'`,
   !< `'raised_surface'`, `'border'`, `'text'`, `'dimmed_text'`, `'accent'`, `'text_on_accent'`, `'selection'`,
   !< `'success'`, `'warning'`, `'error'`. With a style that has no palette (`'dark'`, `'light'`, `'classic'`, a theme
   !< file without one), the roles are read from Dear ImGui's colours (`WindowBg`, `FrameBg`, `Button`, `Border`,
   !< `Text`, `TextDisabled`, `CheckMark`, `Header`), and success, warning and error are Okabe and Ito's bluish green,
   !< orange and vermilion. After `init*`; the same in every mode.
   class(app_object), intent(inout)         :: self    !< Application.
   character(len=*),  intent(in)            :: role    !< Role name.
   real(real64),      intent(out)           :: rgba(4) !< Colour, components in [0, 1].
   integer(int32),    intent(out), optional :: stat    !< Status: `FIG_ERR_ARGUMENT` for an unknown role.
   real(c_float)                            :: c(4)    !< Native colour.

   rgba = 0.0_real64
   if (figure_refused('app%palette_color', stat)) return ! a task does not draw
   c = 0.0_c_float
   call figure_check(style_palette_color(role(1:len_trim(role)), c), stat)
   rgba = real(c, real64)
   endsubroutine app_palette_color

   module recursive subroutine app_notify(self, text, kind, seconds, stat)
   !< Tell the user something without a dialog: a notification drawn by FIGURE after the program's windows, in the
   !< bottom-right corner (above a bottom side bar), the newest at the bottom, older ones stacked above. `kind`:
   !< `'info'` (default), `'success'`, `'warning'` or `'error'`, drawn with its palette role (accent, success, warning,
   !< error) and its icon (`ICON_INFO`, `ICON_CIRCLE_CHECK`, `ICON_TRIANGLE_ALERT`, `ICON_CIRCLE_X`). It stays
   !< `seconds` (default 5; 0 or less: until clicked), fading out in its last half second, timed by the frame time
   !< (the fixed one in headless mode and in recordings); a click dismisses it. The last 100 are kept
   !< (`notifications`). Statuses: `FIG_ERR_STATE` before `init*` or from a task, `FIG_ERR_ARGUMENT` for an unknown
   !< kind. The same in every mode.
   class(app_object), intent(inout)         :: self    !< Application.
   character(len=*),  intent(in)            :: text    !< What to tell (UTF-8; wrapped).
   character(len=*),  intent(in),  optional :: kind    !< 'info', 'success', 'warning' or 'error'.
   real(real64),      intent(in),  optional :: seconds !< Time shown [s] (default 5; <= 0: until clicked).
   integer(int32),    intent(out), optional :: stat    !< Status.
   integer(c_int)                           :: k       !< Kind code.
   real(c_double)                           :: s       !< Seconds.
   character(len=:), allocatable            :: icon    !< Its icon.

   if (figure_refused('app%notify', stat)) return ! a task does not draw
   k = 0_c_int
   icon = ICON_INFO
   if (present(kind)) then
      select case (kind)
      case ('info')
         k = 0_c_int
      case ('success')
         k = 1_c_int
         icon = ICON_CIRCLE_CHECK
      case ('warning')
         k = 2_c_int
         icon = ICON_TRIANGLE_ALERT
      case ('error')
         k = 3_c_int
         icon = ICON_CIRCLE_X
      case default
         call figure_fail(FIG_ERR_ARGUMENT, "app%notify: kind is 'info', 'success', 'warning' or 'error', not '"// &
                          kind//"'", stat)
         return
      endselect
   endif
   s = 5.0_c_double
   if (present(seconds)) s = real(seconds, c_double)
   call figure_check(hub_notify(text, k, icon, s), stat)
   endsubroutine app_notify

   module recursive subroutine app_notifications(self, list, kinds, shown)
   !< The notifications kept, the last 100, oldest first: their texts (`list`, padded with blanks to the longest),
   !< their kinds (`'info'`, ...) and whether each is still shown (not yet timed out or dismissed). None before
   !< `init*`.
   class(app_object),             intent(in)            :: self     !< Application.
   character(len=:), allocatable, intent(out)           :: list(:)  !< Texts.
   character(len=7), allocatable, intent(out), optional :: kinds(:) !< Kinds.
   logical,          allocatable, intent(out), optional :: shown(:) !< Still shown.
   character(len=7), parameter                          :: NAMES(0:3) = ['info   ', 'success', 'warning', 'error  ']
   character(kind=c_char, len=4096)                     :: buf      !< A text.
   integer(c_int)                                       :: n, i, l, k, sh, longest !< Counters, state.

   if (figure_refused('app%notifications')) then ! a task does not draw: empty lists
      allocate(character(len=0) :: list(0))
      if (present(kinds)) allocate(kinds(0))
      if (present(shown)) allocate(shown(0))
      return
   endif
   if (notification_count(n) /= FIG_OK) n = 0_c_int
   longest = 0_c_int
   do i = 1_c_int, n
      if (notification_get(i, buf(1:0), l, k, sh) == FIG_OK) longest = max(longest, min(l, len(buf, c_int)))
   enddo
   allocate(character(len=longest) :: list(n))
   if (present(kinds)) allocate(kinds(n))
   if (present(shown)) allocate(shown(n))
   do i = 1_c_int, n
      l = 0_c_int
      k = 0_c_int
      sh = 0_c_int
      if (notification_get(i, buf, l, k, sh) /= FIG_OK) cycle
      list(i) = buf(1:min(l, len(buf, c_int)))
      if (present(kinds)) kinds(i) = NAMES(k)
      if (present(shown)) shown(i) = sh == 1_c_int
   enddo
   endsubroutine app_notifications

   module recursive subroutine app_set_font(self, font, size, stat)
   !< The default font of the interface, after `init*`: `'plex-sans'` (IBM Plex Sans, bundled: the default, at 15
   !< logical pixels), `'plex-mono'` (IBM Plex Mono, bundled: monospace, every character as wide), `'proggy'` (Dear
   !< ImGui's own 13-pixel bitmap font), or the path of a TrueType/OpenType file; `size` in logical pixels (multiplied
   !< by the display's content scale), kept if absent.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: font !< Font.
   real(real64),      intent(in),  optional :: size !< Size [logical pixels], in (0, 200].
   integer(int32),    intent(out), optional :: stat !< Status: `FIG_ERR_FAILED` if the file cannot be read,
                                                    !< `FIG_ERR_ARGUMENT` if it is not a font or the size is wrong.
   real(c_double)                           :: s    !< Size; 0: keep.

   if (figure_refused('app%set_font', stat)) return ! a task does not draw
   s = 0.0_c_double
   if (present(size)) then
      if (.not. (size > 0.0_real64)) then
         call figure_fail(FIG_ERR_ARGUMENT, 'set_font: size must be in (0, 200] pixels', stat)
         return
      endif
      s = real(size, c_double)
   endif
   call figure_check(font_set(font(1:len_trim(font)), s), stat)
   endsubroutine app_set_font

   module recursive subroutine app_add_fallback_font(self, file, stat)
   !< A fallback font of the program's own, a TrueType/OpenType file: merged into every text font (the bundled ones,
   !< `'proggy'` and the files of `set_font`/`ig_push_font`, loaded already or later) after IBM Plex, the Lucide icons
   !< and the bundled fallback, Noto Sans Math, so it gives only the glyphs they all lack; several are asked in the
   !< order they are added. Its letters are scaled to the text font's em and stand on its baseline. After `init*`,
   !< between frames (not inside one); a file added already is not added again; it lasts until `destroy`. At most 13
   !< (Dear ImGui's 16 sources per font). The same in every mode (in remote mode the browser receives the glyphs).
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: file !< TrueType/OpenType file.
   integer(int32),    intent(out), optional :: stat !< Status: `FIG_ERR_FAILED` if the file cannot be read,
                                                    !< `FIG_ERR_ARGUMENT` if it is not a font or 13 are added already,
                                                    !< `FIG_ERR_STATE` before `init*` or inside a frame.

   if (figure_refused('app%add_fallback_font', stat)) return ! a task does not draw
   call figure_check(font_add_fallback(file(1:len_trim(file))), stat)
   endsubroutine app_add_fallback_font

   module recursive subroutine app_load_style(self, file, stat)
   !< Apply a theme file (the format of the files in `themes/`: docs, Styles, Theme files), after `init*`. Sizes in the
   !< file are logical pixels; what the file does not set comes from its `base`.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: file !< Theme file.
   integer(int32),    intent(out), optional :: stat !< Status: `FIG_ERR_FAILED` if unreadable, `FIG_ERR_ARGUMENT` if
                                                    !< malformed (the message gives the line).

   if (figure_refused('app%load_style', stat)) return ! a task does not draw
   call figure_check(style_load(file(1:len_trim(file))), stat)
   endsubroutine app_load_style

   module recursive subroutine app_save_style(self, file, stat)
   !< Write the style in effect as a theme file: its base, background, line colours, and every colour and variable
   !< that differs from the base (sizes in logical pixels; colours as 8-bit hex, alphas exact). Changes made by name
   !< or in the style editor (`ig_show_style_editor`) are kept; `load_style` reads the file back.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: file !< Theme file to write.
   integer(int32),    intent(out), optional :: stat !< Status: `FIG_ERR_FAILED` if it cannot be written.

   if (figure_refused('app%save_style', stat)) return ! a task does not draw
   call figure_check(style_save(file(1:len_trim(file))), stat)
   endsubroutine app_save_style

   module recursive subroutine app_set_docking(self, enabled, stat)
   !< Docking on (the default since `init*`) or off: with docking on, a window dragged by its title bar docks into
   !< another window or into a dock space (`ig_dock_space`). After `init*`.
   class(app_object), intent(inout)         :: self    !< Application.
   logical,           intent(in)            :: enabled !< Docking on.
   integer(int32),    intent(out), optional :: stat    !< Status: `FIG_ERR_STATE` before `init*`.

   if (figure_refused('app%set_docking', stat)) return ! a task does not draw
   call figure_check(core_set_docking(enabled), stat)
   endsubroutine app_set_docking

   module recursive subroutine app_request_frames(self, n)
   !< Draw at least `n` more frames without waiting for input (e.g. after new data arrived). It raises the count of
   !< frames still to draw, never lowers it: concurrent requests keep the largest. Callable from any thread (a task, an
   !< OpenMP thread): from another thread than the loop's it also wakes a lazy loop that is waiting, so the first of
   !< the frames starts at once.
   class(app_object), intent(inout) :: self !< Application.
   integer(int32),    intent(in)    :: n    !< Frames.

   call loop_request_frames(int(n, c_int))
   endsubroutine app_request_frames

   module recursive subroutine app_wake(self)
   !< The next frame starts without waiting for input or `max_wait`, from any thread (a FIGURE task, an OpenMP thread,
   !< an MPI progress thread): a lazy loop that is waiting stops waiting, in every mode (window: an event; remote: the
   !< wait on the network ends; headless: the loop never waits). From the loop's own thread, the next `next_frame` does
   !< not wait. Never refused: a task may call it. Before `init*` it does nothing.
   class(app_object), intent(in) :: self !< Application.

   call loop_app_wake()
   endsubroutine app_wake

   module recursive subroutine app_set_confirm_quit(self, enabled)
   !< With `enabled`, the window's close button (and the system's quit) no longer ends `next_frame`: the request is
   !< reported by `quit_requested`, and the program quits with `quit` (after asking to save, for example). Callable
   !< from any thread (a task included).
   class(app_object), intent(inout) :: self    !< Application.
   logical,           intent(in)    :: enabled !< Ask first.

   call loop_set_confirm_quit(enabled)
   endsubroutine app_set_confirm_quit

   module recursive function app_quit_requested(self) result(requested)
   !< The user asked to quit (the window's close button) since the last call: true once per request. Only with
   !< `set_confirm_quit(.true.)`; otherwise the request ends `next_frame` at once. Callable from any thread (a task
   !< included): one caller gets each request.
   class(app_object), intent(inout) :: self      !< Application.
   logical                          :: requested !< Requested.

   requested = loop_quit_requested()
   endfunction app_quit_requested

   module recursive function app_dropped(self, paths, x, y, stat) result(any_dropped)
   !< The files and folders dropped on the window since the last frame (SDL's drop events), and where: true on the
   !< frame after the drop only, with `paths` the absolute paths (UTF-8, blank-padded to the longest; folders as
   !< folders, without a trailing separator) and (`x`, `y`) the point of the drop [pixels], the coordinates of
   !< `ig_item_rect` and of the mouse, so that the program can tell which window or region received it. Several files
   !< dropped at once come together, at one point. False, with `paths` empty, on every other frame; also before
   !< `init*` and from a task. Window mode: the system's drag and drop; headless mode: only the drops of `test_drop`;
   !< remote mode: none (a browser gives a page the dropped files' contents, not paths on the server: the page refuses
   !< them), but those of `test_drop`. Status: `FIG_ERR_STATE` before `init*` and from a task (a task does not draw:
   !< the task's status becomes `FIG_ERR_STATE` too); without `stat`, the result is `.false.` and nothing stops.
   class(app_object),             intent(in)            :: self        !< Application.
   character(len=:), allocatable, intent(out)           :: paths(:)    !< Paths dropped.
   real(real64),                  intent(out), optional :: x           !< Abscissa of the drop [pixels].
   real(real64),                  intent(out), optional :: y           !< Ordinate of the drop [pixels].
   integer(int32),                intent(out), optional :: stat        !< Status.
   logical                                              :: any_dropped !< Something was dropped.
   integer(c_int)                                       :: n           !< Paths.
   integer(c_int)                                       :: i           !< Counter.
   integer(c_int)                                       :: longest     !< The longest path [bytes].
   integer(c_int)                                       :: m           !< A path's length [bytes].
   real(c_float)                                        :: px, py      !< Point of the drop.
   character(len=0)                                     :: probe       !< A buffer for a length alone.

   n = 0_c_int
   px = 0.0_c_float
   py = 0.0_c_float
   if (.not. figure_refused('app%dropped', stat)) then
      if (loop_dropped(n, px, py) /= FIG_OK) then
         n = 0_c_int
         if (present(stat)) stat = int(FIG_ERR_STATE, int32)
      elseif (present(stat)) then
         stat = int(FIG_OK, int32)
      endif
   endif
   longest = 0_c_int
   do i = 1_c_int, n
      longest = max(longest, loop_dropped_path(i, probe))
   enddo
   allocate(character(len=longest) :: paths(n))
   do i = 1_c_int, n
      paths(i) = ''
      m = loop_dropped_path(i, paths(i))
   enddo
   if (present(x)) x = real(px, real64)
   if (present(y)) y = real(py, real64)
   any_dropped = n > 0_c_int
   endfunction app_dropped

   module recursive subroutine app_quit(self)
   !< End the loop: the next `next_frame` returns `.false.` (in every mode). Callable from any thread (a task
   !< included): from another thread than the loop's it also wakes a lazy loop that is waiting, so the loop ends at
   !< once.
   class(app_object), intent(inout) :: self !< Application.

   call loop_quit()
   endsubroutine app_quit

   module recursive subroutine app_set_title(self, text, stat)
   !< The window's title, after `init`: the document being edited and a mark when it has changes, for example. Shown in
   !< window mode; in remote and headless modes it is kept (read back by `title`) and nothing shows it.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: text !< Title.
   integer(int32),    intent(out), optional :: stat !< Status.

   if (figure_refused('app%set_title', stat)) return ! a task does not draw
   call figure_check(loop_set_title(text), stat)
   endsubroutine app_set_title

   module recursive function app_title(self) result(text)
   !< The window's title: the one given to `init` or the last `set_title` ('' before `init`, and in headless and remote
   !< modes until `set_title`).
   class(app_object), intent(in) :: self !< Application.
   character(len=:), allocatable :: text !< Title.

   if (figure_refused('app%title')) then ! a task does not draw
      text = ''
      return
   endif
   call loop_title(text)
   endfunction app_title

   module recursive subroutine app_open_file_dialog(self, id, filters, default_path, stat, prefer)
   !< Show the system's dialog to choose a file to open. It does not block: the interface keeps drawing, and the answer
   !< is read with `file_dialog_result(id, ...)` on the following frames. `filters`: entries `'name|pattern'`, the
   !< pattern being extensions separated by `;` (`'Input files|input;inp'`, `'All files|*'`). Window mode only:
   !< `FIG_ERR_STATE` in remote and headless modes (FIGURE's own browser, `open_file_browser`, works there).
   !< `prefer='figure'` opens FIGURE's browser instead (`open_file_browser`), in every mode, answered the same way;
   !< `'system'` (default) the system's dialog. Statuses: as the dialog or the browser opened; `FIG_ERR_ARGUMENT` for
   !< another `prefer`.
   class(app_object), intent(inout)         :: self         !< Application.
   character(len=*),  intent(in)            :: id           !< Dialog id (any text, used to read the answer).
   character(len=*),  intent(in),  optional :: filters(:)   !< File type filters.
   character(len=*),  intent(in),  optional :: default_path !< Folder or file to start from (relative: to the
                                                                    !< working directory; absent: that directory).
   integer(int32),    intent(out), optional :: stat         !< Status.
   character(len=*),  intent(in),  optional :: prefer       !< `'system'` (default) or `'figure'`: FIGURE's browser.

   call show_dialog(0_c_int, 'app%open_file_dialog', id, filters, default_path, prefer, stat)
   endsubroutine app_open_file_dialog

   module recursive subroutine app_save_file_dialog(self, id, filters, default_path, stat, prefer)
   !< Show the system's dialog to choose where to save (a new or an existing file); as `open_file_dialog`
   !< (`prefer='figure'`: FIGURE's browser, `save_file_browser`).
   class(app_object), intent(inout)         :: self         !< Application.
   character(len=*),  intent(in)            :: id           !< Dialog id.
   character(len=*),  intent(in),  optional :: filters(:)   !< File type filters.
   character(len=*),  intent(in),  optional :: default_path !< Folder or file to start from (relative: to the
                                                                    !< working directory; absent: that directory).
   integer(int32),    intent(out), optional :: stat         !< Status.
   character(len=*),  intent(in),  optional :: prefer       !< `'system'` (default) or `'figure'`: FIGURE's browser.

   call show_dialog(1_c_int, 'app%save_file_dialog', id, filters, default_path, prefer, stat)
   endsubroutine app_save_file_dialog

   module recursive subroutine app_open_folder_dialog(self, id, default_path, stat, prefer)
   !< Show the system's dialog to choose a folder; as `open_file_dialog` (`prefer='figure'`: FIGURE's browser,
   !< `open_file_browser` with `folders=.true.`).
   class(app_object), intent(inout)         :: self         !< Application.
   character(len=*),  intent(in)            :: id           !< Dialog id.
   character(len=*),  intent(in),  optional :: default_path !< Folder to start from (relative: to the working
                                                                    !< directory; absent: that directory).
   integer(int32),    intent(out), optional :: stat         !< Status.
   character(len=*),  intent(in),  optional :: prefer       !< `'system'` (default) or `'figure'`: FIGURE's browser.

   call show_dialog(2_c_int, 'app%open_folder_dialog', id, default_path=default_path, prefer=prefer, stat=stat)
   endsubroutine app_open_folder_dialog

   module recursive subroutine app_open_file_browser(self, id, filters, default_path, folders, stat)
   !< Show FIGURE's file browser to choose a file to open (or, with `folders`, a folder): a modal drawn by FIGURE in
   !< Dear ImGui, in the palette's colours, the same in window, remote and headless modes (in remote mode it lists the
   !< files of the machine the program runs on). It does not block: the answer is read with `file_dialog_result(id,
   !< ...)`, as a system dialog's, so a program switches between the two by changing this call. The browser lists the
   !< folder's entries (folders first, sizes, modification times; sorted by a click on a column's header), filtered by
   !< `filters` (as `open_file_dialog`'s, chosen in a list) with hidden files on request; a path field (Enter goes
   !< there, Tab completes), the parent folder, places (home, the working directory, the file systems' roots, the
   !< recent folders kept between runs in FIGURE's settings file) and a new folder. Escape or Cancel cancels. A folder
   !< that cannot be read is reported in the browser. Statuses: `FIG_ERR_STATE` before `init*`, from a task, or for an
   !< id with a dialog or a browser still open; `FIG_ERR_ARGUMENT` for a malformed filter.
   class(app_object), intent(inout)         :: self         !< Application.
   character(len=*),  intent(in)            :: id           !< Dialog id (any text, used to read the answer).
   character(len=*),  intent(in),  optional :: filters(:)   !< File type filters, `'name|pattern'` (the first in effect).
   character(len=*),  intent(in),  optional :: default_path !< Folder to start in, or a file (its folder; the file
                                                            !< selected); relative: to the working directory (absent:
                                                            !< that directory).
   logical,           intent(in),  optional :: folders      !< Choose a folder instead of a file (default false).
   integer(int32),    intent(out), optional :: stat         !< Status.
   integer(c_int)                           :: kind         !< 0 open a file, 2 choose a folder.

   if (figure_refused('app%open_file_browser', stat)) return ! a task does not draw
   kind = 0_c_int
   if (present(folders)) kind = merge(2_c_int, 0_c_int, folders)
   call show_file_browser(kind, id, filters, default_path, stat)
   endsubroutine app_open_file_browser

   module recursive subroutine app_save_file_browser(self, id, filters, default_path, stat)
   !< Show FIGURE's file browser to choose where to save: a name typed in the folder shown, or an existing file; a file
   !< that exists is replaced only after the user says so. As `open_file_browser`; `default_path` may name the file
   !< to propose (its folder need exist, the file need not).
   class(app_object), intent(inout)         :: self         !< Application.
   character(len=*),  intent(in)            :: id           !< Dialog id.
   character(len=*),  intent(in),  optional :: filters(:)   !< File type filters, `'name|pattern'`.
   character(len=*),  intent(in),  optional :: default_path !< Folder to start in, or the file to propose.
   integer(int32),    intent(out), optional :: stat         !< Status.

   if (figure_refused('app%save_file_browser', stat)) return ! a task does not draw
   call show_file_browser(1_c_int, id, filters, default_path, stat)
   endsubroutine app_save_file_browser

   module recursive subroutine app_file_dialog_result(self, id, path, done, cancelled, stat)
   !< The answer to the dialog or the browser `id`: `done` false while it is open; once answered, `done` true and
   !< either `path` (the file or folder chosen, absolute for the browser) or `cancelled` true. The answer is given once;
   !< then the id is free again, and until the next dialog `done` is false: poll it every frame. A dialog that failed
   !< (Linux without a portal or zenity) gives `done` true and `FIG_ERR_FAILED` with the reason.
   class(app_object),             intent(inout)         :: self      !< Application.
   character(len=*),              intent(in)            :: id        !< Dialog id.
   character(len=:), allocatable, intent(out)           :: path      !< Chosen path ('' while open or if cancelled).
   logical,                       intent(out)           :: done      !< The dialog was answered.
   logical,                       intent(out), optional :: cancelled !< The user cancelled it.
   integer(int32),                intent(out), optional :: stat      !< Status.
   character(kind=c_char, len=4096)                     :: buf       !< Path buffer.
   integer(c_int)                                       :: state     !< 0 open, 1 chosen, 2 cancelled, 3 failed.
   integer(c_int)                                       :: n         !< Path length.
   integer(c_int)                                       :: status    !< Status.

   done = .false.
   if (present(cancelled)) cancelled = .false.
   path = ''
   if (figure_refused('app%file_dialog_result', stat)) return ! a task does not draw
   status = os_file_dialog_result(id, len(id, c_int), buf, len(buf, c_int), state, n)
   done = state /= 0_c_int
   if (present(cancelled)) cancelled = state == 2_c_int
   if (state == 1_c_int) path = buf(1:min(n, len(buf, c_int)))
   call figure_check(status, stat)
   endsubroutine app_file_dialog_result

   module recursive subroutine app_save_image(self, path, xmin, ymin, xmax, ymax, stat)
   !< Write the rectangle (xmin, ymin)-(xmax, ymax) of the window [logical pixels, as `ig_item_rect` and
   !< `test_window_rect` give them] as a PNG file, at the screen's resolution, when the current frame is rendered.
   !< Ask for it outside the frame in which a menu or popup covers the rectangle (they would be in the picture).
   !< The outcome comes once, from `image_result`. Every mode: a window's pixels are read back from the GPU, headless
   !< and remote modes draw the frame with FIGURE's CPU renderer (capture.md). An empty rectangle or file name,
   !< `FIG_ERR_ARGUMENT`; before `init*`, `FIG_ERR_STATE`.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: path !< PNG file.
   real(real64),      intent(in)            :: xmin !< Left.
   real(real64),      intent(in)            :: ymin !< Top.
   real(real64),      intent(in)            :: xmax !< Right.
   real(real64),      intent(in)            :: ymax !< Bottom.
   integer(int32),    intent(out), optional :: stat !< Status.

   if (figure_refused('app%save_image', stat)) return ! a task does not draw
   call figure_check(loop_save_image(path, real(xmin, c_double), real(ymin, c_double), real(xmax, c_double), &
                                     real(ymax, c_double)), stat)
   endsubroutine app_save_image

   module recursive subroutine app_save_plot(self, title, file, width, height, theme, stat)
   !< Save the plot titled `title` as a foresight figure (SVG, PDF, LaTeX, HTML), from the frame that draws it next.
   class(app_object), intent(inout)         :: self   !< Application.
   character(len=*),  intent(in)            :: title  !< The plot's title.
   character(len=*),  intent(in)            :: file   !< File (`.svg`, `.pdf`, `.tex`, `.html`).
   real(real64),      intent(in),  optional :: width  !< Page width [pixels].
   real(real64),      intent(in),  optional :: height !< Page height [pixels].
   character(len=*),  intent(in),  optional :: theme  !< foresight's theme.
   integer(int32),    intent(out), optional :: stat   !< Status.
   real(real64)                             :: w, h   !< Page size (0: the plot's).
   character(len=:), allocatable            :: th, msg, ext !< Theme, message, the file's extension.
   integer(int32)                           :: st, k  !< Status, the extension's dot.

   if (figure_refused('app%save_plot', stat)) return ! a task does not draw
   if (len_trim(title) == 0) then
      call figure_fail(FIG_ERR_ARGUMENT, 'app%save_plot: no plot title given', stat)
      return
   endif
   k = index(file, '.', back=.true.)
   ext = ''
   if (k > 0) ext = lower(trim(file(k + 1:)))
   if (ext /= 'svg' .and. ext /= 'pdf' .and. ext /= 'tex' .and. ext /= 'html') then
      call figure_fail(FIG_ERR_ARGUMENT, "app%save_plot: the file's extension is svg, pdf, tex or html: '"// &
                       trim(file)//"'", stat)
      return
   endif
   if (.not. cap_writer_set()) then
      call figure_fail(FIG_ERR_STATE, 'app%save_plot: called before init', stat)
      return
   endif
   w = 0.0_real64
   h = 0.0_real64
   th = ''
   if (present(width)) w = width
   if (present(height)) h = height
   if (present(theme)) th = theme
   call cap_request(title, file, w, h, th, core_frame_count(), st, msg)
   select case (st)
   case (0_int32)
      if (present(stat)) stat = FIG_OK
   case (1_int32)
      call figure_fail(FIG_ERR_STATE, 'app%save_plot: '//msg, stat)
   case default
      call figure_fail(FIG_ERR_ARGUMENT, 'app%save_plot: '//msg, stat)
   endselect
   endsubroutine app_save_plot

   module recursive subroutine app_plot_result(self, path, done, message, stat)
   !< The outcome of `save_plot`, once: `done` and the file, `message` what was not saved; or `FIG_ERR_FAILED`.
   class(app_object),             intent(inout)         :: self    !< Application.
   character(len=:), allocatable, intent(out)           :: path    !< The file ('' until done).
   logical,                       intent(out)           :: done    !< Written, or failed.
   character(len=:), allocatable, intent(out), optional :: message !< What was not saved, or the failure's reason.
   integer(int32),                intent(out), optional :: stat    !< Status.
   character(len=:), allocatable                        :: msg     !< Message.
   logical                                              :: failed  !< Failed.

   done = .false.
   path = ''
   if (present(message)) message = ''
   if (figure_refused('app%plot_result', stat)) return ! a task does not draw
   call cap_result(core_frame_count(), path, done, failed, msg)
   if (present(message)) message = msg
   if (failed) then
      call figure_fail(FIG_ERR_FAILED, 'app%plot_result: '//msg, stat)
   elseif (present(stat)) then
      stat = FIG_OK
   endif
   endsubroutine app_plot_result

   module recursive subroutine app_image_result(self, path, done, stat)
   !< The outcome of `save_image`, once, after the frame that wrote it: `done` true and the file `path`, or
   !< `FIG_ERR_FAILED` with the reason (the file cannot be written). `done` false before and after: poll it every frame.
   class(app_object),             intent(inout)         :: self !< Application.
   character(len=:), allocatable, intent(out)           :: path !< The file ('' until done).
   logical,                       intent(out)           :: done !< Written, or failed.
   integer(int32),                intent(out), optional :: stat !< Status.
   character(kind=c_char, len=4096)                     :: buf  !< Path buffer.
   integer(c_int)                                       :: state !< 0 none, 2 written, 3 failed.
   integer(c_int)                                       :: n    !< Path length.
   integer(c_int)                                       :: status !< Status.

   done = .false.
   path = ''
   if (figure_refused('app%image_result', stat)) return ! a task does not draw
   status = loop_image_result(buf, state, n)
   done = state /= 0_c_int
   if (done) path = buf(1:min(n, len(buf, c_int)))
   call figure_check(status, stat)
   endsubroutine app_image_result

   module recursive subroutine app_save_layout(self, path, comment, stat)
   !< Write the layout to `path`: the windows' positions, sizes and docking (the dock nodes and which window is in
   !< which), the tables' columns: Dear ImGui's settings, as its ini text, for every window shown in this session and
   !< those read before. `comment` (lines separated by `new_line('a')`) is written first, each line led by '; ', which
   !< `load_layout` skips: the program's own state (the windows it opens on demand, say) for itself to read back.
   !< Any mode. `FIG_ERR_FAILED` if the file cannot be written.
   class(app_object), intent(inout)         :: self    !< Application.
   character(len=*),  intent(in)            :: path    !< File.
   character(len=*),  intent(in),  optional :: comment !< Lines to keep with it.
   integer(int32),    intent(out), optional :: stat    !< Status.

   if (figure_refused('app%save_layout', stat)) return ! a task does not draw
   if (present(comment)) then
      call figure_check(core_save_layout(path, comment), stat)
   else
      call figure_check(core_save_layout(path, ''), stat)
   endif
   endsubroutine app_save_layout

   module recursive subroutine app_load_layout(self, path, stat)
   !< Read a layout written by `save_layout` (or an ini file of Dear ImGui), applied before the next frame: the
   !< settings in effect are cleared, the file's are read, the dock nodes are rebuilt and the windows that exist take
   !< their saved position, size and dock; the others take theirs when they appear. A program that lays out its dock
   !< space with `ig_dock_layout_begin` should not lay it out again: the dock space has a layout again (the same id as
   !< when saved). `FIG_ERR_FAILED` if the file cannot be read, `FIG_ERR_ARGUMENT` if it holds no layout.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: path !< File.
   integer(int32),    intent(out), optional :: stat !< Status.

   if (figure_refused('app%load_layout', stat)) return ! a task does not draw
   call figure_check(core_load_layout(path), stat)
   endsubroutine app_load_layout

   module recursive subroutine app_add_window(self, name, visible, closable, in_view_menu, remember, stat)
   !< Register the window `name` (the name given to `ig_begin`) with FIGURE's window registry: `view_menu` lists it as a
   !< check item that shows and hides it, `ig_begin(name)` (without `open`) gives it a close button that hides it, and
   !< the preferences (`open_prefs`) keep whether it is shown from one run to the next. The program draws it only while
   !< `window_visible(name)` is true. After `init*`, before or after `open_prefs` (a window added after takes its kept
   !< visibility when added). Statuses: `FIG_ERR_ARGUMENT` for an empty name or one added already, `FIG_ERR_STATE`
   !< before `init*` or from a task. The same in every mode.
   class(app_object), intent(inout)         :: self         !< Application.
   character(len=*),  intent(in)            :: name         !< Window name, as given to `ig_begin`.
   logical,           intent(in),  optional :: visible      !< Shown at the first run (default true).
   logical,           intent(in),  optional :: closable     !< A close button (default true).
   logical,           intent(in),  optional :: in_view_menu !< Listed in the View menu (default true).
   logical,           intent(in),  optional :: remember     !< Shown or hidden as at the end of the last run (default true).
   integer(int32),    intent(out), optional :: stat         !< Status.

   if (figure_refused('app%add_window', stat)) return ! a task does not draw
   call figure_check(ap_window_add(name, flag(visible, .true.) == 1_c_int, flag(closable, .true.) == 1_c_int, &
                                   flag(in_view_menu, .true.) == 1_c_int, flag(remember, .true.) == 1_c_int), stat)
   endsubroutine app_add_window

   module recursive function app_window_visible(self, name, stat) result(visible)
   !< True while the registered window `name` is shown: draw it (`ig_begin`/`ig_end`) only then. Hidden by its close
   !< button, by the View menu, by a layout that does not show it, or by `set_window_visible`. Statuses:
   !< `FIG_ERR_ARGUMENT` for a name not added (`.false.`), `FIG_ERR_STATE` from a task.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: name    !< Window name.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: visible !< Shown.

   visible = .false.
   if (figure_refused('app%window_visible', stat)) return ! a task does not draw
   call figure_check(ap_window_visible(name, visible), stat)
   endfunction app_window_visible

   module recursive subroutine app_set_window_visible(self, name, visible, stat)
   !< Show or hide the registered window `name` from the program (a Log window shown when an error arrives). Statuses:
   !< `FIG_ERR_ARGUMENT` for a name not added, `FIG_ERR_STATE` from a task.
   class(app_object), intent(inout)         :: self    !< Application.
   character(len=*),  intent(in)            :: name    !< Window name.
   logical,           intent(in)            :: visible !< Shown.
   integer(int32),    intent(out), optional :: stat    !< Status.

   if (figure_refused('app%set_window_visible', stat)) return ! a task does not draw
   call figure_check(ap_window_set_visible(name, visible), stat)
   endsubroutine app_set_window_visible

   module recursive subroutine app_view_menu(self, label, stat)
   !< The View menu, inside a menu bar (`ig_begin_main_menu_bar` or `ig_begin_menu_bar`): a check item per registered
   !< window listed in it (its name without the `##` part), in the order added; then, with layouts, one item per layout
   !< (the current one checked: a click switches to it); then "Reset layout" (`reset_layout`), shown with layouts or
   !< once a dock space was laid out with `ig_dock_layout_begin`. Each frame, where the menu goes. Statuses:
   !< `FIG_ERR_STATE` with no frame open or from a task. The same in every mode.
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in),  optional :: label !< The menu's label (default 'View').
   integer(int32),    intent(out), optional :: stat  !< Status.

   if (figure_draw_refused('app%view_menu', stat)) return ! a task does not draw; a frame is open
   call figure_check(ap_view_menu(trim(opt(label))), stat)
   endsubroutine app_view_menu

   module recursive subroutine app_add_layout(self, name, windows, stat)
   !< Declare the layout `name`: an arrangement of the dock space the program builds when `ig_dock_layout_begin` returns
   !< true and `layout()` is `name` (FIGURE calls nothing of the program's: the builder is the program's code under
   !< that test). The first added is current, unless the preferences kept another. `windows`, the registered windows
   !< the layout shows (the other registered ones are hidden when it becomes current); absent, switching to it leaves
   !< them as they are. Statuses: `FIG_ERR_ARGUMENT` for an empty name or one added already, `FIG_ERR_STATE` before
   !< `init*` or from a task.
   class(app_object), intent(inout)         :: self       !< Application.
   character(len=*),  intent(in)            :: name       !< Layout name (shown in the View menu).
   character(len=*),  intent(in),  optional :: windows(:) !< The registered windows it shows (blank-padded).
   integer(int32),    intent(out), optional :: stat       !< Status.
   character(len=:), allocatable            :: joined     !< Window names, newline-separated.
   integer(int32)                           :: k          !< Counter.

   if (figure_refused('app%add_layout', stat)) return ! a task does not draw
   joined = ''
   if (present(windows)) then
      do k = 1_int32, size(windows, kind=int32)
         joined = joined//trim(windows(k))//new_line('a')
      enddo
   endif
   call figure_check(ap_layout_add(name, joined, present(windows)), stat)
   endsubroutine app_add_layout

   module recursive subroutine app_switch_layout(self, name, stat)
   !< Make the layout `name` current (the View menu does it on a click). The arrangement the user left the current one
   !< in is kept; then, if `name` was arranged by the user earlier in this run (or in the last, by the preferences),
   !< that arrangement comes back before the next frame; otherwise each dock space laid out with `ig_dock_layout_begin`
   !< is laid out again: `ig_dock_layout_begin` returns true on its next call and the program builds `layout()`. A
   !< layout with `windows` shows those and hides the other registered windows. Statuses: `FIG_ERR_ARGUMENT` for a
   !< layout not added, `FIG_ERR_STATE` from a task. Between frames or inside one; the same in every mode.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: name !< Layout name.
   integer(int32),    intent(out), optional :: stat !< Status.

   if (figure_refused('app%switch_layout', stat)) return ! a task does not draw
   call figure_check(ap_layout_switch(name), stat)
   endsubroutine app_switch_layout

   module recursive subroutine app_reset_layout(self, stat)
   !< Lay the current layout out again (the View menu's "Reset layout"): the user's changes to it are forgotten, each
   !< dock space laid out with `ig_dock_layout_begin` is laid out again on the next frame, and a layout with `windows`
   !< shows those again. Without layouts, the dock spaces are laid out again all the same. Status: `FIG_ERR_STATE`
   !< from a task.
   class(app_object), intent(inout)         :: self !< Application.
   integer(int32),    intent(out), optional :: stat !< Status.

   if (figure_refused('app%reset_layout', stat)) return ! a task does not draw
   call figure_check(ap_layout_reset(), stat)
   endsubroutine app_reset_layout

   module recursive function app_layout(self) result(name)
   !< The current layout's name ('' before the first `add_layout`): the one to build when `ig_dock_layout_begin`
   !< returns true. '' from a task.
   class(app_object), intent(in) :: self    !< Application.
   character(len=:), allocatable :: name !< Layout name.

   name = ''
   if (figure_refused('app%layout')) return ! a task does not draw
   name = ap_layout_current()
   endfunction app_layout

   module recursive subroutine app_open_prefs(self, name, file, stat)
   !< Keep the program's preferences in a file from now on, and read those of the last run: the values of `save_pref`,
   !< the registered windows' visibility, the current layout and the arrangement of each layout, the style set by
   !< `set_style` and, in window mode, the window's position, size and maximized state. Read now: the style and the
   !< window's geometry are applied at once, the arrangement before the next frame; so call it after `init*` and after
   !< the program's own defaults (`set_style`), before the first frame. Written when something changed, every 30 s of
   !< frame time and at `destroy`, to `<file>.tmp` first and then renamed over the file: a crash leaves the file of
   !< the last save whole. The file: `file`, or `preferences.ini` in the platform's folder for the program `name`
   !< (SDL's `SDL_GetPrefPath`: `~/.local/share/<name>/` on Linux, `%APPDATA%\<name>\` on Windows,
   !< `~/Library/Application Support/<name>/` on macOS); in headless mode without `file` none (kept in memory: tests
   !< name a file), and during a capture (`FIGURE_CAPTURE`) nothing is read or written. A file that does not exist yet
   !< is not an error. Not kept: a theme file (`load_style`), the style editor's changes, the colours and variables
   !< set by name, the fonts. Statuses: `FIG_ERR_ARGUMENT` for a name that is not a folder's name (letters, digits,
   !< blanks, `.`, `_`, `-`), `FIG_ERR_STATE` before `init*`, a second time, or from a task.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: name !< The program's name: its folder of preferences.
   character(len=*),  intent(in),  optional :: file !< The file instead (relative: to the working directory).
   integer(int32),    intent(out), optional :: stat !< Status.

   if (figure_refused('app%open_prefs', stat)) return ! a task does not draw
   call figure_check(ap_prefs_open(trim(name), trim(opt(file))), stat)
   endsubroutine app_open_prefs

   module recursive function app_prefs_file(self) result(path)
   !< The file `open_prefs` keeps the preferences in ('' before it, in memory only, or from a task).
   class(app_object), intent(in) :: self    !< Application.
   character(len=:), allocatable :: path !< File.

   path = ''
   if (figure_refused('app%prefs_file')) return ! the loop's thread only
   path = ap_prefs_file()
   endfunction app_prefs_file

   module recursive subroutine app_save_pref_text(self, key, value, stat)
   !< Keep the preference `key`: a text (every character kept, trailing blanks too). In memory until the next save
   !< of the file (`open_prefs`); without `open_prefs`, for this run. Statuses: `FIG_ERR_ARGUMENT` for a key that is
   !< empty, has a newline or a blank at an end, or starts with `[`, `#` or `;`; `FIG_ERR_STATE` before `init*` or
   !< from a task.
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   character(len=*),  intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.

   if (figure_refused('app%save_pref', stat)) return ! the loop's thread only
   call figure_check(ap_pref_set(trim(key), value), stat)
   endsubroutine app_save_pref_text

   module recursive subroutine app_save_pref_int32(self, key, value, stat)
   !< Keep the preference `key`: an integer (as save_pref of a text, written in decimal).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   integer(int32),    intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.
   character(len=24)                        :: t     !< Its text.

   write(t, '(I0)') value
   call self%save_pref_text(key, trim(t), stat)
   endsubroutine app_save_pref_int32

   module recursive subroutine app_save_pref_int64(self, key, value, stat)
   !< Keep the preference `key`: a 64-bit integer (as save_pref of a text, written in decimal).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   integer(int64),    intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.
   character(len=24)                        :: t     !< Its text.

   write(t, '(I0)') value
   call self%save_pref_text(key, trim(t), stat)
   endsubroutine app_save_pref_int64

   module recursive subroutine app_save_pref_real32(self, key, value, stat)
   !< Keep the preference `key`: a real (as save_pref of a text, written with 9 significant digits: read back exactly).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   real(real32),      intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.

   call self%save_pref_text(key, real_text(real(value, real64), 8_int32, value_32=value), stat)
   endsubroutine app_save_pref_real32

   module recursive subroutine app_save_pref_real64(self, key, value, stat)
   !< Keep the preference `key`: a real (as save_pref of a text, written with 17 significant digits: read back exactly).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   real(real64),      intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.

   call self%save_pref_text(key, real_text(value, 16_int32), stat)
   endsubroutine app_save_pref_real64

   recursive function real_text(value, digits, value_32) result(text)
   !< The shortest text of `value` that reads back to it: scientific notation with 1 to `digits` + 1 significant
   !< digits, its exponent without padding (`7.0E-1`, `1.0000000000000001E-1`); `Infinity`, `NaN` as written. With
   !< `value_32`, read back as a 32-bit real.
   real(real64),     intent(in)           :: value    !< Value.
   integer(int32),   intent(in)           :: digits   !< Most digits after the point.
   real(real32),     intent(in), optional :: value_32 !< The 32-bit value, when it is one.
   character(len=:), allocatable          :: text     !< Its text.
   character(len=48)                      :: buf      !< A trial.
   character(len=16)                      :: fmt      !< Its format.
   real(real64)                           :: back     !< Read back.
   real(real32)                           :: back_32  !< Read back, 32 bits.
   integer(int32)                         :: d, e, ios, ex !< Digits, the exponent's place, I/O status, exponent.
   logical                                :: flags(size(ieee_all)) !< The floating-point flags on entry.
   integer(int32), parameter :: EXP_32 = int(z'7F800000', int32)          !< A 32-bit real's exponent bits, all set.
   integer(int64), parameter :: EXP_64 = int(z'7FF0000000000000', int64)  !< A 64-bit real's.

   call ieee_get_flag(ieee_all, flags) ! the trials' flags (an underflow, say) do not reach the caller
   d = 1_int32
   if (present(value_32)) then         ! within 10 % of huge() a shorter trial may round past it: all the digits
      ! not finite: the exponent's bits all set (figure_finite.inc's test, written here: not a private procedure of
      ! figure_app, which gfortran 13 to 15.2 do not export to a submodule compiled apart, szaghi/figure#19 G5); apart:
      ! no ordered comparison of a NaN
      if (iand(transfer(value_32, 0_int32), EXP_32) == EXP_32) then
         d = digits
      elseif (.not. (abs(value_32) < 0.9_real32 * huge(value_32))) then
         d = digits
      endif
   elseif (iand(transfer(value, 0_int64), EXP_64) == EXP_64) then
      d = digits
   elseif (.not. (abs(value) < 0.9_real64 * huge(value))) then
      d = digits
   endif
   do d = d, digits
      write(fmt, '(A,I0,A,I0,A)') '(ES', d + 12_int32, '.', d, 'E4)'
      write(buf, fmt) value
      if (present(value_32)) then
         read(buf, '(F48.0)', iostat=ios) back_32
         if (ios == 0 .and. back_32 == value_32) exit
      else
         read(buf, '(F48.0)', iostat=ios) back
         if (ios == 0 .and. back == value) exit
      endif
   enddo
   call ieee_set_flag(ieee_all, flags)
   text = trim(adjustl(buf))
   e = index(text, 'E')
   if (e > 0) then
      read(text(e + 1:), '(I8)', iostat=ios) ex
      if (ios == 0) then
         write(buf, '(I0)') ex
         text = text(1:e)//trim(buf)
      endif
   endif
   endfunction real_text

   module recursive subroutine app_save_pref_logical(self, key, value, stat)
   !< Keep the preference `key`: a logical (as save_pref of a text, written `true` or `false`).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   logical,           intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.

   if (value) then
      call self%save_pref_text(key, 'true', stat)
   else
      call self%save_pref_text(key, 'false', stat)
   endif
   endsubroutine app_save_pref_logical

   recursive function pref_text(key, found, stat) result(text)
   !< The text of the preference `key`, and whether it is kept.
   character(len=*), intent(in)            :: key   !< Key.
   logical,          intent(out)           :: found !< Kept.
   integer(int32),   intent(out), optional :: stat  !< Status.
   character(len=:), allocatable           :: text  !< Its text ('' if not kept).
   integer(c_int)                          :: status !< Native status.

   status = ap_pref_get(trim(key), text, found)
   call figure_check(status, stat)
   endfunction pref_text

   module recursive function app_load_pref_text(self, key, value, default, stat) result(found)
   !< The preference `key` into `value`: true when it is kept (`value` takes it, blank-padded or cut to its length);
   !< false when it is not, and `value` takes `default` if present, else stays as it is. Statuses: as `save_pref`'s.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   character(len=*),  intent(inout)         :: value   !< Value.
   character(len=*),  intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
   character(len=:), allocatable            :: t       !< Its text.

   found = .false.
   if (figure_refused('app%load_pref', stat)) return ! the loop's thread only
   t = pref_text(key, found, stat)
   if (found) then
      value = t
   elseif (present(default)) then
      value = default
   endif
   endfunction app_load_pref_text

   module recursive function app_load_pref_int32(self, key, value, default, stat) result(found)
   !< The preference `key` into `value` as an integer: true when it is kept and is one; otherwise false, and `value`
   !< takes `default` if present, else stays as it is (a text edited into something else counts as not kept).
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   integer(int32),    intent(inout)         :: value   !< Value.
   integer(int32),    intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
   character(len=:), allocatable            :: t       !< Its text.
   integer(int32)                           :: v, ios  !< Value read, I/O status.

   found = .false.
   if (figure_refused('app%load_pref', stat)) return ! the loop's thread only
   t = pref_text(key, found, stat)
   if (found) then
      read(t, '(I40)', iostat=ios) v
      found = ios == 0 .and. len_trim(t) > 0
   endif
   if (found) then
      value = v
   elseif (present(default)) then
      value = default
   endif
   endfunction app_load_pref_int32

   module recursive function app_load_pref_int64(self, key, value, default, stat) result(found)
   !< The preference `key` into `value` as a 64-bit integer: as `load_pref` of an integer.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   integer(int64),    intent(inout)         :: value   !< Value.
   integer(int64),    intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
   character(len=:), allocatable            :: t       !< Its text.
   integer(int64)                           :: v       !< Value read.
   integer(int32)                           :: ios     !< I/O status.

   found = .false.
   if (figure_refused('app%load_pref', stat)) return ! the loop's thread only
   t = pref_text(key, found, stat)
   if (found) then
      read(t, '(I40)', iostat=ios) v
      found = ios == 0 .and. len_trim(t) > 0
   endif
   if (found) then
      value = v
   elseif (present(default)) then
      value = default
   endif
   endfunction app_load_pref_int64

   module recursive function app_load_pref_real32(self, key, value, default, stat) result(found)
   !< The preference `key` into `value` as a real: as `load_pref` of an integer.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   real(real32),      intent(inout)         :: value   !< Value.
   real(real32),      intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
   character(len=:), allocatable            :: t       !< Its text.
   real(real32)                             :: v       !< Value read.
   integer(int32)                           :: ios     !< I/O status.

   found = .false.
   if (figure_refused('app%load_pref', stat)) return ! the loop's thread only
   t = pref_text(key, found, stat)
   if (found) then
      read(t, '(F40.0)', iostat=ios) v
      found = ios == 0 .and. len_trim(t) > 0
   endif
   if (found) then
      value = v
   elseif (present(default)) then
      value = default
   endif
   endfunction app_load_pref_real32

   module recursive function app_load_pref_real64(self, key, value, default, stat) result(found)
   !< The preference `key` into `value` as a real: as `load_pref` of an integer.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   real(real64),      intent(inout)         :: value   !< Value.
   real(real64),      intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
   character(len=:), allocatable            :: t       !< Its text.
   real(real64)                             :: v       !< Value read.
   integer(int32)                           :: ios     !< I/O status.

   found = .false.
   if (figure_refused('app%load_pref', stat)) return ! the loop's thread only
   t = pref_text(key, found, stat)
   if (found) then
      read(t, '(F40.0)', iostat=ios) v
      found = ios == 0 .and. len_trim(t) > 0
   endif
   if (found) then
      value = v
   elseif (present(default)) then
      value = default
   endif
   endfunction app_load_pref_real64

   module recursive function app_load_pref_logical(self, key, value, default, stat) result(found)
   !< The preference `key` into `value` as a logical (`true` or `false`): as `load_pref` of an integer.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   logical,           intent(inout)         :: value   !< Value.
   logical,           intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
   character(len=:), allocatable            :: t       !< Its text.

   found = .false.
   if (figure_refused('app%load_pref', stat)) return ! the loop's thread only
   t = pref_text(key, found, stat)
   if (found) found = trim(adjustl(t)) == 'true' .or. trim(adjustl(t)) == 'false'
   if (found) then
      value = trim(adjustl(t)) == 'true'
   elseif (present(default)) then
      value = default
   endif
   endfunction app_load_pref_logical

   module recursive function app_message_box(self, id, title, text, buttons, stat) result(answer)
   !< Ask the user in a box: a modal drawn by FIGURE after the program's windows, centred, with `title`, `text`
   !< (wrapped) and a row of `buttons` (default `'OK'`). Polled: call it every frame while waiting (a call opens the
   !< box `id` if it is not open; the texts of later calls replace its own): 0 while the box is open, then once the
   !< number of the button chosen (from 1), after which the box is gone and the id free. The box stays open until
   !< answered, called or not. Enter chooses the first button, Escape the last. Several boxes at once: each opened
   !< over the ones before, the newest on top, answered from the top down. A box waits, not drawn, while a popup of the
   !< program's (a menu, a modal, a file browser) is open: Dear ImGui keeps one popup per level. Statuses:
   !< `FIG_ERR_ARGUMENT` for an empty id or every button label empty, `FIG_ERR_STATE` before `init*` or from a task.
   !< The same in every mode.
   class(app_object), intent(inout)         :: self       !< Application.
   character(len=*),  intent(in)            :: id         !< Id (any text: the box's own).
   character(len=*),  intent(in)            :: title      !< Title.
   character(len=*),  intent(in)            :: text       !< Text (UTF-8).
   character(len=*),  intent(in),  optional :: buttons(:) !< Button labels (blank-padded; default `'OK'`).
   integer(int32),    intent(out), optional :: stat       !< Status.
   integer(int32)                           :: answer     !< 0 while open, then the button chosen (from 1).
   character(len=:), allocatable            :: joined     !< Labels, newline-separated.
   integer(int32)                           :: k          !< Counter.
   integer(c_int)                           :: a          !< Answer.

   answer = 0_int32
   if (figure_refused('app%message_box', stat)) return ! a task does not draw
   a = 0_c_int
   if (present(buttons)) then
      joined = ''
      do k = 1_int32, size(buttons, kind=int32)
         joined = joined//trim(buttons(k))//new_line('a')
      enddo
      call figure_check(ap_message_box(id, title, text, joined, .true., a), stat)
   else
      call figure_check(ap_message_box(id, title, text, '', .false., a), stat)
   endif
   answer = int(a, int32)
   endfunction app_message_box

   module recursive subroutine app_set_size_limits(self, min_width, min_height, max_width, max_height, stat)
   !< The least and the greatest size the user can give the window [logical pixels, as `init`'s]; 0, or an absent
   !< maximum: no limit. Window mode; in headless and remote modes it does nothing (the display is the test's or the
   !< browser's). Statuses: `FIG_ERR_ARGUMENT` for a negative size or a maximum below its minimum, `FIG_ERR_FAILED`
   !< if the system refuses, `FIG_ERR_STATE` before `init*` or from a task.
   class(app_object), intent(inout)         :: self       !< Application.
   integer(int32),    intent(in)            :: min_width  !< Least width [logical pixels].
   integer(int32),    intent(in)            :: min_height !< Least height [logical pixels].
   integer(int32),    intent(in),  optional :: max_width  !< Greatest width [logical pixels] (default: none).
   integer(int32),    intent(in),  optional :: max_height !< Greatest height [logical pixels] (default: none).
   integer(int32),    intent(out), optional :: stat       !< Status.
   integer(c_int)                           :: mw, mh     !< Maxima (0: none).

   if (figure_refused('app%set_size_limits', stat)) return ! a task does not draw
   mw = 0_c_int
   if (present(max_width)) mw = int(max_width, c_int)
   mh = 0_c_int
   if (present(max_height)) mh = int(max_height, c_int)
   call figure_check(ap_set_size_limits(min_width, min_height, int(mw, int32), int(mh, int32)), stat)
   endsubroutine app_set_size_limits

   module recursive function app_content_scale(self) result(scale)
   !< Display content scale (1 standard, 2 on most high-DPI displays). Callable from any thread (a task included).
   class(app_object), intent(in) :: self  !< Application.
   real(real64)                  :: scale !< Scale.

   scale = real(loop_content_scale(), real64)
   endfunction app_content_scale

   module recursive subroutine app_destroy(self)
   !< Close the window and destroy the contexts (safe in any state).
   class(app_object), intent(inout) :: self !< Application.

   if (figure_refused('app%destroy')) return ! a task does not draw
   call loop_shutdown()
   self%in_frame = .false.
   endsubroutine app_destroy

   recursive subroutine show_dialog(kind, who, id, filters, default_path, prefer, stat)
   !< The system's dialog of `kind` (0 open, 1 save, 2 folder) or, with `prefer='figure'`, FIGURE's browser of that kind.
   integer(c_int),   intent(in)            :: kind         !< Kind.
   character(len=*), intent(in)            :: who          !< The entry point, for messages.
   character(len=*), intent(in)            :: id           !< Dialog id.
   character(len=*), intent(in), optional  :: filters(:)   !< 'name|pattern' entries.
   character(len=*), intent(in), optional  :: default_path !< Where to start.
   character(len=*), intent(in), optional  :: prefer       !< 'system' or 'figure'.
   integer(int32),   intent(out), optional :: stat         !< Status.
   character(len=:), allocatable           :: which        !< The choice, trimmed.

   which = 'system'
   if (present(prefer)) which = trim(prefer)
   select case (which)
   case ('system')
      call show_file_dialog(kind, id, filters, default_path, stat)
   case ('figure')
   if (figure_refused(who, stat)) return ! a task does not draw
      call show_file_browser(kind, id, filters, default_path, stat)
   case default
      call figure_fail(FIG_ERR_ARGUMENT, who//": prefer is 'system' or 'figure', got '"//which//"'", stat)
   endselect
   endsubroutine show_dialog

   subroutine show_file_dialog(kind, id, filters, default_path, stat)
   !< Open a native file dialog of `kind` (0 open, 1 save, 2 folder).
   integer(c_int),   intent(in)            :: kind         !< Kind.
   character(len=*), intent(in)            :: id           !< Dialog id.
   character(len=*), intent(in), optional  :: filters(:)   !< 'name|pattern' entries.
   character(len=*), intent(in), optional  :: default_path !< Where to start.
   integer(int32),   intent(out), optional :: stat         !< Status.
   character(len=:), allocatable           :: joined       !< Filters joined by newlines.
   integer(int32)                          :: k            !< Counter.

   joined = ''
   if (present(filters)) then
      do k = 1_int32, size(filters, kind=int32)
         joined = joined//trim(filters(k))//new_line('a')
      enddo
   endif
   if (present(default_path)) then
      call figure_check(os_file_dialog(kind, id, len(id, c_int), joined, len(joined, c_int), default_path, &
                                        len_trim(default_path, c_int)), stat)
   else
      call figure_check(os_file_dialog(kind, id, len(id, c_int), joined, len(joined, c_int), '', 0_c_int), stat)
   endif
   endsubroutine show_file_dialog

   subroutine show_file_browser(kind, id, filters, default_path, stat)
   !< Open FIGURE's file browser of `kind` (0 open, 1 save, 2 folder).
   integer(c_int),   intent(in)            :: kind         !< Kind.
   character(len=*), intent(in)            :: id           !< Dialog id.
   character(len=*), intent(in), optional  :: filters(:)   !< 'name|pattern' entries.
   character(len=*), intent(in), optional  :: default_path !< Where to start.
   integer(int32),   intent(out), optional :: stat         !< Status.
   character(len=:), allocatable           :: joined       !< Filters joined by newlines.
   integer(int32)                          :: k            !< Counter.

   joined = ''
   if (present(filters)) then
      do k = 1_int32, size(filters, kind=int32)
         joined = joined//trim(filters(k))//new_line('a')
      enddo
   endif
   if (present(default_path)) then
      call figure_check(os_file_browser(kind, id, len(id, c_int), joined, len(joined, c_int), default_path, &
                                         len_trim(default_path, c_int)), stat)
   else
      call figure_check(os_file_browser(kind, id, len(id, c_int), joined, len(joined, c_int), '', 0_c_int), stat)
   endif
   endsubroutine show_file_browser

   pure function opt(s) result(v)
   !< An optional string, or '' when absent (the native layer takes a length of 0 as not given).
   character(len=*), intent(in), optional :: s !< String.
   character(len=:), allocatable          :: v !< Value.

   v = ''
   if (present(s)) v = s
   endfunction opt

   pure function flag(value, default) result(f)
   !< An optional logical as 0 or 1, `default` when absent.
   logical, intent(in), optional :: value   !< Value.
   logical, intent(in)           :: default !< Value when absent.
   integer(c_int)                :: f       !< 0 or 1.

   f = merge(1_c_int, 0_c_int, default)
   if (present(value)) f = merge(1_c_int, 0_c_int, value)
   endfunction flag

   pure function opt_trim(s) result(v)
   !< An optional name without its trailing blanks, or '' when absent (not given).
   character(len=*), intent(in), optional :: s !< String.
   character(len=:), allocatable          :: v !< Value.

   v = ''
   if (present(s)) v = trim(s)
   endfunction opt_trim

   ! private: the plots' saves (szaghi/figure#17 3.3)

   subroutine plot_save_install()
   !< The plots' saves installed: figure_foresight_export's writer, the menu's notifications; no request left from an
   !< app before. (Every program links foresight for it: BARUCH's istr reachable by gfortran 13 since BARUCH#14 B1.)

   call cap_cancel()
   call cap_set_writer(foresight_capture_save)
   call cap_set_notifier(plot_save_notify)
   endsubroutine plot_save_install

   subroutine plot_save_notify(text, kind)
   !< The outcome of a save asked from a plot's menu, as a notification.
   character(len=*), intent(in) :: text !< Text.
   integer(int32),   intent(in) :: kind !< 0 info, 1 success, 2 warning, 3 error.
   integer(c_int)               :: st   !< Status.

   select case (kind)
   case (1_int32)
      st = hub_notify(text, 1_c_int, ICON_CIRCLE_CHECK, 5.0_c_double)
   case (2_int32)
      st = hub_notify(text, 2_c_int, ICON_TRIANGLE_ALERT, 8.0_c_double)
   case (3_int32)
      st = hub_notify(text, 3_c_int, ICON_CIRCLE_X, 8.0_c_double)
   case default
      st = hub_notify(text, 0_c_int, ICON_INFO, 5.0_c_double)
   endselect
   endsubroutine plot_save_notify

   ! private

   pure function lower(s) result(l)
   !< ASCII letters in lower case.
   character(len=*), intent(in) :: s !< Text.
   character(len=len(s))        :: l !< Lower case.
   integer                      :: k !< Character.

   l = s
   do k = 1, len(s)
      if (l(k:k) >= 'A' .and. l(k:k) <= 'Z') l(k:k) = achar(iachar(l(k:k)) + 32)
   enddo
   endfunction lower

endsubmodule figure_app_impl
