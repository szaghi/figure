!< figure_font_registry, FIGURE's font registry on the current path: the native layer's entries, wrapped.
module figure_font_registry
!< figure_font_registry, FIGURE's font registry on the current path: the native layer's entries, wrapped.
!<
!< szaghi/figure#15 G3 (the hub map's H3, its font half). The seam's current-path implementation: each procedure calls
!< native/figure_native.cpp's entry (`fig_set_font`, `fig_add_fallback_font`, `fig_push_font`, `fig_pop_font`,
!< `fig_style_font`) with a name's length taken from the Fortran text; the Fortran path's (src/paths/fortran/hub/) is
!< the registry in Fortran, with the same arguments, results and messages. `font_attach` installs nothing here: the
!< hub's own registry runs.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_int
use figure_c_native, only : fig_add_fallback_font, fig_pop_font, fig_push_font, fig_set_font

implicit none
private
public :: font_attach, font_set, font_add_fallback, font_push, font_pop, font_style

interface
   function fig_style_font(op, name, name_len, out, cap, out_len) result(status) bind(C, name='fig_style_font')
   !< The hub's font registry for a theme's font.
   import :: c_char, c_int
   implicit none
   integer(c_int), value,  intent(in)    :: op       !< 0 load, 1 load and make the default, 2 the default's name.
   character(kind=c_char), intent(in)    :: name(*)  !< Name.
   integer(c_int), value,  intent(in)    :: name_len !< Its length.
   character(kind=c_char), intent(inout) :: out(*)   !< Text.
   integer(c_int), value,  intent(in)    :: cap      !< Its room [bytes].
   integer(c_int),         intent(out)   :: out_len  !< Its length.
   integer(c_int)                        :: status   !< Status.
   endfunction fig_style_font
endinterface

contains
   subroutine font_attach()
   !< Nothing to install on the current path: the hub's font registry is its own.
   endsubroutine font_attach

   function font_set(name, size) result(status)
   !< `fig_set_font`.
   character(len=*), intent(in) :: name   !< Font.
   real(c_double),   intent(in) :: size   !< Size (0 keep).
   integer(c_int)               :: status !< Status.

   status = fig_set_font(name, len(name, c_int), size)
   endfunction font_set

   function font_add_fallback(path) result(status)
   !< `fig_add_fallback_font`.
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.

   status = fig_add_fallback_font(path, len(path, c_int))
   endfunction font_add_fallback

   function font_push(name, size) result(status)
   !< `fig_push_font`.
   character(len=*), intent(in) :: name   !< Font, or ''.
   real(c_double),   intent(in) :: size   !< Size (0 keep).
   integer(c_int)               :: status !< Status.

   status = fig_push_font(name, len(name, c_int), size)
   endfunction font_push

   function font_pop() result(status)
   !< `fig_pop_font`.
   integer(c_int) :: status !< Status.

   status = fig_pop_font()
   endfunction font_pop

   function font_style(op, name, out, out_len) result(status)
   !< `fig_style_font`: `out` holds the text's first `len(out)` bytes, `out_len` its length.
   integer(c_int),   intent(in)    :: op      !< Operation.
   character(len=*), intent(in)    :: name    !< Font.
   character(len=*), intent(inout) :: out     !< Text.
   integer(c_int),   intent(out)   :: out_len !< Its length.
   integer(c_int)                  :: status  !< Status.

   status = fig_style_font(op, name, len(name, c_int), out, len(out, c_int), out_len)
   endfunction font_style
endmodule figure_font_registry
