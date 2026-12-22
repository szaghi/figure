!< figure_plot3d_style_impl, the procedures of figure_plot3d_style.
submodule (figure_plot3d_style) figure_plot3d_style_impl
!< figure_plot3d_style_impl, the procedures of figure_plot3d_style.
!< A submodule, so that a use of the module reads its interfaces only (szaghi/figure#18: nvfortran reads
!< every module a module uses, its private uses too).
use figure_cimgui_enums, only : ImGuiCol_Border, ImGuiCol_ButtonActive, ImGuiCol_ButtonHovered, ImGuiCol_FrameBg, &
                                ImGuiCol_PopupBg, ImGuiCol_Text, ImGuiCol_WindowBg
use figure_core, only : core_color, core_style_color_rgba, core_style_var
use figure_core_refloop, only : ref_style_color, ref_style_var

implicit none

! the module's state: here, not in the module, since nvfortran 26.9 does not see a private module entity from an
! internal procedure of a submodule's procedure (szaghi/figure#19 N26)
real(real32)   :: col_stack(4, STACK) = 0.0_real32   !< Colours pushed: the old values.
integer(int32) :: col_stack_idx(STACK) = 0_int32     !< ... which colour.
integer(int32) :: n_col = 0_int32                    !< Colour pushes held.
real(real32)   :: var_stack(2, STACK) = 0.0_real32   !< Variables pushed: the old values.
integer(int32) :: var_stack_idx(STACK) = 0_int32     !< ... which variable.
integer(int32) :: n_var = 0_int32                    !< Variable pushes held.

character(len=*), parameter :: COL_NAMES(NCOL) = ['TitleText    ', 'InlayText    ', 'FrameBg      ', 'PlotBg       ', &
                                                  'PlotBorder   ', 'LegendBg     ', 'LegendBorder ', 'LegendText   ', &
                                                  'AxisText     ', 'AxisGrid     ', 'AxisTick     ', 'AxisBg       ', &
                                                  'AxisBgHovered', 'AxisBgActive '] !< GetStyleColorName.
character(len=*), parameter :: VAR_NAMES(NVAR) = ['LineWeight        ', 'MarkerSize        ', 'FillAlpha         ', &
                                                  'PlotDefaultSize   ', 'PlotMinSize       ', 'PlotPadding       ', &
                                                  'LabelPadding      ', 'ViewScaleFactor   ', 'LegendPadding     ', &
                                                  'LegendInnerPadding', 'LegendSpacing     '] !< FIGURE's field table.
logical, parameter :: VAR_PAIR(NVAR) = [.false., .false., .false., .true., .true., .true., .true., .false., .true., &
                                        .true., .true.] !< A pair (ImVec2), else a float.

contains
   ! colours

   module subroutine style3_vec4(idx, c)
   !< `GetStyleColorVec4`: the colour pushed, else its automatic value (`GetAutoColor`: Dear ImGui's colour of now).
   integer(int32), intent(in)  :: idx  !< Colour (S3_*).
   real(real32),   intent(out) :: c(4) !< RGBA.
   real(real64)                :: g(4) !< Dear ImGui's.
   integer(int32)              :: k    !< Colour looked up: AxisTick's automatic value is AxisGrid's.

   k = idx
   if (k == S3_AXIS_TICK .and. colors(4, k) == -1.0_real32) k = S3_AXIS_GRID
   if (colors(4, k) /= -1.0_real32) then
      c = colors(:, k)
      return
   endif
   select case (k)
   case (S3_TITLE_TEXT, S3_INLAY_TEXT, S3_LEGEND_TEXT, S3_AXIS_TEXT)
      call core_style_color_rgba(ImGuiCol_Text, g)
   case (S3_FRAME_BG)
      call core_style_color_rgba(ImGuiCol_FrameBg, g)
   case (S3_PLOT_BG)
      call core_style_color_rgba(ImGuiCol_WindowBg, g)
   case (S3_PLOT_BORDER, S3_LEGEND_BORDER)
      call core_style_color_rgba(ImGuiCol_Border, g)
   case (S3_LEGEND_BG)
      call core_style_color_rgba(ImGuiCol_PopupBg, g)
   case (S3_AXIS_GRID)
      call core_style_color_rgba(ImGuiCol_Text, g)
      g(4) = real(real(g(4), real32) * 0.25_real32, real64)
   case (S3_AXIS_BG)
      g = 0.0_real64
   case (S3_AXIS_BG_HOVERED)
      call core_style_color_rgba(ImGuiCol_ButtonHovered, g)
   case default
      call core_style_color_rgba(ImGuiCol_ButtonActive, g)
   endselect
   c = real(g, real32)
   endsubroutine style3_vec4

   module function style3_u32(idx) result(col)
   !< `GetStyleColorU32`: `ColorConvertFloat4ToU32` of the colour (no style alpha, as ImPlot3D packs it).
   integer(int32), intent(in) :: idx !< Colour (S3_*).
   integer(int32)             :: col !< Packed.
   real(real32)               :: c(4) !< RGBA.

   call style3_vec4(idx, c)
   col = core_color(real(c(1), real64), real(c(2), real64), real(c(3), real64), real(c(4), real64))
   endfunction style3_u32

   module function style3_color_u32(c) result(col)
   !< `ImGui::GetColorU32(ImVec4)`: a colour packed, its alpha times the style's (`style.Alpha`).
   real(real32), intent(in) :: c(4)  !< RGBA.
   integer(int32)           :: col   !< Packed.
   real(real64)             :: sa(2) !< The style's Alpha.
   integer(int32)           :: na    !< Its values.
   real(real32)             :: a     !< Alpha, in float.

   call core_style_var('Alpha', sa, na)
   a = c(4) * real(sa(1), real32)
   col = core_color(real(c(1), real64), real(c(2), real64), real(c(3), real64), real(a, real64))
   endfunction style3_color_u32

   module function style3_alpha_u32(col) result(c)
   !< `ImGui::GetColorU32(ImU32)`: a packed colour's alpha byte times the style's alpha (truncated; unchanged at 1).
   integer(int32), intent(in) :: col   !< Packed colour.
   integer(int32)             :: c     !< Colour.
   real(real64)               :: sa(2) !< The style's Alpha.
   integer(int32)             :: na    !< Its values.
   integer(int64)             :: u, a  !< Unsigned, alpha.
   real(real32)               :: m     !< Factor.

   c = col
   call core_style_var('Alpha', sa, na)
   m = real(sa(1), real32)
   if (m >= 1.0_real32) return
   u = iand(int(col, int64), 4294967295_int64)
   a = ishft(u, -24)
   a = int(real(a, real32) * m, int64)
   u = ior(iand(u, 16777215_int64), ishft(a, 24))
   if (u >= 2147483648_int64) u = u - 4294967296_int64
   c = int(u, int32)
   endfunction style3_alpha_u32

   module subroutine pf3_push_style_color(name, rgba)
   !< As `ip3_push_style_color` (components): the colour `name` (`ImPlot3DCol_*` without the prefix) until popped.
   character(len=*), intent(in) :: name    !< Colour name.
   real(real64),     intent(in) :: rgba(:) !< 3 or 4 components in [0, 1].
   integer(int32)               :: k       !< Colour.

   if (size(rgba) /= 3 .and. size(rgba) /= 4) error stop 'figure_plot3d_style: a colour has 3 or 4 components'
   k = col_index(name)
   if (k == 0_int32) error stop 'figure_plot3d_style: an unknown ImPlot3D colour name'
   if (n_col == STACK) error stop 'figure_plot3d_style: too many colour pushes'
   n_col = n_col + 1_int32
   col_stack(:, n_col) = colors(:, k)
   col_stack_idx(n_col) = k
   colors(:, k) = 1.0_real32
   colors(1:size(rgba), k) = real(rgba, real32)
   endsubroutine pf3_push_style_color

   module subroutine pf3_pop_style_color(n)
   !< As `ip3_pop_style_color`: the `n` newest colour pushes undone (default 1).
   integer(int32), intent(in), optional :: n !< How many.
   integer(int32)                       :: m, j !< Pops, counter.

   m = 1_int32
   if (present(n)) m = n
   if (m > n_col) error stop 'figure_plot3d_style: more colour pops than pushes'
   do j = 1_int32, m
      colors(:, col_stack_idx(n_col)) = col_stack(:, n_col)
      n_col = n_col - 1_int32
   enddo
   endsubroutine pf3_pop_style_color

   ! variables

   module subroutine push_var_r64(name, value)
   !< A variable of one number until popped.
   character(len=*), intent(in) :: name  !< Variable name.
   real(real64),     intent(in) :: value !< Value.
   real(real64)                 :: v(2)  !< As a pair.

   v(1) = value
   v(2) = 0.0_real64
   call push_var(name, v, .false.)
   endsubroutine push_var_r64

   module subroutine push_var_vec2(name, value)
   !< A variable of a pair until popped.
   character(len=*), intent(in) :: name     !< Variable name.
   real(real64),     intent(in) :: value(2) !< Values.

   call push_var(name, value, .true.)
   endsubroutine push_var_vec2

   subroutine push_var(name, v, pair)
   !< Push a variable (its old value kept), refused when its kind (a number, a pair) differs.
   character(len=*), intent(in) :: name !< Variable name.
   real(real64),     intent(in) :: v(2) !< Values.
   logical,          intent(in) :: pair !< A pair given.
   integer(int32)               :: k    !< Variable.
   real(real32)                 :: w(2) !< Values, single precision.

   k = var_index(name)
   if (k == 0_int32) error stop 'figure_plot3d_style: an unknown ImPlot3D style variable'
   if (VAR_PAIR(k) .neqv. pair) error stop 'figure_plot3d_style: a number for a pair, or a pair for a number'
   if (n_var == STACK) error stop 'figure_plot3d_style: too many variable pushes'
   n_var = n_var + 1_int32
   call get_var(k, var_stack(:, n_var))
   var_stack_idx(n_var) = k
   w = real(v, real32) ! (named: a converted array actual is a heap temporary on nvfortran, #16 S5)
   call set_var(k, w)
   endsubroutine push_var

   module subroutine pf3_pop_style_var(n)
   !< As `ip3_pop_style_var`: the `n` newest variable pushes undone (default 1).
   integer(int32), intent(in), optional :: n !< How many.
   integer(int32)                       :: m, j !< Pops, counter.

   m = 1_int32
   if (present(n)) m = n
   if (m > n_var) error stop 'figure_plot3d_style: more variable pops than pushes'
   do j = 1_int32, m
      call set_var(var_stack_idx(n_var), var_stack(:, n_var))
      n_var = n_var - 1_int32
   enddo
   endsubroutine pf3_pop_style_var

   ! FIGURE's style

   module subroutine ps3_sync()
   !< The colours (as stored: an automatic one stays automatic) and the variables as FIGURE's style holds them in
   !< ImPlot3D's context (`fig_style_color`, `fig_style_var` of the library 2). No allocation (names as substrings).
   integer(int32) :: k        !< Index.
   integer(c_int) :: n, st, l !< Count, status, a name's length.
   real(c_double) :: v(2)     !< Value(s).
   real(c_float)  :: c(4)     !< Colour.
   real(real32)   :: w(2)     !< As floats.

   do k = 1_int32, NCOL
      c = 0.0_c_float
      l = len_trim(COL_NAMES(k), c_int)
      st = ref_style_color(2_c_int, COL_NAMES(k)(1:l), l, 2_c_int, c)
      if (st /= 0_c_int) cycle
      colors(1, k) = real(c(1), real32)
      colors(2, k) = real(c(2), real32)
      colors(3, k) = real(c(3), real32)
      colors(4, k) = real(c(4), real32)
   enddo
   do k = 1_int32, NVAR
      n = 0_c_int
      v = 0.0_c_double
      l = len_trim(VAR_NAMES(k), c_int)
      st = ref_style_var(2_c_int, VAR_NAMES(k)(1:l), l, 0_c_int, v, n)
      if (st /= 0_c_int) cycle
      w(1) = real(v(1), real32)
      w(2) = real(v(2), real32)
      call set_var(k, w)
   enddo
   endsubroutine ps3_sync

   module subroutine ps3_reset()
   !< ImPlot3D's defaults (`ImPlot3DStyle()`), the stacks emptied.
   integer(int32) :: k !< Colour.

   s3_line_weight = 1.0_real32
   s3_marker_size = 4.0_real32
   s3_fill_alpha = 1.0_real32
   s3_default_size = [400.0_real32, 400.0_real32]
   s3_min_size = [200.0_real32, 200.0_real32]
   s3_plot_padding = [10.0_real32, 10.0_real32]
   s3_label_padding = [5.0_real32, 5.0_real32]
   s3_view_factor = 1.0_real32
   s3_legend_padding = [10.0_real32, 10.0_real32]
   s3_legend_inner = [5.0_real32, 5.0_real32]
   s3_legend_spacing = [5.0_real32, 0.0_real32]
   do k = 1_int32, NCOL
      colors(:, k) = [0.0_real32, 0.0_real32, 0.0_real32, -1.0_real32]
   enddo
   n_col = 0_int32
   n_var = 0_int32
   endsubroutine ps3_reset

   module subroutine ps3_color_named(name, mode, rgba, status)
   !< A colour by name (`fig_style_color` of the library 2): mode 0 resolved (`GetStyleColorVec4`), 1 set, 2 as
   !< stored. `status`: 0, 1 an unknown name.
   character(len=*), intent(in)    :: name    !< Name (`ImPlot3DCol_*` without its prefix).
   integer(int32),   intent(in)    :: mode    !< 0 resolved, 1 set, 2 as stored.
   real(real32),     intent(inout) :: rgba(4) !< Colour.
   integer(int32),   intent(out)   :: status  !< Status.
   integer(int32)                  :: k       !< Colour.

   k = col_index(name)
   status = merge(1_int32, 0_int32, k == 0_int32)
   if (status /= 0_int32) return
   select case (mode)
   case (0_int32)
      call style3_vec4(k, rgba)
   case (1_int32)
      colors(:, k) = rgba
   case default
      rgba = colors(:, k)
   endselect
   endsubroutine ps3_color_named

   module subroutine ps3_var_named(name, values, count, status)
   !< A variable's values by name (`fig_style_var` of the library 2: read only), `count` of them. `status`: 0, 1 an
   !< unknown name.
   character(len=*), intent(in)  :: name      !< Name (FIGURE's field table of `ImPlot3DStyle`).
   real(real64),     intent(out) :: values(2) !< Values.
   integer(int32),   intent(out) :: count     !< Their number.
   integer(int32),   intent(out) :: status    !< Status.
   integer(int32)                :: k         !< Variable.
   real(real32)                  :: v(2)      !< As floats.

   values = 0.0_real64
   count = 0_int32
   k = var_index(name)
   status = merge(1_int32, 0_int32, k == 0_int32)
   if (status /= 0_int32) return
   call get_var(k, v)
   values = real(v, real64)
   count = merge(2_int32, 1_int32, VAR_PAIR(k))
   endsubroutine ps3_var_named

   module subroutine ps3_push_named(vars, name, values, count, status)
   !< A push by name (`fig_push_style_color`, `fig_push_style_var` of the library 2): a colour's RGBA (vars false,
   !< count 4) or a variable's values. `status`: 0, 1 an unknown name, 2 a wrong count.
   logical,          intent(in)  :: vars      !< A variable, else a colour.
   character(len=*), intent(in)  :: name      !< Name.
   real(real64),     intent(in)  :: values(:) !< Values.
   integer(int32),   intent(in)  :: count     !< Values given.
   integer(int32),   intent(out) :: status    !< Status.
   integer(int32)                :: k         !< Index.
   real(real64)                  :: v(2)      !< A variable's values.

   status = 0_int32
   if (vars) then
      k = var_index(name)
      if (k == 0_int32) then
         status = 1_int32
      elseif (count /= merge(2_int32, 1_int32, VAR_PAIR(k))) then
         status = 2_int32
      else
         v = 0.0_real64
         v(1:count) = values(1:count)
         call push_var(name, v, VAR_PAIR(k))
      endif
   else
      if (col_index(name) == 0_int32) then
         status = 1_int32
      elseif (count /= 4_int32) then
         status = 2_int32
      else
         call pf3_push_style_color(name, values(1:4))
      endif
   endif
   endsubroutine ps3_push_named

   ! private

   pure function col_index(name) result(k)
   !< A colour's index from its name (0: unknown).
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: k    !< Index.

   do k = 1_int32, NCOL
      if (trim(COL_NAMES(k)) == trim(name)) return
   enddo
   k = 0_int32
   endfunction col_index

   pure function var_index(name) result(k)
   !< A variable's index from its name (0: unknown).
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: k    !< Index.

   do k = 1_int32, NVAR
      if (trim(VAR_NAMES(k)) == trim(name)) return
   enddo
   k = 0_int32
   endfunction var_index

   subroutine get_var(k, v)
   !< A variable's value(s).
   integer(int32), intent(in)  :: k    !< Variable.
   real(real32),   intent(out) :: v(2) !< Value(s).

   v = 0.0_real32
   select case (k)
   case (1_int32)
      v(1) = s3_line_weight
   case (2_int32)
      v(1) = s3_marker_size
   case (3_int32)
      v(1) = s3_fill_alpha
   case (4_int32)
      v = s3_default_size
   case (5_int32)
      v = s3_min_size
   case (6_int32)
      v = s3_plot_padding
   case (7_int32)
      v = s3_label_padding
   case (8_int32)
      v(1) = s3_view_factor
   case (9_int32)
      v = s3_legend_padding
   case (10_int32)
      v = s3_legend_inner
   case default
      v = s3_legend_spacing
   endselect
   endsubroutine get_var

   subroutine set_var(k, v)
   !< A variable set.
   integer(int32), intent(in) :: k    !< Variable.
   real(real32),   intent(in) :: v(2) !< Value(s).

   select case (k)
   case (1_int32)
      s3_line_weight = v(1)
   case (2_int32)
      s3_marker_size = v(1)
   case (3_int32)
      s3_fill_alpha = v(1)
   case (4_int32)
      s3_default_size = v
   case (5_int32)
      s3_min_size = v
   case (6_int32)
      s3_plot_padding = v
   case (7_int32)
      s3_label_padding = v
   case (8_int32)
      s3_view_factor = v(1)
   case (9_int32)
      s3_legend_padding = v
   case (10_int32)
      s3_legend_inner = v
   case default
      s3_legend_spacing = v
   endselect
   endsubroutine set_var
endsubmodule figure_plot3d_style_impl
