!< figure_app_layer, the application layer on the current path: native/figure_app.cpp.
module figure_app_layer
!< figure_app_layer, the application layer on the current path: native/figure_app.cpp.
!<
!< The seam of `figure_app`'s window registry, layouts, preferences, message boxes and size limits, and of
!< `figure_imgui`'s `ig_begin` (a registered window's visibility flag) and `ig_splitter` (szaghi/figure#15 §2, G3): the
!< same names on both paths. Here they are the native layer's C++ (`fig_window_add`, ..., `fig_splitter` of
!< figure_c_native), the texts as Fortran strings; the hub's calls of the layer (the frame's begin, the boxes drawn, a
!< dock space's rebuild, the style kept, the shutdown) stay native/figure_app.cpp's own.
!< src/paths/fortran/app/figure_app_layer.F90 implements them in Fortran over figure_core and figure_core_app.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_int, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_c_native, only : FIG_OK, fig_layout_add, fig_layout_current, fig_layout_reset, fig_layout_switch, &
                            fig_message_box, fig_pref_get, fig_pref_set, fig_prefs_file, fig_prefs_open,      &
                            fig_set_size_limits, fig_splitter, fig_view_menu, fig_window_add, fig_window_open_flag, &
                            fig_window_set_visible, fig_window_visible

implicit none
private
public :: ap_attach, ap_window_add, ap_window_visible, ap_window_set_visible, ap_window_open_flag, ap_view_menu
public :: ap_layout_add, ap_layout_switch, ap_layout_reset, ap_layout_current, ap_prefs_open, ap_prefs_file
public :: ap_pref_set, ap_pref_get, ap_message_box, ap_splitter, ap_set_size_limits

contains
   recursive subroutine ap_attach(force)
   !< The layer attached to the hub: nothing to do here (the hub calls native/figure_app.cpp's own).
   logical, intent(in), optional :: force !< Not used.

   if (present(force)) continue
   endsubroutine ap_attach

   recursive function ap_window_add(name, visible, closable, in_menu, remember) result(status)
   !< A window registered (`fig_window_add`).
   character(len=*), intent(in) :: name     !< Window name.
   logical,          intent(in) :: visible  !< Shown at the first run.
   logical,          intent(in) :: closable !< A close button.
   logical,          intent(in) :: in_menu  !< Listed in the View menu.
   logical,          intent(in) :: remember !< Its visibility kept in the preferences.
   integer(c_int)               :: status   !< Status.

   status = fig_window_add(name, len(name, c_int), b(visible), b(closable), b(in_menu), b(remember))
   endfunction ap_window_add

   recursive function ap_window_visible(name, visible) result(status)
   !< A registered window's visibility (`fig_window_visible`).
   character(len=*), intent(in)  :: name    !< Window name.
   logical,          intent(out) :: visible !< Shown.
   integer(c_int)                :: status  !< Status.
   integer(c_int)                :: v       !< 1: shown.

   v = 0_c_int
   status = fig_window_visible(name, len(name, c_int), v)
   visible = v == 1_c_int
   endfunction ap_window_visible

   recursive function ap_window_set_visible(name, visible) result(status)
   !< A registered window shown or hidden (`fig_window_set_visible`).
   character(len=*), intent(in) :: name    !< Window name.
   logical,          intent(in) :: visible !< Shown.
   integer(c_int)               :: status  !< Status.

   status = fig_window_set_visible(name, len(name, c_int), b(visible))
   endfunction ap_window_set_visible

   recursive function ap_window_open_flag(name) result(p)
   !< The C bool of a registered closable window's visibility, for ig_begin's p_open; NULL otherwise
   !< (`fig_window_open_flag`).
   character(len=*), intent(in) :: name !< Window name.
   type(c_ptr)                  :: p    !< bool*.

   p = fig_window_open_flag(name, len(name, c_int))
   endfunction ap_window_open_flag

   recursive function ap_view_menu(label) result(status)
   !< The View menu (`fig_view_menu`; label '' : 'View').
   character(len=*), intent(in) :: label  !< Menu label.
   integer(c_int)               :: status !< Status.

   status = fig_view_menu(label, len(label, c_int))
   endfunction ap_view_menu

   recursive function ap_layout_add(name, names, has_windows) result(status)
   !< A layout declared (`fig_layout_add`): `names` the windows it shows, newline-separated.
   character(len=*), intent(in) :: name        !< Layout name.
   character(len=*), intent(in) :: names       !< Window names.
   logical,          intent(in) :: has_windows !< It says which windows it shows.
   integer(c_int)               :: status      !< Status.

   status = fig_layout_add(name, len(name, c_int), names, len(names, c_int), b(has_windows))
   endfunction ap_layout_add

   recursive function ap_layout_switch(name) result(status)
   !< A layout made current (`fig_layout_switch`).
   character(len=*), intent(in) :: name   !< Layout name.
   integer(c_int)               :: status !< Status.

   status = fig_layout_switch(name, len(name, c_int))
   endfunction ap_layout_switch

   recursive function ap_layout_reset() result(status)
   !< The current layout laid out again (`fig_layout_reset`).
   integer(c_int) :: status !< Status.

   status = fig_layout_reset()
   endfunction ap_layout_reset

   recursive function ap_layout_current() result(name)
   !< The current layout's name (`fig_layout_current`; '' none).
   character(len=:), allocatable :: name    !< Layout name.
   character(kind=c_char)        :: none(1) !< No buffer (the length only).
   integer(c_int)                :: n       !< Length.

   n = fig_layout_current(none, 0_c_int)
   allocate(character(len=n) :: name)
   if (n > 0_c_int) n = fig_layout_current(name, n)
   endfunction ap_layout_current

   recursive function ap_prefs_open(name, file) result(status)
   !< The preferences opened (`fig_prefs_open`; file '' : the platform's).
   character(len=*), intent(in) :: name   !< The program's name.
   character(len=*), intent(in) :: file   !< The file.
   integer(c_int)               :: status !< Status.

   status = fig_prefs_open(name, len(name, c_int), file, len(file, c_int))
   endfunction ap_prefs_open

   recursive function ap_prefs_file() result(path)
   !< The preferences' file (`fig_prefs_file`; '' none).
   character(len=:), allocatable :: path    !< File.
   character(kind=c_char)        :: none(1) !< No buffer (the length only).
   integer(c_int)                :: n       !< Length.

   n = fig_prefs_file(none, 0_c_int)
   allocate(character(len=n) :: path)
   if (n > 0_c_int) n = fig_prefs_file(path, n)
   endfunction ap_prefs_file

   recursive function ap_pref_set(key, value) result(status)
   !< A preference kept (`fig_pref_set`).
   character(len=*), intent(in) :: key    !< Key.
   character(len=*), intent(in) :: value  !< Value.
   integer(c_int)               :: status !< Status.

   status = fig_pref_set(key, len(key, c_int), value, len(value, c_int))
   endfunction ap_pref_set

   recursive function ap_pref_get(key, value, found) result(status)
   !< A preference read (`fig_pref_get`): `value` '' when not kept.
   character(len=*),              intent(in)  :: key     !< Key.
   character(len=:), allocatable, intent(out) :: value   !< Value.
   logical,                       intent(out) :: found   !< Kept.
   integer(c_int)                             :: status  !< Status.
   character(kind=c_char)                     :: none(1) !< No buffer (the length only).
   integer(c_int)                             :: n, m, f !< Length, length copied, found flag.

   value = ''
   n = 0_c_int
   f = 0_c_int
   status = fig_pref_get(key, len(key, c_int), none, 0_c_int, n, f)
   found = status == FIG_OK .and. f == 1_c_int
   if (.not. found) return
   deallocate(value)
   allocate(character(len=n) :: value)
   if (n > 0_c_int) status = fig_pref_get(key, len(key, c_int), value, n, m, f)
   endfunction ap_pref_get

   recursive function ap_message_box(id, title, text, buttons, has_buttons, answer) result(status)
   !< A message box shown, or its answer (`fig_message_box`): `buttons` newline-separated; without `has_buttons`, 'OK'.
   character(len=*), intent(in)  :: id          !< Id.
   character(len=*), intent(in)  :: title       !< Title.
   character(len=*), intent(in)  :: text        !< Text.
   character(len=*), intent(in)  :: buttons     !< Button labels.
   logical,          intent(in)  :: has_buttons !< Labels given.
   integer(c_int),   intent(out) :: answer      !< 0 while open, then the button chosen (from 1).
   integer(c_int)                :: status      !< Status.

   answer = 0_c_int
   if (has_buttons) then
      status = fig_message_box(id, len(id, c_int), title, len(title, c_int), text, len(text, c_int), buttons, &
                               len(buttons, c_int), answer)
   else
      status = fig_message_box(id, len(id, c_int), title, len(title, c_int), text, len(text, c_int), '', -1_c_int, &
                               answer)
   endif
   endfunction ap_message_box

   recursive function ap_splitter(id, vertical, sizes, min_size, changed) result(status)
   !< FIGURE's splitter (`fig_splitter`; min_size < 0: the frame height).
   character(len=*), intent(in)    :: id       !< Id.
   logical,          intent(in)    :: vertical !< The panes one above the other.
   real(real64),     intent(inout) :: sizes(2) !< The panes' sizes [pixels].
   real(real64),     intent(in)    :: min_size !< A pane's least size [pixels].
   logical,          intent(out)   :: changed  !< The sizes changed.
   integer(c_int)                  :: status   !< Status.
   real(c_double)                  :: s(2)     !< C copy.
   integer(c_int)                  :: c        !< 1: changed.

   s = real(sizes, c_double)
   c = 0_c_int
   status = fig_splitter(id, len(id, c_int), b(vertical), s, real(min_size, c_double), c)
   changed = c == 1_c_int
   if (changed) sizes = real(s, real64)
   endfunction ap_splitter

   recursive function ap_set_size_limits(min_w, min_h, max_w, max_h) result(status)
   !< The window's size limits (`fig_set_size_limits`; 0: none).
   integer(int32), intent(in) :: min_w, min_h !< Least size [logical pixels].
   integer(int32), intent(in) :: max_w, max_h !< Greatest size [logical pixels].
   integer(c_int)             :: status       !< Status.

   status = fig_set_size_limits(int(min_w, c_int), int(min_h, c_int), int(max_w, c_int), int(max_h, c_int))
   endfunction ap_set_size_limits

   pure recursive function b(l) result(i)
   !< A logical as C's 0 or 1.
   logical, intent(in) :: l !< Logical.
   integer(c_int)      :: i !< 0 or 1.

   i = merge(1_c_int, 0_c_int, l)
   endfunction b
endmodule figure_app_layer
