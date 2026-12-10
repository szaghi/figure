!< figure_hub_leaves, the hub's pure leaves on the Fortran path, in Fortran: themes, last error, clock, frame, keys.
module figure_hub_leaves
!< figure_hub_leaves, the hub's pure leaves on the Fortran path, in Fortran: themes, last error, clock, frame, keys.
!<
!< szaghi/figure#15 G3, the hub map's H1. The same names, arguments, results and messages as src/paths/imgui/hub/ (the
!< native layer's C++: native/figure_theme.cpp and native/figure_native.cpp's leaves), here in Fortran:
!<
!< - the themes (figure_theme.cpp): the TOML subset of themes, looks and palettes (`hub_theme_parse`, into a
!<   `theme_def` of figure_hub_types), the palettes' contrast rule (`hub_theme_check_contrast`), the line palettes,
!<   the role names, WCAG luminance and contrast, the bundled sources (figure_hub_themes, generated from themes/ by
!<   scripts/gen_hub_themes.py);
!< - the last error (`fig_last_error`, `fig_set_last_error`): one message per thread, in SDL's thread-local storage;
!< - the clock (`fig_time`): seconds since the first call, `clock_gettime(CLOCK_MONOTONIC)` (SDL's performance
!<   counter on macOS and Windows, as the C++), the origin read once under an SDL atomic, any thread;
!< - the window frame's hit test (`frame_hit`, a pure function of the geometry) and the key names (`key_by_name`,
!<   `parse_chord` and its messages).
!<
!< The hub (native/figure_native.cpp, still C++ and still running every frame) reaches these through hooks that
!< `hub_attach` registers (`fig_set_hub_hooks`, `fig_set_theme_hooks`; current-path C++ that P27 deletes): from
!< `app%init*`, and at the first use of the last error from any thread (what a C++ failure left before then, on the
!< calling thread, is carried over). With them the hub's failures and fig_last_error are this store, its clock is this
!< one (one origin), its window frame and shortcuts use these tables, and its style engine parses and checks with
!< these procedures (the theme crossing as puts, figure_hub_types' `theme_emit` into the C++ sink). SDL_Quit (a window's
!< end) frees the calling thread's storage: the main thread's message (the thread of `app%init*`) is kept for it.
!<
!< Every procedure is `recursive` (threads call the last error and the clock; ifx keeps a non-recursive procedure's
!< locals in static memory). Number reading is libc's `strtod` and the luminance's power libc's `pow`, the C++'s own,
!< so that results agree to the bit; `%.2f` is formatted exactly (correctly rounded, ties to even, as glibc).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_f_procpointer, c_float,    &
                                        c_funloc, c_funptr, c_int, c_int64_t, c_intptr_t, c_loc, c_long, c_null_char, &
                                        c_null_ptr, c_ptr
use figure_c_native, only : FIG_ERR_ARGUMENT, FIG_OK, fig_last_error
use figure_cimgui_enums, only : ImGuiKey_0, ImGuiKey_A, ImGuiKey_Backspace, ImGuiKey_Delete, ImGuiKey_DownArrow,     &
                                ImGuiKey_End, ImGuiKey_Enter, ImGuiKey_Escape, ImGuiKey_F1, ImGuiKey_Home,          &
                                ImGuiKey_LeftArrow, ImGuiKey_None, ImGuiKey_PageDown, ImGuiKey_PageUp,              &
                                ImGuiKey_RightArrow, ImGuiKey_Space, ImGuiKey_Tab, ImGuiKey_UpArrow, ImGuiMod_Alt,  &
                                ImGuiMod_Ctrl, ImGuiMod_Mask_, ImGuiMod_Shift, ImGuiMod_Super
use figure_hub_themes, only : themes_count, themes_name, themes_text
use figure_hub_types, only : theme_color, theme_def, theme_entry, theme_add_entry, theme_add_key, theme_add_line, &
                             theme_emit, theme_put_fn, theme_reset, FRAME_BAR, FRAME_CLOSE, FRAME_GEOM_FLOATS,       &
                             FRAME_MAXIMIZE, FRAME_MENUS, FRAME_MINIMIZE, HIT_CLIENT, HIT_DRAG, HIT_RESIZE_BOTTOM,   &
                             HIT_RESIZE_BOTTOMLEFT, HIT_RESIZE_BOTTOMRIGHT, HIT_RESIZE_LEFT, HIT_RESIZE_RIGHT,       &
                             HIT_RESIZE_TOP, HIT_RESIZE_TOPLEFT, HIT_RESIZE_TOPRIGHT, LIST_IMGUI_COLORS,            &
                             LIST_IMGUI_VARS, LIST_IMPLOT_COLORS, LIST_IMPLOT_VARS, ROLE_ACCENT, ROLE_BACKGROUND,    &
                             ROLE_COUNT, ROLE_DIMMED_TEXT, ROLE_NAMES, ROLE_RAISED_SURFACE, ROLE_SELECTION,         &
                             ROLE_SURFACE, ROLE_TEXT, ROLE_TEXT_ON_ACCENT, THEME_PUT_ERROR
use figure_os_sdl, only : sdl_atomic_int, SDL_CompareAndSwapAtomicInt, SDL_GetAtomicInt, SDL_GetCurrentThreadID, &
                          SDL_GetPerformanceCounter, SDL_GetPerformanceFrequency, SDL_GetTLS, SDL_SetAtomicInt,    &
                          SDL_SetTLS

implicit none
private
public :: hub_attach
public :: hub_error_set, hub_error_get, hub_time, hub_frame_hit, hub_key_by_name, hub_parse_chord
public :: hub_theme_parse, hub_theme_check_contrast, hub_theme_line_palette, hub_theme_role_index, hub_theme_role_name
public :: hub_theme_luminance, hub_theme_contrast, hub_theme_count, hub_theme_name, hub_theme_text, hub_theme_find
public :: hub_theme_names

character(len=1), parameter :: LF = achar(10) !< Line feed.
#if defined(__FreeBSD__) || defined(__DragonFly__)
integer(c_int), parameter :: C_CLOCK_MONOTONIC = 4_c_int !< CLOCK_MONOTONIC (FreeBSD).
#elif defined(__NetBSD__) || defined(__OpenBSD__)
integer(c_int), parameter :: C_CLOCK_MONOTONIC = 3_c_int !< CLOCK_MONOTONIC (NetBSD, OpenBSD).
#else
integer(c_int), parameter :: C_CLOCK_MONOTONIC = 1_c_int !< CLOCK_MONOTONIC (Linux).
#endif

! A TOML value (figure_theme.cpp's value_t): a scalar, or an array of scalars.
integer, parameter :: V_STRING = 0 !< "text".
integer, parameter :: V_NUMBER = 1 !< A number.
integer, parameter :: V_BOOL   = 2 !< true, false (as 1, 0).
integer, parameter :: V_ARRAY  = 3 !< [v, v, ...].

type :: toml_scalar
   !< A scalar.
   integer                       :: kind = V_NUMBER     !< V_*.
   character(len=:), allocatable :: str                 !< A string's text ('' otherwise).
   real(c_double)                :: num = 0.0_c_double  !< A number, a boolean.
endtype toml_scalar

type :: toml_value
   !< A value.
   integer                        :: kind = V_NUMBER    !< V_*.
   character(len=:), allocatable  :: str                !< A string's text ('' otherwise).
   real(c_double)                 :: num = 0.0_c_double !< A number, a boolean.
   integer                        :: n = 0              !< An array's items.
   type(toml_scalar), allocatable :: items(:)           !< Its items (1:n).
endtype toml_value

type :: error_slot
   !< A thread's last error: its bytes, NUL-terminated (fig_last_error's pointer is into them).
   character(kind=c_char), allocatable :: text(:)  !< Message and NUL (room for more).
   integer(c_int)                      :: n = 0_c_int !< Its length [bytes].
endtype error_slot

type, bind(C) :: c_timespec
   !< struct timespec (64-bit POSIX: time_t and long).
   integer(c_long) :: tv_sec = 0_c_long  !< Seconds.
   integer(c_long) :: tv_nsec = 0_c_long !< Nanoseconds.
endtype c_timespec

type(sdl_atomic_int), target, save :: tls_error              !< SDL_TLSID of the threads' error_slot.
type(sdl_atomic_int), target, save :: attached               !< 1: the hooks were registered.
type(sdl_atomic_int), target, save :: clock_state            !< 0 no origin, 1 being read, 2 read.
integer(c_int64_t), volatile, save :: clock_origin = 0_c_int64_t    !< The first call's count.
integer(c_int64_t), volatile, save :: clock_frequency = 1_c_int64_t !< Counts per second.
integer(c_int64_t), volatile, save :: main_thread = 0_c_int64_t     !< The thread of app%init* (0 none yet).
type(error_slot), pointer, save    :: main_parked => null()         !< Its slot, freed by SDL_Quit's cleanup: kept.
character(kind=c_char), target, save :: no_error(1) = [c_null_char] !< fig_last_error's '' with no slot.

interface
   subroutine fig_set_hub_hooks(set_error, get_error, time, frame_hit, key_by_name) bind(C, name='fig_set_hub_hooks')
   !< The hub's leaves taken from here (NULL: its own C++).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: set_error   !< `void set_error(const char *msg, int len)`.
   type(c_funptr), value :: get_error   !< `const char *get_error(int *len)`.
   type(c_funptr), value :: time        !< `double time(void)`.
   type(c_funptr), value :: frame_hit   !< `int frame_hit(const float *geom, float x, float y)`.
   type(c_funptr), value :: key_by_name !< `int key_by_name(const char *name, int len)`.
   endsubroutine fig_set_hub_hooks

   subroutine fig_set_theme_hooks(parse, contrast) bind(C, name='fig_set_theme_hooks')
   !< figure_theme's parse and check_contrast taken from here (NULL: its own C++).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: parse    !< `fig_theme_parse_fn`.
   type(c_funptr), value :: contrast !< `fig_theme_contrast_fn`.
   endsubroutine fig_set_theme_hooks

   function c_strtod(s, endp) result(x) bind(C, name='strtod')
   !< libc's strtod.
   import :: c_char, c_double, c_ptr
   implicit none
   character(kind=c_char), intent(in)  :: s(*) !< NUL-terminated text.
   type(c_ptr),            intent(out) :: endp !< Where reading stopped.
   real(c_double)                      :: x    !< Value.
   endfunction c_strtod

   function c_pow(x, y) result(z) bind(C, name='pow')
   !< libm's pow.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Base.
   real(c_double), value :: y !< Exponent.
   real(c_double)        :: z !< x**y.
   endfunction c_pow

#if !defined(_WIN32) && !defined(__APPLE__)
   function c_clock_gettime(clock, ts) result(r) bind(C, name='clock_gettime')
   !< POSIX clock_gettime.
   import :: c_int, c_timespec
   implicit none
   integer(c_int),   value       :: clock !< Clock.
   type(c_timespec), intent(out) :: ts    !< Time.
   integer(c_int)                :: r     !< 0 on success.
   endfunction c_clock_gettime
#endif
endinterface

contains
   ! ---- the hooks ---------------------------------------------------------------------------------------------------

   recursive subroutine hub_attach(force)
   !< The hub's leaves taken from here (`fig_set_hub_hooks`, `fig_set_theme_hooks`), from `app%init*` (its thread is the
   !< main thread, whose message SDL_Quit's cleanup must not lose): once, or again with `force` (after the hooks were
   !< set to NULL, as figure_test_hub_leaves_paths does to run the C++).
   logical, intent(in), optional :: force !< Register even if done before.

   main_thread = SDL_GetCurrentThreadID()
   call attach_hooks(force)
   endsubroutine hub_attach

   recursive subroutine attach_hooks(force)
   !< The hooks registered, once (or again with `force`); the calling thread's C++ message carried over first.
   logical, intent(in), optional :: force !< Register even if done before.
   logical                       :: again !< Register.
   character(len=:), allocatable :: msg   !< The C++'s message.
   type(c_ptr)                   :: p     !< Its bytes.
   integer(c_int)                :: n     !< Its length.

   again = SDL_CompareAndSwapAtomicInt(attached, 0_c_int, 1_c_int)
   if (present(force)) again = again .or. force
   if (.not. again) return
   p = fig_last_error(n)
   call copy_c_text(p, n, msg)
   if (len(msg) > 0) call error_store(msg)
   call fig_set_hub_hooks(c_funloc(set_error_hook), c_funloc(get_error_hook), c_funloc(time_hook), &
                          c_funloc(frame_hit_hook), c_funloc(key_hook))
   call fig_set_theme_hooks(c_funloc(parse_hook), c_funloc(contrast_hook))
   endsubroutine attach_hooks

   recursive subroutine set_error_hook(msg, msg_len) bind(C)
   !< The hub's fig_set_last_error.
   character(kind=c_char), intent(in) :: msg(*)  !< Message.
   integer(c_int),         value      :: msg_len !< Its length.
   character(len=:), allocatable      :: text    !< It.
   integer                            :: i       !< Byte.

   allocate(character(len=max(msg_len, 0_c_int)) :: text)
   do i = 1, len(text)
      text(i:i) = msg(i)
   enddo
   call error_store(text)
   endsubroutine set_error_hook

   recursive function get_error_hook(n) result(p) bind(C)
   !< The hub's fig_last_error: the calling thread's message (valid until its next one).
   integer(c_int), intent(out) :: n    !< Its length.
   type(c_ptr)                 :: p    !< Its bytes, NUL-terminated.
   type(error_slot), pointer   :: slot !< The thread's.

   slot => error_slot_of(.false.)
   if (associated(slot)) then
      n = slot%n
      p = text_address(slot%text) ! not c_loc(slot%text(1)): nvfortran 26.9 refuses it through the pointer (S-0468)
   else
      n = 0_c_int
      p = c_loc(no_error(1))
   endif
   endfunction get_error_hook

   recursive function text_address(text) result(p)
   !< The address of a slot's bytes (the actual argument is a target: a component of a pointer's target).
   character(kind=c_char), target, intent(in) :: text(:) !< The bytes.
   type(c_ptr)                                :: p       !< Their address.

   p = c_loc(text(1))
   endfunction text_address

   recursive function time_hook() result(seconds) bind(C)
   !< The hub's fig_time.
   real(c_double) :: seconds !< Seconds since the first call.

   seconds = hub_time()
   endfunction time_hook

   recursive function frame_hit_hook(geom, x, y) result(hit) bind(C)
   !< The hub's frame_hit.
   real(c_float),  intent(in) :: geom(FRAME_GEOM_FLOATS) !< The geometry, packed.
   real(c_float),  value      :: x                       !< Abscissa.
   real(c_float),  value      :: y                       !< Ordinate.
   integer(c_int)             :: hit                     !< HIT_*.

   hit = hub_frame_hit(geom, x, y)
   endfunction frame_hit_hook

   recursive function key_hook(name, name_len) result(key) bind(C)
   !< The hub's key_by_name.
   character(kind=c_char), intent(in) :: name(*)  !< Name.
   integer(c_int),         value      :: name_len !< Its length.
   integer(c_int)                     :: key      !< ImGuiKey (ImGuiKey_None unknown).
   character(len=:), allocatable      :: text     !< The name.
   integer                            :: i        !< Byte.

   allocate(character(len=max(name_len, 0_c_int)) :: text)
   do i = 1, len(text)
      text(i:i) = name(i)
   enddo
   key = hub_key_by_name(text)
   endfunction key_hook

   recursive function parse_hook(text, text_len, where, where_len, put, ctx) result(ok) bind(C)
   !< figure_theme::parse: the theme emitted into the C++'s sink, or the message (THEME_PUT_ERROR); 1 parsed.
   character(kind=c_char), intent(in) :: text(*)   !< Text.
   integer(c_int),         value      :: text_len  !< Its length.
   character(kind=c_char), intent(in) :: where(*)  !< The messages' prefix (a file).
   integer(c_int),         value      :: where_len !< Its length.
   type(c_funptr),         value      :: put       !< `fig_theme_put_fn`.
   type(c_ptr),            value      :: ctx       !< Its sink.
   integer(c_int)                     :: ok        !< 1 parsed, 0 not.
   type(theme_def)                    :: theme     !< The theme.
   character(len=:), allocatable      :: err       !< The message.

   ok = 0_c_int
   if (hub_theme_parse(chars_of(text, text_len), chars_of(where, where_len), theme, err)) ok = 1_c_int
   if (ok == 1_c_int) then
      call theme_emit(theme, put, ctx)
   else
      call put_error(put, ctx, err)
   endif
   endfunction parse_hook

   recursive function contrast_hook(rgba, put, ctx) result(ok) bind(C)
   !< figure_theme::check_contrast: 1 passed, 0 with the message (THEME_PUT_ERROR).
   real(c_float),  intent(in)    :: rgba(4 * ROLE_COUNT) !< The roles' RGBA.
   type(c_funptr), value         :: put                  !< `fig_theme_put_fn`.
   type(c_ptr),    value         :: ctx                  !< Its sink.
   integer(c_int)                :: ok                   !< 1 passed, 0 not.
   type(theme_color)             :: roles(0:ROLE_COUNT - 1) !< The roles.
   character(len=:), allocatable :: err                  !< The message.
   integer                       :: r                    !< Role.

   do r = 0, ROLE_COUNT - 1
      roles(r) = theme_color(rgba(4 * r + 1), rgba(4 * r + 2), rgba(4 * r + 3), rgba(4 * r + 4))
   enddo
   ok = 1_c_int
   if (.not. hub_theme_check_contrast(roles, err)) then
      ok = 0_c_int
      call put_error(put, ctx, err)
   endif
   endfunction contrast_hook

   recursive subroutine put_error(put, ctx, err)
   !< A message put (THEME_PUT_ERROR).
   type(c_funptr),   intent(in)     :: put  !< `fig_theme_put_fn`.
   type(c_ptr),      intent(in)     :: ctx  !< Its sink.
   character(len=*), intent(in)     :: err  !< Message.
   procedure(theme_put_fn), pointer :: p    !< The put.
   character(kind=c_char)           :: buf(max(len(err), 1)) !< Its bytes.
   real(c_double)                   :: none(1) !< No numbers.
   integer                          :: i    !< Byte.

   call c_f_procpointer(put, p)
   buf(1) = ' '
   do i = 1, len(err)
      buf(i) = err(i:i)
   enddo
   none = 0.0_c_double
   call p(ctx, THEME_PUT_ERROR, 0_c_int, buf, len(err, c_int), none, 0_c_int)
   endsubroutine put_error

   ! ---- the last error ----------------------------------------------------------------------------------------------

   recursive subroutine hub_error_set(msg)
   !< The calling thread's last error (`fig_set_last_error`).
   character(len=*), intent(in) :: msg !< Message.

   if (SDL_GetAtomicInt(attached) == 0_c_int) call attach_hooks()
   call error_store(msg)
   endsubroutine hub_error_set

   recursive subroutine hub_error_get(msg)
   !< The calling thread's last error (`fig_last_error`). A subroutine, not a function: gfortran keeps the length of a
   !< deferred-length function result in static storage, which threads calling at once would share.
   character(len=:), allocatable, intent(out) :: msg  !< Message.
   type(error_slot), pointer                  :: slot !< The thread's.
   integer                                    :: i    !< Byte.

   if (SDL_GetAtomicInt(attached) == 0_c_int) call attach_hooks()
   slot => error_slot_of(.false.)
   if (.not. associated(slot)) then
      allocate(character(len=0) :: msg)
      return
   endif
   allocate(character(len=slot%n) :: msg)
   do i = 1, slot%n
      msg(i:i) = slot%text(i)
   enddo
   endsubroutine hub_error_get

   recursive subroutine error_store(msg)
   !< `msg` into the calling thread's slot.
   character(len=*), intent(in)        :: msg  !< Message.
   type(error_slot), pointer           :: slot !< The thread's.
   character(kind=c_char), allocatable :: room(:) !< A larger buffer.
   integer                             :: i    !< Byte.

   slot => error_slot_of(.true.)
   if (.not. associated(slot)) return
   if (size(slot%text) < len(msg) + 1) then
      allocate(room(max(len(msg) + 1, 2 * size(slot%text))))
      call move_alloc(room, slot%text)
   endif
   do i = 1, len(msg)
      slot%text(i) = msg(i:i)
   enddo
   slot%text(len(msg) + 1) = c_null_char
   slot%n = len(msg, c_int)
   endsubroutine error_store

   recursive function error_slot_of(create) result(slot)
   !< The calling thread's slot (null when it has none and `create` is false).
   logical, intent(in)       :: create !< Make it if missing.
   type(error_slot), pointer :: slot   !< Slot.
   type(c_ptr)               :: p      !< SDL's value.
   logical                   :: ok     !< Stored.

   slot => null()
   p = SDL_GetTLS(tls_error)
   if (c_associated(p)) then
      call c_f_pointer(p, slot)
      return
   endif
   if (associated(main_parked)) then ! after SDL_Quit's cleanup: the main thread's slot back
      if (SDL_GetCurrentThreadID() == main_thread) then
         slot => main_parked
         main_parked => null()
         ok = SDL_SetTLS(tls_error, c_loc(slot), c_funloc(error_slot_end))
         return
      endif
   endif
   if (.not. create) return
   allocate(slot)
   allocate(slot%text(64))
   slot%text(1) = c_null_char
   slot%n = 0_c_int
   ok = SDL_SetTLS(tls_error, c_loc(slot), c_funloc(error_slot_end))
   if (.not. ok) then
      deallocate(slot)
      slot => null()
   endif
   endfunction error_slot_of

   recursive subroutine error_slot_end(p) bind(C)
   !< SDL's cleanup of a thread's slot: at a thread's end, freed; at SDL_Quit on the main thread, kept for it.
   type(c_ptr), value        :: p    !< The slot.
   type(error_slot), pointer :: slot !< It.

   if (.not. c_associated(p)) return
   call c_f_pointer(p, slot)
   if (main_thread /= 0_c_int64_t .and. SDL_GetCurrentThreadID() == main_thread) then
      if (associated(main_parked)) deallocate(main_parked)
      main_parked => slot
      return
   endif
   deallocate(slot)
   endsubroutine error_slot_end

   ! ---- the clock ---------------------------------------------------------------------------------------------------

   recursive function hub_time() result(seconds)
   !< Seconds since the first call (`fig_time`): CLOCK_MONOTONIC (SDL's performance counter on macOS and Windows);
   !< whole seconds and the rest apart, as the C++ (a double holds the count exactly only up to 2**53 ticks).
   real(c_double)     :: seconds !< Seconds.
   integer(c_int64_t) :: ticks   !< Since the origin.
   integer(c_int64_t) :: f       !< Frequency.
   integer(c_int)     :: old     !< Previous state.

   if (SDL_GetAtomicInt(clock_state) /= 2_c_int) then
      if (SDL_CompareAndSwapAtomicInt(clock_state, 0_c_int, 1_c_int)) then
         f = counter_frequency()
         if (f == 0_c_int64_t) f = 1_c_int64_t
         clock_frequency = f
         clock_origin = counter()
         old = SDL_SetAtomicInt(clock_state, 2_c_int)
      else
         do while (SDL_GetAtomicInt(clock_state) /= 2_c_int)
         enddo
      endif
   endif
   ticks = counter() - clock_origin
   f = clock_frequency
   seconds = real(ticks / f, c_double) + real(mod(ticks, f), c_double) / real(f, c_double)
   endfunction hub_time

   recursive function counter() result(ticks)
   !< The clock's count.
   integer(c_int64_t) :: ticks !< Count.
#if !defined(_WIN32) && !defined(__APPLE__)
   type(c_timespec)   :: ts    !< Now.
   integer(c_int)     :: r     !< Status.

   r = c_clock_gettime(C_CLOCK_MONOTONIC, ts)
   ticks = int(ts%tv_sec, c_int64_t) * 1000000000_c_int64_t + int(ts%tv_nsec, c_int64_t)
#else
   ticks = SDL_GetPerformanceCounter()
#endif
   endfunction counter

   recursive function counter_frequency() result(hz)
   !< The clock's counts per second.
   integer(c_int64_t) :: hz !< Counts per second.

#if !defined(_WIN32) && !defined(__APPLE__)
   hz = 1000000000_c_int64_t
#else
   hz = SDL_GetPerformanceFrequency()
#endif
   endfunction counter_frequency

   ! ---- the window frame and the keys -------------------------------------------------------------------------------

   pure recursive function hub_frame_hit(geom, x, y) result(hit)
   !< The window frame's hit-test class of (x, y) (`frame_hit`): the edges and corners resize (none when maximized; a
   !< corner takes twice the edge's thickness along each side), the buttons and the menus are the program's, the rest
   !< of the bar drags the window, everything else is the program's.
   real(c_float), intent(in) :: geom(FRAME_GEOM_FLOATS) !< valid, width, height, border, maximized, the parts' rects.
   real(c_float), intent(in) :: x                       !< Abscissa [pixels].
   real(c_float), intent(in) :: y                       !< Ordinate [pixels].
   integer(c_int)            :: hit                     !< HIT_*.
   real(c_float)             :: b, c                    !< Edge, corner.
   logical                   :: l, r, t, d              !< On an edge.
   logical                   :: lc, rc, tc, dc          !< In a corner's reach.
   integer                   :: k                       !< Part.
   integer(c_int), parameter :: CLIENT_PARTS(4) = [FRAME_MINIMIZE, FRAME_MAXIMIZE, FRAME_CLOSE, FRAME_MENUS] !< Parts.

   hit = HIT_CLIENT
   if (geom(1) == 0.0_c_float) return
   if (geom(5) == 0.0_c_float) then
      b = geom(4)
      c = 2.0_c_float * geom(4)
      l = x < b
      r = x >= geom(2) - b
      t = y < b
      d = y >= geom(3) - b
      lc = x < c
      rc = x >= geom(2) - c
      tc = y < c
      dc = y >= geom(3) - c
      if ((t .and. lc) .or. (l .and. tc)) then
         hit = HIT_RESIZE_TOPLEFT
      elseif ((t .and. rc) .or. (r .and. tc)) then
         hit = HIT_RESIZE_TOPRIGHT
      elseif ((d .and. lc) .or. (l .and. dc)) then
         hit = HIT_RESIZE_BOTTOMLEFT
      elseif ((d .and. rc) .or. (r .and. dc)) then
         hit = HIT_RESIZE_BOTTOMRIGHT
      elseif (t) then
         hit = HIT_RESIZE_TOP
      elseif (d) then
         hit = HIT_RESIZE_BOTTOM
      elseif (l) then
         hit = HIT_RESIZE_LEFT
      elseif (r) then
         hit = HIT_RESIZE_RIGHT
      endif
      if (hit /= HIT_CLIENT) return
   endif
   do k = 1, 4
      if (part_contains(geom, CLIENT_PARTS(k), x, y)) return
   enddo
   if (part_contains(geom, FRAME_BAR, x, y)) hit = HIT_DRAG
   endfunction hub_frame_hit

   pure recursive function part_contains(geom, part, x, y) result(inside)
   !< (x, y) in a part's rectangle (x0 <= x < x1, y0 <= y < y1).
   real(c_float),  intent(in) :: geom(FRAME_GEOM_FLOATS) !< Geometry.
   integer(c_int), intent(in) :: part                    !< FRAME_*.
   real(c_float),  intent(in) :: x                       !< Abscissa.
   real(c_float),  intent(in) :: y                       !< Ordinate.
   logical                    :: inside                  !< Inside.
   integer                    :: o                       !< Its x0's index.

   o = 6 + 4 * part
   inside = x >= geom(o) .and. x < geom(o + 2) .and. y >= geom(o + 1) .and. y < geom(o + 3)
   endfunction part_contains

   pure recursive function hub_key_by_name(name) result(key)
   !< A key by name (`key_by_name`): a-z, 0-9, f1-f12 (`f` and what C's atoi reads), enter, tab, backspace, delete,
   !< escape, space, left, right, up, down, home, end, pageup, pagedown, ctrl, shift, alt, super; ImGuiKey_None unknown.
   character(len=*), intent(in) :: name !< Name (compared exactly: no blank padding).
   integer(c_int)               :: key  !< ImGuiKey.
   integer                      :: ch   !< A character's code.
   integer                      :: k    !< The function key's number.
   integer, parameter           :: NAMED = 18 !< Named keys.
   character(len=9), parameter  :: NAMES(NAMED) = [character(len=9) :: 'enter', 'tab', 'backspace', 'delete',     &
      'escape', 'space', 'left', 'right', 'up', 'down', 'home', 'end', 'pageup', 'pagedown', 'ctrl', 'shift', 'alt', &
      'super'] !< Their names (blank-padded).
   integer(c_int), parameter    :: KEYS(NAMED) = [ImGuiKey_Enter, ImGuiKey_Tab, ImGuiKey_Backspace, ImGuiKey_Delete,  &
      ImGuiKey_Escape, ImGuiKey_Space, ImGuiKey_LeftArrow, ImGuiKey_RightArrow, ImGuiKey_UpArrow, ImGuiKey_DownArrow,  &
      ImGuiKey_Home, ImGuiKey_End, ImGuiKey_PageUp, ImGuiKey_PageDown, ImGuiMod_Ctrl, ImGuiMod_Shift, ImGuiMod_Alt,    &
      ImGuiMod_Super] !< Their keys.

   key = ImGuiKey_None
   if (len(name) == 1) then
      ch = iachar(name(1:1))
      if (ch >= iachar('a') .and. ch <= iachar('z')) then
         key = ImGuiKey_A + int(ch - iachar('a'), c_int)
         return
      endif
      if (ch >= iachar('0') .and. ch <= iachar('9')) then
         key = ImGuiKey_0 + int(ch - iachar('0'), c_int)
         return
      endif
   endif
   if (len(name) >= 2 .and. len(name) <= 3) then
      if (name(1:1) == 'f') then
         k = c_atoi(name(2:))
         if (k >= 1 .and. k <= 12) then
            key = ImGuiKey_F1 + int(k - 1, c_int)
            return
         endif
      endif
   endif
   do k = 1, NAMED
      if (same(name, trim(NAMES(k)))) then
         key = KEYS(k)
         return
      endif
   enddo
   endfunction hub_key_by_name

   pure recursive function c_atoi(s) result(v)
   !< C's atoi of a short text: blanks skipped (isspace), a sign, the digits that follow; 0 when none.
   character(len=*), intent(in) :: s    !< Text.
   integer                      :: v    !< Value.
   integer                      :: i    !< Character.
   integer                      :: sgn  !< Sign.

   v = 0
   sgn = 1
   i = 1
   do while (i <= len(s))
      if (.not. is_space(s(i:i))) exit
      i = i + 1
   enddo
   if (i <= len(s)) then
      if (s(i:i) == '+' .or. s(i:i) == '-') then
         if (s(i:i) == '-') sgn = -1
         i = i + 1
      endif
   endif
   do while (i <= len(s))
      if (s(i:i) < '0' .or. s(i:i) > '9') exit
      v = 10 * v + (iachar(s(i:i)) - iachar('0'))
      i = i + 1
   enddo
   v = sgn * v
   endfunction c_atoi

   recursive function hub_parse_chord(keys, who, chord) result(status)
   !< A key chord from its name (`parse_chord`): modifiers and one key by `hub_key_by_name`'s names, joined by '+';
   !< FIG_ERR_ARGUMENT with the message (naming `who`) as the last error otherwise.
   character(len=*), intent(in)  :: keys   !< Name ('ctrl+s', 'escape').
   character(len=*), intent(in)  :: who    !< The procedure, for the message.
   integer(c_int),   intent(out) :: chord  !< Chord (0 on a failure).
   integer(c_int)                :: status !< FIG_OK or FIG_ERR_ARGUMENT.
   integer(c_int)                :: mods   !< Modifiers.
   integer(c_int)                :: key    !< The key.
   integer(c_int)                :: k      !< A part's key.
   integer                       :: a, e   !< A part's start, its end (the '+' or past the text).

   chord = 0_c_int
   mods = 0_c_int
   key = ImGuiKey_None
   a = 1
   do while (a <= len(keys) + 1)
      e = index(keys(a:), '+')
      if (e == 0) then
         e = len(keys) + 1
      else
         e = a + e - 1
      endif
      k = hub_key_by_name(keys(a:e - 1))
      if (k == ImGuiKey_None) then
         status = fail_argument(who//': unknown key "'//keys(a:e - 1)//'" in "'//keys//'"')
         return
      endif
      if (iand(k, ImGuiMod_Mask_) /= 0_c_int) then
         mods = ior(mods, k)
      else
         if (key /= ImGuiKey_None) then
            status = fail_argument(who//': more than one key in "'//keys//'"')
            return
         endif
         key = k
      endif
      a = e + 1
   enddo
   if (key == ImGuiKey_None) then
      status = fail_argument(who//': no key besides the modifiers in "'//keys//'"')
      return
   endif
   chord = ior(mods, key)
   status = FIG_OK
   endfunction hub_parse_chord

   recursive function fail_argument(msg) result(status)
   !< `msg` as the last error; FIG_ERR_ARGUMENT.
   character(len=*), intent(in) :: msg    !< Message.
   integer(c_int)               :: status !< FIG_ERR_ARGUMENT.

   call hub_error_set(msg)
   status = FIG_ERR_ARGUMENT
   endfunction fail_argument

   ! ---- themes: the tables ------------------------------------------------------------------------------------------

   pure recursive function hub_theme_role_index(name) result(r)
   !< A role's index (from 0) by name; -1 unknown.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: r    !< Index.
   integer(c_int)               :: k    !< Role.

   r = -1_c_int
   do k = 0_c_int, ROLE_COUNT - 1_c_int
      if (same(name, trim(ROLE_NAMES(k)))) then
         r = k
         return
      endif
   enddo
   endfunction hub_theme_role_index

   pure recursive function hub_theme_role_name(r) result(name)
   !< A role's name ('' out of range).
   integer(c_int), intent(in)    :: r    !< Index, from 0.
   character(len=:), allocatable :: name !< Name.

   name = ''
   if (r >= 0_c_int .and. r < ROLE_COUNT) name = trim(ROLE_NAMES(r))
   endfunction hub_theme_role_name

   recursive function hub_theme_line_palette(name, lines) result(ok)
   !< A named line palette ("okabe-ito": Okabe and Ito's colour-blind-safe set, its black left out); false unknown
   !< (`lines` then untouched).
   character(len=*),               intent(in)    :: name     !< Name.
   type(theme_color), allocatable, intent(inout) :: lines(:) !< Its colours.
   logical                                       :: ok       !< Known.
   character(len=7), parameter :: OKABE_ITO(7) = [character(len=7) :: '#e69f00', '#56b4e9', '#009e73', '#f0e442', &
                                                  '#0072b2', '#d55e00', '#cc79a7'] !< The colours.
   integer                                       :: i        !< Colour.

   ok = same(name, 'okabe-ito')
   if (.not. ok) return
   if (allocated(lines)) deallocate(lines)
   allocate(lines(size(OKABE_ITO)))
   do i = 1, size(OKABE_ITO)
      if (.not. hex_color(OKABE_ITO(i), lines(i))) lines(i) = theme_color()
   enddo
   endfunction hub_theme_line_palette

   recursive function hub_theme_luminance(c) result(y)
   !< WCAG 2 relative luminance of an opaque colour.
   type(theme_color), intent(in) :: c !< Colour.
   real(c_double)                :: y !< Luminance.

   y = (0.2126_c_double * lin(c%r) + 0.7152_c_double * lin(c%g)) + 0.0722_c_double * lin(c%b)
   endfunction hub_theme_luminance

   recursive function lin(v) result(w)
   !< An sRGB component, linear.
   real(c_float), intent(in) :: v !< Component.
   real(c_double)            :: w !< Linear.
   real(c_double)            :: x !< It, double.

   x = real(v, c_double)
   if (x <= 0.04045_c_double) then
      w = x / 12.92_c_double
   else
      w = c_pow((x + 0.055_c_double) / 1.055_c_double, 2.4_c_double)
   endif
   endfunction lin

   recursive function hub_theme_contrast(a, b) result(ratio)
   !< WCAG 2 contrast ratio (1 to 21) of opaque colours.
   type(theme_color), intent(in) :: a     !< A colour.
   type(theme_color), intent(in) :: b     !< Another.
   real(c_double)                :: ratio !< Ratio.
   real(c_double)                :: la, lb !< Luminances.

   la = hub_theme_luminance(a)
   lb = hub_theme_luminance(b)
   ratio = (max(la, lb) + 0.05_c_double) / (min(la, lb) + 0.05_c_double)
   endfunction hub_theme_contrast

   recursive function hub_theme_check_contrast(roles, err) result(ok)
   !< The palettes' contrast rule: text on background, surface, raised surface and selection >= 4.5:1, dimmed text on
   !< background >= 3:1, text on accent >= 4.5:1; false with `err` naming the first failing pair and its ratio.
   type(theme_color),             intent(in)  :: roles(0:ROLE_COUNT - 1) !< Roles.
   character(len=:), allocatable, intent(out) :: err                     !< Message ('' passed).
   logical                                    :: ok                      !< Passed.
   integer(c_int), parameter :: FG(6) = [ROLE_TEXT, ROLE_TEXT, ROLE_TEXT, ROLE_TEXT, ROLE_DIMMED_TEXT, &
                                         ROLE_TEXT_ON_ACCENT] !< Foregrounds.
   integer(c_int), parameter :: BG(6) = [ROLE_BACKGROUND, ROLE_SURFACE, ROLE_RAISED_SURFACE, ROLE_SELECTION, &
                                         ROLE_BACKGROUND, ROLE_ACCENT] !< Backgrounds.
   real(c_double), parameter :: LOW(6) = [4.5_c_double, 4.5_c_double, 4.5_c_double, 4.5_c_double, 3.0_c_double, &
                                          4.5_c_double] !< Minima.
   integer                                    :: p                       !< Pair.
   real(c_double)                             :: r                       !< Ratio.

   ok = .true.
   err = ''
   do p = 1, 6
      r = hub_theme_contrast(roles(FG(p)), roles(BG(p)))
      if (r < LOW(p)) then
         ok = .false.
         err = trim(ROLE_NAMES(FG(p)))//' on '//trim(ROLE_NAMES(BG(p)))//' is '//fixed(r, 2)//':1, below '// &
               fixed(LOW(p), 1)//':1 ('//hex_rgb(roles(FG(p)))//' on '//hex_rgb(roles(BG(p)))//')'
         return
      endif
   enddo
   endfunction hub_theme_check_contrast

   pure recursive function fixed(x, nd) result(s)
   !< printf's `%.Nf` (N = nd) of a finite x >= 0 with nd <= 2: correctly rounded, ties to even (glibc's).
   real(c_double), intent(in)    :: x      !< Value.
   integer,        intent(in)    :: nd     !< Decimals (0 to 2).
   character(len=:), allocatable :: s      !< Text.
   integer(c_int64_t)            :: m      !< x's significand, as an integer.
   integer                       :: e      !< x = m * 2**e.
   integer(c_int64_t)            :: big    !< m * 10**nd.
   integer(c_int64_t)            :: q      !< Rounded x * 10**nd.
   integer(c_int64_t)            :: rest   !< What the shift drops.
   integer(c_int64_t)            :: half   !< Half the unit dropped.
   integer(c_int64_t)            :: p10    !< 10**nd.
   character(len=24)             :: buf    !< Integer part.
   character(len=4)              :: frac   !< Decimals.

   p10 = 10_c_int64_t**nd
   if (x == 0.0_c_double) then
      q = 0_c_int64_t
   else
      m = int(scale(fraction(x), digits(x)), c_int64_t)
      e = exponent(x) - digits(x)
      big = m * p10
      if (e >= 0) then
         q = big * 2_c_int64_t**e
      elseif (-e >= 62) then
         q = 0_c_int64_t
      else
         q = shiftr(big, -e)
         rest = big - shiftl(q, -e)
         half = shiftl(1_c_int64_t, -e - 1)
         if (rest > half .or. (rest == half .and. btest(q, 0))) q = q + 1_c_int64_t
      endif
   endif
   write(buf, '(I0)') q / p10
   if (nd == 0) then
      s = trim(buf)
      return
   endif
   write(frac, '(I4.4)') mod(q, p10)
   s = trim(buf)//'.'//frac(5 - nd:4)
   endfunction fixed

   pure recursive function hex_rgb(c) result(s)
   !< "#rrggbb" of a colour (printf's %02x of lround(component * 255)).
   type(theme_color), intent(in) :: c !< Colour.
   character(len=:), allocatable :: s !< Text.

   s = '#'//hex2(nint(c%r * 255.0_c_float))//hex2(nint(c%g * 255.0_c_float))//hex2(nint(c%b * 255.0_c_float))
   endfunction hex_rgb

   pure recursive function hex2(i) result(s)
   !< printf's "%02x" of an int (unsigned, lowercase, at least 2 digits).
   integer, intent(in)           :: i    !< Value.
   character(len=:), allocatable :: s    !< Text.
   character(len=16), parameter  :: DIGITS = '0123456789abcdef' !< Hex digits.
   integer(c_int64_t)            :: u    !< Unsigned value.
   character(len=8)              :: buf  !< Digits, from the right.
   integer                       :: n    !< Digits written.
   integer                       :: d    !< A digit.

   u = int(i, c_int64_t)
   if (u < 0_c_int64_t) u = u + 4294967296_c_int64_t
   n = 0
   do
      d = int(mod(u, 16_c_int64_t))
      buf(8 - n:8 - n) = DIGITS(d + 1:d + 1)
      n = n + 1
      u = u / 16_c_int64_t
      if (u == 0_c_int64_t .and. n >= 2) exit
   enddo
   s = buf(9 - n:8)
   endfunction hex2

   pure recursive function hub_theme_count(kind) result(n)
   !< The bundled sources of a kind (THEME_KIND_*).
   integer(c_int), intent(in) :: kind !< Kind.
   integer(c_int)             :: n    !< Sources.

   n = int(themes_count(kind), c_int)
   endfunction hub_theme_count

   pure recursive function hub_theme_name(kind, i) result(name)
   !< A bundled source's name (i from 0; '' out of range).
   integer(c_int), intent(in)    :: kind !< Kind.
   integer(c_int), intent(in)    :: i    !< Source.
   character(len=:), allocatable :: name !< Name.

   name = themes_name(kind, i)
   endfunction hub_theme_name

   pure recursive function hub_theme_text(kind, i) result(text)
   !< A bundled source's text (i from 0; '' out of range).
   integer(c_int), intent(in)    :: kind !< Kind.
   integer(c_int), intent(in)    :: i    !< Source.
   character(len=:), allocatable :: text !< Text.

   text = themes_text(kind, i)
   endfunction hub_theme_text

   recursive function hub_theme_find(kind, name, found) result(text)
   !< A bundled source's text by name (`look_text`, `palette_text`); found false (and '') if unknown.
   integer(c_int),   intent(in)  :: kind  !< Kind.
   character(len=*), intent(in)  :: name  !< Name.
   logical,          intent(out) :: found !< Known.
   character(len=:), allocatable :: text  !< Text.
   integer(c_int)                :: i     !< Source.

   found = .false.
   text = ''
   do i = 0_c_int, int(themes_count(kind), c_int) - 1_c_int
      if (same(name, themes_name(kind, i))) then
         found = .true.
         text = themes_text(kind, i)
         return
      endif
   enddo
   endfunction hub_theme_find

   pure recursive function hub_theme_names(kind) result(names)
   !< A kind's names joined by ", " (`look_names`, `palette_names`; the themes' as the hub's builtin_style_names).
   integer(c_int), intent(in)    :: kind  !< Kind.
   character(len=:), allocatable :: names !< Names.
   integer(c_int)                :: i     !< Source.

   names = ''
   do i = 0_c_int, int(themes_count(kind), c_int) - 1_c_int
      if (i > 0_c_int) names = names//', '
      names = names//themes_name(kind, i)
   enddo
   endfunction hub_theme_names

   ! ---- themes: the parser ------------------------------------------------------------------------------------------

   recursive function hub_theme_parse(text, where, theme, err) result(ok)
   !< Parse a theme, look or palette (`figure_theme::parse`); false with `err` ("where:N: ...") at the first error.
   character(len=*),              intent(in)  :: text    !< Text.
   character(len=*),              intent(in)  :: where   !< The messages' prefix (a file name).
   type(theme_def),               intent(out) :: theme   !< Theme (its defaults, then what the text gives).
   character(len=:), allocatable, intent(out) :: err     !< Message ('' parsed).
   logical                                    :: ok      !< Parsed.
   character(len=:), allocatable              :: section !< The section in effect ('' top level).
   character(len=:), allocatable              :: line    !< A line, its comment stripped and trimmed.
   character(len=:), allocatable              :: key     !< Its key.
   type(toml_value)                           :: v       !< Its value.
   type(theme_entry)                          :: e       !< An entry.
   type(theme_color)                          :: c       !< A colour.
   type(theme_color), allocatable             :: pal(:)  !< A line palette.
   integer                                    :: pos     !< The next line's start.
   integer                                    :: nl      !< Its end.
   integer                                    :: lineno  !< Its number.
   integer                                    :: eq      !< The '='.
   integer                                    :: i       !< Item.
   integer(c_int)                             :: r       !< A role.
   integer(c_int)                             :: list    !< A list.
   character(len=:), allocatable              :: names   !< The roles' names.

   call theme_reset(theme)
   err = ''
   ok = .false.
   section = ''
   pos = 1
   lineno = 0
   do while (pos <= len(text) + 1)
      nl = index(text(pos:), LF)
      if (nl == 0) then
         line = trim_ws(strip_comment(text(pos:)))
         pos = len(text) + 2
      else
         line = trim_ws(strip_comment(text(pos:pos + nl - 2)))
         pos = pos + nl
      endif
      lineno = lineno + 1
      if (len(line) == 0) cycle
      if (line(1:1) == '[' .and. line(len(line):len(line)) == ']' .and. index(line, '=') == 0) then
         section = trim_ws(line(2:len(line) - 1))
         if (.not. (same(section, 'imgui.colors') .or. same(section, 'imgui.vars') .or.                  &
                    same(section, 'implot.colors') .or. same(section, 'implot.vars') .or.                &
                    same(section, 'palette') .or. same(section, 'figure.vars'))) then
            err = fail_at(where, lineno, 'unknown section ['//section//'] (palette, imgui.colors, imgui.vars, '// &
                          'implot.colors, implot.vars, figure.vars)')
            return
         endif
         if (same(section, 'palette')) theme%has_palette_table = .true.
         call theme_add_key(theme, '['//section//']')
         cycle
      endif
      eq = index(line, '=')
      if (eq == 0) then
         err = fail_at(where, lineno, 'expected name = value')
         return
      endif
      key = trim_ws(line(1:eq - 1))
      if (len(key) == 0) then
         err = fail_at(where, lineno, 'cannot read the value of "'//key//'"')
         return
      endif
      if (.not. parse_value(line(eq + 1:), v)) then
         err = fail_at(where, lineno, 'cannot read the value of "'//key//'"')
         return
      endif
      if (len(section) == 0) then
         call theme_add_key(theme, key)
         if (same(key, 'base')) then
            if (v%kind /= V_STRING) then
               err = fail_at(where, lineno, 'base must be "dark", "light" or "classic"')
               return
            endif
            if (.not. (same(v%str, 'dark') .or. same(v%str, 'light') .or. same(v%str, 'classic'))) then
               err = fail_at(where, lineno, 'base must be "dark", "light" or "classic"')
               return
            endif
            theme%base = v%str
         elseif (same(key, 'background')) then
            if (.not. color_value(v, theme%background)) then
               err = fail_at(where, lineno, 'background must be a colour "#rrggbb"')
               return
            endif
            theme%has_background = .true.
         elseif (same(key, 'font')) then
            if (v%kind /= V_STRING) then
               err = fail_at(where, lineno, 'font must be "plex-sans", "plex-mono", "proggy" or a file')
               return
            endif
            if (len(v%str) == 0) then
               err = fail_at(where, lineno, 'font must be "plex-sans", "plex-mono", "proggy" or a file')
               return
            endif
            theme%font = v%str
         elseif (same(key, 'font_size')) then
            if (v%kind /= V_NUMBER .or. .not. (v%num > 0.0_c_double .and. v%num <= 200.0_c_double)) then
               err = fail_at(where, lineno, 'font_size must be in (0, 200]')
               return
            endif
            theme%font_size = v%num
         elseif (same(key, 'lines')) then
            if (v%kind == V_STRING) then
               if (.not. hub_theme_line_palette(v%str, pal)) then
                  err = fail_at(where, lineno, 'lines: unknown palette "'//v%str//'" (okabe-ito)')
                  return
               endif
               theme%n_lines = 0_c_int
               do i = 1, size(pal)
                  call theme_add_line(theme, pal(i))
               enddo
               cycle
            endif
            if (v%kind /= V_ARRAY .or. v%n == 0) then
               err = fail_at(where, lineno, 'lines must be a list of colours or a palette')
               return
            endif
            do i = 1, v%n
               if (.not. scalar_color(v%items(i), c)) then
                  err = fail_at(where, lineno, 'lines: "'//v%items(i)%str//'" is not a colour')
                  return
               endif
               call theme_add_line(theme, c)
            enddo
         elseif (same(key, 'look') .or. same(key, 'palette') .or. same(key, 'auto_dark') .or. &
                 same(key, 'auto_light')) then
            if (v%kind /= V_STRING) then
               err = fail_at(where, lineno, key//' must be a name')
               return
            endif
            if (len(v%str) == 0) then
               err = fail_at(where, lineno, key//' must be a name')
               return
            endif
            if (same(key, 'look')) then
               theme%look = v%str
            elseif (same(key, 'palette')) then
               theme%palette = v%str
            elseif (same(key, 'auto_dark')) then
               theme%auto_dark = v%str
            else
               theme%auto_light = v%str
            endif
         else
            err = fail_at(where, lineno, 'unknown key "'//key//'" (base, look, palette, auto_dark, auto_light, '// &
                          'background, font, font_size, lines, or a [section])')
            return
         endif
         cycle
      endif
      if (same(section, 'palette')) then
         r = hub_theme_role_index(key)
         if (r < 0_c_int) then
            names = ''
            do i = 0, ROLE_COUNT - 1
               if (i > 0) names = names//', '
               names = names//trim(ROLE_NAMES(i))
            enddo
            err = fail_at(where, lineno, 'unknown palette role "'//key//'" ('//names//')')
            return
         endif
         if (.not. color_value(v, theme%roles(r))) then
            err = fail_at(where, lineno, key//': a palette role is an opaque colour "#rrggbb"')
            return
         endif
         if (theme%roles(r)%a /= 1.0_c_float) then
            err = fail_at(where, lineno, key//': a palette role is an opaque colour "#rrggbb"')
            return
         endif
         theme%role_given(r) = .true.
         cycle
      endif
      if (same(section, 'figure.vars')) then
         if (.not. same(key, 'TitleBarHeight')) then
            err = fail_at(where, lineno, 'unknown FIGURE variable "'//key//'" (TitleBarHeight)')
            return
         endif
         if (v%kind /= V_NUMBER .or. .not. (v%num >= 0.0_c_double .and. v%num <= 200.0_c_double)) then
            err = fail_at(where, lineno, 'TitleBarHeight is a height in [0, 200] pixels (0: the menu bar''s)')
            return
         endif
         theme%title_bar_height = v%num
         cycle
      endif
      e = theme_entry()
      e%name = key
      e%line = int(lineno, c_int)
      if (same(section, 'imgui.colors') .or. same(section, 'implot.colors')) then
         if (.not. color_value(v, e%color)) then
            err = fail_at(where, lineno, key//': a colour is "#rrggbb", "#rrggbbaa" or ["#rrggbb", alpha]')
            return
         endif
         list = LIST_IMPLOT_COLORS
         if (same(section, 'imgui.colors')) list = LIST_IMGUI_COLORS
      else
         if (v%kind == V_NUMBER .or. v%kind == V_BOOL) then
            e%count = 1_c_int
            e%values(1) = v%num
         elseif (is_number_pair(v)) then
            e%count = 2_c_int
            e%values(1) = v%items(1)%num
            e%values(2) = v%items(2)%num
         else
            err = fail_at(where, lineno, key//': a variable is a number, [x, y], true or false')
            return
         endif
         list = LIST_IMPLOT_VARS
         if (same(section, 'imgui.vars')) list = LIST_IMGUI_VARS
      endif
      call theme_add_entry(theme%lists(list), e)
   enddo
   ok = .true.
   endfunction hub_theme_parse

   pure recursive function fail_at(where, lineno, msg) result(m)
   !< A parse's message: "where:N: msg".
   character(len=*), intent(in)  :: where  !< The prefix (a file).
   integer,          intent(in)  :: lineno !< The line.
   character(len=*), intent(in)  :: msg    !< Message.
   character(len=:), allocatable :: m      !< With the place.
   character(len=16)             :: buf    !< The line's number.

   write(buf, '(I0)') lineno
   m = where//':'//trim(buf)//': '//msg
   endfunction fail_at

   pure recursive function is_number_pair(v) result(yes)
   !< [x, y] of two numbers.
   type(toml_value), intent(in) :: v   !< Value.
   logical                      :: yes !< It is.

   yes = .false.
   if (v%kind /= V_ARRAY .or. v%n /= 2) return
   yes = v%items(1)%kind == V_NUMBER .and. v%items(2)%kind == V_NUMBER
   endfunction is_number_pair

   pure recursive function same(a, b) result(eq)
   !< Two texts equal, lengths included (Fortran's == pads the shorter with blanks).
   character(len=*), intent(in) :: a  !< A text.
   character(len=*), intent(in) :: b  !< Another.
   logical                      :: eq !< Equal.

   eq = len(a) == len(b)
   if (eq) eq = a == b
   endfunction same

   pure recursive function is_space(ch) result(yes)
   !< C's isspace in the C locale: blank, \t, \n, \v, \f, \r.
   character(len=1), intent(in) :: ch  !< Character.
   logical                      :: yes !< A space.

   yes = ch == ' ' .or. (iachar(ch) >= 9 .and. iachar(ch) <= 13)
   endfunction is_space

   pure recursive function trim_ws(s) result(t)
   !< `s` without leading and trailing spaces (is_space).
   character(len=*), intent(in)  :: s !< Text.
   character(len=:), allocatable :: t !< Trimmed.
   integer                       :: a !< First kept.
   integer                       :: b !< Last kept.

   a = 1
   b = len(s)
   do while (a <= b)
      if (.not. is_space(s(a:a))) exit
      a = a + 1
   enddo
   do while (b >= a)
      if (.not. is_space(s(b:b))) exit
      b = b - 1
   enddo
   t = s(a:b)
   endfunction trim_ws

   pure recursive function strip_comment(line) result(s)
   !< A line without its comment ('#' outside a string; a string's '#' is a hex colour).
   character(len=*), intent(in)  :: line      !< Line.
   character(len=:), allocatable :: s         !< Without the comment.
   logical                       :: in_string !< Inside "...".
   integer                       :: i         !< Character.

   in_string = .false.
   do i = 1, len(line)
      if (line(i:i) == '"') then
         in_string = .not. in_string
      elseif (line(i:i) == '#' .and. .not. in_string) then
         s = line(1:i - 1)
         return
      endif
   enddo
   s = line
   endfunction strip_comment

   recursive function parse_scalar(t, v) result(ok)
   !< A scalar: "string", true, false, or a number (all of `t` read by C's strtod).
   character(len=*),  intent(in)  :: t  !< Text, trimmed.
   type(toml_scalar), intent(out) :: v  !< Value.
   logical                        :: ok !< Read.

   v%str = ''
   if (len(t) >= 2) then
      if (t(1:1) == '"' .and. t(len(t):len(t)) == '"') then
         v%kind = V_STRING
         v%str = t(2:len(t) - 1)
         ok = index(v%str, '"') == 0
         return
      endif
   endif
   if (same(t, 'true') .or. same(t, 'false')) then
      v%kind = V_BOOL
      v%num = merge(1.0_c_double, 0.0_c_double, same(t, 'true'))
      ok = .true.
      return
   endif
   v%kind = V_NUMBER
   ok = read_number(t, v%num)
   endfunction parse_scalar

   recursive function read_number(t, x) result(ok)
   !< `t` as C's strtod reads it, all of it (up to a NUL, as the C++ reads a std::string's c_str()); false if empty
   !< or not all read.
   character(len=*), intent(in)                :: t      !< Text.
   real(c_double),   intent(out)               :: x      !< Value.
   logical                                     :: ok     !< Read.
   character(kind=c_char), allocatable, target :: buf(:) !< `t`, NUL-terminated.
   type(c_ptr)                                 :: endp   !< Where strtod stopped.
   integer(c_intptr_t)                         :: at     !< Its offset.
   integer                                     :: i      !< Character.

   allocate(buf(len(t) + 1))
   do i = 1, len(t)
      buf(i) = t(i:i)
   enddo
   buf(len(t) + 1) = c_null_char
   endp = c_null_ptr
   x = c_strtod(buf, endp)
   ok = .false.
   if (len(t) == 0 .or. .not. c_associated(endp)) return
   at = transfer(endp, at) - transfer(c_loc(buf(1)), at)
   if (at < 0_c_intptr_t .or. at > int(len(t), c_intptr_t)) return
   ok = buf(at + 1) == c_null_char
   endfunction read_number

   recursive function parse_value(text, v) result(ok)
   !< A value: "string", number, true, false, or [v, v, ...] (one level).
   character(len=*), intent(in)   :: text      !< Text.
   type(toml_value), intent(out)  :: v         !< Value.
   logical                        :: ok        !< Read.
   character(len=:), allocatable  :: t         !< Trimmed.
   character(len=:), allocatable  :: inner     !< An array's inside.
   type(toml_scalar)              :: s         !< A scalar.
   type(toml_scalar), allocatable :: grown(:)  !< Room.
   logical                        :: in_string !< Inside "...".
   logical                        :: cut       !< An item ends here.
   integer                        :: start     !< An item's start.
   integer                        :: i         !< Character.
   integer                        :: k         !< Item.

   ok = .false.
   v%str = ''
   t = trim_ws(text)
   if (len(t) == 0) return
   if (t(1:1) /= '[') then
      ok = parse_scalar(t, s)
      v%kind = s%kind
      v%str = s%str
      v%num = s%num
      return
   endif
   if (t(len(t):len(t)) /= ']') return
   v%kind = V_ARRAY
   allocate(v%items(4))
   inner = trim_ws(t(2:len(t) - 1))
   if (len(inner) == 0) then
      ok = .true.
      return
   endif
   start = 1
   in_string = .false.
   do i = 1, len(inner) + 1
      cut = i == len(inner) + 1
      if (.not. cut) then
         if (inner(i:i) == '"') in_string = .not. in_string
         cut = inner(i:i) == ',' .and. .not. in_string
      endif
      if (cut) then
         if (.not. parse_scalar(trim_ws(inner(start:i - 1)), s)) return
         if (v%n >= size(v%items)) then
            allocate(grown(2 * size(v%items)))
            do k = 1, v%n
               grown(k)%kind = v%items(k)%kind
               call move_alloc(v%items(k)%str, grown(k)%str)
               grown(k)%num = v%items(k)%num
            enddo
            call move_alloc(grown, v%items)
         endif
         v%n = v%n + 1
         v%items(v%n) = s
         start = i + 1
      endif
   enddo
   ok = .not. in_string
   endfunction parse_value

   recursive function hex_color(s, c) result(ok)
   !< "#rrggbb" or "#rrggbbaa" (the '#' optional); components byte / 255 in single precision, as the C++.
   character(len=*),  intent(in)    :: s  !< Text.
   type(theme_color), intent(inout) :: c  !< Colour.
   logical                          :: ok !< Read.
   integer                          :: a  !< The digits' start.
   integer                          :: n  !< Digits.
   integer                          :: i  !< Digit.

   a = 1
   if (len(s) > 0) then
      if (s(1:1) == '#') a = 2
   endif
   n = len(s) - a + 1
   ok = n == 6 .or. n == 8
   if (.not. ok) return
   do i = a, len(s)
      if (hex_digit(s(i:i)) < 0) then
         ok = .false.
         return
      endif
   enddo
   c%r = byte_at(s, a)
   c%g = byte_at(s, a + 2)
   c%b = byte_at(s, a + 4)
   c%a = 1.0_c_float
   if (n == 8) c%a = byte_at(s, a + 6)
   endfunction hex_color

   pure recursive function byte_at(s, at) result(v)
   !< The two hex digits at `at`, / 255 in single precision (C++: strtol, then / 255.0f).
   character(len=*), intent(in) :: s  !< Text.
   integer,          intent(in) :: at !< The first digit.
   real(c_float)                :: v  !< Component.

   v = real(16 * hex_digit(s(at:at)) + hex_digit(s(at + 1:at + 1)), c_float) / 255.0_c_float
   endfunction byte_at

   pure recursive function hex_digit(ch) result(d)
   !< A hex digit's value (isxdigit); -1 for another character.
   character(len=1), intent(in) :: ch !< Character.
   integer                      :: d  !< Value.

   d = index('0123456789abcdef', ch) - 1
   if (d >= 0) return
   d = index('ABCDEF', ch)
   if (d > 0) then
      d = d + 9
   else
      d = -1
   endif
   endfunction hex_digit

   recursive function scalar_color(v, c) result(ok)
   !< A scalar as a colour: a "#rrggbb[aa]" string.
   type(toml_scalar), intent(in)    :: v  !< Value.
   type(theme_color), intent(inout) :: c  !< Colour.
   logical                          :: ok !< Read.

   ok = .false.
   if (v%kind == V_STRING) ok = hex_color(v%str, c)
   endfunction scalar_color

   recursive function color_value(v, c) result(ok)
   !< A colour value: "#rrggbb[aa]", ["#rrggbb", alpha] or [r, g, b, a] (components in [0, 1]).
   type(toml_value),  intent(in)    :: v  !< Value.
   type(theme_color), intent(inout) :: c  !< Colour.
   logical                          :: ok !< Read.
   real(c_float)                    :: k(4) !< Components.
   integer                          :: i  !< Component.

   ok = .false.
   if (v%kind == V_STRING) then
      ok = hex_color(v%str, c)
      return
   endif
   if (v%kind /= V_ARRAY) return
   if (v%n == 4) then
      k = [c%r, c%g, c%b, c%a]
      ok = .true.
      do i = 1, 4
         if (v%items(i)%kind /= V_NUMBER) then
            ok = .false.
         elseif (.not. (v%items(i)%num >= 0.0_c_double .and. v%items(i)%num <= 1.0_c_double)) then
            ok = .false.
         endif
         if (.not. ok) exit
         k(i) = real(v%items(i)%num, c_float)
      enddo
      c%r = k(1)
      c%g = k(2)
      c%b = k(3)
      c%a = k(4)
      return
   endif
   if (v%n == 2) then
      if (v%items(1)%kind == V_STRING .and. v%items(2)%kind == V_NUMBER) then
         if (hex_color(v%items(1)%str, c)) then
            if (.not. (v%items(2)%num >= 0.0_c_double .and. v%items(2)%num <= 1.0_c_double)) return
            c%a = real(v%items(2)%num, c_float)
            ok = .true.
         endif
      endif
   endif
   endfunction color_value

   ! ---- C texts -----------------------------------------------------------------------------------------------------

   recursive subroutine copy_c_text(p, n, s)
   !< `n` bytes at `p` as text ('' for NULL or n <= 0); a subroutine for the threads (as hub_error_get).
   type(c_ptr),                   intent(in)  :: p    !< Bytes.
   integer(c_int),                intent(in)  :: n    !< Their count.
   character(len=:), allocatable, intent(out) :: s    !< Text.
   character(kind=c_char), pointer            :: a(:) !< The bytes.
   integer                                    :: i    !< Byte.

   if (n <= 0_c_int .or. .not. c_associated(p)) then
      allocate(character(len=0) :: s)
      return
   endif
   call c_f_pointer(p, a, [n])
   allocate(character(len=n) :: s)
   do i = 1, n
      s(i:i) = a(i)
   enddo
   endsubroutine copy_c_text

   recursive function chars_of(a, n) result(s)
   !< `n` bytes of a C array as text.
   character(kind=c_char), intent(in) :: a(*) !< Bytes.
   integer(c_int),         intent(in) :: n    !< Their count.
   character(len=:), allocatable      :: s    !< Text.
   integer                            :: i    !< Byte.

   allocate(character(len=max(n, 0_c_int)) :: s)
   do i = 1, len(s)
      s(i:i) = a(i)
   enddo
   endfunction chars_of
endmodule figure_hub_leaves
