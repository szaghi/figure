!< figure_style_engine, FIGURE's style engine in Fortran: themes, looks, palettes, files, pushes, names, roles, lines.
module figure_style_engine
!< figure_style_engine, FIGURE's style engine in Fortran: themes, looks, palettes, files, pushes, names, roles, lines.
!<
!< szaghi/figure#15 G3 (the hub map's H3, its style half). The seam's Fortran-path implementation; the Dear ImGui build's
!< (v0.9.0's src/paths/imgui/hub/) wraps native/figure_native.cpp's entries with the same arguments, results and messages. This
!< one is figure_native.cpp's style engine (`build_theme`, `palette_colors`, `look_vars`, `apply_look`,
!< `apply_style_parts`, `commit_style`, `apply_style_file`, `save_style_file`, `system_theme_changed`,
!< `apply_initial_style`, `derive_colors`, `infer_roles`) and its entries (`fig_set_style_parts`, `fig_palette_color`,
!< `fig_style_lines`, `fig_input_system_theme`, `fig_load_style`, `fig_save_style`, `fig_push_style_color`,
!< `fig_push_style_var`, `fig_pop_style`, `fig_style_color`, `fig_style_var`), word for word:
!<
!< - a style is computed on a plain value, implementation B's `ui_style` (Dear ImGui's `ImGuiStyle` bit for bit), and
!<   committed by figure_core_style (`core_style_put`: Dear ImGui's style on A, `ctx%style` on B); the style in effect is
!<   read back from it where the C++ reads `ImGui::GetStyle()`;
!< - the plots' style store (figure_plot_style, figure_plot3d_style) is called directly, through the procedures
!<   figure_plot_hooks installs (`style_plot_store`): a theme's plot part replayed at the commit, the plot colours and
!<   variables by name, their pushes and pops, save_style's reading of it;
!< - the parsed themes and the bundled sources are figure_hub_leaves' (the TOML subset, the contrast check, the line
!<   palettes, the role names, the bundled themes, looks and palettes);
!< - the derived state the frame loop reads (the window's clear colour, the roles, FIGURE's title bar's height) is
!<   handed at each commit to the Fortran loop's state (figure_hub_state's `hub_style_put`), the font a theme names is
!<   loaded and made the default by the path's font registry (figure_font_registry's `font_style`), the Fortran loop
!<   calls `initial_hook` for the initial style and `system_hook` for a change of the system's light or dark setting,
!<   and the system's setting in window mode is SDL's (figure_hub_window's `win_system_dark`). The hub's C++ loop, which
!<   no program of the path runs, is given the same only by the side-by-side tests whose oracle it is
!<   (figure_hub_loop_ref's `ref_style_attach`: `fig_set_style_hooks` with `initial_hook` and `system_hook`, and
!<   `style_hub_hooks` with its `fig_style_state` and `fig_style_system_dark`); the
!<   mode, the content scale and a test's system setting are figure_hub_state's (the hub's while its loop runs);
!< - save_style's numbers are figure_hub_format's `short_float` (the hub's `%.*g` and `strtof` loop, byte for byte).
!<
!< Scoped pushes keep one stack per kind (colours, variables), each entry tagged with its library: Dear ImGui's value
!< saved and restored here, a plot style's pushed and popped in its store, so that one pop undoes the newest push of
!< whichever library. No procedure allocates on a successful push, pop, read or write of one field (the stacks grow by
!< doubling); building and committing a whole style does.
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_double, c_f_procpointer, c_float, c_funptr, &
                                        c_int, c_int32_t, c_null_char
use, intrinsic :: iso_fortran_env, only : error_unit, int32, real32, real64
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_hub_error, only : hub_last_error_set
use figure_hub_state, only : hub_content_scale, hub_input_system_theme, hub_loop_active, hub_mode, hub_style_put
use figure_hub_window, only : win_system_dark
use figure_cimgui_enums, only : ImGuiCol_Border, ImGuiCol_BorderShadow, ImGuiCol_Button, ImGuiCol_ButtonActive, &
                                ImGuiCol_ButtonHovered, ImGuiCol_CheckMark, ImGuiCol_CheckboxSelectedBg, &
                                ImGuiCol_ChildBg, ImGuiCol_DockingEmptyBg, ImGuiCol_DockingPreview, &
                                ImGuiCol_DragDropTarget, ImGuiCol_DragDropTargetBg, ImGuiCol_FrameBg, &
                                ImGuiCol_FrameBgActive, ImGuiCol_FrameBgHovered, ImGuiCol_Header, &
                                ImGuiCol_HeaderActive, ImGuiCol_HeaderHovered, ImGuiCol_InputTextCursor, &
                                ImGuiCol_MenuBarBg, ImGuiCol_ModalWindowDimBg, ImGuiCol_NavCursor, &
                                ImGuiCol_NavWindowingDimBg, ImGuiCol_NavWindowingHighlight, ImGuiCol_PlotHistogram, &
                                ImGuiCol_PlotHistogramHovered, ImGuiCol_PlotLines, ImGuiCol_PlotLinesHovered, &
                                ImGuiCol_PopupBg, ImGuiCol_ResizeGrip, ImGuiCol_ResizeGripActive, &
                                ImGuiCol_ResizeGripHovered, ImGuiCol_ScrollbarBg, ImGuiCol_ScrollbarGrab, &
                                ImGuiCol_ScrollbarGrabActive, ImGuiCol_ScrollbarGrabHovered, ImGuiCol_Separator, &
                                ImGuiCol_SeparatorActive, ImGuiCol_SeparatorHovered, ImGuiCol_SliderGrab, &
                                ImGuiCol_SliderGrabActive, ImGuiCol_Tab, ImGuiCol_TabDimmed, &
                                ImGuiCol_TabDimmedSelected, ImGuiCol_TabDimmedSelectedOverline, ImGuiCol_TabHovered, &
                                ImGuiCol_TabSelected, ImGuiCol_TabSelectedOverline, ImGuiCol_TableBorderLight, &
                                ImGuiCol_TableBorderStrong, ImGuiCol_TableHeaderBg, ImGuiCol_TableRowBg, &
                                ImGuiCol_TableRowBgAlt, ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCol_TextLink, &
                                ImGuiCol_TextSelectedBg, ImGuiCol_TitleBg, ImGuiCol_TitleBgActive, &
                                ImGuiCol_TitleBgCollapsed, ImGuiCol_TreeLines, ImGuiCol_UnsavedMarker, &
                                ImGuiCol_WindowBg
use figure_hub_leaves, only : hub_theme_check_contrast, hub_theme_contrast, hub_theme_count, &
                              hub_theme_find, hub_theme_line_palette, hub_theme_luminance, hub_theme_name, &
                              hub_theme_names, hub_theme_parse, hub_theme_role_index, hub_theme_text
use figure_hub_types, only : LIST_IMGUI_COLORS, LIST_IMGUI_VARS, LIST_IMPLOT_COLORS, LIST_IMPLOT_VARS, ROLE_ACCENT, &
                             ROLE_BACKGROUND, ROLE_BORDER, ROLE_COUNT, ROLE_DIMMED_TEXT, ROLE_ERROR, ROLE_NAMES, &
                             ROLE_RAISED_SURFACE, ROLE_SELECTION, ROLE_SUCCESS, ROLE_SURFACE, ROLE_TEXT, &
                             ROLE_TEXT_ON_ACCENT, ROLE_WARNING, THEME_KIND_LOOKS, THEME_KIND_PALETTES, &
                             THEME_KIND_THEMES, theme_color, theme_def, theme_entry, theme_reset
use figure_font_registry, only : font_style
use figure_hub_format, only : short_float
use figure_core_style, only : core_style_get, core_style_get_field, core_style_put
use figure_ui_style, only : style_color_index, style_color_name, style_colors_classic, style_colors_dark, &
                            style_colors_light, style_get_var, style_scale_all_sizes, style_set_var, style_var_index, &
                            style_var_kind, style_var_name, ui_style, UI_COL_COUNT, UI_STYLE_BOOL, UI_STYLE_FLOAT, &
                            UI_STYLE_INT, UI_STYLE_VARS, UI_STYLE_VEC2
use figure_core_refloop, only : ref_style_implot

implicit none
private
public :: style_attach, style_plot_store
public :: style_set_parts, style_palette_color, style_lines, style_input_system_theme, style_load, style_save
public :: style_push_color, style_push_var, style_pop, style_color, style_var
public :: pstyle_color_fn, pstyle_var_fn, pstyle_push_fn, pstyle_pop_fn, pstyle_theme_fn, pstyle_field_fn
public :: pstyle_lines_fn
public :: initial_hook, system_hook
public :: style_hub_hooks, hub_state_fn, hub_dark_fn
public :: style_app_hooks, app_style_parts_fn, app_style_forget_fn

real(c_float), parameter :: DEFAULT_FONT_SIZE = 15.0_c_float !< figure_native.cpp's DEFAULT_FONT_SIZE.
character(len=1), parameter :: LF = achar(10)                !< A line's end.
integer(int32), parameter :: NAME_MAX = 64_int32             !< A plot style name's room (fig_pstyle_field_fn's).

type :: plot_op
   !< One step of a style's plot part (figure_native.cpp's `pstyle_op_t`, `fig_pstyle_theme_fn`'s ops 1-6).
   integer(c_int)                :: op = 0_c_int              !< Step.
   character(len=:), allocatable :: name                      !< Name (ops 5, 6).
   real(c_double)                :: values(4) = 0.0_c_double  !< Values.
   integer(c_int)                :: n = 0_c_int               !< How many.
endtype plot_op

type :: style_build
   !< A style being built (`style_build_t`): both libraries' styles and what goes with them, committed at once.
   type(ui_style)                 :: s                          !< Dear ImGui's style (sizes scaled).
   type(plot_op), allocatable     :: ops(:)                     !< The plots' style as steps (1:n_ops).
   integer(int32)                 :: n_ops = 0_int32            !< Steps.
   logical                        :: lines_set = .false.        !< The line colours change.
   type(theme_color), allocatable :: lines(:)                   !< Line colours (empty: ImPlot's Deep).
   character(len=:), allocatable  :: cmap_name                  !< ImPlot's colormap of the lines (where linked).
   real(c_float)                  :: clear(3) = [0.10_c_float, 0.10_c_float, 0.11_c_float] !< Window background.
   character(len=:), allocatable  :: base                       !< dark, light or classic.
   character(len=:), allocatable  :: look                       !< Look ('' none).
   character(len=:), allocatable  :: palette                    !< Palette, "auto", "custom" or ''.
   character(len=:), allocatable  :: palette_resolved           !< The bundled palette "auto" chose.
   logical                        :: has_roles = .false.        !< Roles given by a palette.
   type(theme_color)              :: roles(0:ROLE_COUNT - 1)    !< Roles.
   logical                        :: font = .false.             !< A font named (loaded).
   character(len=:), allocatable  :: font_name                  !< Its name.
   real(c_float)                  :: font_size = 0.0_c_float    !< Font size (0 keep).
   real(c_float)                  :: title_bar = 0.0_c_float    !< FIGURE's title bar [logical pixels] (0 the menu bar's).
endtype style_build

type :: pushed
   !< A scoped change (`state_t::saved_t`): Dear ImGui's colour or variable and its value before, or a plot style's.
   integer(c_int) :: lib = 0_c_int            !< 0 Dear ImGui's, 1 ImPlot's, 2 ImPlot3D's (popped in the store).
   integer(int32) :: index = 0_int32          !< Dear ImGui's: the colour (`ImGuiCol_`) or the field (1-74).
   real(c_double) :: was(4) = [0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double] !< Its value before.
endtype pushed

abstract interface
   function pstyle_color_fn(lib, name, name_len, mode, rgba) result(status) bind(C)
   !< A plot style's colour by name (figure_plot_backend.h's `fig_pstyle_color_fn`): mode 0 resolved, 1 set, 2 stored.
   import :: c_char, c_float, c_int
   implicit none
   integer(c_int),         value         :: lib      !< 1 ImPlot's, 2 ImPlot3D's.
   character(kind=c_char), intent(in)    :: name(*)  !< Name.
   integer(c_int),         value         :: name_len !< Its length.
   integer(c_int),         value         :: mode     !< Mode.
   real(c_float),          intent(inout) :: rgba(4)  !< Colour.
   integer(c_int)                        :: status   !< 0, 1 unknown.
   endfunction pstyle_color_fn

   function pstyle_var_fn(lib, name, name_len, set, values, count) result(status) bind(C)
   !< A plot style's variable by name (`fig_pstyle_var_fn`).
   import :: c_char, c_double, c_int
   implicit none
   integer(c_int),         value         :: lib       !< Library.
   character(kind=c_char), intent(in)    :: name(*)   !< Name.
   integer(c_int),         value         :: name_len  !< Its length.
   integer(c_int),         value         :: set       !< 0 get, 1 set.
   real(c_double),         intent(inout) :: values(2) !< Values.
   integer(c_int),         intent(inout) :: count     !< Their number.
   integer(c_int)                        :: status    !< 0, 1 unknown, 2 wrong count.
   endfunction pstyle_var_fn

   function pstyle_push_fn(lib, vars, name, name_len, values, count) result(status) bind(C)
   !< A plot style's push by name (`fig_pstyle_push_fn`).
   import :: c_char, c_double, c_int
   implicit none
   integer(c_int),         value      :: lib       !< Library.
   integer(c_int),         value      :: vars      !< 1 a variable, 0 a colour.
   character(kind=c_char), intent(in) :: name(*)   !< Name.
   integer(c_int),         value      :: name_len  !< Its length.
   real(c_double),         intent(in) :: values(*) !< Values.
   integer(c_int),         value      :: count     !< Their number.
   integer(c_int)                     :: status    !< Status.
   endfunction pstyle_push_fn

   subroutine pstyle_pop_fn(lib, vars) bind(C)
   !< A plot style's newest push undone (`fig_pstyle_pop_fn`).
   import :: c_int
   implicit none
   integer(c_int), value :: lib  !< Library.
   integer(c_int), value :: vars !< 1 a variable, 0 a colour.
   endsubroutine pstyle_pop_fn

   function pstyle_theme_fn(op, name, name_len, values, count) result(status) bind(C)
   !< One step of a style's plot part (`fig_pstyle_theme_fn`).
   import :: c_char, c_double, c_int
   implicit none
   integer(c_int),         value      :: op        !< Step.
   character(kind=c_char), intent(in) :: name(*)   !< Name.
   integer(c_int),         value      :: name_len  !< Its length.
   real(c_double),         intent(in) :: values(*) !< Values.
   integer(c_int),         value      :: count     !< Their number.
   integer(c_int)                     :: status    !< Status.
   endfunction pstyle_theme_fn

   subroutine pstyle_lines_fn(cmap_name, keys, n) bind(C)
   !< ImPlot's colormap of the style's lines (figure_plot_backend.h's `fig_implot->lines`; n 0: ImPlot's Deep).
   import :: c_char, c_int, c_int32_t
   implicit none
   character(kind=c_char), intent(in) :: cmap_name(*) !< Its name, NUL-terminated.
   integer(c_int32_t),     intent(in) :: keys(*)      !< The colours, packed.
   integer(c_int),         value      :: n            !< How many.
   endsubroutine pstyle_lines_fn

   function pstyle_field_fn(which, colour, index, name, cap, values, kind) result(found) bind(C)
   !< A plot style's variable or colour by index (`fig_pstyle_field_fn`).
   import :: c_char, c_double, c_int
   implicit none
   integer(c_int),         value       :: which     !< 0 in effect, 1 the reference.
   integer(c_int),         value       :: colour    !< 1 a colour, 0 a variable.
   integer(c_int),         value       :: index     !< From 0.
   character(kind=c_char), intent(out) :: name(*)   !< Name, NUL-terminated.
   integer(c_int),         value       :: cap       !< Its room.
   real(c_double),         intent(out) :: values(4) !< Values.
   integer(c_int),         intent(out) :: kind      !< 0 a number, 1 a pair, 2 a logical.
   integer(c_int)                      :: found     !< 1 within the list.
   endfunction pstyle_field_fn

   function hub_state_fn(set, clear, roles, has_roles, title_bar) result(status) bind(C)
   !< The hub's `fig_style_state`: its loop's derived state, set 1 from these, 0 into these.
   import :: c_float, c_int
   implicit none
   integer(c_int), value         :: set       !< 1 set, 0 get.
   real(c_float),  intent(inout) :: clear(3)  !< The window's background.
   real(c_float),  intent(inout) :: roles(48) !< The roles' RGBA.
   integer(c_int), intent(inout) :: has_roles !< 1 the roles are a palette's.
   real(c_float),  intent(inout) :: title_bar !< FIGURE's title bar [logical pixels].
   integer(c_int)                :: status    !< FIG_OK.
   endfunction hub_state_fn

   function hub_dark_fn() result(dark) bind(C)
   !< The hub's `fig_style_system_dark`: the system's dark setting as it reads it (1 dark).
   import :: c_int
   implicit none
   integer(c_int) :: dark !< 1 dark.
   endfunction hub_dark_fn

   recursive subroutine app_style_parts_fn(name, look, palette, auto_dark, auto_light, lines)
   !< The application layer's memory of the style set by parts (its preferences keep it).
   implicit none
   character(len=*), intent(in) :: name       !< Style name.
   character(len=*), intent(in) :: look       !< Look.
   character(len=*), intent(in) :: palette    !< Palette.
   character(len=*), intent(in) :: auto_dark  !< Palette on a dark system.
   character(len=*), intent(in) :: auto_light !< Palette on a light system.
   character(len=*), intent(in) :: lines      !< Line palette.
   endsubroutine app_style_parts_fn

   recursive subroutine app_style_forget_fn()
   !< The application layer's memory of the style forgotten (a theme file loaded).
   implicit none
   endsubroutine app_style_forget_fn
endinterface

! The style in effect beyond Dear ImGui's own (figure_native.cpp's state_t: its style fields), reset by the initial style
real(c_float)                  :: st_clear(3) = [0.10_c_float, 0.10_c_float, 0.11_c_float] !< The window's background.
character(len=:), allocatable  :: st_base             !< Base of the style in effect.
character(len=:), allocatable  :: st_look             !< Look in effect ('' Dear ImGui's geometry).
real(c_float)                  :: st_title_bar = 0.0_c_float !< FIGURE's title bar [logical pixels] (0 the menu bar's).
character(len=:), allocatable  :: st_palette          !< Palette in effect: a name, "auto", "custom" or ''.
character(len=:), allocatable  :: st_palette_resolved !< The bundled palette "auto" chose.
character(len=:), allocatable  :: st_auto_dark        !< The dark palette of "auto".
character(len=:), allocatable  :: st_auto_light       !< The light palette of "auto".
character(len=:), allocatable  :: st_lines_name       !< The line palette of the last set_style (kept by "auto").
integer(c_int32_t), allocatable :: st_lines(:)        !< The line colours, packed as ImPlot's colormap keys.
integer(c_int)                 :: st_n_lines = 0_c_int !< How many.
integer(c_int)                 :: st_lines_generation = 0_c_int !< Incremented when they change.
logical                        :: st_has_roles = .false. !< The roles are a palette's.
type(theme_color)              :: st_roles(0:ROLE_COUNT - 1) !< Roles.
integer(c_int)                 :: st_system_theme = -1_c_int !< A test's light (1) or dark (2) setting; -1 the system's.
type(pushed), allocatable      :: pushed_colors(:)    !< Scoped colour changes (1:n_colors, newest last).
type(pushed), allocatable      :: pushed_vars(:)      !< Scoped variable changes (1:n_vars).
integer(int32)                 :: n_colors = 0_int32  !< Colour pushes held.
integer(int32)                 :: n_vars = 0_int32    !< Variable pushes held.
! The plots' style store (figure_plot_hooks' procedures over figure_plot_style and figure_plot3d_style)
type(ui_style), save           :: fresh_style        !< A new `ImGuiStyle` (the components' defaults).
type(ui_style), save           :: peek               !< A field read by name (`style_var`): one field current.
procedure(pstyle_color_fn), pointer :: p_color => null() !< Colour by name.
procedure(pstyle_var_fn),   pointer :: p_var => null()   !< Variable by name.
procedure(pstyle_push_fn),  pointer :: p_push => null()  !< Push.
procedure(pstyle_pop_fn),   pointer :: p_pop => null()   !< Pop.
procedure(pstyle_theme_fn), pointer :: p_theme => null() !< A theme's step.
procedure(pstyle_field_fn), pointer :: p_field => null() !< A field by index.
! ImPlot's own store where its side is linked (fig_implot): every change goes to it too, as figure_native.cpp's each_store
procedure(pstyle_color_fn), pointer :: q_color => null() !< Colour by name.
procedure(pstyle_var_fn),   pointer :: q_var => null()   !< Variable by name.
procedure(pstyle_push_fn),  pointer :: q_push => null()  !< Push.
procedure(pstyle_pop_fn),   pointer :: q_pop => null()   !< Pop.
procedure(pstyle_theme_fn), pointer :: q_theme => null() !< A theme's step.
procedure(pstyle_lines_fn), pointer :: q_lines => null() !< The lines' colormap.
! The hub's C++ loop where a side-by-side test runs it (figure_hub_loop_ref's `ref_style_attach`; none otherwise)
procedure(hub_state_fn),    pointer :: q_hub_state => null() !< Its derived state, set at each commit.
procedure(hub_dark_fn),     pointer :: q_hub_dark => null()  !< Its system dark setting (a window of its loop).
! The application layer's memory of the style (figure_app_layer's `ap_attach`; a side-by-side test's oracle sets the
! C++ layer's); none: nothing kept
procedure(app_style_parts_fn),  pointer :: q_app_parts => null()  !< The style set by parts.
procedure(app_style_forget_fn), pointer :: q_app_forget => null() !< The style forgotten.

contains
   ! ---- installation ------------------------------------------------------------------------------------------------

   subroutine style_attach()
   !< The hub's initial style and system theme handling taken from this engine (at `app%init*`, before the contexts);
   !< ImPlot's own store taken where its side is linked.
   type(c_funptr) :: color, var, push, pop, theme, lines !< ImPlot's.

   call ref_style_implot(color, var, push, pop, theme, lines)
   nullify(q_color, q_var, q_push, q_pop, q_theme, q_lines)
   if (c_associated(color)) call c_f_procpointer(color, q_color)
   if (c_associated(var)) call c_f_procpointer(var, q_var)
   if (c_associated(push)) call c_f_procpointer(push, q_push)
   if (c_associated(pop)) call c_f_procpointer(pop, q_pop)
   if (c_associated(theme)) call c_f_procpointer(theme, q_theme)
   if (c_associated(lines)) call c_f_procpointer(lines, q_lines)
   endsubroutine style_attach

   subroutine style_hub_hooks(state, dark)
   !< The hub's C++ loop told of each commit and asked the system's dark setting (`fig_style_state`,
   !< `fig_style_system_dark`), for the side-by-side tests whose oracle is that loop: their reference
   !< (figure_hub_loop_ref's `ref_style_attach`, which also gives it `initial_hook` and `system_hook`) sets them.
   procedure(hub_state_fn) :: state !< `fig_style_state`.
   procedure(hub_dark_fn)  :: dark  !< `fig_style_system_dark`.

   q_hub_state => state
   q_hub_dark => dark
   endsubroutine style_hub_hooks

   subroutine style_app_hooks(parts, forget)
   !< The application layer's memory of the style, told of each style set by parts and of each theme file loaded
   !< (figure_app_layer's `ap_attach`; figure_test_app_paths gives the C++ layer's while it is the oracle).
   procedure(app_style_parts_fn)  :: parts  !< The style set by parts.
   procedure(app_style_forget_fn) :: forget !< The style forgotten.

   q_app_parts => parts
   q_app_forget => forget
   endsubroutine style_app_hooks

   subroutine style_plot_store(color, var, push, pop, theme, field)
   !< The plots' style store this engine reads and changes (figure_plot_hooks' `plot_native_install`).
   procedure(pstyle_color_fn) :: color !< Colour by name.
   procedure(pstyle_var_fn)   :: var   !< Variable by name.
   procedure(pstyle_push_fn)  :: push  !< Push.
   procedure(pstyle_pop_fn)   :: pop   !< Pop.
   procedure(pstyle_theme_fn) :: theme !< A theme's step.
   procedure(pstyle_field_fn) :: field !< A field by index.

   p_color => color
   p_var => var
   p_push => push
   p_pop => pop
   p_theme => theme
   p_field => field
   endsubroutine style_plot_store

   subroutine initial_hook() bind(C)
   !< `apply_initial_style`: the engine's state reset (a new context), "seal", then FIGURE_STYLE's style or theme file.
   character(len=:), allocatable :: err !< Message.
   character(len=:), allocatable :: v   !< FIGURE_STYLE.
   integer(int32)                :: n   !< Its length.
   integer(int32)                :: ios !< Status.

   call state_reset()
   if (.not. apply_style('seal', err)) write(error_unit, '(A)') 'figure: the default style: '//err
   call get_environment_variable('FIGURE_STYLE', length=n, status=ios)
   if (ios /= 0_int32 .or. n <= 0_int32) return
   allocate(character(len=n) :: v)
   call get_environment_variable('FIGURE_STYLE', value=v)
   if (is_style_file(v)) then
      if (.not. apply_style_file(v, err)) write(error_unit, '(A)') 'figure: FIGURE_STYLE='//v//': '//err//', ignored'
      return
   endif
   if (.not. apply_style(v, err)) then
      if (len(err) == 0) err = 'unknown style ('//hub_theme_names(THEME_KIND_THEMES)//')'
      write(error_unit, '(A)') 'figure: FIGURE_STYLE='//v//': '//err//', ignored'
   endif
   endsubroutine initial_hook

   function system_hook() result(changed) bind(C)
   !< `system_theme_changed`: a palette "auto" in effect chosen again (the geometry and the line palette of the last
   !< set_style kept; colours changed by name are not); 1 if the style changed (the hub then draws a few frames).
   integer(c_int)                :: changed !< 1 changed.
   type(style_build)             :: b       !< The build.
   type(theme_def)               :: t       !< The palette's part.
   character(len=:), allocatable :: err     !< Message.

   changed = 0_c_int
   if (st_palette /= 'auto') return
   call current_build(b)
   call theme_reset(t)
   t%palette = 'auto'
   if (.not. palette_colors(t, 'auto', b, err)) then
      write(error_unit, '(A)') 'figure: the system''s theme changed: '//err
      return
   endif
   if (len(st_lines_name) > 0) then
      if (.not. apply_lines(st_lines_name, b, err)) then
         write(error_unit, '(A)') 'figure: the system''s theme changed: '//err
         return
      endif
   endif
   call commit_style(b)
   changed = 1_c_int
   endfunction system_hook

   subroutine state_reset()
   !< The style state of a new application (`state_t{}`'s style fields), the pushes dropped.
   st_clear = [0.10_c_float, 0.10_c_float, 0.11_c_float]
   st_base = 'dark'
   st_look = ''
   st_title_bar = 0.0_c_float
   st_palette = ''
   st_palette_resolved = ''
   st_auto_dark = 'seal'
   st_auto_light = 'seal-light'
   st_lines_name = ''
   if (.not. allocated(st_lines)) allocate(st_lines(16))
   st_n_lines = 0_c_int
   st_lines_generation = 0_c_int
   st_has_roles = .false.
   st_roles = theme_color()
   st_system_theme = -1_c_int
   n_colors = 0_int32
   n_vars = 0_int32
   endsubroutine state_reset

   subroutine ensure_state()
   !< The state's texts allocated (a call before the first initial style).
   if (.not. allocated(st_base)) call state_reset()
   endsubroutine ensure_state

   ! ---- the entries ---------------------------------------------------------------------------------------------------

   function style_set_parts(name, look, palette, auto_dark, auto_light, lines) result(status)
   !< `fig_set_style_parts`: a built-in theme, a look, a palette (or "auto"), the auto pair and a line palette at once
   !< (an empty part is not given); remembered by the preferences.
   character(len=*), intent(in)  :: name       !< Theme ('' keep).
   character(len=*), intent(in)  :: look       !< Look.
   character(len=*), intent(in)  :: palette    !< Palette.
   character(len=*), intent(in)  :: auto_dark  !< auto_dark.
   character(len=*), intent(in)  :: auto_light !< auto_light.
   character(len=*), intent(in)  :: lines      !< Line palette.
   integer(c_int)                :: status     !< Status.
   character(len=:), allocatable :: err        !< Message.

   if (not_initialized(status)) return
   if (len(name) == 0 .and. len(look) == 0 .and. len(palette) == 0 .and. len(auto_dark) == 0 .and. &
       len(auto_light) == 0 .and. len(lines) == 0) then
      status = fail(FIG_ERR_ARGUMENT, 'set_style: give a name, a look, a palette or line colours')
      return
   endif
   if (.not. apply_style_parts(name, look, palette, auto_dark, auto_light, lines, err)) then
      status = fail(FIG_ERR_ARGUMENT, 'set_style: '//err)
      return
   endif
   if (associated(q_app_parts)) call q_app_parts(name, look, palette, auto_dark, auto_light, lines)
   status = FIG_OK
   endfunction style_set_parts

   function style_palette_color(role, rgba) result(status)
   !< `fig_palette_color`: a role's colour, the palette's or read from Dear ImGui's colours.
   character(len=*), intent(in)    :: role    !< Role name.
   real(c_float),    intent(inout) :: rgba(4) !< Colour (untouched on a failure).
   integer(c_int)                  :: status  !< Status.
   type(theme_color)               :: roles(0:ROLE_COUNT - 1) !< Roles in effect.
   character(len=:), allocatable   :: names   !< The roles' names.
   integer(c_int)                  :: k       !< Role.

   if (not_initialized(status)) return
   k = hub_theme_role_index(role)
   if (k < 0_c_int) then
      names = ''
      do k = 0_c_int, ROLE_COUNT - 1_c_int
         if (k > 0_c_int) names = names//', '
         names = names//trim(ROLE_NAMES(k))
      enddo
      status = fail(FIG_ERR_ARGUMENT, 'palette_color: unknown role "'//role//'" ('//names//')')
      return
   endif
   call roles_in_effect(roles)
   rgba = [roles(k)%r, roles(k)%g, roles(k)%b, roles(k)%a]
   status = FIG_OK
   endfunction style_palette_color

   function style_lines(colors, cap, n, generation) result(status)
   !< `fig_style_lines`: the style's line colours (packed as ImPlot's colormap keys, at most `cap`), their number and
   !< their generation.
   integer(c_int), intent(inout) :: colors(*)  !< Colours.
   integer(c_int), intent(in)    :: cap        !< Room.
   integer(c_int), intent(out)   :: n          !< Their number (may exceed cap).
   integer(c_int), intent(out)   :: generation !< Generation.
   integer(c_int)                :: status     !< Status.
   integer(c_int)                :: k          !< Colour.

   call ensure_state()
   n = 0_c_int
   generation = st_lines_generation
   if (cap < 0_c_int) then
      status = fail(FIG_ERR_ARGUMENT, 'fig_style_lines: cap must not be negative')
      return
   endif
   n = st_n_lines
   do k = 1_c_int, min(st_n_lines, cap)
      colors(k) = st_lines(k)
   enddo
   status = FIG_OK
   endfunction style_lines

   function style_input_system_theme(theme) result(status)
   !< `fig_input_system_theme`: a test sets the system's light (1) or dark (2) setting, or gives it back (0); a palette
   !< "auto" is chosen again at the next frame (the hub's loop asks this engine then).
   integer(c_int), intent(in) :: theme  !< 0, 1, 2.
   integer(c_int)             :: status !< Status.

   if (not_initialized(status)) return
   if (theme < 0_c_int .or. theme > 2_c_int) then
      status = fail(FIG_ERR_ARGUMENT, 'test_system_theme: 0 (the system''s), 1 light or 2 dark')
      return
   endif
   call ensure_state()
   st_system_theme = merge(-1_c_int, theme, theme == 0_c_int)
   status = hub_input_system_theme(theme) ! the loop: its own copy and the change flagged for the next frame
   endfunction style_input_system_theme

   function style_load(path) result(status)
   !< `fig_load_style`: a theme file read and applied; not kept by the preferences.
   character(len=*), intent(in)  :: path   !< File.
   integer(c_int)                :: status !< Status.
   character(len=:), allocatable :: err    !< Message.

   if (not_initialized(status)) return
   if (.not. apply_style_file(path, err)) then
      if (len(err) >= 11) then
         if (err(1:11) == 'cannot read') then
            status = fail(FIG_ERR_FAILED, 'load_style: '//err)
            return
         endif
      endif
      status = fail(FIG_ERR_ARGUMENT, 'load_style: '//err)
      return
   endif
   if (associated(q_app_forget)) call q_app_forget()
   status = FIG_OK
   endfunction style_load

   function style_save(path) result(status)
   !< `fig_save_style`: the style in effect written as a theme file.
   character(len=*), intent(in)  :: path   !< File.
   integer(c_int)                :: status !< Status.
   character(len=:), allocatable :: err    !< Message.

   if (not_initialized(status)) return
   if (.not. save_style_file(path, err)) then
      status = fail(FIG_ERR_FAILED, 'save_style: '//err)
      return
   endif
   status = FIG_OK
   endfunction style_save

   function style_push_color(lib, name, rgba) result(status)
   !< `fig_push_style_color`: a colour of Dear ImGui (lib 0) or a plot style (1, 2) changed until `style_pop(0, n)`.
   integer(c_int),   intent(in) :: lib     !< Library.
   character(len=*), intent(in) :: name    !< Name.
   real(c_float),    intent(in) :: rgba(4) !< Colour.
   integer(c_int)               :: status  !< Status.
   type(ui_style)               :: s       !< The style in effect.
   real(c_double)               :: v(4)    !< As doubles.
   integer(int32)               :: i, k    !< Colour, component.

   if (not_initialized(status)) return
   if (lib < 0_c_int .or. lib > 2_c_int) then
      status = fail(FIG_ERR_ARGUMENT, 'push style colour: unknown library')
      return
   endif
   if (lib == 0_c_int) then
      i = color_index(name)
   else
      i = merge(0_int32, -1_int32, plot_color_known(lib, name))
   endif
   if (i < 0_int32) then
      status = fail(FIG_ERR_ARGUMENT, 'push style colour: unknown name "'//name//'"')
      return
   endif
   do k = 1_int32, 4_int32
      if (.not. (rgba(k) >= 0.0_c_float .and. rgba(k) <= 1.0_c_float)) then
         status = fail(FIG_ERR_ARGUMENT, 'push style colour: components must be in [0, 1]')
         return
      endif
   enddo
   if (lib == 0_c_int) then
      call core_style_get(s)
      call remember(pushed_colors, n_colors, 0_c_int, i, real(s%colors(:, i), c_double))
      s%colors(:, i) = rgba
      call core_style_put(s)
   else
      v = real(rgba, c_double)
      if (associated(p_push)) k = int(p_push(lib, 0_c_int, name, len(name, c_int), v, 4_c_int), int32)
      if (associated(q_push)) k = int(q_push(lib, 0_c_int, name, len(name, c_int), v, 4_c_int), int32)
      v = 0.0_c_double
      call remember(pushed_colors, n_colors, lib, 0_int32, v)
   endif
   status = FIG_OK
   endfunction style_push_color

   function style_push_var(lib, name, values, count) result(status)
   !< `fig_push_style_var`: a variable of Dear ImGui (any `ImGuiStyle` field of FIGURE's table) or a plot style changed
   !< until `style_pop(1, n)`.
   integer(c_int),   intent(in) :: lib       !< Library.
   character(len=*), intent(in) :: name      !< Name.
   real(c_double),   intent(in) :: values(*) !< Values.
   integer(c_int),   intent(in) :: count     !< Their number.
   integer(c_int)               :: status    !< Status.
   type(ui_style)               :: s         !< The style in effect.
   real(c_double)               :: was(4)    !< Its value before.
   integer(int32)               :: i, ncomp  !< Field, its values.

   if (not_initialized(status)) return
   if (lib < 0_c_int .or. lib > 2_c_int) then
      status = fail(FIG_ERR_ARGUMENT, 'push style variable: unknown library')
      return
   endif
   if (lib >= 1_c_int) then
      ncomp = plot_var_count(lib, name)
      if (ncomp == 0_int32) then
         status = fail(FIG_ERR_ARGUMENT, 'push style variable: unknown name "'//name//'"')
         return
      endif
      if (count /= ncomp) then
         status = fail(FIG_ERR_ARGUMENT, 'push style variable "'//name//'" takes '//itoa(ncomp)//' value(s)')
         return
      endif
      if (associated(p_push)) i = int(p_push(lib, 1_c_int, name, len(name, c_int), values, count), int32)
      if (associated(q_push)) i = int(q_push(lib, 1_c_int, name, len(name, c_int), values, count), int32)
      was = 0.0_c_double
      call remember(pushed_vars, n_vars, lib, 0_int32, was)
      status = FIG_OK
      return
   endif
   i = field_index(name)
   if (i == 0_int32) then
      status = fail(FIG_ERR_ARGUMENT, 'push style variable: unknown name "'//name//'"')
      return
   endif
   ncomp = merge(2_int32, 1_int32, style_var_kind(i) == UI_STYLE_VEC2)
   if (count /= ncomp) then
      status = fail(FIG_ERR_ARGUMENT, 'push style variable "'//name//'" takes '//itoa(ncomp)//' value(s)')
      return
   endif
   call core_style_get(s)
   was = 0.0_c_double
   call field_get(s, i, was(1:2))
   call remember(pushed_vars, n_vars, 0_c_int, i, was)
   call field_put(s, i, values(1:ncomp))
   call core_style_put(s)
   status = FIG_OK
   endfunction style_push_var

   function style_pop(vars, n) result(status)
   !< `fig_pop_style`: the `n` newest pushes of colours (vars 0) or variables (vars 1) undone, of whichever library.
   integer(c_int), intent(in) :: vars   !< 1 variables, 0 colours.
   integer(c_int), intent(in) :: n      !< How many.
   integer(c_int)             :: status !< Status.
   type(ui_style)             :: s      !< The style in effect.
   integer(int32)             :: k      !< Pop.
   logical                    :: imgui  !< A Dear ImGui value restored.

   if (vars /= 0_c_int) then
      status = pop_stack(pushed_vars, n_vars)
   else
      status = pop_stack(pushed_colors, n_colors)
   endif
   contains
      function pop_stack(stack, top) result(st)
      !< The pops on one stack.
      type(pushed), allocatable, intent(inout) :: stack(:) !< Stack.
      integer(int32),            intent(inout) :: top      !< Its height.
      integer(c_int)                           :: st       !< Status.

      if (n < 1_c_int .or. int(n, int32) > top) then
         if (vars /= 0_c_int) then
            st = fail(FIG_ERR_STATE, 'pop style variable: '//itoa(int(n, int32))//' pop(s) for '//itoa(top)//' push(es)')
         else
            st = fail(FIG_ERR_STATE, 'pop style colour: '//itoa(int(n, int32))//' pop(s) for '//itoa(top)//' push(es)')
         endif
         return
      endif
      imgui = .false.
      do k = 1_int32, int(n, int32)
         if (stack(top)%lib >= 1_c_int) then
            if (associated(p_pop)) call p_pop(stack(top)%lib, merge(1_c_int, 0_c_int, vars /= 0_c_int))
            if (associated(q_pop)) call q_pop(stack(top)%lib, merge(1_c_int, 0_c_int, vars /= 0_c_int))
         else
            if (.not. imgui) call core_style_get(s)
            imgui = .true.
            if (vars /= 0_c_int) then
               call field_put(s, stack(top)%index, stack(top)%was(1:2))
            else
               s%colors(:, stack(top)%index) = real(stack(top)%was, c_float)
            endif
         endif
         top = top - 1_int32
      enddo
      if (imgui) call core_style_put(s)
      st = FIG_OK
      endfunction pop_stack
   endfunction style_pop

   function style_color(lib, name, set, rgba) result(status)
   !< `fig_style_color`: a colour by name, read (set 0; set 2 a plot style's as stored) or set (set 1).
   integer(c_int),   intent(in)    :: lib     !< 0 Dear ImGui's, 1 ImPlot's (2 ImPlot3D's, as stored only).
   character(len=*), intent(in)    :: name    !< Name.
   integer(c_int),   intent(in)    :: set     !< 0 read, 1 set, 2 as stored.
   real(c_float),    intent(inout) :: rgba(4) !< Colour.
   integer(c_int)                  :: status  !< Status.
   type(ui_style)                  :: s       !< The style in effect.
   integer(int32)                  :: i, k    !< Colour, component.

   if (not_initialized(status)) return
   if ((lib /= 0_c_int .and. lib /= 1_c_int) .and. .not. (lib == 2_c_int .and. set == 2_c_int)) then
      status = fail(FIG_ERR_ARGUMENT, 'style colour: unknown library')
      return
   endif
   if (lib == 0_c_int) then
      i = color_index(name)
   else
      i = merge(0_int32, -1_int32, plot_color_known(lib, name))
   endif
   if (i < 0_int32) then
      if (lib == 0_c_int) then
         status = fail(FIG_ERR_ARGUMENT, 'style colour: unknown name "'//name//'" for Dear ImGui (ImGuiCol_*)')
      else
         status = fail(FIG_ERR_ARGUMENT, 'style colour: unknown name "'//name//'" for ImPlot (ImPlotCol_*)')
      endif
      return
   endif
   if (set == 1_c_int) then
      do k = 1_int32, 4_int32
         if (.not. (rgba(k) >= 0.0_c_float .and. rgba(k) <= 1.0_c_float)) then
            status = fail(FIG_ERR_ARGUMENT, 'style colour: components must be in [0, 1]')
            return
         endif
      enddo
   endif
   status = FIG_OK
   if (lib >= 1_c_int) then ! a plot style's: read from the Fortran store, set in each
      if (associated(p_color)) k = int(p_color(lib, name, len(name, c_int), set, rgba), int32)
      if (set == 1_c_int .and. associated(q_color)) k = int(q_color(lib, name, len(name, c_int), 1_c_int, rgba), int32)
      return
   endif
   call core_style_get(s)
   if (set == 1_c_int) then
      s%colors(:, i) = rgba
      call core_style_put(s)
   else
      rgba = s%colors(:, i)
   endif
   endfunction style_color

   function style_var(lib, name, set, values, count) result(status)
   !< `fig_style_var`: a variable by name, read (set 0: its values and their number) or set (set 1, `count` values).
   integer(c_int),   intent(in)    :: lib       !< 0 Dear ImGui's, 1 ImPlot's (2 ImPlot3D's, read only).
   character(len=*), intent(in)    :: name      !< Name.
   integer(c_int),   intent(in)    :: set       !< 0 read, 1 set.
   real(c_double),   intent(inout) :: values(2) !< Values.
   integer(c_int),   intent(inout) :: count     !< Their number.
   integer(c_int)                  :: status    !< Status.
   integer(int32)                  :: i, ncomp  !< Field, its values.
   integer(c_int)                  :: c         !< A copy of `count`.
   logical                         :: live      !< A context.

   if (not_initialized(status)) return
   if ((lib /= 0_c_int .and. lib /= 1_c_int) .and. .not. (lib == 2_c_int .and. set == 0_c_int)) then
      status = fail(FIG_ERR_ARGUMENT, 'style variable: unknown library')
      return
   endif
   i = 0_int32
   if (lib == 0_c_int) then
      i = field_index(name)
      ncomp = 0_int32
      if (i > 0_int32) ncomp = merge(2_int32, 1_int32, style_var_kind(i) == UI_STYLE_VEC2)
   else
      ncomp = plot_var_count(lib, name)
   endif
   if (ncomp == 0_int32) then
      if (lib == 0_c_int) then
         status = fail(FIG_ERR_ARGUMENT, 'style variable: unknown name "'//name//'" for Dear ImGui (ImGuiStyle)')
      else
         status = fail(FIG_ERR_ARGUMENT, 'style variable: unknown name "'//name//'" for ImPlot (ImPlotStyle)')
      endif
      return
   endif
   if (set /= 0_c_int .and. count /= ncomp) then
      status = fail(FIG_ERR_ARGUMENT, 'style variable "'//name//'" takes '//itoa(ncomp)//' value(s)')
      return
   endif
   status = FIG_OK
   if (lib >= 1_c_int) then ! a plot style's: in the store
      if (.not. associated(p_var)) return
      if (set /= 0_c_int) then
         c = count ! the C++ hands each store a copy
         i = int(p_var(lib, name, len(name, c_int), 1_c_int, values, c), int32)
         c = count
         if (associated(q_var)) i = int(q_var(lib, name, len(name, c_int), 1_c_int, values, c), int32)
      else
         i = int(p_var(lib, name, len(name, c_int), 0_c_int, values, count), int32)
      endif
      return
   endif
   if (set /= 0_c_int) then
      call var_put(i, values(1:ncomp))
   else ! one field into `peek`: not a local ui_style (default-initialized at each call), not the whole style
      count = ncomp
      call core_style_get_field(peek, i, live)
      if (.not. live) peek = fresh_style ! no context: the defaults
      call field_get(peek, i, values)
   endif
   endfunction style_var

   ! ---- helpers of the entries -----------------------------------------------------------------------------------------

   function not_initialized(status) result(refused)
   !< The entries' "figure is not initialized" (`st.m == mode::none`).
   integer(c_int), intent(out) :: status  !< FIG_ERR_STATE, or FIG_OK.
   logical                     :: refused !< Not initialized.

   status = FIG_OK
   refused = hub_mode() == 0_c_int
   if (refused) status = fail(FIG_ERR_STATE, 'figure is not initialized')
   if (.not. refused) call ensure_state()
   endfunction not_initialized

   function fail(code, msg) result(status)
   !< The hub's `fail`: the calling thread's last error set, the code returned.
   integer(c_int),   intent(in) :: code   !< FIG_ERR_*.
   character(len=*), intent(in) :: msg    !< Message.
   integer(c_int)               :: status !< `code`.

   call hub_last_error_set(msg) ! the path's store, which the hub's C++ reads through its hooks
   status = code
   endfunction fail

   subroutine remember(stack, top, lib, index, was)
   !< A push's entry on its stack (grown by doubling).
   type(pushed), allocatable, intent(inout) :: stack(:) !< Stack.
   integer(int32),            intent(inout) :: top      !< Its height.
   integer(c_int),            intent(in)    :: lib      !< Library.
   integer(int32),            intent(in)    :: index    !< Dear ImGui's colour or field.
   real(c_double),            intent(in)    :: was(4)   !< Its value before.
   type(pushed), allocatable                :: grown(:) !< Room.

   if (.not. allocated(stack)) allocate(stack(64))
   if (top >= size(stack, kind=int32)) then
      allocate(grown(2 * size(stack)))
      grown(1:top) = stack(1:top)
      call move_alloc(grown, stack)
   endif
   top = top + 1_int32
   stack(top)%lib = lib
   stack(top)%index = index
   stack(top)%was = was
   endsubroutine remember

   pure function itoa(i) result(s)
   !< An integer as C++'s `std::to_string` writes it.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   ! ---- Dear ImGui's fields by name and index (figure_style_generated.cpp's table, `write_var`) -------------------------

   pure function color_index(name) result(i)
   !< A colour's `ImGuiCol_` value by its exact name (`style_color_index`); -1 unknown.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: i    !< ImGuiCol_.

   i = -1_int32
   if (len(name) == 0) return
   if (name(len(name):len(name)) == ' ') return ! B's lookup pads with blanks; the C++ compares exactly
   i = style_color_index(name)
   endfunction color_index

   pure function field_index(name) result(i)
   !< A field's index (1 to UI_STYLE_VARS) by its exact name; 0 unknown (`style_field`).
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: i    !< Index.

   i = 0_int32
   if (len(name) == 0) return
   if (name(len(name):len(name)) == ' ') return ! B's lookup pads with blanks; the C++ compares exactly
   i = style_var_index(name)
   endfunction field_index

   subroutine var_put(i, v)
   !< A field of the live style set from doubles (`field_put`).
   integer(int32), intent(in) :: i    !< Field.
   real(c_double), intent(in) :: v(:) !< Values (1 or 2).
   type(ui_style)             :: s    !< The style in effect.

   call core_style_get(s)
   call field_put(s, i, v)
   call core_style_put(s)
   endsubroutine var_put

   subroutine field_get(s, i, v)
   !< A field's values as the C++ reads them into doubles (a float, a pair, a bool 0 or 1, an int exactly); a single
   !< value leaves `v(2)` untouched, as `fig_style_var`.
   type(ui_style), intent(in)    :: s    !< Style.
   integer(int32), intent(in)    :: i    !< Field.
   real(c_double), intent(inout) :: v(2) !< Values.
   real(c_float)                 :: w(2) !< As B gives them.

   select case (style_var_kind(i))
   case (UI_STYLE_INT)
      v(1) = real(int_field(s, i), c_double)
   case (UI_STYLE_VEC2)
      call style_get_var(s, i, w)
      v = real(w, c_double)
   case default
      call style_get_var(s, i, w)
      v(1) = real(w(1), c_double)
   endselect
   endsubroutine field_get

   subroutine field_put(s, i, v)
   !< A field written from doubles as figure_native.cpp's `write_var` (a float `(float)v`, a bool `v != 0`, an int
   !< `(int)v`).
   type(ui_style), intent(inout) :: s    !< Style.
   integer(int32), intent(in)    :: i    !< Field.
   real(c_double), intent(in)    :: v(:) !< Values (1 or 2).
   real(c_float)                 :: w(2) !< As B takes them.

   select case (style_var_kind(i))
   case (UI_STYLE_INT)
      call set_int_field(s, i, int(v(1), int32))
   case (UI_STYLE_BOOL)
      w = [merge(1.0_c_float, 0.0_c_float, v(1) /= 0.0_c_double), 0.0_c_float]
      call style_set_var(s, i, w)
   case (UI_STYLE_VEC2)
      w = [real(v(1), c_float), real(v(2), c_float)]
      call style_set_var(s, i, w)
   case default
      w = [real(v(1), c_float), 0.0_c_float]
      call style_set_var(s, i, w)
   endselect
   endsubroutine field_put

   function int_field(s, i) result(v)
   !< An integer field's value, exactly (B's by-index access goes through a float).
   type(ui_style), intent(in) :: s !< Style.
   integer(int32), intent(in) :: i !< Field.
   integer(int32)             :: v !< Value.

   select case (trim(style_var_name(i)))
   case ('WindowMenuButtonPosition')
      v = s%window_menu_button_position
   case ('TreeLinesFlags')
      v = s%tree_lines_flags
   case ('ColorButtonPosition')
      v = s%color_button_position
   case ('HoverFlagsForTooltipMouse')
      v = s%hover_flags_for_tooltip_mouse
   case ('HoverFlagsForTooltipNav')
      v = s%hover_flags_for_tooltip_nav
   case default
      v = 0_int32
   endselect
   endfunction int_field

   subroutine set_int_field(s, i, v)
   !< An integer field set exactly.
   type(ui_style), intent(inout) :: s !< Style.
   integer(int32), intent(in)    :: i !< Field.
   integer(int32), intent(in)    :: v !< Value.

   select case (trim(style_var_name(i)))
   case ('WindowMenuButtonPosition')
      s%window_menu_button_position = v
   case ('TreeLinesFlags')
      s%tree_lines_flags = v
   case ('ColorButtonPosition')
      s%color_button_position = v
   case ('HoverFlagsForTooltipMouse')
      s%hover_flags_for_tooltip_mouse = v
   case ('HoverFlagsForTooltipNav')
      s%hover_flags_for_tooltip_nav = v
   endselect
   endsubroutine set_int_field

   function write_var(s, e) result(ok)
   !< A theme entry's values into the field it names (`style_field` + `write_var`); false unknown or a wrong count.
   type(ui_style),    intent(inout) :: s  !< Style.
   type(theme_entry), intent(in)    :: e  !< Entry.
   logical                          :: ok !< Written.
   integer(int32)                   :: i  !< Field.

   i = field_index(e%name)
   ok = i > 0_int32
   if (.not. ok) return
   ok = e%count == merge(2_c_int, 1_c_int, style_var_kind(i) == UI_STYLE_VEC2)
   if (ok) call field_put(s, i, e%values(1:e%count))
   endfunction write_var

   ! ---- the plots' style store ---------------------------------------------------------------------------------------

   function plot_color_known(lib, name) result(known)
   !< A plot style's colour name known (`plot_color_known`).
   integer(c_int),   intent(in) :: lib   !< 1 ImPlot's, 2 ImPlot3D's.
   character(len=*), intent(in) :: name  !< Name.
   logical                      :: known !< Known.
   real(c_float)                :: c(4)  !< Scratch.

   known = .false.
   if (.not. associated(p_color)) return
   c = 0.0_c_float
   known = p_color(lib, name, len(name, c_int), 2_c_int, c) == 0_c_int
   endfunction plot_color_known

   function plot_var_count(lib, name) result(n)
   !< A plot style's variable: its number of values (1 or 2), 0 unknown (`plot_var_count`).
   integer(c_int),   intent(in) :: lib  !< Library.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: n    !< Values.
   real(c_double)               :: v(2) !< Scratch.
   integer(c_int)               :: c    !< Count.

   n = 0_int32
   if (.not. associated(p_var)) return
   v = 0.0_c_double
   c = 0_c_int
   if (p_var(lib, name, len(name, c_int), 0_c_int, v, c) /= 0_c_int) return
   n = int(c, int32)
   endfunction plot_var_count

   subroutine add_op(b, op, name, values)
   !< A step appended to a build's plot part.
   type(style_build), intent(inout) :: b         !< Build.
   integer(c_int),    intent(in)    :: op        !< Step.
   character(len=*),  intent(in)    :: name      !< Name.
   real(c_double),    intent(in)    :: values(:) !< Values (at most 4).
   type(plot_op), allocatable       :: grown(:)  !< Room.

   if (.not. allocated(b%ops)) allocate(b%ops(16))
   if (b%n_ops >= size(b%ops, kind=int32)) then
      allocate(grown(2 * size(b%ops)))
      grown(1:b%n_ops) = b%ops(1:b%n_ops)
      if (allocated(b%ops)) deallocate(b%ops) ! its elements' components freed: nvfortran's move_alloc leaks them (#21)
      call move_alloc(grown, b%ops)
   endif
   b%n_ops = b%n_ops + 1_int32
   b%ops(b%n_ops)%op = op
   b%ops(b%n_ops)%name = name
   b%ops(b%n_ops)%values = 0.0_c_double
   b%ops(b%n_ops)%n = int(size(values), c_int)
   if (size(values) > 0) b%ops(b%n_ops)%values(1:size(values)) = values
   endsubroutine add_op

   subroutine plot_ops_commit(b, offset)
   !< A build's plot part replayed into the store (`plot_ops_commit`, offset 0, then made the one in effect: op 7), or
   !< into its scratch style (offset 10: save_style's reference).
   type(style_build), intent(in) :: b      !< Build.
   integer(c_int),    intent(in) :: offset !< 0 or 10.
   integer(int32)                :: k      !< Step.
   integer(c_int)                :: st     !< Status.
   real(c_double)                :: none(1) !< No values.

   none = 0.0_c_double
   if (associated(p_theme)) then
      do k = 1_int32, b%n_ops
         st = p_theme(b%ops(k)%op + offset, b%ops(k)%name, len(b%ops(k)%name, c_int), b%ops(k)%values, b%ops(k)%n)
      enddo
      if (offset == 0_c_int) st = p_theme(7_c_int, ' ', 0_c_int, none, 0_c_int)
   endif
   if (offset /= 0_c_int .or. .not. associated(q_theme)) return ! ImPlot's store too (each_store), not as save_style's
   do k = 1_int32, b%n_ops
      st = q_theme(b%ops(k)%op, b%ops(k)%name, len(b%ops(k)%name, c_int), b%ops(k)%values, b%ops(k)%n)
   enddo
   st = q_theme(7_c_int, ' ', 0_c_int, none, 0_c_int)
   endsubroutine plot_ops_commit

   ! ---- building a style ---------------------------------------------------------------------------------------------

   subroutine build_reset(b)
   !< A fresh build (`style_build_t{}`).
   type(style_build), intent(inout) :: b !< Build.

   b%s = fresh_style ! (not `ui_style()`: ifx 2026.2 stops with an internal error on that constructor)
   b%n_ops = 0_int32
   b%lines_set = .false.
   if (allocated(b%lines)) deallocate(b%lines)
   allocate(b%lines(0))
   b%cmap_name = ''
   b%clear = [0.10_c_float, 0.10_c_float, 0.11_c_float]
   b%base = 'dark'
   b%look = ''
   b%palette = ''
   b%palette_resolved = ''
   b%has_roles = .false.
   b%roles = theme_color()
   b%font = .false.
   b%font_name = ''
   b%font_size = 0.0_c_float
   b%title_bar = 0.0_c_float
   endsubroutine build_reset

   subroutine current_build(b)
   !< The style in effect as a build to change parts of (`current_build`).
   type(style_build), intent(inout) :: b       !< Build.
   real(c_double)                   :: none(0) !< No values.

   call build_reset(b)
   call core_style_get(b%s)
   call add_op(b, 2_c_int, '', none)
   b%clear = st_clear
   b%base = st_base
   b%look = st_look
   b%title_bar = st_title_bar
   b%palette = st_palette
   b%palette_resolved = st_palette_resolved
   b%has_roles = st_has_roles
   b%roles = st_roles
   endsubroutine current_build

   function content_scale() result(scale)
   !< The display's content scale (`st.scale`).
   real(c_float) :: scale !< Scale.

   scale = real(hub_content_scale(), c_float)
   endfunction content_scale

   function system_is_dark() result(dark)
   !< The system's dark setting: a test's, else SDL's in window mode (the Fortran loop's window, figure_hub_window's
   !< `win_system_dark`; the hub's while the C++ loop runs); unknown counts as dark.
   logical :: dark !< Dark.

   if (st_system_theme > 0_c_int) then
      dark = st_system_theme == 2_c_int
   elseif (hub_mode() == 1_c_int) then
      if (hub_loop_active()) then
         dark = win_system_dark()
      elseif (associated(q_hub_dark)) then ! the hub's C++ loop, run by a side-by-side test
         dark = q_hub_dark() /= 0_c_int
      else
         dark = .true.
      endif
   else
      dark = .true.
   endif
   endfunction system_is_dark

   function load_look(name, look, err) result(ok)
   !< A bundled look, parsed and checked (variables only).
   character(len=*),              intent(in)  :: name  !< Name.
   type(theme_def),               intent(out) :: look  !< Look.
   character(len=:), allocatable, intent(out) :: err   !< Message.
   logical                                    :: ok    !< Loaded.
   character(len=:), allocatable              :: text  !< Its source.
   character(len=:), allocatable              :: where !< Its file.
   logical                                    :: found !< Known.
   integer(c_int)                             :: k     !< Key.
   character(len=:), allocatable              :: key   !< A key.

   err = ''
   text = hub_theme_find(THEME_KIND_LOOKS, name, found)
   ok = found
   if (.not. ok) then
      err = 'unknown look "'//name//'" ('//hub_theme_names(THEME_KIND_LOOKS)//')'
      call theme_reset(look)
      return
   endif
   where = 'themes/looks/'//name//'.toml'
   ok = hub_theme_parse(text, where, look, err)
   if (.not. ok) return
   do k = 1_c_int, look%n_keys
      key = look%keys(k)%s
      if (key /= '[imgui.vars]' .and. key /= '[implot.vars]' .and. key /= '[figure.vars]') then
         err = where//': a look holds [imgui.vars], [implot.vars] and [figure.vars] only, not '//key
         ok = .false.
         return
      endif
   enddo
   endfunction load_look

   function load_palette(name, pal, err) result(ok)
   !< A bundled palette, parsed and checked (a complete [palette] table; background, lines and explicit colours only).
   character(len=*),              intent(in)  :: name  !< Name.
   type(theme_def),               intent(out) :: pal   !< Palette.
   character(len=:), allocatable, intent(out) :: err   !< Message.
   logical                                    :: ok    !< Loaded.
   character(len=:), allocatable              :: text  !< Its source.
   character(len=:), allocatable              :: where !< Its file.
   logical                                    :: found !< Known.
   integer(c_int)                             :: k     !< Key, role.
   character(len=:), allocatable              :: key   !< A key.

   err = ''
   text = hub_theme_find(THEME_KIND_PALETTES, name, found)
   ok = found
   if (.not. ok) then
      err = 'unknown palette "'//name//'" ('//hub_theme_names(THEME_KIND_PALETTES)//', auto)'
      call theme_reset(pal)
      return
   endif
   where = 'themes/palettes/'//name//'.toml'
   ok = hub_theme_parse(text, where, pal, err)
   if (.not. ok) return
   do k = 1_c_int, pal%n_keys
      key = pal%keys(k)%s
      if (key /= '[palette]' .and. key /= 'background' .and. key /= 'lines' .and. key /= '[imgui.colors]' .and. &
          key /= '[implot.colors]') then
         err = where//': a palette holds [palette], background, lines, [imgui.colors] and [implot.colors] only, not '// &
               key
         ok = .false.
         return
      endif
   enddo
   do k = 0_c_int, ROLE_COUNT - 1_c_int
      if (.not. pal%role_given(k)) then
         err = where//': [palette] misses '//trim(ROLE_NAMES(k))
         ok = .false.
         return
      endif
   enddo
   endfunction load_palette

   function palette_known(name) result(known)
   !< A bundled palette of this name exists (`palette_text(name) != nullptr`).
   character(len=*), intent(in)  :: name  !< Name.
   logical                       :: known !< Known.
   character(len=:), allocatable :: text  !< Its source.

   text = hub_theme_find(THEME_KIND_PALETTES, name, known)
   endfunction palette_known

   function palette_colors(t, where, b, err) result(ok)
   !< The colours of a palette (`t%palette`: a bundled name or "auto"; `t`'s [palette] table: roles over it, or all
   !< twelve) into `b` (`palette_colors`): Dear ImGui's derived from the roles then the palette's explicit ones;
   !< ImPlot's automatic then the palette's; the window's background and the line colours.
   type(theme_def),               intent(in)    :: t       !< Theme (its palette part).
   character(len=*),              intent(in)    :: where   !< The messages' prefix.
   type(style_build),             intent(inout) :: b       !< Build.
   character(len=:), allocatable, intent(out)   :: err     !< Message.
   logical                                      :: ok      !< Applied.
   type(theme_def)                              :: pal     !< The bundled palette.
   type(theme_color)                            :: roles(0:ROLE_COUNT - 1) !< Roles.
   type(theme_color)                            :: clear   !< The window's background.
   character(len=:), allocatable                :: name    !< The palette's name, "auto" resolved.
   character(len=:), allocatable                :: missing !< Roles missing.
   character(len=:), allocatable                :: why     !< The contrast check's message.
   logical                                      :: table   !< A [palette] table given.
   integer(c_int)                               :: r       !< Role, entry.
   integer(int32)                               :: i       !< Colour.
   real(c_double)                               :: none(0) !< No values.
   type(theme_entry)                            :: e       !< An entry.

   err = ''
   ok = .false.
   name = t%palette
   if (name == 'auto') then
      if (system_is_dark()) then
         name = st_auto_dark
         if (len(t%auto_dark) > 0) name = t%auto_dark
      else
         name = st_auto_light
         if (len(t%auto_light) > 0) name = t%auto_light
      endif
   endif
   roles = theme_color()
   if (len(name) > 0) then
      if (.not. load_palette(name, pal, err)) return
      roles = pal%roles
   else
      call theme_reset(pal)
   endif
   table = .false.
   do r = 0_c_int, ROLE_COUNT - 1_c_int
      if (.not. t%role_given(r)) cycle
      roles(r) = t%roles(r)
      table = .true.
   enddo
   if (len(name) == 0) then
      missing = ''
      do r = 0_c_int, ROLE_COUNT - 1_c_int
         if (t%role_given(r)) cycle
         if (len(missing) > 0) missing = missing//', '
         missing = missing//trim(ROLE_NAMES(r))
      enddo
      if (len(missing) > 0) then
         err = where//': [palette] misses '//missing//' (or name a palette: palette = "...")'
         return
      endif
   endif
   if (.not. hub_theme_check_contrast(roles, why)) then
      if (table .or. len(name) == 0) then
         err = where//': [palette]: '//why
      else
         err = 'palette "'//name//'": '//why
      endif
      return
   endif
   call derive_colors(roles, b%s)
   do r = 1_c_int, pal%lists(LIST_IMGUI_COLORS)%n
      e = pal%lists(LIST_IMGUI_COLORS)%e(r)
      i = color_index(e%name)
      if (i < 0_int32) then
         err = 'themes/palettes/'//name//'.toml:'//itoa(int(e%line, int32))//': unknown Dear ImGui colour "'// &
               e%name//'"'
         return
      endif
      b%s%colors(:, i) = [e%color%r, e%color%g, e%color%b, e%color%a]
   enddo
   call add_op(b, 3_c_int, '', none)
   do r = 1_c_int, pal%lists(LIST_IMPLOT_COLORS)%n
      e = pal%lists(LIST_IMPLOT_COLORS)%e(r)
      if (.not. plot_color_known(1_c_int, e%name)) then
         err = 'themes/palettes/'//name//'.toml:'//itoa(int(e%line, int32))//': unknown ImPlot colour "'//e%name//'"'
         return
      endif
      call add_op(b, 6_c_int, e%name, real([e%color%r, e%color%g, e%color%b, e%color%a], c_double))
   enddo
   if (pal%has_background) then
      clear = pal%background
   else
      clear = derived_clear(roles)
   endif
   b%clear = [clear%r, clear%g, clear%b]
   b%lines_set = .true.
   b%lines = pal%lines(1:pal%n_lines)
   b%cmap_name = 'FIGURE '//name ! as the theme of the same name names its lines (same colours)
   if (table) then
      b%palette = 'custom'
   else
      b%palette = t%palette
   endif
   b%palette_resolved = name
   b%has_roles = .true.
   b%roles = roles
   ok = .true.
   endfunction palette_colors

   function look_vars(name, s, title_bar, err, b) result(ok)
   !< The variables of a look into a fresh style (Dear ImGui's and ImPlot's defaults, then the look's), its title bar's
   !< height (`look_vars`); the plot steps appended to `b`.
   character(len=*),              intent(in)    :: name      !< Look.
   type(ui_style),                intent(inout) :: s         !< Style (fresh).
   real(c_float),                 intent(inout) :: title_bar !< Title bar [logical pixels] (0 the menu bar's).
   character(len=:), allocatable, intent(out)   :: err       !< Message.
   type(style_build),             intent(inout) :: b         !< Build (its plot steps).
   logical                                      :: ok        !< Applied.
   type(theme_def)                              :: look      !< The look.
   character(len=:), allocatable                :: where     !< Its file.
   integer(c_int)                               :: k         !< Entry.
   real(c_double)                               :: none(0)   !< No values.
   type(theme_entry)                            :: e         !< An entry.

   ok = load_look(name, look, err)
   if (.not. ok) return
   title_bar = 0.0_c_float
   if (look%title_bar_height > 0.0_c_double) title_bar = real(look%title_bar_height, c_float)
   where = 'themes/looks/'//name//'.toml'
   do k = 1_c_int, look%lists(LIST_IMGUI_VARS)%n
      e = look%lists(LIST_IMGUI_VARS)%e(k)
      if (.not. write_var(s, e)) then
         err = where//':'//itoa(int(e%line, int32))//': wrong Dear ImGui style variable "'//e%name//'"'
         ok = .false.
         return
      endif
   enddo
   call add_op(b, 4_c_int, '', none)
   do k = 1_c_int, look%lists(LIST_IMPLOT_VARS)%n
      e = look%lists(LIST_IMPLOT_VARS)%e(k)
      if (plot_var_count(1_c_int, e%name) /= int(e%count, int32)) then
         err = where//':'//itoa(int(e%line, int32))//': wrong ImPlot style variable "'//e%name//'"'
         ok = .false.
         return
      endif
      call add_op(b, 5_c_int, e%name, e%values(1:e%count))
   enddo
   endfunction look_vars

   function apply_look(name, b, err) result(ok)
   !< A look in place of the geometry of `b` (`apply_look`): every variable from the look (sizes scaled), the colours
   !< and the font sizes kept.
   character(len=*),              intent(in)    :: name      !< Look.
   type(style_build),             intent(inout) :: b         !< Build.
   character(len=:), allocatable, intent(out)   :: err       !< Message.
   logical                                      :: ok        !< Applied.
   type(ui_style)                               :: s         !< Fresh style.
   real(c_float)                                :: title_bar !< Its title bar.

   title_bar = 0.0_c_float
   ok = look_vars(name, s, title_bar, err, b)
   if (.not. ok) return
   call style_scale_all_sizes(s, content_scale())
   s%colors = b%s%colors
   s%font_size_base = b%s%font_size_base
   s%font_scale_main = b%s%font_scale_main
   s%font_scale_dpi = b%s%font_scale_dpi
   b%s = s
   b%look = name
   b%title_bar = title_bar
   endfunction apply_look

   function build_theme(t, where, cmap_name, scale, b, err) result(ok)
   !< A parsed theme built (`build_theme`): colours from its palette or base, variables from its look, then its own
   !< entries; sizes scaled by the content scale unless `scale` is false (save_style's reference).
   type(theme_def),               intent(in)    :: t       !< Theme.
   character(len=*),              intent(in)    :: where   !< The messages' prefix.
   character(len=*),              intent(in)    :: cmap_name !< ImPlot's colormap of the theme's own lines.
   logical,                       intent(in)    :: scale   !< Scale the sizes.
   type(style_build),             intent(inout) :: b       !< Build.
   character(len=:), allocatable, intent(out)   :: err     !< Message.
   logical                                      :: ok      !< Built.
   type(ui_style)                               :: s       !< A look's fresh style.
   character(len=4096)                          :: out     !< The font registry's message.
   integer(c_int)                               :: n       !< Its length.
   integer(c_int)                               :: k       !< Entry.
   integer(int32)                               :: i, m    !< Colour, values.
   real(c_double)                               :: none(0) !< No values.
   type(theme_entry)                            :: e       !< An entry.
   real(c_float)                                :: title_bar !< The look's title bar (apart from `b`, which it changes).
   logical                                      :: looked    !< The look applied.

   err = ''
   ok = .false.
   call build_reset(b)
   call add_op(b, 1_c_int, '', none)
   b%base = t%base
   if (t%base == 'light') then
      call style_colors_light(b%s)
   elseif (t%base == 'classic') then
      call style_colors_classic(b%s)
   else
      call style_colors_dark(b%s)
   endif
   b%lines_set = .true.
   if (len(t%palette) > 0 .or. t%has_palette_table) then
      if (.not. palette_colors(t, where, b, err)) return
   endif
   if (len(t%look) > 0) then
      title_bar = b%title_bar
      looked = look_vars(t%look, s, title_bar, err, b)
      b%title_bar = title_bar
      if (.not. looked) return
      s%colors = b%s%colors
      b%s = s
      b%look = t%look
   endif
   if (t%title_bar_height >= 0.0_c_double) b%title_bar = real(t%title_bar_height, c_float)
   do k = 1_c_int, t%lists(LIST_IMGUI_VARS)%n
      e = t%lists(LIST_IMGUI_VARS)%e(k)
      if (field_index(e%name) == 0_int32) then
         err = bad(e, 'unknown Dear ImGui style variable')
         return
      endif
      if (.not. write_var(b%s, e)) then
         err = bad(e, 'wrong number of values for')
         return
      endif
   enddo
   do k = 1_c_int, t%lists(LIST_IMGUI_COLORS)%n
      e = t%lists(LIST_IMGUI_COLORS)%e(k)
      i = color_index(e%name)
      if (i < 0_int32) then
         err = bad(e, 'unknown Dear ImGui colour')
         return
      endif
      b%s%colors(:, i) = [e%color%r, e%color%g, e%color%b, e%color%a]
   enddo
   do k = 1_c_int, t%lists(LIST_IMPLOT_VARS)%n
      e = t%lists(LIST_IMPLOT_VARS)%e(k)
      m = plot_var_count(1_c_int, e%name)
      if (m == 0_int32) then
         err = bad(e, 'unknown ImPlot style variable')
         return
      endif
      if (m /= int(e%count, int32)) then
         err = bad(e, 'wrong number of values for')
         return
      endif
      call add_op(b, 5_c_int, e%name, e%values(1:e%count))
   enddo
   do k = 1_c_int, t%lists(LIST_IMPLOT_COLORS)%n
      e = t%lists(LIST_IMPLOT_COLORS)%e(k)
      if (.not. plot_color_known(1_c_int, e%name)) then
         err = bad(e, 'unknown ImPlot colour')
         return
      endif
      call add_op(b, 6_c_int, e%name, real([e%color%r, e%color%g, e%color%b, e%color%a], c_double))
   enddo
   if (t%n_lines > 0_c_int) then
      b%lines = t%lines(1:t%n_lines)
      b%cmap_name = cmap_name
   endif
   if (t%has_background) b%clear = [t%background%r, t%background%g, t%background%b]
   if (len(t%font) > 0) then
      if (font_style(0_c_int, t%font, out, n) /= FIG_OK) then
         err = where//': '//out(1:min(int(n), len(out)))
         return
      endif
      b%font = .true.
      b%font_name = t%font
   endif
   b%font_size = real(t%font_size, c_float)
   if (len(t%auto_dark) > 0) then
      if (.not. palette_known(t%auto_dark)) then
         err = where//': auto_dark: unknown palette "'//t%auto_dark//'" ('//hub_theme_names(THEME_KIND_PALETTES)//')'
         return
      endif
   endif
   if (len(t%auto_light) > 0) then
      if (.not. palette_known(t%auto_light)) then
         err = where//': auto_light: unknown palette "'//t%auto_light//'" ('//hub_theme_names(THEME_KIND_PALETTES)// &
               ')'
         return
      endif
   endif
   if (scale) call style_scale_all_sizes(b%s, content_scale())
   ok = .true.
   contains
      function bad(e, what) result(msg)
      !< "where:line: what "name"".
      type(theme_entry), intent(in) :: e    !< Entry.
      character(len=*),  intent(in) :: what !< What is wrong.
      character(len=:), allocatable :: msg  !< Message.

      msg = where//':'//itoa(int(e%line, int32))//': '//what//' "'//e%name//'"'
      endfunction bad
   endfunction build_theme

   subroutine commit_style(b, t)
   !< A build made the style in effect (`commit_style`); the font sizes in effect kept unless the build sets one.
   type(style_build),         intent(inout) :: b      !< Build.
   type(theme_def), optional, intent(in)    :: t      !< The theme (its auto pair).
   type(ui_style)                           :: old    !< The style in effect.
   integer(c_int32_t), allocatable          :: keys(:) !< The line colours, packed.
   real(c_float)                            :: roles(48) !< The roles' RGBA.
   real(c_float)                            :: clear(3)  !< The window's background.
   real(c_float)                            :: title_bar !< FIGURE's title bar.
   integer(c_int)                           :: has_roles !< The roles are a palette's.
   character(len=1)                         :: out    !< The font registry's message (none).
   integer(c_int)                           :: n, st  !< Its length, status.
   integer(int32)                           :: k      !< Counter.
   logical                                  :: same   !< The line colours unchanged.

   call core_style_get(old)
   if (b%font_size > 0.0_c_float) then
      b%s%font_size_base = b%font_size
   else
      b%s%font_size_base = old%font_size_base
   endif
   b%s%font_scale_main = old%font_scale_main
   b%s%font_scale_dpi = old%font_scale_dpi
   allocate(keys(size(b%lines)))
   do k = 1_int32, size(b%lines, kind=int32)
      keys(k) = color_u32(b%lines(k))
   enddo
   call core_style_put(b%s)
   call plot_ops_commit(b, 0_c_int)
   if (b%lines_set .and. associated(q_lines)) call q_lines(b%cmap_name//c_null_char, keys, int(size(keys), c_int))
   if (b%lines_set) then
      same = size(keys) == st_n_lines
      if (same) same = all(keys == st_lines(1:st_n_lines))
      if (.not. same) then
         if (size(st_lines) < size(keys)) then
            deallocate(st_lines)
            allocate(st_lines(max(16, size(keys))))
         endif
         st_n_lines = int(size(keys), c_int)
         st_lines(1:st_n_lines) = keys
         st_lines_generation = st_lines_generation + 1_c_int
      endif
   endif
   st_clear = b%clear
   st_base = b%base
   st_look = b%look
   st_title_bar = b%title_bar
   st_palette = b%palette
   st_palette_resolved = b%palette_resolved
   st_has_roles = b%has_roles
   st_roles = b%roles
   if (present(t)) then
      if (len(t%auto_dark) > 0) st_auto_dark = t%auto_dark
      if (len(t%auto_light) > 0) st_auto_light = t%auto_light
   endif
   if (b%font) st = font_style(1_c_int, b%font_name, out, n)
   ! the hub's loop: the window's background (and the remote page's), the roles, the title bar
   clear = st_clear
   do k = 0_int32, ROLE_COUNT - 1_int32
      roles(4 * k + 1:4 * k + 4) = [st_roles(k)%r, st_roles(k)%g, st_roles(k)%b, st_roles(k)%a]
   enddo
   has_roles = merge(1_c_int, 0_c_int, st_has_roles)
   title_bar = st_title_bar
   if (associated(q_hub_state)) st = q_hub_state(1_c_int, clear, roles, has_roles, title_bar)
   call hub_style_put(st_clear, st_roles, st_has_roles, st_title_bar) ! the Fortran loop's copy
   endsubroutine commit_style

   function builtin_theme(name, t, err) result(found)
   !< A built-in theme by name, parsed (`builtin_theme`); false if unknown (err '') or wrong (err set).
   character(len=*),              intent(in)  :: name  !< Name.
   type(theme_def),               intent(out) :: t     !< Theme.
   character(len=:), allocatable, intent(out) :: err   !< Message.
   logical                                    :: found !< Found and parsed.
   integer(c_int)                             :: i     !< Theme.

   err = ''
   do i = 0_c_int, hub_theme_count(THEME_KIND_THEMES) - 1_c_int
      if (name /= hub_theme_name(THEME_KIND_THEMES, i) .or. len(name) /= len(hub_theme_name(THEME_KIND_THEMES, i))) &
         cycle
      found = hub_theme_parse(hub_theme_text(THEME_KIND_THEMES, i), 'themes/'//name//'.toml', t, err)
      return
   enddo
   call theme_reset(t)
   found = .false.
   endfunction builtin_theme

   function apply_lines(lines, b, err) result(ok)
   !< A named line palette in place of the build's line colours (`apply_lines`).
   character(len=*),              intent(in)    :: lines !< Line palette.
   type(style_build),             intent(inout) :: b     !< Build.
   character(len=:), allocatable, intent(out)   :: err   !< Message.
   logical                                      :: ok    !< Known.

   err = ''
   ok = hub_theme_line_palette(lines, b%lines)
   if (.not. ok) then
      err = 'unknown line palette "'//lines//'" (okabe-ito)'
      return
   endif
   b%lines_set = .true.
   b%cmap_name = 'FIGURE '//lines ! the palette's colours, whatever the theme
   endfunction apply_lines

   function apply_style_parts(name, look, palette, auto_dark, auto_light, lines, err) result(ok)
   !< The style by parts at once (`apply_style_parts`): a built-in theme, then a look, then a palette (a name or
   !< "auto"), then a line palette; what is not given is kept from the style in effect (or from the theme `name`).
   character(len=*),              intent(in)  :: name       !< Theme.
   character(len=*),              intent(in)  :: look       !< Look.
   character(len=*),              intent(in)  :: palette    !< Palette.
   character(len=*),              intent(in)  :: auto_dark  !< auto_dark.
   character(len=*),              intent(in)  :: auto_light !< auto_light.
   character(len=*),              intent(in)  :: lines      !< Line palette.
   character(len=:), allocatable, intent(out) :: err        !< Message.
   logical                                    :: ok         !< Applied.
   type(style_build)                          :: b          !< Build.
   type(theme_def)                            :: named      !< The theme `name`.
   type(theme_def)                            :: t          !< The palette's part.
   character(len=:), allocatable              :: pal        !< The palette applied.

   err = ''
   ok = .false.
   if (len(name) > 0) then
      if (.not. builtin_theme(name, named, err)) then
         if (len(err) == 0) err = 'unknown style "'//name//'" ('//hub_theme_names(THEME_KIND_THEMES)//')'
         return
      endif
      if (.not. build_theme(named, 'themes/'//name//'.toml', 'FIGURE '//name, .true., b, err)) return
   else
      call theme_reset(named)
      call current_build(b)
   endif
   if (len(auto_dark) > 0) then
      if (.not. palette_known(auto_dark)) then
         err = 'auto_dark: unknown palette "'//auto_dark//'" ('//hub_theme_names(THEME_KIND_PALETTES)//')'
         return
      endif
   endif
   if (len(auto_light) > 0) then
      if (.not. palette_known(auto_light)) then
         err = 'auto_light: unknown palette "'//auto_light//'" ('//hub_theme_names(THEME_KIND_PALETTES)//')'
         return
      endif
   endif
   if (len(look) > 0) then
      if (.not. apply_look(look, b, err)) return
   endif
   call theme_reset(t)
   t%auto_dark = named%auto_dark
   if (len(auto_dark) > 0) t%auto_dark = auto_dark
   t%auto_light = named%auto_light
   if (len(auto_light) > 0) t%auto_light = auto_light
   pal = '' ! a new auto pair re-applies "auto" in effect
   if (len(palette) > 0) then
      pal = palette
   elseif (len(name) == 0 .and. b%palette == 'auto' .and. (len(auto_dark) > 0 .or. len(auto_light) > 0)) then
      pal = 'auto'
   endif
   if (len(pal) > 0) then
      t%palette = pal
      if (.not. palette_colors(t, 'set_style', b, err)) return
   endif
   if (len(lines) > 0) then
      if (.not. apply_lines(lines, b, err)) return
   endif
   call commit_style(b, t)
   if (len(lines) > 0) then
      st_lines_name = lines
   elseif (len(name) > 0 .or. len(palette) > 0) then
      st_lines_name = ''
   endif
   ok = .true.
   endfunction apply_style_parts

   function apply_style(name, err) result(ok)
   !< A built-in style by name with its own line colours (`apply_style`); false if unknown (err '') or wrong.
   character(len=*),              intent(in)  :: name !< Name.
   character(len=:), allocatable, intent(out) :: err  !< Message.
   logical                                    :: ok   !< Applied.
   type(theme_def)                            :: t    !< The theme.

   ok = builtin_theme(name, t, err)
   if (.not. ok) return
   ok = apply_style_parts(name, '', '', '', '', '', err)
   endfunction apply_style

   pure function is_style_file(v) result(file)
   !< A style name or a theme file: a value with a '/' or ending in ".toml" is a file.
   character(len=*), intent(in) :: v    !< Value.
   logical                      :: file !< A file.

   file = index(v, '/') > 0
   if (.not. file .and. len(v) > 5) file = v(len(v) - 4:) == '.toml'
   endfunction is_style_file

   function apply_style_file(path, err) result(ok)
   !< A theme file read at run time, applied (`apply_style_file`).
   character(len=*),              intent(in)  :: path !< File.
   character(len=:), allocatable, intent(out) :: err  !< Message.
   logical                                    :: ok   !< Applied.
   character(len=:), allocatable              :: text !< Its bytes.
   type(theme_def)                            :: t    !< The theme.
   type(style_build)                          :: b    !< Build.
   character(len=:), allocatable              :: cmap !< ImPlot's colormap of its lines.
   character(len=9)                           :: hex  !< A colour's key.
   integer(c_int)                             :: k    !< Line.

   err = ''
   ok = read_file(path, text)
   if (.not. ok) then
      err = 'cannot read '//path
      return
   endif
   ok = hub_theme_parse(text, path, t, err)
   if (.not. ok) return
   cmap = 'FIGURE lines' ! named by the colours themselves: the same file reuses it, a changed one gets a new one
   do k = 1_c_int, t%n_lines
      write(hex, '(A,Z8.8)') ' ', color_u32(t%lines(k))
      cmap = cmap//lower(hex)
   enddo
   ok = build_theme(t, path, cmap, .true., b, err)
   if (.not. ok) return
   call commit_style(b, t)
   endfunction apply_style_file

   function read_file(path, text) result(ok)
   !< A file's bytes.
   character(len=*),              intent(in)  :: path !< File.
   character(len=:), allocatable, intent(out) :: text !< Bytes.
   logical                                    :: ok   !< Read.
   integer(int32)                             :: u, ios, n !< Unit, status, size.

   text = ''
   ok = .false.
   if (len(path) == 0) return
   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0_int32) return
   inquire(unit=u, size=n)
   if (n < 0_int32) then
      close(u)
      return
   endif
   deallocate(text)
   allocate(character(len=n) :: text)
   if (n > 0_int32) read(u, iostat=ios) text
   close(u)
   ok = ios == 0_int32
   endfunction read_file

   ! ---- the colours of a palette --------------------------------------------------------------------------------------

   function mix(a, b, t) result(c)
   !< `mix_color`: `a + (b - a) * t` per component in single precision, opaque.
   type(theme_color), intent(in) :: a !< A colour.
   type(theme_color), intent(in) :: b !< Another.
   real(c_float),     intent(in) :: t !< Fraction.
   type(theme_color)             :: c !< Mix.

   c%r = a%r + (b%r - a%r) * t
   c%g = a%g + (b%g - a%g) * t
   c%b = a%b + (b%b - a%b) * t
   c%a = 1.0_c_float
   endfunction mix

   function v4(c) result(v)
   !< A colour as Dear ImGui's ImVec4.
   type(theme_color), intent(in) :: c    !< Colour.
   real(c_float)                 :: v(4) !< RGBA.

   v = [c%r, c%g, c%b, c%a]
   endfunction v4

   function with_alpha(c, a) result(v)
   !< A colour with another alpha.
   type(theme_color), intent(in) :: c    !< Colour.
   real(c_float),     intent(in) :: a    !< Alpha.
   real(c_float)                 :: v(4) !< RGBA.

   v = [c%r, c%g, c%b, a]
   endfunction with_alpha

   function derived_clear(roles) result(c)
   !< The window's background of a palette without its own: the background darkened.
   type(theme_color), intent(in) :: roles(0:ROLE_COUNT - 1) !< Roles.
   type(theme_color)             :: c                       !< Background.
   type(theme_color)             :: black                   !< Black.

   black = theme_color(0.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float)
   c = mix(roles(ROLE_BACKGROUND), black, merge(0.25_c_float, 0.08_c_float, &
                                                hub_theme_luminance(roles(ROLE_BACKGROUND)) < 0.5_c_double))
   endfunction derived_clear

   function shade(c, tx, t) result(v)
   !< `derive_colors`' shade: toward the text colour, or away from it where the text would fall below 4.5:1.
   type(theme_color), intent(in) :: c      !< Fill.
   type(theme_color), intent(in) :: tx     !< Text.
   real(c_float),     intent(in) :: t      !< Fraction.
   real(c_float)                 :: v(4)   !< Shaded.
   type(theme_color)             :: toward !< The mix toward the text.

   toward = mix(c, tx, t)
   if (hub_theme_contrast(tx, toward) >= 4.5_c_double .or. &
       hub_theme_contrast(tx, toward) >= hub_theme_contrast(tx, c)) then
      v = v4(toward)
      return
   endif
   if (hub_theme_luminance(tx) > hub_theme_luminance(c)) then
      v = v4(mix(c, theme_color(0.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float), t))
   else
      v = v4(mix(c, theme_color(1.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float), t))
   endif
   endfunction shade

   subroutine derive_colors(roles, s)
   !< Every Dear ImGui colour from the twelve roles (`derive_colors`).
   type(theme_color), intent(in)    :: roles(0:ROLE_COUNT - 1) !< Roles.
   type(ui_style),    intent(inout) :: s                       !< Style.
   type(theme_color)                :: bg, sf, rs, bd, tx, dm, ac, sel, black !< The roles used, black.

   bg = roles(ROLE_BACKGROUND)
   sf = roles(ROLE_SURFACE)
   rs = roles(ROLE_RAISED_SURFACE)
   bd = roles(ROLE_BORDER)
   tx = roles(ROLE_TEXT)
   dm = roles(ROLE_DIMMED_TEXT)
   ac = roles(ROLE_ACCENT)
   sel = roles(ROLE_SELECTION)
   black = theme_color(0.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float)
   s%colors(:, ImGuiCol_Text) = v4(tx)
   s%colors(:, ImGuiCol_TextDisabled) = v4(dm)
   s%colors(:, ImGuiCol_WindowBg) = v4(bg)
   s%colors(:, ImGuiCol_ChildBg) = with_alpha(bg, 0.0_c_float)
   s%colors(:, ImGuiCol_PopupBg) = v4(sf)
   s%colors(:, ImGuiCol_Border) = v4(bd)
   s%colors(:, ImGuiCol_BorderShadow) = with_alpha(black, 0.0_c_float)
   s%colors(:, ImGuiCol_FrameBg) = v4(sf)
   s%colors(:, ImGuiCol_FrameBgHovered) = shade(sf, tx, 0.08_c_float)
   s%colors(:, ImGuiCol_FrameBgActive) = shade(sf, tx, 0.16_c_float)
   s%colors(:, ImGuiCol_TitleBg) = v4(bg)
   s%colors(:, ImGuiCol_TitleBgActive) = v4(sf)
   s%colors(:, ImGuiCol_TitleBgCollapsed) = v4(bg)
   s%colors(:, ImGuiCol_MenuBarBg) = v4(sf)
   s%colors(:, ImGuiCol_ScrollbarBg) = v4(bg)
   s%colors(:, ImGuiCol_ScrollbarGrab) = v4(bd)
   s%colors(:, ImGuiCol_ScrollbarGrabHovered) = v4(mix(bd, tx, 0.20_c_float))
   s%colors(:, ImGuiCol_ScrollbarGrabActive) = v4(mix(bd, tx, 0.35_c_float))
   s%colors(:, ImGuiCol_CheckMark) = v4(ac)
   s%colors(:, ImGuiCol_CheckboxSelectedBg) = v4(sf)
   s%colors(:, ImGuiCol_SliderGrab) = v4(ac)
   s%colors(:, ImGuiCol_SliderGrabActive) = v4(mix(ac, tx, 0.25_c_float))
   s%colors(:, ImGuiCol_Button) = v4(rs)
   s%colors(:, ImGuiCol_ButtonHovered) = shade(rs, tx, 0.10_c_float)
   s%colors(:, ImGuiCol_ButtonActive) = shade(rs, tx, 0.20_c_float)
   s%colors(:, ImGuiCol_Header) = v4(sel)
   s%colors(:, ImGuiCol_HeaderHovered) = shade(sel, tx, 0.08_c_float)
   s%colors(:, ImGuiCol_HeaderActive) = shade(sel, tx, 0.16_c_float)
   s%colors(:, ImGuiCol_Separator) = v4(bd)
   s%colors(:, ImGuiCol_SeparatorHovered) = with_alpha(ac, 0.78_c_float)
   s%colors(:, ImGuiCol_SeparatorActive) = v4(ac)
   s%colors(:, ImGuiCol_ResizeGrip) = with_alpha(ac, 0.20_c_float)
   s%colors(:, ImGuiCol_ResizeGripHovered) = with_alpha(ac, 0.67_c_float)
   s%colors(:, ImGuiCol_ResizeGripActive) = with_alpha(ac, 0.95_c_float)
   s%colors(:, ImGuiCol_InputTextCursor) = v4(tx)
   s%colors(:, ImGuiCol_TabHovered) = shade(sf, tx, 0.10_c_float)
   s%colors(:, ImGuiCol_Tab) = v4(sf)
   s%colors(:, ImGuiCol_TabSelected) = v4(rs)
   s%colors(:, ImGuiCol_TabSelectedOverline) = v4(ac)
   s%colors(:, ImGuiCol_TabDimmed) = v4(bg)
   s%colors(:, ImGuiCol_TabDimmedSelected) = v4(sf)
   s%colors(:, ImGuiCol_TabDimmedSelectedOverline) = v4(bd)
   s%colors(:, ImGuiCol_DockingPreview) = with_alpha(ac, 0.55_c_float)
   s%colors(:, ImGuiCol_DockingEmptyBg) = v4(derived_clear(roles))
   s%colors(:, ImGuiCol_PlotLines) = v4(dm)
   s%colors(:, ImGuiCol_PlotLinesHovered) = v4(ac)
   s%colors(:, ImGuiCol_PlotHistogram) = v4(ac)
   s%colors(:, ImGuiCol_PlotHistogramHovered) = v4(mix(ac, tx, 0.30_c_float))
   s%colors(:, ImGuiCol_TableHeaderBg) = v4(sf)
   s%colors(:, ImGuiCol_TableBorderStrong) = v4(bd)
   s%colors(:, ImGuiCol_TableBorderLight) = v4(mix(bd, bg, 0.50_c_float))
   s%colors(:, ImGuiCol_TableRowBg) = with_alpha(bg, 0.0_c_float)
   s%colors(:, ImGuiCol_TableRowBgAlt) = with_alpha(tx, 0.04_c_float)
   s%colors(:, ImGuiCol_TextLink) = v4(ac)
   s%colors(:, ImGuiCol_TextSelectedBg) = v4(sel)
   s%colors(:, ImGuiCol_TreeLines) = v4(bd)
   s%colors(:, ImGuiCol_DragDropTarget) = v4(ac)
   s%colors(:, ImGuiCol_DragDropTargetBg) = with_alpha(ac, 0.10_c_float)
   s%colors(:, ImGuiCol_UnsavedMarker) = v4(tx)
   s%colors(:, ImGuiCol_NavCursor) = v4(ac)
   s%colors(:, ImGuiCol_NavWindowingHighlight) = with_alpha(tx, 0.70_c_float)
   s%colors(:, ImGuiCol_NavWindowingDimBg) = with_alpha(black, 0.30_c_float)
   s%colors(:, ImGuiCol_ModalWindowDimBg) = with_alpha(black, 0.45_c_float)
   endsubroutine derive_colors

   subroutine roles_in_effect(roles)
   !< The roles in effect: the palette's, or read from Dear ImGui's colours (`roles_in_effect`, `infer_roles`; success,
   !< warning and error Okabe and Ito's bluish green, orange and vermilion).
   type(theme_color), intent(out) :: roles(0:ROLE_COUNT - 1) !< Roles.
   type(ui_style)                 :: s                       !< The style in effect.

   if (st_has_roles) then
      roles = st_roles
      return
   endif
   call core_style_get(s)
   roles(ROLE_BACKGROUND) = opaque(ImGuiCol_WindowBg)
   roles(ROLE_SURFACE) = opaque(ImGuiCol_FrameBg)
   roles(ROLE_RAISED_SURFACE) = opaque(ImGuiCol_Button)
   roles(ROLE_BORDER) = opaque(ImGuiCol_Border)
   roles(ROLE_TEXT) = opaque(ImGuiCol_Text)
   roles(ROLE_DIMMED_TEXT) = opaque(ImGuiCol_TextDisabled)
   roles(ROLE_ACCENT) = opaque(ImGuiCol_CheckMark)
   if (hub_theme_contrast(roles(ROLE_TEXT), roles(ROLE_ACCENT)) >= &
       hub_theme_contrast(roles(ROLE_BACKGROUND), roles(ROLE_ACCENT))) then
      roles(ROLE_TEXT_ON_ACCENT) = roles(ROLE_TEXT)
   else
      roles(ROLE_TEXT_ON_ACCENT) = roles(ROLE_BACKGROUND)
   endif
   roles(ROLE_SELECTION) = opaque(ImGuiCol_Header)
   roles(ROLE_SUCCESS) = theme_color(0.0_c_float, 158.0_c_float / 255.0_c_float, 115.0_c_float / 255.0_c_float, &
                                     1.0_c_float)
   roles(ROLE_WARNING) = theme_color(230.0_c_float / 255.0_c_float, 159.0_c_float / 255.0_c_float, 0.0_c_float, &
                                     1.0_c_float)
   roles(ROLE_ERROR) = theme_color(213.0_c_float / 255.0_c_float, 94.0_c_float / 255.0_c_float, 0.0_c_float, &
                                   1.0_c_float)
   contains
      function opaque(i) result(c)
      !< A colour of the style, opaque.
      integer(c_int), intent(in) :: i !< ImGuiCol_.
      type(theme_color)          :: c !< Colour.

      c = theme_color(s%colors(1, i), s%colors(2, i), s%colors(3, i), 1.0_c_float)
      endfunction opaque
   endsubroutine roles_in_effect

   function color_u32(c) result(u)
   !< `ImGui::ColorConvertFloat4ToU32`: each component saturated, times 255, plus 0.5, truncated; red in the low byte.
   type(theme_color), intent(in) :: c !< Colour.
   integer(c_int32_t)            :: u !< Packed.

   u = ior(ior(byte_of(c%r), ishft(byte_of(c%g), 8)), ior(ishft(byte_of(c%b), 16), ishft(byte_of(c%a), 24)))
   contains
      function byte_of(v) result(k)
      !< `IM_F32_TO_INT8_SAT`.
      real(c_float), intent(in) :: v !< Component.
      integer(c_int32_t)        :: k !< Byte.
      real(c_float)             :: w !< Saturated.

      w = v
      if (w < 0.0_c_float) w = 0.0_c_float
      if (w > 1.0_c_float) w = 1.0_c_float
      k = int(w * 255.0_c_float + 0.5_c_float, c_int32_t)
      endfunction byte_of
   endfunction color_u32

   function u32_color(u) result(c)
   !< `ImGui::ColorConvertU32ToFloat4`: each byte times 1/255.
   integer(c_int32_t), intent(in) :: u !< Packed.
   type(theme_color)              :: c !< Colour.
   real(c_float), parameter       :: SC = 1.0_c_float / 255.0_c_float !< 1/255.

   c%r = real(ibits(u, 0, 8), c_float) * SC
   c%g = real(ibits(u, 8, 8), c_float) * SC
   c%b = real(ibits(u, 16, 8), c_float) * SC
   c%a = real(ibits(u, 24, 8), c_float) * SC
   endfunction u32_color

   ! ---- save_style -----------------------------------------------------------------------------------------------------

   function theme_color_text(c) result(text)
   !< A colour as the theme format writes it: "#rrggbb", or ["#rrggbb", alpha] with the alpha exact.
   real(c_float), intent(in)     :: c(4) !< RGBA.
   character(len=:), allocatable :: text !< Text.
   character(len=7)              :: hex  !< #rrggbb.

   write(hex, '(A,3Z2.2)') '#', byte_of(c(1)), byte_of(c(2)), byte_of(c(3))
   hex = lower(hex)
   if (c(4) >= 1.0_c_float) then
      text = '"'//hex//'"'
   else
      text = '["'//hex//'", '//short_float(c(4))//']'
   endif
   contains
      function byte_of(v) result(k)
      !< `lround(min(1, max(0, v)) * 255)`.
      real(c_float), intent(in) :: v !< Component.
      integer(int32)            :: k !< Byte.
      real(c_float)             :: w !< Clamped.

      w = v
      if (.not. (0.0_c_float < w)) w = 0.0_c_float ! std::max(0.0f, v): 0 unless 0 < v
      if (.not. (w < 1.0_c_float)) w = 1.0_c_float ! std::min(1.0f, w): 1 unless w < 1
      k = nint(w * 255.0_c_float, int32)
      endfunction byte_of
   endfunction theme_color_text

   pure function lower(s) result(t)
   !< Hex digits in lower case.
   character(len=*), intent(in) :: s !< Text.
   character(len=len(s))        :: t !< Lower case.
   integer                      :: k !< Character.

   t = s
   do k = 1, len(s)
      if (t(k:k) >= 'A' .and. t(k:k) <= 'F') t(k:k) = achar(iachar(t(k:k)) + 32)
   enddo
   endfunction lower

   function save_style_file(path, err) result(ok)
   !< The style in effect written as a theme file (`save_style_file`): its look and palette (or base), background,
   !< lines, and every colour and variable that differs from what the look and the palette (or the base) give; sizes in
   !< logical pixels (the fields ScaleAllSizes changes divided by the content scale).
   character(len=*),              intent(in)  :: path   !< File.
   character(len=:), allocatable, intent(out) :: err    !< Message.
   logical                                    :: ok     !< Written.
   type(theme_def)                            :: r      !< The reference: what the look, palette and base give.
   type(style_build)                          :: ref    !< Its build.
   type(ui_style)                             :: probe  !< Every plain field 1, scaled by 2.
   type(ui_style)                             :: cur    !< The style in effect.
   character(len=:), allocatable              :: out    !< The file.
   character(len=:), allocatable              :: block  !< A section.
   character(len=:), allocatable              :: colors !< The colours' section.
   character(len=:), allocatable              :: num    !< A value.
   character(len=4096)                        :: font   !< The default font's name.
   character(len=:), allocatable              :: fname  !< It, its length.
   integer(c_int)                             :: fstatus, flen !< The registry's status, the name's length.
   character(len=NAME_MAX)                    :: name, rname !< A plot field's names.
   real(c_double)                             :: v(4), w(4) !< Its values, in effect and the reference's.
   real(c_float)                              :: a(2), b2(2), pv(2) !< A field's values.
   real(c_float)                              :: scale, k !< The content scale, a field's.
   real(c_float)                              :: c(4), rc(4) !< Colours.
   integer(c_int)                             :: n, kind, rkind, found, rfound !< Lengths, kinds, found.
   integer(int32)                             :: i, u, ios !< Field, unit, status.
   logical                                    :: custom !< A [palette] table in effect.

   err = ''
   ok = .false.
   call theme_reset(r)
   r%base = st_base
   r%look = st_look
   custom = st_palette == 'custom'
   if (custom) then
      r%has_palette_table = .true.
      r%roles = st_roles
      r%role_given = .true.
   else
      r%palette = st_palette
   endif
   if (.not. build_theme(r, path, '', .false., ref, err)) return
   do i = 1_int32, UI_STYLE_VARS
      select case (style_var_kind(i))
      case (UI_STYLE_FLOAT, UI_STYLE_VEC2)
         pv = 1.0_c_float
         call style_set_var(probe, i, pv)
      endselect
   enddo
   call style_scale_all_sizes(probe, 2.0_c_float)
   call core_style_get(cur)
   scale = content_scale()
   if (.not. (scale > 0.0_c_float)) scale = 1.0_c_float
   out = '# FIGURE theme, written by app%save_style'//LF//LF
   if (len(st_palette) == 0) out = out//'base = "'//st_base//'"'//LF
   if (len(st_look) > 0) out = out//'look = "'//st_look//'"'//LF
   if (len(st_palette) > 0 .and. .not. custom) out = out//'palette = "'//st_palette//'"'//LF
   if (st_palette == 'auto') out = out//'auto_dark = "'//st_auto_dark//'"'//LF//'auto_light = "'//st_auto_light// &
                                   '"'//LF
   fstatus = font_style(2_c_int, '', font, flen)
   fname = font(1:max(0, min(int(flen), len(font))))
   if (.not. (len(fname) == 9 .and. fname == 'plex-sans')) out = out//'font = "'//fname//'"'//LF
   if (cur%font_size_base /= DEFAULT_FONT_SIZE) out = out//'font_size = '//short_float(cur%font_size_base)//LF
   out = out//'background = '//theme_color_text([st_clear(1), st_clear(2), st_clear(3), 1.0_c_float])//LF
   if (st_n_lines > 0_c_int) then
      out = out//'lines = ['
      do i = 1_int32, st_n_lines
         if (i > 1_int32) out = out//', '
         c = v4(u32_color(st_lines(i)))
         c(4) = 1.0_c_float
         out = out//theme_color_text(c)
      enddo
      out = out//']'//LF
   endif
   if (custom) then
      out = out//LF//'[palette]'//LF
      do i = 0_int32, ROLE_COUNT - 1_int32
         out = out//trim(ROLE_NAMES(i))//' = '//theme_color_text(v4(st_roles(i)))//LF
      enddo
   endif
   ! [imgui.vars]
   block = ''
   do i = 1_int32, UI_STYLE_VARS
      k = 1.0_c_float
      if (style_var_kind(i) == UI_STYLE_FLOAT .or. style_var_kind(i) == UI_STYLE_VEC2) then
         call style_get_var(probe, i, pv)
         if (pv(1) == 2.0_c_float) k = scale
      endif
      select case (style_var_kind(i))
      case (UI_STYLE_FLOAT)
         call style_get_var(cur, i, a)
         call style_get_var(ref%s, i, b2)
         if (a(1) / k == b2(1)) cycle
         num = short_float(a(1) / k)
      case (UI_STYLE_VEC2)
         call style_get_var(cur, i, a)
         call style_get_var(ref%s, i, b2)
         if (a(1) / k == b2(1) .and. a(2) / k == b2(2)) cycle
         num = '['//short_float(a(1) / k)//', '//short_float(a(2) / k)//']'
      case (UI_STYLE_BOOL)
         call style_get_var(cur, i, a)
         call style_get_var(ref%s, i, b2)
         if ((a(1) /= 0.0_c_float) .eqv. (b2(1) /= 0.0_c_float)) cycle
         num = merge('true ', 'false', a(1) /= 0.0_c_float)
         num = trim(num)
      case default
         if (int_field(cur, i) == int_field(ref%s, i)) cycle
         num = itoa(int_field(cur, i))
      endselect
      block = block//trim(style_var_name(i))//' = '//num//LF
   enddo
   if (len(block) > 0) out = out//LF//'[imgui.vars]'//LF//block
   colors = ''
   do i = 0_int32, UI_COL_COUNT - 1_int32
      c = cur%colors(:, i)
      rc = ref%s%colors(:, i)
      if (c(1) == rc(1) .and. c(2) == rc(2) .and. c(3) == rc(3) .and. c(4) == rc(4)) cycle
      colors = colors//trim(style_color_name(i))//' = '//theme_color_text(c)//LF
   enddo
   if (len(colors) > 0) out = out//LF//'[imgui.colors]'//LF//colors
   if (associated(p_field) .and. associated(p_theme)) then ! the plots' style, against the reference's (as scratch)
      call plot_ops_commit(ref, 10_c_int)
      block = ''
      i = 0_int32
      do
         found = p_field(0_c_int, 0_c_int, int(i, c_int), name, int(NAME_MAX, c_int), v, kind)
         if (found == 0_c_int) exit
         rfound = p_field(1_c_int, 0_c_int, int(i, c_int), rname, int(NAME_MAX, c_int), w, rkind)
         if (rfound == 0_c_int) exit
         i = i + 1_int32
         if (kind == 1_c_int) then
            if (real(v(1), c_float) == real(w(1), c_float) .and. real(v(2), c_float) == real(w(2), c_float)) cycle
            num = '['//short_float(real(v(1), c_float))//', '//short_float(real(v(2), c_float))//']'
         elseif (kind == 2_c_int) then
            if ((v(1) /= 0.0_c_double) .eqv. (w(1) /= 0.0_c_double)) cycle
            num = merge('true ', 'false', v(1) /= 0.0_c_double)
            num = trim(num)
         else
            if (real(v(1), c_float) == real(w(1), c_float)) cycle
            num = short_float(real(v(1), c_float))
         endif
         block = block//c_text(name)//' = '//num//LF
      enddo
      if (len(block) > 0) out = out//LF//'[implot.vars]'//LF//block
      colors = ''
      i = 0_int32
      do
         found = p_field(0_c_int, 1_c_int, int(i, c_int), name, int(NAME_MAX, c_int), v, kind)
         if (found == 0_c_int) exit
         rfound = p_field(1_c_int, 1_c_int, int(i, c_int), rname, int(NAME_MAX, c_int), w, rkind)
         if (rfound == 0_c_int) exit
         i = i + 1_int32
         c = real(v, c_float)
         rc = real(w, c_float)
         if (c(4) == -1.0_c_float) cycle ! automatic, derived from Dear ImGui's: nothing to write
         if (c(1) == rc(1) .and. c(2) == rc(2) .and. c(3) == rc(3) .and. c(4) == rc(4)) cycle
         colors = colors//c_text(name)//' = '//theme_color_text(c)//LF
      enddo
      if (len(colors) > 0) out = out//LF//'[implot.colors]'//LF//colors
   endif
   if (st_title_bar /= ref%title_bar) out = out//LF//'[figure.vars]'//LF//'TitleBarHeight = '// &
                                             short_float(st_title_bar)//LF
   open(newunit=u, file=path, access='stream', form='unformatted', status='replace', action='write', iostat=ios)
   if (ios /= 0_int32) then
      err = 'cannot write '//path
      return
   endif
   write(u, iostat=ios) out
   if (ios == 0_int32) flush(u, iostat=ios) ! nvfortran: a close that cannot write its bytes frees its buffer twice (#21)
   if (ios /= 0_int32) then
      close(u)
      err = 'cannot write '//path
      return
   endif
   close(u, iostat=ios)
   if (ios /= 0_int32) then
      err = 'cannot write '//path
      return
   endif
   ok = .true.
   contains
      pure function c_text(s) result(t)
      !< A NUL-terminated name.
      character(len=*), intent(in)  :: s !< Name.
      character(len=:), allocatable :: t !< Up to its NUL.
      integer                       :: z !< The NUL.

      z = index(s, c_null_char)
      if (z == 0) then
         t = trim(s)
      else
         t = s(1:z - 1)
      endif
      endfunction c_text
   endfunction save_style_file
endmodule figure_style_engine
