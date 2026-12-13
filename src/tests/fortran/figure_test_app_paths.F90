!< figure_test_app_paths_lib, the script of figure_test_app_paths: the application layer through either implementation.
module figure_test_app_paths_lib
!< figure_test_app_paths_lib, the script of figure_test_app_paths: the application layer through either implementation.
!<
!< `impl` 1 calls the native layer's C++ (native/figure_app.cpp's `fig_*` of figure_c_native, its hub hooks set to
!< NULL), 2 the Fortran path's seam (figure_app_layer's `ap_*`, attached to the hub by `ap_attach`). Every answer is
!< logged (`note`), with the hash of each frame's draw data (vertices, indices, commands: every byte but the textures'
!< identities), so that two runs compare line by line. The frames go through the loop's seam (figure_hub_loop), which
!< reaches the loop running: the hub's C++ loop for `impl` 1 (it draws the C++ layer), the Fortran loop for 2.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_double, c_f_pointer, c_float, c_funptr, c_int, &
                                         c_int16_t, c_int8_t, c_long_long, c_null_char, c_null_funptr, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object, figure_last_error, FIG_OK, ig_begin_child, ig_dock_id, ig_dock_layout_begin, &
                   ig_dock_layout_end, ig_dock_space, ig_dock_split, ig_dock_window, ig_end_child, ig_same_line, &
                   ig_set_next_window, ig_text
use figure_app_layer, only : ap_attach, ap_layout_add, ap_layout_current, ap_layout_reset, ap_layout_switch, &
                             ap_message_box, ap_pref_get, ap_pref_set, ap_prefs_file, ap_prefs_open,          &
                             ap_set_size_limits, ap_splitter, ap_view_menu, ap_window_add, ap_window_open_flag, &
                             ap_window_set_visible, ap_window_visible
use figure_c_native, only : fig_layout_add, fig_layout_current, fig_layout_reset, &
                            fig_layout_switch, fig_message_box, fig_pref_get, fig_pref_set, fig_prefs_file,       &
                            fig_prefs_open, fig_set_last_error, fig_set_size_limits, fig_splitter, fig_view_menu,  &
                            fig_window_add, fig_window_open_flag, fig_window_set_visible, fig_window_visible
use figure_cimgui, only : igBegin, igBeginMainMenuBar, igEnd, igEndMainMenuBar, igGetDrawData
use figure_cimgui_core, only : figure_ImDrawData_cmd, figure_ImDrawData_get, figure_ImDrawData_list
use figure_hub_loop, only : loop_begin_frame, loop_end_frame
use figure_style_engine, only : style_app_hooks

implicit none
private
public :: impl, nlog, lg, line, note, frames, draw_ui, ui_state, set_impl
public :: r_window_add, r_window_visible, r_window_set_visible, r_open_flag, r_layout_add, r_layout_switch
public :: r_layout_reset, r_layout_current, r_prefs_open, r_prefs_file, r_pref_set, r_pref_get, r_message_box
public :: r_size_limits

integer, parameter :: MAX_LINES = 4000 !< Log lines per run.

type :: line
   !< A log line.
   character(len=:), allocatable :: s !< Text.
endtype line

type :: ui_state
   !< What the interface does this frame.
   logical      :: menu = .true.      !< The main menu bar with the View menu.
   logical      :: split = .false.    !< The splitter's window.
   real(real64) :: sizes(2) = [200.0_real64, 300.0_real64] !< The splitter's panes [pixels].
   logical      :: ask(3) = .false.   !< Message boxes a, b, c asked.
   integer      :: answer(3) = 0      !< Their answers.
   character(len=16) :: btext = 'Delete the case?' !< Box a's text (changed while open).
endtype ui_state

interface
   subroutine fig_set_app_hooks(frame_begin, draw, layout_rebuild, style_parts, style_forget, shutdown) &
              bind(C, name='fig_set_app_hooks')
   !< The hub's calls of the application layer (NULL: native/figure_app.cpp's own).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: frame_begin, draw, layout_rebuild, style_parts, style_forget, shutdown !< Hooks.
   endsubroutine fig_set_app_hooks

   subroutine fig_app_style_parts(name, name_len, look, look_len, palette, palette_len, auto_dark, auto_dark_len, &
                                  auto_light, auto_light_len, lines, lines_len) bind(C, name='fig_app_style_parts')
   !< native/figure_app.cpp's memory of the style set by parts (its hooks NULL: its own).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*), look(*), palette(*), auto_dark(*), auto_light(*), lines(*) !< Parts.
   integer(c_int), value              :: name_len, look_len, palette_len, auto_dark_len, auto_light_len, lines_len !< Lengths.
   endsubroutine fig_app_style_parts

   subroutine fig_app_style_forget() bind(C, name='fig_app_style_forget')
   !< native/figure_app.cpp's memory of the style forgotten (a theme file loaded).
   implicit none
   endsubroutine fig_app_style_forget
endinterface

integer    :: impl = 1                  !< The implementation running: 1 C++, 2 Fortran.
integer    :: run = 1                   !< The log written.
integer    :: nlog(4) = 0               !< Lines per log.
type(line) :: lg(MAX_LINES, 4)          !< The logs.

contains
   subroutine set_impl(which, log)
   !< The implementation of the next run (before `init*`), its log.
   integer, intent(in) :: which !< 1 C++, 2 Fortran.
   integer, intent(in) :: log   !< Log.

   impl = which
   run = log
   nlog(log) = 0
   if (which == 1) then
      call fig_set_app_hooks(c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr, c_null_funptr)
      call style_app_hooks(cxx_style_parts, cxx_style_forget) ! the style engine tells the C++ layer
   else
      call ap_attach(force=.true.)
   endif
   endsubroutine set_impl

   recursive subroutine cxx_style_parts(name, look, palette, auto_dark, auto_light, lines)
   !< The style set by parts, told to the C++ layer (impl 1).
   character(len=*), intent(in) :: name, look, palette, auto_dark, auto_light, lines !< Parts.

   call fig_app_style_parts(name, len(name, c_int), look, len(look, c_int), palette, len(palette, c_int), auto_dark, &
                            len(auto_dark, c_int), auto_light, len(auto_light, c_int), lines, len(lines, c_int))
   endsubroutine cxx_style_parts

   recursive subroutine cxx_style_forget()
   !< The style forgotten, told to the C++ layer (impl 1).

   call fig_app_style_forget()
   endsubroutine cxx_style_forget

   ! ---- the interface ------------------------------------------------------------------------------------------------
   subroutine draw_ui(s)
   !< One frame of the interface: a main menu bar with the View menu, a dock space with two layouts, the registered
   !< windows (their close buttons the registry's flags), the splitter's window, the message boxes.
   type(ui_state), intent(inout) :: s      !< State.
   integer(int32)                :: root, left, right, top, bottom !< Dock nodes.
   character(len=8), parameter   :: NAMES(3) = [character(len=8) :: 'Controls', 'Plots', 'Log'] !< Windows.
   character(len=:), allocatable :: name   !< Layout.
   logical(c_bool)               :: r      !< Begin's result.
   integer                       :: k, a   !< Window, answer.
   logical                       :: changed !< The splitter moved.

   if (s%menu) then
      if (igBeginMainMenuBar()) then
         call r_view_menu('')
         call igEndMainMenuBar()
      endif
   endif
   root = ig_dock_id('main')
   if (ig_dock_layout_begin(root)) then
      name = r_layout_current(.false.)
      call note('layout built: '//name)
      if (name == 'Plots only') then
         call ig_dock_window('Plots', root)
      else
         call ig_dock_split(root, 'left', 0.3_real64, left, right)
         call ig_dock_split(right, 'down', 0.3_real64, bottom, top)
         call ig_dock_window('Controls', left)
         call ig_dock_window('Plots', top)
         call ig_dock_window('Log', bottom)
      endif
      call ig_dock_layout_end(root)
   endif
   call ig_dock_space(root)
   do k = 1, 3
      if (.not. r_window_visible(trim(NAMES(k)), .false.)) cycle
      r = igBegin(trim(NAMES(k))//c_null_char, open_flag(trim(NAMES(k))), 0_c_int)
      if (r) call ig_text('in '//trim(NAMES(k)))
      call igEnd()
   enddo
   if (s%split) then
      call ig_set_next_window(300.0_real64, 100.0_real64, 600.0_real64, 300.0_real64, always=.true.)
      r = igBegin('Split'//c_null_char, c_null_ptr, 0_c_int)
      if (r) then
         if (ig_begin_child('left', s%sizes(1), 0.0_real64, border=.true.)) call ig_text('left')
         call ig_end_child()
         call ig_same_line()
         changed = r_splitter('bar', .false., s%sizes, -1.0_real64)
         call ig_same_line()
         if (ig_begin_child('right', s%sizes(2), 0.0_real64, border=.true.)) call ig_text('right')
         call ig_end_child()
         changed = r_splitter('vbar', .true., s%sizes, 30.0_real64)
      endif
      call igEnd()
   endif
   if (s%ask(1)) then
      a = r_message_box('a', 'Delete?', trim(s%btext), 'Yes'//new_line('a')//'No'//new_line('a'), .true.)
      if (a /= 0) s%answer(1) = a
      if (a /= 0) s%ask(1) = .false.
   endif
   if (s%ask(2)) then
      a = r_message_box('b', 'Note', 'Done.', '', .false.)
      if (a /= 0) s%answer(2) = a
      if (a /= 0) s%ask(2) = .false.
   endif
   if (s%ask(3)) then
      a = r_message_box('c', 'Overwrite?', 'The file exists.', 'OK  '//new_line('a')//'   '//new_line('a')// &
                        'Cancel', .true.)
      if (a /= 0) s%answer(3) = a
      if (a /= 0) s%ask(3) = .false.
   endif
   endsubroutine draw_ui

   subroutine frames(s, n)
   !< `n` frames of the interface: each ended (its draw data hashed and logged), the next begun and drawn.
   type(ui_state), intent(inout) :: s       !< State.
   integer,        intent(in)    :: n       !< Frames.
   integer                       :: k       !< Frame.
   integer(c_int)                :: st, running !< Status, the loop runs.

   do k = 1, n
      st = loop_end_frame()
      call note('frame '//draw_hash()//' status '//itoa(int(st)))
      st = loop_begin_frame(running)
      call draw_ui(s)
   enddo
   endsubroutine frames

   function draw_hash() result(h)
   !< The frame's draw data: lists, vertices, indices, commands, and the FNV-1a hash of their bytes (textures'
   !< identities left out), as text.
   character(len=:), allocatable :: h     !< Text.
   type(c_ptr)                   :: dd    !< ImDrawData*.
   real(c_float)                 :: view(6) !< View.
   integer(c_int)                :: nl, l, c !< Lists, list, command.
   type(c_ptr)                   :: vtx, idx, tex_data !< Buffers, texture.
   integer(c_int)                :: n_vtx, n_idx, n_cmd, kind !< Counts, command kind.
   integer(c_int8_t), pointer    :: b(:)  !< Bytes.
   real(c_float)                 :: clip(4) !< Clip rectangle.
   integer(c_long_long)          :: tex_id !< Texture id (not hashed).
   integer(c_int)                :: offsets(3) !< Vertex, index offsets, count.
   integer(int64)                :: hv    !< Hash.
   integer(int64)                :: nv, ni, nc !< Totals.

   hv = int(z'CBF29CE484222325', int64)
   nv = 0_int64
   ni = 0_int64
   nc = 0_int64
   dd = igGetDrawData()
   nl = -1_c_int
   if (c_associated(dd)) nl = figure_ImDrawData_get(dd, view)
   do l = 0_c_int, nl - 1_c_int
      call figure_ImDrawData_list(dd, l, vtx, n_vtx, idx, n_idx, n_cmd)
      if (n_vtx > 0_c_int) then
         call c_f_pointer(vtx, b, [20 * n_vtx])
         call fnv(b)
      endif
      if (n_idx > 0_c_int) then
         call c_f_pointer(idx, b, [2 * n_idx])
         call fnv(b)
      endif
      do c = 0_c_int, n_cmd - 1_c_int
         kind = figure_ImDrawData_cmd(dd, l, c, clip, tex_data, tex_id, offsets)
         call fnv(transfer(clip, [0_c_int8_t]))
         call fnv(transfer([offsets, kind], [0_c_int8_t]))
      enddo
      nv = nv + n_vtx
      ni = ni + n_idx
      nc = nc + n_cmd
   enddo
   h = itoa(int(nl))//' lists, '//itoa(int(nv))//' vertices, '//itoa(int(ni))//' indices, '//itoa(int(nc))// &
       ' commands, hash '//hex(hv)
   contains
      subroutine fnv(bytes)
      !< Bytes added to the hash.
      integer(c_int8_t), intent(in) :: bytes(:) !< Bytes.
      integer                       :: i        !< Byte.

      do i = 1, size(bytes)
         hv = ieor(hv, iand(int(bytes(i), int64), 255_int64))
         hv = hv * 1099511628211_int64
      enddo
      endsubroutine fnv
   endfunction draw_hash

   ! ---- the two implementations (logged) -----------------------------------------------------------------------------
   function r_window_add(name, visible, closable, in_menu, remember) result(st)
   !< app%add_window.
   character(len=*), intent(in) :: name                              !< Name.
   logical,          intent(in) :: visible, closable, in_menu, remember !< Flags.
   integer(c_int)               :: st                                !< Status.

   call clear()
   if (impl == 1) then
      st = fig_window_add(name, len(name, c_int), b(visible), b(closable), b(in_menu), b(remember))
   else
      st = ap_window_add(name, visible, closable, in_menu, remember)
   endif
   call note('add_window '//name//': '//said(st))
   endfunction r_window_add

   function r_window_visible(name, log) result(v)
   !< app%window_visible.
   character(len=*), intent(in) :: name !< Name.
   logical,          intent(in) :: log  !< Logged.
   logical                      :: v    !< Shown.
   integer(c_int)               :: st, i !< Status, flag.

   call clear()
   if (impl == 1) then
      i = 0_c_int
      st = fig_window_visible(name, len(name, c_int), i)
      v = i == 1_c_int
   else
      st = ap_window_visible(name, v)
   endif
   if (log) call note('window_visible '//name//': '//merge('T', 'F', v)//' '//said(st))
   endfunction r_window_visible

   subroutine r_window_set_visible(name, v)
   !< app%set_window_visible.
   character(len=*), intent(in) :: name !< Name.
   logical,          intent(in) :: v    !< Shown.
   integer(c_int)               :: st   !< Status.

   call clear()
   if (impl == 1) then
      st = fig_window_set_visible(name, len(name, c_int), b(v))
   else
      st = ap_window_set_visible(name, v)
   endif
   call note('set_window_visible '//name//': '//said(st))
   endsubroutine r_window_set_visible

   function open_flag(name) result(p)
   !< The registry's flag of a window for ig_begin.
   character(len=*), intent(in) :: name !< Name.
   type(c_ptr)                  :: p    !< bool*.

   if (impl == 1) then
      p = fig_window_open_flag(name, len(name, c_int))
   else
      p = ap_window_open_flag(name)
   endif
   endfunction open_flag

   subroutine r_open_flag(name)
   !< Whether a window has a close button flag, logged.
   character(len=*), intent(in) :: name !< Name.

   call note('open_flag '//name//': '//merge('T', 'F', c_associated(open_flag(name))))
   endsubroutine r_open_flag

   subroutine r_view_menu(label)
   !< app%view_menu.
   character(len=*), intent(in) :: label !< Label.
   integer(c_int)               :: st    !< Status.

   if (impl == 1) then
      st = fig_view_menu(label, len(label, c_int))
   else
      st = ap_view_menu(label)
   endif
   if (st /= FIG_OK) call note('view_menu: '//said(st))
   endsubroutine r_view_menu

   subroutine r_layout_add(name, names, has)
   !< app%add_layout.
   character(len=*), intent(in) :: name  !< Name.
   character(len=*), intent(in) :: names !< Windows, newline-separated.
   logical,          intent(in) :: has   !< Windows given.
   integer(c_int)               :: st    !< Status.

   call clear()
   if (impl == 1) then
      st = fig_layout_add(name, len(name, c_int), names, len(names, c_int), b(has))
   else
      st = ap_layout_add(name, names, has)
   endif
   call note('add_layout '//name//': '//said(st))
   endsubroutine r_layout_add

   subroutine r_layout_switch(name)
   !< app%switch_layout.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: st   !< Status.

   call clear()
   if (impl == 1) then
      st = fig_layout_switch(name, len(name, c_int))
   else
      st = ap_layout_switch(name)
   endif
   call note('switch_layout '//name//': '//said(st))
   endsubroutine r_layout_switch

   subroutine r_layout_reset()
   !< app%reset_layout.
   integer(c_int) :: st !< Status.

   call clear()
   if (impl == 1) then
      st = fig_layout_reset()
   else
      st = ap_layout_reset()
   endif
   call note('reset_layout: '//said(st))
   endsubroutine r_layout_reset

   function r_layout_current(log) result(name)
   !< app%layout.
   logical, intent(in)           :: log     !< Logged.
   character(len=:), allocatable :: name    !< Name.
   character(kind=c_char)        :: none(1) !< No buffer.
   integer(c_int)                :: n       !< Length.

   if (impl == 1) then
      n = fig_layout_current(none, 0_c_int)
      allocate(character(len=n) :: name)
      if (n > 0_c_int) n = fig_layout_current(name, n)
   else
      name = ap_layout_current()
   endif
   if (log) call note('layout: "'//name//'"')
   endfunction r_layout_current

   subroutine r_prefs_open(name, file)
   !< app%open_prefs.
   character(len=*), intent(in) :: name !< Program name.
   character(len=*), intent(in) :: file !< File.
   integer(c_int)               :: st   !< Status.

   call clear()
   if (impl == 1) then
      st = fig_prefs_open(name, len(name, c_int), file, len(file, c_int))
   else
      st = ap_prefs_open(name, file)
   endif
   call note('open_prefs '//name//' '//file//': '//said(st))
   endsubroutine r_prefs_open

   subroutine r_prefs_file()
   !< app%prefs_file.
   character(len=:), allocatable :: path    !< File.
   character(kind=c_char)        :: none(1) !< No buffer.
   integer(c_int)                :: n       !< Length.

   if (impl == 1) then
      n = fig_prefs_file(none, 0_c_int)
      allocate(character(len=n) :: path)
      if (n > 0_c_int) n = fig_prefs_file(path, n)
   else
      path = ap_prefs_file()
   endif
   call note('prefs_file: "'//path//'"')
   endsubroutine r_prefs_file

   subroutine r_pref_set(key, value)
   !< app%save_pref.
   character(len=*), intent(in) :: key   !< Key.
   character(len=*), intent(in) :: value !< Value.
   integer(c_int)               :: st    !< Status.

   call clear()
   if (impl == 1) then
      st = fig_pref_set(key, len(key, c_int), value, len(value, c_int))
   else
      st = ap_pref_set(key, value)
   endif
   call note('save_pref "'//key//'": '//said(st))
   endsubroutine r_pref_set

   subroutine r_pref_get(key)
   !< app%load_pref, logged with the value.
   character(len=*), intent(in)  :: key     !< Key.
   character(len=:), allocatable :: v       !< Value.
   character(kind=c_char)        :: none(1) !< No buffer.
   integer(c_int)                :: st, n, m, f !< Status, lengths, found.
   logical                       :: found   !< Kept.

   call clear()
   if (impl == 1) then
      n = 0_c_int
      f = 0_c_int
      st = fig_pref_get(key, len(key, c_int), none, 0_c_int, n, f)
      found = st == FIG_OK .and. f == 1_c_int
      allocate(character(len=max(n, 0_c_int)) :: v)
      if (found .and. n > 0_c_int) st = fig_pref_get(key, len(key, c_int), v, n, m, f)
      if (.not. found) v = ''
   else
      st = ap_pref_get(key, v, found)
   endif
   call note('load_pref "'//key//'": '//merge('T', 'F', found)//' "'//v//'" '//said(st))
   endsubroutine r_pref_get

   function r_message_box(id, title, body, buttons, has) result(answer)
   !< app%message_box.
   character(len=*), intent(in) :: id, title, body, buttons !< Box.
   logical,          intent(in) :: has                      !< Labels given.
   integer                      :: answer                   !< Answer.
   integer(c_int)               :: st, a                    !< Status, answer.

   call clear()
   a = 0_c_int
   if (impl == 1) then
      if (has) then
         st = fig_message_box(id, len(id, c_int), title, len(title, c_int), body, len(body, c_int), buttons, &
                              len(buttons, c_int), a)
      else
         st = fig_message_box(id, len(id, c_int), title, len(title, c_int), body, len(body, c_int), '', -1_c_int, a)
      endif
   else
      st = ap_message_box(id, title, body, buttons, has, a)
   endif
   answer = int(a)
   if (st /= FIG_OK .or. a /= 0_c_int) call note('message_box '//id//': '//itoa(answer)//' '//said(st))
   endfunction r_message_box

   function r_splitter(id, vertical, sizes, min_size) result(changed)
   !< ig_splitter.
   character(len=*), intent(in)    :: id       !< Id.
   logical,          intent(in)    :: vertical !< Vertical.
   real(real64),     intent(inout) :: sizes(2) !< Sizes.
   real(real64),     intent(in)    :: min_size !< Least size.
   logical                         :: changed  !< Moved.
   real(c_double)                  :: s(2)     !< C copy.
   integer(c_int)                  :: st, c    !< Status, changed.

   if (impl == 1) then
      s = sizes
      c = 0_c_int
      st = fig_splitter(id, len(id, c_int), b(vertical), s, min_size, c)
      changed = c == 1_c_int
      if (changed) sizes = s
   else
      st = ap_splitter(id, vertical, sizes, min_size, changed)
   endif
   if (changed .or. st /= FIG_OK) call note('splitter '//id//': '//hex(transfer(sizes(1), 0_int64))//' '// &
                                           hex(transfer(sizes(2), 0_int64))//' '//said(st))
   endfunction r_splitter

   subroutine r_size_limits(a, b2, c, d)
   !< app%set_size_limits.
   integer(int32), intent(in) :: a, b2, c, d !< Least, greatest sizes.
   integer(c_int)             :: st          !< Status.

   call clear()
   if (impl == 1) then
      st = fig_set_size_limits(int(a, c_int), int(b2, c_int), int(c, c_int), int(d, c_int))
   else
      st = ap_set_size_limits(a, b2, c, d)
   endif
   call note('set_size_limits: '//said(st))
   endsubroutine r_size_limits

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   subroutine note(text)
   !< A line of the running log.
   character(len=*), intent(in) :: text !< Text.

   if (nlog(run) >= MAX_LINES) return
   nlog(run) = nlog(run) + 1
   lg(nlog(run), run)%s = text
   endsubroutine note

   subroutine clear()
   !< The last error emptied.
   call fig_set_last_error('', 0_c_int)
   endsubroutine clear

   function said(st) result(t)
   !< A status and the last error.
   integer(c_int), intent(in)    :: st !< Status.
   character(len=:), allocatable :: t  !< Text.

   t = itoa(int(st))
   if (st /= FIG_OK) t = t//' "'//figure_last_error()//'"'
   endfunction said

   pure function b(l) result(i)
   !< A logical as 0 or 1.
   logical, intent(in) :: l !< Logical.
   integer(c_int)      :: i !< 0 or 1.

   i = merge(1_c_int, 0_c_int, l)
   endfunction b

   function itoa(i) result(s)
   !< An integer as text.
   integer, intent(in)           :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=12)             :: buf !< Buffer.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction itoa

   function hex(i) result(s)
   !< A 64-bit integer in hexadecimal.
   integer(int64), intent(in)    :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(Z16.16)') i
   s = buf
   endfunction hex
endmodule figure_test_app_paths_lib

program figure_test_app_paths
!< figure_test_app_paths, the application layer on both paths: native/figure_app.cpp and figure_app_layer, side by side.
!<
!< szaghi/figure#15 G3, the application layer's seam (src/paths/fortran/app/). The same headless script runs through
!< the C++ (the native layer's `fig_*`, its hub hooks NULL) and through the Fortran implementation (the seam's `ap_*`,
!< attached to the hub), each from `init_headless` to `destroy`, and the two logs are compared line by line. The C++
!< layer runs on the hub's C++ loop (figure_hub_loop_ref's `ref_app_init_headless`: the loop that draws it), the
!< Fortran layer on the Fortran path's loop (`app%init_headless`): each implementation whole, application layer and
!< frame loop.
!<
!< - every refusal's status and message: before `init*` (not initialized), empty names, names added twice, unknown
!<   windows and layouts, preferences opened twice or under a bad folder name, bad keys, an empty box id, every label
!<   empty, negative sizes, a maximum below its minimum;
!< - the window registry (visibility, close-button flags, a window kept out of the menu, one not remembered), the
!<   layouts (added, switched from the View menu and by name, reset, built by the program on the dock space);
!< - the draw data of every frame, hashed to the bit: the main menu bar, the View menu opened (its check items, layouts
!<   and Reset layout), message boxes stacked (texts changed while open, Enter and Escape answering), the splitter and
!<   a vertical one dragged with the mouse;
!< - the preferences: values of every byte that needs an escape (newline, carriage return, tab, backslash, '=', blanks
!<   at the end, UTF-8 keys sorted by byte), read back; the files written at `destroy` compared byte by byte; then each
!<   implementation reads the other's file (windows, layout, arrangement, values, style) and writes it back again, the
!<   two files compared.
use, intrinsic :: iso_c_binding, only : c_int
use, intrinsic :: iso_fortran_env, only : error_unit, int8, int32, output_unit, real64
use figure, only : app_object
use figure_app_layer, only : ap_attach
use figure_hub_loop_ref, only : ref_app_init_headless
use figure_testing, only : test_drag, test_item_rect, test_key, test_menu_click
use figure_test_app_paths_lib, only : frames, impl, lg, nlog, note, r_layout_add, r_layout_current, &
                                      r_layout_reset, r_layout_switch, r_message_box, r_open_flag, r_pref_get,   &
                                      r_pref_set, r_prefs_file, r_prefs_open, r_size_limits, r_window_add,       &
                                      r_window_set_visible, r_window_visible, set_impl, ui_state

implicit none
character(len=*), parameter :: STEM = 'figure_test_app_paths.' !< Files' prefix.
character(len=*), parameter :: LIVE = STEM//'ini' !< The file both runs use (the messages name it), copied after each.
character(len=*), parameter :: FILES(4) = [character(len=40) :: STEM//'cpp.ini', STEM//'fortran.ini', &
                                           STEM//'cpp-read.ini', STEM//'fortran-read.ini'] !< The four files kept.
logical                    :: test_passed(4) !< Per-check outcome.
integer                    :: k              !< File.

call ap_attach() ! once, as app%init* does: the runs then choose their implementation
do k = 1, 4
   call remove_file(trim(FILES(k)))
enddo
call set_impl(1, 1)
call script(LIVE)
call move_file(LIVE, trim(FILES(1)))
call set_impl(2, 2)
call script(LIVE)
call move_file(LIVE, trim(FILES(2)))
test_passed(1) = compare(1, 2, 'script')
test_passed(2) = same_file(trim(FILES(1)), trim(FILES(2)))
call set_impl(1, 3)
call read_back(trim(FILES(2)))
call move_file(LIVE, trim(FILES(3)))
call set_impl(2, 4)
call read_back(trim(FILES(1)))
call move_file(LIVE, trim(FILES(4)))
test_passed(3) = compare(3, 4, 'read back')
test_passed(4) = same_file(trim(FILES(3)), trim(FILES(4)))
call print_file(trim(FILES(2)))
do k = 1, 4
   call remove_file(trim(FILES(k)))
enddo
call remove_file(LIVE)
call remove_file(LIVE//'.tmp')

write(output_unit, '(A,*(L2))') 'figure_test_app_paths checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine start(app)
   !< The run's init (the C++ layer on the hub's loop, the Fortran layer on `app%init_headless`'s) and its first frame.
   type(app_object), intent(inout) :: app !< Application.

   if (impl == 1) then
      if (ref_app_init_headless(1000_c_int, 700_c_int) /= 0_c_int) error stop 'figure_test_app_paths: no init'
   else
      call app%init_headless(1000_int32, 700_int32)
   endif
   if (.not. app%next_frame()) error stop 'figure_test_app_paths: no first frame'
   endsubroutine start

   subroutine script(file)
   !< The script: refusals before init, the registry, layouts, the View menu, preferences, boxes, the splitter.
   character(len=*), intent(in) :: file  !< The preferences' file written.
   type(app_object)             :: app   !< Application.
   type(ui_state)               :: s     !< The interface.
   real(real64)                 :: x, y, w, h !< An item's rectangle.
   integer                      :: a     !< An answer.
   character(len=1), parameter  :: NL = achar(10) !< Newline.
   character(len=1), parameter  :: BS = achar(92) !< Backslash.

   ! refused before init
   if (r_window_add('W', .true., .true., .true., .true.) /= 0) continue
   call r_layout_add('L', '', .false.)
   call r_prefs_open('figure test', file)
   call r_pref_set('k', 'v')
   call r_pref_get('k')
   a = r_message_box('m', 't', 'x', '', .false.)
   call r_size_limits(1_int32, 1_int32, 0_int32, 0_int32)
   if (r_window_visible('W', .true.)) continue
   call start(app)
   ! preferences opened (twice: refused), bad folder names
   call r_prefs_open('.hidden', file)
   call r_prefs_open('a/b', file)
   call r_prefs_open('', file)
   call r_prefs_open('figure test app paths', file)
   call r_prefs_open('figure test app paths', file)
   call r_prefs_file()
   ! the registry
   if (r_window_add('Controls', .true., .true., .true., .true.) /= 0) continue
   if (r_window_add('Plots', .true., .false., .true., .true.) /= 0) continue
   if (r_window_add('Log', .false., .true., .true., .true.) /= 0) continue
   if (r_window_add('Hidden##x', .true., .true., .false., .true.) /= 0) continue
   if (r_window_add('Tmp###t', .true., .true., .true., .false.) /= 0) continue
   if (r_window_add('Log', .true., .true., .true., .true.) /= 0) continue
   if (r_window_add('', .true., .true., .true., .true.) /= 0) continue
   if (r_window_visible('Log', .true.)) continue
   if (r_window_visible('Nowhere', .true.)) continue
   call r_window_set_visible('Nowhere', .true.)
   call r_window_set_visible('Log', .true.)
   call r_open_flag('Controls')
   call r_open_flag('Plots')
   call r_open_flag('Nowhere')
   ! layouts
   call r_layout_add('Default', 'Controls'//NL//'Plots'//NL//'Log   '//NL//NL, .true.)
   call r_layout_add('Plots only', 'Plots', .true.)
   call r_layout_add('Free', '', .false.)
   call r_layout_add('Default', '', .false.)
   call r_layout_add('', '', .false.)
   if (r_layout_current(.true.) == '') continue
   call frames(s, 40)
   ! the View menu: a window hidden, the menu shown, a layout chosen
   call test_menu_click('View/Log')
   call frames(s, 30)
   if (r_window_visible('Log', .true.)) continue
   call test_menu_click('View')
   call frames(s, 20)
   call test_menu_click('View')
   call frames(s, 20)
   call test_menu_click('View/Plots only')
   call frames(s, 40)
   if (r_layout_current(.true.) == '') continue
   call r_layout_switch('Default')
   call frames(s, 30)
   call r_layout_switch('Nowhere')
   call r_layout_reset()
   call frames(s, 30)
   call r_layout_switch('Free')
   call frames(s, 20)
   call r_layout_switch('Default')
   call frames(s, 20)
   ! preferences of every kind
   call r_pref_set('case', 'naca 0012  ')
   call r_pref_set('multi', 'a = b'//NL//'c'//BS//'d'//achar(13)//achar(9)//'e')
   call r_pref_set('key=with=eq', BS//'n')
   call r_pref_set('Zeta', 'last of the capitals')
   call r_pref_set('alpha', 'first of the small')
   call r_pref_set('caf'//achar(195)//achar(169), 'UTF-8 key')
   call r_pref_set('empty', '')
   call r_pref_set('case', 'naca 0015')
   call r_pref_set('', 'x')
   call r_pref_set(' lead', 'x')
   call r_pref_set('trail ', 'x')
   call r_pref_set('[s', 'x')
   call r_pref_set('#c', 'x')
   call r_pref_set(';c', 'x')
   call r_pref_set('a'//NL//'b', 'x')
   call r_pref_get('case')
   call r_pref_get('multi')
   call r_pref_get('key=with=eq')
   call r_pref_get('nothing')
   call r_pref_get(' lead')
   call r_pref_get('empty')
   ! size limits (headless: checked only)
   call r_size_limits(100_int32, 100_int32, 0_int32, 0_int32)
   call r_size_limits(-1_int32, 100_int32, 0_int32, 0_int32)
   call r_size_limits(200_int32, 100_int32, 150_int32, 0_int32)
   call r_size_limits(100_int32, 200_int32, 0_int32, 150_int32)
   ! message boxes: three stacked, a text changed while open, answered by Enter and Escape
   a = r_message_box('', 't', 'x', 'OK', .true.)
   a = r_message_box('e', 't', 'x', '  '//NL//NL, .true.)
   s%ask = .true.
   call frames(s, 20)
   s%btext = 'Delete it all?'
   call frames(s, 10)
   call test_key('enter')
   call frames(s, 20)
   call test_key('escape')
   call frames(s, 20)
   call test_key('enter')
   call frames(s, 20)
   call note('answers '//char(48 + s%answer(1))//char(48 + s%answer(2))//char(48 + s%answer(3)))
   ! the splitters, dragged
   s%split = .true.
   call frames(s, 20)
   if (test_item_rect('Split/bar', x, y, w, h)) then
      call test_drag(x + 0.5_real64 * w, y + 0.5_real64 * h, x + 0.5_real64 * w + 60.0_real64, y + 0.5_real64 * h)
      call frames(s, 20)
      call test_drag(x + 0.5_real64 * w + 60.0_real64, y + 0.5_real64 * h, x - 400.0_real64, y + 0.5_real64 * h)
      call frames(s, 20)
   else
      call note('no splitter item')
   endif
   if (test_item_rect('Split/vbar', x, y, w, h)) then
      call test_drag(x + 0.5_real64 * w, y + 0.5_real64 * h, x + 0.5_real64 * w, y + 0.5_real64 * h - 80.0_real64)
      call frames(s, 20)
   else
      call note('no vertical splitter item')
   endif
   s%split = .false.
   call frames(s, 10)
   call app%set_style(palette='nord')
   call frames(s, 5)
   call app%destroy()
   endsubroutine script

   subroutine read_back(file_in)
   !< Another run reading `file_in` (written by the other implementation, copied to LIVE), its state logged, written
   !< back to LIVE.
   character(len=*), intent(in) :: file_in  !< Read.
   type(app_object)             :: app      !< Application.
   type(ui_state)               :: s        !< The interface.

   call copy_file(file_in, LIVE)
   call start(app)
   call r_pref_set('early', 'set before the file') ! the run's own wins over the file's
   call r_pref_set('case', 'set before the file')
   call r_prefs_open('figure test app paths', LIVE)
   if (r_window_add('Controls', .true., .true., .true., .true.) /= 0) continue
   if (r_window_add('Plots', .true., .false., .true., .true.) /= 0) continue
   if (r_window_add('Log', .true., .true., .true., .true.) /= 0) continue
   if (r_window_add('Tmp###t', .false., .true., .true., .false.) /= 0) continue
   if (r_window_visible('Log', .true.)) continue
   if (r_window_visible('Tmp###t', .true.)) continue
   call r_layout_add('Plots only', 'Plots', .true.)
   call r_layout_add('Default', 'Controls'//achar(10)//'Plots'//achar(10)//'Log', .true.)
   if (r_layout_current(.true.) == '') continue
   call r_pref_get('case')
   call r_pref_get('multi')
   call r_pref_get('caf'//achar(195)//achar(169))
   call r_pref_get('early')
   call frames(s, 30)
   call app%destroy()
   endsubroutine read_back

   ! ---- comparisons and files ----------------------------------------------------------------------------------------
   function compare(a, b, what) result(same)
   !< Two logs equal, line by line (the first differences printed).
   integer,          intent(in) :: a, b !< Logs.
   character(len=*), intent(in) :: what !< The runs.
   logical                      :: same !< Equal.
   integer                      :: i, bad !< Line, differences.

   bad = 0
   do i = 1, min(nlog(a), nlog(b))
      if (len(lg(i, a)%s) == len(lg(i, b)%s)) then
         if (lg(i, a)%s == lg(i, b)%s) cycle
      endif
      bad = bad + 1
      if (bad <= 6) then
         write(error_unit, '(A,I0,A)') what//': line ', i, ' differs'
         write(error_unit, '(A)') '  C++:     '//lg(i, a)%s
         write(error_unit, '(A)') '  Fortran: '//lg(i, b)%s
      endif
   enddo
   same = bad == 0 .and. nlog(a) == nlog(b) .and. nlog(a) > 0
   write(output_unit, '(A,I0,A,I0,A,I0,A)') what//': ', nlog(a), ' and ', nlog(b), ' lines, ', bad, ' differ'
   if (a == 1) then ! the Fortran run's log, frames left out
      do i = 1, nlog(b)
         if (index(lg(i, b)%s, 'frame ') == 1) cycle
         write(output_unit, '(A)') '  | '//lg(i, b)%s
      enddo
   endif
   endfunction compare

   function read_bytes(path) result(bytes)
   !< A whole file (empty if missing).
   character(len=*), intent(in) :: path     !< File.
   integer(int8), allocatable   :: bytes(:) !< Contents.
   integer(int32)               :: u, n, ios !< Unit, size, status.

   allocate(bytes(0))
   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0_int32) return
   inquire(unit=u, size=n)
   deallocate(bytes)
   allocate(bytes(max(n, 0_int32)))
   if (n > 0_int32) read(u, iostat=ios) bytes
   close(u)
   endfunction read_bytes

   function same_file(a, b) result(same)
   !< Two files equal byte for byte (and not empty).
   character(len=*), intent(in) :: a, b !< Files.
   logical                      :: same !< Equal.
   integer(int8), allocatable   :: x(:), y(:) !< Contents.

   x = read_bytes(a)
   y = read_bytes(b)
   same = size(x) == size(y) .and. size(x) > 0
   if (same) same = all(x == y)
   write(output_unit, '(A,I0,A,I0,A,L1)') 'files '//a//' (', size(x), ' bytes), '//b//' (', size(y), &
                                          ' bytes): the same ', same
   endfunction same_file

   subroutine copy_file(a, b)
   !< `a` copied to `b`.
   character(len=*), intent(in) :: a, b !< Files.
   integer(int8), allocatable   :: x(:) !< Contents.
   integer(int32)               :: u    !< Unit.

   x = read_bytes(a)
   open(newunit=u, file=b, access='stream', form='unformatted', status='replace', action='write')
   if (size(x) > 0) write(u) x
   close(u)
   endsubroutine copy_file

   subroutine move_file(a, b)
   !< `a` copied to `b`, then removed.
   character(len=*), intent(in) :: a, b !< Files.

   call copy_file(a, b)
   call remove_file(a)
   endsubroutine move_file

   subroutine print_file(path)
   !< A file printed (its lines prefixed).
   character(len=*), intent(in) :: path !< File.
   integer(int8), allocatable   :: x(:) !< Contents.
   character(len=:), allocatable :: t   !< The file's text (no `t = t//c`: nvfortran 26.9 writes wrong text).
   integer                      :: i    !< Byte.
   integer                      :: b    !< First byte of the current line.

   x = read_bytes(path)
   allocate(character(len=size(x)) :: t)
   do i = 1, size(x)
      t(i:i) = achar(iand(int(x(i)), 255))
   enddo
   b = 1
   do i = 1, size(x)
      if (x(i) == 10_int8) then
         write(output_unit, '(A)') '  > '//t(b:i - 1)
         b = i + 1
      endif
   enddo
   endsubroutine print_file

   subroutine remove_file(path)
   !< Remove the file `path` if it exists.
   character(len=*), intent(in) :: path   !< File.
   integer(int32)               :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete', iostat=ios)
   endsubroutine remove_file
endprogram figure_test_app_paths
