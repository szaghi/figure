!< figure_hub_types, what the two paths' hub leaves share: the theme as data, the window frame's geometry, the tables.
module figure_hub_types
!< figure_hub_types, what the two paths' hub leaves share: the theme as data, the window frame's geometry, the tables.
!<
!< szaghi/figure#15 G3 (the hub map's H1). The seam `figure_hub_leaves` (v0.9.0's src/paths/imgui/hub/: the native layer's C++;
!< src/lib/hub/: Fortran) parses themes into a `theme_def`, native/figure_theme.h's `theme_t` field by field,
!< and answers the window frame's hit test for a geometry packed as native/figure_native.cpp's (`FRAME_GEOM_FLOATS`
!< reals). A theme crosses the C boundary, in either direction, as a sequence of puts (native/figure_native.h's
!< `fig_theme_put_fn`: a field `THEME_PUT_*`, an index, a text, numbers): `theme_emit` writes a theme's, `theme_put` is
!< the sink that reads them into a `theme_sink`. `theme_dump` gives a theme as text, every number by its bits, for the
!< side-by-side tests. Indices of roles, kinds and sources are from 0, as the C++'s.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_pointer, c_f_procpointer, c_float, &
                                        c_funptr, c_int, c_int32_t, c_int64_t, c_ptr

implicit none
private
public :: theme_color, theme_entry, theme_list, theme_name, theme_def, theme_sink
public :: theme_reset, theme_add_line, theme_add_entry, theme_add_key, theme_put, theme_emit, theme_dump, hex32
public :: ROLE_COUNT, ROLE_NAMES, ROLE_BACKGROUND, ROLE_SURFACE, ROLE_RAISED_SURFACE, ROLE_BORDER, ROLE_TEXT
public :: ROLE_DIMMED_TEXT, ROLE_ACCENT, ROLE_TEXT_ON_ACCENT, ROLE_SELECTION, ROLE_SUCCESS, ROLE_WARNING, ROLE_ERROR
public :: LIST_IMGUI_COLORS, LIST_IMGUI_VARS, LIST_IMPLOT_COLORS, LIST_IMPLOT_VARS, LIST_NAMES
public :: THEME_KIND_THEMES, THEME_KIND_LOOKS, THEME_KIND_PALETTES
public :: THEME_PUT_BASE, THEME_PUT_BACKGROUND, THEME_PUT_LINE, THEME_PUT_FONT, THEME_PUT_FONT_SIZE
public :: THEME_PUT_IMGUI_COLOR, THEME_PUT_IMGUI_VAR, THEME_PUT_IMPLOT_COLOR, THEME_PUT_IMPLOT_VAR, THEME_PUT_TITLE_BAR
public :: THEME_PUT_LOOK, THEME_PUT_PALETTE, THEME_PUT_AUTO_DARK, THEME_PUT_AUTO_LIGHT, THEME_PUT_PALETTE_TABLE
public :: THEME_PUT_ROLE, THEME_PUT_KEY, THEME_PUT_ERROR, theme_put_fn
public :: FRAME_PARTS, FRAME_GEOM_FLOATS, FRAME_BAR, FRAME_ICON, FRAME_MENUS, FRAME_TITLE, FRAME_MINIMIZE
public :: FRAME_MAXIMIZE, FRAME_CLOSE, HIT_CLIENT, HIT_DRAG, HIT_RESIZE_TOPLEFT, HIT_RESIZE_TOP, HIT_RESIZE_TOPRIGHT
public :: HIT_RESIZE_RIGHT, HIT_RESIZE_BOTTOMRIGHT, HIT_RESIZE_BOTTOM, HIT_RESIZE_BOTTOMLEFT, HIT_RESIZE_LEFT

! The palette roles (figure_theme.h's role_t), from 0.
integer(c_int), parameter :: ROLE_COUNT          = 12_c_int !< Roles.
integer(c_int), parameter :: ROLE_BACKGROUND     = 0_c_int  !< background.
integer(c_int), parameter :: ROLE_SURFACE        = 1_c_int  !< surface.
integer(c_int), parameter :: ROLE_RAISED_SURFACE = 2_c_int  !< raised_surface.
integer(c_int), parameter :: ROLE_BORDER         = 3_c_int  !< border.
integer(c_int), parameter :: ROLE_TEXT           = 4_c_int  !< text.
integer(c_int), parameter :: ROLE_DIMMED_TEXT    = 5_c_int  !< dimmed_text.
integer(c_int), parameter :: ROLE_ACCENT         = 6_c_int  !< accent.
integer(c_int), parameter :: ROLE_TEXT_ON_ACCENT = 7_c_int  !< text_on_accent.
integer(c_int), parameter :: ROLE_SELECTION      = 8_c_int  !< selection.
integer(c_int), parameter :: ROLE_SUCCESS        = 9_c_int  !< success.
integer(c_int), parameter :: ROLE_WARNING        = 10_c_int !< warning.
integer(c_int), parameter :: ROLE_ERROR          = 11_c_int !< error.
character(len=14), parameter :: ROLE_NAMES(0:ROLE_COUNT - 1) = [character(len=14) :: &
   'background', 'surface', 'raised_surface', 'border', 'text', 'dimmed_text', 'accent', 'text_on_accent', &
   'selection', 'success', 'warning', 'error'] !< Their names (blank-padded: trim them).
! The entry lists of a theme.
integer(c_int), parameter :: LIST_IMGUI_COLORS  = 1_c_int !< [imgui.colors].
integer(c_int), parameter :: LIST_IMGUI_VARS    = 2_c_int !< [imgui.vars].
integer(c_int), parameter :: LIST_IMPLOT_COLORS = 3_c_int !< [implot.colors].
integer(c_int), parameter :: LIST_IMPLOT_VARS   = 4_c_int !< [implot.vars].
character(len=13), parameter :: LIST_NAMES(4) = [character(len=13) :: &
   'imgui.colors', 'imgui.vars', 'implot.colors', 'implot.vars'] !< Their sections (blank-padded).
! The kinds of bundled sources.
integer(c_int), parameter :: THEME_KIND_THEMES   = 0_c_int !< The files of themes/: the built-in themes.
integer(c_int), parameter :: THEME_KIND_LOOKS    = 1_c_int !< The files of themes/looks/.
integer(c_int), parameter :: THEME_KIND_PALETTES = 2_c_int !< The files of themes/palettes/.
! The puts (figure_native.h's FIG_THEME_*).
integer(c_int), parameter :: THEME_PUT_BASE          = 1_c_int  !< base (text).
integer(c_int), parameter :: THEME_PUT_BACKGROUND    = 2_c_int  !< background (colour), given.
integer(c_int), parameter :: THEME_PUT_LINE          = 3_c_int  !< A line colour, appended.
integer(c_int), parameter :: THEME_PUT_FONT          = 4_c_int  !< font (text).
integer(c_int), parameter :: THEME_PUT_FONT_SIZE     = 5_c_int  !< font_size (1 number).
integer(c_int), parameter :: THEME_PUT_IMGUI_COLOR   = 6_c_int  !< An [imgui.colors] entry: name, line, colour.
integer(c_int), parameter :: THEME_PUT_IMGUI_VAR     = 7_c_int  !< An [imgui.vars] entry: name, line, values.
integer(c_int), parameter :: THEME_PUT_IMPLOT_COLOR  = 8_c_int  !< An [implot.colors] entry.
integer(c_int), parameter :: THEME_PUT_IMPLOT_VAR    = 9_c_int  !< An [implot.vars] entry.
integer(c_int), parameter :: THEME_PUT_TITLE_BAR     = 10_c_int !< [figure.vars] TitleBarHeight (1 number).
integer(c_int), parameter :: THEME_PUT_LOOK          = 11_c_int !< look (text).
integer(c_int), parameter :: THEME_PUT_PALETTE       = 12_c_int !< palette (text).
integer(c_int), parameter :: THEME_PUT_AUTO_DARK     = 13_c_int !< auto_dark (text).
integer(c_int), parameter :: THEME_PUT_AUTO_LIGHT    = 14_c_int !< auto_light (text).
integer(c_int), parameter :: THEME_PUT_PALETTE_TABLE = 15_c_int !< A [palette] table was given.
integer(c_int), parameter :: THEME_PUT_ROLE          = 16_c_int !< A role given: index, colour.
integer(c_int), parameter :: THEME_PUT_KEY           = 17_c_int !< A top-level key or "[section]" given.
integer(c_int), parameter :: THEME_PUT_ERROR         = 18_c_int !< The error message.
! The window frame (figure_native.cpp's frame_part, frame_hit_t, fig_frame_hit_at's packing).
integer(c_int), parameter :: FRAME_PARTS       = 7_c_int                   !< Parts.
integer(c_int), parameter :: FRAME_GEOM_FLOATS = 5_c_int + 4_c_int * FRAME_PARTS !< valid, width, height, border,
                                                                             !< maximized, then x0, y0, x1, y1 a part.
integer(c_int), parameter :: FRAME_BAR      = 0_c_int !< The bar.
integer(c_int), parameter :: FRAME_ICON     = 1_c_int !< The icon.
integer(c_int), parameter :: FRAME_MENUS    = 2_c_int !< The menus.
integer(c_int), parameter :: FRAME_TITLE    = 3_c_int !< The title.
integer(c_int), parameter :: FRAME_MINIMIZE = 4_c_int !< Minimize.
integer(c_int), parameter :: FRAME_MAXIMIZE = 5_c_int !< Maximize.
integer(c_int), parameter :: FRAME_CLOSE    = 6_c_int !< Close.
integer(c_int), parameter :: HIT_CLIENT             = 0_c_int !< The program's (SDL_HITTEST_NORMAL).
integer(c_int), parameter :: HIT_DRAG               = 1_c_int !< Drags the window.
integer(c_int), parameter :: HIT_RESIZE_TOPLEFT     = 2_c_int !< Resizes.
integer(c_int), parameter :: HIT_RESIZE_TOP         = 3_c_int !< Resizes.
integer(c_int), parameter :: HIT_RESIZE_TOPRIGHT    = 4_c_int !< Resizes.
integer(c_int), parameter :: HIT_RESIZE_RIGHT       = 5_c_int !< Resizes.
integer(c_int), parameter :: HIT_RESIZE_BOTTOMRIGHT = 6_c_int !< Resizes.
integer(c_int), parameter :: HIT_RESIZE_BOTTOM      = 7_c_int !< Resizes.
integer(c_int), parameter :: HIT_RESIZE_BOTTOMLEFT  = 8_c_int !< Resizes.
integer(c_int), parameter :: HIT_RESIZE_LEFT        = 9_c_int !< Resizes.

type :: theme_color
   !< A colour (figure_theme.h's color_t).
   real(c_float) :: r = 0.0_c_float !< Red.
   real(c_float) :: g = 0.0_c_float !< Green.
   real(c_float) :: b = 0.0_c_float !< Blue.
   real(c_float) :: a = 1.0_c_float !< Alpha.
endtype theme_color

type :: theme_entry
   !< An entry of a section (figure_theme.h's entry_t).
   character(len=:), allocatable :: name                 !< Name.
   integer(c_int)                :: count = 0_c_int      !< Values given (a variable: 1 or 2; booleans as 0, 1).
   real(c_double)                :: values(2) = [0.0_c_double, 0.0_c_double] !< Values.
   type(theme_color)             :: color                !< Colour (a colour's section).
   integer(c_int)                :: line = 0_c_int       !< Its line.
endtype theme_entry

type :: theme_list
   !< A section's entries, in order.
   integer(c_int)                 :: n = 0_c_int !< Entries.
   type(theme_entry), allocatable :: e(:)        !< Entries (1:n used).
endtype theme_list

type :: theme_name
   !< A text.
   character(len=:), allocatable :: s !< Text.
endtype theme_name

type :: theme_def
   !< A parsed theme (figure_theme.h's theme_t); `theme_reset` gives its defaults.
   character(len=:), allocatable  :: base                            !< dark, light or classic.
   logical                        :: has_background = .false.        !< background given.
   type(theme_color)              :: background                      !< Window background.
   integer(c_int)                 :: n_lines = 0_c_int               !< Line colours.
   type(theme_color), allocatable :: lines(:)                        !< Line colours (1:n_lines).
   character(len=:), allocatable  :: font                            !< Font ('' keep).
   real(c_double)                 :: font_size = 0.0_c_double        !< Font size (0 keep).
   type(theme_list)               :: lists(4)                        !< LIST_* sections.
   real(c_double)                 :: title_bar_height = -1.0_c_double !< TitleBarHeight (< 0 not given).
   character(len=:), allocatable  :: look                            !< Look ('' none).
   character(len=:), allocatable  :: palette                         !< Palette ('' none).
   character(len=:), allocatable  :: auto_dark                       !< auto_dark ('' not given).
   character(len=:), allocatable  :: auto_light                      !< auto_light ('' not given).
   logical                        :: has_palette_table = .false.     !< A [palette] table.
   logical                        :: role_given(0:ROLE_COUNT - 1) = .false. !< Roles given.
   type(theme_color)              :: roles(0:ROLE_COUNT - 1)         !< Roles.
   integer(c_int)                 :: n_keys = 0_c_int                !< Keys given.
   type(theme_name), allocatable  :: keys(:)                         !< Top-level keys and "[section]"s (1:n_keys).
endtype theme_def

type :: theme_sink
   !< What `theme_put` fills.
   type(theme_def)               :: theme !< Theme.
   character(len=:), allocatable :: err   !< Error message ('' none).
endtype theme_sink

abstract interface
   subroutine theme_put_fn(ctx, field, index, s, s_len, v, nv) bind(C)
   !< figure_native.h's fig_theme_put_fn.
   import :: c_char, c_double, c_int, c_ptr
   implicit none
   type(c_ptr),            value      :: ctx   !< The sink.
   integer(c_int),         value      :: field !< THEME_PUT_*.
   integer(c_int),         value      :: index !< An entry's line, a role's index.
   character(kind=c_char), intent(in) :: s(*)  !< Text.
   integer(c_int),         value      :: s_len !< Its length.
   real(c_double),         intent(in) :: v(*)  !< Numbers.
   integer(c_int),         value      :: nv    !< How many.
   endsubroutine theme_put_fn
endinterface

contains
   pure recursive subroutine theme_reset(theme)
   !< A theme's defaults (`theme_t{}`).
   type(theme_def), intent(out) :: theme !< Theme.
   integer                      :: k     !< List.

   theme%base = 'dark'
   theme%font = ''
   theme%look = ''
   theme%palette = ''
   theme%auto_dark = ''
   theme%auto_light = ''
   allocate(theme%lines(4), theme%keys(8))
   do k = 1, 4
      allocate(theme%lists(k)%e(8))
   enddo
   endsubroutine theme_reset

   pure recursive subroutine theme_add_line(theme, c)
   !< A line colour appended.
   type(theme_def),   intent(inout) :: theme  !< Theme.
   type(theme_color), intent(in)    :: c      !< Colour.
   type(theme_color), allocatable   :: grown(:) !< Room.

   if (.not. allocated(theme%lines)) allocate(theme%lines(4))
   if (theme%n_lines >= size(theme%lines)) then
      allocate(grown(2 * size(theme%lines)))
      grown(1:theme%n_lines) = theme%lines(1:theme%n_lines)
      call move_alloc(grown, theme%lines)
   endif
   theme%n_lines = theme%n_lines + 1_c_int
   theme%lines(theme%n_lines) = c
   endsubroutine theme_add_line

   pure recursive subroutine theme_add_entry(list, e)
   !< An entry appended to a section.
   type(theme_list),  intent(inout) :: list   !< Section.
   type(theme_entry), intent(in)    :: e      !< Entry.
   type(theme_entry), allocatable   :: grown(:) !< Room.
   integer                          :: i      !< Entry.

   if (.not. allocated(list%e)) allocate(list%e(8))
   if (list%n >= size(list%e)) then
      allocate(grown(2 * size(list%e)))
      do i = 1, list%n
         if (allocated(list%e(i)%name)) then ! not move_alloc: nvfortran loses the length (#21)
            grown(i)%name = list%e(i)%name
            deallocate(list%e(i)%name)
         elseif (allocated(grown(i)%name)) then
            deallocate(grown(i)%name)
         endif
         grown(i)%count = list%e(i)%count
         grown(i)%values = list%e(i)%values
         grown(i)%color = list%e(i)%color
         grown(i)%line = list%e(i)%line
      enddo
      call move_alloc(grown, list%e)
   endif
   list%n = list%n + 1_c_int
   list%e(list%n) = e
   endsubroutine theme_add_entry

   pure recursive subroutine theme_add_key(theme, key)
   !< A key given, appended.
   type(theme_def),  intent(inout) :: theme  !< Theme.
   character(len=*), intent(in)    :: key    !< Key.
   type(theme_name), allocatable   :: grown(:) !< Room.
   integer                         :: i      !< Key.

   if (.not. allocated(theme%keys)) allocate(theme%keys(8))
   if (theme%n_keys >= size(theme%keys)) then
      allocate(grown(2 * size(theme%keys)))
      do i = 1, theme%n_keys
         if (allocated(theme%keys(i)%s)) then ! not move_alloc: nvfortran loses the length (#21)
            grown(i)%s = theme%keys(i)%s
            deallocate(theme%keys(i)%s)
         elseif (allocated(grown(i)%s)) then
            deallocate(grown(i)%s)
         endif
      enddo
      call move_alloc(grown, theme%keys)
   endif
   theme%n_keys = theme%n_keys + 1_c_int
   theme%keys(theme%n_keys)%s = key
   endsubroutine theme_add_key

   recursive subroutine theme_put(ctx, field, index, s, s_len, v, nv) bind(C)
   !< The sink of a theme's puts (`fig_theme_put_fn`): `ctx` is a `theme_sink` (its theme reset first by the caller).
   type(c_ptr),            value      :: ctx   !< The sink.
   integer(c_int),         value      :: field !< THEME_PUT_*.
   integer(c_int),         value      :: index !< An entry's line, a role's index.
   character(kind=c_char), intent(in) :: s(*)  !< Text.
   integer(c_int),         value      :: s_len !< Its length.
   real(c_double),         intent(in) :: v(*)  !< Numbers.
   integer(c_int),         value      :: nv    !< How many.
   type(theme_sink), pointer          :: k     !< The sink.
   character(len=:), allocatable      :: text  !< The text.
   type(theme_entry)                  :: e     !< An entry.
   integer                            :: i     !< Character.

   if (.not. c_associated(ctx)) return
   call c_f_pointer(ctx, k)
   allocate(character(len=max(s_len, 0_c_int)) :: text)
   do i = 1, len(text)
      text(i:i) = s(i)
   enddo
   select case (field)
   case (THEME_PUT_ERROR) ; k%err = text
   case (THEME_PUT_BASE) ; k%theme%base = text
   case (THEME_PUT_BACKGROUND)
      k%theme%background = color_of(v, nv)
      k%theme%has_background = .true.
   case (THEME_PUT_LINE) ; call theme_add_line(k%theme, color_of(v, nv))
   case (THEME_PUT_FONT) ; k%theme%font = text
   case (THEME_PUT_FONT_SIZE)
      k%theme%font_size = 0.0_c_double
      if (nv > 0_c_int) k%theme%font_size = v(1)
   case (THEME_PUT_IMGUI_COLOR, THEME_PUT_IMGUI_VAR, THEME_PUT_IMPLOT_COLOR, THEME_PUT_IMPLOT_VAR)
      e%name = text
      e%line = index
      if (field == THEME_PUT_IMGUI_COLOR .or. field == THEME_PUT_IMPLOT_COLOR) then
         e%color = color_of(v, nv)
      else
         e%count = min(max(nv, 0_c_int), 2_c_int)
         do i = 1, e%count
            e%values(i) = v(i)
         enddo
      endif
      call theme_add_entry(k%theme%lists(field - THEME_PUT_IMGUI_COLOR + 1_c_int), e)
   case (THEME_PUT_TITLE_BAR)
      k%theme%title_bar_height = -1.0_c_double
      if (nv > 0_c_int) k%theme%title_bar_height = v(1)
   case (THEME_PUT_LOOK) ; k%theme%look = text
   case (THEME_PUT_PALETTE) ; k%theme%palette = text
   case (THEME_PUT_AUTO_DARK) ; k%theme%auto_dark = text
   case (THEME_PUT_AUTO_LIGHT) ; k%theme%auto_light = text
   case (THEME_PUT_PALETTE_TABLE) ; k%theme%has_palette_table = .true.
   case (THEME_PUT_ROLE)
      if (index >= 0_c_int .and. index < ROLE_COUNT) then
         k%theme%roles(index) = color_of(v, nv)
         k%theme%role_given(index) = .true.
      endif
   case (THEME_PUT_KEY) ; call theme_add_key(k%theme, text)
   endselect
   endsubroutine theme_put

   pure recursive function color_of(v, nv) result(c)
   !< A put's colour (4 numbers; the default colour otherwise).
   real(c_double), intent(in) :: v(*) !< Numbers.
   integer(c_int), intent(in) :: nv   !< How many.
   type(theme_color)          :: c    !< Colour.

   if (nv /= 4_c_int) return
   c%r = real(v(1), c_float)
   c%g = real(v(2), c_float)
   c%b = real(v(3), c_float)
   c%a = real(v(4), c_float)
   endfunction color_of

   recursive subroutine theme_emit(theme, put, ctx)
   !< A theme as puts, in the C++'s order (native/figure_theme.cpp, emit_theme): the strings and numbers always, the
   !< rest when given.
   type(theme_def), intent(in) :: theme !< Theme.
   type(c_funptr),  intent(in) :: put   !< `fig_theme_put_fn`.
   type(c_ptr),     intent(in) :: ctx   !< Its sink.
   procedure(theme_put_fn), pointer :: p !< The put.
   integer                     :: i     !< Item.
   integer                     :: k     !< List.
   integer(c_int)              :: field !< A list's put.

   call c_f_procpointer(put, p)
   call put_text(p, ctx, THEME_PUT_BASE, 0_c_int, theme%base)
   if (theme%has_background) call put_color(p, ctx, THEME_PUT_BACKGROUND, 0_c_int, '', theme%background)
   do i = 1, theme%n_lines
      call put_color(p, ctx, THEME_PUT_LINE, 0_c_int, '', theme%lines(i))
   enddo
   call put_text(p, ctx, THEME_PUT_FONT, 0_c_int, theme%font)
   call put_number(p, ctx, THEME_PUT_FONT_SIZE, theme%font_size)
   do k = 1, 4
      field = THEME_PUT_IMGUI_COLOR + int(k, c_int) - 1_c_int
      do i = 1, theme%lists(k)%n
         associate(e => theme%lists(k)%e(i))
         if (k == LIST_IMGUI_COLORS .or. k == LIST_IMPLOT_COLORS) then
            call put_color(p, ctx, field, e%line, e%name, e%color)
         else
            call put_values(p, ctx, field, e%line, e%name, e%values, e%count)
         endif
         endassociate
      enddo
   enddo
   call put_number(p, ctx, THEME_PUT_TITLE_BAR, theme%title_bar_height)
   call put_text(p, ctx, THEME_PUT_LOOK, 0_c_int, theme%look)
   call put_text(p, ctx, THEME_PUT_PALETTE, 0_c_int, theme%palette)
   call put_text(p, ctx, THEME_PUT_AUTO_DARK, 0_c_int, theme%auto_dark)
   call put_text(p, ctx, THEME_PUT_AUTO_LIGHT, 0_c_int, theme%auto_light)
   if (theme%has_palette_table) call put_text(p, ctx, THEME_PUT_PALETTE_TABLE, 0_c_int, '')
   do i = 0, ROLE_COUNT - 1
      if (theme%role_given(i)) call put_color(p, ctx, THEME_PUT_ROLE, int(i, c_int), '', theme%roles(i))
   enddo
   do i = 1, theme%n_keys
      call put_text(p, ctx, THEME_PUT_KEY, 0_c_int, theme%keys(i)%s)
   enddo
   endsubroutine theme_emit

   recursive subroutine put_values(p, ctx, field, index, s, v, nv)
   !< A put of a text and numbers.
   procedure(theme_put_fn), pointer, intent(in) :: p     !< The put.
   type(c_ptr),      intent(in)                 :: ctx   !< Its sink.
   integer(c_int),   intent(in)                 :: field !< THEME_PUT_*.
   integer(c_int),   intent(in)                 :: index !< Index.
   character(len=*), intent(in)                 :: s     !< Text.
   real(c_double),   intent(in)                 :: v(*)  !< Numbers.
   integer(c_int),   intent(in)                 :: nv    !< How many.
   character(kind=c_char)                       :: buf(max(len(s), 1)) !< The text's bytes.
   integer                                      :: i     !< Character.

   buf(1) = ' '
   do i = 1, len(s)
      buf(i) = s(i:i)
   enddo
   call p(ctx, field, index, buf, len(s, c_int), v, nv)
   endsubroutine put_values

   recursive subroutine put_text(p, ctx, field, index, s)
   !< A put of a text.
   procedure(theme_put_fn), pointer, intent(in) :: p     !< The put.
   type(c_ptr),      intent(in)                 :: ctx   !< Its sink.
   integer(c_int),   intent(in)                 :: field !< THEME_PUT_*.
   integer(c_int),   intent(in)                 :: index !< Index.
   character(len=*), intent(in)                 :: s     !< Text.
   real(c_double)                               :: none(1) !< No numbers.

   none = 0.0_c_double
   call put_values(p, ctx, field, index, s, none, 0_c_int)
   endsubroutine put_text

   recursive subroutine put_color(p, ctx, field, index, s, c)
   !< A put of a text and a colour.
   procedure(theme_put_fn), pointer, intent(in) :: p     !< The put.
   type(c_ptr),       intent(in)                :: ctx   !< Its sink.
   integer(c_int),    intent(in)                :: field !< THEME_PUT_*.
   integer(c_int),    intent(in)                :: index !< Index.
   character(len=*),  intent(in)                :: s     !< Text.
   type(theme_color), intent(in)                :: c     !< Colour.
   real(c_double)                               :: v(4)  !< Its numbers.

   v = [real(c%r, c_double), real(c%g, c_double), real(c%b, c_double), real(c%a, c_double)]
   call put_values(p, ctx, field, index, s, v, 4_c_int)
   endsubroutine put_color

   recursive subroutine put_number(p, ctx, field, x)
   !< A put of a number.
   procedure(theme_put_fn), pointer, intent(in) :: p     !< The put.
   type(c_ptr),    intent(in)                   :: ctx   !< Its sink.
   integer(c_int), intent(in)                   :: field !< THEME_PUT_*.
   real(c_double), intent(in)                   :: x     !< Number.
   real(c_double)                               :: v(1)  !< It.

   v(1) = x
   call put_values(p, ctx, field, 0_c_int, '', v, 1_c_int)
   endsubroutine put_number

   pure recursive function hex32(i) result(h)
   !< The 8 lowercase hex digits of a 32-bit pattern.
   integer(c_int32_t), intent(in) :: i !< Bits.
   character(len=8)               :: h !< Digits.

   h = hex_bits(int(i, c_int64_t), 8)
   endfunction hex32

   pure recursive function hex_bits(i, n) result(h)
   !< The `n` low hex digits (lowercase) of a 64-bit pattern.
   integer(c_int64_t), intent(in) :: i !< Bits.
   integer,            intent(in) :: n !< Digits, up to 16.
   character(len=n)               :: h !< Digits.
   character(len=16), parameter   :: DIGITS = '0123456789abcdef' !< Hex digits.
   integer                        :: k !< Digit.
   integer                        :: d !< Its value.

   do k = 1, n
      d = int(ibits(i, 4 * (n - k), 4))
      h(k:k) = DIGITS(d + 1:d + 1)
   enddo
   endfunction hex_bits

   pure recursive function bits_f(x) result(h)
   !< A single's bits.
   real(c_float), intent(in) :: x !< Value.
   character(len=8)          :: h !< Hex.

   h = hex32(transfer(x, 0_c_int32_t))
   endfunction bits_f

   pure recursive function bits_d(x) result(h)
   !< A double's bits.
   real(c_double), intent(in) :: x !< Value.
   character(len=16)          :: h !< Hex.

   h = hex_bits(transfer(x, 0_c_int64_t), 16)
   endfunction bits_d

   pure recursive function color_bits(c) result(h)
   !< A colour's bits.
   type(theme_color), intent(in) :: c !< Colour.
   character(len=35)             :: h !< r g b a.

   h = bits_f(c%r)//' '//bits_f(c%g)//' '//bits_f(c%b)//' '//bits_f(c%a)
   endfunction color_bits

   pure recursive function int_text(i) result(s)
   !< An integer's decimal text.
   integer(c_int), intent(in)    :: i   !< Value.
   character(len=:), allocatable :: s   !< Text.
   character(len=16)             :: buf !< Room.

   write(buf, '(I0)') i
   s = trim(buf)
   endfunction int_text

   pure recursive function theme_dump(theme) result(text)
   !< A theme as text, one field a line, every number by its bits (to compare two parsers to the byte).
   type(theme_def), intent(in)   :: theme !< Theme.
   character(len=:), allocatable :: text  !< Text.
   character(len=1), parameter   :: LF = achar(10) !< Line feed.
   integer                       :: i     !< Item.
   integer                       :: k     !< List.

   text = 'base "'//theme%base//'"'//LF
   if (theme%has_background) text = text//'background '//color_bits(theme%background)//LF
   do i = 1, theme%n_lines
      text = text//'line '//color_bits(theme%lines(i))//LF
   enddo
   text = text//'font "'//theme%font//'"'//LF//'font_size '//bits_d(theme%font_size)//LF
   do k = 1, 4
      do i = 1, theme%lists(k)%n
         associate(e => theme%lists(k)%e(i))
         text = text//trim(LIST_NAMES(k))//' "'//e%name//'" line '//int_text(e%line)
         if (k == LIST_IMGUI_COLORS .or. k == LIST_IMPLOT_COLORS) then
            text = text//' '//color_bits(e%color)//LF
         elseif (e%count == 1_c_int) then
            text = text//' '//bits_d(e%values(1))//LF
         elseif (e%count == 2_c_int) then
            text = text//' '//bits_d(e%values(1))//' '//bits_d(e%values(2))//LF
         else
            text = text//' count '//int_text(e%count)//LF
         endif
         endassociate
      enddo
   enddo
   text = text//'title_bar_height '//bits_d(theme%title_bar_height)//LF
   text = text//'look "'//theme%look//'"'//LF//'palette "'//theme%palette//'"'//LF
   text = text//'auto_dark "'//theme%auto_dark//'"'//LF//'auto_light "'//theme%auto_light//'"'//LF
   if (theme%has_palette_table) text = text//'palette_table'//LF
   do i = 0, ROLE_COUNT - 1
      if (theme%role_given(i)) text = text//'role '//trim(ROLE_NAMES(i))//' '//color_bits(theme%roles(i))//LF
   enddo
   do i = 1, theme%n_keys
      text = text//'key "'//theme%keys(i)%s//'"'//LF
   enddo
   endfunction theme_dump
endmodule figure_hub_types
