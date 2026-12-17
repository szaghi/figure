!< figure_style_editor, the style editor on the Fortran path: FIGURE's own, over the core and the style engine.
module figure_style_editor
!< figure_style_editor, the style editor on the Fortran path: FIGURE's own, over the core and the style engine.
!<
!< szaghi/figure#15 G3 (the hub map's H7, its last item; H0 b: a smaller FIGURE editor in place of a port of Dear
!< ImGui's `ShowStyleEditor`). The seam's Fortran-path implementation; the Dear ImGui build's (v0.9.0's src/paths/imgui/hub/) wraps
!< native/figure_native.cpp's `fig_show_style_editor`, with the same argument, statuses and messages. The window "Style
!< editor" shows, top to bottom:
!<
!< - the style's parts as combos, each applied alone through the style engine's `style_set_parts` as `app%set_style`
!<   applies it: "Theme" (the bundled themes), "Look" (the bundled looks), "Palette" ("auto" and the bundled palettes),
!<   "Lines" (the named line palettes); a combo shows the part last chosen in it (a theme chosen clears the others' choice,
!<   a palette the line palette's, as the engine resets them), nothing before;
!< - "File", a theme file's name, and "Save": the style in effect written there by the engine's `style_save` (as
!<   `app%save_style`); the outcome, or a part's failure, is shown below them;
!< - under the header "Dear ImGui" (open at first): "Filter", a text matched against the names (any part of a name,
!<   letters in either case), and two tabs, "Sizes", the float and pair fields of `ImGuiStyle` (figure_ui_style's
!<   field table) as drags, and "Colors", the `ImGuiCol_` colours as colour edits with alpha, each read and set by name
!<   through the engine's `style_var` and `style_color`;
!< - under the header "ImPlot" (closed at first): the plots' style store's editor, figure_plot_style_editor's
!<   `pse_draw`.
!<
!< The widgets are figure_core's (implementation A, over Dear ImGui, at the core's switch B's): no figure_cimgui call
!< here. Per frame nothing is allocated per row (fixed-length names, the core's text buffer); the name tables of the
!< combos are built at the first call.
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_null_char
use, intrinsic :: iso_fortran_env, only : int32, real32
use figure_base, only : figure_last_error
use figure_status, only : FIG_ERR_STATE, FIG_OK
use figure_hub_error, only : hub_last_error_set
use figure_cimgui_enums, only : ImGuiColorEditFlags_AlphaBar, ImGuiColorEditFlags_AlphaPreviewHalf, ImGuiCond_Once, &
                                ImGuiSliderFlags_AlwaysClamp
use figure_core, only : core_begin_combo, core_begin_window, core_button, core_color_edit4, core_drag_float, &
                        core_end_combo, core_end_window, core_font_size, core_same_line
use figure_core_layout, only : cl_begin_tab_bar, cl_begin_tab_item, cl_collapsing_header, cl_end_tab_bar, &
                               cl_end_tab_item, cl_selectable, cl_separator, cl_set_next_item_open, &
                               cl_set_next_item_width, cl_text_str
use figure_core_scope, only : core_scope_in_frame
use figure_core_widgets, only : core_input_text
use figure_hub_leaves, only : hub_theme_count, hub_theme_name
use figure_hub_types, only : THEME_KIND_LOOKS, THEME_KIND_PALETTES, THEME_KIND_THEMES
use figure_plot_style_editor, only : pse_draw
use figure_style_engine, only : style_color, style_save, style_set_parts, style_var
use figure_ui_style, only : style_color_name, style_var_kind, style_var_name, UI_COL_COUNT, UI_STYLE_FLOAT, &
                            UI_STYLE_NAME_LEN, UI_STYLE_VARS, UI_STYLE_VEC2

implicit none
private
public :: style_editor_show

integer(int32),   parameter :: PART_THEME = 1_int32    !< The theme's combo.
integer(int32),   parameter :: PART_LOOK = 2_int32     !< The look's.
integer(int32),   parameter :: PART_PALETTE = 3_int32  !< The palette's.
integer(int32),   parameter :: PART_LINES = 4_int32    !< The line palette's.
character(len=7), parameter :: PART_LABELS(4) = ['Theme  ', 'Look   ', 'Palette', 'Lines  '] !< The combos' labels.
character(len=9), parameter :: LINE_PALETTES(1) = ['okabe-ito'] !< The named line palettes (hub_theme_line_palette's).
character(len=4), parameter :: FORMATS(3) = ['%.0f', '%.1f', '%.2f'] !< The drags' formats.
character(len=*), parameter :: DEFAULT_FILE = 'figure-theme.toml' !< The file name shown at first.
integer(int32),   parameter :: FILE_CAP = 512_int32    !< The file name's room, its NUL included.
integer(int32),   parameter :: FILTER_CAP = 64_int32   !< The filter's room, its NUL included.
real(c_float),    parameter :: LABEL_EMS = 17.0_c_float !< Room left right of a widget for its label [font sizes].

logical                                       :: ready = .false.       !< The tables are built.
character(len=UI_STYLE_NAME_LEN), allocatable :: names(:)              !< The combos' choices, part after part.
integer(int32)                                :: first(4) = 0_int32    !< A part's first choice in `names`.
integer(int32)                                :: n_choices(4) = 0_int32 !< Its number of choices.
integer(int32)                                :: chosen(4) = 0_int32   !< The choice last applied (0 none).
real(real32)                                  :: vmin(UI_STYLE_VARS) = 0.0_real32  !< A field's drag minimum.
real(real32)                                  :: vmax(UI_STYLE_VARS) = 0.0_real32  !< ... maximum.
real(real32)                                  :: speed(UI_STYLE_VARS) = 0.0_real32 !< ... speed [per pixel].
integer(int32)                                :: fmt(UI_STYLE_VARS) = 1_int32      !< ... format (FORMATS).
character(kind=c_char)                        :: file(FILE_CAP) = c_null_char     !< The file name, NUL-terminated.
character(kind=c_char)                        :: filter(FILTER_CAP) = c_null_char !< The filter, NUL-terminated.
character(len=FILTER_CAP)                     :: wanted = ''           !< The filter in lower case (this frame's).
integer(int32)                                :: n_wanted = 0_int32    !< Its length.
character(len=:), allocatable                 :: message               !< The last outcome shown ('' none).

contains
   recursive function style_editor_show(open) result(status)
   !< The window "Style editor" (`fig_show_style_editor`'s place on this path); with `open`, its close button sets it
   !< false.
   logical,        intent(inout), optional :: open   !< Window open (absent: no close button).
   integer(c_int)                          :: status !< Status: `FIG_ERR_STATE` outside a frame.
   character(len=*), parameter             :: NO_FRAME = 'ig_show_style_editor: no frame is open' !< Its message.

   if (.not. core_scope_in_frame()) then
      call hub_last_error_set(NO_FRAME)
      status = FIG_ERR_STATE
      return
   endif
   if (.not. ready) call prepare()
   if (core_begin_window('Style editor', open)) then
      call draw_parts()
      call draw_save()
      call cl_separator()
      call cl_set_next_item_open(.true., ImGuiCond_Once)
      if (cl_collapsing_header('Dear ImGui')) call draw_fields()
      if (cl_collapsing_header('ImPlot')) call pse_draw()
   endif
   call core_end_window()
   status = FIG_OK
   endfunction style_editor_show

   ! ---- the sections ------------------------------------------------------------------------------------------------

   subroutine draw_parts()
   !< The four combos of the style's parts.
   integer(int32) :: k, j, n, m !< Part, choice, the preview's length, a choice's length.

   do k = PART_THEME, PART_LINES
      n = 0_int32
      if (chosen(k) > 0_int32) n = len_trim(names(chosen(k)), kind=int32)
      call next_item_width()
      if (core_begin_combo(PART_LABELS(k)(1:len_trim(PART_LABELS(k))), names(max(chosen(k), 1_int32))(1:n), &
                           0_int32)) then
         do j = first(k), first(k) + n_choices(k) - 1_int32
            m = len_trim(names(j), kind=int32)
            if (cl_selectable(names(j)(1:m), j == chosen(k), 0_c_int, 0.0_c_float, 0.0_c_float)) call apply_part(k, j)
         enddo
         call core_end_combo()
      endif
   enddo
   endsubroutine draw_parts

   subroutine apply_part(k, j)
   !< The choice `j` of the part `k` applied alone, as `app%set_style` applies it.
   integer(int32), intent(in) :: k, j !< Part, choice.
   integer(c_int)             :: s    !< Status.
   integer(int32)             :: m    !< The choice's length.

   m = len_trim(names(j), kind=int32)
   select case (k)
   case (PART_THEME)
      s = style_set_parts(names(j)(1:m), '', '', '', '', '')
   case (PART_LOOK)
      s = style_set_parts('', names(j)(1:m), '', '', '', '')
   case (PART_PALETTE)
      s = style_set_parts('', '', names(j)(1:m), '', '', '')
   case default
      s = style_set_parts('', '', '', '', '', names(j)(1:m))
   endselect
   if (s /= FIG_OK) then
      message = figure_last_error()
      return
   endif
   message = ''
   chosen(k) = j
   if (k == PART_THEME) chosen(PART_LOOK:PART_LINES) = 0_int32 ! the theme's own look, palette and lines
   if (k == PART_PALETTE) chosen(PART_LINES) = 0_int32        ! the palette's own lines
   endsubroutine apply_part

   subroutine draw_save()
   !< The file's name, "Save", and the last outcome.
   character(len=FILE_CAP) :: path !< The file's name as text.
   integer(int32)          :: n, i !< Its length, a character.
   logical                 :: edited !< The name was edited.

   call next_item_width()
   edited = core_input_text('File', '', file, 0_c_int)
   call core_same_line()
   if (core_button('Save')) then
      n = text_length(file)
      do i = 1_int32, n
         path(i:i) = file(i)
      enddo
      if (style_save(path(1:n)) == FIG_OK) then
         message = 'Saved '//path(1:n)
      else
         message = figure_last_error()
      endif
   endif
   if (len(message) > 0) call cl_text_str(message)
   endsubroutine draw_save

   subroutine draw_fields()
   !< The filter, then the sizes' and the colours' tabs.
   logical :: edited !< The filter was edited.

   call next_item_width()
   edited = core_input_text('Filter', 'part of a name', filter, 0_c_int)
   call read_filter()
   if (cl_begin_tab_bar('##style_editor')) then
      if (cl_begin_tab_item('Sizes')) then
         call draw_sizes()
         call cl_end_tab_item()
      endif
      if (cl_begin_tab_item('Colors')) then
         call draw_colors()
         call cl_end_tab_item()
      endif
      call cl_end_tab_bar()
   endif
   endsubroutine draw_fields

   subroutine draw_sizes()
   !< A drag per float or pair field of `ImGuiStyle` whose name passes the filter.
   character(len=UI_STYLE_NAME_LEN) :: nm   !< A field's name.
   integer(int32)                   :: i, n !< Field, the name's length.
   integer(int32)                   :: vk   !< Its kind.
   integer(c_int)                   :: c, s !< Its values' number, a status.
   real(c_double)                   :: v(2) !< Its values.
   real(real32)                     :: w(2) !< ... as dragged.

   do i = 1_int32, UI_STYLE_VARS
      vk = style_var_kind(i)
      if (vk /= UI_STYLE_FLOAT .and. vk /= UI_STYLE_VEC2) cycle
      nm = style_var_name(i)
      n = len_trim(nm, kind=int32)
      if (.not. passes(nm(1:n))) cycle
      v = 0.0_c_double
      c = 0_c_int
      s = style_var(0_c_int, nm(1:n), 0_c_int, v, c)
      if (s /= FIG_OK .or. c < 1_c_int) cycle
      w = real(v, real32)
      call next_item_width()
      if (core_drag_float(nm(1:n), int(c, int32), w, speed(i), vmin(i), vmax(i), FORMATS(fmt(i)), &
                          ImGuiSliderFlags_AlwaysClamp)) then
         v = real(w, c_double)
         s = style_var(0_c_int, nm(1:n), 1_c_int, v, c)
      endif
   enddo
   endsubroutine draw_sizes

   subroutine draw_colors()
   !< A colour edit per `ImGuiCol_` colour whose name passes the filter.
   character(len=UI_STYLE_NAME_LEN) :: nm      !< A colour's name.
   integer(int32)                   :: i, n    !< Colour, the name's length.
   integer(c_int)                   :: s       !< Status.
   real(c_float)                    :: rgba(4) !< The colour.

   do i = 0_int32, UI_COL_COUNT - 1_int32
      nm = style_color_name(i)
      n = len_trim(nm, kind=int32)
      if (.not. passes(nm(1:n))) cycle
      rgba = 0.0_c_float
      s = style_color(0_c_int, nm(1:n), 0_c_int, rgba)
      if (s /= FIG_OK) cycle
      call next_item_width()
      if (core_color_edit4(nm(1:n), rgba, ior(ImGuiColorEditFlags_AlphaBar, ImGuiColorEditFlags_AlphaPreviewHalf))) &
         s = style_color(0_c_int, nm(1:n), 1_c_int, rgba)
   enddo
   endsubroutine draw_colors

   ! ---- helpers -----------------------------------------------------------------------------------------------------

   subroutine prepare()
   !< The combos' choices, the drags' ranges, the file's name shown at first.
   integer(int32) :: k, i, n, kinds(3) !< Part, choice, choices, the bundled kinds of the first three parts.

   kinds = [int(THEME_KIND_THEMES, int32), int(THEME_KIND_LOOKS, int32), int(THEME_KIND_PALETTES, int32)]
   n = 0_int32
   do k = 1_int32, 3_int32
      n_choices(k) = int(hub_theme_count(int(kinds(k), c_int)), int32)
   enddo
   n_choices(PART_PALETTE) = n_choices(PART_PALETTE) + 1_int32 ! "auto" first
   n_choices(PART_LINES) = size(LINE_PALETTES, kind=int32)
   allocate(names(sum(n_choices)))
   do k = PART_THEME, PART_LINES
      first(k) = n + 1_int32
      if (k == PART_PALETTE) then
         n = n + 1_int32
         names(n) = 'auto'
      endif
      if (k == PART_LINES) then
         do i = 1_int32, n_choices(k)
            n = n + 1_int32
            names(n) = LINE_PALETTES(i)
         enddo
         cycle
      endif
      do i = 0_int32, int(hub_theme_count(int(kinds(k), c_int)), int32) - 1_int32
         n = n + 1_int32
         names(n) = hub_theme_name(int(kinds(k), c_int), int(i, c_int))
      enddo
   enddo
   do i = 1_int32, UI_STYLE_VARS
      call field_range(style_var_name(i), vmin(i), vmax(i), speed(i), fmt(i))
   enddo
   do i = 1_int32, len(DEFAULT_FILE, kind=int32)
      file(i) = DEFAULT_FILE(i:i)
   enddo
   file(len(DEFAULT_FILE) + 1) = c_null_char
   message = ''
   ready = .true.
   endsubroutine prepare

   pure subroutine field_range(name, lo, hi, step, f)
   !< A field's drag: its range, speed and format, from what it holds (pixels, a fraction, an alignment, an angle,
   !< seconds, a tolerance, a factor).
   character(len=*), intent(in)  :: name   !< Field name (blank-padded).
   real(real32),     intent(out) :: lo, hi !< Range.
   real(real32),     intent(out) :: step   !< Speed [per pixel].
   integer(int32),   intent(out) :: f      !< Format (FORMATS).
   integer(int32)                :: n      !< The name's length.

   lo = 0.0_real32 ! pixels: wide enough for any content scale
   hi = 500.0_real32
   step = 0.1_real32
   f = 2_int32
   n = len_trim(name, kind=int32)
   if (n >= 5_int32) then
      if (name(n - 4_int32:n) == 'Align') then ! a position in [0, 1] along the room
         hi = 1.0_real32
         step = 0.01_real32
         f = 3_int32
         return
      endif
   endif
   select case (name(1:n))
   case ('Alpha') ! below 0.2 the interface is hardly seen
      lo = 0.2_real32
      hi = 1.0_real32
      step = 0.005_real32
      f = 3_int32
   case ('DisabledAlpha')
      hi = 1.0_real32
      step = 0.005_real32
      f = 3_int32
   case ('WindowMinSize', 'WindowBorderHoverPadding') ! Dear ImGui asserts both positive
      lo = 1.0_real32
   case ('TabCloseButtonMinWidthSelected', 'TabCloseButtonMinWidthUnselected') ! -1: always shown
      lo = -1.0_real32
   case ('TableAngledHeadersAngle') ! radians, +-50 degrees (ShowStyleEditor's SliderAngle)
      lo = -0.87266463_real32
      hi = 0.87266463_real32
      step = 0.005_real32
      f = 3_int32
   case ('CurveTessellationMaxError', 'CircleTessellationMaxError') ! Dear ImGui asserts the first positive
      lo = 0.1_real32
      hi = 10.0_real32
      step = 0.01_real32
      f = 3_int32
   case ('HoverStationaryDelay', 'HoverDelayShort', 'HoverDelayNormal') ! seconds
      hi = 5.0_real32
      step = 0.01_real32
      f = 3_int32
   case ('MouseCursorScale', 'SymbolArrowSizeFactor', 'SymbolArrowThicknessFactor') ! factors
      lo = 0.1_real32
      hi = 10.0_real32
      step = 0.01_real32
      f = 3_int32
   endselect
   endsubroutine field_range

   subroutine next_item_width()
   !< The next widget's width: the window's width but room for its label at the right.

   call cl_set_next_item_width(-LABEL_EMS * real(core_font_size(), c_float))
   endsubroutine next_item_width

   subroutine read_filter()
   !< The filter in lower case, for this frame's rows.
   integer(int32) :: i !< Character.

   n_wanted = text_length(filter)
   do i = 1_int32, n_wanted
      wanted(i:i) = lower(filter(i))
   enddo
   endsubroutine read_filter

   pure function passes(name) result(yes)
   !< `name` holds the filter (any part of it, letters in either case); every name passes an empty filter.
   character(len=*), intent(in) :: name !< Name.
   logical                      :: yes  !< It passes.
   integer(int32)               :: a, i !< Where the filter starts in the name, a character.

   yes = n_wanted == 0_int32
   if (yes) return
   do a = 1_int32, len(name, kind=int32) - n_wanted + 1_int32
      do i = 1_int32, n_wanted
         if (lower(name(a + i - 1_int32:a + i - 1_int32)) /= wanted(i:i)) exit
      enddo
      if (i > n_wanted) then
         yes = .true.
         return
      endif
   enddo
   endfunction passes

   pure function lower(c) result(l)
   !< A character in lower case (ASCII letters; any other unchanged).
   character(len=1), intent(in) :: c !< Character.
   character(len=1)             :: l !< In lower case.

   l = c
   if (c >= 'A' .and. c <= 'Z') l = achar(iachar(c) + 32)
   endfunction lower

   pure function text_length(t) result(n)
   !< The length of a NUL-terminated text (its room when no NUL).
   character(kind=c_char), intent(in) :: t(:) !< Text.
   integer(int32)                     :: n    !< Length.

   do n = 0_int32, size(t, kind=int32) - 1_int32
      if (t(n + 1_int32) == c_null_char) return
   enddo
   n = size(t, kind=int32)
   endfunction text_length
endmodule figure_style_editor
