!< figure_core_dock, implementation B of the seam: docking, side bars and saved layouts, over B's core.
module figure_core_dock
!< figure_core_dock, implementation B of the seam: docking, side bars and saved layouts, over B's core.
!<
!< szaghi/figure#15 G3 H9: the same module name and public interface as implementation A
!< (v0.9.0's src/paths/imgui/core/figure_core_dock.F90), each procedure the native layer's entry A calls (native/figure_native.cpp's
!< `fig_set_docking`, `fig_dock_*`, `fig_window_dock`, `fig_begin_side_bar`, `fig_save_layout`, `fig_load_layout`,
!< `fig_set_ini_file`) ported over implementation B's core on the seam's context (figure_core_state's `cs_ctx`), with
!< the same statuses and messages (the hub's error store, figure_hub_error): figure_ui_dock's `ui_dock_enable`,
!< `ui_fig_dock_space`, `ui_fig_dock_layout_begin`, `ui_dock_builder_*`, `ui_get_window_dock_id`,
!< `ui_is_window_docked`; figure_ui_window's `ui_begin_viewport_side_bar`; figure_ui_hash's `ui_hash_str`;
!< figure_ui_hub's `ui_fig_save_layout`, `ui_fig_load_layout`; figure_ui_settings' `ui_settings_set_file`. A layout
!< laid out again is asked of the application layer through figure_app_link (`app_link_layout_rebuild`), a layout
!< read is left pending there (`app_link_layout_set`) for figure_core_loop's `core_apply_layout`. The settings text
!< is FIGURE's own INI (K8): a layout file written by implementation A (Dear ImGui's ini) is not one for B, which
!< answers it as A answers a file without a layout (`FIG_ERR_ARGUMENT`).
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, real64
use figure_app_link, only : app_link_layout_rebuild, app_link_layout_set
use figure_cimgui_enums, only : ImGuiDir_Down, ImGuiDir_Left, ImGuiDir_Right, ImGuiDir_Up, &
                                ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoScrollbar, &
                                ImGuiWindowFlags_NoScrollWithMouse
use figure_core_state, only : cs_ctx
use figure_hub_error, only : hub_last_error_set
use figure_hub_state, only : hub_capture_on, hub_frames_at_least, hub_in_frame
use figure_status, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_ui_dock, only : ui_dock_builder_dock_window, ui_dock_builder_finish, ui_dock_builder_get_node, &
                           ui_dock_builder_split_node, ui_dock_enable, ui_fig_dock_layout_begin, ui_fig_dock_space, &
                           ui_get_window_dock_id, ui_is_window_docked
use figure_ui_hash, only : ui_hash_str
use figure_ui_hub, only : ui_fig_load_layout, ui_fig_save_layout, UI_FIG_ERR_ARGUMENT, UI_FIG_OK
use figure_ui_settings, only : ui_settings_set_file
use figure_ui_window, only : ui_begin_viewport_side_bar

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

   status = not_initialized()
   if (status /= FIG_OK) return
   call ui_dock_enable(cs_ctx, enabled)
   endfunction core_set_docking

   recursive function core_dock_id(name) result(id)
   !< The dock ID of a name (`ImHashStr` of its bytes, seed 0); 0 without a context.
   character(len=*), intent(in) :: name !< Name.
   integer(c_int)               :: id   !< Dock ID (ImGuiID's bits).

   id = 0_c_int
   if (allocated(cs_ctx)) id = int(ui_hash_str(name, 0_int32), c_int)
   endfunction core_dock_id

   recursive function core_dock_space(id, flags) result(status)
   !< The dock space `id` over the main viewport (`DockSpaceOverViewport`), its central node passing through
   !< (`ImGuiDockNodeFlags_PassthruCentralNode` added to `flags`); `FIG_ERR_STATE` outside a frame or with docking off.
   integer(c_int), intent(in) :: id     !< Dock ID.
   integer(c_int), intent(in) :: flags  !< ImGuiDockNodeFlags.
   integer(c_int)             :: status !< Status.

   status = docking_state('ig_dock_space')
   if (status /= FIG_OK) return
   call ui_fig_dock_space(cs_ctx, int(id, int32), int(flags, int32))
   endfunction core_dock_space

   recursive function core_dock_layout_begin(id, needed) result(status)
   !< A layout of the dock node `id` begun when it has none (or the application layer asks for it again:
   !< `fig_app_layout_rebuild`): the node made anew over the main viewport's work area, `needed` true; `FIG_ERR_STATE`
   !< outside a frame or with docking off. B: the application layer asked through figure_app_link.
   integer(c_int), intent(in)  :: id     !< Dock ID.
   logical,        intent(out) :: needed !< The layout is to be built now.
   integer(c_int)              :: status !< Status.

   needed = .false.
   status = docking_state('ig_dock_layout_begin')
   if (status /= FIG_OK) return
   needed = ui_fig_dock_layout_begin(cs_ctx, int(id, int32), app_link_layout_rebuild(int(id, int32)))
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
   integer(int32)              :: a, b      !< The new nodes.

   id_at_dir = 0_c_int
   id_other = 0_c_int
   if (direction < ImGuiDir_Left .or. direction > ImGuiDir_Down) then
      status = fail(FIG_ERR_ARGUMENT, 'ig_dock_split: direction must be left, right, up or down')
      return
   endif
   if (.not. (fraction > 0.0_real64 .and. fraction < 1.0_real64)) then
      status = fail(FIG_ERR_ARGUMENT, 'ig_dock_split: fraction must be in (0, 1)')
      return
   endif
   if (.not. known_node(id)) then
      status = fail(FIG_ERR_ARGUMENT, 'ig_dock_split: unknown dock node')
      return
   endif
   a = 0_int32
   b = 0_int32
   if (ui_dock_builder_split_node(cs_ctx, int(id, int32), int(direction, int32), real(fraction, c_float), a, b) &
       /= 0_int32) continue
   id_at_dir = int(a, c_int)
   id_other = int(b, c_int)
   status = FIG_OK
   endfunction core_dock_split

   recursive function core_dock_window(name, id) result(status)
   !< The window `name` docked into the node `id` of a layout being built (`DockBuilderDockWindow`);
   !< `FIG_ERR_ARGUMENT` for an unknown node.
   character(len=*), intent(in) :: name   !< Window name.
   integer(c_int),   intent(in) :: id     !< Dock node.
   integer(c_int)               :: status !< Status.

   if (.not. known_node(id)) then
      status = fail(FIG_ERR_ARGUMENT, 'ig_dock_window: unknown dock node')
      return
   endif
   call ui_dock_builder_dock_window(cs_ctx, name, int(id, int32))
   status = FIG_OK
   endfunction core_dock_window

   recursive function core_dock_layout_end(id) result(status)
   !< The layout of the node `id` finished (`DockBuilderFinish`); `FIG_ERR_ARGUMENT` for an unknown node.
   integer(c_int), intent(in) :: id     !< Dock ID.
   integer(c_int)             :: status !< Status.

   if (.not. known_node(id)) then
      status = fail(FIG_ERR_ARGUMENT, 'ig_dock_layout_end: unknown dock node')
      return
   endif
   call ui_dock_builder_finish(cs_ctx, int(id, int32))
   status = FIG_OK
   endfunction core_dock_layout_end

   recursive function core_window_dock(id, docked) result(status)
   !< The current window's dock node (`GetWindowDockID`, 0 none) and whether it is docked (`IsWindowDocked`).
   integer(c_int), intent(out) :: id     !< Dock node.
   logical,        intent(out) :: docked !< Docked.
   integer(c_int)              :: status !< Status.

   id = int(ui_get_window_dock_id(cs_ctx), c_int)
   docked = ui_is_window_docked(cs_ctx)
   status = FIG_OK
   endfunction core_window_dock

   recursive function core_begin_side_bar(name, side, extent) result(visible)
   !< A bar `name` along a side of the main viewport (`BeginViewportSideBar`; `side` 0 left, 1 right, 2 top, 3 bottom),
   !< `extent` pixels across, without scrollbar, wheel scrolling nor saved settings: true when its content is drawn;
   !< its `End` always follows.
   character(len=*), intent(in) :: name    !< Window name.
   integer(c_int),   intent(in) :: side    !< Side.
   real(real64),     intent(in) :: extent  !< Width (left, right) or height (top, bottom) [pixels].
   logical                      :: visible !< Its content is drawn.
   integer(int32)               :: dir     !< ImGuiDir.

   select case (side)
   case (0_c_int)
      dir = ImGuiDir_Left
   case (1_c_int)
      dir = ImGuiDir_Right
   case (2_c_int)
      dir = ImGuiDir_Up
   case default
      dir = ImGuiDir_Down
   endselect
   visible = ui_begin_viewport_side_bar(cs_ctx, name, dir, real(extent, c_float),                          &
                                        ior(ior(ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoScrollWithMouse), &
                                            ImGuiWindowFlags_NoSavedSettings))
   endfunction core_begin_side_bar

   recursive function core_save_layout(path, comment) result(status)
   !< The settings (`SaveIniSettingsToMemory`) written to `path` after the lines of `comment` (separated by
   !< `new_line('a')`), each led by `'; '`; `FIG_ERR_ARGUMENT` without a path, `FIG_ERR_FAILED` if it cannot be
   !< written, `FIG_ERR_STATE` before `init*`. B: FIGURE's INI (`ui_fig_save_layout`).
   character(len=*), intent(in) :: path    !< File.
   character(len=*), intent(in) :: comment !< Lines kept with it ('' none).
   integer(c_int)               :: status  !< Status.

   status = not_initialized()
   if (status /= FIG_OK) return
   if (len(path) == 0) then
      status = fail(FIG_ERR_ARGUMENT, 'save_layout: no file name')
      return
   endif
   if (ui_fig_save_layout(cs_ctx, path, comment) /= UI_FIG_OK) then
      status = fail(FIG_ERR_FAILED, 'save_layout: cannot write '//path)
      return
   endif
   status = FIG_OK
   endfunction core_save_layout

   recursive function core_load_layout(path) result(status)
   !< The settings of `path` applied before the next frame (the settings in effect cleared first,
   !< `ClearIniSettings`, `LoadIniSettingsFromMemory`), three frames asked; `FIG_ERR_ARGUMENT` without a path or for a
   !< text without a layout's section, `FIG_ERR_FAILED` if it cannot be read, `FIG_ERR_STATE` before `init*`. B: the
   !< text kept by figure_app_link for `core_apply_layout`; a layout's sections are FIGURE's INI's (`[window.`,
   !< `[dock.`).
   character(len=*), intent(in)  :: path   !< File.
   integer(c_int)                :: status !< Status.
   character(len=:), allocatable :: text   !< The layout.
   integer(int32)                :: s      !< B's status.

   status = not_initialized()
   if (status /= FIG_OK) return
   if (len(path) == 0) then
      status = fail(FIG_ERR_ARGUMENT, 'load_layout: no file name')
      return
   endif
   s = ui_fig_load_layout(path, text)
   if (s == UI_FIG_ERR_ARGUMENT) then
      status = fail(FIG_ERR_ARGUMENT, 'load_layout: '//path//" is not a layout of FIGURE's INI (no [window.] or "// &
                    '[dock.] section; the layouts of FIGURE 0.8 and earlier are not read)')
      return
   elseif (s /= UI_FIG_OK) then
      status = fail(FIG_ERR_FAILED, 'load_layout: cannot read '//path)
      return
   endif
   call app_link_layout_set(text)
   call hub_frames_at_least(3_c_int)
   status = FIG_OK
   endfunction core_load_layout

   recursive function core_set_ini_file(path) result(status)
   !< The settings file of the session (io.IniFilename; '' none, and none while capturing); `FIG_ERR_STATE` before
   !< `init*` or after the first frame.
   character(len=*), intent(in) :: path   !< File.
   integer(c_int)               :: status !< Status.

   status = not_initialized()
   if (status /= FIG_OK) return
   if (cs_ctx%frame_count > 0_int32) then
      status = fail(FIG_ERR_STATE, 'the ini file must be set before the first frame')
      return
   endif
   ! while capturing, nothing of the user's is read or written: the recordings do not depend on earlier runs
   if (len(path) == 0 .or. hub_capture_on()) then
      call ui_settings_set_file(cs_ctx, '')
   else
      call ui_settings_set_file(cs_ctx, path)
   endif
   endfunction core_set_ini_file

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   recursive function fail(code, msg) result(status)
   !< The native layer's `fail`: `msg` the calling thread's last error, `code` returned.
   integer(c_int),   intent(in) :: code   !< Status.
   character(len=*), intent(in) :: msg    !< Message.
   integer(c_int)               :: status !< `code`.

   call hub_last_error_set(msg)
   status = code
   endfunction fail

   recursive function not_initialized() result(status)
   !< `FIG_ERR_STATE` ("figure is not initialized") without the seam's context, else `FIG_OK`.
   integer(c_int) :: status !< Status.

   status = FIG_OK
   if (.not. allocated(cs_ctx)) status = fail(FIG_ERR_STATE, 'figure is not initialized')
   endfunction not_initialized

   recursive function docking_state(entry) result(status)
   !< `FIG_ERR_STATE` outside a frame or with docking off (`entry` names the caller in the message), else `FIG_OK`.
   character(len=*), intent(in) :: entry  !< The public name.
   integer(c_int)               :: status !< Status.

   status = FIG_OK
   if (.not. allocated(cs_ctx)) then
      status = fail(FIG_ERR_STATE, entry//': no frame is open')
   elseif (.not. hub_in_frame()) then
      status = fail(FIG_ERR_STATE, entry//': no frame is open')
   elseif (.not. cs_ctx%config_docking_enable) then
      status = fail(FIG_ERR_STATE, entry//': docking is off (app%set_docking)')
   endif
   endfunction docking_state

   recursive function known_node(id) result(yes)
   !< `DockBuilderGetNode(id) != NULL`.
   integer(c_int), intent(in) :: id  !< Node ID.
   logical                    :: yes !< Known.

   yes = .false.
   if (allocated(cs_ctx)) yes = ui_dock_builder_get_node(cs_ctx, int(id, int32)) /= 0_int32
   endfunction known_node
endmodule figure_core_dock
