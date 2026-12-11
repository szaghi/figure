!< figure_core_dock, the core's docking, side bars and saved layouts, as the library's layers ask them of the core.
module figure_core_dock
!< figure_core_dock, the core's docking, side bars and saved layouts, as the library's layers ask them of the core.
!<
!< szaghi/figure#15 G3 H2, implementation A (over Dear ImGui, through the native layer's entries of
!< native/figure_native.cpp, with no behaviour of its own): what src/lib's figure_app, figure_dock and figure_imgui ask
!< of the core for docking and the display's side bars. Docking switched on or off (`core_set_docking`: io.ConfigFlags'
!< `DockingEnable`, `fig_set_docking`), a dock ID of a name (`core_dock_id`: `ImHashStr`), the dock space over the main
!< viewport with its passthru central node (`core_dock_space`), a layout of dock nodes built once or again when the
!< application layer asks for it (`core_dock_layout_begin`, `core_dock_split`, `core_dock_window`,
!< `core_dock_layout_end`: the dock builder), the current window's dock node (`core_window_dock`), a bar along a side of
!< the display (`core_begin_side_bar`: `BeginViewportSideBar`), and the settings text: a layout written with the
!< program's comment lines first, read back before the next frame after a check that it holds a layout
!< (`core_save_layout`, `core_load_layout`), the settings file of the session (`core_set_ini_file`). Statuses are the
!< native layer's (`FIG_OK`, `FIG_ERR_*` of figure_c_native), its message set where it fails; IDs are `ImGuiID`'s bits
!< in an `integer(c_int)`. Kept beside figure_core (one module per subject, as figure_core_scope): implementation B of
!< the core provides the same names when the Fortran path moves to it (B's procedures: figure_ui_dock's
!< `ui_dock_enable`, `ui_fig_dock_space`, `ui_fig_dock_layout_begin`, `ui_dock_builder_split_node`,
!< `ui_dock_builder_dock_window`, `ui_dock_builder_finish`, `ui_get_window_dock_id`, `ui_is_window_docked`;
!< figure_ui_window's `ui_begin_viewport_side_bar`; figure_ui_hash's string hash; figure_ui_hub's `ui_fig_save_layout`,
!< `ui_fig_load_layout`; figure_ui_settings' `ui_settings_set_file`).
use, intrinsic :: iso_c_binding, only : c_double, c_int
use, intrinsic :: iso_fortran_env, only : real64
use figure_c_native, only : fig_begin_side_bar, fig_dock_id, fig_dock_layout_begin, fig_dock_layout_end, fig_dock_space, &
                            fig_dock_split, fig_dock_window, fig_load_layout, fig_save_layout, fig_set_docking,         &
                            fig_set_ini_file, fig_window_dock

implicit none
private
public :: core_set_docking, core_dock_id, core_dock_space, core_dock_layout_begin, core_dock_split, core_dock_window
public :: core_dock_layout_end, core_window_dock, core_begin_side_bar, core_save_layout, core_load_layout
public :: core_set_ini_file

contains
   recursive function core_set_docking(enabled) result(status)
   !< Docking on or off (io.ConfigFlags' `DockingEnable`); `FIG_ERR_STATE` before `init*`.
   logical, intent(in) :: enabled !< Docking on.
   integer(c_int)      :: status  !< Status.

   status = fig_set_docking(merge(1_c_int, 0_c_int, enabled))
   endfunction core_set_docking

   recursive function core_dock_id(name) result(id)
   !< The dock ID of a name (`ImHashStr` of its bytes, seed 0); 0 without a context.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: id   !< Dock ID (ImGuiID's bits).

   id = fig_dock_id(name, len(name, c_int))
   endfunction core_dock_id

   recursive function core_dock_space(id, flags) result(status)
   !< The dock space `id` over the main viewport (`DockSpaceOverViewport`), its central node passing through
   !< (`ImGuiDockNodeFlags_PassthruCentralNode` added to `flags`); `FIG_ERR_STATE` outside a frame or with docking off.
   integer(c_int), intent(in) :: id     !< Dock ID.
   integer(c_int), intent(in) :: flags  !< ImGuiDockNodeFlags.
   integer(c_int)             :: status !< Status.

   status = fig_dock_space(id, flags)
   endfunction core_dock_space

   recursive function core_dock_layout_begin(id, needed) result(status)
   !< A layout of the dock node `id` begun when it has none (or the application layer asks for it again:
   !< `fig_app_layout_rebuild`): the node made anew over the main viewport's work area, `needed` true; `FIG_ERR_STATE`
   !< outside a frame or with docking off.
   integer(c_int), intent(in)  :: id     !< Dock ID.
   logical,        intent(out) :: needed !< The layout is to be built now.
   integer(c_int)              :: status !< Status.
   integer(c_int)              :: n      !< 1: needed.

   n = 0_c_int
   status = fig_dock_layout_begin(id, n)
   needed = n == 1_c_int
   endfunction core_dock_layout_begin

   recursive function core_dock_split(id, direction, fraction, id_at_dir, id_other) result(status)
   !< The dock node `id` split in two (`DockBuilderSplitNode`): `id_at_dir` takes `fraction` of it on the side
   !< `direction` (ImGuiDir, left to down), `id_other` the rest; `FIG_ERR_ARGUMENT` for a direction, a fraction outside
   !< (0, 1) or an unknown node.
   integer(c_int), intent(in)  :: id        !< Node to split.
   integer(c_int), intent(in)  :: direction !< ImGuiDir.
   real(real64),   intent(in)  :: fraction  !< Part at `direction`.
   integer(c_int), intent(out) :: id_at_dir !< The new node at `direction`.
   integer(c_int), intent(out) :: id_other  !< The new node on the other side.
   integer(c_int)              :: status    !< Status.

   id_at_dir = 0_c_int
   id_other = 0_c_int
   status = fig_dock_split(id, direction, real(fraction, c_double), id_at_dir, id_other)
   endfunction core_dock_split

   recursive function core_dock_window(name, id) result(status)
   !< The window `name` docked into the node `id` of a layout being built (`DockBuilderDockWindow`);
   !< `FIG_ERR_ARGUMENT` for an unknown node.
   character(len=*), intent(in) :: name   !< Window name.
   integer(c_int),   intent(in) :: id     !< Dock node.
   integer(c_int)               :: status !< Status.

   status = fig_dock_window(name, len(name, c_int), id)
   endfunction core_dock_window

   recursive function core_dock_layout_end(id) result(status)
   !< The layout of the node `id` finished (`DockBuilderFinish`); `FIG_ERR_ARGUMENT` for an unknown node.
   integer(c_int), intent(in) :: id     !< Dock ID.
   integer(c_int)             :: status !< Status.

   status = fig_dock_layout_end(id)
   endfunction core_dock_layout_end

   recursive function core_window_dock(id, docked) result(status)
   !< The current window's dock node (`GetWindowDockID`, 0 none) and whether it is docked (`IsWindowDocked`).
   integer(c_int), intent(out) :: id     !< Dock node.
   logical,        intent(out) :: docked !< Docked.
   integer(c_int)              :: status !< Status.
   integer(c_int)              :: d      !< 1: docked.

   id = 0_c_int
   d = 0_c_int
   status = fig_window_dock(id, d)
   docked = d == 1_c_int
   endfunction core_window_dock

   recursive function core_begin_side_bar(name, side, extent) result(visible)
   !< A bar `name` along a side of the main viewport (`BeginViewportSideBar`; `side` 0 left, 1 right, 2 top, 3 bottom),
   !< `extent` pixels across, without scrollbar, wheel scrolling nor saved settings: true when its content is drawn;
   !< its `End` always follows.
   character(len=*), intent(in) :: name    !< Window name.
   integer(c_int),   intent(in) :: side    !< Side.
   real(real64),     intent(in) :: extent  !< Width (left, right) or height (top, bottom) [pixels].
   logical                      :: visible !< Its content is drawn.

   visible = fig_begin_side_bar(name, len(name, c_int), side, real(extent, c_double)) == 1_c_int
   endfunction core_begin_side_bar

   recursive function core_save_layout(path, comment) result(status)
   !< The settings (`SaveIniSettingsToMemory`) written to `path` after the lines of `comment` (separated by
   !< `new_line('a')`), each led by `'; '`; `FIG_ERR_ARGUMENT` without a path, `FIG_ERR_FAILED` if it cannot be
   !< written, `FIG_ERR_STATE` before `init*`.
   character(len=*), intent(in) :: path    !< File.
   character(len=*), intent(in) :: comment !< Lines kept with it ('' none).
   integer(c_int)               :: status  !< Status.

   status = fig_save_layout(path, len(path, c_int), comment, len(comment, c_int))
   endfunction core_save_layout

   recursive function core_load_layout(path) result(status)
   !< The settings of `path` applied before the next frame (the settings in effect cleared first,
   !< `ClearIniSettings`, `LoadIniSettingsFromMemory`), three frames asked; `FIG_ERR_ARGUMENT` without a path or for a
   !< text without a layout's section, `FIG_ERR_FAILED` if it cannot be read, `FIG_ERR_STATE` before `init*`.
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.

   status = fig_load_layout(path, len(path, c_int))
   endfunction core_load_layout

   recursive function core_set_ini_file(path) result(status)
   !< The settings file of the session (io.IniFilename; '' none, and none while capturing); `FIG_ERR_STATE` before
   !< `init*` or after the first frame.
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.

   status = fig_set_ini_file(path, len(path, c_int))
   endfunction core_set_ini_file
endmodule figure_core_dock
