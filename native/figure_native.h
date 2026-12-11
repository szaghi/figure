/* FIGURE native glue: the C ABI the Fortran side calls besides the cimgui/cimplot functions it binds directly.
 *
 * Conventions:
 *  - every function is plain C (extern "C"), returns an int status (FIG_OK on success) unless documented otherwise, and
 *    never lets a C++ exception escape;
 *  - strings from Fortran arrive as (pointer, byte length) UTF-8, no NUL terminator;
 *  - the glue owns the platform (SDL3 window, OpenGL context) and the ImGui/ImPlot contexts: Fortran never sees them.
 */
#ifndef FIGURE_NATIVE_H
#define FIGURE_NATIVE_H

#ifndef __cplusplus
#include <stdbool.h> /* bool: the flags of a multi-selection (Fortran's logical(c_bool)) */
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* Status codes: must match the FIG_* parameters of src/lib/figure_c_native.F90. */
enum { FIG_OK = 0, FIG_ERR_STATE = 1, FIG_ERR_ARGUMENT = 2, FIG_ERR_FAILED = 3, FIG_ERR_EXCEPTION = 4 };

/* Platform and frame loop. */
int    fig_init(const char *title, int title_len, int width, int height, int vsync);
int    fig_init_headless(int width, int height);
/* The UI in a web browser: serve it on http://host:port/ (host empty: 127.0.0.1; port 0: any free port, returned in
 * bound_port). No window, display or GPU needed. One browser at a time; no authentication: keep the default host and
 * reach a remote machine through an SSH tunnel. */
int    fig_init_remote(int width, int height, const char *host, int host_len, int port, int *bound_port);
int    fig_begin_frame(int *running);
int    fig_end_frame(void);
void   fig_shutdown(void);
void   fig_set_lazy(int enabled, double max_wait_s);
// Remote mode: at most `max_fps` frames per second (default 60; 0 or less: no cap).
void   fig_set_remote_fps(double max_fps);
// Remote mode: deflate frames and textures, 0 auto (while the client is the bottleneck), 1 always, 2 never.
void   fig_set_remote_compress(int mode);
// Remote mode: a user texture updated in consecutive frames goes as JPEG, then exact when it stops (1, default); 0:
// always exact. Defined in figure_remote.cpp.
void   fig_set_remote_lossy(int on);
// Remote mode: the access token (empty: none, anyone reaching the port is let in). Set after fig_init_remote, which
// makes a random one; fig_remote_token copies it into buf (up to buf_len bytes) and returns its length.
void   fig_set_remote_token(const char *token, int token_len);
int    fig_remote_token(char *buf, int buf_len);
/* Remote mode's server on the Fortran path (szaghi/figure#15 P25): when set, every figure_remote function (figure_remote.h)
 * forwards to these procedures in place of figure_remote.cpp's server, so the native loop serves the browser with the
 * Fortran server; NULL: figure_remote.cpp's (the default, the current path). Set before fig_init_remote. Strings in:
 * (pointer, length), or NUL-terminated where noted; strings out: pointers the Fortran side keeps valid until its next
 * call of the same hook. Results 1/0 for true/false. Defined in figure_remote.cpp. */
typedef struct fig_remote_hooks_t {
   int  (*start)(const char *host, int host_len, int port, int *bound_port, const char **err, int *err_len);
   void (*stop)(void);
   int  (*serve)(int timeout_ms);
   void (*wake)(void); /* from any thread */
   const char *(*take_wake_reasons)(int *len);
   int  (*frame_pending)(void);
   int  (*queue_busy)(void);
   void (*send_frame)(void *draw_data);
   void (*texture_update)(unsigned long long id, int width, int height, const unsigned char *rgba, int linear);
   void (*texture_destroy)(unsigned long long id);
   int  (*texture_pixels)(unsigned long long id, int *width, int *height, const unsigned char **rgba, int *linear);
   void (*set_background)(float r, float g, float b);
   void (*set_compression)(int mode);
   void (*set_lossy)(int on);
   void (*set_token)(const char *token, int token_len);
   const char *(*token)(int *len);
   void (*set_clipboard)(const char *text); /* NUL-terminated, or NULL */
   const char *(*clipboard)(void);          /* NUL-terminated */
   void (*open_url)(const char *url);       /* NUL-terminated, or NULL */
   unsigned long long (*new_texture_id)(void);
} fig_remote_hooks_t;
int    fig_set_remote_hooks(const fig_remote_hooks_t *hooks);
/* Keep window positions and sizes in this file (Dear ImGui's imgui.ini); off by default. Before the first frame. */
int    fig_set_ini_file(const char *path, int path_len);
/* A built-in style (themes/<name>.toml); lines: a named line palette (okabe-ito), empty for the theme's own. */
int    fig_set_style(const char *name, int name_len, const char *lines, int lines_len);
/* Style by name, lib 0 Dear ImGui, 1 ImPlot; set 1 writes, 0 reads. Colours: the libraries' colour names (Text,
 * Button, PlotBg, ...), rgba in [0, 1]. Variables: every plain field of ImGuiStyle/ImPlotStyle (WindowRounding,
 * FramePadding, PlotPadding, ...): count values (1, or 2 for an ImVec2; bools as 0/1, enumerations as integers),
 * returned in count when reading. */
/* The window's frame (decorations), given before fig_init or fig_init_headless: decorations 0 native, 1 figure
 * (borderless, the title bar drawn by FIGURE with the main menu bar in it); buttons 0 the platform's side (left on
 * macOS), 1 right, 2 left. Headless: the bar is drawn and its buttons' actions are recorded as state; remote: none. */
int    fig_frame_options(int decorations, int buttons);
/* The window's icon (window mode): RGBA pixels, rows from the top; or one ICON_* glyph rendered with the icon font. */
int    fig_set_icon_rgba(const unsigned char *rgba, int width, int height);
int    fig_set_icon_glyph(const char *icon, int icon_len);
/* The frame's hit test at (x, y), from the last frame (0 client, 1 drag, 2..9 resize: top-left, top, top-right,
 * right, bottom-right, bottom, bottom-left, left: SDL_HitTestResult); a part's rectangle (0 bar, 1 icon, 2 menus,
 * 3 title, 4 minimize, 5 maximize, 6 close) and whether it was drawn; minimized and maximized (headless: as recorded). */
int    fig_frame_hit(float x, float y, int *hit);
int    fig_frame_rect(int part, float *rect, int *found);
int    fig_frame_state(int *minimized, int *maximized);
/* The style by parts, at once (nothing changes on an error): a built-in style by name, then a look, then a palette (a
 * bundled name or "auto", choosing between auto_dark and auto_light), then a line palette; an empty part is kept. */
int    fig_set_style_parts(const char *name, int name_len, const char *look, int look_len, const char *palette,
                           int palette_len, const char *auto_dark, int auto_dark_len, const char *auto_light,
                           int auto_light_len, const char *lines, int lines_len);
/* The colour of a palette role in effect (rgba[4] in [0, 1]); without a palette, read from Dear ImGui's colours. */
int    fig_palette_color(const char *role, int role_len, float *rgba);
/* The line colours of the style in effect (the automatic colours of plot items), from FIGURE's own style state:
 * packed as ImPlot's colormap keys (red in the low byte), the first cap of them into colors, *n their number (0: the
 * style has none, ImPlot's Deep); *generation changes whenever they do. */
int    fig_style_lines(unsigned int *colors, int cap, int *n, unsigned int *generation);
/* Change counters: the contexts created so far (a new init), and the plots' style changes (a theme, a set, a push or a
 * pop of an ImPlot or ImPlot3D colour or variable, the style editor shown): the Fortran plot frames read FIGURE's
 * styles again when the second changes (szaghi/figure#15, the seam's switch). */
void   fig_generations(unsigned int *contexts, unsigned int *implot_style);
/* FIGURE's plot styles in Fortran (szaghi/figure#15 G2, option A; none registered on the current path): the Fortran
 * path's store of the ImPlot (lib 1) and ImPlot3D (lib 2) styles, the one its plot frames draw with. Registered, it is
 * the store the style functions read (fig_style_color, fig_style_var; the names they know) and every change reaches it
 * (ImPlot's own style too, where ImPlot is linked): a set, a push (fig_push_style_color, fig_push_style_var) and its
 * pop (fig_pop_style, the scope record's), a theme's plot part at its commit. color: mode 0 the colour resolved (an
 * automatic one from Dear ImGui's colours), 1 set, 2 as stored (alpha -1: automatic); var: set 0 the values (*count
 * of them), 1 set *count values; push: a variable's values[count] (vars 1) or a colour's rgba (vars 0, count 4), the
 * old value kept; pop: the newest push of lib's colours (vars 0) or variables (vars 1) undone. theme: the plot part of
 * a style, in order, op 1 ImPlot's defaults (ImPlotStyle()), 2 the style in effect, 3 every colour automatic, 4 the
 * variables to ImPlot's defaults (a look; the colours kept), 5 the variable `name` set (values[count]), 6 the colour
 * `name` set (values[4]), 7 the style made the one in effect; ops 11 to 16 as 1 to 6 on a scratch style (save_style's
 * reference). field: the index-th variable (colour 0, from 0) or colour (colour 1) of the style in effect (which 0)
 * or of the scratch one (which 1): its name (at most cap bytes, NUL-terminated), values (4 for a colour) and *type
 * (0 a number, 1 a pair, 2 a logical); 0 past the last. editor: the style editor's ImPlot section, drawn. Statuses: 0,
 * 1 an unknown name, 2 a wrong number of values (*count, for var, the right one). */
typedef int  (*fig_pstyle_color_fn)(int lib, const char *name, int name_len, int mode, float *rgba);
typedef int  (*fig_pstyle_var_fn)(int lib, const char *name, int name_len, int set, double *values, int *count);
typedef int  (*fig_pstyle_push_fn)(int lib, int vars, const char *name, int name_len, const double *values, int count);
typedef void (*fig_pstyle_pop_fn)(int lib, int vars);
typedef int  (*fig_pstyle_theme_fn)(int op, const char *name, int name_len, const double *values, int count);
typedef int  (*fig_pstyle_field_fn)(int which, int colour, int index, char *name, int cap, double *values, int *type);
typedef void (*fig_pstyle_editor_fn)(void);
void   fig_plot_style_hooks(fig_pstyle_color_fn color, fig_pstyle_var_fn var, fig_pstyle_push_fn push,
                            fig_pstyle_pop_fn pop, fig_pstyle_theme_fn theme, fig_pstyle_field_fn field,
                            fig_pstyle_editor_fn editor);
/* Theme files (figure_theme.h format): load one, or write the style in effect as one (what differs from its base). */
int    fig_load_style(const char *path, int path_len);
int    fig_save_style(const char *path, int path_len);
/* Dear ImGui's and ImPlot's style editors in a window ("Style editor"); open: the window's close button (may be NULL). */
int    fig_show_style_editor(int *open);
/* Fonts: "plex-sans" (bundled, the default, 15 px), "plex-mono" (bundled, monospace), "proggy" (Dear ImGui's bitmap
 * font) or a TTF/OTF file. set_font sets the default font and, if size > 0, its size [logical pixels]; push_font
 * switches the font (name empty: the current one) and/or the size (0: the current one) until pop_font. */
int    fig_set_font(const char *name, int name_len, double size);
int    fig_push_font(const char *name, int name_len, double size);
int    fig_pop_font(void);
/* Scoped style changes, either library (lib 0 Dear ImGui, 1 ImPlot): a push changes a colour or a variable (any field,
 * by name) and remembers its value; pop_style(vars 0: colours, 1: variables, n) restores the n newest. */
int    fig_push_style_color(int lib, const char *name, int name_len, const float *rgba);
int    fig_push_style_var(int lib, const char *name, int name_len, const double *values, int count);
int    fig_pop_style(int vars, int n);
/* fig_style_color: set 0 reads the colour (ImPlot's automatic ones resolved, as ImPlot draws them), 1 writes it, 2 reads
 * it as stored (an automatic one IMPLOT_AUTO_COL, alpha -1); lib 2 (ImPlot3D): read as stored only. fig_style_var:
 * lib 2 read only. */
int    fig_style_color(int lib, const char *name, int name_len, int set, float *rgba);
int    fig_style_var(int lib, const char *name, int name_len, int set, double *values, int *count);
void   fig_request_frames(int n);
double fig_content_scale(void);
/* The last failure's message on the calling thread (each thread has its own, as errno). */
const char *fig_last_error(int *len);
/* Set the message fig_last_error returns, for failures detected on the Fortran side. */
void   fig_set_last_error(const char *msg, int msg_len);

/* User textures: RGBA, 8 bits per channel, rows of `width` pixels. The id is the ImTextureID (in window mode the GL
 * texture name); update uploads straight from `rgba` (one glTexSubImage2D, no staging copy); destroy is safe on an
 * unknown id; shutdown destroys the textures left. In headless mode ids are issued and sizes checked, without GL. */
int    fig_texture_create(int width, int height, int smooth, unsigned long long *id);
int    fig_texture_update(unsigned long long id, int width, int height, const unsigned char *rgba);
void   fig_texture_destroy(unsigned long long id);

/* Image files (figure_image.cpp; stb_image and stb_image_write, PNG and JPEG only, no URL). Callable from any thread
 * (no shared state), so a task may read an image. read: the file `path` (UTF-8, path_len bytes) decoded to RGBA, 8
 * bits per channel, rows of `width` pixels from the top row down; `*rgba` is the decoder's buffer, released with
 * fig_image_free. FIG_ERR_FAILED when the file cannot be read (or no memory), FIG_ERR_ARGUMENT when it is not a PNG or
 * a JPEG or cannot be decoded; the message names the file. write: `pixels` (channels 1-4: grey, grey + alpha, RGB,
 * RGBA; rows of `width` pixels from the top) to `path`, as a PNG when quality is 0, else a JPEG of that quality
 * (1-100, alpha dropped); FIG_ERR_ARGUMENT for a bad argument, FIG_ERR_FAILED when the file cannot be written. Not
 * public in Fortran (tests; S1's pictures). */
int    fig_image_read(const char *path, int path_len, unsigned char **rgba, int *width, int *height);
void   fig_image_free(unsigned char *rgba);
int    fig_image_write(const char *path, int path_len, const unsigned char *pixels, int channels, int width, int height,
                       int quality);
/* Around a user image: from_texture = 1 makes the backend sample with the texture's own filter, 0 restores its
 * render state; plot = 1 for the current ImPlot plot's draw list, 0 for the current window's. */
void   fig_texture_sampling(int plot, int from_texture);
/* The current window skips its items (ImGuiWindow::SkipItems: collapsed, or hidden for its first frames while an
 * auto-resizing window measures itself): 1, else 0 (no window: 0). ImPlot's BeginPlot and BeginSubplots return false
 * then; the Fortran plot frame asks the same. */
int    fig_window_skip_items(void);
/* The current window as ImGuizmo's IsHoveringWindow sees it (szaghi/figure#15 P14, the Fortran gizmos): 1 it is
 * Dear ImGui's hovered window, 2 no window is hovered, 0 another one is (or no window); inner[4] its InnerRect (min x,
 * y, max x, y). */
int    fig_window_hover_state(float *inner);

/* Docking (Dear ImGui's docking branch). Dock ids are ImGuiIDs: fig_dock_id hashes a name. A layout is built once,
 * while fig_dock_layout_begin reports it is needed (no node yet: first run without an ini file): split, dock
 * windows, end; then fig_dock_space every frame, before the windows docked into it. Direction: ImGuiDir (0 left,
 * 1 right, 2 up, 3 down); fraction: the part of the node given to the side at `direction`. */
int    fig_set_docking(int enabled);
unsigned int fig_dock_id(const char *name, int name_len);
int    fig_dock_space(unsigned int id, int flags);
int    fig_dock_layout_begin(unsigned int id, int *needed);
int    fig_dock_split(unsigned int id, int direction, double fraction, unsigned int *id_at_dir, unsigned int *id_other);
int    fig_dock_window(const char *name, int name_len, unsigned int id);
int    fig_dock_layout_end(unsigned int id);
/* Inside a window (between Begin and End): its dock node (0 if none) and whether it is docked. */
int    fig_window_dock(unsigned int *id, int *docked);

/* Synthetic input (figure_testing), queued as real input is: mouse position [pixels], button (0 left, 1 right,
 * 2 middle) down/up, wheel, key by name (a-z, 0-9, enter, tab, backspace, delete, escape, space, arrows left/right/
 * up/down, home, end, pageup, pagedown, f1-f12, ctrl, shift, alt, super) down/up, typed text (UTF-8). */
/* Queued in FIGURE and handed to Dear ImGui at the next frame, up to a frame boundary (fig_input_next_frame). */
int    fig_input_next_frame(void);
int    fig_input_mouse_pos(float x, float y);
int    fig_input_mouse_button(int button, int down);
int    fig_input_wheel(float dx, float dy);
int    fig_input_key(const char *name, int name_len, int down);
int    fig_input_text(const char *text, int text_len);
/* Items by path (figure_items.cpp): Dear ImGui's test-engine hooks fill a table of the items of each frame; a path
 * ("Window/Label", "//Window/Label", "##id", "*" for one level, "$$n" for an integer id) names one item of the last
 * frame drawn. fig_items_record: recording on (1) or off (0) from the next frame (on from init_headless; the other
 * calls turn it on). fig_item_find, with must 0: found 0 when no item matches, 2 when several do (FIG_OK; the message,
 * naming the nearest match or the items, in fig_last_error); rect: xmin, ymin, xmax, ymax and the point to click; state: bits 1 visible, 2 checkable,
 * 4 checked, 8 openable, 16 opened, 32 inputable, 64 disabled, 128 a window, the role from bit 16; label: its full
 * path. fig_item_value: the text the item shows (its label taken out), equal 1 when it is `text` (blanks collapsed).
 * fig_items_list: what 1 the id conflicts, 2 the unnamed items, of the last frame: index 0 makes the list (count),
 * index >= 1 reads it. fig_items_name / fig_items_tooltip: the last item's accessible name, or a tooltip it has. */
int    fig_items_record(int on);
int    fig_item_find(const char *path, int path_len, int must, int *found, float *rect, int *state, char *label,
                     int label_cap, int *label_len);
int    fig_item_value(const char *path, int path_len, const char *text, int text_len, int *equal, char *buf, int cap,
                      int *n);
int    fig_items_list(int what, int index, char *buf, int cap, int *n, int *count);
void   fig_items_name(const char *name, int name_len);
void   fig_items_tooltip(void);
/* Actions on the item a path names, queued as test_click's input: a click (button 0 left, 1 right, 2 middle); typed
 * text (a click with the shortcut key, select all, the text, Enter); a menu path, each level clicked once it appears.
 * FIG_ERR_ARGUMENT: no item (the nearest named), several, a malformed path; FIG_ERR_STATE: disabled, not visible. */
int    fig_item_click(const char *path, int path_len, int button);
int    fig_item_type(const char *path, int path_len, const char *text, int text_len);
int    fig_menu_click(const char *path, int path_len);
/* The frame driver of a test: more 1 while input is queued, an action waits or frames are asked for; 0 once idle.
 * FIG_ERR_STATE past max_frames frames of one run, or for a queued action that failed. */
int    fig_test_run(int max_frames, int *more);
/* A tick label of the plot being declared: axis an ImAxis (0..2 X1..X3, 3..5 Y1..Y3), index from 1; count of
 * ticks (tests of axis formats). FIG_ERR_STATE outside a plot or for an axis not set up. */
int    fig_plot_tick_label(int axis, int index, char *buf, int buf_len, int *count, int *len);
/* An annotation of the plot being declared: text in a box at (x, y), offset (dx, dy) [pixels] (0: centred), rgba the
 * box (alpha 0: none); clamp keeps it inside the plot. FIG_ERR_STATE outside a plot. */
int    fig_plot_annotation(double x, double y, const float *rgba, float dx, float dy, int clamp, const char *text,
                           int text_len);
/* A tag of the plot being declared on axis `axis` (an ImAxis set up) at `value`, drawn at its end: a box of colour rgba
 * (rgba[3] < 0: the last item's colour; alpha 0: no box) with text (has_text 1) or the value as the axis labels it.
 * FIG_ERR_STATE outside a plot or for an axis not set up. */
int    fig_plot_tag(int axis, double value, const float *rgba, const char *text, int text_len, int has_text);
/* A window's rectangle (xmin, ymin, xmax, ymax) [pixels] by name, as in the last frame; found 0 if none. */
int    fig_window_rect(const char *name, int name_len, float *rect, int *found);
/* The rectangle of the innermost open popup, as in the last frame; found 0 if none. */
int    fig_popup_rect(float *rect, int *found);
/* Quitting: with confirm_quit on, the window's close button (or SDL's quit event) sets a request, read and cleared by
 * fig_quit_requested (1 once per request), instead of ending the loop; fig_quit ends it at the next fig_begin_frame.
 * fig_input_quit makes a request as the close button does (tests). */
void   fig_set_confirm_quit(int on);
int    fig_quit_requested(void);
void   fig_quit(void);
/* The window's title: set after fig_init (shown in window mode, kept in every mode); fig_title copies it into buf
 * (up to buf_len bytes) and returns its length. */
int    fig_set_title(const char *title, int title_len);
int    fig_title(char *buf, int buf_len);
int    fig_input_quit(void);
/* The system's light (1) or dark (2) setting, as SDL's theme-changed event reports it, handled at the next frame;
 * 0 gives the setting back to the system (tests of palette "auto"). */
int    fig_input_system_theme(int theme);
/* File dialogs (window mode): kind 0 open, 1 save, 2 folder; filters "name|pattern" separated by newlines. The result
 * is polled by id: state 0 open, 1 chosen (path), 2 cancelled, 3 failed. */
int    fig_file_dialog(int kind, const char *id, int id_len, const char *filters, int filters_len, const char *path,
                       int path_len);
int    fig_file_dialog_result(const char *id, int id_len, char *buf, int buf_len, int *state, int *path_len);
/* 1 while the system's dialog `id` is open (no answer yet). */
int    fig_file_dialog_pending(const char *id, int id_len);
/* File browser (figure_files.cpp): FIGURE's own dialog, a modal drawn in Dear ImGui at the end of each frame, in every
 * mode; kind 0 open a file, 1 save a file, 2 choose a folder; filters and path as fig_file_dialog. Answered through
 * fig_file_dialog_result (state 1 chosen, 2 cancelled). An id open in either kind of dialog is refused. The recent
 * folders are kept in the settings file: SDL_GetPrefPath("", "figure")/settings.ini in window and remote modes, none
 * (memory only) in headless mode and during a capture; fig_file_browser_settings names another (empty: none) until the
 * program ends. Tests: get(what, index) copies into buf (len its length; count: the list's length, or 1) 0 the folder,
 * 1 entry `index` shown (folders end in '/'), 2 the error shown, 3 "1" while a replace is asked, 4 the path field, 5
 * recent folder `index`, 6 the name field; nothing (count 0) without a browser, but for 5. rect: a part of the browser
 * drawn in the last frame (names in figure_testing's test_file_browser_rect). */
int    fig_file_browser(int kind, const char *id, int id_len, const char *filters, int filters_len, const char *path,
                        int path_len);
int    fig_file_browser_settings(const char *path, int path_len);
/* Files and folders (any thread): make a folder (parents: its missing parents too; one already there is no error);
 * remove a file or an empty folder (recursive: a tree; a missing path is no error); set a path's modification time to
 * a local time "YYYY-MM-DD hh:mm[:ss]"; its modification time as "YYYY-MM-DD hh:mm:ss" (19 characters into out); 1 if
 * the path exists (a file or a folder), else 0. */
int    fig_make_folder(const char *path, int path_len, int parents);
int    fig_remove(const char *path, int path_len, int recursive);
int    fig_set_file_time(const char *path, int path_len, const char *when, int when_len);
int    fig_file_time(const char *path, int path_len, char *out);
int    fig_file_exists(const char *path, int path_len);
/* Drag and drop (main thread, inside a frame; figure_dnd.cpp): the last item as a source of a text payload of `type`
 * (preview_len < 0: the payload is the preview), *dragging 1 while it is dragged; the last item, or a plot's part
 * (where 1 the plot, 2 the axis `axis`, 3 the legend) as a target accepting `type`: on a delivery *len is the
 * payload's length, read with fig_dnd_payload, and (x, y) the pointer in plot units (where 1, 2); else *len -1. FIG_ERR_ARGUMENT for a type
 * of no or more than 32 characters, or starting with '_'. fig_dnd_dragging: 1 while a payload of `type` is dragged. */
int    fig_dnd_source(const char *type, int type_len, const char *payload, int payload_len, const char *preview,
                      int preview_len, int *dragging);
int    fig_dnd_target(const char *type, int type_len, int *len);
int    fig_dnd_plot_target(int where, int axis, const char *type, int type_len, int *len, double *x, double *y);
void   fig_dnd_payload(char *buf, int len);
int    fig_dnd_dragging(const char *type, int type_len);
/* Plots across plots (figure_plot_links.cpp): link `axis` (ImAxis) of the plot being set up to the group `name`
 * (1 linked, 0 not yet: a new group's first frame, its plots fitting alone); forget every group (at the contexts'
 * destruction); 1 while a group of aligned plots is open. */
int    fig_plot_link(int axis, const char *name, int name_len);
void   fig_plot_links_reset(void);
int    fig_aligned_open(void);
/* Multi-selection (figure_select.cpp): begin over `count` items whose flags (bools) the begin's and the end's
 * requests update (FIG_ERR_STATE: one is open); *range_source the item (0-based) a shift+click extends from, -1 none;
 * the next item's index (FIG_ERR_STATE none open, FIG_ERR_ARGUMENT out of [0, count)); forget the open one (FIGURE's
 * recovery); keep a clipper's row drawn. */
int    fig_multi_select_begin(int ms_flags, bool *flags, int count, int *range_source);
void   fig_multi_select_end(bool *flags, int count);
int    fig_multi_select_item(int index, int *count);
void   fig_multi_select_reset(void);
void   fig_clipper_include(void *clipper, int index);
/* 3-D plots (figure_plot3d_pick.cpp): the ray under the pointer in the 3-D plot's coordinates, origin[3] and a unit
 * direction[3]; 1 when the pointer is over the plot. */
int    fig_plot3d_mouse_ray(double *origin, double *direction);
int    fig_file_browser_get(int what, int index, char *buf, int buf_len, int *len, int *count);
int    fig_file_browser_rect(const char *part, int part_len, float *rect, int *found);
/* Internal (figure_native.cpp): a browser open with this id; its answer, as fig_file_dialog_result; draw the front
 * browser (in fig_end_frame); forget every browser and answer, at init (init 1; keep 1: the settings file of SDL's
 * pref path) and at shutdown (0, 0). */
int    fig_file_browser_pending(const char *id, int id_len);
int    fig_file_browser_result(const char *id, int id_len, char *buf, int buf_len, int *state, int *path_len);
void   fig_file_browser_draw(void);
void   fig_file_browser_reset(int init, int keep);
/* The Fortran path's file browser (szaghi/figure#15 P25): when set, fig_file_browser_draw also calls draw() (FIGURE's
 * browser written in Fortran, drawn at the same place of the frame) and fig_file_browser_reset calls reset(init, keep),
 * so the native frame loop drives both; NULL (the default, the current path): the C++ browser alone. Set by the Fortran
 * path at its first browser. Defined in figure_files.cpp. */
void   fig_set_file_browser_hooks(void (*draw)(void), void (*reset)(int init, int keep));
/* Pictures: a rectangle of the frame (save_image, every mode: a window's from the GPU, headless and remote modes' from
 * the CPU renderer, figure_swrast.cpp), written as a PNG when the frame is rendered; its outcome once. fig_test_capture:
 * the whole frame (test_capture), inside a frame, written when it is rendered (an earlier file of that name removed at
 * once; a failure on standard error). fig_render_threads: the CPU renderer's threads (0: the default, tests). */
int    fig_save_image(const char *path, int path_len, double x0, double y0, double x1, double y1);
int    fig_image_result(char *buf, int buf_len, int *state, int *path_len);
int    fig_test_capture(const char *path, int path_len);
int    fig_render_threads(int threads);
/* The Fortran path's renderer (szaghi/figure#15 P9). fig_set_frame_hook: a procedure called after each frame's
 * ImGui::Render in headless and remote modes, while the draw data are valid, given the size and clear colour of the
 * CPU renderer's picture (NULL: none). fig_set_cpu_renderer: the CPU renderer of the headless and remote modes'
 * pictures (NULL: figure_swrast, the default), called after ImGui::Render to fill rgb (3 * width * height bytes, rows
 * from the top) with the frame on the clear colour, threads as fig_render_threads (0: its default).
 * fig_cpu_texture: a user texture's pixels as the CPU renderer reads them (RGBA rows from the top, the texture's
 * filter): 1, or 0 without. */
int    fig_set_frame_hook(void (*hook)(int width, int height, const float *clear));
int    fig_set_cpu_renderer(void (*render)(int width, int height, const float *clear, unsigned char *rgb, int threads));
/* fig_set_gl_renderer: the OpenGL 3 renderer of the next window (NULLs: Dear ImGui's backend, the default): init (the
 * GLSL version line; 0 when it cannot start), new_frame, render (the current draw data, into the bound framebuffer,
 * cleared) and shutdown, called where the backend's Init, NewFrame, RenderDrawData and Shutdown are. */
int    fig_set_gl_renderer(int (*init)(const char *glsl, int glsl_len), void (*new_frame)(void), void (*render)(void),
                           void (*shutdown)(void));
int    fig_cpu_texture(unsigned long long id, int *width, int *height, int *channels, const unsigned char **pixels,
                       int *smooth);
int    fig_save_layout(const char *path, int path_len, const char *comment, int comment_len);
int    fig_load_layout(const char *path, int path_len);
int    fig_begin_side_bar(const char *name, int name_len, int side, double size);
int    fig_tool_button(const char *label, int label_len, const char *icon, int icon_len, double width, double height,
                       int selected, const double *accent);
void  *fig_clipper_new(void);
void   fig_clipper_begin(void *clipper, int count, double item_height);
int    fig_clipper_step(void *clipper, int *first, int *last, double *item_height);
void   fig_clipper_delete(void *clipper);
/* Tables (ig_table_*), in the current table: each returns 0 done, 1 no table is current, 2 the table lacks the flag
 * the call needs (Sortable for sort, Hideable for column_enabled), 3 column out of range, 4 no row begun, 5 called
 * before every column is declared. Columns are 1-based. sort: the primary key of the order asked (column 0 when there
 * is none, SortTristate's third click), descending 1 or 0, changed 1 on the frame a new order is asked (the first
 * frame included); it clears Dear ImGui's dirty flag. row_color: rgba in [0, 1] behind the current row (column 0) or
 * one of its cells. column_enabled: shown (1) or hidden (0) from the next frame. hovered_column: the column under the
 * pointer, 0 when none. */
int    fig_table_sort(int *column, int *descending, int *changed);
int    fig_table_row_color(const double *rgba, int column);
int    fig_table_column_enabled(int column, int enabled);
int    fig_table_hovered_column(int *column);
/* A routed shortcut: keys "ctrl+s" (modifiers and one key, by the names of fig_input_key, joined by '+'), scope
 * "focused", "global", "item" or "always" (no route: every call fires); *pressed 1 on the frame it fires. */
int    fig_shortcut(const char *keys, int keys_len, const char *scope, int scope_len, int repeat, int *pressed);
/* The next item owns the chord (scope "focused" or "global"): the chord presses it, and its tooltip shows it. */
int    fig_set_next_item_shortcut(const char *keys, int keys_len, const char *scope, int scope_len);
/* The status of the item drawn last (Dear ImGui's IsItem*): 1 or 0 each; clicked and double_clicked per mouse button
 * (0 left, 1 right, 2 middle); rect x, y, width, height [pixels]. All 0 when no context. */
typedef struct fig_item_status {
   int    hovered, active, focused, visible, activated, edited, deactivated, deactivated_after_edit, toggled_open;
   int    clicked[3], double_clicked[3];
   double rect[4];
} fig_item_status;
int    fig_last_item(fig_item_status *s);
/* The item drawn last changed its value on this frame (MarkItemEdited): for widgets FIGURE composes (ig_combo). */
void   fig_mark_last_item_edited(void);
/* Numbers and choices (figure_numbers.F90). drag_range: two drags side by side for the ends of a range [*lo, *hi] of
 * one ImGuiDataType (DragFloatRange2's layout for any type), then the label; *lo is kept in [*vmin, *hi] and *hi in
 * [*lo, *vmax] (both bounds always given); format NULL: Dear ImGui's default; flags ImGuiSliderFlags. Returns 1 when
 * either end changed. list_box: a list of count items, each item_len bytes of items (trailing blanks not shown), in a
 * box height pixels high (> 0), Dear ImGui's default height for 0 (up to 7 items), the space left minus -height for
 * < 0; *current is the 0-based index chosen (any other value: none); only the rows in view are drawn. Returns 1 on
 * the frame the user picks an item (*current is then its index), and marks the list box edited. */
int    fig_drag_range(const char *label, int data_type, void *lo, void *hi, float speed, const void *vmin,
                      const void *vmax, const char *format, int flags);
int    fig_list_box(const char *label, int *current, const char *items, int item_len, int count, double height);
/* An aligned group (ig_align_begin/ig_align_end): where 1 centre, 2 right of the space left on the line, 0 not moved.
 * The group's width is remembered from the previous frame in the current window's storage, keyed by id (GetID); the
 * first frame, or a frame on which the width changed, asks for one more frame. fig_align_next moves the cursor for an
 * item of a known width [pixels]. */
/* End the current ImPlot plot (EndPlot) without fitting an axis that has no data: ImPlot would compute
 * -inf * padding there, NaN with the default padding 0, which traps under -ffpe-trap=invalid. */
void   fig_plot_end(void);
/* The plot being declared: 0 none, 1 its setup open, 2 its setup over (locked by an item, SetAxes, GetPlotLimits);
 * enabled[i] 1 for each axis (ImAxis i) set up (X1 and Y1 always), scale[i] its ImPlotScale. */
int    fig_plot_state(int *enabled, int *scale);
/* The current x axis of the plot being declared, as its items transform an abscissa p to a pixel
 * (implot_items.cpp, Transformer1): (float)(v[0] + v[3] * (T(p) - v[1])), T the identity on a linear or time axis,
 * else v[1] + (v[2] - v[1]) * (F(p) - v[4]) / (v[5] - v[4]) with F the scale's forward transform; v[6], v[7] the
 * plot area's left and right [pixels], v[8] the display's framebuffer scale. scale: the axis's ImPlotScale, -1 for a
 * custom transform. Locks the setup, as an item does. Returns 0 (v zeroed) when no plot is being declared, else 1.
 * For the decimation of long series (figure_decimate). */
int    fig_plot_x_transform(double *v, int *scale);
/* Constraints of an axis of the plot being declared (setup open, axis set up): the ends whose bit is set in given
 * (1 range min, 2 range max, 4 zoom min, 8 zoom max) take v[0..3], the others keep theirs (a log axis keeps its
 * positive minimum). */
void   fig_plot_axis_constraints(int axis, int given, const double *v);
int    fig_align_begin(const char *id, int id_len, int where);
void   fig_align_end(void);
void   fig_align_next(double width, int where);
/* A text field over a caller-owned NUL-terminated buffer of buf_size bytes (InputText without a callback); 1 when
 * edited this frame. hint_len 0: no hint. */
int    fig_widget_input_text(const char *label, int label_len, const char *hint, int hint_len, char *buf, int buf_size,
                             int flags);
/* Text buffers (text_buffer_object): text of any length owned here, edited in place by a multi-line field that grows
 * it through Dear ImGui's resize callback. A handle is created by set or by the first draw (*id 0: a new one); any
 * thread may set, read and release one (a mutex guards them). set turns CRLF into LF. get copies at most cap bytes
 * and returns the text's length [bytes]; length gives it alone; an unknown handle is an empty text. The widget: width
 * and height [pixels] as ImGui's size (0: default, negative: up to that distance from the region's edge); 1 when
 * edited this frame. */
int       fig_text_set(int *id, const char *text, long long len);
long long fig_text_get(int id, char *buf, long long cap);
long long fig_text_length(int id);
void      fig_text_release(int id);
int       fig_widget_input_text_multiline(int *id, const char *label, int label_len, double width, double height,
                                          int flags);
/* Drops (app%dropped): the paths dropped on the window since the last frame began (SDL's drop events; in every mode
 * a test's, fig_input_drop, queued as the other synthetic input), and where the last one was dropped [pixels]: count
 * and position for this frame, then each path (index from 1; up to buf_len bytes copied, its length returned). */
int    fig_input_drop(const char *path, int path_len, float x, float y);
int    fig_dropped(int *count, float *x, float *y);
int    fig_dropped_path(int index, char *buf, int buf_len);
/* The clipboard (Dear ImGui's platform clipboard: SDL's in a window, the program's own in headless mode, in remote
 * mode the program's own, sent to the browser on a set and set by the browser on a paste). get copies at most cap
 * bytes and returns the text's length [bytes]; 0 before init. */
int       fig_set_clipboard(const char *text, int text_len);
long long fig_get_clipboard(char *buf, long long cap);
/* The URL the last click on a link (ig_text_link_url) asked to open, in any mode (headless opens nothing, a window the
 * system's browser, remote mode the browser's page): at most cap bytes copied; its length [bytes] returned. */
long long fig_opened_url(char *buf, long long cap);
/* Synthetic input, for tests (headless or not): mouse position in pixels and left-button state. */
void   fig_input_mouse(float x, float y, int left_down);

/* Work off the frame loop: fig_wake, from any thread, makes a lazy frame loop draw the next frame at once (window:
 * an SDL event; remote: a datagram to the wake socket ends the wait on the sockets; headless: nothing waits).
 * fig_app_wake is app%wake: from the loop's thread, the next fig_begin_frame does not wait; from any other, fig_wake.
 * fig_quit and fig_request_frames may be called from any thread too: from another thread than the loop's they wake it. */
void   fig_wake(void);
void   fig_app_wake(void);

/* Processes (figure_process.cpp). args, env: packed strings (one buffer, the byte length of each); env entries are
 * NAME=value, added to (or replacing in) the program's environment. Captured (detached 0): standard output piped to
 * the program, standard error merged into it with merge_stderr (else inherited), drained by a reader thread; killed
 * when released, at fig_shutdown and at exit. Detached: output to log (required), the child survives the program.
 * pending: the bytes ready to take (complete lines; all at the end) and whether it still runs; take copies them out
 * (got: bytes copied). info: exited, exit code (captured), killed (ended after fig_process_kill), pid. release
 * forgets the process (a captured one is killed if running). */
int    fig_process_start(int *id, const char *args, const int *arg_lens, int nargs, const char *cwd, int cwd_len,
                         const char *env, const int *env_lens, int nenv, int merge_stderr, int detached,
                         const char *log, int log_len);
int    fig_process_pending(int id, long long *len, int *running);
int    fig_process_take(int id, char *buf, long long len, long long *got);
int    fig_process_info(int id, int *running, int *exited, int *code, int *killed, long long *pid, int *detached);
int    fig_processes_busy(int output); // processes alive, or with output not taken (the capture's "wait")
int    fig_process_kill(int id, int force);
void   fig_process_release(int id);
void   fig_process_shutdown(void);
/* The Fortran path's processes (szaghi/figure#15 P25): its own registry, written in Fortran over SDL3 and libc. When
 * set, fig_processes_busy adds busy(output) to its count and fig_process_shutdown also calls shutdown(), so the native
 * frame loop (the capture's wait, fig_shutdown) sees both registries; NULL (the default, the current path): the C++
 * registry alone. Set by the Fortran path at its first process. Defined in figure_process.cpp. */
void   fig_set_process_hooks(int (*busy)(int output), void (*shutdown)(void));

/* Notifications: kind 0 info, 1 success, 2 warning, 3 error, an icon (UTF-8 glyph), seconds shown (<= 0: until
 * clicked); drawn by FIGURE after the program's windows. The kept ones (the last 100, oldest first): count, and each
 * one's text (up to buf_len bytes, len its length), kind and whether it is still shown. rect: the shown ones in the last
 * frame, 1 the newest (bottom); found 0 past the last. */
int    fig_notify(const char *text, int text_len, int kind, const char *icon, int icon_len, double seconds);
int    fig_notification_count(int *count);
int    fig_notification_get(int index, char *buf, int buf_len, int *len, int *kind, int *shown);
int    fig_notification_rect(int index, float *rect, int *found);
int    fig_notification_alpha(int index, float *alpha);
/* Tests: the extent (xmin, ymin, xmax, ymax) of the vertices drawn so far in the current window in a style colour of
 * Dear ImGui, by name (PlotHistogram: a progress bar's fill); found 0 if none. */
int    fig_drawn_extent(const char *color, int color_len, float *rect, int *found);
/* The same for an RGBA colour in [0, 1] (as an item's spec colour is drawn). */
int    fig_drawn_extent_rgba(const float *rgba, float *rect, int *found);

/* Tasks (figure_task.cpp): fn(arg) run on an SDL thread (64 MiB of stack). state: done, the last progress (fraction
 * in [0, 1], negative before the first report) and message (copied into msg, up to msg_len bytes; len its length),
 * and the failure's status. report and fail are called by the task (keep_message 1: the message stays); cancel and
 * cancelled are the cooperative stop. finish waits for an ended task's thread and returns its failure (message in
 * fig_last_error); release asks a task to stop and waits for it. refuse(name), at FIGURE's drawing entry points: 0 on
 * the main thread; on a worker 1, the task's status becomes FIG_ERR_STATE with a message naming the entry point, and
 * the task is asked to stop. */
int    fig_task_start(void (*fn)(void *), void *arg, int *id);
int    fig_task_state(int id, int *done, double *fraction, char *msg, int msg_len, int *len, int *status);
int    fig_task_report(int id, double fraction, const char *msg, int msg_len, int keep_message);
int    fig_task_fail(int id, const char *msg, int msg_len);
int    fig_task_cancel(int id);
int    fig_task_cancelled(int id);
int    fig_task_finish(int id);
void   fig_task_release(int id);
int    fig_task_on_worker(void);
int    fig_tasks_busy(void);     // tasks whose procedure has not returned (the capture's "wait")
int    fig_task_refuse(const char *name, int name_len);
/* The Fortran path's tasks (szaghi/figure#15 P25): its own registry, written in Fortran over SDL3's threads. When set,
 * fig_tasks_busy adds busy() to its count, fig_task_on_worker answers on_worker() on a thread that is not a C++ task,
 * and fig_task_refuse answers refuse(name, name_len) there, so the native drawing entry points refuse a Fortran task
 * too; NULL (the default, the current path): the C++ registry alone. Set by the Fortran path at its first task.
 * Defined in figure_task.cpp. */
void   fig_set_task_hooks(int (*busy)(void), int (*on_worker)(void), int (*refuse)(const char *name, int name_len));

/* Usage checks (figure_scope.cpp): the scope record of the frame. Every begin/end and push/pop pair FIGURE wraps
 * registers: open after the begin (kind: the SCOPE_* parameters of figure_base.F90; who the Fortran procedure; label;
 * what the begin returned; aux the dock id of a dock layout), close before the end (n pops of a style change). A
 * usage error (a wrong end, a drawing call with no frame open) sets the last error and answers: 0 go on, 1 return at
 * once (refused; the caller's stat, when has_stat, is FIG_ERR_STATE), 2 stop the program (mode 'abort', no stat).
 * Without a stat of its own the error is kept and reported by fig_scope_report, after the next frame has begun:
 * FIG_ERR_STATE with every message, one per line; in mode 'recover' FIG_OK, with notify 1 when the messages differ
 * from the last ones notified. set_checks: 0 abort, 1 report (the default), 2 recover. draw_refuse is the check of
 * a drawing entry point: a task first (fig_task_refuse), then a frame open. Internal (figure_native.cpp): the
 * record's frame begin (after NewFrame: Dear ImGui's error recovery set up for the mode, the stack sizes kept), frame
 * end (before the frame is rendered: what is still open closed, raw leftovers recovered) and reset (at shutdown). */
int    fig_set_checks(int mode);
int    fig_checks(void);
int    fig_draw_refuse(const char *who, int who_len, int has_stat);
/* A usage error found by a wrapper (msg: the whole message): kept and answered as the others (0, 1 or 2 above). */
int    fig_usage_error(const char *msg, int msg_len, int has_stat);
void   fig_scope_open(int kind, const char *who, int who_len, const char *label, int label_len, int returned, int aux);
int    fig_scope_close(int kind, const char *who, int who_len, int n, int has_stat);
int    fig_scope_report(int *notify);
void   fig_scope_frame_begin(void);
void   fig_scope_frame_end(void);
void   fig_scope_reset(void);
/* The Fortran plot frames' part of the record (szaghi/figure#15, the seam's switch; none registered on the current
 * path): state gives what they have open (the plot, the subplot, the 3-D plot: the frames' own indices, 0 none), as
 * the record snapshots ImPlot's CurrentPlot, CurrentSubplot and ImPlot3D's CurrentPlot; recover ends what is open now
 * and was not in a snapshot (the three values of the snapshot), as the record ends ImPlot's; close ends one entry of
 * kind K_PLOT, K_SUBPLOTS, K_PLOT3D, K_ALIGNED or K_LEGEND_POPUP and returns 1, or returns 0 for a kind the frames do
 * not own (the record then ends it through ImPlot). */
typedef void (*fig_scope_state_fn)(int *open);
typedef void (*fig_scope_recover_fn)(const int *then);
typedef int (*fig_scope_close_fn)(int kind);
void   fig_scope_plot_hooks(fig_scope_state_fn state, fig_scope_recover_fn recover, fig_scope_close_fn close);
/* The Fortran path's record (szaghi/figure#15 G3, src/paths/fortran/scope/, registered before its first frame): the
 * hub's fig_scope_frame_begin, fig_scope_frame_end and fig_scope_reset call begin, end and reset instead of this
 * record's own; NULL (the current path) restores them. */
void   fig_set_scope_hooks(void (*begin)(void), void (*end)(void), void (*reset)(void));

/* The hub's leaves on the Fortran path (szaghi/figure#15 G3, H1; src/paths/fortran/hub/, registered by app%init* and
 * at the first use of its last error): set_error and get_error keep the last error per thread in Fortran (SDL's
 * thread-local storage; fig_set_last_error, fig_last_error and the hub's own failures go there), time is fig_time's
 * clock, frame_hit the window frame's hit test (geometry packed as fig_frame_hit_at's) and key_by_name the key names
 * (ImGuiKey, ImGuiKey_None if unknown); NULL (the current path) restores the hub's own. */
void   fig_set_hub_hooks(void (*set_error)(const char *msg, int msg_len), const char *(*get_error)(int *len),
                         double (*time)(void), int (*frame_hit)(const float *geom, float x, float y),
                         int (*key_by_name)(const char *name, int name_len));
/* The Fortran path's style engine (szaghi/figure#15 G3, H3; src/paths/fortran/hub/figure_style_engine.F90, registered
 * by app%init*): the hub calls initial for the initial style of a new context (in place of its own "seal" and
 * FIGURE_STYLE) and system_changed for a change of the system's light or dark setting (1: the style changed, a few
 * frames follow); NULL (the current path) restores the hub's own engine. The engine hands the hub's loop the derived
 * state it reads through fig_style_state (set 1: the window's background, 12 roles' RGBA, whether they are a
 * palette's, FIGURE's title bar's height [logical pixels]; set 0 reads them back), asks the system's dark setting as the
 * hub sees it (fig_style_system_dark: a test's, else SDL's in window mode; 1 dark). The hub's font registry gives a
 * theme's font (fig_style_font: op 0 load, `out` the error and FIG_ERR_ARGUMENT on a failure; 1 load and make it the
 * default; 2 the default font's name into `out`; `out_len` the text's length, `cap` bytes written at most): the
 * Fortran path's registry when its hooks are set (fig_set_font_hooks), which its engine calls directly. Where ImPlot's side is linked (fig_implot: the current path, and the Fortran path's side-by-side tests whose
 * reference modules link it), fig_style_implot gives its style store and its line colormap's setter (all NULL
 * otherwise), which the engine changes as this file's each_store does. Current-path-only entries, deleted with the
 * hub's loop (P27). */
void   fig_set_style_hooks(void (*initial)(void), int (*system_changed)(void));
/* The Fortran path's font registry (szaghi/figure#15 G3, H3; src/paths/fortran/hub/figure_font_registry.F90,
 * registered by app%init*): one registry over the one atlas. The hub's fonts by name go to get (the font, or NULL with
 * the message in err: at most cap bytes written, err_len the message's length); Markdown's fonts made by
 * figure_markdown.cpp to adopt (key and label, label_len -1 for none: 1, or 0 with err); fig_add_fallback_font to
 * add_fallback (its status); the fallbacks added inside a frame are merged by fallbacks at the next frame's start; the
 * default font's name is style's (fig_style_font's ops, which fig_style_font hands over); clear forgets the fonts at
 * the context's end. NULL (the current path) restores the hub's own registry. Current-path-only, deleted with the
 * hub's loop (P27). */
void   fig_set_font_hooks(void *(*get)(const char *name, int name_len, char *err, int cap, int *err_len),
                          int (*adopt)(void *font, const char *key, int key_len, const char *label, int label_len,
                                       char *err, int cap, int *err_len),
                          void (*fallbacks)(void), void (*clear)(void),
                          int (*style)(int op, const char *name, int name_len, char *out, int cap, int *out_len),
                          int (*add_fallback)(const char *path, int path_len));
int    fig_style_state(int set, float *clear, float *roles, int *has_roles, float *title_bar);
int    fig_style_system_dark(void);
int    fig_style_font(int op, const char *name, int name_len, char *out, int cap, int *out_len);
void   fig_style_implot(fig_pstyle_color_fn *color, fig_pstyle_var_fn *var, fig_pstyle_push_fn *push,
                        fig_pstyle_pop_fn *pop, fig_pstyle_theme_fn *theme,
                        void (**lines)(const char *cmap_name, const unsigned int *keys, int n));
/* The hub's own leaves, without the hooks, for the Fortran path's side-by-side test and the current path's seam:
 * fig_frame_hit_at the hit-test class (SDL_HitTestResult) of (x, y) for a geometry packed as valid, width, height,
 * border, maximized, then the 7 parts' x0, y0, x1, y1 (bar, icon, menus, title, minimize, maximize, close: 33 floats);
 * fig_key_by_name a key by name (ImGuiKey, 0 unknown); fig_key_chord a chord by name (the hooked key names), FIG_OK or
 * FIG_ERR_ARGUMENT with the message naming `who`. */
int    fig_frame_hit_at(const float *geom, float x, float y);
int    fig_key_by_name(const char *name, int name_len);
int    fig_key_chord(const char *keys, int keys_len, const char *who, int who_len, int *chord);

/* Themes (figure_theme.cpp) as a sequence of puts: a field (FIG_THEME_*), an index (an entry's line, a role from 0), a
 * text (a name, a string, a message) and numbers (a colour's r, g, b, a; a variable's 1 or 2 values; a size). The
 * Fortran path's parser and palette check (szaghi/figure#15 G3, src/paths/fortran/hub/) are registered by
 * fig_set_theme_hooks: figure_theme::parse and check_contrast call them (the hub's style engine then runs on them),
 * emitting into the C++ sink they are given; NULL (the current path) restores the C++. fig_theme_parse parses with
 * the C++ (hooked 0) or as the hub does (hooked 1) and emits the theme into `put`, or FIG_THEME_ERROR; 1 parsed.
 * fig_theme_check_contrast checks 12 roles' RGBA the same way; 1 passed. The rest give the C++'s tables: the line
 * palette's colours (-1 unknown name), a role's index (-1) and name, luminance and contrast, the bundled sources of a
 * kind (0 themes, 1 looks, 2 palettes: count, name, text, text by name (NULL unknown), names joined by ", "). */
enum {
   FIG_THEME_BASE = 1, FIG_THEME_BACKGROUND, FIG_THEME_LINE, FIG_THEME_FONT, FIG_THEME_FONT_SIZE, FIG_THEME_IMGUI_COLOR,
   FIG_THEME_IMGUI_VAR, FIG_THEME_IMPLOT_COLOR, FIG_THEME_IMPLOT_VAR, FIG_THEME_TITLE_BAR, FIG_THEME_LOOK,
   FIG_THEME_PALETTE, FIG_THEME_AUTO_DARK, FIG_THEME_AUTO_LIGHT, FIG_THEME_PALETTE_TABLE, FIG_THEME_ROLE,
   FIG_THEME_KEY, FIG_THEME_ERROR
};
typedef void (*fig_theme_put_fn)(void *ctx, int field, int index, const char *s, int s_len, const double *v, int nv);
typedef int (*fig_theme_parse_fn)(const char *text, int text_len, const char *where, int where_len,
                                  fig_theme_put_fn put, void *ctx);
typedef int (*fig_theme_contrast_fn)(const float *rgba, fig_theme_put_fn put, void *ctx);
void        fig_set_theme_hooks(fig_theme_parse_fn parse, fig_theme_contrast_fn contrast);
int         fig_theme_parse(const char *text, int text_len, const char *where, int where_len, int hooked,
                            fig_theme_put_fn put, void *ctx);
int         fig_theme_check_contrast(const float *rgba, int hooked, fig_theme_put_fn put, void *ctx);
int         fig_theme_line_palette(const char *name, int name_len, float *rgba, int capacity);
int         fig_theme_role_index(const char *name, int name_len);
const char *fig_theme_role_name(int index, int *len);
double      fig_theme_luminance(const float *rgba);
double      fig_theme_contrast(const float *a, const float *b);
int         fig_theme_count(int kind);
const char *fig_theme_name(int kind, int index, int *len);
const char *fig_theme_text(int kind, int index, int *len);
const char *fig_theme_find(int kind, const char *name, int name_len, int *len);
const char *fig_theme_names(int kind, int *len);

/* Colormaps (figure_colormap.cpp): the bundled maps (third_party/colormaps), ImPlot's own and the user's, by name.
 * fig_colormap gives the ImPlot id of `name` (<name>_r reversed; levels > 0: that many discrete bands, in [2, 256]),
 * registering it with ImPlot at its first use (an ImPlot context is needed). fig_load_colormap reads a user map from a
 * CSV table of RGB rows or a ParaView JSON preset (no context needed; kept for the process's life). The names: count,
 * and the index-th (from 1: bundled, ImPlot's, the user's) copied into buf (up to buf_len bytes), its length returned. */
int    fig_colormap(const char *name, int name_len, int levels, int *id);
int    fig_load_colormap(const char *name, int name_len, const char *path, int path_len);
int    fig_colormap_count(void);
int    fig_colormap_name(int index, char *buf, int buf_len);
/* The gradient editor (ig_gradient_edit, ImGuizmo's ImGradient): the stops of the map `name` (not reversed, not
 * discrete, not qualitative), dragged, added by a double click, recoloured and removed; each change resamples the map
 * (its table, and every registered variant's keys in ImPlot). changed 1 on the frame it changed. width, height:
 * [pixels], <= 0 the space left minus that. fig_colormap_stops: the map's stops (as the editor shows them), positions
 * pos[n] in [0, 1] and colours rgb[3 n]; *n their number, at most cap copied. fig_colormap_generation: changes at each
 * edit (what caches a map's colours compares). */
int      fig_gradient_edit(const char *id, int id_len, const char *name, int name_len, float width, float height,
                           int *changed);
int      fig_colormap_stops(const char *name, int name_len, double *pos, double *rgb, int cap, int *n);
/* The stops of the map `name` set (the Fortran path's gradient editor, szaghi/figure#15 P14: its edits given to this
 * registry, which the 3-D view's colouring reads): n positions pos[n] and colours rgb[3 n], in the editor's order;
 * the map resampled as fig_gradient_edit resamples it, changed 1, unless they are the stops it has. Refusals and
 * messages as fig_gradient_edit's. */
int      fig_colormap_set_stops(const char *name, int name_len, const double *pos, const double *rgb, int n,
                                int *changed);
unsigned fig_colormap_generation(void);
/* ImPlot3D (figure_plot3d.cpp): fig_plot3d_colormap gives the ImPlot3D id of the ImPlot colormap implot_id (FIGURE's
 * registry: fig_colormap), copied into ImPlot3D's registry under its name at its first use, and its keys copied again
 * when they changed (ig_gradient_edit). fig_plot3d_end ends the current 3-D plot (EndPlot). fig_plot3d_state: 0 no
 * 3-D plot being declared, 1 its setup open, 2 its setup over (locked by an item). */
int    fig_plot3d_colormap(int implot_id, int *id);
void   fig_plot3d_end(void);
int    fig_plot3d_state(void);
/* fig_plot3d_axis_format: the printf format (one real, checked by the caller) of the tick labels of axis 0-2 of the
 * 3-D plot being declared (SetupAxisFormat with a C formatter; the format kept until the next plot sets one). */
int    fig_plot3d_axis_format(int axis, const char *fmt, int fmt_len);
/* A colour-scale legend: a bar of the colormap cmap from vmin to vmax (bottom to top, or left to right when horizontal),
 * ticks and their values (fmt, printf; empty: %g); levels > 0: that many bands; width, height [pixels]: > 0 given,
 * < 0 the space left, 0 the default. An ImGui item of the current window. */
int    fig_colormap_legend(const char *id, int id_len, int cmap, double vmin, double vmax, int levels, int horizontal,
                           float width, float height, const char *fmt, int fmt_len, int scale, int interactive,
                           double *range, int *changed);
/* A field through a colormap (figure_field.cpp, ip_field_image): data, kind 4 (float) or 8 (double), nx x ny values
 * column-major (first index along x), coloured into a texture cached by the label's ImGui id and drawn over
 * [x0, x1] x [y0, y1] in the current plot; coloured again only when changed, or the array, range, colormap, scale
 * (0 linear, 1 log, 2 symlog) or NaN colour differ; range receives the range applied. fig_field_sweep (end of a frame)
 * releases the entries not drawn for 10 s, fig_field_reset (shutdown) forgets them all. Tests: uploads so far, entries
 * cached, the last colouring's time [ms], a pixel's colour by label. */
int    fig_field_image(const char *label, int label_len, const void *data, int kind, int nx, int ny, double x0,
                       double x1, double y0, double y1, int cmap, int has_vmin, double vmin, int has_vmax, double vmax,
                       int scale, const float *nan_rgba, int changed, double *range);
void   fig_field_sweep(void);
void   fig_field_reset(void);
long long fig_field_uploads(void);
int    fig_field_count(void);
double fig_field_time(void);
int    fig_field_pixel(const char *label, int label_len, int i, int j, float *rgba);

/* The canvas (figure_canvas.cpp, src/lib/figure_canvas.F90). fig_canvas: an invisible button of width x height
 * pixels (<= 0: the space left plus that) taking the three mouse buttons, owning the wheel while hovered, with the
 * texture (nonzero ImTextureID) drawn over it; the event of the frame in *ev: flags 1 or 0, per button (0 left,
 * 1 right, 2 middle); mouse: the pointer from the canvas's top-left [pixels]; drag: the pointer from where the held
 * button was pressed, while held and on its release; delta: its motion this frame while held; wheel and wheel_h:
 * this frame's steps while hovered; origin, size: the canvas on the screen [pixels]. fig_draw: one primitive (kind 1
 * line, 2 rect, 3 circle, 4 polyline, 5 polygon, 6 text, 7 image) of n points (x, y) on a layer (1 the window's draw
 * list, 2 foreground, 3 background, 4 the current plot's, x and y in plot units, clipped to the plot), colour rgba in
 * [0, 1]; filled: a closed polyline, a filled rect, circle or polygon; -1 outside a plot (layer 4). */
typedef struct fig_canvas_event {
   int    hovered, active, clicked[3], double_clicked[3], down[3], released[3], ctrl, shift, alt, super;
   double mouse[2], drag[2], delta[2], wheel, wheel_h, origin[2], size[2];
} fig_canvas_event;
int    fig_canvas(const char *id, int id_len, double width, double height, unsigned long long texture,
                  fig_canvas_event *ev);
int    fig_draw(int kind, int layer, const double *x, const double *y, int n, const double *rgba, double thickness,
                double radius, int filled, const char *text, int text_len, unsigned long long texture);
void   fig_cursor_screen_pos(double *x, double *y);
int    fig_invisible_button(const char *id, int id_len, double width, double height, int *pressed);
/* Tests: the extent of the vertices drawn so far in an RGBA colour in the current window's draw list (layer 1), the
 * foreground (2) or the background (3) one of its viewport, and their number. */
int    fig_drawn_extent_layer(const float *rgba, int layer, float *rect, int *found, int *vertices);

/* The cimgui/cimplot functions passing structs by value are wrapped in figure_glue_generated.cpp (generated). */

/* A program's own fallback font (TTF or OTF file), merged into every text font after the bundled ones (called
 * inside a frame: from the next one). */
int    fig_add_fallback_font(const char *path, int path_len);
/* One glyph of a font (test_glyph): the name of the source that has it (empty: none, the fallback glyph is drawn),
 * the pixels of its bitmap that are not empty, its advance and height [pixels], a checksum of its bitmap. In a frame. */
int    fig_test_glyph(const char *text, int text_len, const char *font, int font_len, char *source, int source_cap,
                      int *source_len, long long *pixels, double *width, double *height, long long *checksum);
/* Seconds since the first call of fig_time, on the system's monotonic clock; any thread, any time. */
double fig_time(void);

/* Application layer (figure_app.cpp, figure_app.F90): see the comment at the top of figure_app.cpp.
 * Window registry: fig_window_add registers a window by its ig_begin name (visible, closable, listed in the View menu,
 * remembered by the preferences: 0 or 1 each); fig_window_open_flag gives ig_begin the bool* of a registered closable
 * window (NULL otherwise), which its close button clears; fig_view_menu draws the View menu (label empty: "View")
 * inside a menu bar: the windows, the layouts, "Reset layout". Layouts: names, with the registered windows each shows
 * (newline-separated; has_windows 0: it changes none); fig_layout_current copies the current one's name (returns its
 * length). Preferences: fig_prefs_open (file empty: SDL_GetPrefPath("", name)/preferences.ini; in headless mode none)
 * reads the file; values are text; fig_pref_get: found 0 or 1, the value's length in len, copied up to buf_len.
 * fig_message_box: answer 0 while open, then the button (from 1) once; buttons newline-separated (buttons_len < 0:
 * "OK"). fig_splitter: a bar at the cursor between two panes of sizes[0], sizes[1] [pixels] (vertical 1: one above
 * the other), changed 1 when dragged; min_size < 0: the frame height. fig_set_size_limits: the window's limits
 * [logical pixels] (0: none), window mode only. */
int    fig_window_add(const char *name, int name_len, int visible, int closable, int in_view_menu, int remember);
int    fig_window_visible(const char *name, int name_len, int *visible);
int    fig_window_set_visible(const char *name, int name_len, int visible);
void  *fig_window_open_flag(const char *name, int name_len);
int    fig_view_menu(const char *label, int label_len);
int    fig_layout_add(const char *name, int name_len, const char *names, int names_len, int has_windows);
int    fig_layout_switch(const char *name, int name_len);
int    fig_layout_reset(void);
int    fig_layout_current(char *buf, int buf_len);
int    fig_prefs_open(const char *name, int name_len, const char *file, int file_len);
int    fig_prefs_file(char *buf, int buf_len);
int    fig_pref_set(const char *key, int key_len, const char *value, int value_len);
int    fig_pref_get(const char *key, int key_len, char *buf, int buf_len, int *len, int *found);
int    fig_message_box(const char *id, int id_len, const char *title, int title_len, const char *text, int text_len,
                       const char *buttons, int buttons_len, int *answer);
int    fig_splitter(const char *id, int id_len, int vertical, double *sizes, double min_size, int *changed);
int    fig_set_size_limits(int min_w, int min_h, int max_w, int max_h);
/* Internal: figure_native.cpp calls the layer at each frame's start (before NewFrame), to draw (fig_end_frame, after
 * the file browser), at a dock space's layout (1: lay it out again), when a style is set or a theme file loaded, and
 * first at shutdown; the layer reads the mode (0 none, 1 window, 2 headless, 3 remote), the SDL window, whether a
 * capture runs, and queues a layout's text to apply before the next frame. */
void   fig_app_frame_begin(void);
void   fig_app_draw(void);
int    fig_app_layout_rebuild(unsigned int id);
void   fig_app_style_parts(const char *name, int name_len, const char *look, int look_len, const char *palette,
                           int palette_len, const char *auto_dark, int auto_dark_len, const char *auto_light,
                           int auto_light_len, const char *lines, int lines_len);
void   fig_app_style_forget(void);
void   fig_app_shutdown(void);
/* The Fortran path's application layer (szaghi/figure#15 G3, src/paths/fortran/app/, registered before fig_init*):
 * the six internal calls above go to these hooks instead of figure_app.cpp's own state; NULL (the current path)
 * restores them. */
void   fig_set_app_hooks(void (*frame_begin)(void), void (*draw)(void), int (*layout_rebuild)(unsigned int id),
                         void (*style_parts)(const char *, int, const char *, int, const char *, int, const char *, int,
                                             const char *, int, const char *, int),
                         void (*style_forget)(void), void (*shutdown)(void));
int    fig_mode(void);
void  *fig_window_handle(void);
int    fig_capture_on(void);
void   fig_layout_text(const char *text, long long len);

/* The code editor and the text diff (figure_editor.cpp, ImGuiColorTextEdit): editors by handle (from 1); lines and
 * columns from 1 (columns count characters); a language as figure_editor.F90's packed definition (empty: plain text).
 * fig_editor_string: what 0 the text, 1 the word at the cursor, 2 the selected text, 3 the completions offered (LF
 * between them); returns the length, copies up to n bytes. fig_editor_option: 0 read-only, 1 line numbers, 2 tab size,
 * 3 whitespace shown, 4 the current line highlighted (set 1 writes value, then value is read back). */
int       fig_editor_create(int *handle);
void      fig_editor_destroy(int handle);
int       fig_editor_language(int handle, const char *packed, int packed_len);
int       fig_editor_set_text(int handle, const char *text, long long len);
long long fig_editor_string(int handle, int what, char *buf, long long n);
int       fig_editor_draw(int handle, const char *id, int id_len, double width, double height, int *changed);
int       fig_editor_mark(int handle, int line, int severity, const char *message, int message_len);
int       fig_editor_clear_marks(int handle);
long long fig_editor_mark_of(int handle, int line, int *severity, char *buf, long long n);
int       fig_editor_goto(int handle, int line, int column, int focus);
int       fig_editor_find(int handle, const char *text, int len, int case_sensitive, int whole_word, int *found);
int       fig_editor_replace(int handle, const char *what, int what_len, const char *with, int with_len,
                             int case_sensitive, int whole_word, int *count);
int       fig_editor_cursor(int handle, int *line, int *column);
int       fig_editor_selection(int handle, int *pos, int *has);
int       fig_editor_select(int handle, int l0, int c0, int l1, int c1);
int       fig_editor_insert(int handle, const char *text, long long len);
int       fig_editor_completions(int handle, const char *words, long long len);
int       fig_editor_completing(int handle, int *active);
int       fig_editor_option(int handle, int option, int set, int *value);
int       fig_editor_undo(int handle, int redo, int *done);
int       fig_editor_info(int handle, int *lines, int *can_undo, int *can_redo);
int       fig_editor_focus(int handle);
int       fig_editor_line_rect(int handle, int line, float *rect, int *visible);
int       fig_code_diff(const char *id, int id_len, const char *left, long long left_len, const char *right,
                        long long right_len, const char *packed, int packed_len, int side_by_side, double width,
                        double height);
int       fig_code_diff_lines(const char *left, long long left_len, const char *right, long long right_len,
                              int *added, int *n_added, int *removed, int *n_removed, int cap);

/* Markdown (figure_markdown.cpp, imgui_rich_md): fig_markdown draws a text at the cursor, clicked 1 on the frame a link
 * of it was clicked (its URL from fig_markdown_link: returns the length, copies up to n bytes); views (documents: a
 * scroll area, a table of contents, a search) by handle (from 1), their text kept here; fig_markdown_view_find and
 * fig_markdown_view_scroll_to (a heading's text, or its slug after '#') act at the view's next draw; info: the matches
 * of the search and the current one (from 0; -1 none) at its last draw. fig_markdown_shutdown: the context, its fonts
 * and images released (fig_shutdown). */
int       fig_markdown(const char *text, long long len, int *clicked);
long long fig_markdown_link(char *buf, long long n);
int       fig_markdown_view_create(int *handle, int toc, int search);
void      fig_markdown_view_destroy(int handle);
int       fig_markdown_view_set_text(int handle, const char *text, long long len);
int       fig_markdown_view_load(int handle, const char *path, int len);
long long fig_markdown_view_text(int handle, char *buf, long long n);
int       fig_markdown_view_find(int handle, const char *text, int len);
int       fig_markdown_view_scroll_to(int handle, const char *heading, int len);
int       fig_markdown_view_info(int handle, int *matches, int *current);
int       fig_markdown_view_draw(int handle, const char *id, int id_len, double width, double height, int *clicked);
void      fig_markdown_shutdown(void);

#ifdef __cplusplus
}
#endif

#endif
