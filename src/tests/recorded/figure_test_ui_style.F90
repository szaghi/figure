!< figure_test_ui_style, the Fortran core's style (figure_ui_style), field by field, recorded.
program figure_test_ui_style
!< figure_test_ui_style, the Fortran core's style (figure_ui_style), field by field, recorded.
!<
!< szaghi/figure#15 P17, P27 (K12): every field of a `ui_style`, in `ImGuiStyle`'s declaration order (imgui.h 1.93.2
!< WIP), bit for bit (the floats' bit patterns), checked against the values recorded from B where they equalled Dear
!< ImGui's `ImGuiStyle` (figure_test_expect, src/tests/data/sbs):
!<
!< - (a) `type(ui_style)`'s defaults (Dear ImGui's: a new `ImGuiStyle`);
!< - (b) `style_colors_dark`, `style_colors_light`, `style_colors_classic` (`StyleColorsDark`, `StyleColorsLight`,
!<   `StyleColorsClassic` on a new style);
!< - (c) `style_scale_all_sizes` (`ImGuiStyle::ScaleAllSizes`) for scales 1.25, 1.5, 2, 0.75, 1.37 and 3.1, on a new
!<   style and on one with fractional and negative sizes and positive close-button widths, and scaled twice (1.5 then
!<   0.75);
!< - (d) `style_default_theme(st, 1)` (the headless application's style, the theme `"seal"`); `style_derive_colors`
!<   with the roles of the palettes `nord` and `catppuccin-latte` (`app%set_style(palette=...)`);
!< - (e) the names: every field of FIGURE's table (`style_var_name`, `style_var_index`, `style_var_kind`) set through
!<   FIGURE's public `ig_set_style_var` on the live style and through `style_set_var` on the Fortran one (the values
!<   that changed from the theme checked, `set <name>: changed`), read back by `style_get_var` and `ig_get_style_var`;
!<   every colour's name (`colour name`, Dear ImGui's `GetStyleColorName`), each colour set through
!<   `ig_set_style_color` and in `colors(:, style_color_index(name))`; unknown names refused.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object, ig_get_style_var, ig_set_style_color, ig_set_style_var
use figure_ui_style, only : ui_style, style_colors_classic, style_colors_dark, style_colors_light, style_color_index, &
                            style_color_name, style_default_theme, style_derive_colors, style_get_var,               &
                            style_scale_all_sizes, style_set_var, style_var_index, style_var_kind, style_var_name,   &
                            UI_COL_COUNT, UI_ROLE_COUNT, UI_STYLE_BOOL, UI_STYLE_FLOAT, UI_STYLE_INT,                &
                            UI_STYLE_NAME_LEN, UI_STYLE_VARS, UI_STYLE_VEC2
use figure_test_expect, only : expect, expect_done

implicit none

! ImGuiStyle's fields (imgui.h 1.93.2 WIP), in declaration order
integer(int32), parameter :: NFIELD = 80_int32   !< Fields, in declaration order.
integer(int32), parameter :: NVAL = 347_int32      !< Values: a float, a bool, an int one; an ImVec2 two; Colors 4 per colour.
character(len=32), parameter :: FNAME(NFIELD) = [character(len=32) :: &
   'FontSizeBase', &
   'FontScaleMain', &
   'FontScaleDpi', &
   'Alpha', &
   'DisabledAlpha', &
   'WindowPadding', &
   'WindowRounding', &
   'WindowBorderSize', &
   'WindowBorderHoverPadding', &
   'WindowMinSize', &
   'WindowTitleAlign', &
   'WindowMenuButtonPosition', &
   'ChildRounding', &
   'ChildBorderSize', &
   'PopupRounding', &
   'PopupBorderSize', &
   'FramePadding', &
   'FrameRounding', &
   'FrameBorderSize', &
   'ItemSpacing', &
   'ItemInnerSpacing', &
   'CellPadding', &
   'TouchExtraPadding', &
   'IndentSpacing', &
   'ColumnsMinSpacing', &
   'ScrollbarSize', &
   'ScrollbarRounding', &
   'ScrollbarPadding', &
   'GrabMinSize', &
   'GrabRounding', &
   'LogSliderDeadzone', &
   'ImageRounding', &
   'ImageBorderSize', &
   'TabRounding', &
   'TabBorderSize', &
   'TabMinWidthBase', &
   'TabMinWidthShrink', &
   'TabCloseButtonMinWidthSelected', &
   'TabCloseButtonMinWidthUnselected', &
   'TabBarBorderSize', &
   'TabBarOverlineSize', &
   'TableAngledHeadersAngle', &
   'TableAngledHeadersTextAlign', &
   'TreeLinesFlags', &
   'TreeLinesSize', &
   'TreeLinesRounding', &
   'MenuItemRounding', &
   'SelectableRounding', &
   'DragDropTargetRounding', &
   'DragDropTargetBorderSize', &
   'DragDropTargetPadding', &
   'ColorMarkerSize', &
   'ColorButtonPosition', &
   'ButtonTextAlign', &
   'SelectableTextAlign', &
   'InputTextCursorSize', &
   'SeparatorSize', &
   'SeparatorTextBorderSize', &
   'SeparatorTextAlign', &
   'SeparatorTextPadding', &
   'DisplayWindowPadding', &
   'DisplaySafeAreaPadding', &
   'DockingNodeHasCloseButton', &
   'DockingSeparatorSize', &
   'MouseCursorScale', &
   'SymbolArrowSizeFactor', &
   'SymbolArrowThicknessFactor', &
   'AntiAliasedLines', &
   'AntiAliasedLineEnds', &
   'AntiAliasedFill', &
   'CurveTessellationMaxError', &
   'CircleTessellationMaxError', &
   'Colors', &
   'HoverStationaryDelay', &
   'HoverDelayShort', &
   'HoverDelayNormal', &
   'HoverFlagsForTooltipMouse', &
   'HoverFlagsForTooltipNav', &
   '_MainScale', &
   '_NextFrameFontSizeBase'  &
   ] !< Field names.
character(len=1), parameter :: FKIND(NFIELD) = [character(len=1) :: &
   'F', 'F', 'F', 'F', 'F', 'V', 'F', 'F', 'F', 'V', 'V', 'I', 'F', 'F', 'F', 'F', &
   'V', 'F', 'F', 'V', 'V', 'V', 'V', 'F', 'F', 'F', 'F', 'F', 'F', 'F', 'F', 'F', &
   'F', 'F', 'F', 'F', 'F', 'F', 'F', 'F', 'F', 'F', 'V', 'I', 'F', 'F', 'F', 'F', &
   'F', 'F', 'F', 'F', 'I', 'V', 'V', 'F', 'F', 'F', 'V', 'V', 'V', 'V', 'B', 'F', &
   'F', 'V', 'F', 'B', 'B', 'B', 'F', 'F', 'C', 'F', 'F', 'F', 'I', 'I', 'F', 'F'  &
   ] !< Kinds: F float, V ImVec2, B bool, I int (enumeration, flags), C the colours.
real(c_float), parameter :: SCALES(6) = [1.25_c_float, 1.5_c_float, 2.0_c_float, 0.75_c_float, 1.37_c_float, &
                                         3.1_c_float] !< Scales of (c).
type(app_object)           :: app               !< Application.
type(ui_style)             :: st                !< B's style.
type(ui_style)             :: theme             !< B's default theme.
integer(int64)             :: vb(NVAL)          !< B's values (bit patterns).
integer(int64)             :: vt(NVAL)          !< B's values of the default theme (the fields set by name differ).
integer(int32)             :: vfield(NVAL)      !< Each value's field.
integer(int32)             :: nv                !< Values put.
integer(int32)             :: ncmp(5)           !< Values checked per part.
integer(int32)             :: nset              !< Fields set by name in (e).
logical                    :: names_ok          !< The names resolve as expected.
logical                    :: ok_e              !< The recorded checks passed.
logical                    :: test_passed(6)    !< The recorded checks, (a) to (e).
real(c_float)              :: roles(4, UI_ROLE_COUNT) !< A palette's roles.
integer(int32)             :: i                 !< Counter.

nv = 0_int32
ncmp = 0_int32
call app%init_headless(640_int32, 480_int32)
do i = 1_int32, 3_int32
   if (.not. app%next_frame()) error stop 'figure_test_ui_style: next_frame returned false headless'
enddo
call value_fields()

! (a) the defaults
call compare(1_int32, 'defaults', st)

! (b) the three colour sets
call style_colors_light(st)
call compare(2_int32, 'StyleColorsLight', st)
call style_colors_classic(st)
call compare(2_int32, 'StyleColorsClassic', st)
call style_colors_dark(st)
call compare(2_int32, 'StyleColorsDark', st)

! (c) the sizes scaled
do i = 1_int32, size(SCALES, kind=int32)
   call scaled(SCALES(i), .false.)
   call scaled(SCALES(i), .true.)
enddo
block
   type(ui_style) :: fresh !< A new style.

   st = fresh
   call style_scale_all_sizes(st, 1.5_c_float)
   call style_scale_all_sizes(st, 0.75_c_float)
   call compare(3_int32, 'scaled twice', st)
endblock

! (d) FIGURE's default theme, palettes
call style_default_theme(theme, 1.0_c_float)
call compare(4_int32, 'theme seal', theme)
call palette_roles('nord', roles)
st = theme
call style_derive_colors(st, roles)
call compare(4_int32, 'palette nord', st)
call palette_roles('catppuccin-latte', roles)
st = theme
call style_derive_colors(st, roles)
call compare(4_int32, 'palette catppuccin-latte', st)
call compare(4_int32, 'theme seal again', theme)

! (e) by name
names_ok = .true.
call by_name()
call app%destroy()
call expect_done(ok_e)

test_passed(1) = ok_e
test_passed(2) = ncmp(1) == NVAL
test_passed(3) = ncmp(2) == 3_int32 * NVAL
test_passed(4) = ncmp(3) == (2_int32 * size(SCALES, kind=int32) + 1_int32) * NVAL
test_passed(5) = ncmp(4) == 4_int32 * NVAL
test_passed(6) = names_ok .and. nset == UI_STYLE_VARS
write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_style: fields ', NFIELD, ', values per style ', NVAL
write(output_unit, '(A,5(I0,A))') 'figure_test_ui_style: values checked: (a) ', ncmp(1), ', (b) ', ncmp(2), ', (c) ', &
                                  ncmp(3), ', (d) ', ncmp(4), ', (e) ', ncmp(5), ''
write(output_unit, '(A,I0,A,I0,A,L1)') 'figure_test_ui_style: fields set by name ', nset, ', colours by name ', &
                                       UI_COL_COUNT, ', names as expected ', names_ok
write(output_unit, '(A,*(L2))') 'figure_test_ui_style checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   subroutine value_fields()
   !< Each value's field (`vfield`), in the order `cpp_values` and `b_values` put them.
   integer(int32) :: j !< Field.
   integer(int32) :: n !< Values of the field.
   integer(int32) :: k !< Value.

   nv = 0_int32
   do j = 1_int32, NFIELD
      select case (FKIND(j))
      case ('V')
         n = 2_int32
      case ('C')
         n = 4_int32 * UI_COL_COUNT
      case default
         n = 1_int32
      endselect
      do k = 1_int32, n
         nv = nv + 1_int32
         vfield(nv) = j
      enddo
   enddo
   if (nv /= NVAL) error stop 'figure_test_ui_style: the values do not add up'
   endsubroutine value_fields

   subroutine b_values(st, v)
   !< B's values, in the C++ order, component by component.
   type(ui_style), intent(in)  :: st      !< Style.
   integer(int64), intent(out) :: v(NVAL) !< Values.
   integer(int32)              :: n       !< Values put.
   integer(int32)              :: c       !< Colour.
   integer(int32)              :: k       !< Component.

   n = 0_int32
   call put_f(v, n, st%font_size_base)
   call put_f(v, n, st%font_scale_main)
   call put_f(v, n, st%font_scale_dpi)
   call put_f(v, n, st%alpha)
   call put_f(v, n, st%disabled_alpha)
   call put_f(v, n, st%window_padding(1))
   call put_f(v, n, st%window_padding(2))
   call put_f(v, n, st%window_rounding)
   call put_f(v, n, st%window_border_size)
   call put_f(v, n, st%window_border_hover_padding)
   call put_f(v, n, st%window_min_size(1))
   call put_f(v, n, st%window_min_size(2))
   call put_f(v, n, st%window_title_align(1))
   call put_f(v, n, st%window_title_align(2))
   call put_i(v, n, st%window_menu_button_position)
   call put_f(v, n, st%child_rounding)
   call put_f(v, n, st%child_border_size)
   call put_f(v, n, st%popup_rounding)
   call put_f(v, n, st%popup_border_size)
   call put_f(v, n, st%frame_padding(1))
   call put_f(v, n, st%frame_padding(2))
   call put_f(v, n, st%frame_rounding)
   call put_f(v, n, st%frame_border_size)
   call put_f(v, n, st%item_spacing(1))
   call put_f(v, n, st%item_spacing(2))
   call put_f(v, n, st%item_inner_spacing(1))
   call put_f(v, n, st%item_inner_spacing(2))
   call put_f(v, n, st%cell_padding(1))
   call put_f(v, n, st%cell_padding(2))
   call put_f(v, n, st%touch_extra_padding(1))
   call put_f(v, n, st%touch_extra_padding(2))
   call put_f(v, n, st%indent_spacing)
   call put_f(v, n, st%columns_min_spacing)
   call put_f(v, n, st%scrollbar_size)
   call put_f(v, n, st%scrollbar_rounding)
   call put_f(v, n, st%scrollbar_padding)
   call put_f(v, n, st%grab_min_size)
   call put_f(v, n, st%grab_rounding)
   call put_f(v, n, st%log_slider_deadzone)
   call put_f(v, n, st%image_rounding)
   call put_f(v, n, st%image_border_size)
   call put_f(v, n, st%tab_rounding)
   call put_f(v, n, st%tab_border_size)
   call put_f(v, n, st%tab_min_width_base)
   call put_f(v, n, st%tab_min_width_shrink)
   call put_f(v, n, st%tab_close_button_min_width_selected)
   call put_f(v, n, st%tab_close_button_min_width_unselected)
   call put_f(v, n, st%tab_bar_border_size)
   call put_f(v, n, st%tab_bar_overline_size)
   call put_f(v, n, st%table_angled_headers_angle)
   call put_f(v, n, st%table_angled_headers_text_align(1))
   call put_f(v, n, st%table_angled_headers_text_align(2))
   call put_i(v, n, st%tree_lines_flags)
   call put_f(v, n, st%tree_lines_size)
   call put_f(v, n, st%tree_lines_rounding)
   call put_f(v, n, st%menu_item_rounding)
   call put_f(v, n, st%selectable_rounding)
   call put_f(v, n, st%drag_drop_target_rounding)
   call put_f(v, n, st%drag_drop_target_border_size)
   call put_f(v, n, st%drag_drop_target_padding)
   call put_f(v, n, st%color_marker_size)
   call put_i(v, n, st%color_button_position)
   call put_f(v, n, st%button_text_align(1))
   call put_f(v, n, st%button_text_align(2))
   call put_f(v, n, st%selectable_text_align(1))
   call put_f(v, n, st%selectable_text_align(2))
   call put_f(v, n, st%input_text_cursor_size)
   call put_f(v, n, st%separator_size)
   call put_f(v, n, st%separator_text_border_size)
   call put_f(v, n, st%separator_text_align(1))
   call put_f(v, n, st%separator_text_align(2))
   call put_f(v, n, st%separator_text_padding(1))
   call put_f(v, n, st%separator_text_padding(2))
   call put_f(v, n, st%display_window_padding(1))
   call put_f(v, n, st%display_window_padding(2))
   call put_f(v, n, st%display_safe_area_padding(1))
   call put_f(v, n, st%display_safe_area_padding(2))
   call put_l(v, n, st%docking_node_has_close_button)
   call put_f(v, n, st%docking_separator_size)
   call put_f(v, n, st%mouse_cursor_scale)
   call put_f(v, n, st%symbol_arrow_size_factor(1))
   call put_f(v, n, st%symbol_arrow_size_factor(2))
   call put_f(v, n, st%symbol_arrow_thickness_factor)
   call put_l(v, n, st%anti_aliased_lines)
   call put_l(v, n, st%anti_aliased_line_ends)
   call put_l(v, n, st%anti_aliased_fill)
   call put_f(v, n, st%curve_tessellation_max_error)
   call put_f(v, n, st%circle_tessellation_max_error)
   do c = 0_int32, UI_COL_COUNT - 1_int32
      do k = 1_int32, 4_int32
         call put_f(v, n, st%colors(k, c))
      enddo
   enddo
   call put_f(v, n, st%hover_stationary_delay)
   call put_f(v, n, st%hover_delay_short)
   call put_f(v, n, st%hover_delay_normal)
   call put_i(v, n, st%hover_flags_for_tooltip_mouse)
   call put_i(v, n, st%hover_flags_for_tooltip_nav)
   call put_f(v, n, st%main_scale)
   call put_f(v, n, st%next_frame_font_size_base)
   endsubroutine b_values

   subroutine put_f(v, n, x)
   !< Put a float's bit pattern.
   integer(int64), intent(inout) :: v(NVAL) !< Values.
   integer(int32), intent(inout) :: n       !< Values put.
   real(c_float),  intent(in)    :: x       !< Value.

   n = n + 1_int32
   v(n) = int(transfer(x, 0_int32), int64)
   endsubroutine put_f

   subroutine put_l(v, n, x)
   !< Put a logical as 0 or 1.
   integer(int64), intent(inout) :: v(NVAL) !< Values.
   integer(int32), intent(inout) :: n       !< Values put.
   logical,        intent(in)    :: x       !< Value.

   n = n + 1_int32
   v(n) = merge(1_int64, 0_int64, x)
   endsubroutine put_l

   subroutine put_i(v, n, x)
   !< Put an integer.
   integer(int64), intent(inout) :: v(NVAL) !< Values.
   integer(int32), intent(inout) :: n       !< Values put.
   integer(int32), intent(in)    :: x       !< Value.

   n = n + 1_int32
   v(n) = int(x, int64)
   endsubroutine put_i

   subroutine compare(check, what, st)
   !< B's style's values checked (`record`), counted under `check`.
   integer(int32),   intent(in) :: check !< Check (1 to 5: (a) to (e)).
   character(len=*), intent(in) :: what  !< What is checked.
   type(ui_style),   intent(in) :: st    !< B's style.

   call b_values(st, vb)
   call record(what)
   ncmp(check) = ncmp(check) + NVAL
   endsubroutine compare

   subroutine record(what)
   !< B's values (`vb`) checked under `what`: all of them, or for a field set by name (`set <name>`) those that differ
   !< from the default theme's (`vt`), as `count, index, value, index, value, ...` (`<what>: changed`).
   character(len=*), intent(in) :: what           !< What is checked.
   integer(int32)               :: d(2 * NVAL + 1) !< Differences.
   integer(int32)               :: k, m           !< Value, differences.

   if (index(what, 'set ') /= 1) then
      call expect(trim(what), int(vb, int32))
      return
   endif
   m = 0_int32
   do k = 1_int32, NVAL
      if (vb(k) == vt(k)) cycle
      d(2_int32 * m + 2_int32) = k
      d(2_int32 * m + 3_int32) = int(vb(k), int32)
      m = m + 1_int32
   enddo
   d(1) = m
   call expect(trim(what) // ': changed', d(1:2_int32 * m + 1_int32))
   endsubroutine record

   subroutine scaled(scale, odd)
   !< (c): a new style scaled; `odd`: fractional sizes and positive close-button widths first.
   real(c_float), intent(in) :: scale !< Scale.
   logical,       intent(in) :: odd   !< Fractional sizes first.
   type(ui_style)            :: fresh !< A new style.

   st = fresh
   if (odd) then
      st%window_padding = [8.6_c_float, 7.3_c_float]
      st%frame_rounding = 2.9_c_float
      st%indent_spacing = 21.7_c_float
      st%tab_close_button_min_width_selected = 10.3_c_float
      st%tab_close_button_min_width_unselected = 7.9_c_float
      st%touch_extra_padding(1) = -1.6_c_float
      st%touch_extra_padding(2) = -0.6_c_float ! a negative fraction: +0, not -0
      st%mouse_cursor_scale = 1.45_c_float
   endif
   call style_scale_all_sizes(st, scale)
   call compare(3_int32, merge('scaled (fractional sizes)', 'scaled                   ', odd), st)
   endsubroutine scaled

   subroutine palette_roles(name, roles)
   !< The twelve roles of a bundled palette (themes/palettes/`name`.toml), its `"#rrggbb"` read as 8-bit channels.
   character(len=*), intent(in)  :: name                    !< Palette.
   real(c_float),    intent(out) :: roles(4, UI_ROLE_COUNT) !< Roles.
   character(len=6)              :: hex(UI_ROLE_COUNT)      !< The roles' colours.
   integer(int32)                :: r                       !< Role.
   integer(int32)                :: k                       !< Component.

   select case (name)
   case ('nord')
      hex = ['2e3440', '3b4252', '434c5e', '4c566a', 'eceff4', 'd8dee9', '88c0d0', '2e3440', '434c5e', 'a3be8c', &
             'ebcb8b', 'bf616a']
   case default ! catppuccin-latte
      hex = ['eff1f5', 'e6e9ef', 'ccd0da', 'acb0be', '4c4f69', '6c6f85', '8839ef', 'eff1f5', 'ccd0da', '40a02b', &
             'df8e1d', 'd20f39']
   endselect
   do r = 1_int32, UI_ROLE_COUNT
      do k = 1_int32, 3_int32
         roles(k, r) = real(16_int32 * (index('0123456789abcdef', hex(r)(2 * k - 1:2 * k - 1)) - 1_int32) + &
                            index('0123456789abcdef', hex(r)(2 * k:2 * k)) - 1_int32, c_float) / 255.0_c_float
      enddo
      roles(4, r) = 1.0_c_float
   enddo
   endsubroutine palette_roles

   subroutine by_name()
   !< (e): every field of the table set through FIGURE's public setter and through `style_set_var`, checked, restored;
   !< every colour by its name; unknown names.
   type(ui_style)                   :: b          !< B's copy of the live style.
   character(len=UI_STYLE_NAME_LEN) :: name       !< Field or colour name.
   real(c_float)                    :: v(2)       !< Value(s) set.
   real(c_float)                    :: old(2)     !< Value(s) before.
   real(c_float)                    :: got(2)     !< Value(s) read back.
   real(real64)                     :: gv(2)      !< Value(s) read by `ig_get_style_var`.
   real(real64)                     :: rgba(4)    !< A colour.
   integer(int32)                   :: i          !< Field index.
   integer(int32)                   :: j          !< Field of the C++ table.
   integer(int32)                   :: kind       !< Kind.
   integer(int32)                   :: n          !< Values read by `ig_get_style_var`.
   integer(int32)                   :: stat       !< Status.
   integer(int32)                   :: c          !< Colour.

   b = theme
   call b_values(theme, vt)
   nset = 0_int32
   do i = 1_int32, UI_STYLE_VARS
      name = style_var_name(i)
      kind = style_var_kind(i)
      j = findloc(FNAME, name, dim=1)
      if (style_var_index(trim(name)) /= i .or. j == 0_int32) then
         names_ok = .false.
         cycle
      endif
      if (FKIND(j) /= merge('F', merge('V', merge('B', 'I', kind == UI_STYLE_BOOL), kind == UI_STYLE_VEC2), &
                            kind == UI_STYLE_FLOAT)) names_ok = .false.
      call style_get_var(b, i, old)
      select case (kind)
      case (UI_STYLE_FLOAT)
         v = [3.25_c_float + real(i, c_float), 0.0_c_float]
         call ig_set_style_var(trim(name), real(v(1), real64), stat=stat)
      case (UI_STYLE_VEC2)
         v = [1.5_c_float + real(i, c_float), 2.75_c_float + real(i, c_float)]
         call ig_set_style_var(trim(name), real(v, real64), stat=stat)
      case (UI_STYLE_BOOL)
         v = [merge(0.0_c_float, 1.0_c_float, old(1) /= 0.0_c_float), 0.0_c_float]
         call ig_set_style_var(trim(name), v(1) /= 0.0_c_float, stat=stat)
      case default
         v = [real(7_int32 + i, c_float), 0.0_c_float]
         call ig_set_style_var(trim(name), 7_int32 + i, stat=stat)
      endselect
      if (stat /= 0_int32) names_ok = .false.
      call style_set_var(b, i, v)
      call compare(5_int32, 'set ' // trim(name), b)
      call style_get_var(b, i, got)
      call ig_get_style_var(trim(name), gv, n, stat=stat)
      if (any(got /= v) .or. stat /= 0_int32 .or. n /= merge(2_int32, 1_int32, kind == UI_STYLE_VEC2) .or. &
          any(real(gv, c_float) /= v)) then
         names_ok = .false.
         write(output_unit, '(A,A)') 'figure_test_ui_style: read back differs: ', trim(name)
      endif
      ! restore both
      call style_set_var(b, i, old)
      select case (kind)
      case (UI_STYLE_FLOAT)
         call ig_set_style_var(trim(name), real(old(1), real64))
      case (UI_STYLE_VEC2)
         call ig_set_style_var(trim(name), real(old, real64))
      case (UI_STYLE_BOOL)
         call ig_set_style_var(trim(name), old(1) /= 0.0_c_float)
      case default
         call ig_set_style_var(trim(name), int(old(1), int32))
      endselect
      nset = nset + 1_int32
   enddo
   call compare(5_int32, 'fields restored', b)
   ! the colours
   do c = 0_int32, UI_COL_COUNT - 1_int32
      name = style_color_name(c)
      call expect('colour name', trim(name))
      if (style_color_index(trim(name)) /= c) then
         names_ok = .false.
         write(output_unit, '(A,I0,A,A)') 'figure_test_ui_style: colour name differs: ', c, ' ', trim(name)
      endif
      rgba = [0.25_real64, 0.5_real64, real(c, real64) / 64.0_real64, 0.75_real64]
      call ig_set_style_color(trim(name), rgba, stat=stat)
      if (stat /= 0_int32) names_ok = .false.
      b%colors(:, style_color_index(trim(name))) = real(rgba, c_float)
   enddo
   call compare(5_int32, 'colours set by name', b)
   ! unknown names, out of range indices
   if (style_var_index('Nope') /= 0_int32 .or. style_var_index('FontSizeBase') /= 0_int32 .or.          &
       style_var_index('_MainScale') /= 0_int32 .or. style_var_index('Colors') /= 0_int32 .or.          &
       style_var_index(repeat('A', 40)) /= 0_int32 .or. style_color_index('Nope') /= -1_int32 .or.      &
       style_color_index('') /= -1_int32 .or. style_var_kind(0_int32) /= 0_int32 .or.                    &
       style_var_kind(UI_STYLE_VARS + 1_int32) /= 0_int32 .or. len_trim(style_var_name(0_int32)) /= 0 .or. &
       len_trim(style_color_name(UI_COL_COUNT)) /= 0 .or. style_var_index('Alpha') /= 1_int32) names_ok = .false.
   call style_get_var(b, 0_int32, got)
   if (any(got /= 0.0_c_float)) names_ok = .false.
   endsubroutine by_name
endprogram figure_test_ui_style
