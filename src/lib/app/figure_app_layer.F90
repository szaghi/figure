!< figure_app_layer, the application layer on the Fortran path, in Fortran.
module figure_app_layer
!< figure_app_layer, the application layer on the Fortran path, in Fortran.
!<
!< The seam of `figure_app`'s window registry, layouts, preferences, message boxes and size limits, and of
!< `figure_imgui`'s `ig_begin` (a registered window's visibility flag) and `ig_splitter` (szaghi/figure#15 §2, G3): the
!< same names, arguments, statuses and messages as v0.9.0's src/paths/imgui/app/ (native/figure_app.cpp), here in Fortran over
!< figure_core_app (menus, a modal, the splitter, Dear ImGui's settings text) and SDL3's C API (the preferences file,
!< the window's geometry and size limits). The preferences file is the same bytes. The hub (still C++) reaches this
!< layer through the hooks `ap_attach` registers (`fig_set_app_hooks`, before `fig_init*`): the frame's begin (the
!< periodic save), the boxes drawn, a dock space's rebuild, the style kept and forgotten, the shutdown; the native
!< layer's own state then stays idle; the Fortran frame loop (H4) calls `hook_frame_begin`, `hook_draw` and
!< `hook_shutdown` directly. Without the C++ (szaghi/figure#15 G3 H9): `ap_attach` also gives the style engine the
!< style kept and forgotten (figure_style_engine's `style_app_hooks`) and the core the dock rebuild's answer
!< (figure_app_link's `app_link_set_rebuild`); a layout's settings text to apply is left in figure_app_link and applied
!< by `hook_frame_begin`, before the next frame, through the core (figure_core_settings' `core_settings_apply`).
!< Everything runs on the frame loop's thread (the public entry points refuse a task); every procedure is `recursive`
!< all the same, as the rest of the path's seams.
!<
!< The maps of the C++ (`std::map` of text, iterated in byte order) are sorted lists here (`text_map`), in the same
!< order; a registered window is a record allocated alone, so the C bool ig_begin's close button writes stays put.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_f_procpointer, c_funloc, &
                                        c_float, c_funptr, c_int, c_int32_t, c_int64_t, c_loc, &
                                        c_null_char, c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real64

implicit none
private
public :: ap_attach, ap_window_add, ap_window_visible, ap_window_set_visible, ap_window_open_flag, ap_view_menu
public :: ap_layout_add, ap_layout_switch, ap_layout_reset, ap_layout_current, ap_prefs_open, ap_prefs_file
public :: ap_pref_set, ap_pref_get, ap_message_box, ap_splitter, ap_set_size_limits
public :: hook_frame_begin, hook_draw, hook_shutdown


type :: text
   !< A text.
   character(len=:), allocatable :: s !< Its bytes.
endtype text

type :: text_map
   !< Texts by text key, in the keys' byte order (std::map<std::string, std::string>'s).
   type(text), allocatable :: keys(:)   !< Keys, keys(1:n).
   type(text), allocatable :: values(:) !< Their values.
   integer                 :: n = 0     !< Entries.
endtype text_map

type :: window_rec
   !< A registered window.
   character(len=:), allocatable :: name               !< Its name (ig_begin's).
   logical(c_bool), pointer      :: visible => null()  !< Shown: ig_begin's close button writes it (p_open); a
                                                       !< pointer: c_loc of it (nvfortran wants the attribute on it).
   logical                       :: closable = .true.  !< A close button.
   logical                       :: in_menu = .true.   !< In the View menu.
   logical                       :: remember = .true.  !< Its visibility kept in the preferences.
endtype window_rec

type :: window_box
   !< A registered window's record (allocated alone: its flag's address stays put).
   type(window_rec), pointer :: w => null() !< The record.
endtype window_box

type :: layout_rec
   !< A layout.
   character(len=:), allocatable :: name                !< Its name.
   logical                       :: has_windows = .false. !< It says which registered windows it shows.
   type(text), allocatable       :: windows(:)          !< ... those.
endtype layout_rec

type :: style_memo
   !< The style set by app%set_style (its parts).
   character(len=:), allocatable :: name, look, palette, auto_dark, auto_light, lines !< Parts ('' none).
endtype style_memo

type :: geometry_rec
   !< The window's last normal geometry (window mode).
   logical        :: has = .false.       !< Known.
   integer(c_int) :: x = 0_c_int, y = 0_c_int, w = 0_c_int, h = 0_c_int !< Position, size.
   logical        :: maximized = .false. !< Maximized.
endtype geometry_rec

type :: box_rec
   !< A message box.
   character(len=:), allocatable :: id, title, body !< Id, title, text.
   type(text), allocatable       :: buttons(:)      !< Button labels.
   integer                       :: chosen = 0      !< Answered this frame: removed after drawing.
endtype box_rec

interface
   ! ---- the hub (native/figure_native.cpp, native/figure_app.cpp) --------------------------------------------------

   ! ---- SDL3 ---------------------------------------------------------------------------------------------------------
   function SDL_LoadFile(file, datasize) result(data) bind(C, name='SDL_LoadFile')
   !< A whole file (SDL_free it); NULL on failure.
   import :: c_char, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in)  :: file(*)  !< File, NUL-terminated.
   integer(c_size_t),      intent(out) :: datasize !< Its size [bytes].
   type(c_ptr)                         :: data     !< Its bytes.
   endfunction SDL_LoadFile

   function SDL_SaveFile(file, data, datasize) result(ok) bind(C, name='SDL_SaveFile')
   !< Write a whole file.
   import :: c_bool, c_char, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: file(*)  !< File, NUL-terminated.
   character(kind=c_char), intent(in) :: data(*)  !< Bytes.
   integer(c_size_t),      value      :: datasize !< Their count.
   logical(c_bool)                    :: ok       !< Success.
   endfunction SDL_SaveFile

   function SDL_RenamePath(oldpath, newpath) result(ok) bind(C, name='SDL_RenamePath')
   !< Rename a file (replacing the target).
   import :: c_bool, c_char
   implicit none
   character(kind=c_char), intent(in) :: oldpath(*) !< From, NUL-terminated.
   character(kind=c_char), intent(in) :: newpath(*) !< To, NUL-terminated.
   logical(c_bool)                    :: ok         !< Success.
   endfunction SDL_RenamePath

   function SDL_GetPrefPath(org, app) result(path) bind(C, name='SDL_GetPrefPath')
   !< The user's preferences folder of an application, made if missing (SDL_free it).
   import :: c_char, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: org(*) !< Organization, NUL-terminated.
   character(kind=c_char), intent(in) :: app(*) !< Application, NUL-terminated.
   type(c_ptr)                        :: path   !< Its path, with a trailing separator.
   endfunction SDL_GetPrefPath

   function SDL_GetWindowFlags(window) result(flags) bind(C, name='SDL_GetWindowFlags')
   !< A window's flags (SDL_WindowFlags, 64 bits).
   import :: c_int64_t, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   integer(c_int64_t) :: flags  !< Flags.
   endfunction SDL_GetWindowFlags

   function SDL_GetWindowPosition(window, x, y) result(ok) bind(C, name='SDL_GetWindowPosition')
   !< A window's position.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr), value          :: window !< SDL_Window*.
   integer(c_int), intent(out) :: x, y   !< Position.
   logical(c_bool)             :: ok     !< Success.
   endfunction SDL_GetWindowPosition

   function SDL_GetWindowSize(window, w, h) result(ok) bind(C, name='SDL_GetWindowSize')
   !< A window's size.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr), value          :: window !< SDL_Window*.
   integer(c_int), intent(out) :: w, h   !< Size.
   logical(c_bool)             :: ok     !< Success.
   endfunction SDL_GetWindowSize

   function SDL_SetWindowSize(window, w, h) result(ok) bind(C, name='SDL_SetWindowSize')
   !< A window's size set.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr), value    :: window !< SDL_Window*.
   integer(c_int), value :: w, h   !< Size.
   logical(c_bool)       :: ok     !< Success.
   endfunction SDL_SetWindowSize

   function SDL_SetWindowPosition(window, x, y) result(ok) bind(C, name='SDL_SetWindowPosition')
   !< A window's position set.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr), value    :: window !< SDL_Window*.
   integer(c_int), value :: x, y   !< Position.
   logical(c_bool)       :: ok     !< Success.
   endfunction SDL_SetWindowPosition

   function SDL_MaximizeWindow(window) result(ok) bind(C, name='SDL_MaximizeWindow')
   !< A window maximized.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: window !< SDL_Window*.
   logical(c_bool)    :: ok     !< Success.
   endfunction SDL_MaximizeWindow

   function SDL_GetDisplays(count) result(ids) bind(C, name='SDL_GetDisplays')
   !< The displays connected (SDL_DisplayID array, SDL_free it).
   import :: c_int, c_ptr
   implicit none
   integer(c_int), intent(out) :: count !< How many.
   type(c_ptr)                 :: ids   !< Their ids.
   endfunction SDL_GetDisplays

   function SDL_GetDisplayBounds(id, rect) result(ok) bind(C, name='SDL_GetDisplayBounds')
   !< A display's bounds.
   import :: c_bool, c_int, c_int32_t
   implicit none
   integer(c_int32_t), value   :: id      !< SDL_DisplayID.
   integer(c_int), intent(out) :: rect(4) !< SDL_Rect: x, y, w, h.
   logical(c_bool)             :: ok      !< Success.
   endfunction SDL_GetDisplayBounds

   function SDL_SetWindowMinimumSize(window, w, h) result(ok) bind(C, name='SDL_SetWindowMinimumSize')
   !< A window's least size.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr), value    :: window !< SDL_Window*.
   integer(c_int), value :: w, h   !< Size (0: none).
   logical(c_bool)       :: ok     !< Success.
   endfunction SDL_SetWindowMinimumSize

   function SDL_SetWindowMaximumSize(window, w, h) result(ok) bind(C, name='SDL_SetWindowMaximumSize')
   !< A window's greatest size.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr), value    :: window !< SDL_Window*.
   integer(c_int), value :: w, h   !< Size (0: none).
   logical(c_bool)       :: ok     !< Success.
   endfunction SDL_SetWindowMaximumSize

   function SDL_GetLogPriority(category) result(priority) bind(C, name='SDL_GetLogPriority')
   !< The least priority logged in a category.
   import :: c_int
   implicit none
   integer(c_int), value :: category !< Category.
   integer(c_int)        :: priority !< SDL_LogPriority.
   endfunction SDL_GetLogPriority

   subroutine SDL_GetLogOutputFunction(callback, userdata) bind(C, name='SDL_GetLogOutputFunction')
   !< The log's output function (SDL_Log's last step; SDL_Log itself is variadic).
   import :: c_funptr, c_ptr
   implicit none
   type(c_funptr), intent(out) :: callback !< `void (*)(void*, int, SDL_LogPriority, const char*)`.
   type(c_ptr),    intent(out) :: userdata !< Its user data.
   endsubroutine SDL_GetLogOutputFunction
endinterface

abstract interface
   subroutine log_output(userdata, category, priority, message) bind(C)
   !< SDL_LogOutputFunction.
   import :: c_char, c_int, c_ptr
   implicit none
   type(c_ptr),            value      :: userdata   !< User data.
   integer(c_int),         value      :: category   !< Category.
   integer(c_int),         value      :: priority   !< Priority.
   character(kind=c_char), intent(in) :: message(*) !< Message, NUL-terminated.
   endsubroutine log_output
endinterface

! The layer's state (fig_init* to fig_shutdown; the frame loop's thread).
type(window_box), allocatable :: windows(:)        !< Registered windows, windows(1:nw), in the order added.
character(len=:), allocatable :: wanted            !< The current layout of the preferences, until it is added.
character(len=:), allocatable :: prefs_name        !< The program's name.
character(len=:), allocatable :: prefs_path        !< The file ('' : memory only).
character(len=:), allocatable :: last_written      !< The text last written (or read).

interface
   module recursive subroutine ap_attach(force)
   !< The layer attached to the hub (`fig_set_app_hooks`): once, or again with `force` (after the hooks were set to
   !< NULL, as figure_test_app_paths does to run the C++ layer).
   logical, intent(in), optional :: force !< Register even if done before.
   endsubroutine ap_attach

   module recursive function ap_window_add(name, visible, closable, in_menu, remember) result(status)
   !< A window registered.
   character(len=*), intent(in) :: name     !< Window name.
   logical,          intent(in) :: visible  !< Shown at the first run.
   logical,          intent(in) :: closable !< A close button.
   logical,          intent(in) :: in_menu  !< Listed in the View menu.
   logical,          intent(in) :: remember !< Its visibility kept in the preferences.
   integer(c_int)               :: status   !< Status.
   endfunction ap_window_add

   module recursive function ap_window_visible(name, visible) result(status)
   !< A registered window's visibility.
   character(len=*), intent(in)  :: name    !< Window name.
   logical,          intent(out) :: visible !< Shown.
   integer(c_int)                :: status  !< Status.
   endfunction ap_window_visible

   module recursive function ap_window_set_visible(name, visible) result(status)
   !< A registered window shown or hidden.
   character(len=*), intent(in) :: name    !< Window name.
   logical,          intent(in) :: visible !< Shown.
   integer(c_int)               :: status  !< Status.
   endfunction ap_window_set_visible

   module recursive function ap_window_open_flag(name) result(p)
   !< The C bool of a registered closable window's visibility, for ig_begin's p_open; NULL otherwise.
   character(len=*), intent(in) :: name !< Window name.
   type(c_ptr)                  :: p    !< bool*.
   endfunction ap_window_open_flag

   module recursive function ap_view_menu(label) result(status)
   !< The View menu (label '' : 'View'): a check item per window listed, the layouts, "Reset layout".
   character(len=*), intent(in) :: label  !< Menu label.
   integer(c_int)               :: status !< Status.
   endfunction ap_view_menu

   module recursive function ap_layout_add(name, names, has_windows) result(status)
   !< A layout declared: `names` the windows it shows, newline-separated.
   character(len=*), intent(in) :: name        !< Layout name.
   character(len=*), intent(in) :: names       !< Window names.
   logical,          intent(in) :: has_windows !< It says which windows it shows.
   integer(c_int)               :: status      !< Status.
   endfunction ap_layout_add

   module recursive function ap_layout_switch(name) result(status)
   !< A layout made current: the arrangement of the one left kept; the new one's arrangement given back, or the dock
   !< spaces laid out again.
   character(len=*), intent(in) :: name   !< Layout name.
   integer(c_int)               :: status !< Status.
   endfunction ap_layout_switch

   module recursive function ap_layout_reset() result(status)
   !< The current layout laid out again: its arrangement forgotten, its windows shown again.
   integer(c_int) :: status !< Status.
   endfunction ap_layout_reset

   module recursive function ap_layout_current() result(name)
   !< The current layout's name ('' none).
   character(len=:), allocatable :: name !< Layout name.
   endfunction ap_layout_current

   module recursive function ap_prefs_open(name, file) result(status)
   !< The preferences opened (file '' : the platform's, none in headless mode): read, the style and the window's
   !< geometry applied, the windows' visibility, the current layout and its arrangement taken.
   character(len=*), intent(in)  :: name   !< The program's name.
   character(len=*), intent(in)  :: file   !< The file.
   integer(c_int)                :: status !< Status.
   endfunction ap_prefs_open

   module recursive function ap_prefs_file() result(path)
   !< The preferences' file ('' none).
   character(len=:), allocatable :: path !< File.
   endfunction ap_prefs_file

   module recursive function ap_pref_set(key, value) result(status)
   !< A preference kept.
   character(len=*), intent(in) :: key    !< Key.
   character(len=*), intent(in) :: value  !< Value.
   integer(c_int)               :: status !< Status.
   endfunction ap_pref_set

   module recursive function ap_pref_get(key, value, found) result(status)
   !< A preference read: `value` '' when not kept.
   character(len=*),              intent(in)  :: key    !< Key.
   character(len=:), allocatable, intent(out) :: value  !< Value.
   logical,                       intent(out) :: found  !< Kept.
   integer(c_int)                             :: status !< Status.
   endfunction ap_pref_get

   module recursive function ap_message_box(id, title, body, buttons, has_buttons, answer) result(status)
   !< A message box shown (or its texts updated), or its answer once given: `buttons` newline-separated; without
   !< `has_buttons`, 'OK'.
   character(len=*), intent(in)  :: id          !< Id.
   character(len=*), intent(in)  :: title       !< Title.
   character(len=*), intent(in)  :: body        !< Text.
   character(len=*), intent(in)  :: buttons     !< Button labels.
   logical,          intent(in)  :: has_buttons !< Labels given.
   integer(c_int),   intent(out) :: answer      !< 0 while open, then the button chosen (from 1).
   integer(c_int)                :: status      !< Status.
   endfunction ap_message_box

   module recursive function ap_splitter(id, vertical, sizes, min_size, changed) result(status)
   !< FIGURE's splitter (figure_core_app's `core_splitter`; min_size < 0: the frame height).
   character(len=*), intent(in)    :: id       !< Id.
   logical,          intent(in)    :: vertical !< The panes one above the other.
   real(real64),     intent(inout) :: sizes(2) !< The panes' sizes [pixels].
   real(real64),     intent(in)    :: min_size !< A pane's least size [pixels].
   logical,          intent(out)   :: changed  !< The sizes changed.
   integer(c_int)                  :: status   !< Status.
   endfunction ap_splitter

   module recursive function ap_set_size_limits(min_w, min_h, max_w, max_h) result(status)
   !< The window's size limits (0: none); nothing in headless and remote modes.
   integer(int32), intent(in) :: min_w, min_h !< Least size [logical pixels].
   integer(int32), intent(in) :: max_w, max_h !< Greatest size [logical pixels].
   integer(c_int)             :: status       !< Status.
   endfunction ap_set_size_limits

   module recursive subroutine hook_frame_begin() bind(C)
   !< A frame's start (before NewFrame): the window's geometry followed; the preferences saved every 30 s of frame time;
   !< then the layout left pending (`layout_pending`) applied, as the hub's `apply_layout` right after this hook.
   endsubroutine hook_frame_begin

   module recursive subroutine hook_draw() bind(C)
   !< The message boxes drawn (fig_end_frame, after the program's windows).
   endsubroutine hook_draw

   module recursive function hook_layout_rebuild(id) result(again) bind(C)
   !< A dock space laid out by ig_dock_layout_begin (implementation A's, through the hub): `layout_rebuild_answer`.
   integer(c_int), value :: id    !< Its dock id (ImGuiID's bits).
   integer(c_int)        :: again !< 1: lay it out again.
   endfunction hook_layout_rebuild

   module recursive subroutine hook_style_parts(name, name_len, look, look_len, palette, palette_len, auto_dark, &
                                         auto_dark_len, auto_light, auto_light_len, lines, lines_len) bind(C)
   !< The style set by parts (a name sets every part; an empty part is kept).
   character(kind=c_char), intent(in) :: name(*)        !< Style name.
   integer(c_int), value              :: name_len       !< Its length.
   character(kind=c_char), intent(in) :: look(*)        !< Look.
   integer(c_int), value              :: look_len       !< Its length.
   character(kind=c_char), intent(in) :: palette(*)     !< Palette.
   integer(c_int), value              :: palette_len    !< Its length.
   character(kind=c_char), intent(in) :: auto_dark(*)   !< Palette on a dark system.
   integer(c_int), value              :: auto_dark_len  !< Its length.
   character(kind=c_char), intent(in) :: auto_light(*)  !< Palette on a light system.
   integer(c_int), value              :: auto_light_len !< Its length.
   character(kind=c_char), intent(in) :: lines(*)       !< Line palette.
   integer(c_int), value              :: lines_len      !< Its length.
   endsubroutine hook_style_parts

   module recursive subroutine hook_style_forget() bind(C)
   !< The style forgotten (a theme file loaded).
   endsubroutine hook_style_forget

   module recursive subroutine hook_shutdown() bind(C)
   !< fig_shutdown: the preferences saved, then everything forgotten.
   endsubroutine hook_shutdown
endinterface
endmodule figure_app_layer
