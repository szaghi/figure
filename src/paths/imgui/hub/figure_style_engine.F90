!< figure_style_engine, FIGURE's style engine on the current path: the native layer's entries, wrapped.
module figure_style_engine
!< figure_style_engine, FIGURE's style engine on the current path: the native layer's entries, wrapped.
!<
!< szaghi/figure#15 G3 (the hub map's H3). The seam's current-path implementation: each procedure calls
!< native/figure_native.cpp's entry of the same name (`fig_set_style_parts`, `fig_palette_color`, `fig_style_lines`,
!< `fig_input_system_theme`, `fig_load_style`, `fig_save_style`, `fig_push_style_color`, `fig_push_style_var`,
!< `fig_pop_style`, `fig_style_color`, `fig_style_var`) with a name's length taken from the Fortran text; the Fortran
!< path's (src/paths/fortran/hub/) is the engine in Fortran, with the same arguments, results and messages.
!< `style_attach` installs nothing here: the hub's own engine runs.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int
use figure_c_native, only : fig_input_system_theme, fig_load_style, fig_palette_color, fig_pop_style, &
                            fig_push_style_color, fig_push_style_var, fig_save_style, fig_set_style_parts, &
                            fig_style_color, fig_style_lines, fig_style_var

implicit none
private
public :: style_attach
public :: style_set_parts, style_palette_color, style_lines, style_input_system_theme, style_load, style_save
public :: style_push_color, style_push_var, style_pop, style_color, style_var

contains
   subroutine style_attach()
   !< Nothing to install on the current path: the hub's style engine is its own.
   endsubroutine style_attach

   function style_set_parts(name, look, palette, auto_dark, auto_light, lines) result(status)
   !< `fig_set_style_parts`.
   character(len=*), intent(in) :: name       !< Theme ('' keep).
   character(len=*), intent(in) :: look       !< Look.
   character(len=*), intent(in) :: palette    !< Palette.
   character(len=*), intent(in) :: auto_dark  !< auto_dark.
   character(len=*), intent(in) :: auto_light !< auto_light.
   character(len=*), intent(in) :: lines      !< Line palette.
   integer(c_int)               :: status     !< Status.

   status = fig_set_style_parts(name, len(name, c_int), look, len(look, c_int), palette, len(palette, c_int), &
                                auto_dark, len(auto_dark, c_int), auto_light, len(auto_light, c_int), lines, &
                                len(lines, c_int))
   endfunction style_set_parts

   function style_palette_color(role, rgba) result(status)
   !< `fig_palette_color`.
   character(len=*), intent(in)    :: role    !< Role name.
   real(c_float),    intent(inout) :: rgba(4) !< Colour (untouched on a failure).
   integer(c_int)                  :: status  !< Status.

   status = fig_palette_color(role, len(role, c_int), rgba)
   endfunction style_palette_color

   function style_lines(colors, cap, n, generation) result(status)
   !< `fig_style_lines`.
   integer(c_int), intent(inout) :: colors(*)  !< Colours.
   integer(c_int), intent(in)    :: cap        !< Room.
   integer(c_int), intent(out)   :: n          !< Their number.
   integer(c_int), intent(out)   :: generation !< Generation.
   integer(c_int)                :: status     !< Status.

   status = fig_style_lines(colors, cap, n, generation)
   endfunction style_lines

   function style_input_system_theme(theme) result(status)
   !< `fig_input_system_theme`.
   integer(c_int), intent(in) :: theme  !< 0, 1, 2.
   integer(c_int)             :: status !< Status.

   status = fig_input_system_theme(theme)
   endfunction style_input_system_theme

   function style_load(path) result(status)
   !< `fig_load_style`.
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.

   status = fig_load_style(path, len(path, c_int))
   endfunction style_load

   function style_save(path) result(status)
   !< `fig_save_style`.
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.

   status = fig_save_style(path, len(path, c_int))
   endfunction style_save

   function style_push_color(lib, name, rgba) result(status)
   !< `fig_push_style_color`.
   integer(c_int),   intent(in) :: lib     !< Library.
   character(len=*), intent(in) :: name    !< Name.
   real(c_float),    intent(in) :: rgba(4) !< Colour.
   integer(c_int)               :: status  !< Status.

   status = fig_push_style_color(lib, name, len(name, c_int), rgba)
   endfunction style_push_color

   function style_push_var(lib, name, values, count) result(status)
   !< `fig_push_style_var`.
   integer(c_int),   intent(in) :: lib       !< Library.
   character(len=*), intent(in) :: name      !< Name.
   real(c_double),   intent(in) :: values(*) !< Values.
   integer(c_int),   intent(in) :: count     !< Their number.
   integer(c_int)               :: status    !< Status.

   status = fig_push_style_var(lib, name, len(name, c_int), values, count)
   endfunction style_push_var

   function style_pop(vars, n) result(status)
   !< `fig_pop_style`.
   integer(c_int), intent(in) :: vars   !< 1 variables, 0 colours.
   integer(c_int), intent(in) :: n      !< How many.
   integer(c_int)             :: status !< Status.

   status = fig_pop_style(vars, n)
   endfunction style_pop

   function style_color(lib, name, set, rgba) result(status)
   !< `fig_style_color`.
   integer(c_int),   intent(in)    :: lib     !< Library.
   character(len=*), intent(in)    :: name    !< Name.
   integer(c_int),   intent(in)    :: set     !< 0 read, 1 set, 2 as stored.
   real(c_float),    intent(inout) :: rgba(4) !< Colour.
   integer(c_int)                  :: status  !< Status.

   status = fig_style_color(lib, name, len(name, c_int), set, rgba)
   endfunction style_color

   function style_var(lib, name, set, values, count) result(status)
   !< `fig_style_var`.
   integer(c_int),   intent(in)    :: lib       !< Library.
   character(len=*), intent(in)    :: name      !< Name.
   integer(c_int),   intent(in)    :: set       !< 0 read, 1 set.
   real(c_double),   intent(inout) :: values(2) !< Values.
   integer(c_int),   intent(inout) :: count     !< Their number.
   integer(c_int)                  :: status    !< Status.

   status = fig_style_var(lib, name, len(name, c_int), set, values, count)
   endfunction style_var
endmodule figure_style_engine
