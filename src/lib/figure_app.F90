!< figure_app, the application: window, frame loop and lazy redraw.
module figure_app
!< figure_app, the application: window, frame loop and lazy redraw.
!<
!< The whole life of a FIGURE program is one loop:
!<
!<```fortran
!< call app%init('My tool', 1280, 720)
!< do while (app%next_frame())
!<    ! declare the UI: widgets return what happened this frame
!< enddo
!< call app%destroy()
!<```
!<
!< `next_frame` renders the previous frame, then waits for input and opens the next one (lazy redraw: once the UI
!< settles it sleeps until input or `max_wait`, so an idle window costs a fraction of a percent of one core); it
!< returns `.false.` when the user closes the window. There are no widget objects, handles or callbacks: the state is
!< the application's own variables.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_loc
use, intrinsic :: ieee_exceptions, only : ieee_all, ieee_get_flag, ieee_set_flag
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit, real32, real64

implicit none
private
public :: app_object

type :: app_object
   !< A FIGURE application (one per program).
   !<
   !< The native layer owns the lifecycle state (initialized, frame open) and rejects out-of-order calls with
   !< `FIG_ERR_STATE`; only `in_frame` is mirrored here, because `next_frame` must know whether to close a frame.
   logical, private :: in_frame = .false. !< A frame is open.
   contains
      procedure, pass(self) :: init => app_init !< Open the window.
      procedure, pass(self) :: init_headless => app_init_headless !< Contexts only, no window (tests).
      procedure, pass(self) :: init_remote => app_init_remote !< The UI in a web browser (no window, display or GPU).
      procedure, pass(self) :: next_frame => app_next_frame !< Close the current frame, open the next; false on quit.
      procedure, pass(self) :: set_checks => app_set_checks !< What a usage error does: 'abort', 'report' (default), 'recover'.
      procedure, pass(self) :: set_lazy => app_set_lazy !< Lazy redraw on/off, longest sleep.
      procedure, pass(self) :: set_style => app_set_style !< The style: a name, or a look and a palette.
      procedure, pass(self) :: palette_color => app_palette_color !< The colour of a palette role in effect.
      procedure, pass(self) :: set_docking => app_set_docking !< Docking on (the default) or off.
      procedure, pass(self) :: set_font => app_set_font !< The default font and its size.
      procedure, pass(self) :: add_fallback_font => app_add_fallback_font !< A font for the glyphs the text fonts lack.
      procedure, pass(self) :: load_style => app_load_style !< A theme file.
      procedure, pass(self) :: save_style => app_save_style !< The style in effect, as a theme file.
      procedure, pass(self) :: request_frames => app_request_frames !< Redraw without waiting for input.
      procedure, pass(self) :: wake => app_wake !< Start the next frame at once (from any thread).
      procedure, pass(self) :: set_confirm_quit => app_set_confirm_quit !< Report a quit request instead of quitting.
      procedure, pass(self) :: quit_requested => app_quit_requested !< The user asked to quit (once per request).
      procedure, pass(self) :: dropped => app_dropped !< The files and folders dropped on the window this frame.
      procedure, pass(self) :: quit => app_quit !< End the loop at the next frame.
      procedure, pass(self) :: set_title => app_set_title !< The window's title, after init.
      procedure, pass(self) :: title => app_title !< The window's title.
      procedure, pass(self) :: open_file_dialog => app_open_file_dialog !< The system's dialog to choose a file to open.
      procedure, pass(self) :: save_file_dialog => app_save_file_dialog !< The system's dialog to choose where to save.
      procedure, pass(self) :: open_folder_dialog => app_open_folder_dialog !< The system's dialog to choose a folder.
      procedure, pass(self) :: open_file_browser => app_open_file_browser
         !< FIGURE's browser to choose a file (or a folder) to open.
      procedure, pass(self) :: save_file_browser => app_save_file_browser !< FIGURE's browser to choose where to save.
      procedure, pass(self) :: file_dialog_result => app_file_dialog_result !< The answer to a dialog or a browser, once given.
      procedure, pass(self) :: save_image => app_save_image !< A rectangle of the window as a PNG file, after this frame.
      procedure, pass(self) :: image_result => app_image_result !< The outcome of save_image, once.
      procedure, pass(self) :: save_plot => app_save_plot !< A plot as SVG, PDF or LaTeX, from the frame that draws it next.
      procedure, pass(self) :: plot_result => app_plot_result !< The outcome of save_plot, once.
      procedure, pass(self) :: save_layout => app_save_layout !< The arrangement of the windows (docking included) to a file.
      procedure, pass(self) :: load_layout => app_load_layout !< An arrangement from a file, applied before the next frame.
      procedure, pass(self) :: notify => app_notify !< Tell the user something, in a notification.
      procedure, pass(self) :: notifications => app_notifications !< The notifications kept (the last 100).
      procedure, pass(self) :: add_window => app_add_window !< Register a window: the View menu, its close button, kept hidden.
      procedure, pass(self) :: window_visible => app_window_visible !< A registered window is shown.
      procedure, pass(self) :: set_window_visible => app_set_window_visible !< Show or hide a registered window.
      procedure, pass(self) :: view_menu => app_view_menu !< The View menu: the windows, the layouts, Reset layout.
      procedure, pass(self) :: add_layout => app_add_layout !< Declare a named layout.
      procedure, pass(self) :: switch_layout => app_switch_layout !< Make a layout current: laid out again, or as the user left it.
      procedure, pass(self) :: reset_layout => app_reset_layout !< Lay the current layout out again.
      procedure, pass(self) :: layout => app_layout !< The current layout's name: the one to build.
      procedure, pass(self) :: open_prefs => app_open_prefs !< Read the preferences from the program's file, kept there from now on.
      procedure, pass(self) :: prefs_file => app_prefs_file !< The preferences' file.
      procedure, pass(self), private :: save_pref_text => app_save_pref_text
      procedure, pass(self), private :: save_pref_int32 => app_save_pref_int32
      procedure, pass(self), private :: save_pref_int64 => app_save_pref_int64
      procedure, pass(self), private :: save_pref_real32 => app_save_pref_real32
      procedure, pass(self), private :: save_pref_real64 => app_save_pref_real64
      procedure, pass(self), private :: save_pref_logical => app_save_pref_logical
      generic :: save_pref => save_pref_text, save_pref_int32, save_pref_int64 !< Keep a preference.
      generic :: save_pref => save_pref_real32, save_pref_real64, save_pref_logical !< Keep a preference.
      procedure, pass(self), private :: load_pref_text => app_load_pref_text
      procedure, pass(self), private :: load_pref_int32 => app_load_pref_int32
      procedure, pass(self), private :: load_pref_int64 => app_load_pref_int64
      procedure, pass(self), private :: load_pref_real32 => app_load_pref_real32
      procedure, pass(self), private :: load_pref_real64 => app_load_pref_real64
      procedure, pass(self), private :: load_pref_logical => app_load_pref_logical
      generic :: load_pref => load_pref_text, load_pref_int32, load_pref_int64 !< A preference kept, or a default.
      generic :: load_pref => load_pref_real32, load_pref_real64, load_pref_logical !< A preference kept, or a default.
      procedure, pass(self) :: message_box => app_message_box !< A question in a box: 0 while open, then the button chosen.
      procedure, pass(self) :: set_size_limits => app_set_size_limits !< The window's least and greatest size.
      procedure, pass(self) :: content_scale => app_content_scale !< Display content scale.
      procedure, pass(self) :: destroy => app_destroy !< Close everything.
      procedure, pass(self), private :: set_icon_image => app_set_icon_image !< The window's icon from an image.
      procedure, pass(self), private :: set_icon_glyph => app_set_icon_glyph !< The window's icon from an ICON_*.
      generic :: set_icon => set_icon_image, set_icon_glyph !< The window's icon: an image or an ICON_*.
endtype app_object

interface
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
   endsubroutine app_init_headless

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
   endsubroutine app_set_checks

   module recursive subroutine app_set_lazy(self, enabled, max_wait)
   !< Lazy redraw (default on): once the UI settles, sleep until input or `max_wait` seconds (default 0.5). Callable
   !< from any thread (a task included).
   class(app_object), intent(inout)      :: self     !< Application.
   logical,           intent(in)         :: enabled  !< Lazy redraw on.
   real(real64),      intent(in), optional :: max_wait !< Longest sleep [s]: the refresh period of live data.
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
   endsubroutine app_notify

   module recursive subroutine app_notifications(self, list, kinds, shown)
   !< The notifications kept, the last 100, oldest first: their texts (`list`, padded with blanks to the longest),
   !< their kinds (`'info'`, ...) and whether each is still shown (not yet timed out or dismissed). None before
   !< `init*`.
   class(app_object),             intent(in)            :: self     !< Application.
   character(len=:), allocatable, intent(out)           :: list(:)  !< Texts.
   character(len=7), allocatable, intent(out), optional :: kinds(:) !< Kinds.
   logical,          allocatable, intent(out), optional :: shown(:) !< Still shown.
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
   endsubroutine app_add_fallback_font

   module recursive subroutine app_load_style(self, file, stat)
   !< Apply a theme file (the format of the files in `themes/`: docs, Styles, Theme files), after `init*`. Sizes in the
   !< file are logical pixels; what the file does not set comes from its `base`.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: file !< Theme file.
   integer(int32),    intent(out), optional :: stat !< Status: `FIG_ERR_FAILED` if unreadable, `FIG_ERR_ARGUMENT` if
                                                    !< malformed (the message gives the line).
   endsubroutine app_load_style

   module recursive subroutine app_save_style(self, file, stat)
   !< Write the style in effect as a theme file: its base, background, line colours, and every colour and variable
   !< that differs from the base (sizes in logical pixels; colours as 8-bit hex, alphas exact). Changes made by name
   !< or in the style editor (`ig_show_style_editor`) are kept; `load_style` reads the file back.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: file !< Theme file to write.
   integer(int32),    intent(out), optional :: stat !< Status: `FIG_ERR_FAILED` if it cannot be written.
   endsubroutine app_save_style

   module recursive subroutine app_set_docking(self, enabled, stat)
   !< Docking on (the default since `init*`) or off: with docking on, a window dragged by its title bar docks into
   !< another window or into a dock space (`ig_dock_space`). After `init*`.
   class(app_object), intent(inout)         :: self    !< Application.
   logical,           intent(in)            :: enabled !< Docking on.
   integer(int32),    intent(out), optional :: stat    !< Status: `FIG_ERR_STATE` before `init*`.
   endsubroutine app_set_docking

   module recursive subroutine app_request_frames(self, n)
   !< Draw at least `n` more frames without waiting for input (e.g. after new data arrived). It raises the count of
   !< frames still to draw, never lowers it: concurrent requests keep the largest. Callable from any thread (a task, an
   !< OpenMP thread): from another thread than the loop's it also wakes a lazy loop that is waiting, so the first of
   !< the frames starts at once.
   class(app_object), intent(inout) :: self !< Application.
   integer(int32),    intent(in)    :: n    !< Frames.
   endsubroutine app_request_frames

   module recursive subroutine app_wake(self)
   !< The next frame starts without waiting for input or `max_wait`, from any thread (a FIGURE task, an OpenMP thread,
   !< an MPI progress thread): a lazy loop that is waiting stops waiting, in every mode (window: an event; remote: the
   !< wait on the network ends; headless: the loop never waits). From the loop's own thread, the next `next_frame` does
   !< not wait. Never refused: a task may call it. Before `init*` it does nothing.
   class(app_object), intent(in) :: self !< Application.
   endsubroutine app_wake

   module recursive subroutine app_set_confirm_quit(self, enabled)
   !< With `enabled`, the window's close button (and the system's quit) no longer ends `next_frame`: the request is
   !< reported by `quit_requested`, and the program quits with `quit` (after asking to save, for example). Callable
   !< from any thread (a task included).
   class(app_object), intent(inout) :: self    !< Application.
   logical,           intent(in)    :: enabled !< Ask first.
   endsubroutine app_set_confirm_quit

   module recursive function app_quit_requested(self) result(requested)
   !< The user asked to quit (the window's close button) since the last call: true once per request. Only with
   !< `set_confirm_quit(.true.)`; otherwise the request ends `next_frame` at once. Callable from any thread (a task
   !< included): one caller gets each request.
   class(app_object), intent(inout) :: self      !< Application.
   logical                          :: requested !< Requested.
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
   endfunction app_dropped

   module recursive subroutine app_quit(self)
   !< End the loop: the next `next_frame` returns `.false.` (in every mode). Callable from any thread (a task
   !< included): from another thread than the loop's it also wakes a lazy loop that is waiting, so the loop ends at
   !< once.
   class(app_object), intent(inout) :: self !< Application.
   endsubroutine app_quit

   module recursive subroutine app_set_title(self, text, stat)
   !< The window's title, after `init`: the document being edited and a mark when it has changes, for example. Shown in
   !< window mode; in remote and headless modes it is kept (read back by `title`) and nothing shows it.
   class(app_object), intent(inout)         :: self !< Application.
   character(len=*),  intent(in)            :: text !< Title.
   integer(int32),    intent(out), optional :: stat !< Status.
   endsubroutine app_set_title

   module recursive function app_title(self) result(text)
   !< The window's title: the one given to `init` or the last `set_title` ('' before `init`, and in headless and remote
   !< modes until `set_title`).
   class(app_object), intent(in) :: self !< Application.
   character(len=:), allocatable :: text !< Title.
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
   endsubroutine app_save_image

   module recursive subroutine app_save_plot(self, title, file, width, height, theme, stat)
   !< Save the plot titled `title` (as given to `ip_begin_plot`, a `##` part included) as a foresight figure for a
   !< paper: `file`'s extension picks the format, `.svg`, `.pdf`, `.tex` (LaTeX: cairolatex, the texts set by LaTeX,
   !< the graphics in a `.pdf` of the same name) or `.html`. The plot is copied the next time it is drawn (within two
   !< frames): its items as drawn, every point of their series (not decimated), their colours and markers, the axes'
   !< ranges as shown (a zoom included), scales and labels; hidden items left out (foresight.md lists how each item
   !< maps to gnuplot's terms, and what does not). `width` x `height` [pixels] sets the page (default the plot's own
   !< size), `theme` foresight's theme (`'classic'`, the default, `'vfd'`, `'lcd'`). The outcome comes once, from
   !< `plot_result`. Saving needs `enable_plot_saves()` (module `figure_foresight`) called once: it links foresight
   !< into the program. Statuses: `FIG_ERR_ARGUMENT` for an empty title, an unknown extension; `FIG_ERR_STATE` when
   !< saves are not enabled, while a save is waiting, or from a task.
   class(app_object), intent(inout)         :: self   !< Application.
   character(len=*),  intent(in)            :: title  !< The plot's title.
   character(len=*),  intent(in)            :: file   !< File (`.svg`, `.pdf`, `.tex`, `.html`).
   real(real64),      intent(in),  optional :: width  !< Page width [pixels].
   real(real64),      intent(in),  optional :: height !< Page height [pixels].
   character(len=*),  intent(in),  optional :: theme  !< foresight's theme.
   integer(int32),    intent(out), optional :: stat   !< Status.
   endsubroutine app_save_plot

   module recursive subroutine app_plot_result(self, path, done, message, stat)
   !< The outcome of `save_plot`, once, after the frame that drew the plot: `done` true and the file `path`, with
   !< `message` listing what was not saved and why ('' when everything was: a digital signal, an image, ...); or
   !< `FIG_ERR_FAILED` with the reason in `message` (the file cannot be written; no plot of that title drawn within two
   !< frames). `done` false before and after: poll it every frame.
   class(app_object),             intent(inout)         :: self    !< Application.
   character(len=:), allocatable, intent(out)           :: path    !< The file ('' until done).
   logical,                       intent(out)           :: done    !< Written, or failed.
   character(len=:), allocatable, intent(out), optional :: message !< What was not saved, or the failure's reason.
   integer(int32),                intent(out), optional :: stat    !< Status.
   endsubroutine app_plot_result

   module recursive subroutine app_image_result(self, path, done, stat)
   !< The outcome of `save_image`, once, after the frame that wrote it: `done` true and the file `path`, or
   !< `FIG_ERR_FAILED` with the reason (the file cannot be written). `done` false before and after: poll it every frame.
   class(app_object),             intent(inout)         :: self !< Application.
   character(len=:), allocatable, intent(out)           :: path !< The file ('' until done).
   logical,                       intent(out)           :: done !< Written, or failed.
   integer(int32),                intent(out), optional :: stat !< Status.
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
   endsubroutine app_add_window

   module recursive function app_window_visible(self, name, stat) result(visible)
   !< True while the registered window `name` is shown: draw it (`ig_begin`/`ig_end`) only then. Hidden by its close
   !< button, by the View menu, by a layout that does not show it, or by `set_window_visible`. Statuses:
   !< `FIG_ERR_ARGUMENT` for a name not added (`.false.`), `FIG_ERR_STATE` from a task.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: name    !< Window name.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: visible !< Shown.
   endfunction app_window_visible

   module recursive subroutine app_set_window_visible(self, name, visible, stat)
   !< Show or hide the registered window `name` from the program (a Log window shown when an error arrives). Statuses:
   !< `FIG_ERR_ARGUMENT` for a name not added, `FIG_ERR_STATE` from a task.
   class(app_object), intent(inout)         :: self    !< Application.
   character(len=*),  intent(in)            :: name    !< Window name.
   logical,           intent(in)            :: visible !< Shown.
   integer(int32),    intent(out), optional :: stat    !< Status.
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
   endsubroutine app_switch_layout

   module recursive subroutine app_reset_layout(self, stat)
   !< Lay the current layout out again (the View menu's "Reset layout"): the user's changes to it are forgotten, each
   !< dock space laid out with `ig_dock_layout_begin` is laid out again on the next frame, and a layout with `windows`
   !< shows those again. Without layouts, the dock spaces are laid out again all the same. Status: `FIG_ERR_STATE`
   !< from a task.
   class(app_object), intent(inout)         :: self !< Application.
   integer(int32),    intent(out), optional :: stat !< Status.
   endsubroutine app_reset_layout

   module recursive function app_layout(self) result(name)
   !< The current layout's name ('' before the first `add_layout`): the one to build when `ig_dock_layout_begin`
   !< returns true. '' from a task.
   class(app_object), intent(in) :: self    !< Application.
   character(len=:), allocatable :: name !< Layout name.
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
   endsubroutine app_open_prefs

   module recursive function app_prefs_file(self) result(path)
   !< The file `open_prefs` keeps the preferences in ('' before it, in memory only, or from a task).
   class(app_object), intent(in) :: self    !< Application.
   character(len=:), allocatable :: path !< File.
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
   endsubroutine app_save_pref_text

   module recursive subroutine app_save_pref_int32(self, key, value, stat)
   !< Keep the preference `key`: an integer (as save_pref of a text, written in decimal).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   integer(int32),    intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.
   endsubroutine app_save_pref_int32

   module recursive subroutine app_save_pref_int64(self, key, value, stat)
   !< Keep the preference `key`: a 64-bit integer (as save_pref of a text, written in decimal).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   integer(int64),    intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.
   endsubroutine app_save_pref_int64

   module recursive subroutine app_save_pref_real32(self, key, value, stat)
   !< Keep the preference `key`: a real (as save_pref of a text, written with 9 significant digits: read back exactly).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   real(real32),      intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.
   endsubroutine app_save_pref_real32

   module recursive subroutine app_save_pref_real64(self, key, value, stat)
   !< Keep the preference `key`: a real (as save_pref of a text, written with 17 significant digits: read back exactly).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   real(real64),      intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.
   endsubroutine app_save_pref_real64

   module recursive subroutine app_save_pref_logical(self, key, value, stat)
   !< Keep the preference `key`: a logical (as save_pref of a text, written `true` or `false`).
   class(app_object), intent(inout)         :: self  !< Application.
   character(len=*),  intent(in)            :: key   !< Key.
   logical,           intent(in)            :: value !< Value.
   integer(int32),    intent(out), optional :: stat  !< Status.
   endsubroutine app_save_pref_logical

   module recursive function app_load_pref_text(self, key, value, default, stat) result(found)
   !< The preference `key` into `value`: true when it is kept (`value` takes it, blank-padded or cut to its length);
   !< false when it is not, and `value` takes `default` if present, else stays as it is. Statuses: as `save_pref`'s.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   character(len=*),  intent(inout)         :: value   !< Value.
   character(len=*),  intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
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
   endfunction app_load_pref_int32

   module recursive function app_load_pref_int64(self, key, value, default, stat) result(found)
   !< The preference `key` into `value` as a 64-bit integer: as `load_pref` of an integer.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   integer(int64),    intent(inout)         :: value   !< Value.
   integer(int64),    intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
   endfunction app_load_pref_int64

   module recursive function app_load_pref_real32(self, key, value, default, stat) result(found)
   !< The preference `key` into `value` as a real: as `load_pref` of an integer.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   real(real32),      intent(inout)         :: value   !< Value.
   real(real32),      intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
   endfunction app_load_pref_real32

   module recursive function app_load_pref_real64(self, key, value, default, stat) result(found)
   !< The preference `key` into `value` as a real: as `load_pref` of an integer.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   real(real64),      intent(inout)         :: value   !< Value.
   real(real64),      intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
   endfunction app_load_pref_real64

   module recursive function app_load_pref_logical(self, key, value, default, stat) result(found)
   !< The preference `key` into `value` as a logical (`true` or `false`): as `load_pref` of an integer.
   class(app_object), intent(in)            :: self    !< Application.
   character(len=*),  intent(in)            :: key     !< Key.
   logical,           intent(inout)         :: value   !< Value.
   logical,           intent(in),  optional :: default !< Value when not kept.
   integer(int32),    intent(out), optional :: stat    !< Status.
   logical                                  :: found   !< Kept.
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
   endsubroutine app_set_size_limits

   module recursive function app_content_scale(self) result(scale)
   !< Display content scale (1 standard, 2 on most high-DPI displays). Callable from any thread (a task included).
   class(app_object), intent(in) :: self  !< Application.
   real(real64)                  :: scale !< Scale.
   endfunction app_content_scale

   module recursive subroutine app_destroy(self)
   !< Close the window and destroy the contexts (safe in any state).
   class(app_object), intent(inout) :: self !< Application.
   endsubroutine app_destroy
endinterface

! a contains part, empty: without one nvfortran 26.9 stops on figure_app_impl with an internal compiler error at the
! end of its first procedure (gen_funcret, flowgraph; not reduced to a small program)
contains
endmodule figure_app
