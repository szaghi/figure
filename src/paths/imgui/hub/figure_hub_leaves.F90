!< figure_hub_leaves, the hub's pure leaves on the current path: the native layer's C++ (themes, error, clock, ...).
module figure_hub_leaves
!< figure_hub_leaves, the hub's pure leaves on the current path: the native layer's C++ (themes, error, clock, ...).
!<
!< The seam of the hub's leaves (szaghi/figure#15 G3, the hub map's H1): the same names on both paths. Here they are
!< the native layer's C++, the texts as Fortran strings: native/figure_theme.cpp through `fig_theme_*` (the theme
!< emitted into figure_hub_types' `theme_put` sink), native/figure_native.cpp's `fig_last_error`,
!< `fig_set_last_error`, `fig_time`, `fig_frame_hit_at`, `fig_key_by_name` and `fig_key_chord`.
!< src/paths/fortran/hub/figure_hub_leaves.F90 implements them in Fortran and registers them as the hub's hooks.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_float, c_funloc, c_funptr, &
                                        c_int, c_loc, c_ptr
use figure_c_native, only : fig_last_error, fig_set_last_error, fig_time
use figure_hub_types, only : theme_color, theme_def, theme_put, theme_reset, theme_sink, FRAME_GEOM_FLOATS, ROLE_COUNT

implicit none
private
public :: hub_attach
public :: hub_error_set, hub_error_get, hub_time, hub_frame_hit, hub_key_by_name, hub_parse_chord
public :: hub_theme_parse, hub_theme_check_contrast, hub_theme_line_palette, hub_theme_role_index, hub_theme_role_name
public :: hub_theme_luminance, hub_theme_contrast, hub_theme_count, hub_theme_name, hub_theme_text, hub_theme_find
public :: hub_theme_names

interface
   function fig_frame_hit_at(geom, x, y) result(hit) bind(C, name='fig_frame_hit_at')
   !< The hit-test class of (x, y) for a packed geometry.
   import :: c_float, c_int
   implicit none
   real(c_float), intent(in) :: geom(*) !< Geometry (33 floats).
   real(c_float), value      :: x       !< Abscissa.
   real(c_float), value      :: y       !< Ordinate.
   integer(c_int)            :: hit     !< Class.
   endfunction fig_frame_hit_at

   function fig_key_by_name(name, name_len) result(key) bind(C, name='fig_key_by_name')
   !< A key by name (0 unknown).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)  !< Name.
   integer(c_int),         value      :: name_len !< Its length.
   integer(c_int)                     :: key      !< ImGuiKey.
   endfunction fig_key_by_name

   function fig_key_chord(keys, keys_len, who, who_len, chord) result(status) bind(C, name='fig_key_chord')
   !< A chord by name.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in)  :: keys(*)  !< Name.
   integer(c_int),         value       :: keys_len !< Its length.
   character(kind=c_char), intent(in)  :: who(*)   !< The procedure.
   integer(c_int),         value       :: who_len  !< Its length.
   integer(c_int),         intent(out) :: chord    !< Chord.
   integer(c_int)                      :: status   !< Status.
   endfunction fig_key_chord

   function fig_theme_parse(text, text_len, where, where_len, hooked, put, ctx) result(ok) &
      bind(C, name='fig_theme_parse')
   !< Parse a theme, emitted into `put`.
   import :: c_char, c_funptr, c_int, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: text(*)   !< Text.
   integer(c_int),         value      :: text_len  !< Its length.
   character(kind=c_char), intent(in) :: where(*)  !< Prefix.
   integer(c_int),         value      :: where_len !< Its length.
   integer(c_int),         value      :: hooked    !< 1 as the hub does; 0 the C++.
   type(c_funptr),         value      :: put       !< Sink.
   type(c_ptr),            value      :: ctx       !< Its context.
   integer(c_int)                     :: ok        !< 1 parsed.
   endfunction fig_theme_parse

   function fig_theme_check_contrast(rgba, hooked, put, ctx) result(ok) bind(C, name='fig_theme_check_contrast')
   !< The palettes' contrast rule.
   import :: c_float, c_funptr, c_int, c_ptr
   implicit none
   real(c_float),  intent(in) :: rgba(*) !< 12 roles' RGBA.
   integer(c_int), value      :: hooked  !< 1 as the hub does; 0 the C++.
   type(c_funptr), value      :: put     !< Sink of the message.
   type(c_ptr),    value      :: ctx     !< Its context.
   integer(c_int)             :: ok      !< 1 passed.
   endfunction fig_theme_check_contrast

   function fig_theme_line_palette(name, name_len, rgba, capacity) result(n) bind(C, name='fig_theme_line_palette')
   !< A line palette's colours.
   import :: c_char, c_float, c_int
   implicit none
   character(kind=c_char), intent(in)    :: name(*)  !< Name.
   integer(c_int),         value         :: name_len !< Its length.
   real(c_float),          intent(inout) :: rgba(*)  !< RGBA.
   integer(c_int),         value         :: capacity !< Colours room.
   integer(c_int)                        :: n        !< Colours (-1 unknown).
   endfunction fig_theme_line_palette

   function fig_theme_role_index(name, name_len) result(r) bind(C, name='fig_theme_role_index')
   !< A role's index.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: name(*)  !< Name.
   integer(c_int),         value      :: name_len !< Its length.
   integer(c_int)                     :: r        !< Index (-1).
   endfunction fig_theme_role_index

   function fig_theme_role_name(r, n) result(p) bind(C, name='fig_theme_role_name')
   !< A role's name.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value       :: r !< Index.
   integer(c_int), intent(out) :: n !< Length.
   type(c_ptr)                 :: p !< Text (NULL).
   endfunction fig_theme_role_name

   function fig_theme_luminance(rgba) result(y) bind(C, name='fig_theme_luminance')
   !< Luminance.
   import :: c_double, c_float
   implicit none
   real(c_float), intent(in) :: rgba(4) !< Colour.
   real(c_double)            :: y       !< Luminance.
   endfunction fig_theme_luminance

   function fig_theme_contrast(a, b) result(ratio) bind(C, name='fig_theme_contrast')
   !< Contrast ratio.
   import :: c_double, c_float
   implicit none
   real(c_float), intent(in) :: a(4)  !< A colour.
   real(c_float), intent(in) :: b(4)  !< Another.
   real(c_double)            :: ratio !< Ratio.
   endfunction fig_theme_contrast

   function fig_theme_count(kind) result(n) bind(C, name='fig_theme_count')
   !< Sources of a kind.
   import :: c_int
   implicit none
   integer(c_int), value :: kind !< Kind.
   integer(c_int)        :: n    !< Count.
   endfunction fig_theme_count

   function fig_theme_name(kind, i, n) result(p) bind(C, name='fig_theme_name')
   !< A source's name.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value       :: kind !< Kind.
   integer(c_int), value       :: i    !< Source.
   integer(c_int), intent(out) :: n    !< Length.
   type(c_ptr)                 :: p    !< Text (NULL).
   endfunction fig_theme_name

   function fig_theme_text(kind, i, n) result(p) bind(C, name='fig_theme_text')
   !< A source's text.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value       :: kind !< Kind.
   integer(c_int), value       :: i    !< Source.
   integer(c_int), intent(out) :: n    !< Length.
   type(c_ptr)                 :: p    !< Text (NULL).
   endfunction fig_theme_text

   function fig_theme_find(kind, name, name_len, n) result(p) bind(C, name='fig_theme_find')
   !< A source's text by name.
   import :: c_char, c_int, c_ptr
   implicit none
   integer(c_int),         value       :: kind     !< Kind.
   character(kind=c_char), intent(in)  :: name(*)  !< Name.
   integer(c_int),         value       :: name_len !< Its length.
   integer(c_int),         intent(out) :: n        !< Length.
   type(c_ptr)                         :: p        !< Text (NULL unknown).
   endfunction fig_theme_find

   function fig_theme_names(kind, n) result(p) bind(C, name='fig_theme_names')
   !< A kind's names joined.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value       :: kind !< Kind.
   integer(c_int), intent(out) :: n    !< Length.
   type(c_ptr)                 :: p    !< Text.
   endfunction fig_theme_names
endinterface

contains
   recursive subroutine hub_attach(force)
   !< Nothing to attach here: the hub uses its own leaves.
   logical, intent(in), optional :: force !< Not used.

   if (present(force)) continue
   endsubroutine hub_attach

   recursive subroutine hub_error_set(msg)
   !< The calling thread's last error (`fig_set_last_error`).
   character(len=*), intent(in) :: msg !< Message.

   call fig_set_last_error(msg, len(msg, c_int))
   endsubroutine hub_error_set

   recursive subroutine hub_error_get(msg)
   !< The calling thread's last error (`fig_last_error`). A subroutine, not a function: gfortran keeps the length of a
   !< deferred-length function result in static storage, which threads calling at once would share.
   character(len=:), allocatable, intent(out) :: msg  !< Message.
   type(c_ptr)                                :: p    !< Its bytes.
   integer(c_int)                             :: n    !< Its length.
   character(kind=c_char), pointer            :: a(:) !< The bytes.
   integer                                    :: i    !< Byte.

   p = fig_last_error(n)
   if (n <= 0_c_int .or. .not. c_associated(p)) then
      allocate(character(len=0) :: msg)
      return
   endif
   call c_f_pointer(p, a, [n])
   allocate(character(len=n) :: msg)
   do i = 1, n
      msg(i:i) = a(i)
   enddo
   endsubroutine hub_error_get

   recursive function hub_time() result(seconds)
   !< Seconds since the first call (`fig_time`).
   real(c_double) :: seconds !< Seconds.

   seconds = fig_time()
   endfunction hub_time

   recursive function hub_frame_hit(geom, x, y) result(hit)
   !< The window frame's hit-test class of (x, y) (`fig_frame_hit_at`).
   real(c_float), intent(in) :: geom(FRAME_GEOM_FLOATS) !< Geometry, packed.
   real(c_float), intent(in) :: x                       !< Abscissa.
   real(c_float), intent(in) :: y                       !< Ordinate.
   integer(c_int)            :: hit                     !< HIT_*.

   hit = fig_frame_hit_at(geom, x, y)
   endfunction hub_frame_hit

   recursive function hub_key_by_name(name) result(key)
   !< A key by name (`fig_key_by_name`).
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: key  !< ImGuiKey.

   key = fig_key_by_name(name, len(name, c_int))
   endfunction hub_key_by_name

   recursive function hub_parse_chord(keys, who, chord) result(status)
   !< A key chord from its name (`fig_key_chord`).
   character(len=*), intent(in)  :: keys   !< Name.
   character(len=*), intent(in)  :: who    !< The procedure, for the message.
   integer(c_int),   intent(out) :: chord  !< Chord.
   integer(c_int)                :: status !< Status.

   status = fig_key_chord(keys, len(keys, c_int), who, len(who, c_int), chord)
   endfunction hub_parse_chord

   recursive function hub_theme_parse(text, where, theme, err) result(ok)
   !< Parse a theme, look or palette (`fig_theme_parse`).
   character(len=*),              intent(in)  :: text  !< Text.
   character(len=*),              intent(in)  :: where !< The messages' prefix.
   type(theme_def),               intent(out) :: theme !< Theme.
   character(len=:), allocatable, intent(out) :: err   !< Message ('' parsed).
   logical                                    :: ok    !< Parsed.
   type(theme_sink), target                   :: sink  !< What the C++ emits into.

   call theme_reset(sink%theme)
   sink%err = ''
   ok = fig_theme_parse(text, len(text, c_int), where, len(where, c_int), 0_c_int, c_funloc(theme_put), &
                        c_loc(sink)) /= 0_c_int
   if (ok) then
      theme = sink%theme
   else
      call theme_reset(theme)
   endif
   err = sink%err
   endfunction hub_theme_parse

   recursive function hub_theme_check_contrast(roles, err) result(ok)
   !< The palettes' contrast rule (`fig_theme_check_contrast`).
   type(theme_color),             intent(in)  :: roles(0:ROLE_COUNT - 1) !< Roles.
   character(len=:), allocatable, intent(out) :: err                     !< Message ('' passed).
   logical                                    :: ok                      !< Passed.
   type(theme_sink), target                   :: sink                    !< The message.
   real(c_float)                              :: rgba(4 * ROLE_COUNT)    !< The roles' RGBA.
   integer                                    :: r                       !< Role.

   do r = 0, ROLE_COUNT - 1
      rgba(4 * r + 1:4 * r + 4) = [roles(r)%r, roles(r)%g, roles(r)%b, roles(r)%a]
   enddo
   sink%err = ''
   ok = fig_theme_check_contrast(rgba, 0_c_int, c_funloc(theme_put), c_loc(sink)) /= 0_c_int
   err = sink%err
   endfunction hub_theme_check_contrast

   recursive function hub_theme_line_palette(name, lines) result(ok)
   !< A named line palette (`fig_theme_line_palette`); false unknown (`lines` then untouched).
   character(len=*),               intent(in)    :: name     !< Name.
   type(theme_color), allocatable, intent(inout) :: lines(:) !< Its colours.
   logical                                       :: ok       !< Known.
   real(c_float)                                 :: rgba(4 * 64) !< Room.
   integer(c_int)                                :: n        !< Colours.
   integer                                       :: i        !< Colour.

   rgba = 0.0_c_float
   n = fig_theme_line_palette(name, len(name, c_int), rgba, 64_c_int)
   ok = n >= 0_c_int
   if (.not. ok) return
   if (allocated(lines)) deallocate(lines)
   allocate(lines(min(n, 64_c_int)))
   do i = 1, size(lines)
      lines(i) = theme_color(rgba(4 * i - 3), rgba(4 * i - 2), rgba(4 * i - 1), rgba(4 * i))
   enddo
   endfunction hub_theme_line_palette

   recursive function hub_theme_role_index(name) result(r)
   !< A role's index (from 0) by name; -1 unknown.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: r    !< Index.

   r = fig_theme_role_index(name, len(name, c_int))
   endfunction hub_theme_role_index

   recursive function hub_theme_role_name(r) result(name)
   !< A role's name ('' out of range).
   integer(c_int), intent(in)    :: r    !< Index, from 0.
   character(len=:), allocatable :: name !< Name.
   type(c_ptr)                   :: p    !< Its bytes.
   integer(c_int)                :: n    !< Its length.

   p = fig_theme_role_name(r, n)
   name = text_of(p, n)
   endfunction hub_theme_role_name

   recursive function hub_theme_luminance(c) result(y)
   !< WCAG 2 relative luminance (`fig_theme_luminance`).
   type(theme_color), intent(in) :: c    !< Colour.
   real(c_double)                :: y    !< Luminance.
   real(c_float)                 :: v(4) !< Its RGBA.

   v = [c%r, c%g, c%b, c%a]
   y = fig_theme_luminance(v)
   endfunction hub_theme_luminance

   recursive function hub_theme_contrast(a, b) result(ratio)
   !< WCAG 2 contrast ratio (`fig_theme_contrast`).
   type(theme_color), intent(in) :: a     !< A colour.
   type(theme_color), intent(in) :: b     !< Another.
   real(c_double)                :: ratio !< Ratio.
   real(c_float)                 :: va(4) !< a's RGBA.
   real(c_float)                 :: vb(4) !< b's RGBA.

   va = [a%r, a%g, a%b, a%a]
   vb = [b%r, b%g, b%b, b%a]
   ratio = fig_theme_contrast(va, vb)
   endfunction hub_theme_contrast

   recursive function hub_theme_count(kind) result(n)
   !< The bundled sources of a kind (`fig_theme_count`).
   integer(c_int), intent(in) :: kind !< Kind.
   integer(c_int)             :: n    !< Sources.

   n = fig_theme_count(kind)
   endfunction hub_theme_count

   recursive function hub_theme_name(kind, i) result(name)
   !< A bundled source's name (`fig_theme_name`; '' out of range).
   integer(c_int), intent(in)    :: kind !< Kind.
   integer(c_int), intent(in)    :: i    !< Source, from 0.
   character(len=:), allocatable :: name !< Name.
   type(c_ptr)                   :: p    !< Its bytes.
   integer(c_int)                :: n    !< Its length.

   p = fig_theme_name(kind, i, n)
   name = text_of(p, n)
   endfunction hub_theme_name

   recursive function hub_theme_text(kind, i) result(text)
   !< A bundled source's text (`fig_theme_text`; '' out of range).
   integer(c_int), intent(in)    :: kind !< Kind.
   integer(c_int), intent(in)    :: i    !< Source, from 0.
   character(len=:), allocatable :: text !< Text.
   type(c_ptr)                   :: p    !< Its bytes.
   integer(c_int)                :: n    !< Its length.

   p = fig_theme_text(kind, i, n)
   text = text_of(p, n)
   endfunction hub_theme_text

   recursive function hub_theme_find(kind, name, found) result(text)
   !< A bundled source's text by name (`fig_theme_find`); found false (and '') if unknown.
   integer(c_int),   intent(in)  :: kind  !< Kind.
   character(len=*), intent(in)  :: name  !< Name.
   logical,          intent(out) :: found !< Known.
   character(len=:), allocatable :: text  !< Text.
   type(c_ptr)                   :: p     !< Its bytes.
   integer(c_int)                :: n     !< Its length.

   p = fig_theme_find(kind, name, len(name, c_int), n)
   found = c_associated(p)
   text = text_of(p, n)
   endfunction hub_theme_find

   recursive function hub_theme_names(kind) result(names)
   !< A kind's names joined by ", " (`fig_theme_names`).
   integer(c_int), intent(in)    :: kind  !< Kind.
   character(len=:), allocatable :: names !< Names.
   type(c_ptr)                   :: p     !< Its bytes.
   integer(c_int)                :: n     !< Its length.

   p = fig_theme_names(kind, n)
   names = text_of(p, n)
   endfunction hub_theme_names

   recursive function text_of(p, n) result(s)
   !< `n` bytes at `p` as text ('' for NULL or n <= 0).
   type(c_ptr),    intent(in)      :: p    !< Bytes.
   integer(c_int), intent(in)      :: n    !< Their count.
   character(len=:), allocatable   :: s    !< Text.
   character(kind=c_char), pointer :: a(:) !< The bytes.
   integer                         :: i    !< Byte.

   if (n <= 0_c_int .or. .not. c_associated(p)) then
      s = ''
      return
   endif
   call c_f_pointer(p, a, [n])
   allocate(character(len=n) :: s)
   do i = 1, n
      s(i:i) = a(i)
   enddo
   endfunction text_of
endmodule figure_hub_leaves
