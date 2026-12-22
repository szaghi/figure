!< figure_plot3d_style, the Fortran 3-D frame's style: ImPlot3D's colours and variables, pushed and popped by name.
module figure_plot3d_style
!< figure_plot3d_style, the Fortran 3-D frame's style: ImPlot3D's colours and variables, pushed and popped by name.
!<
!< szaghi/figure#15 P13, the style. `ImPlot3DStyle` on the Fortran path: its 14 colours (`ImPlot3DCol_*`, automatic until
!< pushed: `GetAutoColor` derives each from Dear ImGui's style at the time it is read, so a theme reaches the 3-D plots
!< through Dear ImGui's colours, as in the Dear ImGui build, where FIGURE's themes set no ImPlot3D colour) and the 11
!< variables FIGURE's `ip3_push_style_var` names (`LineWeight`, `MarkerSize`, `FillAlpha`, `PlotDefaultSize`,
!< `PlotMinSize`, `PlotPadding`, `LabelPadding`, `ViewScaleFactor`, `LegendPadding`, `LegendInnerPadding`,
!< `LegendSpacing`), with ImPlot3D's defaults. `pf3_push_style_color`, `pf3_pop_style_color`, `pf3_push_style_var`,
!< `pf3_pop_style_var` mirror figure_style's `ip3_*` (the names, the 3 or 4 components, a pair or a number), on stacks of
!< their own (figure_style's native stack is one for the three libraries: an `ip3_pop_*` pops the newest push of any of
!< them; here only the 3-D style's).
!<
!< The frame reads a colour as `GetStyleColorVec4` (`style3_vec4`) or `GetStyleColorU32` (`style3_u32`: packed without
!< the style's alpha, as ImPlot3D packs it) and the variables as the module's protected values; where ImPlot3D packs
!< with Dear ImGui's `GetColorU32` (the grid, the legend's text, the items' lines, fills and markers) the alpha is
!< times the style's (`style3_color_u32`, `style3_alpha_u32`).
!<
!< FIGURE's ImPlot3D style on the Fortran path (szaghi/figure#15 G2, option A): the native layer's style functions read
!< this store and every change reaches it (`fig_plot_style_hooks`, registered by figure_plot_hooks'
!< `plot_native_install`): `ip3_push_style_*` and `ip3_pop_style_*` stay figure_style's, on its one native stack, as
!< in the Dear ImGui build, each push and pop of the library 2 made here too (`ps3_push_named`, the pops); `ps3_color_named`
!< and `ps3_var_named` give a colour or a variable by name, with a status. `ps3_sync` takes the colours (as stored) and
!< the variables as `fig_style_color` and `fig_style_var` of the library 2 give them: this store's own (the
!< side-by-side tests). `ps3_reset`: ImPlot3D's defaults, the stacks emptied (a new context).
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64

implicit none
private
public :: style3_vec4, style3_u32, style3_color_u32, style3_alpha_u32
public :: pf3_push_style_color, pf3_pop_style_color, pf3_push_style_var, pf3_pop_style_var
public :: ps3_sync, ps3_reset, ps3_color_named, ps3_var_named, ps3_push_named
public :: S3_TITLE_TEXT, S3_INLAY_TEXT, S3_FRAME_BG, S3_PLOT_BG, S3_PLOT_BORDER, S3_LEGEND_BG, S3_LEGEND_BORDER, &
          S3_LEGEND_TEXT, S3_AXIS_TEXT, S3_AXIS_GRID, S3_AXIS_TICK, S3_AXIS_BG, S3_AXIS_BG_HOVERED, S3_AXIS_BG_ACTIVE
public :: s3_line_weight, s3_marker_size, s3_fill_alpha, s3_default_size, s3_min_size, s3_plot_padding, &
          s3_label_padding, s3_view_factor, s3_legend_padding, s3_legend_inner, s3_legend_spacing

! ImPlot3DCol (1-based)
integer(int32), parameter :: S3_TITLE_TEXT = 1_int32, S3_INLAY_TEXT = 2_int32, S3_FRAME_BG = 3_int32,          &
                             S3_PLOT_BG = 4_int32, S3_PLOT_BORDER = 5_int32, S3_LEGEND_BG = 6_int32,           &
                             S3_LEGEND_BORDER = 7_int32, S3_LEGEND_TEXT = 8_int32, S3_AXIS_TEXT = 9_int32,     &
                             S3_AXIS_GRID = 10_int32, S3_AXIS_TICK = 11_int32, S3_AXIS_BG = 12_int32,          &
                             S3_AXIS_BG_HOVERED = 13_int32, S3_AXIS_BG_ACTIVE = 14_int32 !< Colours.
integer(int32), parameter :: NCOL = 14_int32  !< ImPlot3DCol_COUNT.
integer(int32), parameter :: NVAR = 11_int32  !< Variables.
integer(int32), parameter :: STACK = 4096_int32 !< Pushes held at most.

real(real32), protected :: s3_line_weight = 1.0_real32                    !< LineWeight.
real(real32), protected :: s3_marker_size = 4.0_real32                    !< MarkerSize.
real(real32), protected :: s3_fill_alpha = 1.0_real32                     !< FillAlpha.
real(real32), protected :: s3_default_size(2) = [400.0_real32, 400.0_real32] !< PlotDefaultSize.
real(real32), protected :: s3_min_size(2) = [200.0_real32, 200.0_real32]  !< PlotMinSize.
real(real32), protected :: s3_plot_padding(2) = [10.0_real32, 10.0_real32] !< PlotPadding.
real(real32), protected :: s3_label_padding(2) = [5.0_real32, 5.0_real32] !< LabelPadding.
real(real32), protected :: s3_view_factor = 1.0_real32                    !< ViewScaleFactor.
real(real32), protected :: s3_legend_padding(2) = [10.0_real32, 10.0_real32] !< LegendPadding.
real(real32), protected :: s3_legend_inner(2) = [5.0_real32, 5.0_real32]  !< LegendInnerPadding.
real(real32), protected :: s3_legend_spacing(2) = [5.0_real32, 0.0_real32] !< LegendSpacing.

real(real32)   :: colors(4, NCOL) = reshape([0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32, &
                                             0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32], [4, 14]) !< The colours:
                                    !< alpha -1 automatic (IMPLOT3D_AUTO_COL).

interface pf3_push_style_var
   !< As `ip3_push_style_var`: a variable of one number, or of a pair.
   module procedure push_var_r64, push_var_vec2
endinterface pf3_push_style_var

interface
   module subroutine style3_vec4(idx, c)
   !< `GetStyleColorVec4`: the colour pushed, else its automatic value (`GetAutoColor`: Dear ImGui's colour of now).
   integer(int32), intent(in)  :: idx  !< Colour (S3_*).
   real(real32),   intent(out) :: c(4) !< RGBA.
   endsubroutine style3_vec4

   module function style3_u32(idx) result(col)
   !< `GetStyleColorU32`: `ColorConvertFloat4ToU32` of the colour (no style alpha, as ImPlot3D packs it).
   integer(int32), intent(in) :: idx !< Colour (S3_*).
   integer(int32)             :: col !< Packed.
   endfunction style3_u32

   module function style3_color_u32(c) result(col)
   !< `ImGui::GetColorU32(ImVec4)`: a colour packed, its alpha times the style's (`style.Alpha`).
   real(real32), intent(in) :: c(4)  !< RGBA.
   integer(int32)           :: col   !< Packed.
   endfunction style3_color_u32

   module function style3_alpha_u32(col) result(c)
   !< `ImGui::GetColorU32(ImU32)`: a packed colour's alpha byte times the style's alpha (truncated; unchanged at 1).
   integer(int32), intent(in) :: col   !< Packed colour.
   integer(int32)             :: c     !< Colour.
   endfunction style3_alpha_u32

   module subroutine pf3_push_style_color(name, rgba)
   !< As `ip3_push_style_color` (components): the colour `name` (`ImPlot3DCol_*` without the prefix) until popped.
   character(len=*), intent(in) :: name    !< Colour name.
   real(real64),     intent(in) :: rgba(:) !< 3 or 4 components in [0, 1].
   endsubroutine pf3_push_style_color

   module subroutine pf3_pop_style_color(n)
   !< As `ip3_pop_style_color`: the `n` newest colour pushes undone (default 1).
   integer(int32), intent(in), optional :: n !< How many.
   endsubroutine pf3_pop_style_color

   module subroutine push_var_r64(name, value)
   !< A variable of one number until popped.
   character(len=*), intent(in) :: name  !< Variable name.
   real(real64),     intent(in) :: value !< Value.
   endsubroutine push_var_r64

   module subroutine push_var_vec2(name, value)
   !< A variable of a pair until popped.
   character(len=*), intent(in) :: name     !< Variable name.
   real(real64),     intent(in) :: value(2) !< Values.
   endsubroutine push_var_vec2

   module subroutine pf3_pop_style_var(n)
   !< As `ip3_pop_style_var`: the `n` newest variable pushes undone (default 1).
   integer(int32), intent(in), optional :: n !< How many.
   endsubroutine pf3_pop_style_var

   module subroutine ps3_sync()
   !< The colours (as stored: an automatic one stays automatic) and the variables as FIGURE's style holds them in
   !< ImPlot3D's context (`fig_style_color`, `fig_style_var` of the library 2). No allocation (names as substrings).
   endsubroutine ps3_sync

   module subroutine ps3_reset()
   !< ImPlot3D's defaults (`ImPlot3DStyle()`), the stacks emptied.
   endsubroutine ps3_reset

   module subroutine ps3_color_named(name, mode, rgba, status)
   !< A colour by name (`fig_style_color` of the library 2): mode 0 resolved (`GetStyleColorVec4`), 1 set, 2 as
   !< stored. `status`: 0, 1 an unknown name.
   character(len=*), intent(in)    :: name    !< Name (`ImPlot3DCol_*` without its prefix).
   integer(int32),   intent(in)    :: mode    !< 0 resolved, 1 set, 2 as stored.
   real(real32),     intent(inout) :: rgba(4) !< Colour.
   integer(int32),   intent(out)   :: status  !< Status.
   endsubroutine ps3_color_named

   module subroutine ps3_var_named(name, values, count, status)
   !< A variable's values by name (`fig_style_var` of the library 2: read only), `count` of them. `status`: 0, 1 an
   !< unknown name.
   character(len=*), intent(in)  :: name      !< Name (FIGURE's field table of `ImPlot3DStyle`).
   real(real64),     intent(out) :: values(2) !< Values.
   integer(int32),   intent(out) :: count     !< Their number.
   integer(int32),   intent(out) :: status    !< Status.
   endsubroutine ps3_var_named

   module subroutine ps3_push_named(vars, name, values, count, status)
   !< A push by name (`fig_push_style_color`, `fig_push_style_var` of the library 2): a colour's RGBA (vars false,
   !< count 4) or a variable's values. `status`: 0, 1 an unknown name, 2 a wrong count.
   logical,          intent(in)  :: vars      !< A variable, else a colour.
   character(len=*), intent(in)  :: name      !< Name.
   real(real64),     intent(in)  :: values(:) !< Values.
   integer(int32),   intent(in)  :: count     !< Values given.
   integer(int32),   intent(out) :: status    !< Status.
   endsubroutine ps3_push_named
endinterface
endmodule figure_plot3d_style
