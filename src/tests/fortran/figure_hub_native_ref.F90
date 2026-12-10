!< figure_hub_native_ref, the hub's leaves' native entry points for the side-by-side test (the current path's oracle).
module figure_hub_native_ref
!< figure_hub_native_ref, the hub's leaves' native entry points for the side-by-side test (the current path's oracle).
!<
!< szaghi/figure#15 G3 (step 08, the hub map's H1). The C interfaces of the current path's `figure_hub_leaves`
!< (src/paths/imgui/hub/), bound as they are, so that a test built on the Fortran path runs the same inputs through
!< the C++ (native/figure_theme.cpp's `fig_theme_*`, native/figure_native.cpp's `fig_frame_hit_at`, `fig_key_by_name`,
!< `fig_key_chord`) and through the Fortran path's `figure_hub_leaves`; and `fig_set_hub_hooks`,
!< `fig_set_theme_hooks`, which the test sets to NULL to run the hub's own C++.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_funptr, c_int, c_ptr

implicit none
private
public :: fig_set_hub_hooks, fig_set_theme_hooks, fig_frame_hit_at, fig_key_by_name, fig_key_chord
public :: fig_theme_parse, fig_theme_check_contrast, fig_theme_line_palette, fig_theme_role_index, fig_theme_role_name
public :: fig_theme_luminance, fig_theme_contrast, fig_theme_count, fig_theme_name, fig_theme_text, fig_theme_find
public :: fig_theme_names

interface
   subroutine fig_set_hub_hooks(set_error, get_error, time, frame_hit, key_by_name) bind(C, name='fig_set_hub_hooks')
   !< The hub's leaves taken from the Fortran path (NULL: its own C++).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: set_error   !< `void set_error(const char *msg, int len)`.
   type(c_funptr), value :: get_error   !< `const char *get_error(int *len)`.
   type(c_funptr), value :: time        !< `double time(void)`.
   type(c_funptr), value :: frame_hit   !< `int frame_hit(const float *geom, float x, float y)`.
   type(c_funptr), value :: key_by_name !< `int key_by_name(const char *name, int len)`.
   endsubroutine fig_set_hub_hooks

   subroutine fig_set_theme_hooks(parse, contrast) bind(C, name='fig_set_theme_hooks')
   !< figure_theme's parse and check_contrast taken from the Fortran path (NULL: its own C++).
   import :: c_funptr
   implicit none
   type(c_funptr), value :: parse    !< `fig_theme_parse_fn`.
   type(c_funptr), value :: contrast !< `fig_theme_contrast_fn`.
   endsubroutine fig_set_theme_hooks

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
endmodule figure_hub_native_ref
