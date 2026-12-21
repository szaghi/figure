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
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_style_engine, only : style_app_hooks, style_set_parts
use figure_app_link, only : app_layout_rebuild_fn, app_link_layout_set, app_link_layout_take, app_link_set_rebuild
use figure_core_settings, only : core_settings_apply
use figure_hub_state, only : hub_capture_on, hub_frames_at_least, hub_mode, hub_request_frames, hub_window_handle
use figure_core_app, only : core_app_begin_menu, core_app_begin_popup_modal, core_app_button, &
                            core_app_close_current_popup, core_app_cursor_pos_x, core_app_end_menu, &
                            core_app_end_popup, core_app_font_size, core_app_frame_padding_x, core_app_has_context, &
                            core_app_id, core_app_ini_text, core_app_key_pressed, core_app_menu_check, &
                            core_app_menu_item, core_app_next_window_pos, core_app_open_popup, &
                            core_app_pop_text_wrap_pos, core_app_popup_open, core_app_push_text_wrap_pos, &
                            core_app_root_popup, core_app_same_line, core_app_separator, core_app_spacing, &
                            core_app_text, core_app_text_width, core_app_time, core_app_window_appearing, &
                            core_app_window_focused, core_app_work_rect, core_splitter
use figure_core, only : core_any_item_active
use figure_cimgui_enums, only : ImGuiCond_Appearing, ImGuiFocusedFlags_RootAndChildWindows, ImGuiKey_Enter, &
                                ImGuiKey_Escape, ImGuiKey_KeypadEnter, ImGuiWindowFlags_AlwaysAutoResize,     &
                                ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoSavedSettings
use figure_os_sdl, only : SDL_free, SDL_RemovePath, os_cstr, os_fail, os_from_c, os_sdl_error
use figure_core_refloop, only : ref_set_app_hooks

implicit none
private
public :: ap_attach, ap_window_add, ap_window_visible, ap_window_set_visible, ap_window_open_flag, ap_view_menu
public :: ap_layout_add, ap_layout_switch, ap_layout_reset, ap_layout_current, ap_prefs_open, ap_prefs_file
public :: ap_pref_set, ap_pref_get, ap_message_box, ap_splitter, ap_set_size_limits
public :: hook_frame_begin, hook_draw, hook_shutdown

real(real64), parameter :: SAVE_PERIOD = 30.0_real64 !< Seconds of frame time between two saves (when changed).
integer(c_int64_t), parameter :: SDL_WINDOW_FULLSCREEN = int(z'1', c_int64_t)  !< SDL_WINDOW_FULLSCREEN.
integer(c_int64_t), parameter :: SDL_WINDOW_MINIMIZED = int(z'40', c_int64_t)  !< SDL_WINDOW_MINIMIZED.
integer(c_int64_t), parameter :: SDL_WINDOW_MAXIMIZED = int(z'80', c_int64_t)  !< SDL_WINDOW_MAXIMIZED.
integer(c_int), parameter :: SDL_LOG_CATEGORY_APPLICATION = 0_c_int !< SDL_LOG_CATEGORY_APPLICATION.
integer(c_int), parameter :: SDL_LOG_PRIORITY_INFO = 4_c_int        !< SDL_LOG_PRIORITY_INFO.
character(len=1), parameter :: BS = achar(92) !< A backslash (no backslash literal: nvfortran reads it as an escape).
character(len=*), parameter :: FOLDER_CHARS = &
   'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 ._-' !< A folder name's characters.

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
integer                       :: nw = 0            !< Their count.
type(text_map)                :: saved_visible     !< From the preferences: name -> '1' shown, '0' hidden.
type(layout_rec), allocatable :: layouts(:)        !< Layouts, layouts(1:nl).
integer                       :: nl = 0            !< Their count.
integer                       :: current = 0       !< The current layout (0: none added).
character(len=:), allocatable :: wanted            !< The current layout of the preferences, until it is added.
type(text_map)                :: arrangements      !< A layout's settings text, by layout name.
integer(int64), allocatable   :: dock_roots(:)     !< The dock spaces laid out (ids), dock_roots(1:nd).
integer                       :: nd = 0            !< Their count.
integer(int64), allocatable   :: rebuild(:)        !< ... to lay out again, rebuild(1:nr).
integer                       :: nr = 0            !< Their count.
type(style_memo)              :: style             !< The style kept.
logical                       :: prefs_open = .false. !< open_prefs was called.
character(len=:), allocatable :: prefs_name        !< The program's name.
character(len=:), allocatable :: prefs_path        !< The file ('' : memory only).
type(text_map)                :: prefs             !< Key -> value.
type(geometry_rec)            :: geometry          !< The window's last normal geometry.
real(real64)                  :: last_save = 0.0_real64 !< GetTime of the last save (or check).
character(len=:), allocatable :: last_written      !< The text last written (or read).
type(box_rec), allocatable    :: boxes(:)          !< Open boxes, oldest first, boxes(1:nb).
integer                       :: nb = 0            !< Their count.
type(text_map)                :: answers           !< Box id -> the button chosen, until read.
logical                       :: warned = .false.  !< A save's failure printed (once per run, as the C++'s static).
logical                       :: attached = .false. !< The hub's hooks registered.

contains
   ! ---- the seam -----------------------------------------------------------------------------------------------------
   recursive subroutine ap_attach(force)
   !< The layer attached to the hub (`fig_set_app_hooks`): once, or again with `force` (after the hooks were set to
   !< NULL, as figure_test_app_paths does to run the C++ layer).
   logical, intent(in), optional :: force !< Register even if done before.
   logical                       :: again !< Register.
   procedure(app_layout_rebuild_fn), pointer :: answer !< The dock rebuild's answer.

   call ensure_state()
   again = .not. attached
   if (present(force)) again = again .or. force
   if (.not. again) return
   call ref_set_app_hooks(c_funloc(hook_frame_begin), c_funloc(hook_draw), c_funloc(hook_layout_rebuild), &
                          c_funloc(hook_style_parts), c_funloc(hook_style_forget), c_funloc(hook_shutdown))
   call style_app_hooks(style_kept, style_forgotten)
   answer => layout_rebuild_answer
   call app_link_set_rebuild(answer)
   attached = .true.
   endsubroutine ap_attach

   recursive function ap_window_add(name, visible, closable, in_menu, remember) result(status)
   !< A window registered.
   character(len=*), intent(in) :: name     !< Window name.
   logical,          intent(in) :: visible  !< Shown at the first run.
   logical,          intent(in) :: closable !< A close button.
   logical,          intent(in) :: in_menu  !< Listed in the View menu.
   logical,          intent(in) :: remember !< Its visibility kept in the preferences.
   integer(c_int)               :: status   !< Status.
   type(window_box), allocatable :: more(:) !< A larger list.
   integer                       :: k       !< Saved entry.

   call ensure_state()
   if (.not. initialized()) then
      status = os_fail(FIG_ERR_STATE, 'app%add_window: figure is not initialized')
      return
   endif
   if (len(name) == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'app%add_window: the name is empty')
      return
   endif
   if (find_window(name) > 0) then
      status = os_fail(FIG_ERR_ARGUMENT, "app%add_window: '"//name//"' is added already")
      return
   endif
   if (.not. allocated(windows)) allocate(windows(16))
   if (nw >= size(windows)) then
      allocate(more(2 * size(windows)))
      more(1:nw) = windows(1:nw)
      if (allocated(windows)) deallocate(windows) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(more, windows)
   endif
   nw = nw + 1
   allocate(windows(nw)%w)
   allocate(windows(nw)%w%visible)
   windows(nw)%w%name = name
   windows(nw)%w%visible = logical(visible, c_bool)
   windows(nw)%w%closable = closable
   windows(nw)%w%in_menu = in_menu
   windows(nw)%w%remember = remember
   k = map_find(saved_visible, name)
   if (remember .and. k > 0) windows(nw)%w%visible = logical(saved_visible%values(k)%s == '1', c_bool)
   status = FIG_OK
   endfunction ap_window_add

   recursive function ap_window_visible(name, visible) result(status)
   !< A registered window's visibility.
   character(len=*), intent(in)  :: name    !< Window name.
   logical,          intent(out) :: visible !< Shown.
   integer(c_int)                :: status  !< Status.
   integer                       :: k       !< Window.

   visible = .false.
   k = find_window(name)
   if (k == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, "app%window_visible: no window '"//name//"' was added")
      return
   endif
   visible = logical(windows(k)%w%visible)
   status = FIG_OK
   endfunction ap_window_visible

   recursive function ap_window_set_visible(name, visible) result(status)
   !< A registered window shown or hidden.
   character(len=*), intent(in) :: name    !< Window name.
   logical,          intent(in) :: visible !< Shown.
   integer(c_int)               :: status  !< Status.
   integer                      :: k       !< Window.

   k = find_window(name)
   if (k == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, "app%set_window_visible: no window '"//name//"' was added")
      return
   endif
   windows(k)%w%visible = logical(visible, c_bool)
   call hub_request_frames(3_c_int)
   status = FIG_OK
   endfunction ap_window_set_visible

   recursive function ap_window_open_flag(name) result(p)
   !< The C bool of a registered closable window's visibility, for ig_begin's p_open; NULL otherwise.
   character(len=*), intent(in) :: name !< Window name.
   type(c_ptr)                  :: p    !< bool*.
   integer                      :: k    !< Window.

   p = c_null_ptr
   if (nw == 0) return ! the common case: no registry, no lookup
   k = find_window(name)
   if (k == 0) return
   if (windows(k)%w%closable) p = c_loc(windows(k)%w%visible)
   endfunction ap_window_open_flag

   recursive function ap_view_menu(label) result(status)
   !< The View menu (label '' : 'View'): a check item per window listed, the layouts, "Reset layout".
   character(len=*), intent(in) :: label  !< Menu label.
   integer(c_int)               :: status !< Status.
   logical                      :: any    !< Something listed.
   integer                      :: k      !< Item.

   status = FIG_OK
   if (len(label) > 0) then
      if (.not. core_app_begin_menu(label)) return
   else
      if (.not. core_app_begin_menu('View')) return
   endif
   any = .false.
   do k = 1, nw
      if (.not. windows(k)%w%in_menu) cycle
      if (core_app_menu_check(visible_part(windows(k)%w%name), c_loc(windows(k)%w%visible))) &
         call hub_request_frames(3_c_int)
      any = .true.
   enddo
   if (nl > 0) then
      if (any) call core_app_separator()
      do k = 1, nl
         if (core_app_menu_item(layouts(k)%name, k == current)) status = ap_layout_switch(layouts(k)%name)
      enddo
      status = FIG_OK
      any = .true.
   endif
   if (nl > 0 .or. nd > 0) then
      if (any) call core_app_separator()
      if (core_app_menu_item('Reset layout', .false.)) status = ap_layout_reset()
   endif
   call core_app_end_menu()
   status = FIG_OK
   endfunction ap_view_menu

   recursive function ap_layout_add(name, names, has_windows) result(status)
   !< A layout declared: `names` the windows it shows, newline-separated.
   character(len=*), intent(in) :: name        !< Layout name.
   character(len=*), intent(in) :: names       !< Window names.
   logical,          intent(in) :: has_windows !< It says which windows it shows.
   integer(c_int)               :: status      !< Status.
   type(layout_rec), allocatable :: more(:)    !< A larger list.
   integer                       :: k          !< Layout.

   call ensure_state()
   if (.not. initialized()) then
      status = os_fail(FIG_ERR_STATE, 'app%add_layout: figure is not initialized')
      return
   endif
   if (len(name) == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'app%add_layout: the name is empty')
      return
   endif
   do k = 1, nl
      if (same(layouts(k)%name, name)) then
         status = os_fail(FIG_ERR_ARGUMENT, "app%add_layout: '"//name//"' is added already")
         return
      endif
   enddo
   if (.not. allocated(layouts)) allocate(layouts(8))
   if (nl >= size(layouts)) then
      allocate(more(2 * size(layouts)))
      more(1:nl) = layouts(1:nl)
      if (allocated(layouts)) deallocate(layouts) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(more, layouts)
   endif
   nl = nl + 1
   layouts(nl)%name = name
   layouts(nl)%has_windows = has_windows
   if (has_windows) then
      call split_lines(names, layouts(nl)%windows)
   else
      allocate(layouts(nl)%windows(0))
   endif
   if (current == 0 .or. same(name, wanted)) current = nl ! the first, or the user's
   status = FIG_OK
   endfunction ap_layout_add

   recursive function ap_layout_switch(name) result(status)
   !< A layout made current: the arrangement of the one left kept; the new one's arrangement given back, or the dock
   !< spaces laid out again.
   character(len=*), intent(in) :: name   !< Layout name.
   integer(c_int)               :: status !< Status.
   integer                      :: k, i   !< Layout.

   k = 0
   do i = 1, nl
      if (same(layouts(i)%name, name)) k = i
   enddo
   if (k == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, "app%switch_layout: no layout '"//name//"' was added")
      return
   endif
   status = FIG_OK
   if (k == current) return
   if (core_app_has_context() .and. nr == 0) call map_set(arrangements, current_name(), core_app_ini_text())
   current = k
   wanted = ''
   call apply_layout_windows(k)
   i = map_find(arrangements, name)
   if (i > 0) then
      if (len(arrangements%values(i)%s) > 0) then
         nr = 0
         call layout_pending(arrangements%values(i)%s)
         return
      endif
   endif
   call rebuild_all()
   endfunction ap_layout_switch

   recursive function ap_layout_reset() result(status)
   !< The current layout laid out again: its arrangement forgotten, its windows shown again.
   integer(c_int) :: status !< Status.

   call map_erase(arrangements, current_name())
   if (current > 0) call apply_layout_windows(current)
   call rebuild_all()
   status = FIG_OK
   endfunction ap_layout_reset

   recursive function ap_layout_current() result(name)
   !< The current layout's name ('' none).
   character(len=:), allocatable :: name !< Layout name.

   name = current_name()
   endfunction ap_layout_current

   recursive function ap_prefs_open(name, file) result(status)
   !< The preferences opened (file '' : the platform's, none in headless mode): read, the style and the window's
   !< geometry applied, the windows' visibility, the current layout and its arrangement taken.
   character(len=*), intent(in)  :: name   !< The program's name.
   character(len=*), intent(in)  :: file   !< The file.
   integer(c_int)                :: status !< Status.
   type(text_map)                :: kept   !< The run's own preferences, set before.
   type(style_memo)              :: s      !< The style read.
   integer                       :: k, i   !< Counters.

   call ensure_state()
   if (.not. initialized()) then
      status = os_fail(FIG_ERR_STATE, 'app%open_prefs: figure is not initialized')
      return
   endif
   if (prefs_open) then
      if (len(prefs_path) == 0) then
         status = os_fail(FIG_ERR_STATE, 'app%open_prefs: the preferences are open already (in memory)')
      else
         status = os_fail(FIG_ERR_STATE, 'app%open_prefs: the preferences are open already ('//prefs_path//')')
      endif
      return
   endif
   if (len(name) == 0 .or. verify(name, FOLDER_CHARS) > 0) then
      status = folder_refused(name)
      return
   endif
   if (name(1:1) == '.') then
      status = folder_refused(name)
      return
   endif
   prefs_name = name
   if (len(file) > 0) then
      prefs_path = file
   elseif (hub_mode() /= 2_c_int) then ! headless: memory only, unless a file is named
      prefs_path = default_path(name)
   endif
   if (hub_capture_on()) prefs_path = '' ! a recording reads nothing of the user's
   prefs_open = .true.
   kept = prefs ! the run's own, set before the file was opened, win
   if (len(prefs_path) > 0) then
      if (read_prefs(prefs_path)) then
         do k = 1, kept%n
            call map_set(prefs, kept%keys(k)%s, kept%values(k)%s)
         enddo
         if (style_any(style)) then ! a style FIGURE no longer knows is skipped
            s = style
            if (style_set_parts(s%name, s%look, s%palette, s%auto_dark, s%auto_light, s%lines) /= FIG_OK) then
               call style_clear(style)
            else
               style = s
            endif
         endif
         call restore_geometry()
         do k = 1, nw
            i = map_find(saved_visible, windows(k)%w%name)
            if (windows(k)%w%remember .and. i > 0) windows(k)%w%visible = logical(saved_visible%values(i)%s == '1', &
                                                                                  c_bool)
         enddo
         do k = 1, nl
            if (same(layouts(k)%name, wanted)) current = k
         enddo
         if (len(wanted) == 0) then
            i = map_find(arrangements, current_name())
         else
            i = map_find(arrangements, wanted)
         endif
         if (i > 0) then
            if (len(arrangements%values(i)%s) > 0) then
               call layout_pending(arrangements%values(i)%s)
               ! live from now on (the key as a copy: the erase moves the keys)
               call map_erase(arrangements, (arrangements%keys(i)%s))
            endif
         endif
      endif
   endif
   if (core_app_has_context()) then
      last_save = core_app_time()
   else
      last_save = 0.0_real64
   endif
   status = FIG_OK
   endfunction ap_prefs_open

   recursive function ap_prefs_file() result(path)
   !< The preferences' file ('' none).
   character(len=:), allocatable :: path !< File.

   call ensure_state()
   path = prefs_path
   endfunction ap_prefs_file

   recursive function ap_pref_set(key, value) result(status)
   !< A preference kept.
   character(len=*), intent(in) :: key    !< Key.
   character(len=*), intent(in) :: value  !< Value.
   integer(c_int)               :: status !< Status.

   call ensure_state()
   if (.not. initialized()) then
      status = os_fail(FIG_ERR_STATE, 'app%save_pref: figure is not initialized')
      return
   endif
   if (.not. key_ok(key)) then
      status = os_fail(FIG_ERR_ARGUMENT, "app%save_pref: the key '"//key// &
                       "' is empty, has a newline, a blank at an end, or starts with [ # ;")
      return
   endif
   call map_set(prefs, key, value)
   status = FIG_OK
   endfunction ap_pref_set

   recursive function ap_pref_get(key, value, found) result(status)
   !< A preference read: `value` '' when not kept.
   character(len=*),              intent(in)  :: key    !< Key.
   character(len=:), allocatable, intent(out) :: value  !< Value.
   logical,                       intent(out) :: found  !< Kept.
   integer(c_int)                             :: status !< Status.
   integer                                    :: k      !< Entry.

   call ensure_state()
   value = ''
   found = .false.
   if (.not. initialized()) then
      status = os_fail(FIG_ERR_STATE, 'app%load_pref: figure is not initialized')
      return
   endif
   if (.not. key_ok(key)) then
      status = os_fail(FIG_ERR_ARGUMENT, "app%load_pref: the key '"//key// &
                       "' is empty, has a newline, a blank at an end, or starts with [ # ;")
      return
   endif
   status = FIG_OK
   k = map_find(prefs, key)
   if (k == 0) return
   found = .true.
   value = prefs%values(k)%s
   endfunction ap_pref_get

   recursive function ap_message_box(id, title, body, buttons, has_buttons, answer) result(status)
   !< A message box shown (or its texts updated), or its answer once given: `buttons` newline-separated; without
   !< `has_buttons`, 'OK'.
   character(len=*), intent(in)  :: id          !< Id.
   character(len=*), intent(in)  :: title       !< Title.
   character(len=*), intent(in)  :: body        !< Text.
   character(len=*), intent(in)  :: buttons     !< Button labels.
   logical,          intent(in)  :: has_buttons !< Labels given.
   integer(c_int),   intent(out) :: answer      !< 0 while open, then the button chosen (from 1).
   integer(c_int)                :: status      !< Status.
   type(text), allocatable       :: b(:)        !< Labels.
   type(box_rec), allocatable    :: more(:)     !< A larger list.
   integer                       :: k           !< Box.

   call ensure_state()
   answer = 0_c_int
   if (.not. initialized()) then
      status = os_fail(FIG_ERR_STATE, 'app%message_box: figure is not initialized')
      return
   endif
   if (len(id) == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'app%message_box: the id is empty')
      return
   endif
   status = FIG_OK
   k = map_find(answers, id)
   if (k > 0) then
      read(answers%values(k)%s, *) answer
      call map_erase(answers, id)
      return
   endif
   if (has_buttons) then
      call split_lines(buttons, b)
   else
      allocate(b(1))
      b(1)%s = 'OK'
   endif
   if (size(b) == 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'app%message_box: every button label is empty')
      return
   endif
   do k = 1, nb
      if (same(boxes(k)%id, id)) then ! open: the texts may change (a count shown, say)
         boxes(k)%title = title
         boxes(k)%body = body
         boxes(k)%buttons = b
         return
      endif
   enddo
   if (.not. allocated(boxes)) allocate(boxes(4))
   if (nb >= size(boxes)) then
      allocate(more(2 * size(boxes)))
      more(1:nb) = boxes(1:nb)
      if (allocated(boxes)) deallocate(boxes) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(more, boxes)
   endif
   nb = nb + 1
   boxes(nb)%id = id
   boxes(nb)%title = title
   boxes(nb)%body = body
   boxes(nb)%buttons = b
   boxes(nb)%chosen = 0
   call hub_request_frames(3_c_int)
   endfunction ap_message_box

   recursive function ap_splitter(id, vertical, sizes, min_size, changed) result(status)
   !< FIGURE's splitter (figure_core_app's `core_splitter`; min_size < 0: the frame height).
   character(len=*), intent(in)    :: id       !< Id.
   logical,          intent(in)    :: vertical !< The panes one above the other.
   real(real64),     intent(inout) :: sizes(2) !< The panes' sizes [pixels].
   real(real64),     intent(in)    :: min_size !< A pane's least size [pixels].
   logical,          intent(out)   :: changed  !< The sizes changed.
   integer(c_int)                  :: status   !< Status.

   call core_splitter(id, vertical, sizes, min_size, changed)
   status = FIG_OK
   endfunction ap_splitter

   recursive function ap_set_size_limits(min_w, min_h, max_w, max_h) result(status)
   !< The window's size limits (0: none); nothing in headless and remote modes.
   integer(int32), intent(in) :: min_w, min_h !< Least size [logical pixels].
   integer(int32), intent(in) :: max_w, max_h !< Greatest size [logical pixels].
   integer(c_int)             :: status       !< Status.
   type(c_ptr)                :: win          !< SDL_Window*.

   if (.not. initialized()) then
      status = os_fail(FIG_ERR_STATE, 'app%set_size_limits: figure is not initialized')
      return
   endif
   if (min_w < 0 .or. min_h < 0 .or. max_w < 0 .or. max_h < 0) then
      status = os_fail(FIG_ERR_ARGUMENT, 'app%set_size_limits: a negative size')
      return
   endif
   if ((max_w > 0 .and. max_w < min_w) .or. (max_h > 0 .and. max_h < min_h)) then
      status = os_fail(FIG_ERR_ARGUMENT, 'app%set_size_limits: a maximum below its minimum')
      return
   endif
   status = FIG_OK
   if (hub_mode() /= 1_c_int) return ! headless and remote: no window to limit
   win = hub_window_handle()
   if (.not. SDL_SetWindowMinimumSize(win, int(min_w, c_int), int(min_h, c_int))) then
      status = os_fail(FIG_ERR_FAILED, 'app%set_size_limits: '//os_sdl_error())
   elseif (.not. SDL_SetWindowMaximumSize(win, int(max_w, c_int), int(max_h, c_int))) then
      status = os_fail(FIG_ERR_FAILED, 'app%set_size_limits: '//os_sdl_error())
   endif
   endfunction ap_set_size_limits

   ! ---- the hub's hooks ----------------------------------------------------------------------------------------------
   recursive subroutine hook_frame_begin() bind(C)
   !< A frame's start (before NewFrame): the window's geometry followed; the preferences saved every 30 s of frame time;
   !< then the layout left pending (`layout_pending`) applied, as the hub's `apply_layout` right after this hook.
   real(real64)                  :: now      !< GetTime.
   character(len=:), allocatable :: settings !< The pending layout's settings text.

   if (prefs_open) then
      call track_geometry()
      now = core_app_time()
      if (.not. (now - last_save < SAVE_PERIOD)) then
         last_save = now
         call save_prefs()
      endif
   endif
   if (app_link_layout_take(settings)) call core_settings_apply(settings)
   endsubroutine hook_frame_begin

   recursive subroutine layout_pending(settings)
   !< Dear ImGui's settings text of a layout applied before the next frame (by `hook_frame_begin`), three frames asked
   !< (the hub's `fig_layout_text`).
   character(len=*), intent(in) :: settings !< Settings text.

   call app_link_layout_set(settings)
   call hub_frames_at_least(3_c_int)
   endsubroutine layout_pending

   recursive subroutine hook_draw() bind(C)
   !< The message boxes drawn (fig_end_frame, after the program's windows).

   call draw_boxes()
   endsubroutine hook_draw

   recursive function hook_layout_rebuild(id) result(again) bind(C)
   !< A dock space laid out by ig_dock_layout_begin (implementation A's, through the hub): `layout_rebuild_answer`.
   integer(c_int), value :: id    !< Its dock id (ImGuiID's bits).
   integer(c_int)        :: again !< 1: lay it out again.

   again = merge(1_c_int, 0_c_int, layout_rebuild_answer(int(id, int32)))
   endfunction hook_layout_rebuild

   recursive function layout_rebuild_answer(id) result(again)
   !< A dock space laid out by ig_dock_layout_begin: remembered; true when it is to be laid out again.
   integer(int32), intent(in) :: id    !< Its dock id (ImGuiID's bits).
   logical                    :: again !< Lay it out again.
   integer(int64)             :: u     !< The id, unsigned.

   u = iand(int(id, int64), int(z'FFFFFFFF', int64))
   call set_insert(dock_roots, nd, u)
   again = set_erase(rebuild, nr, u)
   endfunction layout_rebuild_answer

   recursive subroutine hook_style_parts(name, name_len, look, look_len, palette, palette_len, auto_dark, &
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

   call style_kept(chars(name, name_len), chars(look, look_len), chars(palette, palette_len), &
                   chars(auto_dark, auto_dark_len), chars(auto_light, auto_light_len), chars(lines, lines_len))
   endsubroutine hook_style_parts

   recursive subroutine hook_style_forget() bind(C)
   !< The style forgotten (a theme file loaded).

   call style_forgotten()
   endsubroutine hook_style_forget

   recursive subroutine style_kept(name, look, palette, auto_dark, auto_light, lines)
   !< The style set by parts, kept for the preferences (a name sets every part; an empty part is kept).
   character(len=*), intent(in) :: name       !< Style name.
   character(len=*), intent(in) :: look       !< Look.
   character(len=*), intent(in) :: palette    !< Palette.
   character(len=*), intent(in) :: auto_dark  !< Palette on a dark system.
   character(len=*), intent(in) :: auto_light !< Palette on a light system.
   character(len=*), intent(in) :: lines      !< Line palette.

   call ensure_state()
   if (len(name) > 0) then
      call style_clear(style)
      style%name = name
   endif
   if (len(look) > 0) style%look = look
   if (len(palette) > 0) style%palette = palette
   if (len(auto_dark) > 0) style%auto_dark = auto_dark
   if (len(auto_light) > 0) style%auto_light = auto_light
   if (len(lines) > 0) style%lines = lines
   endsubroutine style_kept

   recursive subroutine style_forgotten()
   !< The style forgotten by the preferences (a theme file loaded).

   call ensure_state()
   call style_clear(style)
   endsubroutine style_forgotten

   recursive subroutine hook_shutdown() bind(C)
   !< fig_shutdown: the preferences saved, then everything forgotten.
   integer :: k !< Window.

   call ensure_state()
   call save_prefs()
   do k = 1, nw
      deallocate(windows(k)%w%visible)
      deallocate(windows(k)%w)
   enddo
   nw = 0
   call map_clear(saved_visible)
   nl = 0
   if (allocated(layouts)) deallocate(layouts)
   current = 0
   wanted = ''
   call map_clear(arrangements)
   nd = 0
   nr = 0
   call style_clear(style)
   prefs_open = .false.
   prefs_name = ''
   prefs_path = ''
   call map_clear(prefs)
   geometry = geometry_rec()
   last_save = 0.0_real64
   last_written = ''
   nb = 0
   if (allocated(boxes)) deallocate(boxes)
   call map_clear(answers)
   endsubroutine hook_shutdown

   ! ---- window registry and layouts ----------------------------------------------------------------------------------
   recursive function find_window(name) result(k)
   !< A registered window by name (0: none).
   character(len=*), intent(in) :: name !< Name.
   integer                      :: k    !< Window.

   do k = 1, nw
      if (same(windows(k)%w%name, name)) return
   enddo
   k = 0
   endfunction find_window

   pure recursive function visible_part(name) result(s)
   !< The label a menu shows for a window: its name without the ## or ### part.
   character(len=*), intent(in)  :: name !< Name.
   character(len=:), allocatable :: s    !< Label.
   integer                       :: k    !< Where ## starts.

   k = index(name, '##')
   if (k == 0) then
      s = name
   else
      s = name(1:k - 1)
   endif
   endfunction visible_part

   recursive function current_name() result(s)
   !< The current layout's name ('' none).
   character(len=:), allocatable :: s !< Name.

   if (current > 0) then
      s = layouts(current)%name
   else
      s = ''
   endif
   endfunction current_name

   recursive subroutine apply_layout_windows(k)
   !< The windows of a layout that says which it shows: those shown, the other registered ones hidden.
   integer, intent(in) :: k    !< Layout.
   integer             :: i, j !< Counters.
   logical             :: in   !< Listed.

   if (.not. layouts(k)%has_windows) return
   do i = 1, nw
      in = .false.
      do j = 1, size(layouts(k)%windows)
         if (same(layouts(k)%windows(j)%s, windows(i)%w%name)) in = .true.
      enddo
      windows(i)%w%visible = logical(in, c_bool)
   enddo
   endsubroutine apply_layout_windows

   recursive subroutine rebuild_all()
   !< Lay out again every dock space laid out so far.

   if (allocated(rebuild)) deallocate(rebuild)
   if (nd > 0) then
      allocate(rebuild(nd))
      rebuild(1:nd) = dock_roots(1:nd)
   endif
   nr = nd
   call hub_request_frames(3_c_int)
   endsubroutine rebuild_all

   ! ---- preferences --------------------------------------------------------------------------------------------------
   recursive function prefs_text() result(t)
   !< The preferences file's text (native/figure_app.cpp's prefs_text, byte for byte).
   character(len=:), allocatable :: t      !< Text.
   type(text_map)                :: vis    !< The windows' visibility.
   type(text_map)                :: arr    !< The arrangements.
   character(len=:), allocatable :: ini    !< Dear ImGui's settings now.
   character(len=:), allocatable :: line   !< A line of an arrangement.
   integer                       :: k, s, e !< Counters.
   character(len=1), parameter   :: NL = achar(10) !< Newline.

   t = '# Preferences of '//prefs_name// &
       ', kept by FIGURE: written while the program runs and when it ends; edit them with the program'//NL// &
       '# closed. Lines: key = value, with the escapes '//BS//'n '//BS//'t '//BS//BS//' (and '//BS//'= in a key). '// &
       'The [arrangement ...] lines'//NL// &
       "# are Dear ImGui's settings, after '|'."//NL//'[figure]'//NL
   if (len(style%name) > 0) t = t//'style = '//escape(style%name, .false.)//NL
   if (len(style%look) > 0) t = t//'look = '//escape(style%look, .false.)//NL
   if (len(style%palette) > 0) t = t//'palette = '//escape(style%palette, .false.)//NL
   if (len(style%auto_dark) > 0) t = t//'auto_dark = '//escape(style%auto_dark, .false.)//NL
   if (len(style%auto_light) > 0) t = t//'auto_light = '//escape(style%auto_light, .false.)//NL
   if (len(style%lines) > 0) t = t//'lines = '//escape(style%lines, .false.)//NL
   call track_geometry()
   if (geometry%has) then
      t = t//'window = '//itoa(int(geometry%x))//' '//itoa(int(geometry%y))//' '//itoa(int(geometry%w))//' '// &
          itoa(int(geometry%h))//NL
      t = t//'maximized = '//merge('true ', 'false', geometry%maximized)
      t = trim(t)//NL
   endif
   if (current > 0) t = t//'layout = '//escape(current_name(), .false.)//NL
   vis = saved_visible ! the windows of earlier runs not added in this one are kept
   do k = 1, nw
      if (windows(k)%w%remember) then
         call map_set(vis, windows(k)%w%name, merge('1', '0', logical(windows(k)%w%visible)))
      else
         call map_erase(vis, windows(k)%w%name)
      endif
   enddo
   if (vis%n > 0) then
      t = t//NL//'[windows]'//NL
      do k = 1, vis%n
         t = t//escape(vis%keys(k)%s, .true.)//' = '//merge('shown ', 'hidden', vis%values(k)%s == '1')
         t = trim(t)//NL
      enddo
   endif
   if (prefs%n > 0) then
      t = t//NL//'[preferences]'//NL
      do k = 1, prefs%n
         t = t//escape(prefs%keys(k)%s, .true.)//' = '//escape(prefs%values(k)%s, .false.)//NL
      enddo
   endif
   ! the arrangements: the live one under the current layout's name (none while a layout is to be laid out again: the
   ! live one is the layout being left), the others as kept
   arr = arrangements
   if (core_app_has_context() .and. nr == 0) then
      ini = core_app_ini_text()
      if (len(ini) > 0) call map_set(arr, current_name(), ini)
   endif
   do k = 1, arr%n
      if (len(arr%values(k)%s) == 0) cycle
      if (len(arr%keys(k)%s) == 0) then
         t = t//NL//'[arrangement]'//NL
      else
         t = t//NL//'[arrangement '//escape(arr%keys(k)%s, .true.)//']'//NL
      endif
      associate(a => arr%values(k)%s)
         s = 1
         do while (s <= len(a))
            e = index(a(s:), NL)
            if (e == 0) then
               e = len(a) + 1
            else
               e = s + e - 1
            endif
            line = a(s:e - 1)
            if (len(trim_blanks(line)) > 0) t = t//'|'//line//NL
            s = e + 1
         enddo
      endassociate
   enddo
   endfunction prefs_text

   recursive subroutine save_prefs()
   !< Save when the text changed since the last write; a failure printed once per run, not fatal.
   character(len=:), allocatable :: t   !< Text.
   character(len=:), allocatable :: err !< Failure.

   if (.not. prefs_open .or. len(prefs_path) == 0) return
   if (hub_capture_on()) return
   t = prefs_text()
   if (same(t, last_written)) return
   if (write_atomic(prefs_path, t, err)) then
      last_written = t
   elseif (.not. warned) then
      warned = .true.
      call log_info('FIGURE: preferences not saved: '//err)
   endif
   endsubroutine save_prefs

   recursive function write_atomic(path, t, err) result(ok)
   !< Write the text to `<path>.tmp`, then rename it over `<path>`: a crash leaves the old file or the new one.
   character(len=*),              intent(in)  :: path !< File.
   character(len=*),              intent(in)  :: t    !< Text.
   character(len=:), allocatable, intent(out) :: err  !< Failure.
   logical                                    :: ok   !< Written.
   character(len=:), allocatable              :: tmp  !< The temporary file.

   err = ''
   tmp = path//'.tmp'
   ok = SDL_SaveFile(os_cstr(tmp), t, int(len(t), c_size_t))
   if (.not. ok) then
      err = 'cannot write '//tmp//': '//os_sdl_error()
      return
   endif
   ok = SDL_RenamePath(os_cstr(tmp), os_cstr(path))
   if (.not. ok) then
      err = 'cannot rename '//tmp//' to '//path//': '//os_sdl_error()
      if (SDL_RemovePath(os_cstr(tmp))) continue
   endif
   endfunction write_atomic

   recursive function read_prefs(path) result(found)
   !< Read the file: false when it does not exist (nothing read).
   character(len=*), intent(in)  :: path    !< File.
   logical                       :: found   !< Read.
   type(c_ptr)                   :: data    !< Its bytes (SDL's).
   integer(c_size_t)             :: n       !< Their count.
   character(kind=c_char), pointer :: b(:)  !< The same.
   character(len=:), allocatable :: whole   !< The text.
   character(len=:), allocatable :: section !< The section.
   character(len=:), allocatable :: line    !< A line.
   character(len=:), allocatable :: t       !< It trimmed.
   character(len=:), allocatable :: key     !< A key.
   character(len=:), allocatable :: value   !< Its value.
   character(len=:), allocatable :: name    !< An arrangement's layout.
   integer                       :: s, e, i, k !< Counters.
   integer(c_int)                :: g(4)    !< A geometry read.

   found = .false.
   n = 0_c_size_t
   data = SDL_LoadFile(os_cstr(path), n)
   if (.not. c_associated(data)) return
   allocate(character(len=int(n)) :: whole)
   if (n > 0_c_size_t) then
      call c_f_pointer(data, b, [n])
      do i = 1, int(n)
         whole(i:i) = b(i)
      enddo
   endif
   call SDL_free(data)
   found = .true.
   last_written = whole
   section = ''
   key = ''
   value = ''
   call style_clear(style)
   s = 1
   do while (s <= len(whole))
      e = index(whole(s:), achar(10))
      if (e == 0) then
         e = len(whole) + 1
      else
         e = s + e - 1
      endif
      line = whole(s:e - 1)
      s = e + 1
      if (len(line) > 0) then
         if (line(len(line):len(line)) == achar(13)) line = line(1:len(line) - 1)
      endif
      if (starts(section, 'arrangement') .and. len(line) > 0) then
         if (line(1:1) == '|') then
            name = ''
            if (len(section) > 12) then
               if (split_entry(section(13:)//'=', name, value)) continue ! unescaped
            endif
            k = map_find(arrangements, name)
            if (k > 0) then ! (through a copy: x%s = x%s//y of a deferred-length component, nvfortran 26.9)
               t = arrangements%values(k)%s//line(2:)//achar(10)
               call map_set(arrangements, name, t)
            else
               call map_set(arrangements, name, line(2:)//achar(10))
            endif
            cycle
         endif
      endif
      t = trim_blanks(line)
      if (len(t) == 0) cycle
      if (t(1:1) == '#' .or. t(1:1) == ';') cycle
      if (t(1:1) == '[' .and. t(len(t):len(t)) == ']') then
         section = t(2:len(t) - 1)
         cycle
      endif
      if (.not. split_entry(line, key, value)) cycle
      if (same(section, 'figure')) then
         if (same(key, 'style')) then
            style%name = value
         elseif (same(key, 'look')) then
            style%look = value
         elseif (same(key, 'palette')) then
            style%palette = value
         elseif (same(key, 'auto_dark')) then
            style%auto_dark = value
         elseif (same(key, 'auto_light')) then
            style%auto_light = value
         elseif (same(key, 'lines')) then
            style%lines = value
         elseif (same(key, 'layout')) then
            wanted = value
         elseif (same(key, 'maximized')) then
            geometry%maximized = same(trim_blanks(value), 'true')
         elseif (same(key, 'window')) then
            if (scan_ints(value, g)) then
               if (g(3) > 0_c_int .and. g(4) > 0_c_int) &
                  geometry = geometry_rec(.true., g(1), g(2), g(3), g(4), geometry%maximized)
            endif
         endif
      elseif (same(section, 'windows')) then
         t = trim_blanks(value)
         if (same(t, 'shown') .or. same(t, 'hidden')) &
            call map_set(saved_visible, key, merge('1', '0', same(t, 'shown')))
      elseif (same(section, 'preferences')) then
         call map_set(prefs, key, value)
      endif
   enddo
   endfunction read_prefs

   recursive function default_path(name) result(p)
   !< The platform's file of the program's preferences (the folder made if missing; '' when SDL has none).
   character(len=*), intent(in)  :: name !< The program's name.
   character(len=:), allocatable :: p    !< File.
   type(c_ptr)                   :: pref !< SDL's folder.

   pref = SDL_GetPrefPath(c_null_char, os_cstr(name))
   if (.not. c_associated(pref)) then
      p = ''
      return
   endif
   p = os_from_c(pref)//'preferences.ini'
   call SDL_free(pref)
   endfunction default_path

   recursive subroutine track_geometry()
   !< The window's normal geometry, remembered while it is neither maximized nor minimized.
   type(c_ptr)        :: win        !< SDL_Window*.
   integer(c_int64_t) :: f          !< Its flags.
   integer(c_int)     :: x, y, w, h !< Position, size.

   if (hub_mode() /= 1_c_int) return
   win = hub_window_handle()
   if (.not. c_associated(win)) return
   f = SDL_GetWindowFlags(win)
   geometry%maximized = iand(f, SDL_WINDOW_MAXIMIZED) /= 0_c_int64_t
   if (iand(f, ior(SDL_WINDOW_MAXIMIZED, ior(SDL_WINDOW_MINIMIZED, SDL_WINDOW_FULLSCREEN))) /= 0_c_int64_t) return
   x = 0_c_int
   y = 0_c_int
   w = 0_c_int
   h = 0_c_int
   if (.not. SDL_GetWindowPosition(win, x, y)) return
   if (.not. SDL_GetWindowSize(win, w, h)) return
   if (w <= 0_c_int .or. h <= 0_c_int) return
   geometry = geometry_rec(.true., x, y, w, h, .false.)
   endsubroutine track_geometry

   recursive subroutine restore_geometry()
   !< The window's place and size of the last run (window mode): the size, the position when on a display now, then
   !< maximized.
   type(c_ptr)                 :: win        !< SDL_Window*.
   type(c_ptr)                 :: ids        !< Displays.
   integer(c_int32_t), pointer :: id(:)      !< The same.
   integer(c_int)              :: count      !< Their count.
   integer(c_int)              :: r(4)       !< A display's bounds.
   logical                     :: on_display !< The position is on one.
   integer                     :: i          !< Display.

   if (hub_mode() /= 1_c_int .or. .not. geometry%has) return
   win = hub_window_handle()
   if (.not. c_associated(win)) return
   if (SDL_SetWindowSize(win, geometry%w, geometry%h)) continue
   count = 0_c_int
   on_display = .false.
   ids = SDL_GetDisplays(count)
   if (c_associated(ids) .and. count > 0_c_int) then
      call c_f_pointer(ids, id, [count])
      do i = 1, int(count)
         if (on_display) exit
         if (SDL_GetDisplayBounds(id(i), r)) on_display = geometry%x >= r(1) .and. geometry%y >= r(2) .and. &
                                                          geometry%x < r(1) + r(3) .and. geometry%y < r(2) + r(4)
      enddo
   endif
   call SDL_free(ids)
   if (on_display) then
      if (SDL_SetWindowPosition(win, geometry%x, geometry%y)) continue
   endif
   if (geometry%maximized) then
      if (SDL_MaximizeWindow(win)) continue
   endif
   endsubroutine restore_geometry

   recursive subroutine log_info(msg)
   !< SDL_Log(msg): the application category's output function at INFO, when that priority is logged.
   character(len=*), intent(in)       :: msg      !< Message.
   type(c_funptr)                     :: callback !< The output function.
   type(c_ptr)                        :: userdata !< Its data.
   procedure(log_output), pointer     :: out      !< The same.

   if (SDL_GetLogPriority(SDL_LOG_CATEGORY_APPLICATION) > SDL_LOG_PRIORITY_INFO) return
   call SDL_GetLogOutputFunction(callback, userdata)
   if (.not. c_associated(callback)) return
   call c_f_procpointer(callback, out)
   call out(userdata, SDL_LOG_CATEGORY_APPLICATION, SDL_LOG_PRIORITY_INFO, os_cstr(msg))
   endsubroutine log_info

   recursive function folder_refused(name) result(status)
   !< open_prefs' refusal of a name that is not a folder's name.
   character(len=*), intent(in) :: name   !< The name.
   integer(c_int)               :: status !< FIG_ERR_ARGUMENT.

   status = os_fail(FIG_ERR_ARGUMENT, "app%open_prefs: the name '"//name// &
                    "' is a folder's name: letters, digits, blanks and . _ - (not first a .)")
   endfunction folder_refused

   pure recursive function key_ok(k) result(ok)
   !< A key of the preferences: not empty, no newline, no blank at either end, not starting with [ # ;.
   character(len=*), intent(in) :: k  !< Key.
   logical                      :: ok !< Valid.

   ok = len(k) > 0
   if (.not. ok) return
   ok = scan(k, achar(10)//achar(13)) == 0 .and. k(1:1) /= ' ' .and. k(len(k):len(k)) /= ' ' .and. &
        k(1:1) /= '[' .and. k(1:1) /= '#' .and. k(1:1) /= ';'
   endfunction key_ok

   ! ---- message boxes ------------------------------------------------------------------------------------------------
   recursive function box_name(k) result(s)
   !< A box's popup name.
   integer, intent(in)           :: k !< Box.
   character(len=:), allocatable :: s !< Name.

   s = boxes(k)%title//'###figure message box '//boxes(k)%id
   endfunction box_name

   recursive subroutine draw_box(i)
   !< Box i, a modal, then the boxes after it inside it (each modal opened from the one before stacks on it).
   integer, intent(in)           :: i      !< Box.
   character(len=:), allocatable :: name   !< Its popup name.
   real(c_float)                 :: step   !< Its offset.
   real(c_float)                 :: x, y, w, h !< The work area.
   real(c_float)                 :: fs     !< Font size.
   real(c_float)                 :: bw     !< A button's width.
   integer                       :: k      !< Button.

   if (i > nb) return
   name = box_name(i)
   if (.not. core_app_popup_open(name)) then
      call core_app_open_popup(name)
      call hub_request_frames(3_c_int) ! a box sizes itself over its first frames
   endif
   call core_app_work_rect(x, y, w, h)
   step = 2.0_c_float * core_app_font_size() * real(i - 1, c_float) ! each box below and right of the last
   call core_app_next_window_pos(x + 0.5_c_float * w + step, y + 0.5_c_float * h + step, ImGuiCond_Appearing, &
                                 0.5_c_float, 0.5_c_float)
   if (.not. core_app_begin_popup_modal(name, ior(ImGuiWindowFlags_AlwaysAutoResize, &
                                         ior(ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoCollapse)))) return
   fs = core_app_font_size()
   call core_app_push_text_wrap_pos(core_app_cursor_pos_x() + 28.0_c_float * fs)
   call core_app_text(boxes(i)%body)
   call core_app_pop_text_wrap_pos()
   call core_app_spacing()
   do k = 1, size(boxes(i)%buttons)
      if (k > 1) call core_app_same_line()
      bw = core_app_text_width(boxes(i)%buttons(k)%s) + 2.0_c_float * core_app_frame_padding_x()
      if (core_app_button(boxes(i)%buttons(k)%s, max(5.0_c_float * fs, bw), 0.0_c_float)) boxes(i)%chosen = k
   enddo
   ! the top box takes Enter (its first button) and Escape (its last), unless a field of it is being edited; not on the
   ! frame it appears
   if (i == nb .and. boxes(i)%chosen == 0) then
      if (.not. core_any_item_active() .and. .not. core_app_window_appearing() .and. &
          core_app_window_focused(ImGuiFocusedFlags_RootAndChildWindows)) then
         if (core_app_key_pressed(ImGuiKey_Enter) .or. core_app_key_pressed(ImGuiKey_KeypadEnter)) then
            boxes(i)%chosen = 1
         elseif (core_app_key_pressed(ImGuiKey_Escape)) then
            boxes(i)%chosen = size(boxes(i)%buttons)
         endif
      endif
   endif
   call draw_box(i + 1)
   if (boxes(i)%chosen /= 0) call core_app_close_current_popup()
   call core_app_end_popup()
   endsubroutine draw_box

   recursive subroutine draw_boxes()
   !< The boxes drawn, the answered ones kept by id and removed.
   integer(int32) :: root !< The popup at the root.
   logical        :: any  !< One answered.
   integer        :: k, j !< Boxes.

   if (nb == 0) return
   ! a popup of the program's is open at the root: the boxes wait for it to close
   if (core_app_root_popup(root)) then
      if (root /= core_app_id(box_name(1))) return
   endif
   call draw_box(1)
   any = .false.
   j = 0
   do k = 1, nb
      if (boxes(k)%chosen /= 0) then
         call map_set(answers, boxes(k)%id, itoa(boxes(k)%chosen))
         any = .true.
      else
         j = j + 1
         if (j /= k) boxes(j) = boxes(k)
      endif
   enddo
   nb = j
   if (any) call hub_request_frames(3_c_int) ! the answer is read on the next frame
   endsubroutine draw_boxes

   ! ---- texts --------------------------------------------------------------------------------------------------------
   recursive function escape(s, eq) result(o)
   !< Escapes of a key, a name or a value: backslash, newline, carriage return, tab, and with `eq` '='.
   character(len=*), intent(in)  :: s  !< Text.
   logical,          intent(in)  :: eq !< Escape '=' too.
   character(len=:), allocatable :: o  !< Escaped.
   integer                       :: i  !< Byte.

   o = ''
   do i = 1, len(s)
      select case (s(i:i))
      case (BS)
         o = o//BS//BS
      case (achar(10))
         o = o//BS//'n'
      case (achar(13))
         o = o//BS//'r'
      case (achar(9))
         o = o//BS//'t'
      case ('=')
         if (eq) o = o//BS
         o = o//'='
      case default
         o = o//s(i:i)
      endselect
   enddo
   endfunction escape

   recursive function split_entry(line, key, value) result(seen)
   !< A line `key = value` split at its first unescaped '=', both unescaped; the key trimmed, the value without the one
   !< blank after '='. False for a line without '='.
   character(len=*),              intent(in)    :: line  !< Line.
   character(len=:), allocatable, intent(inout) :: key   !< Key.
   character(len=:), allocatable, intent(inout) :: value !< Value.
   logical                                      :: seen  !< An '=' was found.
   character(len=1)                             :: c, e  !< Bytes.
   integer                                      :: i     !< Byte.

   key = ''
   value = ''
   seen = .false.
   i = 1
   do while (i <= len(line))
      c = line(i:i)
      if (c == BS .and. i + 1 <= len(line)) then
         i = i + 1
         e = line(i:i)
         if (e == 'n') then
            e = achar(10)
         elseif (e == 'r') then
            e = achar(13)
         elseif (e == 't') then
            e = achar(9)
         endif
         call put(e)
      elseif (c == '=' .and. .not. seen) then
         seen = .true.
         if (i + 1 <= len(line)) then
            if (line(i + 1:i + 1) == ' ') i = i + 1
         endif
      else
         call put(c)
      endif
      i = i + 1
   enddo
   key = trim_blanks(key)
   contains
      subroutine put(b)
      !< A byte added to the key or, after '=', to the value.
      character(len=1), intent(in) :: b !< Byte.

      if (seen) then
         value = value//b
      else
         key = key//b
      endif
      endsubroutine put
   endfunction split_entry

   recursive subroutine split_lines(s, out)
   !< Newline-separated items, each without its trailing blanks; empty ones dropped.
   character(len=*),        intent(in)  :: s      !< Items.
   type(text), allocatable, intent(out) :: out(:) !< Them.
   type(text), allocatable              :: tmp(:) !< A list being built.
   integer                              :: a, b, n !< Bounds, count.

   allocate(tmp(len(s) + 1))
   n = 0
   a = 1
   do while (a <= len(s) + 1)
      b = index(s(min(a, len(s) + 1):), achar(10))
      if (a > len(s) .or. b == 0) then
         b = len(s) + 1
      else
         b = a + b - 1
      endif
      if (b > a) then
         if (len_trim(s(a:b - 1)) > 0) then
            n = n + 1
            tmp(n)%s = s(a:a + len_trim(s(a:b - 1)) - 1)
         endif
      endif
      a = b + 1
   enddo
   allocate(out(n))
   if (n > 0) out(1:n) = tmp(1:n)
   endsubroutine split_lines

   pure recursive function trim_blanks(s) result(t)
   !< `s` without blanks, tabs and carriage returns at either end.
   character(len=*), intent(in)  :: s    !< Text.
   character(len=:), allocatable :: t    !< Trimmed.
   integer                       :: a, b !< Bounds.
   character(len=*), parameter   :: WS = ' '//achar(9)//achar(13) !< The blanks.

   a = verify(s, WS)
   if (a == 0) then
      t = ''
      return
   endif
   b = verify(s, WS, back=.true.)
   t = s(a:b)
   endfunction trim_blanks

   recursive function scan_ints(s, v) result(ok)
   !< `sscanf(s, "%d %d %d %d", ...) == 4`: four decimal integers, each after optional white space and an optional sign.
   character(len=*), intent(in)  :: s    !< Text.
   integer(c_int),   intent(out) :: v(4) !< The integers.
   logical                       :: ok   !< Four read.
   integer                       :: i, k !< Position, integer.
   integer(int64)                :: acc  !< Value.
   logical                       :: neg  !< Negative.
   logical                       :: digits !< A digit read.

   v = 0_c_int
   ok = .false.
   i = 1
   do k = 1, 4
      do while (i <= len(s))
         if (index(' '//achar(9)//achar(10)//achar(11)//achar(12)//achar(13), s(i:i)) == 0) exit
         i = i + 1
      enddo
      neg = .false.
      if (i <= len(s)) then
         if (s(i:i) == '+' .or. s(i:i) == '-') then
            neg = s(i:i) == '-'
            i = i + 1
         endif
      endif
      acc = 0_int64
      digits = .false.
      do while (i <= len(s))
         if (s(i:i) < '0' .or. s(i:i) > '9') exit
         acc = acc * 10_int64 + int(iachar(s(i:i)) - iachar('0'), int64)
         if (acc > 2147483648_int64) acc = 2147483648_int64
         digits = .true.
         i = i + 1
      enddo
      if (.not. digits) return
      if (neg) acc = -acc
      v(k) = int(max(min(acc, 2147483647_int64), -2147483648_int64), c_int)
   enddo
   ok = .true.
   endfunction scan_ints

   pure recursive function starts(s, prefix) result(yes)
   !< `s` begins with `prefix`.
   character(len=*), intent(in) :: s      !< Text.
   character(len=*), intent(in) :: prefix !< Prefix.
   logical                      :: yes    !< It does.

   yes = .false.
   if (len(s) >= len(prefix)) yes = s(1:len(prefix)) == prefix
   endfunction starts

   pure recursive function same(a, b) result(yes)
   !< `a` and `b` are the same bytes (lengths included: Fortran's comparison pads with blanks).
   character(len=*), intent(in) :: a, b !< Texts.
   logical                      :: yes  !< Equal.

   yes = len(a) == len(b)
   if (yes) yes = a == b
   endfunction same

   pure recursive function before(a, b) result(yes)
   !< `a` sorts before `b`: std::string's order (bytes as unsigned, a prefix first).
   character(len=*), intent(in) :: a, b !< Texts.
   logical                      :: yes  !< a < b.
   integer                      :: i, x, y !< Byte, values.

   do i = 1, min(len(a), len(b))
      x = modulo(ichar(a(i:i)), 256)
      y = modulo(ichar(b(i:i)), 256)
      if (x /= y) then
         yes = x < y
         return
      endif
   enddo
   yes = len(a) < len(b)
   endfunction before

   recursive function chars(p, n) result(s)
   !< `n` bytes of a C buffer as text.
   character(kind=c_char), intent(in) :: p(*) !< Bytes.
   integer(c_int),         intent(in) :: n    !< Their count.
   character(len=:), allocatable      :: s    !< Text.
   integer                            :: i    !< Byte.

   allocate(character(len=max(int(n), 0)) :: s)
   do i = 1, int(n)
      s(i:i) = p(i)
   enddo
   endfunction chars

   pure recursive function itoa(i) result(s)
   !< An integer as text (std::to_string's).
   integer, intent(in)           :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=12)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   ! ---- small containers ---------------------------------------------------------------------------------------------
   recursive function map_find(m, key) result(k)
   !< The entry of `key` (0: none).
   type(text_map),   intent(in) :: m   !< Map.
   character(len=*), intent(in) :: key !< Key.
   integer                      :: k   !< Entry.

   do k = 1, m%n
      if (same(m%keys(k)%s, key)) return
   enddo
   k = 0
   endfunction map_find

   recursive subroutine map_set(m, key, value)
   !< `m[key] = value` (inserted in order when new).
   type(text_map),   intent(inout) :: m     !< Map.
   character(len=*), intent(in)    :: key   !< Key.
   character(len=*), intent(in)    :: value !< Value.
   type(text), allocatable         :: k2(:), v2(:) !< Larger lists.
   integer                         :: k, at        !< Entries.

   k = map_find(m, key)
   if (k > 0) then
      m%values(k)%s = value
      return
   endif
   if (.not. allocated(m%keys)) then
      allocate(m%keys(8), m%values(8))
   elseif (m%n >= size(m%keys)) then
      allocate(k2(2 * size(m%keys)), v2(2 * size(m%keys)))
      k2(1:m%n) = m%keys(1:m%n)
      v2(1:m%n) = m%values(1:m%n)
      if (allocated(m%keys)) deallocate(m%keys) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(k2, m%keys)
      if (allocated(m%values)) deallocate(m%values) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(v2, m%values)
   endif
   at = m%n + 1
   do k = 1, m%n
      if (before(key, m%keys(k)%s)) then
         at = k
         exit
      endif
   enddo
   do k = m%n, at, -1
      m%keys(k + 1) = m%keys(k)
      m%values(k + 1) = m%values(k)
   enddo
   m%keys(at)%s = key
   m%values(at)%s = value
   m%n = m%n + 1
   endsubroutine map_set

   recursive subroutine map_erase(m, key)
   !< `key` removed (nothing when absent).
   type(text_map),   intent(inout) :: m   !< Map.
   character(len=*), intent(in)    :: key !< Key.
   integer                         :: k, j !< Entries.

   k = map_find(m, key)
   if (k == 0) return
   do j = k, m%n - 1
      m%keys(j) = m%keys(j + 1)
      m%values(j) = m%values(j + 1)
   enddo
   m%n = m%n - 1
   endsubroutine map_erase

   recursive subroutine map_clear(m)
   !< Every entry removed.
   type(text_map), intent(inout) :: m !< Map.

   m%n = 0
   endsubroutine map_clear

   recursive subroutine set_insert(s, n, v)
   !< `v` added to the set `s(1:n)` when not in it.
   integer(int64), allocatable, intent(inout) :: s(:)    !< Set.
   integer,                     intent(inout) :: n       !< Its size.
   integer(int64),              intent(in)    :: v       !< Value.
   integer(int64), allocatable                :: more(:) !< A larger list.

   if (n > 0) then
      if (any(s(1:n) == v)) return
   endif
   if (.not. allocated(s)) allocate(s(8))
   if (n >= size(s)) then
      allocate(more(2 * size(s)))
      more(1:n) = s(1:n)
      if (allocated(s)) deallocate(s) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(more, s)
   endif
   n = n + 1
   s(n) = v
   endsubroutine set_insert

   recursive function set_erase(s, n, v) result(found)
   !< `v` removed from the set `s(1:n)`: true when it was in it.
   integer(int64), allocatable, intent(inout) :: s(:)  !< Set.
   integer,                     intent(inout) :: n     !< Its size.
   integer(int64),              intent(in)    :: v     !< Value.
   logical                                    :: found !< It was.
   integer                                    :: k     !< Entry.

   found = .false.
   do k = 1, n
      if (s(k) == v) then
         s(k) = s(n)
         n = n - 1
         found = .true.
         return
      endif
   enddo
   endfunction set_erase

   ! ---- state --------------------------------------------------------------------------------------------------------
   recursive subroutine ensure_state()
   !< The texts of the state allocated (once).

   if (.not. allocated(wanted)) wanted = ''
   if (.not. allocated(prefs_name)) prefs_name = ''
   if (.not. allocated(prefs_path)) prefs_path = ''
   if (.not. allocated(last_written)) last_written = ''
   if (.not. allocated(style%name)) call style_clear(style)
   endsubroutine ensure_state

   recursive subroutine style_clear(s)
   !< Every part of a style memo empty.
   type(style_memo), intent(inout) :: s !< Memo.

   s%name = ''
   s%look = ''
   s%palette = ''
   s%auto_dark = ''
   s%auto_light = ''
   s%lines = ''
   endsubroutine style_clear

   pure recursive function style_any(s) result(yes)
   !< A style memo has a part (its auto palettes alone do not count, as in the C++).
   type(style_memo), intent(in) :: s   !< Memo.
   logical                      :: yes !< One is set.

   yes = .not. (len(s%name) == 0 .and. len(s%look) == 0 .and. len(s%palette) == 0 .and. len(s%lines) == 0)
   endfunction style_any

   recursive function initialized() result(yes)
   !< fig_init* was called (the mode is not 0).
   logical :: yes !< Initialized.

   yes = hub_mode() /= 0_c_int
   endfunction initialized
endmodule figure_app_layer
