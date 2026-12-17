!< figure_ui_window, the core's windows and frame: Begin/End, child windows, sizes, scrolling, resizing, moving, settings.
module figure_ui_window
!< figure_ui_window, the core's windows and frame: Begin/End, child windows, sizes, scrolling, resizing, moving, settings.
!<
!< szaghi/figure#15 P17-P18, Implementation B of the core, over figure_ui_context. Dear ImGui 1.93's window logic
!< (imgui.cpp `Begin`, `End`, `BeginChildEx`, `EndChild`, `UpdateWindowManualResize`, `CalcWindowAutoFitSize`,
!< `CalcWindowSizeAfterConstraint`, `ClampWindowPos`, `CalcNextScrollFromScrollTargetAndClamp`, `Scrollbar`,
!< `ScrollbarEx`, the title bar's collapse and close buttons; and the frame: `NewFrame`, `EndFrame`,
!< `UpdateHoveredWindowAndCaptureFlags`, `FindHoveredWindowEx`, `UpdateMouseMovingWindowNewFrame`/`EndFrame`,
!< `UpdateMouseWheel`, the display order's sort) with its arithmetic in `real(c_float)` in the same order, so that a
!< window's position, size, contents size, scroll, rectangles and its items' rectangles equal Dear ImGui's bit for bit.
!<
!< Each window draws into its draw list (figure_ui_drawlist), set up at its first Begin of a frame as Dear ImGui's
!< (reset, pixel density, the atlas' texture, the host's clip rectangle), and its decorations are drawn as Dear ImGui
!< 1.93 draws them, with figure_ui_render's helpers (`RenderWindowDecorations`: a collapsed window's title bar, the
!< background with `SetNextWindowBgAlpha`'s alpha, the title bar, the menu bar's background and its line, the
!< scrollbars' frames and grabs (`ScrollbarEx`), the resize grips in their hovered and held colours,
!< `RenderWindowOuterBorders`: the border, the border being resized, the line under the title bar;
!< `RenderWindowTitleBarContents`: the collapse button's arrow, the close button's cross, their hovered and held
!< backgrounds, the title aligned and clipped); a child window's decorations go into its parent's list when the
!< previous child does not overlap it, as Dear ImGui's. The docking is not drawn; the keyboard navigation of a frame
!< (`NavUpdate`, `NavEndFrame`, Ctrl+Tab's window list) is figure_ui_nav_update's, a submodule of this module (P23).
!<
!< - The frame: `ui_new_frame(ctx, dt, want_text_input)` (the input's frame step, the font atlas' frame and the lists'
!<   shared data, hovered and active IDs' bookkeeping, the hovered window, the window being moved, the wheel, the
!<   implicit "Debug##Default" window begun) and
!<   `ui_end_frame(ctx)` (the fallback window ended, a click focusing and starting to move a window, the display order
!<   sorted with children after their parents, the input's end of frame).
!< - The windows: `ui_begin(ctx, name, flags, p_open)` / `ui_end(ctx)`, `ui_begin_child` (`BeginChild(str_id, ...)`),
!<   `ui_begin_child_id` (`BeginChild(ImGuiID, ...)`) / `ui_end_child`, `ui_set_next_window_pos` (condition, pivot),
!<   `_size`, `_size_constraints`, `_content_size`, `_collapsed`, `_focus`, `_bg_alpha`, `_scroll`, `ui_set_window_pos`,
!<   `ui_set_window_size`, `ui_set_window_collapsed` (by handle), `ui_push_clip_rect`/`ui_pop_clip_rect`.
!< - The main viewport's work area and its side bars: the work area (`ctx%work_pos`, `ctx%work_size`, Dear ImGui's
!<   `WorkPos`, `WorkSize`) is locked at `ui_new_frame` to the insets the side bars reported during the last frame
!<   (`WorkInsetMin/Max` from `BuildWorkInsetMin/Max`, `UpdateWorkRect`); windows are clamped to it and their
!<   auto-fit sizes bounded by it, popups to the whole viewport. `ui_begin_viewport_side_bar` (`BeginViewportSideBar`:
!<   a window along an edge of what the bars begun before it leave, `ui_end` follows), `ui_begin_main_menu_bar` /
!<   `ui_end_main_menu_bar` (`BeginMainMenuBar`, `EndMainMenuBar`), `ui_begin_menu_bar` / `ui_end_menu_bar`
!<   (`BeginMenuBar`, `EndMenuBar`: the bar's horizontal layout on the menu layer, appended to across Begins).
!< - Popups (P19, P22; opened and begun by figure_ui_popup): a window of the `Popup` flag pushed on the begin popup
!<   stack, appearing when its popup ID changes (recycled windows), hidden a frame while its size is measured (an
!<   auto-resized one's sizes reset), latched where it opened, then placed by `FindBestWindowPosForPopup`
!<   (`ui_find_best_window_pos_for_popup_ex`: the `ImGuiPopupPositionPolicy` `Default`, `ComboBox`, `Tooltip`, within
!<   `ui_get_popup_allowed_extent_rect`; a child menu beside its parent or below its parent's menu bar, a tooltip off
!<   the mouse); a click outside the
!<   open popups closes them, a right click those over the hovered window; `ui_calc_window_next_auto_fit_size`
!<   (`CalcWindowNextAutoFitSize`) for the combos.
!< - Tooltips (P22): `ui_begin_tooltip`, `ui_begin_item_tooltip`, `ui_begin_tooltip_ex` (`##Tooltip_%02d`, a drag and
!<   drop's `##Tooltip_DragDrop_%02d`; `UI_TOOLTIP_OVERRIDE_PREVIOUS` hides the tooltip begun before), `ui_set_tooltip`,
!<   `ui_set_item_tooltip`, `ui_begin_tooltip_hidden`, `ui_end_tooltip`; a tooltip begun in a disabled block re-enables
!<   its items (`BeginDisabledOverrideReenable`); the frame's hover delays, the dim's ratio behind a modal, the drag and
!<   drop's per-frame state, the elapsing of its payload and the `...` preview of a source no longer submitted; the
!<   menus' columns (`ImGuiMenuColumns`: `ui_menu_columns_update`, `ui_menu_columns_decl`) and depth.
!< - Settings (K8): the windows' positions, sizes and collapsed states kept in memory as Dear ImGui's `[Window]`
!<   entries, applied to a window when it is created (`ApplyWindowSettings`) and to the windows that exist when
!<   entries are read (`ui_settings_apply_all`), and written to / read from text in Dear ImGui's ini format
!<   (`ui_settings_save`, `ui_settings_load`, the side-by-side form). The entries keep `real(c_float)` values:
!<   Dear ImGui's text stores 16-bit integers (`ImVec2ih`), FIGURE's own INI the windows' values to the bit;
!<   figure_ui_settings reads and writes FIGURE's INI through FiNeR, with `ui_settings_gather` (the windows' values
!<   into the entries), `ui_settings_open` (an entry read) and `ui_settings_apply_all`. A change marks the settings
!<   dirty (`MarkIniSettingsDirty`); `io.IniSavingRate` seconds later the frame saves them through
!<   `ctx%settings_save_hook` when a settings file is set (figure_ui_settings' `ui_settings_set_file`, Dear ImGui's
!<   `io.IniFilename`), otherwise it sets `want_save_ini` (`io.WantSaveIniSettings`), as Dear ImGui's `UpdateSettings`.
!< - Error recovery (`io.ConfigErrorRecovery`, `ctx%config_error_recovery`): `Begin` and `NewFrame` keep the stacks'
!<   sizes (figure_ui_stack's `ui_error_recovery_store_*`), `End` repairs what its window left open
!<   (`ErrorRecoveryTryToRecoverWindowState`) and `EndFrame` first ends the windows left open, then repairs the fallback
!<   window's (`ErrorRecoveryTryToRecoverState`), each repair counted in `ctx%error_count`.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t, c_long_long
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure_cimgui_enums, only : ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoMove,     &
                                ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoScrollWithMouse,                    &
                                ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_AlwaysAutoResize,                      &
                                ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoMouseInputs,                    &
                                ImGuiWindowFlags_MenuBar, ImGuiWindowFlags_HorizontalScrollbar,                      &
                                ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoBringToFrontOnFocus,         &
                                ImGuiWindowFlags_AlwaysVerticalScrollbar, ImGuiWindowFlags_AlwaysHorizontalScrollbar, &
                                ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_NoInputs, ImGuiWindowFlags_ChildWindow, &
                                ImGuiWindowFlags_Tooltip, ImGuiWindowFlags_Popup, ImGuiWindowFlags_Modal,            &
                                ImGuiWindowFlags_ChildMenu, ImGuiChildFlags_Borders,                                 &
                                ImGuiChildFlags_AlwaysUseWindowPadding, ImGuiChildFlags_ResizeX,                     &
                                ImGuiChildFlags_ResizeY, ImGuiChildFlags_AutoResizeX, ImGuiChildFlags_AutoResizeY,   &
                                ImGuiChildFlags_AlwaysAutoResize, ImGuiChildFlags_FrameStyle,                        &
                                ImGuiChildFlags_NavFlattened, ImGuiCond_Always, ImGuiCond_Once,                      &
                                ImGuiCond_FirstUseEver, ImGuiCond_Appearing, ImGuiItemFlags_NoNav,                   &
                                ImGuiItemFlags_NoNavDefaultFocus, ImGuiMouseCursor_Arrow, ImGuiMouseCursor_ResizeNESW, &
                                ImGuiMouseCursor_ResizeNWSE, ImGuiMouseCursor_ResizeEW, ImGuiMouseCursor_ResizeNS,   &
                                ImGuiDir_Left, ImGuiDir_Right, ImGuiDir_None
use figure_cimgui_enums, only : ImGuiWindowFlags_NoBackground, ImGuiCol_WindowBg, ImGuiCol_ChildBg, ImGuiCol_PopupBg, &
                                ImGuiCol_TitleBg, ImGuiCol_TitleBgActive, ImGuiCol_TitleBgCollapsed,                 &
                                ImGuiCol_MenuBarBg, ImGuiCol_Border, ImGuiCol_ScrollbarBg, ImGuiCol_ScrollbarGrab,   &
                                ImGuiCol_ScrollbarGrabHovered, ImGuiCol_ScrollbarGrabActive, ImGuiCol_ResizeGrip,    &
                                ImGuiCol_ResizeGripHovered, ImGuiCol_ResizeGripActive, ImGuiCol_SeparatorHovered,    &
                                ImGuiCol_SeparatorActive, ImGuiCol_Button, ImGuiCol_ButtonHovered,                   &
                                ImGuiCol_ButtonActive, ImGuiCol_Text, ImGuiDir_Down, ImDrawFlags_RoundAll,           &
                                ImDrawFlags_RoundBottom, ImDrawFlags_RoundTop, ImDrawFlags_StrokeCenterBiased
use figure_cimgui_core_enums, only : ImGuiButtonFlags_FlattenChildren, ImGuiButtonFlags_NoNavFocus, &
                                     ImGuiItemFlags_NoFocus, ImGuiItemFlags_Default_
use figure_ui_atlas, only : atlas_new_frame
use figure_ui_drawlist, only : ui_dl_channels_split, ui_dl_channels_set_current ! P24: a dock node's host
use figure_ui_drawlist, only : ui_dl_add_triangle_filled ! P24: a hidden tab bar's triangle
use figure_ui_dock_data, only : UI_DNF_HIDDEN_TAB_BAR, UI_DNF_NO_TAB_BAR ! P24
use figure_cimgui_enums, only : ImGuiCol_ButtonActive, ImGuiCol_ButtonHovered, ImGuiCol_Button ! P24
use figure_ui_drawlist, only : ui_dl_reset, ui_dl_set_pixel_density, ui_dl_push_texture, ui_dl_push_clip_rect,       &
                               ui_dl_pop_clip_rect, ui_dl_add_rect_filled, ui_dl_add_rect, ui_dl_add_line,          &
                               ui_dl_add_line_h, ui_dl_path_line_to, ui_dl_path_arc_to, ui_dl_path_arc_to_fast,     &
                               ui_dl_path_fill_convex, ui_dl_path_stroke
use figure_ui_render, only : ui_color_u32, ui_render_frame, ui_render_arrow, ui_render_nav_cursor,                 &
                             ui_render_text_clipped, ui_calc_rounding_flags_for_rect_in_rect, ui_setup_draw_shared, &
                             UI_NAV_CURSOR_COMPACT
use figure_ui_context
use figure_ui_hash, only : ui_hash_str, ui_id_hex8
use figure_ui_idstack, only : ids_get_int, ids_get_str, ids_pop, ids_push_str, ids_reset
use figure_ui_io, only : io_end_frame, io_mouse_pos_valid, io_new_frame, IO_MOUSE_BUTTONS
use figure_ui_layout, only : ui_begin_group, ui_end_group, ui_align_text_to_frame_padding, ui_get_frame_height, &
                             ui_text_item, UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT
use figure_ui_table_core, only : ui_table_settings_write, ui_table_settings_read_open, ui_table_settings_read_line, &
                                 ui_table_settings_apply_all
use figure_ui_stack, only : ui_error_log, ui_error_recovery_store_begin, ui_error_recovery_store_state, &
                            ui_error_recovery_window_state, &
                            UI_SS_WINDOWS
use figure_cimgui_enums, only : ImGuiDir_None, ImGuiDir_Left, ImGuiDir_Right, ImGuiDir_Up, ImGuiPopupFlags_AnyPopupLevel
use figure_cimgui_enums, only : ImGuiCol_ModalWindowDimBg, ImGuiDragDropFlags_PayloadAutoExpire,                  &
                                ImGuiDragDropFlags_SourceNoPreviewTooltip, ImGuiHoveredFlags_ForTooltip,           &
                                ImGuiItemFlags_Disabled
use figure_ui_render, only : ui_color_convert_u32
use figure_ui_keys, only : ui_shortcut
use figure_cimgui_enums, only : ImGuiKey_Escape, ImGuiInputFlags_RouteGlobal

implicit none
private
public :: ui_new_frame, ui_end_frame
public :: ui_begin, ui_end, ui_begin_child, ui_begin_child_id, ui_end_child
public :: ui_begin_child_ex
public :: ui_set_next_window_pos, ui_set_next_window_size, ui_set_next_window_size_constraints
public :: ui_set_next_window_content_size, ui_set_next_window_collapsed, ui_set_next_window_focus
public :: ui_set_next_window_bg_alpha, ui_set_next_window_scroll
public :: ui_set_window_pos, ui_set_window_size, ui_set_window_collapsed, ui_push_clip_rect, ui_pop_clip_rect
public :: ui_calc_next_scroll, ui_window_scrollbar_rect, ui_scrollbar_ex
public :: ui_settings_save, ui_settings_load, ui_settings_gather, ui_settings_open, ui_settings_apply_all
public :: ui_find_best_window_pos_for_popup_ex, ui_get_popup_allowed_extent_rect, ui_calc_window_next_auto_fit_size
public :: UI_POPUP_POLICY_DEFAULT, UI_POPUP_POLICY_COMBO_BOX, UI_POPUP_POLICY_TOOLTIP
public :: ui_begin_viewport_side_bar, ui_begin_main_menu_bar, ui_end_main_menu_bar, ui_begin_menu_bar, ui_end_menu_bar
public :: ui_begin_tooltip, ui_begin_item_tooltip, ui_begin_tooltip_ex, ui_begin_tooltip_hidden, ui_end_tooltip
public :: ui_set_tooltip, ui_set_item_tooltip, ui_is_window_in_begin_stack, ui_set_window_hidden_and_skip_items
public :: ui_menu_columns_update, ui_menu_columns_decl, set_next_window_child_flags
public :: ui_find_window_settings, ui_create_window_settings, ui_render_window_outer_borders ! P24 (figure_ui_dock)
public :: UI_TOOLTIP_OVERRIDE_PREVIOUS

real(c_float), parameter :: RESIZE_FEEDBACK_TIMER = 0.04_c_float !< WINDOWS_RESIZE_FROM_EDGES_FEEDBACK_TIMER.
real(c_float), parameter :: WHEEL_LOCK_TIMER = 0.70_c_float      !< WINDOWS_MOUSE_WHEEL_SCROLL_LOCK_TIMER.
real(c_float), parameter :: HARD_MIN_SIZE = 4.0_c_float          !< IMGUI_WINDOW_HARD_MIN_SIZE.
integer(int32), parameter :: BG_CLICK_MOVE = 1_int32             !< ImGuiWindowBgClickFlags_Move.
integer(int32), parameter :: CONDS_ONCE = ior(ior(ImGuiCond_Once, ImGuiCond_FirstUseEver), & !< Once, FirstUseEver, Appearing.
                                               ImGuiCond_Appearing)
integer(int32), parameter :: SETTINGS_FIRST = 8_int32           !< Settings entries of the first allocation.
integer(int32), parameter :: NAME_LEN = 256_int32               !< Longest settings name kept.
integer(int32), parameter :: UI_POPUP_POLICY_DEFAULT = 0_int32   !< ImGuiPopupPositionPolicy_Default.
integer(int32), parameter :: UI_POPUP_POLICY_COMBO_BOX = 1_int32 !< ImGuiPopupPositionPolicy_ComboBox.
integer(int32), parameter :: UI_POPUP_POLICY_TOOLTIP = 2_int32   !< ImGuiPopupPositionPolicy_Tooltip.
integer(int32), parameter :: UI_TOOLTIP_OVERRIDE_PREVIOUS = 2_int32 !< ImGuiTooltipFlags_OverridePrevious.
real(c_float),  parameter :: TOOLTIP_OFFSET_MOUSE(2) = [16.0_c_float, 10.0_c_float] !< TOOLTIP_DEFAULT_OFFSET_MOUSE.
real(c_float),  parameter :: TOOLTIP_OFFSET_TOUCH(2) = [0.0_c_float, -20.0_c_float] !< TOOLTIP_DEFAULT_OFFSET_TOUCH.
real(c_float),  parameter :: TOOLTIP_PIVOT_TOUCH(2) = [0.5_c_float, 1.0_c_float]    !< TOOLTIP_DEFAULT_PIVOT_TOUCH.
integer(int32), parameter :: MOUSE_SOURCE_TOUCH = 1_int32        !< ImGuiMouseSource_TouchScreen.

interface
   module subroutine ui_nav_update(ctx)
   !< `NavUpdate()`, called by `NewFrame` (figure_ui_nav, a submodule of this module: P23's keyboard navigation).
   type(ui_context), intent(inout) :: ctx !< Context.
   endsubroutine ui_nav_update

   module subroutine ui_nav_end_frame(ctx)
   !< `NavEndFrame()`, called by `EndFrame` (figure_ui_nav: Ctrl+Tab's window list, the wrapping moves).
   type(ui_context), intent(inout) :: ctx !< Context.
   endsubroutine ui_nav_end_frame
endinterface

contains
   ! frame

   subroutine ui_new_frame(ctx, dt, want_text_input)
   !< `NewFrame()`: start a frame of `dt` seconds.
   type(ui_context), intent(inout)        :: ctx             !< Context.
   real(c_float),    intent(in)           :: dt              !< Frame time [s] (io.DeltaTime).
   logical,          intent(in), optional :: want_text_input !< A text field wanted the keys last frame.
   integer(int32)                         :: i               !< Counter.
   logical                                :: stationary      !< The mouse did not move.
   logical                                :: visible         !< Begin's result.
   logical                                :: dim             !< The dim fades in.
   integer(int32)                         :: dd_owner        !< Owner of the drag and drop's Escape.

   call ui_grow_windows(ctx)
   if (.not. allocated(ctx%item_flags_stack)) allocate(ctx%item_flags_stack(16))
   if (.not. allocated(ctx%groups)) allocate(ctx%groups(8))
   ! UpdateSettings: saved to FIGURE's settings file if one is set (figure_ui_settings' hook), otherwise the
   ! application is told
   if (ctx%settings_dirty_timer > 0.0_c_float) then
      ctx%settings_dirty_timer = ctx%settings_dirty_timer - dt
      if (ctx%settings_dirty_timer <= 0.0_c_float) then
         if (associated(ctx%settings_save_hook)) then
            call ctx%settings_save_hook(ctx)
         else
            ctx%want_save_ini = .true.
         endif
         ctx%settings_dirty_timer = 0.0_c_float
      endif
   endif
   ctx%frame_count = ctx%frame_count + 1_int32
   ctx%tooltip_override_count = 0_int32
   ctx%windows_active_count = 0_int32
   ctx%n_menus_id_submitted = 0_int32
   ! UpdateViewportsNewFrame: the main viewport's work area locked to the side bars of the last frame
   ctx%work_inset_min = ctx%build_work_inset_min
   ctx%work_inset_max = ctx%build_work_inset_max
   ctx%build_work_inset_min = 0.0_c_float
   ctx%build_work_inset_max = 0.0_c_float
   call ui_viewport_update_work_rect(ctx)
   if (present(want_text_input)) then
      call io_new_frame(ctx%io, dt, want_text_input)
   else ! the context's own: a text field asked for text last frame (P20)
      call io_new_frame(ctx%io, dt, ctx%want_text_input_next_frame == 1_int32)
   endif
   ! the font atlas' frame, the lists' shared data (UpdateTexturesNewFrame, SetupDrawListSharedData)
   if (ctx%font > 0_int32) call atlas_new_frame(ctx%atlas)
   call ui_setup_draw_shared(ctx)
   ctx%within_frame_scope = .true.
   ! drag and drop: the source's ID kept alive
   if (ctx%drag_drop_active .and. ctx%dd_payload_source_id == ctx%active_id) &
      call ui_keep_alive_id(ctx, ctx%dd_payload_source_id)
   ! hovered ID
   if (ctx%hovered_id_previous_frame == 0_int32) ctx%hovered_id_timer = 0.0_c_float
   if (ctx%hovered_id_previous_frame == 0_int32 .or. (ctx%hovered_id /= 0_int32 .and. ctx%active_id == ctx%hovered_id)) &
      ctx%hovered_id_not_active_timer = 0.0_c_float
   if (ctx%hovered_id /= 0_int32) ctx%hovered_id_timer = ctx%hovered_id_timer + dt
   if (ctx%hovered_id /= 0_int32 .and. ctx%active_id /= ctx%hovered_id) &
      ctx%hovered_id_not_active_timer = ctx%hovered_id_not_active_timer + dt
   ctx%hovered_id_previous_frame = ctx%hovered_id
   ctx%hovered_id = 0_int32
   ctx%hovered_id_allow_overlap = .false.
   ctx%hovered_id_is_disabled = .false.
   ! active ID
   if (ctx%active_id /= 0_int32 .and. ctx%active_id_is_alive /= ctx%active_id .and. &
       ctx%active_id_previous_frame == ctx%active_id) call ui_clear_active_id(ctx)
   if (ctx%active_id /= 0_int32) ctx%active_id_timer = ctx%active_id_timer + dt
   ctx%last_active_id_timer = ctx%last_active_id_timer + dt
   ctx%active_id_previous_frame = ctx%active_id
   ctx%active_id_is_alive = 0_int32
   ctx%any_id_edited_this_frame = .false.
   ctx%active_id_has_been_edited_this_frame = .false.
   ctx%active_id_is_just_activated = .false.
   if (ctx%active_id == 0_int32) ctx%active_id_using_all_keys = .false.
   call ui_input_text_new_frame(ctx) ! text input (P20): before the deactivated item is forgotten
   if (ctx%deactivated_elapse_frame < ctx%frame_count) ctx%deactivated_id = 0_int32
   ctx%deactivated_is_alive = .false.
   ! hover delays (P22): the item and the window the mouse rested on, the delay's timer (a short gap kept)
   if (ctx%hover_item_delay_id /= 0_int32 .and. ctx%mouse_stationary_timer >= ctx%style%hover_stationary_delay) then
      ctx%hover_item_unlocked_stationary_id = ctx%hover_item_delay_id
   elseif (ctx%hover_item_delay_id == 0_int32) then
      ctx%hover_item_unlocked_stationary_id = 0_int32
   endif
   if (ctx%hovered_window /= 0_int32 .and. ctx%mouse_stationary_timer >= ctx%style%hover_stationary_delay) then
      ctx%hover_window_unlocked_stationary_id = ctx%windows(ctx%hovered_window)%id
   elseif (ctx%hovered_window == 0_int32) then
      ctx%hover_window_unlocked_stationary_id = 0_int32
   endif
   ctx%hover_item_delay_id_previous_frame = ctx%hover_item_delay_id
   if (ctx%hover_item_delay_id /= 0_int32) then
      ctx%hover_item_delay_timer = ctx%hover_item_delay_timer + dt
      ctx%hover_item_delay_clear_timer = 0.0_c_float
      ctx%hover_item_delay_id = 0_int32
   elseif (ctx%hover_item_delay_timer > 0.0_c_float) then
      ctx%hover_item_delay_clear_timer = ctx%hover_item_delay_clear_timer + dt
      if (ctx%hover_item_delay_clear_timer >= im_max(0.25_c_float, dt * 2.0_c_float)) then
         ctx%hover_item_delay_timer = 0.0_c_float
         ctx%hover_item_delay_clear_timer = 0.0_c_float
      endif
   endif
   ! keyboard: the owners
   call ui_update_key_owners(ctx)
   ! drag and drop (P22): the targets' acceptance of last frame kept, Escape cancelling it (P23)
   ctx%drag_drop_accept_id_prev = ctx%drag_drop_accept_id_curr
   ctx%drag_drop_accept_id_curr = 0_int32
   ctx%drag_drop_accept_flags_prev = ctx%drag_drop_accept_flags_curr
   ctx%drag_drop_accept_flags_curr = 0_int32
   ctx%drag_drop_accept_id_curr_rect_surface = FLT_MAX
   ctx%drag_drop_within_source = .false.
   ctx%drag_drop_within_target = .false.
   ctx%drag_drop_hold_just_pressed_id = 0_int32
   if (ctx%drag_drop_active) then
      dd_owner = ctx%active_id
      if (dd_owner == 0_int32) dd_owner = ui_hash_str('##DragDropCancelHandler', 0_int32)
      if (ui_shortcut(ctx, int(ImGuiKey_Escape, int32), int(ImGuiInputFlags_RouteGlobal, int32), dd_owner)) then
         call ui_clear_active_id(ctx)
         call ui_clear_drag_drop(ctx)
      endif
   endif
   ctx%tooltip_previous_window = 0_int32
   ! keyboard navigation (P23: figure_ui_nav's NavUpdate)
   call ui_nav_update(ctx)
   ! mouse
   if (io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))) ctx%mouse_last_valid_pos = ctx%io%mouse_pos
   stationary = ctx%io%mouse_delta(1) * ctx%io%mouse_delta(1) + ctx%io%mouse_delta(2) * ctx%io%mouse_delta(2) <= &
                merge(4.0_c_float, 9.0_c_float, ctx%io%mouse_source == 0_int32)
   if (stationary) then
      ctx%mouse_stationary_timer = ctx%mouse_stationary_timer + dt
   else
      ctx%mouse_stationary_timer = 0.0_c_float
   endif
   if (ctx%io%mouse_delta(1) /= 0.0_c_float .or. ctx%io%mouse_delta(2) /= 0.0_c_float) &
      ctx%nav_highlight_item_under_nav = .false.
   if (any(ctx%io%mouse_clicked)) ctx%nav_highlight_item_under_nav = .false.
   if (associated(ctx%dock_hook)) call ctx%dock_hook(ctx, UI_DOCK_EV_NEW_FRAME_UNDOCK, 0_int32) ! P24
   ! windows
   do i = 1_int32, ctx%n_windows
      ctx%windows(i)%was_active = ctx%windows(i)%active
      ctx%windows(i)%active = .false.
      ctx%windows(i)%write_accessed = .false.
      ctx%windows(i)%begin_count_previous_frame = ctx%windows(i)%begin_count ! P23
      ctx%windows(i)%begin_count = 0_int32
   enddo
   call update_hovered_window(ctx)
   call update_mouse_moving_window_new_frame(ctx)
   dim = ui_get_top_most_popup_modal(ctx) /= 0_int32 ! the dim behind a modal or Ctrl+Tab's target fades in, else out
   if (ctx%nav_windowing_target /= 0_int32) dim = dim .or. ctx%nav_windowing_highlight_alpha > 0.0_c_float
   if (dim) then
      ctx%dim_bg_ratio = im_min(ctx%dim_bg_ratio + dt * 6.0_c_float, 1.0_c_float)
   else
      ctx%dim_bg_ratio = im_max(ctx%dim_bg_ratio - dt * 10.0_c_float, 0.0_c_float)
   endif
   ctx%mouse_cursor = ImGuiMouseCursor_Arrow
   call update_mouse_wheel(ctx)
   if (ctx%nav_window > 0_int32) then
      if (.not. ctx%windows(ctx%nav_window)%was_active) &
         call ui_focus_top_most_window_under_one(ctx, 0_int32, 0_int32, UI_FOCUS_RESTORE_CHILD)
   endif
   ctx%n_stack = 0_int32
   ctx%n_begin_popups = 0_int32
   ctx%n_item_flags = 1_int32
   ctx%item_flags_stack(1) = ImGuiItemFlags_Default_
   ctx%current_item_flags = ImGuiItemFlags_Default_
   ctx%n_groups = 0_int32
   if (associated(ctx%dock_hook)) call ctx%dock_hook(ctx, UI_DOCK_EV_NEW_FRAME_DOCK, 0_int32) ! P24
   ctx%within_frame_scope_with_implicit_window = .true.
   call ui_set_next_window_size(ctx, 400.0_c_float, 400.0_c_float, ImGuiCond_FirstUseEver)
   visible = ui_begin(ctx, 'Debug##Default')
   ctx%stack_sizes_in_new_frame = ui_error_recovery_store_state(ctx) ! StackSizesInNewFrame (figure_ui_stack)
   endsubroutine ui_new_frame

   subroutine ui_end_frame(ctx)
   !< `EndFrame()`: end the frame (the fallback window, a click focusing a window, the display order sorted).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: i   !< Counter.
   integer(int32)                  :: n   !< Windows sorted.
   integer(int32)                  :: w   !< Window.
   logical                         :: elapsed !< The drag and drop's payload elapsed.

   if (ctx%frame_count_ended == ctx%frame_count) return
   ! error recovery (ErrorRecoveryTryToRecoverState): the windows left open ended, then the fallback window's stacks
   ! brought back to their sizes after NewFrame
   if (ctx%config_error_recovery) then
      do while (ctx%n_stack > ctx%stack_sizes_in_new_frame(UI_SS_WINDOWS) .and. ctx%n_stack > 1_int32)
         if (iand(ctx%windows(ctx%current_window)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32) then
            call ui_error_log(ctx, 'Missing EndChild()')
            call ui_end_child(ctx)
         else
            call ui_error_log(ctx, 'Missing End()')
            call ui_end(ctx)
         endif
      enddo
      if (ctx%n_stack == ctx%stack_sizes_in_new_frame(UI_SS_WINDOWS)) &
         call ui_error_recovery_window_state(ctx, ctx%stack_sizes_in_new_frame)
   endif
   call ui_input_text_end_frame(ctx) ! text input (P20): the IME data, the text input wanted next frame
   ctx%within_frame_scope_with_implicit_window = .false.
   w = ctx%current_window
   if (w > 0_int32) then
      if (ctx%windows(w)%is_fallback_window .and. .not. ctx%windows(w)%write_accessed) then
         ctx%windows(w)%active = .false.
         if (ctx%nav_window > 0_int32) then
            if (ctx%windows(ctx%nav_window)%root == w) call ui_focus_window(ctx, 0_int32)
         endif
      endif
   endif
   call ui_end(ctx)
   call ui_nav_end_frame(ctx) ! P23: Ctrl+Tab's window list, the menus' wrapping
   if (associated(ctx%dock_hook)) call ctx%dock_hook(ctx, UI_DOCK_EV_END_FRAME, 0_int32) ! P24: the nodes' backgrounds
   ! drag and drop (P22): the payload elapsed when delivered or when its source stopped; a source's tooltip missing
   if (ctx%drag_drop_active) then
      elapsed = ctx%drag_drop_source_frame_count + 1_int32 < ctx%frame_count
      if (elapsed) elapsed = iand(ctx%drag_drop_source_flags, ImGuiDragDropFlags_PayloadAutoExpire) /= 0_int32 .or. &
                             ctx%drag_drop_mouse_button == -1_int32
      if (.not. elapsed .and. ctx%drag_drop_source_frame_count + 1_int32 < ctx%frame_count) &
         elapsed = .not. ctx%io%mouse_down(ctx%drag_drop_mouse_button)
      if (ctx%dd_payload_delivery .or. elapsed) call ui_clear_drag_drop(ctx)
   endif
   if (ctx%drag_drop_active .and. ctx%drag_drop_source_frame_count + 1_int32 < ctx%frame_count .and. &
       iand(ctx%drag_drop_source_flags, ImGuiDragDropFlags_SourceNoPreviewTooltip) == 0_int32) then
      ctx%drag_drop_within_source = .true.
      call ui_set_tooltip(ctx, '...')
      ctx%drag_drop_within_source = .false.
   endif
   ctx%within_frame_scope = .false.
   ctx%frame_count_ended = ctx%frame_count
   call update_mouse_moving_window_end_frame(ctx)
   n = 0_int32
   do i = 1_int32, ctx%n_windows
      w = ctx%order(i)
      if (ctx%windows(w)%active .and. iand(ctx%windows(w)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32) cycle
      call add_window_to_sort_buffer(ctx, w, n)
   enddo
   ctx%order(1:ctx%n_windows) = ctx%sort_buffer(1:ctx%n_windows)
   call io_end_frame(ctx%io)
   endsubroutine ui_end_frame

   recursive subroutine add_window_to_sort_buffer(ctx, w, n)
   !< `AddWindowToSortBuffer`: a window, then its active children in their Begin order.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.
   integer(int32),   intent(inout) :: n   !< Windows in the buffer.
   integer(int32)                  :: k   !< Counter.
   integer(int32)                  :: c   !< Child.

   n = n + 1_int32
   ctx%sort_buffer(n) = w
   if (.not. ctx%windows(w)%active) return
   do k = 1_int32, ctx%windows(w)%n_child_windows
      c = ctx%windows(w)%child_windows(k)
      if (ctx%windows(c)%active) call add_window_to_sort_buffer(ctx, c, n)
   enddo
   endsubroutine add_window_to_sort_buffer

   subroutine update_hovered_window(ctx)
   !< `UpdateHoveredWindowAndCaptureFlags(io.MousePos)`: the window under the mouse, unless a click outside any window
   !< owns the mouse.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32)                  :: i        !< Counter.
   integer(int32)                  :: earliest !< Earliest button down.
   integer(int32)                  :: hovered, under_moving !< The windows found (`ctx` is an input of the search).
   integer(int32)                  :: modal    !< Top-most modal.
   logical                         :: avail    !< The mouse is Dear ImGui's.
   logical                         :: clear    !< Hovering blocked by a modal.

   ctx%windows_border_hover_padding = im_max(im_max(ctx%style%touch_extra_padding(1), ctx%style%touch_extra_padding(2)), &
                                             ctx%style%window_border_hover_padding)
   call find_hovered_window(ctx, ctx%io%mouse_pos(1), ctx%io%mouse_pos(2), hovered, under_moving)
   ctx%hovered_window = hovered
   ctx%hovered_window_under_moving = under_moving
   ctx%hovered_window_before_clear = ctx%hovered_window
   modal = ui_get_top_most_popup_modal(ctx)
   clear = .false.
   if (modal > 0_int32 .and. ctx%hovered_window > 0_int32) &
      clear = .not. ui_is_window_within_begin_stack_of(ctx, ctx%windows(ctx%hovered_window)%root, modal)
   earliest = -1_int32
   do i = 0_int32, IO_MOUSE_BUTTONS - 1_int32
      if (ctx%io%mouse_clicked(i)) ctx%mouse_down_owned(i) = ctx%hovered_window /= 0_int32 .or. ctx%n_open_popups > 0_int32
      if (ctx%io%mouse_down(i) .or. ctx%io%mouse_released(i)) then
         if (earliest == -1_int32) then
            earliest = i
         elseif (ctx%io%mouse_clicked_time(i) < ctx%io%mouse_clicked_time(earliest)) then
            earliest = i
         endif
      endif
   enddo
   avail = earliest == -1_int32
   if (.not. avail) avail = ctx%mouse_down_owned(earliest)
   if (.not. avail .or. clear) then
      ctx%hovered_window = 0_int32
      ctx%hovered_window_under_moving = 0_int32
   endif
   endsubroutine update_hovered_window

   subroutine find_hovered_window(ctx, x, y, hovered, under_moving)
   !< `FindHoveredWindowEx(pos, false, ...)`: the front-most window whose clipped rect holds the point.
   type(ui_context), intent(in)  :: ctx          !< Context.
   real(c_float),    intent(in)  :: x            !< Abscissa.
   real(c_float),    intent(in)  :: y            !< Ordinate.
   integer(int32),   intent(out) :: hovered      !< Hovered window (0: none).
   integer(int32),   intent(out) :: under_moving !< Hovered window under the moving one.
   integer(int32)                :: i            !< Counter.
   integer(int32)                :: w            !< Window.
   real(c_float)                 :: pr(2)        !< Padding, regular.
   real(c_float)                 :: pz(2)        !< Padding, resizable.
   logical                       :: in           !< Inside.

   hovered = 0_int32
   under_moving = 0_int32
   if (ctx%moving_window > 0_int32) then
      if (iand(ctx%windows(ctx%moving_window)%flags, ImGuiWindowFlags_NoMouseInputs) == 0_int32) hovered = ctx%moving_window
   endif
   pr = ctx%style%touch_extra_padding
   pz(1) = im_max(ctx%style%touch_extra_padding(1), ctx%style%window_border_hover_padding)
   pz(2) = im_max(ctx%style%touch_extra_padding(2), ctx%style%window_border_hover_padding)
   do i = ctx%n_windows, 1_int32, -1_int32
      w = ctx%order(i)
      if (.not. ctx%windows(w)%was_active .or. ctx%windows(w)%hidden) cycle
      if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoMouseInputs) /= 0_int32) cycle
      if (iand(ctx%windows(w)%flags, ior(ImGuiWindowFlags_NoResize, ImGuiWindowFlags_AlwaysAutoResize)) /= 0_int32) then
         in = rect_contains_pad(ctx%windows(w)%outer_rect_clipped, x, y, pr(1), pr(2))
      else
         in = rect_contains_pad(ctx%windows(w)%outer_rect_clipped, x, y, pz(1), pz(2))
      endif
      if (.not. in) cycle
      if (ctx%windows(w)%hit_test_hole_size(1) /= 0_int32) then ! a dock space's passthru central node (P24)
         if (x >= ctx%windows(w)%pos(1) + real(ctx%windows(w)%hit_test_hole_offset(1), c_float) .and. &
             y >= ctx%windows(w)%pos(2) + real(ctx%windows(w)%hit_test_hole_offset(2), c_float) .and. &
             x < ctx%windows(w)%pos(1) + real(ctx%windows(w)%hit_test_hole_offset(1), c_float) + &
                 real(ctx%windows(w)%hit_test_hole_size(1), c_float) .and. &
             y < ctx%windows(w)%pos(2) + real(ctx%windows(w)%hit_test_hole_offset(2), c_float) + &
                 real(ctx%windows(w)%hit_test_hole_size(2), c_float)) cycle
      endif
      if (hovered == 0_int32) hovered = w
      if (under_moving == 0_int32) then
         if (ctx%moving_window == 0_int32) then
            under_moving = w
         elseif (root_dock(ctx, w) /= root_dock(ctx, ctx%moving_window)) then
            under_moving = w
         endif
      endif
      if (hovered /= 0_int32 .and. under_moving /= 0_int32) exit
   enddo
   endsubroutine find_hovered_window

   pure function root_dock(ctx, w) result(r)
   !< `RootWindowDockTree` without docking: up through the child windows.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: w   !< Window.
   integer(int32)               :: r   !< Root.

   r = w
   do while (iand(ctx%windows(r)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. &
             iand(ctx%windows(r)%flags, ImGuiWindowFlags_Tooltip) == 0_int32 .and. ctx%windows(r)%parent > 0_int32)
      r = ctx%windows(r)%parent
   enddo
   endfunction root_dock

   subroutine update_mouse_moving_window_new_frame(ctx)
   !< `UpdateMouseMovingWindowNewFrame()`: move the window dragged, or end the move.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32)                  :: mw     !< Window moved (its root).
   real(c_float)                   :: p(2)   !< Target position.
   logical                         :: gone   !< The window is no longer submitted.

   if (ctx%moving_window > 0_int32) then
      call ui_keep_alive_id(ctx, ctx%active_id)
      mw = root_dock(ctx, ctx%moving_window)
      gone = .not. ctx%windows(mw)%was_active .and. .not. ctx%windows(mw)%active
      if (ctx%io%mouse_down(0) .and. io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2)) .and. .not. gone) then
         p(1) = ctx%io%mouse_pos(1) - ctx%active_id_click_offset(1)
         p(2) = ctx%io%mouse_pos(2) - ctx%active_id_click_offset(2)
         if (ctx%windows(mw)%pos(1) /= p(1) .or. ctx%windows(mw)%pos(2) /= p(2)) &
            call ui_set_window_pos(ctx, mw, p(1), p(2), ImGuiCond_Always)
         call ui_focus_window(ctx, (ctx%moving_window)) ! a copy: focusing can reset the moving window
      else
         call ui_stop_mouse_moving_window(ctx)
         call ui_clear_active_id(ctx)
      endif
   else
      if (ctx%active_id_window > 0_int32) then
         if (ctx%windows(ctx%active_id_window)%move_id == ctx%active_id) then
            call ui_keep_alive_id(ctx, ctx%active_id)
            if (.not. ctx%io%mouse_down(0)) call ui_clear_active_id(ctx)
         endif
      endif
   endif
   endsubroutine update_mouse_moving_window_new_frame

   subroutine update_mouse_moving_window_end_frame(ctx)
   !< `UpdateMouseMovingWindowEndFrame()`: a click on a window's empty space focuses it and starts moving it; a click
   !< in the void clears the focus.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32)                  :: hw   !< Hovered window.
   integer(int32)                  :: hr   !< Its root.
   integer(int32)                  :: modal !< Top-most modal.
   real(c_float)                   :: tb(4) !< Root's title bar.
   logical                         :: closed_popup !< The hovered root is a popup no longer open.
   logical                         :: above !< The hovered window is above the modal.

   if (ctx%active_id /= 0_int32 .or. (ctx%hovered_id /= 0_int32 .and. .not. ctx%hovered_id_is_disabled)) return
   if (ctx%nav_window > 0_int32) then
      if (ctx%windows(ctx%nav_window)%appearing) return
   endif
   hw = ctx%hovered_window
   if (ui_is_mouse_clicked(ctx, 0_int32, owner=UI_OWNER_NONE)) then
      closed_popup = .false. ! a popup closed while clicking in its empty space: not focused (its parents kept open)
      if (hw /= 0_int32) then
         hr = ctx%windows(hw)%root
         if (iand(ctx%windows(hr)%flags, ImGuiWindowFlags_Popup) /= 0_int32) &
            closed_popup = .not. ui_is_popup_open_id(ctx, ctx%windows(hr)%popup_id, ImGuiPopupFlags_AnyPopupLevel)
      endif
      if (hw /= 0_int32 .and. .not. closed_popup) then
         hr = ctx%windows(hw)%root
         call ui_start_mouse_moving_window(ctx, hw)
         if (iand(ctx%windows(hw)%bg_click_flags, BG_CLICK_MOVE) == 0_int32) then
            if (iand(ctx%windows(hr)%flags, ImGuiWindowFlags_NoTitleBar) == 0_int32 .or. ctx%windows(hr)%dock_is_active) then
               tb = ui_title_bar_rect(ctx%windows(hr))
               if (.not. rect_contains(tb, ctx%io%mouse_clicked_pos(1, 0), ctx%io%mouse_clicked_pos(2, 0))) &
                  ctx%moving_window = 0_int32
            endif
         endif
         if (ctx%hovered_id_is_disabled) then
            ctx%moving_window = 0_int32
            ctx%active_id_disabled_id = ctx%hovered_id
         endif
      elseif (hw == 0_int32 .and. ctx%nav_window /= 0_int32) then
         call ui_focus_window(ctx, 0_int32, UI_FOCUS_UNLESS_BELOW_MODAL)
      endif
   endif
   ! the right button closes the popups above the hovered window (or the top-most modal), the focus restored under them
   if (ctx%hovered_id == 0_int32 .and. ui_is_mouse_clicked(ctx, 1_int32, owner=UI_OWNER_NONE)) then
      modal = ui_get_top_most_popup_modal(ctx)
      above = .false.
      if (hw /= 0_int32) then
         above = modal == 0_int32
         if (.not. above) above = ui_is_window_above(ctx, hw, modal)
      endif
      if (above) then
         call ui_close_popups_over_window(ctx, hw, .true.)
      else
         call ui_close_popups_over_window(ctx, modal, .true.)
      endif
   endif
   endsubroutine update_mouse_moving_window_end_frame

   subroutine lock_wheeling_window(ctx, w, amount)
   !< `LockWheelingWindow(window, wheel_amount)`.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: w      !< Window (0: unlock).
   real(c_float),    intent(in)    :: amount !< Wheel amount.

   if (w > 0_int32) then
      ctx%wheeling_release_timer = im_min(ctx%wheeling_release_timer + abs(amount) * WHEEL_LOCK_TIMER, WHEEL_LOCK_TIMER)
   else
      ctx%wheeling_release_timer = 0.0_c_float
   endif
   if (ctx%wheeling_window == w) return
   ctx%wheeling_window = w
   ctx%wheeling_ref_mouse_pos = ctx%io%mouse_pos
   if (w == 0_int32) then
      ctx%wheeling_start_frame = -1_int32
      ctx%wheeling_axis_avg = 0.0_c_float
   endif
   endsubroutine lock_wheeling_window

   function find_best_wheeling_window(ctx, wx, wy) result(best)
   !< `FindBestWheelingWindow(wheel)`: per axis the hovered window or the first parent that scrolls on it.
   type(ui_context), intent(inout) :: ctx    !< Context.
   real(c_float),    intent(in)    :: wx     !< Wheel x.
   real(c_float),    intent(in)    :: wy     !< Wheel y.
   integer(int32)                  :: best   !< Window (0: none, or deferred).
   integer(int32)                  :: ws(2)  !< Candidate per axis.
   integer(int32)                  :: axis   !< Axis.
   integer(int32)                  :: w      !< Walker.
   real(c_float)                   :: wv(2)  !< Wheel.
   logical                         :: scroll !< The window scrolls on the axis.
   logical                         :: off    !< Wheel input disabled.

   wv = [wx, wy]
   ws = 0_int32
   do axis = 1_int32, 2_int32
      if (wv(axis) == 0.0_c_float) cycle
      w = ctx%hovered_window
      ws(axis) = w
      do while (iand(ctx%windows(w)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32)
         scroll = ctx%windows(w)%scroll_max(axis) /= 0.0_c_float
         off = iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoScrollWithMouse) /= 0_int32 .and. &
               iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoMouseInputs) == 0_int32
         if (scroll .and. .not. off) exit
         w = ctx%windows(w)%parent
         ws(axis) = w
      enddo
   enddo
   best = 0_int32
   if (ws(1) == 0_int32 .and. ws(2) == 0_int32) return
   if (ws(1) == ws(2) .or. ws(1) == 0_int32 .or. ws(2) == 0_int32) then
      best = ws(2)
      if (best == 0_int32) best = ws(1)
      return
   endif
   if (ctx%wheeling_start_frame == -1_int32) ctx%wheeling_start_frame = ctx%frame_count
   if ((ctx%wheeling_start_frame == ctx%frame_count .and. wx /= 0.0_c_float .and. wy /= 0.0_c_float) .or. &
       ctx%wheeling_axis_avg(1) == ctx%wheeling_axis_avg(2)) then
      ctx%wheeling_remainder = wv
      return
   endif
   if (ctx%wheeling_axis_avg(1) > ctx%wheeling_axis_avg(2)) then
      best = ws(1)
   else
      best = ws(2)
   endif
   endfunction find_best_wheeling_window

   subroutine update_mouse_wheel(ctx)
   !< `UpdateMouseWheel()`: scroll the hovered window (or the parent that scrolls) by the wheel.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32)                  :: mw       !< Window under the mouse (or locked).
   integer(int32)                  :: owner    !< Its ID.
   integer(int32)                  :: w        !< Window scrolled.
   real(c_float)                   :: wheel(2) !< Wheel.
   real(c_float)                   :: d(2)     !< Mouse from the reference position.
   real(c_float)                   :: max_step !< Largest step.
   real(c_float)                   :: step     !< Step.
   logical                         :: do_scroll(2) !< Scroll on each axis.

   if (ctx%wheeling_window > 0_int32) then
      ctx%wheeling_release_timer = ctx%wheeling_release_timer - ctx%io%delta_time
      if (io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))) then
         d = ctx%io%mouse_pos - ctx%wheeling_ref_mouse_pos
         if (d(1) * d(1) + d(2) * d(2) > ctx%io%mouse_drag_threshold * ctx%io%mouse_drag_threshold) &
            ctx%wheeling_release_timer = 0.0_c_float
      endif
      if (ctx%wheeling_release_timer <= 0.0_c_float) call lock_wheeling_window(ctx, 0_int32, 0.0_c_float)
   endif
   mw = ctx%wheeling_window
   if (mw == 0_int32) mw = ctx%hovered_window
   if (mw == 0_int32) return
   if (ctx%windows(mw)%collapsed) return
   owner = ctx%windows(mw)%id
   wheel = 0.0_c_float
   if (ui_test_key_owner(ctx, UI_SLOT_WHEEL_X, owner)) wheel(1) = ctx%io%mouse_wheel_h
   if (ui_test_key_owner(ctx, UI_SLOT_WHEEL_Y, owner)) wheel(2) = ctx%io%mouse_wheel
   if (ctx%wheeling_window > 0_int32) then
      call ui_set_key_owner(ctx, UI_SLOT_WHEEL_X, owner)
      call ui_set_key_owner(ctx, UI_SLOT_WHEEL_Y, owner)
   endif
   if (ctx%io%key_ctrl) return ! font scaling by the wheel: io.FontAllowUserScaling is off
   if (ctx%io%mouse_wheel_request_axis_swap) wheel = [wheel(2), 0.0_c_float]
   ctx%wheeling_axis_avg(1) = ema(ctx%wheeling_axis_avg(1), abs(wheel(1)))
   ctx%wheeling_axis_avg(2) = ema(ctx%wheeling_axis_avg(2), abs(wheel(2)))
   wheel = wheel + ctx%wheeling_remainder
   ctx%wheeling_remainder = 0.0_c_float
   if (wheel(1) == 0.0_c_float .and. wheel(2) == 0.0_c_float) return
   w = ctx%wheeling_window
   if (w == 0_int32) w = find_best_wheeling_window(ctx, wheel(1), wheel(2))
   if (w == 0_int32) return
   if (iand(ctx%windows(w)%flags, ior(ImGuiWindowFlags_NoScrollWithMouse, ImGuiWindowFlags_NoMouseInputs)) /= 0_int32) return
   do_scroll(1) = wheel(1) /= 0.0_c_float .and. ctx%windows(w)%scroll_max(1) /= 0.0_c_float
   do_scroll(2) = wheel(2) /= 0.0_c_float .and. ctx%windows(w)%scroll_max(2) /= 0.0_c_float
   if (do_scroll(1) .and. do_scroll(2)) then
      if (ctx%wheeling_axis_avg(1) > ctx%wheeling_axis_avg(2)) then
         do_scroll(2) = .false.
      else
         do_scroll(1) = .false.
      endif
   endif
   if (do_scroll(1)) then
      call lock_wheeling_window(ctx, w, wheel(1))
      max_step = (ctx%windows(w)%inner_rect(3) - ctx%windows(w)%inner_rect(1)) * 0.67_c_float
      step = im_trunc(im_min(2.0_c_float * ctx%windows(w)%font_ref_size, max_step))
      call set_scroll_target(ctx%windows(w), 1_int32, ctx%windows(w)%scroll(1) - wheel(1) * step)
      ctx%wheeling_scrolled_frame = ctx%frame_count
   endif
   if (do_scroll(2)) then
      call lock_wheeling_window(ctx, w, wheel(2))
      max_step = (ctx%windows(w)%inner_rect(4) - ctx%windows(w)%inner_rect(2)) * 0.67_c_float
      step = im_trunc(im_min(5.0_c_float * ctx%windows(w)%font_ref_size, max_step))
      call set_scroll_target(ctx%windows(w), 2_int32, ctx%windows(w)%scroll(2) - wheel(2) * step)
      ctx%wheeling_scrolled_frame = ctx%frame_count
   endif
   contains
      elemental function ema(avg, sample) result(r)
      !< `ImExponentialMovingAverage(avg, sample, 30)`.
      real(c_float), intent(in) :: avg    !< Average.
      real(c_float), intent(in) :: sample !< Sample.
      real(c_float)             :: r      !< New average.

      r = avg - avg / 30.0_c_float
      r = r + sample / 30.0_c_float
      endfunction ema
   endsubroutine update_mouse_wheel

   pure subroutine set_scroll_target(win, axis, v)
   !< `SetScrollX/Y(window, v)`: the scroll target of an axis, applied at the next Begin.
   type(ui_window), intent(inout) :: win  !< Window.
   integer(int32),  intent(in)    :: axis !< Axis (1 x, 2 y).
   real(c_float),   intent(in)    :: v    !< Scroll [pixels].

   win%scroll_target(axis) = v
   win%scroll_target_center_ratio(axis) = 0.0_c_float
   win%scroll_target_edge_snap_dist(axis) = 0.0_c_float
   endsubroutine set_scroll_target

   ! next window data

   subroutine ui_set_next_window_pos(ctx, x, y, cond, pivot_x, pivot_y)
   !< `SetNextWindowPos(pos, cond, pivot)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   real(c_float),    intent(in)           :: x       !< Abscissa [pixels].
   real(c_float),    intent(in)           :: y       !< Ordinate [pixels].
   integer(int32),   intent(in), optional :: cond    !< ImGuiCond (default 0: Always).
   real(c_float),    intent(in), optional :: pivot_x !< Pivot x (default 0).
   real(c_float),    intent(in), optional :: pivot_y !< Pivot y (default 0).

   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_POS)
   ctx%nw_pos = [x, y]
   ctx%nw_pos_undock = .true. ! a docked window moved by the program undocks (P24)
   ctx%nw_pivot = 0.0_c_float
   if (present(pivot_x)) ctx%nw_pivot(1) = pivot_x
   if (present(pivot_y)) ctx%nw_pivot(2) = pivot_y
   ctx%nw_pos_cond = ImGuiCond_Always
   if (present(cond)) then
      if (cond /= 0_int32) ctx%nw_pos_cond = cond
   endif
   endsubroutine ui_set_next_window_pos

   subroutine ui_set_next_window_size(ctx, w, h, cond)
   !< `SetNextWindowSize(size, cond)` (a size <= 0 on an axis: auto-fit on it).
   type(ui_context), intent(inout)        :: ctx  !< Context.
   real(c_float),    intent(in)           :: w    !< Width [pixels].
   real(c_float),    intent(in)           :: h    !< Height [pixels].
   integer(int32),   intent(in), optional :: cond !< ImGuiCond (default 0: Always).

   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_SIZE)
   ctx%nw_size = [w, h]
   ctx%nw_size_cond = ImGuiCond_Always
   if (present(cond)) then
      if (cond /= 0_int32) ctx%nw_size_cond = cond
   endif
   endsubroutine ui_set_next_window_size

   subroutine ui_set_next_window_size_constraints(ctx, min_w, min_h, max_w, max_h)
   !< `SetNextWindowSizeConstraints(size_min, size_max)` (no callback).
   type(ui_context), intent(inout) :: ctx   !< Context.
   real(c_float),    intent(in)    :: min_w !< Least width (-1 with max_w -1: keep the current).
   real(c_float),    intent(in)    :: min_h !< Least height.
   real(c_float),    intent(in)    :: max_w !< Largest width.
   real(c_float),    intent(in)    :: max_h !< Largest height.

   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_SIZE_CONSTRAINT)
   ctx%nw_size_constraint = [min_w, min_h, max_w, max_h]
   endsubroutine ui_set_next_window_size_constraints

   subroutine ui_set_next_window_content_size(ctx, w, h)
   !< `SetNextWindowContentSize(size)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   real(c_float),    intent(in)    :: w   !< Contents width (0: measured).
   real(c_float),    intent(in)    :: h   !< Contents height (0: measured).

   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_CONTENT_SIZE)
   ctx%nw_content_size = [im_trunc(w), im_trunc(h)]
   endsubroutine ui_set_next_window_content_size

   subroutine ui_set_next_window_collapsed(ctx, collapsed, cond)
   !< `SetNextWindowCollapsed(collapsed, cond)`.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   logical,          intent(in)           :: collapsed !< Collapsed.
   integer(int32),   intent(in), optional :: cond      !< ImGuiCond (default 0: Always).

   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_COLLAPSED)
   ctx%nw_collapsed = collapsed
   ctx%nw_collapsed_cond = ImGuiCond_Always
   if (present(cond)) then
      if (cond /= 0_int32) ctx%nw_collapsed_cond = cond
   endif
   endsubroutine ui_set_next_window_collapsed

   subroutine ui_set_next_window_focus(ctx)
   !< `SetNextWindowFocus()`.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_FOCUS)
   endsubroutine ui_set_next_window_focus

   subroutine ui_set_next_window_bg_alpha(ctx, alpha)
   !< `SetNextWindowBgAlpha(alpha)`.
   type(ui_context), intent(inout) :: ctx   !< Context.
   real(c_float),    intent(in)    :: alpha !< Background alpha.

   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_BG_ALPHA)
   ctx%nw_bg_alpha = alpha
   endsubroutine ui_set_next_window_bg_alpha

   subroutine ui_set_next_window_scroll(ctx, x, y)
   !< `SetNextWindowScroll(scroll)` (< 0 on an axis: left as it is).
   type(ui_context), intent(inout) :: ctx !< Context.
   real(c_float),    intent(in)    :: x   !< Scroll x.
   real(c_float),    intent(in)    :: y   !< Scroll y.

   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_SCROLL)
   ctx%nw_scroll = [x, y]
   endsubroutine ui_set_next_window_scroll

   subroutine set_next_window_child_flags(ctx, flags)
   !< `SetNextWindowChildFlags(flags, true)`.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: flags !< ImGuiChildFlags.

   if (iand(ctx%nw_has, UI_NWD_HAS_CHILD_FLAGS) == 0_int32) then
      ctx%nw_child_flags_set = 0_int32
      ctx%nw_child_flags_clear = 0_int32
   endif
   ctx%nw_child_flags_set = ior(ctx%nw_child_flags_set, flags)
   ctx%nw_child_flags_clear = iand(ctx%nw_child_flags_clear, not(flags))
   ctx%nw_has = ior(ctx%nw_has, UI_NWD_HAS_CHILD_FLAGS)
   endsubroutine set_next_window_child_flags

   ! window state setters

   subroutine ui_set_window_pos(ctx, w, x, y, cond)
   !< `SetWindowPos(window, pos, cond)`: truncated; the cursor moved along.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: w    !< Window.
   real(c_float),    intent(in)    :: x    !< Abscissa.
   real(c_float),    intent(in)    :: y    !< Ordinate.
   integer(int32),   intent(in)    :: cond !< ImGuiCond (0: always).
   real(c_float)                   :: old(2) !< Previous position.
   real(c_float)                   :: off(2) !< Offset.

   associate(win => ctx%windows(w))
   if (cond /= 0_int32 .and. iand(win%set_pos_allow, cond) == 0_int32) return
   win%set_pos_allow = iand(win%set_pos_allow, not(CONDS_ONCE))
   win%set_pos_val = FLT_MAX
   old = win%pos
   win%pos = [im_trunc(x), im_trunc(y)]
   off = win%pos - old
   if (off(1) == 0.0_c_float .and. off(2) == 0.0_c_float) return
   endassociate
   call ui_mark_ini_dirty(ctx, w)
   associate(win => ctx%windows(w))
   win%cursor_pos = win%cursor_pos + off
   win%cursor_max_pos = win%cursor_max_pos + off
   win%ideal_max_pos = win%ideal_max_pos + off
   win%cursor_start_pos = win%cursor_start_pos + off
   endassociate
   endsubroutine ui_set_window_pos

   subroutine ui_set_window_size(ctx, w, sx, sy, cond)
   !< `SetWindowSize(window, size, cond)`: <= 0 on an axis auto-fits it.
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: w    !< Window.
   real(c_float),    intent(in)    :: sx   !< Width.
   real(c_float),    intent(in)    :: sy   !< Height.
   integer(int32),   intent(in)    :: cond !< ImGuiCond (0: always).
   real(c_float)                   :: old(2) !< Previous full size.
   logical                         :: fit  !< Auto-fit allowed.

   associate(win => ctx%windows(w))
   if (cond /= 0_int32 .and. iand(win%set_size_allow, cond) == 0_int32) return
   win%set_size_allow = iand(win%set_size_allow, not(CONDS_ONCE))
   fit = iand(win%flags, ImGuiWindowFlags_ChildWindow) == 0_int32 .or. win%appearing .or. &
         iand(win%child_flags, ImGuiChildFlags_AlwaysAutoResize) /= 0_int32
   if (fit) win%auto_fit_frames_x = merge(2_int32, 0_int32, sx <= 0.0_c_float)
   if (fit) win%auto_fit_frames_y = merge(2_int32, 0_int32, sy <= 0.0_c_float)
   old = win%size_full
   if (sx <= 0.0_c_float) then
      win%auto_fit_only_grows = .false.
   else
      win%size_full(1) = im_trunc(sx)
   endif
   if (sy <= 0.0_c_float) then
      win%auto_fit_only_grows = .false.
   else
      win%size_full(2) = im_trunc(sy)
   endif
   fit = old(1) /= win%size_full(1) .or. old(2) /= win%size_full(2)
   endassociate
   if (fit) call ui_mark_ini_dirty(ctx, w)
   endsubroutine ui_set_window_size

   subroutine ui_set_window_collapsed(ctx, w, collapsed, cond)
   !< `SetWindowCollapsed(window, collapsed, cond)`: applied at the next Begin.
   type(ui_context), intent(inout) :: ctx       !< Context.
   integer(int32),   intent(in)    :: w         !< Window.
   logical,          intent(in)    :: collapsed !< Collapsed.
   integer(int32),   intent(in)    :: cond      !< ImGuiCond (0: always).

   associate(win => ctx%windows(w))
   if (cond /= 0_int32 .and. iand(win%set_collapsed_allow, cond) == 0_int32) return
   win%set_collapsed_allow = iand(win%set_collapsed_allow, not(CONDS_ONCE))
   if (win%want_collapse_toggle) win%collapsed = .not. win%collapsed
   win%want_collapse_toggle = win%collapsed .neqv. collapsed
   endassociate
   endsubroutine ui_set_window_collapsed

   subroutine ui_push_clip_rect(ctx, min_x, min_y, max_x, max_y, intersect)
   !< `PushClipRect(min, max, intersect)` on the current window (its draw list's clip stack, the logic's copy).
   type(ui_context), intent(inout) :: ctx       !< Context.
   real(c_float),    intent(in)    :: min_x     !< Min x.
   real(c_float),    intent(in)    :: min_y     !< Min y.
   real(c_float),    intent(in)    :: max_x     !< Max x.
   real(c_float),    intent(in)    :: max_y     !< Max y.
   logical,          intent(in)    :: intersect !< Intersect with the current clip rect.

   call push_clip(ctx%windows(ctx%current_window), min_x, min_y, max_x, max_y, intersect)
   endsubroutine ui_push_clip_rect

   subroutine ui_pop_clip_rect(ctx)
   !< `PopClipRect()` on the current window.
   type(ui_context), intent(inout) :: ctx !< Context.

   call pop_clip(ctx%windows(ctx%current_window))
   endsubroutine ui_pop_clip_rect

   subroutine push_clip(win, min_x, min_y, max_x, max_y, intersect)
   !< `ImDrawList::PushClipRect` and `window->ClipRect = ...back()`: the logic's stack and the window's list (the
   !< rectangle intersected here, pushed as it is).
   type(ui_window), intent(inout) :: win       !< Window.
   real(c_float),   intent(in)    :: min_x     !< Min x.
   real(c_float),   intent(in)    :: min_y     !< Min y.
   real(c_float),   intent(in)    :: max_x     !< Max x.
   real(c_float),   intent(in)    :: max_y     !< Max y.
   logical,         intent(in)    :: intersect !< Intersect with the current one.
   real(c_float)                  :: cr(4)     !< Clip rect.
   real(c_float), allocatable     :: grown(:,:) !< Stack grown.

   cr = [min_x, min_y, max_x, max_y]
   if (intersect .and. win%n_clip > 0_int32) then
      if (cr(1) < win%clip_rect(1)) cr(1) = win%clip_rect(1)
      if (cr(2) < win%clip_rect(2)) cr(2) = win%clip_rect(2)
      if (cr(3) > win%clip_rect(3)) cr(3) = win%clip_rect(3)
      if (cr(4) > win%clip_rect(4)) cr(4) = win%clip_rect(4)
   endif
   cr(3) = im_max(cr(1), cr(3))
   cr(4) = im_max(cr(2), cr(4))
   if (win%n_clip >= size(win%clip_stack, 2, kind=int32)) then
      allocate(grown(4, 2_int32 * size(win%clip_stack, 2, kind=int32)))
      grown(:, 1:win%n_clip) = win%clip_stack(:, 1:win%n_clip)
      call move_alloc(grown, win%clip_stack)
   endif
   win%n_clip = win%n_clip + 1_int32
   win%clip_stack(:, win%n_clip) = cr
   win%clip_rect = cr
   call ui_dl_push_clip_rect(win%draw_list, cr(1), cr(2), cr(3), cr(4), .false.)
   endsubroutine push_clip

   subroutine pop_clip(win)
   !< `ImDrawList::PopClipRect` and `window->ClipRect = ...back()`.
   type(ui_window), intent(inout) :: win !< Window.

   if (win%n_clip > 0_int32) win%n_clip = win%n_clip - 1_int32
   if (win%n_clip > 0_int32) win%clip_rect = win%clip_stack(:, win%n_clip)
   call ui_dl_pop_clip_rect(win%draw_list)
   endsubroutine pop_clip

   ! sizes

   function calc_window_min_size(ctx, w) result(size_min)
   !< `CalcWindowMinSize(window)`.
   type(ui_context), intent(in) :: ctx         !< Context.
   integer(int32),   intent(in) :: w           !< Window.
   real(c_float)                :: size_min(2) !< Least size.

   associate(win => ctx%windows(w))
   if (iand(win%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. iand(win%flags, ImGuiWindowFlags_Popup) == 0_int32) then
      size_min(1) = merge(ctx%style%window_min_size(1), HARD_MIN_SIZE, iand(win%child_flags, ImGuiChildFlags_ResizeX) /= 0_int32)
      size_min(2) = merge(ctx%style%window_min_size(2), HARD_MIN_SIZE, iand(win%child_flags, ImGuiChildFlags_ResizeY) /= 0_int32)
   else
      size_min(1) = merge(ctx%style%window_min_size(1), HARD_MIN_SIZE, &
                          iand(win%flags, ImGuiWindowFlags_AlwaysAutoResize) == 0_int32)
      size_min(2) = merge(ctx%style%window_min_size(2), HARD_MIN_SIZE, &
                          iand(win%flags, ImGuiWindowFlags_AlwaysAutoResize) == 0_int32)
   endif
   size_min(2) = im_max(size_min(2), win%title_bar_height + win%menu_bar_height + &
                        im_max(0.0_c_float, ctx%style%window_rounding - 1.0_c_float))
   endassociate
   endfunction calc_window_min_size

   function calc_window_size_after_constraint(ctx, w, desired_x, desired_y) result(s)
   !< `CalcWindowSizeAfterConstraint(window, size_desired)`: the next window's constraints, then the least size.
   type(ui_context), intent(in) :: ctx       !< Context.
   integer(int32),   intent(in) :: w         !< Window.
   real(c_float),    intent(in) :: desired_x !< Width desired.
   real(c_float),    intent(in) :: desired_y !< Height desired.
   real(c_float)                :: s(2)      !< Size.
   real(c_float)                :: mn(2)     !< Least size.
   real(c_float)                :: cr(4)     !< Constraints.

   s = [desired_x, desired_y]
   if (iand(ctx%nw_has, UI_NWD_HAS_SIZE_CONSTRAINT) /= 0_int32) then
      cr = ctx%nw_size_constraint
      if (cr(1) >= 0.0_c_float .and. cr(3) >= 0.0_c_float) then
         s(1) = im_clamp(s(1), cr(1), cr(3))
      else
         s(1) = ctx%windows(w)%size_full(1)
      endif
      if (cr(2) >= 0.0_c_float .and. cr(4) >= 0.0_c_float) then
         s(2) = im_clamp(s(2), cr(2), cr(4))
      else
         s(2) = ctx%windows(w)%size_full(2)
      endif
      s = im_trunc(s)
   endif
   mn = calc_window_min_size(ctx, w)
   s(1) = im_max(s(1), mn(1))
   s(2) = im_max(s(2), mn(2))
   endfunction calc_window_size_after_constraint

   subroutine calc_window_content_sizes(win, current, ideal)
   !< `CalcWindowContentSizes(window, &current, &ideal)`: last frame's contents.
   type(ui_window), intent(in)    :: win        !< Window.
   real(c_float),   intent(inout) :: current(2) !< Contents size.
   real(c_float),   intent(inout) :: ideal(2)   !< Ideal contents size.
   integer(int32)                 :: a          !< Axis.

   if (win%collapsed .and. win%auto_fit_frames_x <= 0_int32 .and. win%auto_fit_frames_y <= 0_int32) return
   if (win%hidden .and. win%hidden_frames_cannot_skip == 0_int32 .and. win%hidden_frames_can_skip > 0_int32) return
   do a = 1_int32, 2_int32
      if (win%content_size_explicit(a) /= 0.0_c_float) then
         current(a) = win%content_size_explicit(a)
         ideal(a) = win%content_size_explicit(a)
      else
         current(a) = im_trunc64(win%cursor_max_pos(a) - win%cursor_start_pos(a))
         ideal(a) = im_trunc64(im_max(win%cursor_max_pos(a), win%ideal_max_pos(a)) - win%cursor_start_pos(a))
      endif
   enddo
   endsubroutine calc_window_content_sizes

   function calc_window_auto_fit_size(ctx, w, contents_x, contents_y, axis_mask) result(fit)
   !< `CalcWindowAutoFitSize(window, size_contents, axis_mask)`.
   type(ui_context), intent(in) :: ctx        !< Context.
   integer(int32),   intent(in) :: w          !< Window.
   real(c_float),    intent(in) :: contents_x !< Contents width.
   real(c_float),    intent(in) :: contents_y !< Contents height.
   integer(int32),   intent(in) :: axis_mask  !< Axes fitted (1 x, 2 y).
   real(c_float)                :: fit(2)     !< Size fitted.
   real(c_float)                :: deco_w     !< Decoration width without scrollbars.
   real(c_float)                :: deco_h     !< Decoration height without scrollbars.
   real(c_float)                :: pad(2)     !< Padding, both sides.
   real(c_float)                :: desired(2) !< Size desired.
   real(c_float)                :: smax(2)    !< Largest size.
   real(c_float)                :: smin(2)    !< Least size.
   real(c_float)                :: after(2)   !< Fitted size constrained.
   real(c_float)                :: scx        !< Contents width for the scrollbar test.
   real(c_float)                :: scy        !< Contents height for the scrollbar test.
   logical                      :: will_x     !< A horizontal scrollbar is expected.
   logical                      :: will_y     !< A vertical scrollbar is expected.
   integer(int32)               :: fl         !< Window flags.

   associate(win => ctx%windows(w))
   fl = win%flags
   deco_w = win%deco_outer_x1 + win%deco_outer_x2 - win%scrollbar_sizes(1)
   deco_h = win%deco_outer_y1 + win%deco_outer_y2 - win%scrollbar_sizes(2)
   pad = win%window_padding * 2.0_c_float
   if (iand(axis_mask, 1_int32) /= 0_int32) then
      desired(1) = contents_x + pad(1) + deco_w
   else
      desired(1) = win%size(1)
   endif
   if (iand(axis_mask, 2_int32) /= 0_int32) then
      desired(2) = contents_y + pad(2) + deco_h
   else
      desired(2) = win%size(2)
   endif
   smax = FLT_MAX
   if (iand(fl, ImGuiWindowFlags_ChildWindow) == 0_int32 .or. iand(fl, ImGuiWindowFlags_Popup) /= 0_int32) then
      smax(1) = ctx%work_size(1) - ctx%style%display_safe_area_padding(1) * 2.0_c_float
      smax(2) = ctx%work_size(2) - ctx%style%display_safe_area_padding(2) * 2.0_c_float
   endif
   if (iand(fl, ImGuiWindowFlags_Tooltip) /= 0_int32) then
      fit(1) = im_min(desired(1), smax(1))
      fit(2) = im_min(desired(2), smax(2))
      return
   endif
   smin = calc_window_min_size(ctx, w)
   fit(1) = im_clamp(desired(1), im_min(smin(1), smax(1)), smax(1))
   fit(2) = im_clamp(desired(2), im_min(smin(2), smax(2)), smax(2))
   after = calc_window_size_after_constraint(ctx, w, fit(1), fit(2))
   scx = win%content_size(1)
   if (iand(axis_mask, 1_int32) /= 0_int32) scx = contents_x
   scy = win%content_size(2)
   if (iand(axis_mask, 2_int32) /= 0_int32) scy = contents_y
   will_x = (after(1) < scx + pad(1) + deco_w .and. iand(fl, ImGuiWindowFlags_NoScrollbar) == 0_int32 .and. &
             iand(fl, ImGuiWindowFlags_HorizontalScrollbar) /= 0_int32) .or. &
            iand(fl, ImGuiWindowFlags_AlwaysHorizontalScrollbar) /= 0_int32
   will_y = (after(2) < scy + pad(2) + deco_h .and. iand(fl, ImGuiWindowFlags_NoScrollbar) == 0_int32) .or. &
            iand(fl, ImGuiWindowFlags_AlwaysVerticalScrollbar) /= 0_int32
   if (will_x) fit(2) = fit(2) + ctx%style%scrollbar_size
   if (will_y) fit(1) = fit(1) + ctx%style%scrollbar_size
   endassociate
   endfunction calc_window_auto_fit_size

   subroutine calc_resize_pos_size_from_any_corner(ctx, w, target_x, target_y, norm_x, norm_y, out_pos, out_size)
   !< `CalcResizePosSizeFromAnyCorner(window, corner_target, corner_norm, &out_pos, &out_size)`.
   type(ui_context), intent(in)  :: ctx         !< Context.
   integer(int32),   intent(in)  :: w           !< Window.
   real(c_float),    intent(in)  :: target_x    !< Corner target x.
   real(c_float),    intent(in)  :: target_y    !< Corner target y.
   real(c_float),    intent(in)  :: norm_x      !< Corner (0 left, 1 right).
   real(c_float),    intent(in)  :: norm_y      !< Corner (0 top, 1 bottom).
   real(c_float),    intent(out) :: out_pos(2)  !< Position.
   real(c_float),    intent(out) :: out_size(2) !< Size.
   real(c_float)                 :: t(2)        !< Corner target.
   real(c_float)                 :: lim(4)      !< Parent's limit.
   real(c_float)                 :: br(2)       !< Bottom-right.
   real(c_float)                 :: pmin(2)     !< Top-left expected.
   real(c_float)                 :: pmax(2)     !< Bottom-right expected.
   real(c_float)                 :: se(2)       !< Size expected.
   real(c_float)                 :: sc(2)       !< Size constrained.
   real(c_float)                 :: ex          !< Expansion x.
   real(c_float)                 :: ey          !< Expansion y.
   integer(int32)                :: p           !< Parent.
   integer(int32)                :: pf          !< Parent's flags.

   t = [target_x, target_y]
   associate(win => ctx%windows(w))
   if (iand(win%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32) then
      p = win%parent
      pf = ctx%windows(p)%flags
      lim = ctx%windows(p)%inner_rect
      ex = -im_max(ctx%windows(p)%window_padding(1), ctx%windows(p)%window_border_size)
      ey = -im_max(ctx%windows(p)%window_padding(2), ctx%windows(p)%window_border_size)
      lim(1) = lim(1) - ex
      lim(2) = lim(2) - ey
      lim(3) = lim(3) + ex
      lim(4) = lim(4) + ey
      if (iand(pf, ior(ImGuiWindowFlags_HorizontalScrollbar, ImGuiWindowFlags_AlwaysHorizontalScrollbar)) == 0_int32 .or. &
          iand(pf, ImGuiWindowFlags_NoScrollbar) /= 0_int32) t(1) = im_clamp(t(1), lim(1), lim(3))
      if (iand(pf, ImGuiWindowFlags_NoScrollbar) /= 0_int32) t(2) = im_clamp(t(2), lim(2), lim(4))
   endif
   pmin(1) = t(1) + (win%pos(1) - t(1)) * norm_x
   pmin(2) = t(2) + (win%pos(2) - t(2)) * norm_y
   br = win%pos + win%size
   pmax(1) = br(1) + (t(1) - br(1)) * norm_x
   pmax(2) = br(2) + (t(2) - br(2)) * norm_y
   endassociate
   se = pmax - pmin
   sc = calc_window_size_after_constraint(ctx, w, se(1), se(2))
   out_pos = pmin
   if (norm_x == 0.0_c_float) out_pos(1) = out_pos(1) - (sc(1) - se(1))
   if (norm_y == 0.0_c_float) out_pos(2) = out_pos(2) - (sc(2) - se(2))
   out_size = sc
   endsubroutine calc_resize_pos_size_from_any_corner

   pure function resize_border_rect(win, border, perp_padding, thickness) result(r)
   !< `GetResizeBorderRect(window, border_n, perp_padding, thickness)` (0 left, 1 right, 2 up, 3 down).
   type(ui_window), intent(in) :: win          !< Window.
   integer(int32),  intent(in) :: border       !< Border.
   real(c_float),   intent(in) :: perp_padding !< Padding along the border.
   real(c_float),   intent(in) :: thickness    !< Half thickness.
   real(c_float)               :: r(4)         !< Rect.
   real(c_float)               :: wr(4)        !< Window rect.

   wr = ui_window_rect(win)
   if (thickness == 0.0_c_float) then
      wr(3) = wr(3) - 1.0_c_float
      wr(4) = wr(4) - 1.0_c_float
   endif
   select case (border)
   case (0)
      r = [wr(1) - thickness, wr(2) + perp_padding, wr(1) + thickness, wr(4) - perp_padding]
   case (1)
      r = [wr(3) - thickness, wr(2) + perp_padding, wr(3) + thickness, wr(4) - perp_padding]
   case (2)
      r = [wr(1) + perp_padding, wr(2) - thickness, wr(3) - perp_padding, wr(2) + thickness]
   case default
      r = [wr(1) + perp_padding, wr(4) - thickness, wr(3) - perp_padding, wr(4) + thickness]
   endselect
   endfunction resize_border_rect

   function update_window_manual_resize(ctx, w, border_hovered, border_held, grip_count, grip_col, visibility_rect) &
      result(fit_mask)
   !< `UpdateWindowManualResize(...)`: the resize grips and borders as items; a drag resizes, a double click fits; the
   !< grips' colours (0: not drawn; the lower-right one shown on a root window before it is hovered).
   type(ui_context),   intent(inout) :: ctx                !< Context.
   integer(int32),     intent(in)    :: w                  !< Window.
   integer(int32),     intent(inout) :: border_hovered     !< Border hovered (-1: none).
   integer(int32),     intent(inout) :: border_held        !< Border held (-1: none).
   integer(int32),     intent(in)    :: grip_count         !< Grips.
   integer(c_int32_t), intent(inout) :: grip_col(4)        !< Grips' colours (`resize_grip_col`).
   real(c_float),      intent(in)    :: visibility_rect(4) !< Rect the window must stay in.
   integer(int32)                  :: fit_mask           !< Axes auto-fitted (1 x, 2 y).
   real(c_float), parameter :: GRIP_CORNER(2, 0:1) = & !< CornerPosN.
                               reshape([1.0_c_float, 1.0_c_float, 0.0_c_float, 1.0_c_float], [2, 2])
   real(c_float), parameter :: GRIP_INNER(2, 0:1) = & !< InnerDir.
                               reshape([-1.0_c_float, -1.0_c_float, 1.0_c_float, -1.0_c_float], [2, 2])
   real(c_float), parameter :: SEG_MIN(2, 0:3) = & !< ImMin(SegmentN1, SegmentN2).
                               reshape([0.0_c_float, 0.0_c_float, 1.0_c_float, 0.0_c_float, &
                                        0.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float], [2, 4])
   real(c_float)  :: grip_draw   !< Grip drawn size.
   real(c_float)  :: inner       !< Grip hover size inside.
   real(c_float)  :: outer       !< Grip hover size outside.
   real(c_float)  :: clamp(4)    !< Clamp rect.
   real(c_float)  :: pos_t(2)    !< Position target.
   real(c_float)  :: size_t(2)   !< Size target.
   real(c_float)  :: corner(2)   !< Grip's corner.
   real(c_float)  :: br(2)       !< Window's bottom-right.
   real(c_float)  :: rr(4)       !< Hover rect.
   real(c_float)  :: tmp         !< Swap.
   real(c_float)  :: fit(2)      !< Size auto-fitted.
   real(c_float)  :: cmin(2)     !< Clamp min.
   real(c_float)  :: cmax(2)     !< Clamp max.
   real(c_float)  :: ct(2)       !< Corner target.
   real(c_float)  :: la(2)       !< Lerp's start.
   real(c_float)  :: lb(2)       !< Lerp's end.
   real(c_float)  :: bt(2)       !< Border target.
   real(c_float)  :: bcurr(2)    !< Border's current position.
   real(c_float)  :: rel         !< Relative target.
   real(c_float)  :: abso        !< Absolute target.
   real(c_float)  :: old_pos(2)  !< Position before.
   real(c_float)  :: old_size(2) !< Full size before.
   real(c_float)  :: sc(2)       !< Size constrained.
   integer(int32) :: n           !< Grip or border.
   integer(int32) :: mask        !< Borders resizable.
   integer(int32) :: axis        !< Axis of a border (1 x, 2 y).
   integer(int32) :: id          !< Item ID.
   integer(int32) :: fl          !< Window flags.
   logical        :: hovered     !< Hovered.
   logical        :: held        !< Held.
   logical        :: from_title  !< The window moves from its title bar only.
   logical        :: visible     !< ItemAdd's result.
   logical        :: pressed     !< ButtonBehavior's result.
   logical        :: ignore      !< Ignore the resize.
   logical        :: scrolled    !< Just scrolled by the wheel.

   fit_mask = 0_int32
   fl = ctx%windows(w)%flags
   if (iand(fl, ImGuiWindowFlags_NoResize) /= 0_int32 .or. ctx%windows(w)%auto_fit_frames_x > 0_int32 .or. &
       ctx%windows(w)%auto_fit_frames_y > 0_int32) return
   if (iand(fl, ImGuiWindowFlags_AlwaysAutoResize) /= 0_int32 .and. &
       iand(ctx%windows(w)%child_flags, ior(ImGuiChildFlags_ResizeX, ImGuiChildFlags_ResizeY)) == 0_int32) return
   if (.not. ctx%windows(w)%was_active) return
   grip_draw = im_trunc(im_max(ctx%font_size * 1.35_c_float, &
                               ctx%windows(w)%window_rounding + 1.0_c_float + ctx%font_size * 0.2_c_float))
   inner = 0.0_c_float
   if (grip_count > 0_int32) inner = im_trunc(grip_draw * 0.75_c_float)
   outer = ctx%windows_border_hover_padding
   clamp = visibility_rect
   from_title = iand(ctx%windows(w)%bg_click_flags, BG_CLICK_MOVE) == 0_int32 .and. &
                iand(fl, ImGuiWindowFlags_NoTitleBar) == 0_int32
   if (from_title) clamp(2) = clamp(2) - ctx%windows(w)%title_bar_height
   pos_t = FLT_MAX
   size_t = FLT_MAX
   ctx%windows(w)%clip_rect = [0.0_c_float, 0.0_c_float, ctx%display_size(1), ctx%display_size(2)]
   ctx%windows(w)%nav_layer_current = UI_LAYER_MENU
   call ids_push_str(ctx%windows(w)%ids, '#RESIZE')
   do n = 0_int32, grip_count - 1_int32
      br = ctx%windows(w)%pos + ctx%windows(w)%size
      corner(1) = ctx%windows(w)%pos(1) + (br(1) - ctx%windows(w)%pos(1)) * GRIP_CORNER(1, n)
      corner(2) = ctx%windows(w)%pos(2) + (br(2) - ctx%windows(w)%pos(2)) * GRIP_CORNER(2, n)
      rr(1) = corner(1) - GRIP_INNER(1, n) * outer
      rr(2) = corner(2) - GRIP_INNER(2, n) * outer
      rr(3) = corner(1) + GRIP_INNER(1, n) * inner
      rr(4) = corner(2) + GRIP_INNER(2, n) * inner
      if (rr(1) > rr(3)) then
         tmp = rr(1)
         rr(1) = rr(3)
         rr(3) = tmp
      endif
      if (rr(2) > rr(4)) then
         tmp = rr(2)
         rr(2) = rr(4)
         rr(4) = tmp
      endif
      id = ids_get_int(ctx%windows(w)%ids, n)
      visible = ui_item_add(ctx, rr, id, ImGuiItemFlags_NoNav)
      pressed = ui_button_behavior(ctx, rr, id, hovered, held, ior(ImGuiButtonFlags_FlattenChildren, ImGuiButtonFlags_NoNavFocus))
      if (hovered .or. held) &
         call ui_set_mouse_cursor(ctx, merge(ImGuiMouseCursor_ResizeNESW, ImGuiMouseCursor_ResizeNWSE, iand(n, 1_int32) /= 0_int32))
      if (held .and. ctx%io%mouse_double_clicked(0)) then
         fit = calc_window_auto_fit_size(ctx, w, ctx%windows(w)%content_size_ideal(1), ctx%windows(w)%content_size_ideal(2), &
                                         3_int32)
         size_t = calc_window_size_after_constraint(ctx, w, fit(1), fit(2))
         fit_mask = 3_int32
         call ui_clear_active_id(ctx)
      elseif (held) then
         cmin(1) = merge(clamp(1), -FLT_MAX, GRIP_CORNER(1, n) == 1.0_c_float)
         cmin(2) = merge(clamp(2), -FLT_MAX, GRIP_CORNER(2, n) == 1.0_c_float .or. &
                                             (GRIP_CORNER(2, n) == 0.0_c_float .and. from_title))
         cmax(1) = merge(clamp(3), FLT_MAX, GRIP_CORNER(1, n) == 0.0_c_float)
         cmax(2) = merge(clamp(4), FLT_MAX, GRIP_CORNER(2, n) == 0.0_c_float)
         la = GRIP_INNER(:, n) * outer
         lb = GRIP_INNER(:, n) * (-inner)
         ct(1) = ctx%io%mouse_pos(1) - ctx%active_id_click_offset(1) + (la(1) + (lb(1) - la(1)) * GRIP_CORNER(1, n))
         ct(2) = ctx%io%mouse_pos(2) - ctx%active_id_click_offset(2) + (la(2) + (lb(2) - la(2)) * GRIP_CORNER(2, n))
         ct(1) = im_clamp(ct(1), cmin(1), cmax(1))
         ct(2) = im_clamp(ct(2), cmin(2), cmax(2))
         call calc_resize_pos_size_from_any_corner(ctx, w, ct(1), ct(2), GRIP_CORNER(1, n), GRIP_CORNER(2, n), pos_t, size_t)
      endif
      if (held .or. hovered .or. (n == 0_int32 .and. iand(fl, ImGuiWindowFlags_ChildWindow) == 0_int32)) then
         if (held) then
            grip_col(n + 1_int32) = ui_color_u32(ctx, ImGuiCol_ResizeGripActive)
         elseif (hovered) then
            grip_col(n + 1_int32) = ui_color_u32(ctx, ImGuiCol_ResizeGripHovered)
         else
            grip_col(n + 1_int32) = ui_color_u32(ctx, ImGuiCol_ResizeGrip)
         endif
      endif
   enddo
   mask = 0_int32
   if (iand(fl, ImGuiWindowFlags_ChildWindow) /= 0_int32) then
      if (iand(ctx%windows(w)%child_flags, ImGuiChildFlags_ResizeX) /= 0_int32) mask = ior(mask, 2_int32)
      if (iand(ctx%windows(w)%child_flags, ImGuiChildFlags_ResizeY) /= 0_int32) mask = ior(mask, 8_int32)
   elseif (ctx%config_windows_resize_from_edges) then
      mask = 15_int32
   endif
   do n = 0_int32, 3_int32
      if (iand(mask, ishft(1_int32, n)) == 0_int32) cycle
      axis = merge(1_int32, 2_int32, n == 0_int32 .or. n == 1_int32)
      rr = resize_border_rect(ctx%windows(w), n, inner, ctx%windows_border_hover_padding)
      id = ids_get_int(ctx%windows(w)%ids, n + 4_int32)
      visible = ui_item_add(ctx, rr, id, ImGuiItemFlags_NoNav)
      pressed = ui_button_behavior(ctx, rr, id, hovered, held, ior(ImGuiButtonFlags_FlattenChildren, ImGuiButtonFlags_NoNavFocus))
      if (hovered .and. ctx%hovered_id_timer <= RESIZE_FEEDBACK_TIMER) hovered = .false.
      if (hovered .or. held) &
         call ui_set_mouse_cursor(ctx, merge(ImGuiMouseCursor_ResizeEW, ImGuiMouseCursor_ResizeNS, axis == 1_int32))
      if (held .and. ctx%io%mouse_double_clicked(0)) then
         if (n == 1_int32 .or. n == 3_int32) then
            fit = calc_window_auto_fit_size(ctx, w, ctx%windows(w)%content_size_ideal(1), &
                                            ctx%windows(w)%content_size_ideal(2), ishft(1_int32, axis - 1_int32))
            sc = calc_window_size_after_constraint(ctx, w, fit(1), fit(2))
            size_t(axis) = sc(axis)
            fit_mask = ior(fit_mask, ishft(1_int32, axis - 1_int32))
            hovered = .false.
            held = .false.
         endif
         call ui_clear_active_id(ctx)
      elseif (held) then
         scrolled = .false.
         if (ctx%wheeling_window /= 0_int32 .and. ctx%wheeling_scrolled_frame == ctx%frame_count) &
            scrolled = ui_is_window_child_of(ctx, w, ctx%wheeling_window, .false.)
         if (ctx%active_id_is_just_activated .or. scrolled) then
            ctx%resize_border_expected_rect = rr
            ctx%resize_relative_mode = .false.
         endif
         if (iand(fl, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. any(ctx%resize_border_expected_rect /= rr)) &
            ctx%resize_relative_mode = .true.
         bcurr(1) = ctx%windows(w)%pos(1) + SEG_MIN(1, n) * ctx%windows(w)%size(1)
         bcurr(2) = ctx%windows(w)%pos(2) + SEG_MIN(2, n) * ctx%windows(w)%size(2)
         rel = bcurr(axis) + ctx%io%mouse_delta(axis)
         abso = ctx%io%mouse_pos(axis) - ctx%active_id_click_offset(axis) + ctx%windows_border_hover_padding
         bt = ctx%windows(w)%pos
         bt(axis) = abso
         ignore = .false.
         if (ctx%resize_relative_mode) then
            bt(axis) = rel
            if (ctx%io%mouse_delta(axis) == 0.0_c_float .or. &
                ((ctx%io%mouse_delta(axis) > 0.0_c_float) .eqv. (rel > abso))) ignore = .true.
         endif
         cmin(1) = merge(clamp(1), -FLT_MAX, n == ImGuiDir_Right)
         cmin(2) = merge(clamp(2), -FLT_MAX, n == 3_int32 .or. (n == 2_int32 .and. from_title))
         cmax(1) = merge(clamp(3), FLT_MAX, n == ImGuiDir_Left)
         cmax(2) = merge(clamp(4), FLT_MAX, n == 2_int32)
         bt(1) = im_clamp(bt(1), cmin(1), cmax(1))
         bt(2) = im_clamp(bt(2), cmin(2), cmax(2))
         if (.not. ignore) call calc_resize_pos_size_from_any_corner(ctx, w, bt(1), bt(2), SEG_MIN(1, n), SEG_MIN(2, n), &
                                                                    pos_t, size_t)
      endif
      if (hovered) border_hovered = n
      if (held) border_held = n
   enddo
   call ids_pop(ctx%windows(w)%ids)
   ctx%windows(w)%nav_layer_current = UI_LAYER_MAIN
   associate(win => ctx%windows(w))
   old_pos = win%pos
   old_size = win%size_full
   if (size_t(1) /= FLT_MAX .and. (win%size(1) /= size_t(1) .or. win%size_full(1) /= size_t(1))) then
      win%size(1) = size_t(1)
      win%size_full(1) = size_t(1)
   endif
   if (size_t(2) /= FLT_MAX .and. (win%size(2) /= size_t(2) .or. win%size_full(2) /= size_t(2))) then
      win%size(2) = size_t(2)
      win%size_full(2) = size_t(2)
   endif
   ! nested, not `.and.`: Fortran may evaluate both operands, and im_trunc(FLT_MAX) is an invalid conversion (ifx does
   ! evaluate it, a SIGFPE under IEEE invalid halting)
   if (pos_t(1) /= FLT_MAX) then
      if (win%pos(1) /= im_trunc(pos_t(1))) win%pos(1) = im_trunc(pos_t(1))
   endif
   if (pos_t(2) /= FLT_MAX) then
      if (win%pos(2) /= im_trunc(pos_t(2))) win%pos(2) = im_trunc(pos_t(2))
   endif
   ignore = old_pos(1) /= win%pos(1) .or. old_pos(2) /= win%pos(2) .or. old_size(1) /= win%size_full(1) .or. &
            old_size(2) /= win%size_full(2)
   endassociate
   if (ignore) call ui_mark_ini_dirty(ctx, w)
   if (border_held /= -1_int32) &
      ctx%resize_border_expected_rect = resize_border_rect(ctx%windows(w), border_held, inner, ctx%windows_border_hover_padding)
   endfunction update_window_manual_resize

   ! scrolling

   function ui_calc_next_scroll(win) result(scroll)
   !< `CalcNextScrollFromScrollTargetAndClamp(window)`.
   type(ui_window), intent(in) :: win       !< Window.
   real(c_float)               :: scroll(2) !< Scroll.
   real(c_float)               :: deco(2)   !< Decorations.
   real(c_float)               :: ratio     !< Centre ratio.
   real(c_float)               :: tgt       !< Target.
   real(c_float)               :: smax      !< Snap max.
   integer(int32)              :: a         !< Axis.

   scroll = win%scroll
   deco(1) = win%deco_outer_x1 + win%deco_inner_x1 + win%deco_outer_x2
   deco(2) = win%deco_outer_y1 + win%deco_inner_y1 + win%deco_outer_y2
   do a = 1_int32, 2_int32
      if (win%scroll_target(a) < FLT_MAX) then
         ratio = win%scroll_target_center_ratio(a)
         tgt = win%scroll_target(a)
         if (win%scroll_target_edge_snap_dist(a) > 0.0_c_float) then
            smax = win%scroll_max(a) + win%size_full(a) - deco(a)
            if (tgt <= 0.0_c_float + win%scroll_target_edge_snap_dist(a)) then
               tgt = 0.0_c_float + (tgt - 0.0_c_float) * ratio
            elseif (tgt >= smax - win%scroll_target_edge_snap_dist(a)) then
               tgt = tgt + (smax - tgt) * ratio
            endif
         endif
         scroll(a) = tgt - ratio * (win%size_full(a) - deco(a))
      endif
      scroll(a) = im_round_positive64(im_max(scroll(a), 0.0_c_float))
      if (.not. win%collapsed .and. .not. win%skip_items) scroll(a) = im_min(scroll(a), win%scroll_max(a))
   enddo
   endfunction ui_calc_next_scroll

   ! popups' placement

   pure function ui_get_popup_allowed_extent_rect(ctx) result(r)
   !< `GetPopupAllowedExtentRect(window)`: the main viewport's rect (not its work area) less the display safe area
   !< padding (on an axis wider than twice the padding).
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: r(4) !< Rect.
   real(c_float)                :: p(2) !< Padding.

   r = [0.0_c_float, 0.0_c_float, ctx%display_size(1), ctx%display_size(2)]
   p = ctx%style%display_safe_area_padding
   if (r(3) - r(1) > p(1) * 2.0_c_float) then
      r(1) = r(1) + p(1)
      r(3) = r(3) - p(1)
   endif
   if (r(4) - r(2) > p(2) * 2.0_c_float) then
      r(2) = r(2) + p(2)
      r(4) = r(4) - p(2)
   endif
   endfunction ui_get_popup_allowed_extent_rect

   function ui_find_best_window_pos_for_popup_ex(ref_pos, size, last_dir, r_outer, r_avoid, policy) result(pos)
   !< `FindBestWindowPosForPopupEx(ref_pos, size, &last_dir, r_outer, r_avoid, policy)`: a position for a popup of
   !< `size` in `r_outer` avoiding `r_avoid`, trying the last direction first (`UI_POPUP_POLICY_COMBO_BOX`: down, right,
   !< left, up with a connecting edge; `UI_POPUP_POLICY_DEFAULT` and `UI_POPUP_POLICY_TOOLTIP`: right, down, up, left).
   real(c_float),  intent(in)    :: ref_pos(2) !< Reference position.
   real(c_float),  intent(in)    :: size(2)    !< Popup's size.
   integer(int32), intent(inout) :: last_dir   !< Direction used last (`ImGuiDir`, -1: none); the one used.
   real(c_float),  intent(in)    :: r_outer(4) !< Rect to stay within.
   real(c_float),  intent(in)    :: r_avoid(4) !< Rect to avoid.
   integer(int32), intent(in)    :: policy     !< `UI_POPUP_POLICY_*`.
   real(c_float)                 :: pos(2)     !< Position.
   integer(int32), parameter     :: ORDER_COMBO(0:3) = [ImGuiDir_Down, ImGuiDir_Right, ImGuiDir_Left, ImGuiDir_Up] !< ..
   integer(int32), parameter     :: ORDER_DEFAULT(0:3) = [ImGuiDir_Right, ImGuiDir_Down, ImGuiDir_Up, ImGuiDir_Left] !< ..
   real(c_float)                 :: base(2)    !< Reference position clamped.
   real(c_float)                 :: avail_w    !< Width available.
   real(c_float)                 :: avail_h    !< Height available.
   real(c_float)                 :: ax         !< Avail's left or right bound.
   real(c_float)                 :: ay         !< Avail's top or bottom bound.
   integer(int32)                :: n          !< Counter.
   integer(int32)                :: dir        !< Direction.

   base(1) = im_clamp(ref_pos(1), r_outer(1), r_outer(3) - size(1))
   base(2) = im_clamp(ref_pos(2), r_outer(2), r_outer(4) - size(2))
   if (policy == UI_POPUP_POLICY_COMBO_BOX) then
      do n = merge(-1_int32, 0_int32, last_dir /= ImGuiDir_None), 3_int32
         if (n == -1_int32) then
            dir = last_dir
         else
            dir = ORDER_COMBO(n)
            if (dir == last_dir) cycle
         endif
         pos = 0.0_c_float
         if (dir == ImGuiDir_Down) pos = [r_avoid(1), r_avoid(4)]
         if (dir == ImGuiDir_Right) pos = [r_avoid(1), r_avoid(2) - size(2)]
         if (dir == ImGuiDir_Left) pos = [r_avoid(3) - size(1), r_avoid(4)]
         if (dir == ImGuiDir_Up) pos = [r_avoid(3) - size(1), r_avoid(2) - size(2)]
         if (.not. (pos(1) >= r_outer(1) .and. pos(2) >= r_outer(2) .and. pos(1) + size(1) <= r_outer(3) .and. &
                    pos(2) + size(2) <= r_outer(4))) cycle
         last_dir = dir
         return
      enddo
   endif
   if (policy == UI_POPUP_POLICY_TOOLTIP .or. policy == UI_POPUP_POLICY_DEFAULT) then
      do n = merge(-1_int32, 0_int32, last_dir /= ImGuiDir_None), 3_int32
         if (n == -1_int32) then
            dir = last_dir
         else
            dir = ORDER_DEFAULT(n)
            if (dir == last_dir) cycle
         endif
         ax = r_outer(3) ! not merge() of reals (nvfortran -Munixlogical, see the scrollbars)
         if (dir == ImGuiDir_Left) ax = r_avoid(1)
         ay = r_outer(1)
         if (dir == ImGuiDir_Right) ay = r_avoid(3)
         avail_w = ax - ay
         ax = r_outer(4)
         if (dir == ImGuiDir_Up) ax = r_avoid(2)
         ay = r_outer(2)
         if (dir == ImGuiDir_Down) ay = r_avoid(4)
         avail_h = ax - ay
         if (avail_w < size(1) .and. (dir == ImGuiDir_Left .or. dir == ImGuiDir_Right)) cycle
         if (avail_h < size(2) .and. (dir == ImGuiDir_Up .or. dir == ImGuiDir_Down)) cycle
         if (dir == ImGuiDir_Left) then
            pos(1) = r_avoid(1) - size(1)
         elseif (dir == ImGuiDir_Right) then
            pos(1) = r_avoid(3)
         else
            pos(1) = base(1)
         endif
         if (dir == ImGuiDir_Up) then
            pos(2) = r_avoid(2) - size(2)
         elseif (dir == ImGuiDir_Down) then
            pos(2) = r_avoid(4)
         else
            pos(2) = base(2)
         endif
         pos(1) = im_max(pos(1), r_outer(1))
         pos(2) = im_max(pos(2), r_outer(2))
         last_dir = dir
         return
      enddo
   endif
   ! not enough room: the tooltip off the cursor, else within the display
   last_dir = ImGuiDir_None
   if (policy == UI_POPUP_POLICY_TOOLTIP) then
      pos = ref_pos + 2.0_c_float
      return
   endif
   pos(1) = im_max(im_min(ref_pos(1) + size(1), r_outer(3)) - size(1), r_outer(1))
   pos(2) = im_max(im_min(ref_pos(2) + size(2), r_outer(4)) - size(2), r_outer(2))
   endfunction ui_find_best_window_pos_for_popup_ex

   function find_best_window_pos_for_popup(ctx, w) result(pos)
   !< `FindBestWindowPosForPopup(window)`: a child menu beside its parent menu (below its parent's menu bar), a popup
   !< near where it opened, a tooltip off the mouse (the keyboard's cursor: below the focused item).
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: w          !< Popup window.
   real(c_float)                   :: pos(2)     !< Position.
   real(c_float)                   :: r_outer(4) !< Rect allowed.
   real(c_float)                   :: r_avoid(4) !< Rect avoided.
   real(c_float)                   :: overlap    !< Overlap with the parent menu.
   real(c_float)                   :: ref(2)     !< Reference position.
   real(c_float)                   :: sc         !< Mouse cursor scale.
   integer(int32)                  :: p          !< Parent.

   r_outer = ui_get_popup_allowed_extent_rect(ctx)
   associate(win => ctx%windows(w))
   if (iand(win%flags, ImGuiWindowFlags_ChildMenu) /= 0_int32) then
      p = win%parent
      overlap = ctx%style%item_inner_spacing(1)
      if (ctx%windows(p)%menu_bar_appending) then
         r_avoid = [-FLT_MAX, ctx%windows(p)%clip_rect(2), FLT_MAX, ctx%windows(p)%clip_rect(4)]
      else
         r_avoid = [ctx%windows(p)%pos(1) + overlap, -FLT_MAX, &
                    ctx%windows(p)%pos(1) + ctx%windows(p)%size(1) - overlap - ctx%windows(p)%scrollbar_sizes(1), FLT_MAX]
      endif
      pos = ui_find_best_window_pos_for_popup_ex(win%pos, win%size, win%auto_pos_last_direction, r_outer, r_avoid, &
                                                  UI_POPUP_POLICY_DEFAULT)
   elseif (iand(win%flags, ImGuiWindowFlags_Popup) /= 0_int32) then
      r_avoid = [win%pos(1), win%pos(2), win%pos(1), win%pos(2)]
      pos = ui_find_best_window_pos_for_popup_ex(win%pos, win%size, win%auto_pos_last_direction, r_outer, r_avoid, &
                                                  UI_POPUP_POLICY_DEFAULT)
   else ! a tooltip
      sc = ctx%style%mouse_cursor_scale
      ref = tooltip_ref_pos(ctx)
      if (ctx%io%mouse_source == MOUSE_SOURCE_TOUCH .and. tooltip_ref_from_mouse(ctx)) then
         pos = ref + TOOLTIP_OFFSET_TOUCH * sc - TOOLTIP_PIVOT_TOUCH * win%size
         if (pos(1) >= r_outer(1) .and. pos(2) >= r_outer(2) .and. pos(1) + win%size(1) <= r_outer(3) .and. &
             pos(2) + win%size(2) <= r_outer(4)) return
      endif
      pos = ref + TOOLTIP_OFFSET_MOUSE * sc
      if (ctx%nav_cursor_visible .and. ctx%nav_highlight_item_under_nav) then ! io.ConfigNavMoveSetMousePos: false
         r_avoid = [ref(1) - 16.0_c_float, ref(2) - 8.0_c_float, ref(1) + 16.0_c_float, ref(2) + 8.0_c_float]
      else
         r_avoid = [ref(1) - 16.0_c_float, ref(2) - 8.0_c_float, ref(1) + 24.0_c_float * sc, ref(2) + 24.0_c_float * sc]
      endif
      pos = ui_find_best_window_pos_for_popup_ex(pos, win%size, win%auto_pos_last_direction, r_outer, r_avoid, &
                                                  UI_POPUP_POLICY_TOOLTIP)
   endif
   endassociate
   endfunction find_best_window_pos_for_popup

   pure function tooltip_ref_from_mouse(ctx) result(yes)
   !< `NavCalcPreferredRefPosSource(ImGuiWindowFlags_Tooltip) == ImGuiInputSource_Mouse`.
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< The mouse is the reference.

   yes = .not. ctx%nav_cursor_visible .or. .not. ctx%nav_highlight_item_under_nav .or. ctx%nav_window == 0_int32
   endfunction tooltip_ref_from_mouse

   function tooltip_ref_pos(ctx) result(p)
   !< `NavCalcPreferredRefPos(ImGuiWindowFlags_Tooltip)`: the mouse (+ 1 in x), or below the focused item's left.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: p(2) !< Position.
   real(c_float)                :: r(4) !< Reference rect.
   real(c_float)                :: ns(2) !< Next scroll.
   integer(int32)               :: w    !< Focused window.

   if (tooltip_ref_from_mouse(ctx)) then
      if (io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))) then
         p = ctx%io%mouse_pos
      else
         p = ctx%mouse_last_valid_pos
      endif
      p(1) = p(1) + 1.0_c_float
      return
   endif
   w = ctx%nav_window
   associate(win => ctx%windows(w))
   r = win%nav_rect_rel(:, ctx%nav_layer)
   r = [r(1) + win%cursor_start_pos(1), r(2) + win%cursor_start_pos(2), r(3) + win%cursor_start_pos(1), &
        r(4) + win%cursor_start_pos(2)]
   if (win%last_frame_active /= ctx%frame_count .and. (win%scroll_target(1) /= FLT_MAX .or. &
                                                       win%scroll_target(2) /= FLT_MAX)) then
      ns = ui_calc_next_scroll(win)
      r = r + [win%scroll(1) - ns(1), win%scroll(2) - ns(2), win%scroll(1) - ns(1), win%scroll(2) - ns(2)]
   endif
   endassociate
   p(1) = r(1) + im_min(ctx%style%frame_padding(1) * 4.0_c_float, r(3) - r(1))
   p(2) = r(4) - im_min(ctx%style%frame_padding(2), r(4) - r(2))
   p(1) = im_clamp(p(1), 0.0_c_float, ctx%display_size(1))
   p(2) = im_clamp(p(2), 0.0_c_float, ctx%display_size(2))
   p = im_trunc(p)
   endfunction tooltip_ref_pos

   ! tooltips (P22)

   function ui_begin_tooltip(ctx) result(shown)
   !< `BeginTooltip()`: a tooltip window begun at the mouse; `ui_end_tooltip` follows (always true).
   type(ui_context), intent(inout) :: ctx   !< Context.
   logical                         :: shown !< Begun.

   shown = ui_begin_tooltip_ex(ctx, 0_int32, 0_int32)
   endfunction ui_begin_tooltip

   function ui_begin_item_tooltip(ctx) result(shown)
   !< `BeginItemTooltip()`: a tooltip begun when the last item is hovered for a tooltip (`IsItemHovered(ForTooltip)`:
   !< the style's stationary and short delays); `ui_end_tooltip` only when true.
   type(ui_context), intent(inout) :: ctx   !< Context.
   logical                         :: shown !< Begun.

   shown = .false.
   if (.not. ui_is_item_hovered(ctx, ImGuiHoveredFlags_ForTooltip)) return
   shown = ui_begin_tooltip_ex(ctx, 0_int32, 0_int32)
   endfunction ui_begin_item_tooltip

   function ui_begin_tooltip_ex(ctx, tooltip_flags, extra_window_flags) result(shown)
   !< `BeginTooltipEx(tooltip_flags, extra_window_flags)`: the window `##Tooltip_%02d` (a drag and drop's:
   !< `##Tooltip_DragDrop_%02d`, placed off the mouse, its background at 60% of the popups'); `UI_TOOLTIP_OVERRIDE_PREVIOUS`
   !< hides the tooltip begun before this frame and begins the next one (always true).
   type(ui_context), intent(inout) :: ctx                !< Context.
   integer(int32),   intent(in)    :: tooltip_flags      !< ImGuiTooltipFlags.
   integer(int32),   intent(in)    :: extra_window_flags !< ImGuiWindowFlags.
   logical                         :: shown              !< Begun.
   integer(int32)                  :: tf                 !< Tooltip flags.
   integer(int32)                  :: pw                 !< The previous tooltip.
   integer(int32)                  :: fl                 !< Window flags.
   real(c_float)                   :: p(2)               !< Position.
   logical                         :: dd                 !< A drag and drop's tooltip.
   logical                         :: vis                !< Begin's result.
   character(len=40)               :: name               !< Window name.

   tf = tooltip_flags
   dd = ctx%drag_drop_within_source .or. ctx%drag_drop_within_target
   if (dd) then
      if (iand(ctx%nw_has, UI_NWD_HAS_POS) == 0_int32) then
         if (ctx%io%mouse_source == MOUSE_SOURCE_TOUCH) then
            p = ctx%io%mouse_pos + TOOLTIP_OFFSET_TOUCH * ctx%style%mouse_cursor_scale
            call ui_set_next_window_pos(ctx, p(1), p(2), 0_int32, TOOLTIP_PIVOT_TOUCH(1), TOOLTIP_PIVOT_TOUCH(2))
         else
            p = ctx%io%mouse_pos + TOOLTIP_OFFSET_MOUSE * ctx%style%mouse_cursor_scale
            call ui_set_next_window_pos(ctx, p(1), p(2), 0_int32)
         endif
      endif
      call ui_set_next_window_bg_alpha(ctx, ctx%style%colors(4, ImGuiCol_PopupBg) * 0.60_c_float)
      tf = ior(tf, UI_TOOLTIP_OVERRIDE_PREVIOUS)
   endif
   pw = ctx%tooltip_previous_window
   if (iand(tf, UI_TOOLTIP_OVERRIDE_PREVIOUS) /= 0_int32 .and. pw > 0_int32) then
      if (ctx%windows(pw)%active .and. .not. ui_is_window_in_begin_stack(ctx, pw)) then
         call ui_set_window_hidden_and_skip_items(ctx, pw)
         ctx%tooltip_override_count = ctx%tooltip_override_count + 1_int32
      endif
   endif
   if (dd) then
      name = '##Tooltip_DragDrop_' // two_digits(ctx%tooltip_override_count)
   else
      name = '##Tooltip_' // two_digits(ctx%tooltip_override_count)
   endif
   fl = ior(ior(ior(ImGuiWindowFlags_Tooltip, ImGuiWindowFlags_NoInputs), ior(ImGuiWindowFlags_NoTitleBar, &
            ImGuiWindowFlags_NoMove)), ior(ior(ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoSavedSettings), &
            ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoDocking)))
   vis = ui_begin(ctx, trim(name), ior(fl, extra_window_flags))
   shown = .true.
   endfunction ui_begin_tooltip_ex

   function ui_begin_tooltip_hidden(ctx) result(shown)
   !< `BeginTooltipHidden()`: the tooltip window `##Tooltip_Hidden`, hidden this frame (a drag and drop source's preview
   !< when the target asked for none); `ui_end_tooltip` follows.
   type(ui_context), intent(inout) :: ctx   !< Context.
   logical                         :: shown !< Begin's result.
   integer(int32)                  :: fl    !< Window flags.

   fl = ior(ior(ior(ImGuiWindowFlags_Tooltip, ImGuiWindowFlags_NoInputs), ior(ImGuiWindowFlags_NoTitleBar, &
            ImGuiWindowFlags_NoMove)), ior(ior(ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoSavedSettings), &
            ImGuiWindowFlags_AlwaysAutoResize))
   shown = ui_begin(ctx, '##Tooltip_Hidden', fl)
   call ui_set_window_hidden_and_skip_items(ctx, ctx%current_window)
   endfunction ui_begin_tooltip_hidden

   subroutine ui_end_tooltip(ctx)
   !< `EndTooltip()`.
   type(ui_context), intent(inout) :: ctx !< Context.

   call ui_end(ctx)
   endsubroutine ui_end_tooltip

   subroutine ui_set_tooltip(ctx, text)
   !< `SetTooltip("%s", text)`: a tooltip of a text, replacing the one begun before this frame.
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: text !< Text.

   if (.not. ui_begin_tooltip_ex(ctx, UI_TOOLTIP_OVERRIDE_PREVIOUS, 0_int32)) return
   call ui_text_item(ctx, text, UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT)
   call ui_end_tooltip(ctx)
   endsubroutine ui_set_tooltip

   subroutine ui_set_item_tooltip(ctx, text)
   !< `SetItemTooltip("%s", text)`: `ui_set_tooltip` when the last item is hovered for a tooltip.
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: text !< Text.

   if (ui_is_item_hovered(ctx, ImGuiHoveredFlags_ForTooltip)) call ui_set_tooltip(ctx, text)
   endsubroutine ui_set_item_tooltip

   pure function ui_is_window_in_begin_stack(ctx, w) result(yes)
   !< `IsWindowInBeginStack(window)`.
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: w   !< Window.
   logical                      :: yes !< In the Begin stack.
   integer(int32)               :: n   !< Level.

   yes = .false.
   do n = ctx%n_stack, 1_int32, -1_int32
      if (ctx%stack(n) == w) then
         yes = .true.
         return
      endif
   enddo
   endfunction ui_is_window_in_begin_stack

   subroutine ui_set_window_hidden_and_skip_items(ctx, w)
   !< `SetWindowHiddenAndSkipItemsForCurrentFrame(window)`.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.

   ctx%windows(w)%hidden = .true.
   ctx%windows(w)%skip_items = .true.
   ctx%windows(w)%hidden_frames_can_skip = 1_int32
   endsubroutine ui_set_window_hidden_and_skip_items

   pure function two_digits(n) result(s)
   !< `%02d`.
   integer(int32), intent(in) :: n !< Value (>= 0).
   character(len=:), allocatable :: s !< Text.
   character(len=12)          :: b !< Buffer.

   if (n < 100_int32) then
      write(b, '(I2.2)') n
   else
      write(b, '(I0)') n
   endif
   s = trim(b)
   endfunction two_digits

   ! menus' columns (P22: figure_ui_menu)

   subroutine menu_columns_calc_next_total_width(win, update_offsets)
   !< `ImGuiMenuColumns::CalcNextTotalWidth(update_offsets)`.
   type(ui_window), intent(inout) :: win            !< Window.
   logical,         intent(in)    :: update_offsets !< Update the columns' offsets.
   integer(int32)                 :: offset         !< Offset (`ImU16`).
   integer(int32)                 :: i              !< Column.
   logical                        :: want_spacing   !< A column before is used.

   offset = 0_int32
   want_spacing = .false.
   do i = 0_int32, 3_int32
      if (want_spacing .and. win%menu_widths(i) > 0_int32) offset = iand(offset + win%menu_spacing, 65535_int32)
      want_spacing = want_spacing .or. win%menu_widths(i) > 0_int32
      if (update_offsets .and. i > 0_int32) win%menu_offsets(i) = offset
      offset = iand(offset + win%menu_widths(i), 65535_int32)
   enddo
   win%menu_next_total_width = offset
   endsubroutine menu_columns_calc_next_total_width

   subroutine ui_menu_columns_update(win, spacing, reappearing)
   !< `ImGuiMenuColumns::Update(spacing, window_reappearing)`: the offsets of last frame's widths, the widths reset.
   type(ui_window), intent(inout) :: win         !< Window.
   real(c_float),   intent(in)    :: spacing     !< Spacing [pixels].
   logical,         intent(in)    :: reappearing !< The window reappears.

   if (reappearing) win%menu_widths = 0_int32
   win%menu_spacing = iand(int(spacing, int32), 65535_int32)
   call menu_columns_calc_next_total_width(win, .true.)
   win%menu_widths = 0_int32
   win%menu_total_width = win%menu_next_total_width
   win%menu_next_total_width = 0_int32
   endsubroutine ui_menu_columns_update

   function ui_menu_columns_decl(win, w_icon, w_label, w_shortcut, w_mark) result(min_w)
   !< `ImGuiMenuColumns::DeclColumns(w_icon, w_label, w_shortcut, w_mark)`: the columns' widths grown, the width a menu
   !< item needs.
   type(ui_window), intent(inout) :: win        !< Window.
   real(c_float),   intent(in)    :: w_icon     !< Icon's width.
   real(c_float),   intent(in)    :: w_label    !< Label's width.
   real(c_float),   intent(in)    :: w_shortcut !< Shortcut's width.
   real(c_float),   intent(in)    :: w_mark     !< Mark's width.
   real(c_float)                  :: min_w      !< Width.

   win%menu_widths(0) = max(win%menu_widths(0), iand(int(w_icon, int32), 65535_int32))
   win%menu_widths(1) = max(win%menu_widths(1), iand(int(w_label, int32), 65535_int32))
   win%menu_widths(2) = max(win%menu_widths(2), iand(int(w_shortcut, int32), 65535_int32))
   win%menu_widths(3) = max(win%menu_widths(3), iand(int(w_mark, int32), 65535_int32))
   call menu_columns_calc_next_total_width(win, .false.)
   min_w = real(max(win%menu_total_width, win%menu_next_total_width), c_float)
   endfunction ui_menu_columns_decl

   function ui_calc_window_next_auto_fit_size(ctx, w) result(s)
   !< `CalcWindowNextAutoFitSize(window)`: the size a window would fit to with last frame's contents, after the next
   !< window's constraints.
   type(ui_context), intent(in) :: ctx      !< Context.
   integer(int32),   intent(in) :: w        !< Window.
   real(c_float)                :: s(2)     !< Size.
   real(c_float)                :: cur(2)   !< Contents size.
   real(c_float)                :: ideal(2) !< Ideal contents size.
   real(c_float)                :: fit(2)   !< Size fitted.

   cur = ctx%windows(w)%content_size
   ideal = ctx%windows(w)%content_size_ideal
   call calc_window_content_sizes(ctx%windows(w), cur, ideal)
   fit = calc_window_auto_fit_size(ctx, w, ideal(1), ideal(2), 3_int32)
   s = calc_window_size_after_constraint(ctx, w, fit(1), fit(2))
   endfunction ui_calc_window_next_auto_fit_size

   function ui_window_scrollbar_rect(ctx, w, axis) result(r)
   !< `GetWindowScrollbarRect(window, axis)` (axis 1 x, 2 y).
   type(ui_context), intent(in) :: ctx  !< Context.
   integer(int32),   intent(in) :: w    !< Window.
   integer(int32),   intent(in) :: axis !< Axis.
   real(c_float)                :: r(4) !< Rect.
   real(c_float)                :: o(4) !< Outer rect.
   real(c_float)                :: sb   !< Scrollbar size.
   real(c_float)                :: bs   !< Border size.
   real(c_float)                :: bt   !< Top border size.

   associate(win => ctx%windows(w))
   o = ui_window_rect(win)
   sb = win%scrollbar_sizes(3_int32 - axis)
   bs = im_round(win%window_border_size * 0.5_c_float)
   if (iand(win%flags, ImGuiWindowFlags_MenuBar) /= 0_int32) then
      bt = im_round(ctx%style%frame_border_size * 0.5_c_float)
   elseif (iand(win%flags, ImGuiWindowFlags_NoTitleBar) /= 0_int32) then
      bt = bs
   else
      bt = 0.0_c_float
   endif
   if (axis == 1_int32) then
      r = [win%inner_rect(1) + bs, im_max(o(2) + bs, o(4) - bs - sb), win%inner_rect(3) - bs, o(4) - bs]
   else
      r = [im_max(o(1), o(3) - bs - sb), win%inner_rect(2) + bt, o(3) - bs, win%inner_rect(4) - bs]
   endif
   endassociate
   endfunction ui_window_scrollbar_rect

   subroutine scrollbar(ctx, w, axis)
   !< `Scrollbar(axis)`: the window's scrollbar (`ui_scrollbar_ex` over `GetWindowScrollbarRect`, its corners rounded
   !< where they touch the window's), its scroll kept as whole pixels.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32),   intent(in)    :: w        !< Window (the current one).
   integer(int32),   intent(in)    :: axis     !< Axis (1 x, 2 y).
   real(c_float)                   :: bbf(4)   !< Frame rect.
   integer(int64)                  :: scroll   !< Scroll.
   integer(int64)                  :: visible  !< Visible size.
   integer(int64)                  :: contents !< Contents size.
   integer(int32)                  :: id       !< Scrollbar ID.
   integer(c_int)                  :: rflags   !< The frame's rounded corners.
   logical                         :: held     !< Held.

   id = ids_get_str(ctx%windows(w)%ids, merge('#SCROLLX', '#SCROLLY', axis == 1_int32))
   bbf = ui_window_scrollbar_rect(ctx, w, axis)
   associate(win => ctx%windows(w))
   visible = int(win%inner_rect(axis + 2_int32) - win%inner_rect(axis), int64)
   contents = int(win%content_size(axis) + win%window_padding(axis) * 2.0_c_float, int64)
   scroll = int(win%scroll(axis), int64)
   endassociate
   if (ctx%windows(w)%skip_items) return
   rflags = ui_calc_rounding_flags_for_rect_in_rect(bbf, ui_window_rect(ctx%windows(w)), ctx%style%window_border_size)
   if (scrollbar_ex(ctx, bbf, id, axis, scroll, visible, contents, rflags, held)) &
      ctx%windows(w)%scroll(axis) = real(scroll, c_float)
   endsubroutine scrollbar

   function ui_scrollbar_ex(ctx, bb_frame, id, axis, scroll, size_visible, size_contents, rounding_flags) result(held)
   !< `ScrollbarEx(bb_frame, id, axis, p_scroll_v, size_visible_v, size_contents_v, draw_rounding_flags)`: a scrollbar
   !< on any frame of the current window (an item of `id`, a drag or a click seeking), its frame (rounded as the
   !< window, at the corners `rounding_flags`) and grab drawn into the window's list; nothing when the window skips its
   !< items. True while held.
   type(ui_context), intent(inout) :: ctx            !< Context.
   real(c_float),    intent(in)    :: bb_frame(4)    !< Frame rect [pixels].
   integer(int32),   intent(in)    :: id             !< ID.
   integer(int32),   intent(in)    :: axis           !< Axis (1 x, 2 y).
   integer(int64),   intent(inout) :: scroll         !< Scroll [pixels].
   integer(int64),   intent(in)    :: size_visible   !< Visible size [pixels].
   integer(int64),   intent(in)    :: size_contents  !< Contents size [pixels].
   integer(c_int),   intent(in)    :: rounding_flags !< `ImDrawFlags` of the frame's rounded corners.
   logical                         :: held           !< Held.

   held = .false.
   if (ctx%windows(ctx%current_window)%skip_items) return
   if (scrollbar_ex(ctx, bb_frame, id, axis, scroll, size_visible, size_contents, rounding_flags, held)) continue
   endfunction ui_scrollbar_ex

   function scrollbar_ex(ctx, bbf, id, axis, scroll, visible, contents, rflags, held) result(drawn)
   !< `ScrollbarEx` past its `SkipItems` test, in the current window: false when the frame is too small to show (the
   !< scroll untouched), else the bar's behaviour and drawing.
   type(ui_context), intent(inout) :: ctx      !< Context.
   real(c_float),    intent(in)    :: bbf(4)   !< Frame rect.
   integer(int32),   intent(in)    :: id       !< Scrollbar ID.
   integer(int32),   intent(in)    :: axis     !< Axis (1 x, 2 y).
   integer(int64),   intent(inout) :: scroll   !< Scroll.
   integer(int64),   intent(in)    :: visible  !< Visible size.
   integer(int64),   intent(in)    :: contents !< Contents size.
   integer(c_int),   intent(in)    :: rflags   !< The frame's rounded corners.
   logical,          intent(out)   :: held     !< Held.
   logical                         :: drawn    !< Shown.
   real(c_float)                   :: bb(4)    !< Rect inside the padding.
   real(c_float)                   :: hit(4)   !< Hit rect.
   real(c_float)                   :: fw       !< Frame width.
   real(c_float)                   :: fh       !< Frame height.
   real(c_float)                   :: alpha    !< Grab alpha.
   real(c_float)                   :: pad      !< Padding.
   real(c_float)                   :: size_v   !< Scrollbar length.
   real(c_float)                   :: grab_min !< Least grab length.
   real(c_float)                   :: grab_px  !< Grab length.
   real(c_float)                   :: grab_n   !< Grab length, normalized.
   real(c_float)                   :: ratio    !< Scroll ratio.
   real(c_float)                   :: grab_v   !< Grab position, normalized.
   real(c_float)                   :: clicked  !< Click position, normalized.
   real(c_float)                   :: sv       !< Scroll, normalized.
   real(c_float)                   :: page     !< Page direction.
   real(c_float)                   :: vr(4)    !< Viewport rect.
   real(c_float)                   :: rr(4)    !< Root window rect.
   integer(int64)                  :: win_size !< Larger of the visible and contents sizes.
   integer(int64)                  :: smax     !< Largest scroll.
   integer(int32)                  :: w        !< Window.
   integer(int32)                  :: dir      !< Held direction.
   integer(int32)                  :: oa       !< Other axis.
   logical                         :: hovered  !< Hovered.
   logical                         :: allow    !< Interaction allowed.
   logical                         :: vis      !< ItemAdd's result.
   logical                         :: pressed  !< ButtonBehavior's result.
   integer(c_int32_t)              :: bg_col   !< Frame colour.
   integer(c_int32_t)              :: grab_col !< Grab colour.
   integer(int32)                  :: lw       !< Window drawn into.
   real(c_float)                   :: gr(4)    !< Grab rect.
   real(c_float)                   :: gl       !< Grab start.

   drawn = .false.
   held = .false.
   w = ctx%current_window
   fw = bbf(3) - bbf(1)
   fh = bbf(4) - bbf(2)
   if (fw <= 0.0_c_float .or. fh <= 0.0_c_float) return
   alpha = 1.0_c_float
   if (axis == 2_int32 .and. fh < fw) alpha = im_saturate(fh / im_max(fw * 2.0_c_float, 1.0_c_float))
   if (alpha <= 0.0_c_float) return
   allow = alpha >= 1.0_c_float
   bb = bbf
   pad = im_trunc(im_min(ctx%style%scrollbar_padding, im_min(fw, fh) * 0.5_c_float))
   bb(1) = bb(1) + pad
   bb(2) = bb(2) + pad
   bb(3) = bb(3) - pad
   bb(4) = bb(4) - pad
   size_v = merge(bb(3) - bb(1), bb(4) - bb(2), axis == 1_int32)
   if (size_v < 1.0_c_float) return
   win_size = max(max(contents, visible), 1_int64)
   grab_min = im_min(bb(axis + 2_int32) - bb(axis), ctx%style%grab_min_size)
   grab_px = real(int(im_clamp(size_v * (real(visible, c_float) / real(win_size, c_float)), grab_min, size_v), int32), c_float)
   grab_n = grab_px / size_v
   ! ExtendHitBoxWhenNearViewportEdge on the other axis
   hit = bbf
   oa = 3_int32 - axis
   rr = ui_window_rect(ctx%windows(ctx%windows(w)%root))
   vr = [0.0_c_float, 0.0_c_float, ctx%display_size(1), ctx%display_size(2)]
   if (rr(oa) == vr(oa) .and. hit(oa) > rr(oa) .and. hit(oa) - ctx%style%window_border_size <= rr(oa)) hit(oa) = rr(oa)
   if (rr(oa + 2_int32) == vr(oa + 2_int32) .and. hit(oa + 2_int32) < rr(oa + 2_int32) .and. &
       hit(oa + 2_int32) + ctx%style%window_border_size >= rr(oa + 2_int32)) hit(oa + 2_int32) = rr(oa + 2_int32)
   vis = ui_item_add(ctx, bbf, id, ImGuiItemFlags_NoNav)
   pressed = ui_button_behavior(ctx, hit, id, hovered, held, ImGuiButtonFlags_NoNavFocus)
   smax = max(1_int64, contents - visible)
   ratio = im_saturate(real(scroll, c_float) / real(smax, c_float))
   grab_v = ratio * (size_v - grab_px) / size_v
   if (held .and. allow .and. grab_n < 1.0_c_float) then
      clicked = im_saturate((ctx%io%mouse_pos(axis) - bb(axis)) / size_v)
      if (clicked < grab_v) then
         dir = -1_int32
      elseif (clicked > grab_v + grab_n) then
         dir = 1_int32
      else
         dir = 0_int32
      endif
      if (ctx%active_id_is_just_activated) then
         if (.not. ctx%config_scrollbar_scroll_by_page .or. ctx%io%key_shift .or. dir == 0_int32) then
            ctx%scrollbar_seek_mode = 0_int32
         else
            ctx%scrollbar_seek_mode = dir
         endif
         if (dir == 0_int32 .and. .not. ctx%io%key_shift) then
            ctx%scrollbar_click_delta = clicked - grab_v - grab_n * 0.5_c_float
         else
            ctx%scrollbar_click_delta = 0.0_c_float
         endif
      endif
      if (ctx%scrollbar_seek_mode == 0_int32) then
         sv = im_saturate((clicked - ctx%scrollbar_click_delta - grab_n * 0.5_c_float) / (1.0_c_float - grab_n))
         scroll = int(sv * real(smax, c_float), int64)
      else
         if (ui_is_mouse_clicked(ctx, 0_int32, repeat=.true.) .and. dir == ctx%scrollbar_seek_mode) then
            page = merge(1.0_c_float, -1.0_c_float, ctx%scrollbar_seek_mode > 0_int32)
            scroll = min(max(scroll + int(page * real(visible, c_float), int64), 0_int64), smax)
         endif
      endif
      ratio = im_saturate(real(scroll, c_float) / real(smax, c_float))
      grab_v = ratio * (size_v - grab_px) / size_v
   endif
   drawn = .true.
   ! render
   bg_col = ui_color_u32(ctx, ImGuiCol_ScrollbarBg)
   if (held) then
      grab_col = ui_color_u32(ctx, ImGuiCol_ScrollbarGrabActive, alpha)
   elseif (hovered) then
      grab_col = ui_color_u32(ctx, ImGuiCol_ScrollbarGrabHovered, alpha)
   else
      grab_col = ui_color_u32(ctx, ImGuiCol_ScrollbarGrab, alpha)
   endif
   if (axis == 1_int32) then
      gl = bb(1) + (bb(3) - bb(1)) * grab_v
      gr = [gl, bb(2), gl + grab_px, bb(4)]
   else
      gl = bb(2) + (bb(4) - bb(2)) * grab_v
      gr = [bb(1), gl, bb(3), gl + grab_px]
   endif
   lw = ctx%windows(w)%dl_window
   associate(l => ctx%windows(lw)%draw_list)
   call ui_dl_add_rect_filled(l, bbf(1), bbf(2), bbf(3), bbf(4), bg_col, ctx%windows(w)%window_rounding, rflags)
   call ui_dl_add_rect_filled(l, gr(1), gr(2), gr(3), gr(4), grab_col, ctx%style%scrollbar_rounding, 0_c_int)
   endassociate
   endfunction scrollbar_ex

   ! Begin, End

   function create_new_window(ctx, name, flags) result(w)
   !< `CreateNewWindow(name, flags)`: the window, its settings applied, put in the display order.
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: name  !< Name.
   integer(int32),   intent(in)    :: flags !< ImGuiWindowFlags.
   integer(int32)                  :: w     !< Window.
   integer(int32)                  :: s     !< Settings entry.
   integer(int32)                  :: k     !< Counter.

   call ui_grow_windows(ctx)
   ctx%n_windows = ctx%n_windows + 1_int32
   w = ctx%n_windows
   call ui_init_window(ctx%windows(w), name)
   ctx%windows(w)%flags = flags
   s = 0_int32
   if (iand(flags, ImGuiWindowFlags_NoSavedSettings) == 0_int32) s = find_settings(ctx, ctx%windows(w)%id)
   ctx%windows(w)%settings = s
   associate(win => ctx%windows(w))
   win%pos = [60.0_c_float, 60.0_c_float]
   win%size = 0.0_c_float
   win%size_full = 0.0_c_float
   win%set_pos_allow = ior(ImGuiCond_Always, CONDS_ONCE)
   win%set_size_allow = win%set_pos_allow
   win%set_collapsed_allow = win%set_pos_allow
   win%set_dock_allow = win%set_pos_allow ! P24
   endassociate
   call apply_window_settings(ctx, w, s)
   if (iand(flags, ImGuiWindowFlags_NoBringToFrontOnFocus) /= 0_int32) then
      do k = w, 2_int32, -1_int32
         ctx%order(k) = ctx%order(k - 1_int32)
      enddo
      ctx%order(1) = w
   else
      ctx%order(w) = w
   endif
   endfunction create_new_window

   subroutine apply_window_settings(ctx, w, s)
   !< `ApplyWindowSettings(window, settings)` (s 0: none).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.
   integer(int32),   intent(in)    :: s   !< Settings entry.

   associate(win => ctx%windows(w))
   if (s > 0_int32) then
      win%pos(1) = im_trunc(ctx%settings_pos(1, s))
      win%pos(2) = im_trunc(ctx%settings_pos(2, s))
      if (ctx%settings_size(1, s) > 0.0_c_float .and. ctx%settings_size(2, s) > 0.0_c_float) then
         win%size = im_trunc(ctx%settings_size(:, s))
         win%size_full = win%size
         win%auto_fit_frames_x = 0_int32
         win%auto_fit_frames_y = 0_int32
      endif
      win%collapsed = ctx%settings_collapsed(s)
      win%dock_id = ctx%settings_dock_id(s) ! P24
      win%dock_order = ctx%settings_dock_order(s)
      call ui_set_window_condition_allow_flags(win, ImGuiCond_FirstUseEver, .false.)
   endif
   win%cursor_start_pos = win%pos
   win%cursor_max_pos = win%pos
   win%ideal_max_pos = win%pos
   if (iand(win%flags, ImGuiWindowFlags_AlwaysAutoResize) /= 0_int32) then
      win%auto_fit_frames_x = 2_int32
      win%auto_fit_frames_y = 2_int32
      win%auto_fit_only_grows = .false.
   else
      win%auto_fit_frames_x = merge(2_int32, 0_int32, win%size(1) <= 0.0_c_float)
      win%auto_fit_frames_y = merge(2_int32, 0_int32, win%size(2) <= 0.0_c_float)
      win%auto_fit_only_grows = win%auto_fit_frames_x > 0_int32 .or. win%auto_fit_frames_y > 0_int32
   endif
   endassociate
   endsubroutine apply_window_settings

   function ui_begin(ctx, name, flags, p_open) result(visible)
   !< `Begin(name, p_open, flags)`: push a window to submit items to; false when collapsed or hidden (`ui_end` still
   !< to be called).
   type(ui_context), intent(inout)           :: ctx     !< Context.
   character(len=*), intent(in)              :: name    !< Name (`##`, `###` as Dear ImGui reads them).
   integer(int32),   intent(in),    optional :: flags   !< ImGuiWindowFlags.
   logical,          intent(inout), optional :: p_open  !< Close flag: a close button, false once clicked.
   logical                                   :: visible !< Items are to be submitted.
   integer(int32)  :: fl              !< Flags.
   integer(int32)  :: w               !< Window.
   integer(int32)  :: parent          !< Parent window.
   integer(int32)  :: parent_in_stack !< Window below in the Begin stack.
   integer(int32)  :: frame           !< Frame.
   integer(int32)  :: grip_count      !< Resize grips.
   integer(int32)  :: border_hovered  !< Border hovered.
   integer(int32)  :: border_held     !< Border held.
   integer(int32)  :: fit_mask        !< Axes auto-fitted by a double click.
   integer(int32)  :: hist            !< Scrollbar toggles.
   integer(int32)  :: bits            !< Bits set.
   logical         :: just_created    !< Created now.
   logical         :: first_begin     !< First Begin of the frame.
   logical         :: just_activated  !< Begun after a frame or more without.
   logical         :: pos_set         !< Position set by the API.
   logical         :: size_x_set      !< Width set by the API.
   logical         :: size_y_set      !< Height set by the API.
   logical         :: cur_x           !< Use this frame's size for the horizontal scrollbar.
   logical         :: cur_y           !< Use this frame's size for the vertical scrollbar.
   logical         :: fit_x_always    !< Always fit the width.
   logical         :: fit_y_always    !< Always fit the height.
   logical         :: fit_x_current   !< Fit the width this frame.
   logical         :: fit_y_current   !< Fit the height this frame.
   logical         :: want_focus      !< Focus the window.
   logical         :: handle_borders  !< Handle the borders and grips.
   logical         :: sbx_prev        !< Horizontal scrollbar last frame.
   logical         :: allow_x         !< Horizontal scrolling allowed.
   logical         :: allow_y         !< Vertical scrolling allowed.
   logical         :: hidden_regular  !< Hidden by the counters.
   logical         :: is_child        !< A child window.
   logical         :: resizable       !< Resizable width.
   logical         :: hover_tb        !< The mouse is on the title bar.
   real(c_float)   :: fit(2)          !< Size fitted.
   real(c_float)   :: old_size(2)     !< Full size before.
   real(c_float)   :: sb_last(2)      !< Scrollbar sizes of last frame.
   real(c_float)   :: avail_cur(2)    !< Space available, this frame's size.
   real(c_float)   :: avail_last(2)   !< Space available, last frame's size.
   real(c_float)   :: needed(2)       !< Space needed.
   real(c_float)   :: size_sb(2)      !< Size compared for the scrollbars.
   real(c_float)   :: vp(4)           !< Viewport rect.
   real(c_float)   :: vis_pad(2)      !< Visibility padding.
   real(c_float)   :: vis_rect(4)     !< Visibility rect.
   real(c_float)   :: host(4)         !< Host rect.
   real(c_float)   :: tb(4)           !< Title bar rect.
   real(c_float)   :: top_border      !< Top border size.
   real(c_float)   :: wsx             !< Work rect width.
   real(c_float)   :: wsy             !< Work rect height.
   real(c_float)   :: sfc(2)          !< Size for clamping.
   real(c_float)   :: sz(2)           !< Size.
   real(c_float)   :: cs(2), csi(2)   !< Contents size, ideal (the window is an input of their computation).
   real(c_float)   :: sb_w            !< Vertical scrollbar's width this frame.
   real(c_float)   :: grip_draw       !< Resize grips' drawn size.
   integer(c_int32_t) :: grip_col(4)  !< Resize grips' colours.
   integer(int32)  :: prev            !< The parent's previous child.
   logical         :: in_parent       !< Decorations drawn into the parent's list.
   logical         :: overlap         !< The previous child overlaps.
   logical         :: highlight       !< Title bar highlighted.
   integer(int32)  :: hw              !< Window whose title bar is highlighted (P23).
   real(real64)    :: hx              !< Cursor start x in double.
   real(real64)    :: hy              !< Cursor start y in double.
   integer(int32)  :: pr              !< Level of the popup begun (1-based).
   logical         :: after_hidden    !< Appearing after a frame hidden to measure its size.
   type(ui_popup_data) :: pd          !< The popup begun.
   logical         :: was_appearing   !< Appearing last frame (P24).
   logical         :: dock_node_was_visible !< Its dock node was shown last frame (P24).
   logical         :: dock_tab_was_visible  !< Its tab was selected last frame (P24).
   logical         :: docked          !< DockIsActive (P24).

   fl = 0_int32
   if (present(flags)) fl = flags
   w = ui_find_window_by_name(ctx, name)
   just_created = w == 0_int32
   if (just_created) w = create_new_window(ctx, name, fl)
   if (iand(ctx%nw_has, UI_NWD_HAS_WINDOW_FLAGS) /= 0_int32) &
      fl = iand(ior(fl, ctx%nw_window_flags_set), not(ctx%nw_window_flags_clear))
   if (iand(fl, ImGuiWindowFlags_NoInputs) == ImGuiWindowFlags_NoInputs) &
      fl = ior(fl, ior(ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoResize))
   frame = ctx%frame_count
   first_begin = ctx%windows(w)%last_frame_active /= frame
   ctx%windows(w)%is_fallback_window = ctx%n_stack == 0_int32 .and. ctx%within_frame_scope_with_implicit_window
   just_activated = ctx%windows(w)%last_frame_active < frame - 1_int32
   if (iand(fl, ImGuiWindowFlags_Popup) /= 0_int32 .and. ctx%n_open_popups > ctx%n_begin_popups) then
      pr = ctx%n_begin_popups + 1_int32 ! popups recycle their windows: activated when the popup ID changed
      if (ctx%windows(w)%popup_id /= ctx%open_popups(pr)%popup_id .or. ctx%open_popups(pr)%window /= w) &
         just_activated = .true.
   endif
   was_appearing = ctx%windows(w)%appearing
   if (first_begin) then
      call ui_update_window_in_focus_order_list(ctx, w, just_created, fl)
      associate(win => ctx%windows(w))
      win%appearing = just_activated
      if (win%appearing) call ui_set_window_condition_allow_flags(win, ImGuiCond_Appearing, .true.)
      win%flags_prev = win%flags
      win%flags = fl
      win%child_flags = 0_int32
      if (iand(ctx%nw_has, UI_NWD_HAS_CHILD_FLAGS) /= 0_int32) win%child_flags = ctx%nw_child_flags_set
      win%last_frame_active = frame
      win%last_time_active = real(ctx%io%time, c_float)
      win%begin_order_within_parent = 0_int32
      win%begin_order_within_context = ctx%windows_active_count
      endassociate
      ctx%windows_active_count = ctx%windows_active_count + 1_int32
   else
      fl = ctx%windows(w)%flags
   endif
   ! docking (P24, figure_ui_dock): the next window's dock node; the window docked (BeginDocked: its flags, its node's
   ! position and size as the next window's)
   ctx%dock_close_request = .false.
   if (iand(ctx%nw_has, UI_NWD_HAS_DOCK) /= 0_int32 .and. associated(ctx%dock_hook)) &
      call ctx%dock_hook(ctx, UI_DOCK_EV_SET_WINDOW_DOCK, w)
   if (first_begin) then
      dock_node_was_visible = ctx%windows(w)%dock_node_is_visible
      dock_tab_was_visible = ctx%windows(w)%dock_tab_is_visible
      ctx%windows(w)%dock_is_active = .false.
      ctx%windows(w)%dock_node_is_visible = .false.
      ctx%windows(w)%dock_tab_is_visible = .false.
      if ((ctx%windows(w)%dock_id /= 0_int32 .or. ctx%windows(w)%dock_node /= 0_int32) .and. associated(ctx%dock_hook)) then
         call ctx%dock_hook(ctx, UI_DOCK_EV_BEGIN_DOCKED, w)
         fl = ctx%windows(w)%flags
         if (ctx%windows(w)%dock_is_active) ctx%nw_has = iand(ctx%nw_has, not(UI_NWD_HAS_SIZE_CONSTRAINT))
         if (ctx%windows(w)%dock_tab_is_visible .and. .not. dock_tab_was_visible .and. dock_node_was_visible .and. &
             .not. ctx%windows(w)%appearing .and. .not. was_appearing) then
            ctx%windows(w)%appearing = .true.
            call ui_set_window_condition_allow_flags(ctx%windows(w), ImGuiCond_Appearing, .true.)
         endif
      endif
      if (ctx%dock_close_request .and. present(p_open)) p_open = .false.
   endif
   docked = ctx%windows(w)%dock_is_active
   parent_in_stack = 0_int32
   if (ctx%n_stack > 0_int32) parent_in_stack = ctx%stack(ctx%n_stack)
   if (docked) then
      if (ctx%dock%nodes(ctx%windows(w)%dock_node)%host_window > 0_int32) &
         parent_in_stack = ctx%dock%nodes(ctx%windows(w)%dock_node)%host_window
   endif
   if (first_begin) then
      parent = 0_int32
      if (iand(fl, ior(ior(ImGuiWindowFlags_ChildWindow, ImGuiWindowFlags_Popup), ImGuiWindowFlags_Tooltip)) /= 0_int32) &
         parent = parent_in_stack
   else
      parent = ctx%windows(w)%parent
   endif
   ! the Begin stack
   if (ctx%n_stack >= size(ctx%stack, kind=int32)) call grow_stack(ctx)
   ctx%current_window = w
   ctx%n_stack = ctx%n_stack + 1_int32
   ctx%stack(ctx%n_stack) = w
   ctx%stack_item(:, ctx%n_stack) = [ctx%last_item_id, ctx%last_item_flags, ctx%last_item_status]
   ctx%stack_item_rect(:, ctx%n_stack) = ctx%last_item_rect
   call ui_error_recovery_store_begin(ctx) ! StackSizesInBegin (figure_ui_stack)
   if (iand(fl, ImGuiWindowFlags_ChildMenu) /= 0_int32) ctx%begin_menu_depth = ctx%begin_menu_depth + 1_int32
   if (first_begin) then
      call ui_update_window_parent_and_root_links(ctx, w, fl, parent)
      ctx%windows(w)%parent_in_begin_stack = parent_in_stack
   endif
   ! the popup stacks: the open popup's window, pushed on the begin stack
   if (iand(fl, ImGuiWindowFlags_Popup) /= 0_int32) then
      pd = ui_popup_data()
      if (ctx%n_open_popups > ctx%n_begin_popups) then
         pr = ctx%n_begin_popups + 1_int32
         ctx%open_popups(pr)%window = w
         if (parent_in_stack > 0_int32) &
            ctx%open_popups(pr)%parent_nav_layer = ctx%windows(parent_in_stack)%nav_layer_current
         pd = ctx%open_popups(pr)
      endif
      call ui_push_popup_data(ctx%begin_popups, ctx%n_begin_popups, pd)
      ctx%windows(w)%popup_id = pd%popup_id
   endif
   ! SetNextWindow*()
   pos_set = .false.
   size_x_set = .false.
   size_y_set = .false.
   if (iand(ctx%nw_has, UI_NWD_HAS_POS) /= 0_int32) then
      pos_set = iand(ctx%windows(w)%set_pos_allow, ctx%nw_pos_cond) /= 0_int32
      if (pos_set .and. ctx%nw_pivot(1) * ctx%nw_pivot(1) + ctx%nw_pivot(2) * ctx%nw_pivot(2) > 0.00001_c_float) then
         ctx%windows(w)%set_pos_val = ctx%nw_pos
         ctx%windows(w)%set_pos_pivot = ctx%nw_pivot
         ctx%windows(w)%set_pos_allow = iand(ctx%windows(w)%set_pos_allow, not(CONDS_ONCE))
      else
         call ui_set_window_pos(ctx, w, ctx%nw_pos(1), ctx%nw_pos(2), ctx%nw_pos_cond)
      endif
   endif
   if (iand(ctx%nw_has, UI_NWD_HAS_SIZE) /= 0_int32) then
      size_x_set = iand(ctx%windows(w)%set_size_allow, ctx%nw_size_cond) /= 0_int32 .and. ctx%nw_size(1) > 0.0_c_float
      size_y_set = iand(ctx%windows(w)%set_size_allow, ctx%nw_size_cond) /= 0_int32 .and. ctx%nw_size(2) > 0.0_c_float
      if (iand(ctx%windows(w)%child_flags, ImGuiChildFlags_ResizeX) /= 0_int32 .and. &
          iand(ctx%windows(w)%set_size_allow, ImGuiCond_FirstUseEver) == 0_int32) ctx%nw_size(1) = ctx%windows(w)%size_full(1)
      if (iand(ctx%windows(w)%child_flags, ImGuiChildFlags_ResizeY) /= 0_int32 .and. &
          iand(ctx%windows(w)%set_size_allow, ImGuiCond_FirstUseEver) == 0_int32) ctx%nw_size(2) = ctx%windows(w)%size_full(2)
      call ui_set_window_size(ctx, w, ctx%nw_size(1), ctx%nw_size(2), ctx%nw_size_cond)
   endif
   if (iand(ctx%nw_has, UI_NWD_HAS_SCROLL) /= 0_int32) then
      if (ctx%nw_scroll(1) >= 0.0_c_float) then
         ctx%windows(w)%scroll_target(1) = ctx%nw_scroll(1)
         ctx%windows(w)%scroll_target_center_ratio(1) = 0.0_c_float
      endif
      if (ctx%nw_scroll(2) >= 0.0_c_float) then
         ctx%windows(w)%scroll_target(2) = ctx%nw_scroll(2)
         ctx%windows(w)%scroll_target_center_ratio(2) = 0.0_c_float
      endif
   endif
   if (iand(ctx%nw_has, UI_NWD_HAS_CONTENT_SIZE) /= 0_int32) then
      ctx%windows(w)%content_size_explicit = ctx%nw_content_size
   elseif (first_begin) then
      ctx%windows(w)%content_size_explicit = 0.0_c_float
   endif
   if (iand(ctx%nw_has, UI_NWD_HAS_COLLAPSED) /= 0_int32) &
      call ui_set_window_collapsed(ctx, w, ctx%nw_collapsed, ctx%nw_collapsed_cond)
   if (iand(ctx%nw_has, UI_NWD_HAS_FOCUS) /= 0_int32) call ui_focus_window(ctx, w)
   if (ctx%windows(w)%appearing) call ui_set_window_condition_allow_flags(ctx%windows(w), ImGuiCond_Appearing, .false.)
   ! a tooltip (a root window) begun in a disabled block re-enables its items (BeginDisabledOverrideReenable, P22)
   call reenable_room(ctx)
   ctx%stack_reenable(ctx%n_stack) = -1.0_c_float
   if (iand(fl, ImGuiWindowFlags_Tooltip) /= 0_int32 .and. iand(ctx%current_item_flags, ImGuiItemFlags_Disabled) /= 0_int32 &
       .and. ctx%windows(w)%root == w) then
      ctx%stack_reenable(ctx%n_stack) = ctx%style%alpha
      ctx%style%alpha = ctx%disabled_alpha_backup
      call ui_push_item_flag(ctx, ImGuiItemFlags_Disabled, .false.)
      ctx%disabled_stack_size = ctx%disabled_stack_size + 1_int32
   endif
   ctx%current_window = 0_int32
   if (first_begin) then
      is_child = iand(fl, ImGuiWindowFlags_ChildWindow) /= 0_int32
      associate(win => ctx%windows(w))
      win%active = .true.
      win%has_close_button = present(p_open)
      win%clip_rect = [-FLT_MAX, -FLT_MAX, FLT_MAX, FLT_MAX]
      call ids_reset(win%ids, win%id)
      win%n_clip = 0_int32
      call ui_dl_reset(win%draw_list, ctx%draw_shared)
      if (iand(fl, ImGuiWindowFlags_DockNodeHost) /= 0_int32) then ! backgrounds on channel 0, drawn later (P24)
         call ui_dl_channels_split(win%draw_list, 2_int32)
         call ui_dl_channels_set_current(win%draw_list, 1_int32)
      endif
      win%dl_window = w
      win%current_table = 0_int32 ! DC.CurrentTableIdx (P21)
      if (just_activated .and. .not. just_created .and. win%name /= name) win%name = name
      cs = win%content_size
      csi = win%content_size_ideal
      call calc_window_content_sizes(win, cs, csi)
      win%content_size = cs
      win%content_size_ideal = csi
      after_hidden = win%hidden_frames_cannot_skip > 0_int32
      if (win%hidden_frames_can_skip > 0_int32) win%hidden_frames_can_skip = win%hidden_frames_can_skip - 1_int32
      if (win%hidden_frames_cannot_skip > 0_int32) win%hidden_frames_cannot_skip = win%hidden_frames_cannot_skip - 1_int32
      if (win%hidden_frames_render_only > 0_int32) win%hidden_frames_render_only = win%hidden_frames_render_only - 1_int32
      if (just_created .and. (.not. size_x_set .or. .not. size_y_set)) win%hidden_frames_cannot_skip = 1_int32
      if (just_activated .and. iand(fl, ior(ImGuiWindowFlags_Popup, ImGuiWindowFlags_Tooltip)) /= 0_int32) then
         win%hidden_frames_cannot_skip = 1_int32 ! hidden while measured (recycled), its sizes reset
         if (iand(fl, ImGuiWindowFlags_AlwaysAutoResize) /= 0_int32) then
            if (.not. size_x_set) then
               win%size(1) = 0.0_c_float
               win%size_full(1) = 0.0_c_float
            endif
            if (.not. size_y_set) then
               win%size(2) = 0.0_c_float
               win%size_full(2) = 0.0_c_float
            endif
            win%content_size = 0.0_c_float
            win%content_size_ideal = 0.0_c_float
         endif
      endif
      endassociate
      ! the current window (SetCurrentWindow): the font size is the context's
      ctx%current_window = w
      fl = ctx%windows(w)%flags
      associate(win => ctx%windows(w), st => ctx%style)
      if (is_child .and. .not. docked) then
         win%window_border_size = st%child_border_size
      elseif (iand(fl, ior(ImGuiWindowFlags_Popup, ImGuiWindowFlags_Tooltip)) /= 0_int32 .and. &
              iand(fl, ImGuiWindowFlags_Modal) == 0_int32) then
         win%window_border_size = st%popup_border_size
      else
         win%window_border_size = st%window_border_size
      endif
      win%window_padding = st%window_padding
      if (is_child .and. .not. docked .and. iand(fl, ImGuiWindowFlags_Popup) == 0_int32 .and. &
          iand(win%child_flags, ImGuiChildFlags_AlwaysUseWindowPadding) == 0_int32 .and. &
          win%window_border_size == 0.0_c_float) &
         win%window_padding = [0.0_c_float, merge(st%window_padding(2), 0.0_c_float, iand(fl, ImGuiWindowFlags_MenuBar) /= 0_int32)]
      win%menu_bar_offset(1) = im_max(im_max(win%window_padding(1), st%item_spacing(1)), ctx%nw_menu_bar_offset_min(1))
      win%menu_bar_offset(2) = ctx%nw_menu_bar_offset_min(2)
      win%title_bar_height = 0.0_c_float
      if (iand(fl, ImGuiWindowFlags_NoTitleBar) == 0_int32) win%title_bar_height = ctx%font_size + st%frame_padding(2) * 2.0_c_float
      win%menu_bar_height = 0.0_c_float
      if (iand(fl, ImGuiWindowFlags_MenuBar) /= 0_int32) &
         win%menu_bar_height = win%menu_bar_offset(2) + ctx%font_size + st%frame_padding(2) * 2.0_c_float
      win%font_ref_size = ctx%font_size
      endassociate
      cur_x = just_created
      cur_y = just_created
      if (size_x_set .and. ctx%windows(w)%content_size_explicit(1) /= 0.0_c_float) cur_x = .true.
      if (size_y_set .and. ctx%windows(w)%content_size_explicit(2) /= 0.0_c_float) cur_y = .true.
      ! collapse by a double click on the title bar
      if (iand(fl, ImGuiWindowFlags_NoTitleBar) == 0_int32 .and. iand(fl, ImGuiWindowFlags_NoCollapse) == 0_int32 .and. &
          .not. docked) then
         tb = ui_title_bar_rect(ctx%windows(w))
         if (ctx%hovered_window == w .and. ctx%hovered_id == 0_int32 .and. ctx%hovered_id_previous_frame == 0_int32 .and. &
             ctx%active_id == 0_int32) then
            if (ui_is_mouse_hovering_rect(ctx, tb(1), tb(2), tb(3), tb(4))) then
               if (ctx%io%mouse_clicked_count(0) == 2_int32 .and. ui_get_key_owner(ctx, 1_int32) == UI_OWNER_NONE) then
                  ctx%windows(w)%want_collapse_toggle = .true.
                  call ui_set_key_owner(ctx, 1_int32, ctx%windows(w)%move_id)
               endif
            endif
         endif
         if (ctx%windows(w)%want_collapse_toggle) then
            ctx%windows(w)%collapsed = .not. ctx%windows(w)%collapsed
            if (.not. ctx%windows(w)%collapsed) cur_y = .true.
            call ui_mark_ini_dirty(ctx, w)
         endif
      else
         ctx%windows(w)%collapsed = .false.
      endif
      ctx%windows(w)%want_collapse_toggle = .false.
      ! size
      associate(win => ctx%windows(w))
      sb_last = win%scrollbar_sizes
      win%deco_outer_x1 = 0.0_c_float
      win%deco_outer_x2 = 0.0_c_float
      win%deco_outer_y1 = win%title_bar_height + win%menu_bar_height
      win%deco_outer_y2 = 0.0_c_float
      win%scrollbar_sizes = 0.0_c_float
      fit_x_always = .not. size_x_set .and. iand(fl, ImGuiWindowFlags_AlwaysAutoResize) /= 0_int32 .and. .not. win%collapsed
      fit_y_always = .not. size_y_set .and. iand(fl, ImGuiWindowFlags_AlwaysAutoResize) /= 0_int32 .and. .not. win%collapsed
      fit_x_current = .not. size_x_set .and. win%auto_fit_frames_x > 0_int32
      fit_y_current = .not. size_y_set .and. win%auto_fit_frames_y > 0_int32
      fit_mask = 0_int32
      if (fit_x_always .or. fit_x_current) fit_mask = ior(fit_mask, 1_int32)
      if (fit_y_always .or. fit_y_current) fit_mask = ior(fit_mask, 2_int32)
      endassociate
      fit = calc_window_auto_fit_size(ctx, w, ctx%windows(w)%content_size_ideal(1), ctx%windows(w)%content_size_ideal(2), &
                                      fit_mask)
      associate(win => ctx%windows(w))
      old_size = win%size_full
      if (fit_x_always .or. fit_x_current) then
         if (fit_x_always) then
            win%size_full(1) = fit(1)
         elseif (win%auto_fit_only_grows) then
            win%size_full(1) = im_max(win%size_full(1), fit(1))
         else
            win%size_full(1) = fit(1)
         endif
         cur_x = .true.
      endif
      if (fit_y_always .or. fit_y_current) then
         if (fit_y_always) then
            win%size_full(2) = fit(2)
         elseif (win%auto_fit_only_grows) then
            win%size_full(2) = im_max(win%size_full(2), fit(2))
         else
            win%size_full(2) = fit(2)
         endif
         cur_y = .true.
      endif
      hover_tb = old_size(1) /= win%size_full(1) .or. old_size(2) /= win%size_full(2)
      endassociate
      if (hover_tb) call ui_mark_ini_dirty(ctx, w)
      sz = calc_window_size_after_constraint(ctx, w, ctx%windows(w)%size_full(1), ctx%windows(w)%size_full(2))
      associate(win => ctx%windows(w))
      win%size_full = sz
      if (win%collapsed .and. .not. is_child) then
         tb = ui_title_bar_rect(win)
         win%size = [tb(3) - tb(1), tb(4) - tb(2)]
      else
         win%size = win%size_full
      endif
      endassociate
      ! position: a popup latches where it opened, placed once its size is known
      if (just_activated) then
         ctx%windows(w)%auto_pos_last_direction = ImGuiDir_None
         if (iand(fl, ImGuiWindowFlags_Popup) /= 0_int32 .and. iand(fl, ImGuiWindowFlags_Modal) == 0_int32 .and. &
             .not. pos_set .and. ctx%n_begin_popups > 0_int32) &
            ctx%windows(w)%pos = ctx%begin_popups(ctx%n_begin_popups)%open_popup_pos
      endif
      if (is_child) then
         call push_child(ctx, parent, w)
         if (iand(fl, ImGuiWindowFlags_Popup) == 0_int32 .and. .not. pos_set) ctx%windows(w)%pos = ctx%windows(parent)%cursor_pos
      endif
      if (ctx%windows(w)%set_pos_val(1) /= FLT_MAX) then
         associate(win => ctx%windows(w))
         sfc = win%set_pos_val
         sz(1) = win%set_pos_val(1) - win%size(1) * win%set_pos_pivot(1)
         sz(2) = win%set_pos_val(2) - win%size(2) * win%set_pos_pivot(2)
         endassociate
         call ui_set_window_pos(ctx, w, sz(1), sz(2), 0_int32)
         if (ctx%windows(w)%hidden_frames_cannot_skip /= 0_int32) ctx%windows(w)%set_pos_val = sfc ! kept while hidden (#9568)
      elseif (iand(fl, ImGuiWindowFlags_ChildMenu) /= 0_int32) then
         ctx%windows(w)%pos = find_best_window_pos_for_popup(ctx, w)
      elseif (iand(fl, ImGuiWindowFlags_Popup) /= 0_int32 .and. .not. pos_set .and. after_hidden) then
         ctx%windows(w)%pos = find_best_window_pos_for_popup(ctx, w)
      elseif (iand(fl, ImGuiWindowFlags_Tooltip) /= 0_int32 .and. .not. pos_set .and. .not. is_child) then
         ctx%windows(w)%pos = find_best_window_pos_for_popup(ctx, w) ! a tooltip follows the mouse
      endif
      vp = [0.0_c_float, 0.0_c_float, ctx%display_size(1), ctx%display_size(2)]
      vis_pad(1) = im_max(ctx%style%display_window_padding(1), ctx%style%display_safe_area_padding(1))
      vis_pad(2) = im_max(ctx%style%display_window_padding(2), ctx%style%display_safe_area_padding(2))
      vis_rect = ui_viewport_work_rect(ctx)
      vis_rect(1:2) = vis_rect(1:2) + vis_pad
      vis_rect(3:4) = vis_rect(3:4) - vis_pad
      associate(win => ctx%windows(w))
      if (.not. pos_set .and. .not. is_child) then
         if (vp(3) - vp(1) > 0.0_c_float .and. vp(4) - vp(2) > 0.0_c_float) then
            sfc = win%size
            if (iand(win%bg_click_flags, BG_CLICK_MOVE) == 0_int32 .and. iand(fl, ImGuiWindowFlags_NoTitleBar) == 0_int32) &
               sfc(2) = win%title_bar_height
            win%pos(1) = im_clamp(win%pos(1), vis_rect(1) - sfc(1), vis_rect(3))
            win%pos(2) = im_clamp(win%pos(2), vis_rect(2) - sfc(2), vis_rect(4))
         endif
      endif
      win%pos = im_trunc(win%pos)
      if (is_child .and. .not. docked) then
         win%window_rounding = ctx%style%child_rounding
      elseif (iand(fl, ImGuiWindowFlags_Popup) /= 0_int32 .and. iand(fl, ImGuiWindowFlags_Modal) == 0_int32) then
         win%window_rounding = ctx%style%popup_rounding
      else
         win%window_rounding = ctx%style%window_rounding
      endif
      want_focus = .false.
      if (just_activated .and. iand(fl, ImGuiWindowFlags_NoFocusOnAppearing) == 0_int32) then
         if (iand(fl, ImGuiWindowFlags_Popup) /= 0_int32) then
            want_focus = .true.
         elseif ((docked .or. .not. is_child) .and. iand(fl, ImGuiWindowFlags_Tooltip) == 0_int32) then
            want_focus = .true.
         endif
      endif
      endassociate
      if (ctx%test_engine_hook_items) call test_engine_register_window(ctx, w) ! G3 H8
      handle_borders = ctx%windows(w)%dock_node_as_host /= 0_int32 .or. .not. docked
      if (is_child) then
         if (ctx%windows(parent)%skip_items) handle_borders = .false.
      endif
      border_hovered = -1_int32
      border_held = -1_int32
      grip_col = 0_c_int32_t
      if (is_child .and. iand(fl, ImGuiWindowFlags_Popup) == 0_int32) then
         grip_count = 0_int32
         if (iand(ctx%windows(w)%child_flags, ImGuiChildFlags_ResizeX) /= 0_int32 .and. &
             iand(ctx%windows(w)%child_flags, ImGuiChildFlags_ResizeY) /= 0_int32) grip_count = 1_int32
      else
         grip_count = merge(2_int32, 1_int32, ctx%config_windows_resize_from_edges)
      endif
      if (handle_borders .and. .not. ctx%windows(w)%collapsed) then
         fit_mask = update_window_manual_resize(ctx, w, border_hovered, border_held, grip_count, grip_col, vis_rect)
         if (iand(fit_mask, 1_int32) /= 0_int32) cur_x = .true.
         if (iand(fit_mask, 2_int32) /= 0_int32) cur_y = .true.
      endif
      associate(win => ctx%windows(w), st => ctx%style)
      win%resize_border_hovered = border_hovered
      win%resize_border_held = border_held
      ! scrollbars
      if (.not. win%collapsed) then
         avail_cur = [win%size_full(1), win%size_full(2) - (win%deco_outer_y1 + win%deco_outer_y2)]
         avail_last(1) = (win%inner_rect(3) - win%inner_rect(1)) + sb_last(1)
         avail_last(2) = (win%inner_rect(4) - win%inner_rect(2)) + sb_last(2)
         needed = 0.0_c_float
         if (.not. just_created) needed = win%content_size + win%window_padding * 2.0_c_float
         size_sb(1) = merge(avail_cur(1), avail_last(1), cur_x)
         size_sb(2) = merge(avail_cur(2), avail_last(2), cur_y)
         sbx_prev = win%scrollbar_x
         win%scrollbar_y = iand(fl, ImGuiWindowFlags_AlwaysVerticalScrollbar) /= 0_int32 .or. &
                           (needed(2) > size_sb(2) .and. iand(fl, ImGuiWindowFlags_NoScrollbar) == 0_int32)
         sb_w = 0.0_c_float ! not merge(): nvfortran 26.9 -Munixlogical emits a float compare of the logical (bad IR)
         if (win%scrollbar_y) sb_w = st%scrollbar_size
         win%scrollbar_x = iand(fl, ImGuiWindowFlags_AlwaysHorizontalScrollbar) /= 0_int32 .or. &
                           (needed(1) > size_sb(1) - sb_w .and. &
                            iand(fl, ImGuiWindowFlags_NoScrollbar) == 0_int32 .and. &
                            iand(fl, ImGuiWindowFlags_HorizontalScrollbar) /= 0_int32)
         hist = iand(ishft(win%scrollbar_x_history, 1), 255_int32)
         if (sbx_prev .neqv. win%scrollbar_x) hist = ior(hist, 1_int32)
         win%scrollbar_x_history = hist
         bits = popcnt(hist)
         win%scrollbar_x_stabilize = hist /= 0_int32 .and. bits >= 4_int32
         if (win%scrollbar_x_stabilize) win%scrollbar_x = .true.
         if (win%scrollbar_x .and. .not. win%scrollbar_y) &
            win%scrollbar_y = needed(2) > size_sb(2) - st%scrollbar_size .and. iand(fl, ImGuiWindowFlags_NoScrollbar) == 0_int32
         win%scrollbar_sizes = 0.0_c_float
         if (win%scrollbar_y) win%scrollbar_sizes(1) = st%scrollbar_size
         if (win%scrollbar_x) win%scrollbar_sizes(2) = st%scrollbar_size
         win%deco_outer_x2 = win%deco_outer_x2 + win%scrollbar_sizes(1)
         win%deco_outer_y2 = win%deco_outer_y2 + win%scrollbar_sizes(2)
      endif
      ! rects not affected by scrolling
      if (is_child .and. iand(fl, ImGuiWindowFlags_Popup) == 0_int32) then
         host = ctx%windows(parent)%clip_rect
      else
         host = vp
      endif
      tb = ui_title_bar_rect(win)
      win%outer_rect_clipped = ui_window_rect(win)
      if (docked) win%outer_rect_clipped(2) = win%outer_rect_clipped(2) + win%title_bar_height
      call rect_clip_with(win%outer_rect_clipped, host)
      win%inner_rect(1) = win%pos(1) + win%deco_outer_x1
      win%inner_rect(2) = win%pos(2) + win%deco_outer_y1
      win%inner_rect(3) = win%pos(1) + win%size(1) - win%deco_outer_x2
      win%inner_rect(4) = win%pos(2) + win%size(2) - win%deco_outer_y2
      if (iand(fl, ImGuiWindowFlags_MenuBar) /= 0_int32 .or. iand(fl, ImGuiWindowFlags_NoTitleBar) == 0_int32) then
         top_border = st%frame_border_size
      else
         top_border = win%window_border_size
      endif
      win%inner_clip_rect(1) = im_floor(0.5_c_float + win%inner_rect(1) + win%window_border_size * 0.5_c_float)
      win%inner_clip_rect(2) = im_floor(0.5_c_float + win%inner_rect(2) + top_border * 0.5_c_float)
      win%inner_clip_rect(3) = im_floor(win%inner_rect(3) - win%window_border_size * 0.5_c_float)
      win%inner_clip_rect(4) = im_floor(win%inner_rect(4) - win%window_border_size * 0.5_c_float)
      call rect_clip_with_full(win%inner_clip_rect, host)
      ! scrolling
      win%scroll_max(1) = im_max(0.0_c_float, win%content_size(1) + win%window_padding(1) * 2.0_c_float - &
                                              (win%inner_rect(3) - win%inner_rect(1)))
      win%scroll_max(2) = im_max(0.0_c_float, win%content_size(2) + win%window_padding(2) * 2.0_c_float - &
                                              (win%inner_rect(4) - win%inner_rect(2)))
      win%scroll = ui_calc_next_scroll(win)
      win%scroll_target = FLT_MAX
      win%deco_inner_x1 = 0.0_c_float
      win%deco_inner_y1 = 0.0_c_float
      endassociate
      ! drawing: the list's density, texture and outer clip rect
      call ui_dl_set_pixel_density(ctx%windows(w)%draw_list, ctx%fb_scale(1))
      call ui_dl_push_texture(ctx%windows(w)%draw_list, ctx%atlas_ref, 0_c_long_long)
      call push_clip(ctx%windows(w), host(1), host(2), host(3), host(4), .false.)
      ! decorations (RenderWindowDecorations), a child's into its parent's list when nothing overlaps
      in_parent = .false.
      if (is_child .and. iand(fl, ior(ImGuiWindowFlags_Popup, ImGuiWindowFlags_Tooltip)) == 0_int32) then
         prev = 0_int32
         if (ctx%windows(parent)%n_child_windows >= 2_int32) &
            prev = ctx%windows(parent)%child_windows(ctx%windows(parent)%n_child_windows - 1_int32)
         overlap = .false.
         if (prev > 0_int32) overlap = rect_overlaps(ui_window_rect(ctx%windows(prev)), ui_window_rect(ctx%windows(w)))
         associate(own => ctx%windows(w)%draw_list, pl => ctx%windows(ctx%windows(parent)%dl_window)%draw_list)
         in_parent = own%ch(own%cur)%cmd%count(own%ch(own%cur)%cmd%n) == 0_int32 .and. pl%dl%nvtx /= 0_int32 .and. &
                     .not. overlap
         endassociate
      endif
      if (in_parent) ctx%windows(w)%dl_window = ctx%windows(parent)%dl_window
      highlight = want_focus
      hw = ctx%nav_window ! the window to highlight: Ctrl+Tab's target, else the focused one (P23)
      if (ctx%nav_windowing_target > 0_int32) hw = ctx%nav_windowing_target
      if (hw > 0_int32) then
         highlight = highlight .or. ctx%windows(w)%root_title_bar == ctx%windows(hw)%root_title_bar
         if (ctx%windows(w)%dock_node /= 0_int32) & ! P24
            highlight = highlight .or. ctx%windows(w)%dock_node == ctx%windows(hw)%dock_node
      endif
      grip_draw = im_trunc(im_max(ctx%font_size * 1.10_c_float, &
                                  ctx%windows(w)%window_rounding + 1.0_c_float + ctx%font_size * 0.2_c_float))
      if (.not. docked .or. ctx%windows(w)%dock_tab_is_visible) & ! a docked window's tab not selected: not drawn (P24)
         call render_window_decorations(ctx, w, tb, highlight, handle_borders, grip_count, grip_col, grip_draw)
      ctx%windows(w)%dl_window = w
      ! rects affected by scrolling, the layout's state
      associate(win => ctx%windows(w), st => ctx%style)
      allow_x = iand(fl, ImGuiWindowFlags_NoScrollbar) == 0_int32 .and. iand(fl, ImGuiWindowFlags_HorizontalScrollbar) /= 0_int32
      allow_y = iand(fl, ImGuiWindowFlags_NoScrollbar) == 0_int32
      if (win%content_size_explicit(1) /= 0.0_c_float) then
         wsx = win%content_size_explicit(1)
      else
         wsx = im_max(merge(win%content_size(1), 0.0_c_float, allow_x), &
                      win%size(1) - win%window_padding(1) * 2.0_c_float - (win%deco_outer_x1 + win%deco_outer_x2))
      endif
      if (win%content_size_explicit(2) /= 0.0_c_float) then
         wsy = win%content_size_explicit(2)
      else
         wsy = im_max(merge(win%content_size(2), 0.0_c_float, allow_y), &
                      win%size(2) - win%window_padding(2) * 2.0_c_float - (win%deco_outer_y1 + win%deco_outer_y2))
      endif
      win%work_rect(1) = im_trunc(win%inner_rect(1) - win%scroll(1) + im_max(win%window_padding(1), win%window_border_size))
      win%work_rect(2) = im_trunc(win%inner_rect(2) - win%scroll(2) + im_max(win%window_padding(2), win%window_border_size))
      win%work_rect(3) = win%work_rect(1) + wsx
      win%work_rect(4) = win%work_rect(2) + wsy
      win%parent_work_rect = win%work_rect
      win%content_region_rect(1) = win%pos(1) - win%scroll(1) + win%window_padding(1) + win%deco_outer_x1
      win%content_region_rect(2) = win%pos(2) - win%scroll(2) + win%window_padding(2) + win%deco_outer_y1
      if (win%content_size_explicit(1) /= 0.0_c_float) then
         win%content_region_rect(3) = win%content_region_rect(1) + win%content_size_explicit(1)
      else
         win%content_region_rect(3) = win%content_region_rect(1) + &
            (win%size(1) - win%window_padding(1) * 2.0_c_float - (win%deco_outer_x1 + win%deco_outer_x2))
      endif
      if (win%content_size_explicit(2) /= 0.0_c_float) then
         win%content_region_rect(4) = win%content_region_rect(2) + win%content_size_explicit(2)
      else
         win%content_region_rect(4) = win%content_region_rect(2) + &
            (win%size(2) - win%window_padding(2) * 2.0_c_float - (win%deco_outer_y1 + win%deco_outer_y2))
      endif
      win%indent = win%deco_outer_x1 + win%window_padding(1) - win%scroll(1)
      win%group_offset = 0.0_c_float
      win%columns_offset = 0.0_c_float
      hx = real(win%pos(1), real64) + real(win%window_padding(1), real64) - real(win%scroll(1), real64) + &
           real(win%deco_outer_x1, real64) + real(win%columns_offset, real64)
      hy = real(win%pos(2), real64) + real(win%window_padding(2), real64) - real(win%scroll(2), real64) + &
           real(win%deco_outer_y1, real64)
      win%cursor_start_pos = [real(hx, c_float), real(hy, c_float)]
      win%cursor_pos = win%cursor_start_pos
      win%cursor_pos_prev_line = win%cursor_pos
      win%cursor_max_pos = win%cursor_start_pos
      win%ideal_max_pos = win%cursor_start_pos
      win%curr_line_size = 0.0_c_float
      win%prev_line_size = 0.0_c_float
      win%curr_line_text_base_offset = 0.0_c_float
      win%prev_line_text_base_offset = 0.0_c_float
      win%is_same_line = .false.
      win%is_set_pos = .false.
      win%nav_layer_current = UI_LAYER_MAIN
      win%nav_layers_active_mask = win%nav_layers_active_mask_next
      win%nav_layers_active_mask_next = 0_int32
      win%nav_is_scroll_pushable_x = .true. ! P23
      win%nav_hide_highlight_one_frame = .false.
      win%nav_window_has_scroll_y = win%scroll_max(2) > 0.0_c_float
      win%n_child_windows = 0_int32
      win%layout_type = UI_LAYOUT_VERTICAL
      win%parent_layout_type = UI_LAYOUT_VERTICAL
      if (parent > 0_int32) win%parent_layout_type = ctx%windows(parent)%layout_type
      if (is_child .and. .not. docked) then
         resizable = win%size(1) > 0.0_c_float .and. &
                     iand(win%child_flags, ior(ImGuiChildFlags_AutoResizeX, ImGuiChildFlags_AlwaysAutoResize)) == 0_int32
      else
         resizable = win%size(1) > 0.0_c_float .and. iand(fl, ImGuiWindowFlags_AlwaysAutoResize) == 0_int32
      endif
      if (resizable) then
         win%item_width_default = im_trunc(win%size(1) * 0.65_c_float)
      else
         win%item_width_default = im_trunc(ctx%font_size * 16.0_c_float)
      endif
      win%item_width = win%item_width_default
      win%n_item_width = 0_int32
      win%text_wrap_pos = -1.0_c_float
      win%n_text_wrap_pos = 0_int32
      win%tree_depth = 0_int32
      win%menu_bar_appending = .false.
      call ui_menu_columns_update(win, st%item_spacing(1), just_activated)
      if (iand(fl, ImGuiWindowFlags_Modal) /= 0_int32) &
         win%modal_dim_bg_color = ui_color_convert_u32(st%colors(:, ImGuiCol_ModalWindowDimBg))
      if (win%auto_fit_frames_x > 0_int32) win%auto_fit_frames_x = win%auto_fit_frames_x - 1_int32
      if (win%auto_fit_frames_y > 0_int32) win%auto_fit_frames_y = win%auto_fit_frames_y - 1_int32
      endassociate
      ctx%nw_has = 0_int32
      if (want_focus) call ui_focus_window(ctx, w, UI_FOCUS_UNLESS_BELOW_MODAL)
      if (want_focus .and. w == ctx%nav_window) call ui_nav_init_window(ctx, w, .false.)
      ! title bar: the collapse and close buttons
      if (iand(fl, ImGuiWindowFlags_NoTitleBar) == 0_int32 .and. .not. docked) &
         call title_bar_contents(ctx, w, tb(1) + ctx%windows(w)%window_border_size, tb(2), &
                                 tb(3) - ctx%windows(w)%window_border_size, tb(4), name, p_open)
      ctx%windows(w)%hit_test_hole_size = 0_int32 ! P24
      ! docking (P24): the window moved is a drag and drop source, a window a target
      if (ctx%config_docking_enable .and. associated(ctx%dock_hook)) call ctx%dock_hook(ctx, UI_DOCK_EV_SOURCE_TARGET, w)
      associate(win => ctx%windows(w))
      if (is_child) then
         win%bg_click_flags = ctx%windows(parent)%bg_click_flags
      else
         win%bg_click_flags = merge(0_int32, BG_CLICK_MOVE, ctx%config_windows_move_from_title_bar_only)
      endif
      endassociate
      if (iand(fl, ImGuiWindowFlags_Tooltip) /= 0_int32) ctx%tooltip_previous_window = w
      hover_tb = ui_is_mouse_hovering_rect(ctx, tb(1), tb(2), tb(3), tb(4), .false.)
      ctx%windows(w)%window_item_status_flags = merge(UI_ISF_HOVERED_RECT, 0_int32, hover_tb)
      call ui_set_last_item_data(ctx, ctx%windows(w)%move_id, ctx%current_item_flags, &
                                 ctx%windows(w)%window_item_status_flags, tb)
      if (ctx%test_engine_hook_items) then ! G3 H8: the title bar (or tab) by its MoveId
         if (iand(fl, ImGuiWindowFlags_NoTitleBar) == 0_int32) &
            call ctx%item_add_hook(ctx, ctx%last_item_id, ctx%last_item_rect, .true.)
      endif
   else
      ctx%current_window = w
      ctx%nw_has = 0_int32
      tb = ui_title_bar_rect(ctx%windows(w))
      call ui_set_last_item_data(ctx, ctx%windows(w)%move_id, ctx%current_item_flags, &
                                 ctx%windows(w)%window_item_status_flags, tb)
   endif
   associate(win => ctx%windows(w))
   if (iand(win%flags, ImGuiWindowFlags_DockNodeHost) == 0_int32) & ! P24
      call push_clip(win, win%inner_clip_rect(1), win%inner_clip_rect(2), win%inner_clip_rect(3), win%inner_clip_rect(4), &
                     .true.)
   win%write_accessed = .false.
   win%begin_count = win%begin_count + 1_int32
   endassociate
   if (first_begin) then
      associate(win => ctx%windows(w))
      if (win%dock_is_active .and. .not. win%dock_tab_is_visible) then ! P24: selected next frame, or hidden
         if (win%last_frame_just_focused == ctx%frame_count) then
            win%hidden_frames_cannot_skip = 1_int32
         else
            win%hidden_frames_can_skip = 1_int32
         endif
      endif
      if (iand(fl, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. iand(fl, ImGuiWindowFlags_ChildMenu) == 0_int32) then
         if (win%outer_rect_clipped(1) >= win%outer_rect_clipped(3) .or. &
             win%outer_rect_clipped(2) >= win%outer_rect_clipped(4)) then
            if (win%auto_fit_frames_x > 0_int32 .or. win%auto_fit_frames_y > 0_int32) then
               win%hidden_frames_cannot_skip = 1_int32
            else
               win%hidden_frames_can_skip = 1_int32
            endif
         endif
         if (parent > 0_int32) then
            if (ctx%windows(parent)%collapsed .or. ctx%windows(parent)%hidden_frames_can_skip > 0_int32) &
               win%hidden_frames_can_skip = 1_int32
            if (ctx%windows(parent)%hidden_frames_cannot_skip > 0_int32) win%hidden_frames_cannot_skip = 1_int32
         endif
      endif
      if (ctx%style%alpha <= 0.0_c_float) win%hidden_frames_can_skip = 1_int32
      hidden_regular = win%hidden_frames_can_skip > 0_int32 .or. win%hidden_frames_cannot_skip > 0_int32
      win%hidden = hidden_regular .or. win%hidden_frames_render_only > 0_int32
      win%skip_items = .false.
      if (win%collapsed .or. .not. win%active .or. hidden_regular) then
         if (win%auto_fit_frames_x <= 0_int32 .and. win%auto_fit_frames_y <= 0_int32 .and. &
             win%hidden_frames_cannot_skip <= 0_int32) win%skip_items = .true.
      endif
      if (win%skip_items) win%nav_layers_active_mask_next = win%nav_layers_active_mask
      endassociate
   endif
   visible = .not. ctx%windows(w)%skip_items
   endfunction ui_begin

   subroutine render_window_decorations(ctx, w, tb, highlight, handle_borders, grip_count, grip_col, grip_draw)
   !< `RenderWindowDecorations(...)`: a collapsed window's title bar; else the background (its alpha set by
   !< `SetNextWindowBgAlpha`), the title bar, the menu bar's background, the scrollbars (items and drawing), the resize
   !< grips and the borders; into the list of `dl_window`.
   type(ui_context),   intent(inout) :: ctx            !< Context.
   integer(int32),     intent(in)    :: w              !< Window (the current one).
   real(c_float),      intent(in)    :: tb(4)          !< Title bar rect.
   logical,            intent(in)    :: highlight      !< Title bar highlighted (focused).
   logical,            intent(in)    :: handle_borders !< Borders and grips handled.
   integer(int32),     intent(in)    :: grip_count     !< Resize grips.
   integer(c_int32_t), intent(in)    :: grip_col(4)    !< Their colours.
   real(c_float),      intent(in)    :: grip_draw      !< Their drawn size.
   real(c_float), parameter :: GRIP_CORNER(2, 0:3) = reshape([1.0_c_float, 1.0_c_float, 0.0_c_float, 1.0_c_float, &
                                                              0.0_c_float, 0.0_c_float, 1.0_c_float, 0.0_c_float], &
                                                             [2, 4]) !< `resize_grip_def`'s CornerPosN.
   real(c_float), parameter :: GRIP_INNER(2, 0:3) = reshape([-1.0_c_float, -1.0_c_float, 1.0_c_float, -1.0_c_float, &
                                                             1.0_c_float, 1.0_c_float, -1.0_c_float, 1.0_c_float], &
                                                            [2, 4]) !< ... InnerDir.
   real(c_float)      :: backup        !< FrameBorderSize kept.
   real(c_float)      :: rounding      !< Window rounding.
   real(c_float)      :: border        !< Window border size.
   real(c_float)      :: alpha         !< Background alpha.
   real(c_float)      :: mb(4)         !< Menu bar rect.
   real(c_float)      :: wr(4)         !< Window rect.
   real(c_float)      :: corner(2)     !< A grip's corner.
   real(c_float)      :: bi            !< Border inside.
   real(c_float)      :: d1(2), d2(2)  !< A grip's points' offsets.
   integer(c_int32_t) :: col           !< Colour.
   integer(c_int)     :: rf            !< Rounded corners.
   integer(int32)     :: fl            !< Window flags.
   integer(int32)     :: lw            !< Window drawn into.
   integer(int32)     :: n             !< Grip.
   logical            :: docked        !< DockIsActive (P24).
   integer(int32)     :: host          !< Its dock node's host window (P24).
   real(c_float)      :: bg(4)         !< A docked window's background rect (P24).

   fl = ctx%windows(w)%flags
   lw = ctx%windows(w)%dl_window
   ctx%windows(w)%skip_items = .false.
   ctx%windows(w)%nav_layer_current = UI_LAYER_MENU
   rounding = ctx%windows(w)%window_rounding
   border = ctx%windows(w)%window_border_size
   if (ctx%windows(w)%collapsed) then
      backup = ctx%style%frame_border_size
      ctx%style%frame_border_size = border
      if (highlight .and. ctx%nav_cursor_visible) then
         col = ui_color_u32(ctx, ImGuiCol_TitleBgActive)
      else
         col = ui_color_u32(ctx, ImGuiCol_TitleBgCollapsed)
      endif
      call ui_render_frame(ctx, tb(1), tb(2), tb(3), tb(4), col, .true., rounding)
      ctx%style%frame_border_size = backup
   else
      wr = ui_window_rect(ctx%windows(w))
      docked = ctx%windows(w)%dock_is_active
      ! background
      if (iand(fl, ImGuiWindowFlags_NoBackground) == 0_int32) then
         if (iand(fl, ior(ImGuiWindowFlags_Tooltip, ImGuiWindowFlags_Popup)) /= 0_int32) then
            col = ui_color_u32(ctx, ImGuiCol_PopupBg)
         elseif (iand(fl, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. .not. docked) then
            col = ui_color_u32(ctx, ImGuiCol_ChildBg)
         else
            col = ui_color_u32(ctx, ImGuiCol_WindowBg)
         endif
         if (iand(ctx%nw_has, UI_NWD_HAS_BG_ALPHA) /= 0_int32) then
            alpha = ctx%nw_bg_alpha
            col = ior(iand(col, int(z'00FFFFFF', c_int32_t)), &
                      to_u32(ishft(int(int(im_saturate(alpha) * 255.0_c_float + 0.5_c_float, int32), int64), 24)))
         endif
         ! a docked window's background goes into its host's list, behind the decorations (P24)
         if (docked) ctx%dock%nodes(ctx%windows(w)%dock_node)%last_bg_color = col
         if (iand(fl, ImGuiWindowFlags_DockNodeHost) /= 0_int32) col = 0_c_int32_t
         if (iand(int(col, int64), 4278190080_int64) /= 0_int64) then
            if (docked) then
               host = ctx%dock%nodes(ctx%windows(w)%dock_node)%host_window
               bg = [wr(1), wr(2) + ctx%windows(w)%title_bar_height, wr(3), wr(4)]
               rf = ui_calc_rounding_flags_for_rect_in_rect(bg, ui_window_rect(ctx%windows(host)), 0.0_c_float)
               call ui_dl_channels_set_current(ctx%windows(host)%draw_list, 0_int32)
               call ui_dl_add_rect_filled(ctx%windows(host)%draw_list, bg(1), bg(2), bg(3), bg(4), col, rounding, rf)
               call ui_dl_channels_set_current(ctx%windows(host)%draw_list, 1_int32)
            else
               rf = merge(ImDrawFlags_RoundAll, ImDrawFlags_RoundBottom, iand(fl, ImGuiWindowFlags_NoTitleBar) /= 0_int32)
               call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, wr(1), wr(2) + ctx%windows(w)%title_bar_height, &
                                          wr(3), wr(4), col, rounding, rf)
            endif
         endif
      endif
      if (docked) ctx%dock%nodes(ctx%windows(w)%dock_node)%is_bg_drawn_this_frame = .true.
      ! title bar
      if (iand(fl, ImGuiWindowFlags_NoTitleBar) == 0_int32 .and. .not. docked) then
         col = ui_color_u32(ctx, merge(ImGuiCol_TitleBgActive, ImGuiCol_TitleBg, highlight))
         call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, tb(1), tb(2), tb(3), tb(4), col, rounding, ImDrawFlags_RoundTop)
      endif
      ! menu bar
      if (iand(fl, ImGuiWindowFlags_MenuBar) /= 0_int32) then
         mb = ui_menu_bar_rect(ctx%windows(w))
         call rect_clip_with(mb, wr)
         col = ui_color_u32(ctx, ImGuiCol_MenuBarBg)
         call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, mb(1), mb(2), mb(3), mb(4), col, &
                                    merge(rounding, 0.0_c_float, iand(fl, ImGuiWindowFlags_NoTitleBar) /= 0_int32), &
                                    ImDrawFlags_RoundTop)
         if (ctx%style%frame_border_size > 0.0_c_float .and. mb(4) < wr(4)) then
            col = ui_color_u32(ctx, ImGuiCol_Border)
            call ui_dl_add_line_h(ctx%windows(lw)%draw_list, mb(1) + border, mb(3) - border, mb(4), col, &
                                  ctx%style%frame_border_size, ImDrawFlags_StrokeCenterBiased)
         endif
      endif
      ! a docked window's hidden tab bar: the triangle that shows it again; dragged, it pulls the window out (P24)
      if (docked) call unhide_triangle(ctx, w)
      ! scrollbars
      if (ctx%windows(w)%scrollbar_x) call scrollbar(ctx, w, 1_int32)
      if (ctx%windows(w)%scrollbar_y) call scrollbar(ctx, w, 2_int32)
      ! resize grips
      if (handle_borders .and. iand(fl, ImGuiWindowFlags_NoResize) == 0_int32) then
         wr = ui_window_rect(ctx%windows(w))
         bi = real(int(border * 0.5_c_float + 0.5_c_float, int32), c_float)
         do n = 0_int32, grip_count - 1_int32
            col = grip_col(n + 1_int32)
            if (iand(int(col, int64), 4278190080_int64) == 0_int64) cycle
            corner(1) = wr(1) + (wr(3) - wr(1)) * GRIP_CORNER(1, n)
            corner(2) = wr(2) + (wr(4) - wr(2)) * GRIP_CORNER(2, n)
            if (iand(n, 1_int32) /= 0_int32) then
               d1 = [bi, grip_draw]
               d2 = [grip_draw, bi]
            else
               d1 = [grip_draw, bi]
               d2 = [bi, grip_draw]
            endif
            associate(l => ctx%windows(lw)%draw_list)
            call ui_dl_path_line_to(l, corner(1) + GRIP_INNER(1, n) * d1(1), corner(2) + GRIP_INNER(2, n) * d1(2))
            call ui_dl_path_line_to(l, corner(1) + GRIP_INNER(1, n) * d2(1), corner(2) + GRIP_INNER(2, n) * d2(2))
            call ui_dl_path_arc_to_fast(l, corner(1) + GRIP_INNER(1, n) * (rounding + bi), &
                                        corner(2) + GRIP_INNER(2, n) * (rounding + bi), rounding, 3_int32 * n, &
                                        3_int32 * n + 3_int32)
            call ui_dl_path_fill_convex(l, col, 0_c_int)
            endassociate
         enddo
      endif
      ! borders
      if (handle_borders) call render_window_outer_borders(ctx, w)
   endif
   ctx%windows(w)%nav_layer_current = UI_LAYER_MAIN
   endsubroutine render_window_decorations

   subroutine test_engine_register_window(ctx, w)
   !< Begin's registration of the whole window in the test engine's items (G3 H8): its rectangle and its name, its ID
   !< stack emptied meanwhile (the window is not its own parent), hovered when it is the hovered window.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.
   integer(int32)                  :: n   !< The ID stack's entries kept.

   n = ctx%windows(w)%ids%n
   ctx%windows(w)%ids%n = 0_int32
   call ctx%item_add_hook(ctx, ctx%windows(w)%id, [ctx%windows(w)%pos, ctx%windows(w)%pos + ctx%windows(w)%size], .false.)
   call ctx%item_info_hook(ctx, ctx%windows(w)%id, ctx%windows(w)%name, &
                           merge(UI_ISF_HOVERED_RECT, 0_int32, ctx%hovered_window == w))
   ctx%windows(w)%ids%n = n
   endsubroutine test_engine_register_window

   subroutine unhide_triangle(ctx, w)
   !< `RenderWindowDecorations`' "Unhide tab bar": a docked window whose node's tab bar is hidden (not `NoTabBar`) has
   !< a small triangle at the node's corner; clicked, the tab bar shows again; dragged, the window is pulled out
   !< (figure_ui_dock's `StartMouseMovingWindowOrNode`, through `ctx%dock_hook`).
   type(ui_context), intent(inout) :: ctx  !< Context.
   integer(int32),   intent(in)    :: w    !< Window (docked, the current one).
   integer(int32)                  :: n    !< Its node.
   integer(int32)                  :: id   !< The triangle's ID.
   integer(int32)                  :: lw   !< Window drawn into.
   integer(c_int32_t)              :: col  !< Colour.
   real(c_float)                   :: sz_draw, sz_hit, p(2), r(4) !< Geometry.
   logical                         :: hovered, held, pressed !< Button state.

   n = ctx%windows(w)%dock_node
   if (n == 0_int32) return
   if (iand(ctx%dock%nodes(n)%merged_flags, UI_DNF_HIDDEN_TAB_BAR) == 0_int32 .or. &
       iand(ctx%dock%nodes(n)%merged_flags, UI_DNF_NO_TAB_BAR) /= 0_int32) return
   sz_draw = im_trunc(ctx%font_size * 0.70_c_float)
   sz_hit = im_trunc(ctx%font_size * 0.55_c_float)
   p = ctx%dock%nodes(n)%pos
   r = [p(1), p(2), p(1) + sz_hit, p(2) + sz_hit]
   id = ui_window_get_id(ctx%windows(w), '#UNHIDE')
   call ui_keep_alive_id(ctx, id)
   pressed = ui_button_behavior(ctx, r, id, hovered, held, ImGuiButtonFlags_FlattenChildren)
   if (pressed) then
      ctx%dock%nodes(n)%want_hidden_tab_bar_toggle = .true.
   elseif (held .and. ui_is_mouse_dragging(ctx, 0_int32) .and. associated(ctx%dock_hook)) then
      call ctx%dock_hook(ctx, UI_DOCK_EV_UNHIDE_DRAG, w)
   endif
   if ((held .and. hovered) .or. (ctx%dock%nodes(n)%is_focused .and. .not. hovered)) then
      col = ui_color_u32(ctx, ImGuiCol_ButtonActive)
   elseif (hovered) then
      col = ui_color_u32(ctx, ImGuiCol_ButtonHovered)
   else
      col = ui_color_u32(ctx, ImGuiCol_Button)
   endif
   lw = ctx%windows(w)%dl_window
   call ui_dl_add_triangle_filled(ctx%windows(lw)%draw_list, p(1), p(2), p(1) + sz_draw, p(2), p(1), p(2) + sz_draw, col)
   endsubroutine unhide_triangle

   subroutine render_window_outer_borders(ctx, w)
   !< `RenderWindowOuterBorders(window)`: the border (or a resizable child's resizable sides), the border hovered or
   !< held for resizing (thicker, highlighted), the line under the title bar.
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: w      !< Window.
   real(c_float)                   :: bs     !< Border size.
   real(c_float)                   :: y      !< Line under the title bar.
   real(c_float)                   :: wr(4)  !< Window rect.
   integer(c_int32_t)              :: col    !< Border colour.
   integer(c_int32_t)              :: col_r  !< Resizing border colour.
   integer(int32)                  :: lw     !< Window drawn into.
   integer(int32)                  :: n      !< Border.

   lw = ctx%windows(w)%dl_window
   bs = ctx%windows(w)%window_border_size
   col = ui_color_u32(ctx, ImGuiCol_Border)
   wr = ui_window_rect(ctx%windows(w))
   if (bs > 0.0_c_float .and. iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoBackground) == 0_int32) then
      call ui_dl_add_rect(ctx%windows(lw)%draw_list, wr(1), wr(2), wr(3), wr(4), col, ctx%windows(w)%window_rounding, bs, &
                          0_c_int)
   elseif (bs > 0.0_c_float) then
      if (iand(ctx%windows(w)%child_flags, ImGuiChildFlags_ResizeX) /= 0_int32) call outer_single_border(ctx, w, 1_int32, col, bs)
      if (iand(ctx%windows(w)%child_flags, ImGuiChildFlags_ResizeY) /= 0_int32) call outer_single_border(ctx, w, 3_int32, col, bs)
   endif
   if (ctx%windows(w)%resize_border_hovered /= -1_int32 .or. ctx%windows(w)%resize_border_held /= -1_int32) then
      if (ctx%windows(w)%resize_border_held /= -1_int32) then
         n = ctx%windows(w)%resize_border_held
         col_r = ui_color_u32(ctx, ImGuiCol_SeparatorActive)
      else
         n = ctx%windows(w)%resize_border_hovered
         col_r = ui_color_u32(ctx, ImGuiCol_SeparatorHovered)
      endif
      call outer_single_border(ctx, w, n, col_r, im_max(2.0_c_float, ctx%windows(w)%window_border_size))
   endif
   if (ctx%style%frame_border_size > 0.0_c_float .and. iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoTitleBar) == 0_int32 &
       .and. .not. ctx%windows(w)%dock_is_active) then
      y = ctx%windows(w)%pos(2) + ctx%windows(w)%title_bar_height - 1.0_c_float
      call ui_dl_add_line_h(ctx%windows(lw)%draw_list, ctx%windows(w)%pos(1) + bs, ctx%windows(w)%pos(1) + &
                            ctx%windows(w)%size(1) - bs, y, col, ctx%style%frame_border_size, ImDrawFlags_StrokeCenterBiased)
   endif
   endsubroutine render_window_outer_borders

   subroutine outer_single_border(ctx, w, n, col, thickness)
   !< `RenderWindowOuterSingleBorder(window, border_n, col, size)`: one side of the border, its rounded ends.
   type(ui_context),   intent(inout) :: ctx       !< Context.
   integer(int32),     intent(in)    :: w         !< Window.
   integer(int32),     intent(in)    :: n         !< Border (0 left, 1 right, 2 up, 3 down).
   integer(c_int32_t), intent(in)    :: col       !< Colour.
   real(c_float),      intent(in)    :: thickness !< Thickness [pixels].
   real(c_float), parameter :: IM_PI = 3.14159265358979323846_c_float !< IM_PI, as a float.
   real(c_float), parameter :: INNER(2, 0:3) = reshape([1.0_c_float, 0.0_c_float, -1.0_c_float, 0.0_c_float, &
                                                        0.0_c_float, 1.0_c_float, 0.0_c_float, -1.0_c_float], &
                                                       [2, 4]) !< `resize_border_def`'s InnerDir.
   real(c_float), parameter :: SEG1(2, 0:3) = reshape([0.0_c_float, 1.0_c_float, 1.0_c_float, 0.0_c_float, &
                                                       0.0_c_float, 0.0_c_float, 1.0_c_float, 1.0_c_float], &
                                                      [2, 4]) !< ... SegmentN1.
   real(c_float), parameter :: SEG2(2, 0:3) = reshape([0.0_c_float, 0.0_c_float, 1.0_c_float, 1.0_c_float, &
                                                       1.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float], &
                                                      [2, 4]) !< ... SegmentN2.
   real(c_float), parameter :: OUTER(0:3) = [IM_PI * 1.00_c_float, IM_PI * 0.00_c_float, IM_PI * 1.50_c_float, &
                                             IM_PI * 0.50_c_float] !< ... OuterAngle.
   real(c_float)                     :: r      !< Rounding.
   real(c_float)                     :: br(4)  !< Border rect.
   real(c_float)                     :: cx, cy !< Arc centre.
   integer(int32)                    :: lw     !< Window drawn into.

   lw = ctx%windows(w)%dl_window
   r = ctx%windows(w)%window_rounding
   br = resize_border_rect(ctx%windows(w), n, r, 0.0_c_float)
   associate(l => ctx%windows(lw)%draw_list)
   cx = br(1) + (br(3) - br(1)) * SEG1(1, n) + 0.5_c_float + INNER(1, n) * r
   cy = br(2) + (br(4) - br(2)) * SEG1(2, n) + 0.5_c_float + INNER(2, n) * r
   call ui_dl_path_arc_to(l, cx, cy, r, OUTER(n) - IM_PI * 0.25_c_float, OUTER(n), 0_int32)
   cx = br(1) + (br(3) - br(1)) * SEG2(1, n) + 0.5_c_float + INNER(1, n) * r
   cy = br(2) + (br(4) - br(2)) * SEG2(2, n) + 0.5_c_float + INNER(2, n) * r
   call ui_dl_path_arc_to(l, cx, cy, r, OUTER(n), OUTER(n) + IM_PI * 0.25_c_float, 0_int32)
   call ui_dl_path_stroke(l, col, thickness, 0_c_int)
   endassociate
   endsubroutine outer_single_border

   pure function to_u32(v) result(col)
   !< An unsigned 32-bit value (in an `int64`) as an `ImU32`'s bits.
   integer(int64), intent(in) :: v   !< Value.
   integer(c_int32_t)         :: col !< Bits.

   if (v > 2147483647_int64) then
      col = int(v - 4294967296_int64, c_int32_t)
   else
      col = int(v, c_int32_t)
   endif
   endfunction to_u32

   subroutine push_child(ctx, parent, w)
   !< Append a child window to its parent's children this frame (`DC.ChildWindows.push_back`).
   type(ui_context), intent(inout) :: ctx    !< Context.
   integer(int32),   intent(in)    :: parent !< Parent window.
   integer(int32),   intent(in)    :: w      !< Child window.
   integer(int32), allocatable     :: grown(:) !< List grown.

   associate(p => ctx%windows(parent))
   if (p%n_child_windows >= size(p%child_windows, kind=int32)) then
      allocate(grown(2_int32 * size(p%child_windows, kind=int32)))
      grown(1:p%n_child_windows) = p%child_windows(1:p%n_child_windows)
      call move_alloc(grown, p%child_windows)
   endif
   ctx%windows(w)%begin_order_within_parent = p%n_child_windows
   p%n_child_windows = p%n_child_windows + 1_int32
   p%child_windows(p%n_child_windows) = w
   endassociate
   endsubroutine push_child

   subroutine reenable_room(ctx)
   !< `stack_reenable` as large as the Begin stack.
   type(ui_context), intent(inout) :: ctx   !< Context.
   real(c_float), allocatable      :: g(:)  !< Grown.

   if (.not. allocated(ctx%stack_reenable)) then
      allocate(ctx%stack_reenable(size(ctx%stack)))
   elseif (size(ctx%stack_reenable) < size(ctx%stack)) then
      allocate(g(size(ctx%stack)))
      g(1:size(ctx%stack_reenable)) = ctx%stack_reenable
      call move_alloc(g, ctx%stack_reenable)
   endif
   endsubroutine reenable_room

   subroutine grow_stack(ctx)
   !< Make room in the Begin stack.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32), allocatable     :: gi(:)    !< Windows grown.
   integer(int32), allocatable     :: gs(:,:)  !< Items grown.
   real(c_float),  allocatable     :: gr(:,:)  !< Rects grown.
   integer(int32)                  :: cap      !< New capacity.

   cap = 2_int32 * size(ctx%stack, kind=int32)
   allocate(gi(cap), gs(3, cap), gr(4, cap))
   gi(1:ctx%n_stack) = ctx%stack(1:ctx%n_stack)
   gs(:, 1:ctx%n_stack) = ctx%stack_item(:, 1:ctx%n_stack)
   gr(:, 1:ctx%n_stack) = ctx%stack_item_rect(:, 1:ctx%n_stack)
   call move_alloc(gi, ctx%stack)
   call move_alloc(gs, ctx%stack_item)
   call move_alloc(gr, ctx%stack_item_rect)
   endsubroutine grow_stack

   subroutine title_bar_contents(ctx, w, x0, y0, x1, y1, name, p_open)
   !< `RenderWindowTitleBarContents(window, title_bar_rect, name, p_open)`: the collapse button (`CollapseButton`) and
   !< the close button (`CloseButton`), items drawn when hovered or held, then the title (cut at `##`), aligned as the
   !< style's `WindowTitleAlign` says, clipped before the buttons.
   type(ui_context), intent(inout)           :: ctx    !< Context.
   integer(int32),   intent(in)              :: w      !< Window (the current one).
   real(c_float),    intent(in)              :: x0     !< Title bar's left (inside the border).
   real(c_float),    intent(in)              :: y0     !< Title bar's top.
   real(c_float),    intent(in)              :: x1     !< Title bar's right (inside the border).
   real(c_float),    intent(in)              :: y1     !< Title bar's bottom.
   character(len=*), intent(in)              :: name   !< Window name (the title shown up to `##`).
   logical,          intent(inout), optional :: p_open !< Close flag.
   integer(int32)                            :: backup !< Item flags kept.
   integer(int32)                            :: backup2 !< Item flags kept around the close button.
   integer(int32)                            :: id     !< Button ID.
   integer(int32)                            :: lw     !< Window drawn into.
   real(c_float)                             :: pad_l  !< Left padding.
   real(c_float)                             :: pad_r  !< Right padding.
   real(c_float)                             :: bsz    !< Button size.
   real(c_float)                             :: close_pos(2) !< Close button's position.
   real(c_float)                             :: coll_pos(2)  !< Collapse button's position.
   real(c_float)                             :: bb(4)  !< Button rect.
   real(c_float)                             :: bi(4)  !< Interaction rect.
   real(c_float)                             :: ratio  !< Area ratio.
   real(c_float)                             :: ex     !< Shrink x.
   real(c_float)                             :: ey     !< Shrink y.
   real(c_float)                             :: ts(2)  !< Title size.
   real(c_float)                             :: cent   !< Centerness of the alignment.
   real(c_float)                             :: pext   !< Padding extension.
   real(c_float)                             :: cc(2)  !< Cross centre.
   real(c_float)                             :: ce     !< Cross extent.
   real(c_float)                             :: cth    !< Cross thickness.
   real(c_float)                             :: lr(4)  !< Title layout rect.
   real(c_float)                             :: cr(4)  !< Title clip rect.
   integer(c_int32_t)                        :: bg_col !< Button colour.
   integer(c_int32_t)                        :: tx_col !< Text colour.
   logical                                   :: has_close !< A close button.
   logical                                   :: has_coll  !< A collapse button.
   logical                                   :: vis    !< ItemAdd's result.
   logical                                   :: hovered !< Hovered.
   logical                                   :: held   !< Held.
   logical                                   :: pressed !< Pressed.

   has_close = present(p_open)
   has_coll = iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoCollapse) == 0_int32 .and. &
              ctx%style%window_menu_button_position /= ImGuiDir_None
   backup = ctx%current_item_flags
   ctx%current_item_flags = ior(ctx%current_item_flags, ImGuiItemFlags_NoNavDefaultFocus)
   ctx%windows(w)%nav_layer_current = UI_LAYER_MENU
   pad_l = ctx%style%frame_padding(1)
   pad_r = ctx%style%frame_padding(1)
   bsz = ctx%font_size
   if (has_close) then
      close_pos = [x1 - pad_r - bsz, y0 + ctx%style%frame_padding(2)]
      pad_r = pad_r + (bsz + ctx%style%item_inner_spacing(1))
   endif
   if (has_coll .and. ctx%style%window_menu_button_position == ImGuiDir_Right) then
      coll_pos = [x1 - pad_r - bsz, y0 + ctx%style%frame_padding(2)]
      pad_r = pad_r + (bsz + ctx%style%item_inner_spacing(1))
   endif
   if (has_coll .and. ctx%style%window_menu_button_position == ImGuiDir_Left) then
      coll_pos = [x0 + pad_l, y0 + ctx%style%frame_padding(2)]
      pad_l = pad_l + (bsz + ctx%style%item_inner_spacing(1))
   endif
   lw = ctx%windows(w)%dl_window
   if (has_coll) then ! CollapseButton
      id = ids_get_str(ctx%windows(w)%ids, '#COLLAPSE')
      bb = [coll_pos(1), coll_pos(2), coll_pos(1) + ctx%font_size, coll_pos(2) + ctx%font_size]
      vis = ui_item_add(ctx, bb, id)
      pressed = ui_button_behavior(ctx, bb, id, hovered, held, 0_int32)
      if (pressed) ctx%windows(w)%want_collapse_toggle = .true.
      if (vis) then
         if (held .and. hovered) then
            bg_col = ui_color_u32(ctx, ImGuiCol_ButtonActive)
         elseif (hovered) then
            bg_col = ui_color_u32(ctx, ImGuiCol_ButtonHovered)
         else
            bg_col = ui_color_u32(ctx, ImGuiCol_Button)
         endif
         tx_col = ui_color_u32(ctx, ImGuiCol_Text)
         if (hovered .or. held) call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1), bb(2), bb(3), bb(4), bg_col, &
                                                          0.0_c_float, 0_c_int)
         call ui_render_nav_cursor(ctx, bb, id, UI_NAV_CURSOR_COMPACT)
         call ui_render_arrow(ctx, bb(1), bb(2), tx_col, merge(ImGuiDir_Right, ImGuiDir_Down, ctx%windows(w)%collapsed), &
                              1.0_c_float)
         if (ui_is_item_active(ctx) .and. ui_is_mouse_dragging(ctx, 0_int32)) then
            if ((ui_is_mouse_clicked(ctx, 0_int32) .or. ui_is_mouse_dragging(ctx, 0_int32)) .and. ctx%moving_window /= w) &
               call ui_start_mouse_moving_window(ctx, w)
         endif
      endif
   endif
   if (has_close) then ! CloseButton
      backup2 = ctx%current_item_flags
      ctx%current_item_flags = ior(ctx%current_item_flags, ImGuiItemFlags_NoFocus)
      id = ids_get_str(ctx%windows(w)%ids, '#CLOSE')
      bb = [close_pos(1), close_pos(2), close_pos(1) + ctx%font_size, close_pos(2) + ctx%font_size]
      bi = bb
      associate(o => ctx%windows(w)%outer_rect_clipped)
      ratio = ((o(3) - o(1)) * (o(4) - o(2))) / ((bb(3) - bb(1)) * (bb(4) - bb(2)))
      endassociate
      if (ratio < 1.5_c_float) then
         ex = im_trunc((bi(3) - bi(1)) * (-0.25_c_float))
         ey = im_trunc((bi(4) - bi(2)) * (-0.25_c_float))
         bi = [bi(1) - ex, bi(2) - ey, bi(3) + ex, bi(4) + ey]
      endif
      vis = ui_item_add(ctx, bi, id)
      pressed = ui_button_behavior(ctx, bi, id, hovered, held)
      if (vis) then
         bg_col = ui_color_u32(ctx, merge(ImGuiCol_ButtonActive, ImGuiCol_ButtonHovered, held))
         if (hovered) call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1), bb(2), bb(3), bb(4), bg_col, &
                                                 0.0_c_float, 0_c_int)
         call ui_render_nav_cursor(ctx, bb, id, UI_NAV_CURSOR_COMPACT)
         tx_col = ui_color_u32(ctx, ImGuiCol_Text)
         cc = [(bb(1) + bb(3)) * 0.5_c_float, (bb(2) + bb(4)) * 0.5_c_float]
         ce = ctx%font_size * 0.5_c_float * 0.7071_c_float - 1.0_c_float
         cth = 1.0_c_float * real(int(ctx%style%main_scale, int32), c_float)
         call ui_dl_add_line(ctx%windows(lw)%draw_list, cc(1) + ce, cc(2) + ce, cc(1) + (-ce), cc(2) + (-ce), tx_col, cth, 0_c_int)
         call ui_dl_add_line(ctx%windows(lw)%draw_list, cc(1) + ce, cc(2) + (-ce), cc(1) + (-ce), cc(2) + ce, tx_col, cth, 0_c_int)
      endif
      if (pressed) p_open = .false.
      ctx%current_item_flags = backup2
   endif
   ctx%windows(w)%nav_layer_current = UI_LAYER_MAIN
   ctx%current_item_flags = backup
   ! the title
   ts = ui_calc_text_size(ctx, name, hide_after_double_hash=.true.)
   if (pad_l > ctx%style%frame_padding(1)) pad_l = pad_l + ctx%style%item_inner_spacing(1)
   if (pad_r > ctx%style%frame_padding(1)) pad_r = pad_r + ctx%style%item_inner_spacing(1)
   if (ctx%style%window_title_align(1) > 0.0_c_float .and. ctx%style%window_title_align(1) < 1.0_c_float) then
      cent = im_saturate(1.0_c_float - abs(ctx%style%window_title_align(1) - 0.5_c_float) * 2.0_c_float)
      pext = im_min(im_max(pad_l, pad_r), (x1 - x0) - pad_l - pad_r - ts(1))
      pad_l = im_max(pad_l, pext * cent)
      pad_r = im_max(pad_r, pext * cent)
   endif
   lr = [x0 + pad_l, y0, x1 - pad_r, y1]
   cr = [lr(1), lr(2), im_min(lr(3) + ctx%style%item_inner_spacing(1), x1), lr(4)]
   call ui_render_text_clipped(ctx, lr(1:2), lr(3:4), name, ts, ctx%style%window_title_align, cr)
   endsubroutine title_bar_contents

   subroutine ui_end(ctx)
   !< `End()`: pop the current window.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< Window.

   if (ctx%n_stack <= 1_int32 .and. ctx%within_frame_scope_with_implicit_window) then
      call ui_error_log(ctx, 'Calling End() too many times!')
      return
   endif
   if (ctx%n_stack <= 0_int32) return
   w = ctx%current_window
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_DockNodeHost) == 0_int32) call pop_clip(ctx%windows(w)) ! P24
   if (allocated(ctx%stack_reenable)) then ! EndDisabledOverrideReenable (P22)
      if (ctx%stack_reenable(ctx%n_stack) >= 0.0_c_float .and. ctx%windows(w)%root == w) then
         ctx%disabled_stack_size = ctx%disabled_stack_size - 1_int32
         if (ctx%n_item_flags > 1_int32) ctx%n_item_flags = ctx%n_item_flags - 1_int32
         ctx%current_item_flags = ctx%item_flags_stack(ctx%n_item_flags)
         ctx%style%alpha = ctx%stack_reenable(ctx%n_stack)
      endif
   endif
   if (ctx%windows(w)%dock_node /= 0_int32 .and. ctx%windows(w)%dock_tab_is_visible .and. associated(ctx%dock_hook)) &
      call ctx%dock_hook(ctx, UI_DOCK_EV_END, w) ! P24: its contents size to its host
   ctx%last_item_id = ctx%stack_item(1, ctx%n_stack)
   ctx%last_item_flags = ctx%stack_item(2, ctx%n_stack)
   ctx%last_item_status = ctx%stack_item(3, ctx%n_stack)
   ctx%last_item_rect = ctx%stack_item_rect(:, ctx%n_stack)
   ctx%last_item_nav_rect = ctx%last_item_rect
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_ChildMenu) /= 0_int32) ctx%begin_menu_depth = ctx%begin_menu_depth - 1_int32
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_Popup) /= 0_int32 .and. ctx%n_begin_popups > 0_int32) &
      ctx%n_begin_popups = ctx%n_begin_popups - 1_int32
   ! error recovery: the stacks back to their sizes at the Begin (ErrorRecoveryTryToRecoverWindowState)
   if (ctx%config_error_recovery .and. allocated(ctx%stack_sizes_in_begin)) then
      if (size(ctx%stack_sizes_in_begin, 2, kind=int32) >= ctx%n_stack) &
         call ui_error_recovery_window_state(ctx, ctx%stack_sizes_in_begin(:, ctx%n_stack))
   endif
   ctx%n_stack = ctx%n_stack - 1_int32
   ctx%current_window = 0_int32
   if (ctx%n_stack > 0_int32) ctx%current_window = ctx%stack(ctx%n_stack)
   endsubroutine ui_end

   ! side bars and menu bars

   function ui_begin_viewport_side_bar(ctx, name, dir, axis_size, flags) result(visible)
   !< `BeginViewportSideBar(name, main viewport, dir, axis_size, window_flags)`: a window along one edge of what the side
   !< bars begun before it this frame leave of the main viewport, `axis_size` thick, reported to the work area (next
   !< frame's) at its first Begin of the frame; `ui_end` always follows.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: name      !< Window name.
   integer(int32),   intent(in)           :: dir       !< ImGuiDir: Left, Right, Up, Down.
   real(c_float),    intent(in)           :: axis_size !< Thickness [pixels].
   integer(int32),   intent(in), optional :: flags     !< ImGuiWindowFlags.
   logical                                :: visible   !< Begin's result.
   integer(int32)                         :: w         !< The bar's window.
   integer(int32)                         :: axis      !< The bar's axis (1: x, 2: y).
   integer(int32)                         :: fl        !< Flags.
   real(c_float)                          :: avail(4)  !< Area left by the side bars so far.
   real(c_float)                          :: pos(2)    !< Position.
   real(c_float)                          :: sz(2)     !< Size.
   real(c_float)                          :: rounding  !< WindowRounding kept.
   real(c_float)                          :: min_size(2) !< WindowMinSize kept.
   logical                                :: first     !< The bar's first Begin of the frame.

   w = ui_find_window_by_name(ctx, name)
   first = w == 0_int32
   if (.not. first) first = ctx%windows(w)%begin_count == 0_int32
   if (first) then
      avail = ui_viewport_build_work_rect(ctx)
      axis = merge(2_int32, 1_int32, dir == ImGuiDir_Up .or. dir == ImGuiDir_Down)
      pos = avail(1:2)
      if (dir == ImGuiDir_Right .or. dir == ImGuiDir_Down) pos(axis) = avail(axis + 2_int32) - axis_size
      sz = [avail(3) - avail(1), avail(4) - avail(2)]
      sz(axis) = axis_size
      call ui_set_next_window_pos(ctx, pos(1), pos(2))
      call ui_set_next_window_size(ctx, sz(1), sz(2))
      if (dir == ImGuiDir_Up .or. dir == ImGuiDir_Left) then
         ctx%build_work_inset_min(axis) = ctx%build_work_inset_min(axis) + axis_size
      elseif (dir == ImGuiDir_Down .or. dir == ImGuiDir_Right) then
         ctx%build_work_inset_max(axis) = ctx%build_work_inset_max(axis) + axis_size
      endif
   endif
   fl = 0_int32
   if (present(flags)) fl = flags
   fl = ior(fl, ior(ior(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize), &
                    ior(ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoDocking)))
   rounding = ctx%style%window_rounding
   min_size = ctx%style%window_min_size
   ctx%style%window_rounding = 0.0_c_float
   ctx%style%window_min_size = 0.0_c_float
   visible = ui_begin(ctx, name, fl)
   ctx%style%window_rounding = rounding
   ctx%style%window_min_size = min_size
   endfunction ui_begin_viewport_side_bar

   function ui_begin_main_menu_bar(ctx) result(visible)
   !< `BeginMainMenuBar()`: the side bar `##MainMenuBar` at the top, a frame high, its menu bar begun (the menu bar
   !< offset by the display's safe area); false when hidden (then ended here). `ui_end_main_menu_bar` follows when true.
   type(ui_context), intent(inout) :: ctx     !< Context.
   logical                         :: visible !< The menu bar is begun.
   integer(int32)                  :: fl      !< Flags.
   logical                         :: bar     !< BeginMenuBar's result.

   ctx%nw_menu_bar_offset_min = [ctx%style%display_safe_area_padding(1), &
                                 im_max(ctx%style%display_safe_area_padding(2) - ctx%style%frame_padding(2), 0.0_c_float)]
   fl = ior(ior(ImGuiWindowFlags_NoScrollbar, ImGuiWindowFlags_NoSavedSettings), ImGuiWindowFlags_MenuBar)
   visible = ui_begin_viewport_side_bar(ctx, '##MainMenuBar', ImGuiDir_Up, ui_get_frame_height(ctx), fl)
   ctx%nw_menu_bar_offset_min = 0.0_c_float
   if (.not. visible) then
      call ui_end(ctx)
      return
   endif
   associate(win => ctx%windows(ctx%current_window))
   win%flags = iand(win%flags, not(ImGuiWindowFlags_NoSavedSettings))
   endassociate
   bar = ui_begin_menu_bar(ctx) ! false only when the window skips its items: the bar is still begun
   visible = .true.
   endfunction ui_begin_main_menu_bar

   subroutine ui_end_main_menu_bar(ctx)
   !< `EndMainMenuBar()`: the menu bar ended, the focus given back to the window under it when the menus left it,
   !< the side bar ended.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< The bar's window.

   call ui_end_menu_bar(ctx)
   w = ctx%current_window
   ctx%windows(w)%flags = ior(ctx%windows(w)%flags, ImGuiWindowFlags_NoSavedSettings)
   if (w == ctx%nav_window .and. ctx%nav_layer == UI_LAYER_MAIN .and. .not. ctx%nav_any_request .and. &
       ctx%active_id == 0_int32) &
      call ui_focus_top_most_window_under_one(ctx, (ctx%nav_window), 0_int32, & ! a copy: focusing sets it
                                              ior(UI_FOCUS_UNLESS_BELOW_MODAL, UI_FOCUS_RESTORE_CHILD))
   call ui_end(ctx)
   endsubroutine ui_end_main_menu_bar

   function ui_begin_menu_bar(ctx) result(visible)
   !< `BeginMenuBar()`: the current window's menu bar as a horizontal layout on the menu layer, clipped to the bar,
   !< from where the last append left it; false when the window skips its items or has no menu bar.
   type(ui_context), intent(inout) :: ctx         !< Context.
   logical                         :: visible     !< `ui_end_menu_bar` follows.
   integer(int32)                  :: w           !< Window.
   real(c_float)                   :: border_top  !< Top border inside the bar.
   real(c_float)                   :: border_half !< Half the border.
   real(c_float)                   :: bar(4)      !< The bar's rect.
   real(c_float)                   :: clip(4)     !< Its clip rect.

   visible = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_MenuBar) == 0_int32) return
   call ui_begin_group(ctx)
   call ui_push_id(ctx, '##MenuBar')
   associate(win => ctx%windows(w))
   border_top = im_max(im_round(win%window_border_size * 0.5_c_float - win%title_bar_height), 0.0_c_float)
   border_half = im_round(win%window_border_size * 0.5_c_float)
   bar = ui_menu_bar_rect(win)
   clip = [im_floor(bar(1) + border_half), im_floor(bar(2) + border_top), &
           im_floor(im_max(bar(1), bar(3) - im_max(win%window_rounding, border_half))), im_floor(bar(4))]
   call rect_clip_with(clip, win%outer_rect_clipped)
   endassociate
   call ui_push_clip_rect(ctx, clip(1), clip(2), clip(3), clip(4), .false.)
   associate(win => ctx%windows(w))
   win%cursor_pos = [bar(1) + win%menu_bar_offset(1), bar(2) + win%menu_bar_offset(2)]
   win%cursor_max_pos = win%cursor_pos
   win%layout_type = UI_LAYOUT_HORIZONTAL
   win%is_same_line = .false.
   win%nav_layer_current = UI_LAYER_MENU
   win%menu_bar_appending = .true.
   endassociate
   call ui_align_text_to_frame_padding(ctx)
   visible = .true.
   endfunction ui_begin_menu_bar

   subroutine ui_end_menu_bar(ctx)
   !< `EndMenuBar()`: the menu bar's layout ended (where it ends kept for the next append), the window's layout
   !< restored (the bar's group not an item, the cursor's extent as before the bar).
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32)                  :: w       !< Window.
   real(c_float)                   :: restore(2) !< CursorMaxPos before the bar.
   logical                         :: nav_captured !< A move of a child menu captured (P23).
   integer(int32)                  :: ec      !< The focused menu's earliest child menu.
   real(c_float)                   :: rect(4) !< The menu layer's last rect, copied (`ui_set_nav_id` sets it).

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   ! P23: a Left or Right move without a result in one of the bar's menus moves among the bar's menus (next frame)
   nav_captured = .false.
   if (ui_nav_move_request_but_no_result_yet(ctx) .and. (ctx%nav_move_dir == ImGuiDir_Left .or. &
                                                         ctx%nav_move_dir == ImGuiDir_Right)) then
      if (iand(ctx%windows(ctx%nav_window)%flags, ImGuiWindowFlags_ChildMenu) /= 0_int32) then
         nav_captured = .true.
         ec = ctx%nav_window
         do while (ctx%windows(ec)%parent > 0_int32)
            if (iand(ctx%windows(ctx%windows(ec)%parent)%flags, ImGuiWindowFlags_ChildMenu) == 0_int32) exit
            ec = ctx%windows(ec)%parent
         enddo
         if (ctx%windows(ec)%parent == w .and. ctx%windows(ec)%parent_layout_type == UI_LAYOUT_HORIZONTAL .and. &
             iand(ctx%nav_move_flags, UI_NAV_MOVE_FORWARDED) == 0_int32) then
            call ui_focus_window(ctx, w)
            rect = ctx%windows(w)%nav_rect_rel(:, UI_LAYER_MENU)
            call ui_set_nav_id(ctx, (ctx%windows(w)%nav_last_ids(UI_LAYER_MENU)), UI_LAYER_MENU, 0_int32, rect) ! copies
            if (ctx%nav_cursor_visible) then ! hidden two frames: the intermediate focus not shown
               ctx%nav_cursor_visible = .false.
               ctx%nav_cursor_hide_frames = 2_int32
            endif
            ctx%nav_highlight_item_under_nav = .true.
            ctx%nav_mouse_pos_dirty = .true.
            call ui_nav_move_request_forward(ctx, (ctx%nav_move_dir), (ctx%nav_move_clip_dir), (ctx%nav_move_flags), &
                                             (ctx%nav_move_scroll_flags)) ! copies: the request is set from them
         endif
      endif
   endif
   if (.not. nav_captured) call ui_nav_move_request_try_wrapping(ctx, w, UI_NAV_MOVE_WRAP_X)
   call ui_pop_clip_rect(ctx)
   call ui_pop_id(ctx)
   associate(win => ctx%windows(w))
   win%menu_bar_offset(1) = win%cursor_pos(1) - win%pos(1)
   ctx%groups(ctx%n_groups)%emit_item = .false.
   restore = ctx%groups(ctx%n_groups)%backup_cursor_max_pos
   win%ideal_max_pos(1) = im_max(win%ideal_max_pos(1), win%cursor_max_pos(1) - win%scroll(1))
   endassociate
   call ui_end_group(ctx)
   associate(win => ctx%windows(w))
   win%layout_type = UI_LAYOUT_VERTICAL
   win%is_same_line = .false.
   win%nav_layer_current = UI_LAYER_MAIN
   win%menu_bar_appending = .false.
   win%cursor_max_pos = restore
   endassociate
   endsubroutine ui_end_menu_bar

   ! child windows

   function ui_begin_child(ctx, str_id, size_x, size_y, child_flags, window_flags) result(visible)
   !< `BeginChild(str_id, size, child_flags, window_flags)`.
   type(ui_context), intent(inout)        :: ctx          !< Context.
   character(len=*), intent(in)           :: str_id       !< Identifier in the current window.
   real(c_float),    intent(in), optional :: size_x       !< Width (0: the available, < 0: it less).
   real(c_float),    intent(in), optional :: size_y       !< Height.
   integer(int32),   intent(in), optional :: child_flags  !< ImGuiChildFlags.
   integer(int32),   intent(in), optional :: window_flags !< ImGuiWindowFlags.
   logical                                :: visible      !< Items are to be submitted.
   integer(int32)                         :: id           !< Child ID.

   id = ids_get_str(ctx%windows(ctx%current_window)%ids, str_id)
   visible = begin_child_ex(ctx, str_id, .true., id, opt_r(size_x), opt_r(size_y), opt_i(child_flags), opt_i(window_flags))
   endfunction ui_begin_child

   function ui_begin_child_id(ctx, id, size_x, size_y, child_flags, window_flags) result(visible)
   !< `BeginChild(ImGuiID id, size, child_flags, window_flags)`.
   type(ui_context), intent(inout)        :: ctx          !< Context.
   integer(int32),   intent(in)           :: id           !< Child ID.
   real(c_float),    intent(in), optional :: size_x       !< Width.
   real(c_float),    intent(in), optional :: size_y       !< Height.
   integer(int32),   intent(in), optional :: child_flags  !< ImGuiChildFlags.
   integer(int32),   intent(in), optional :: window_flags !< ImGuiWindowFlags.
   logical                                :: visible      !< Items are to be submitted.

   visible = begin_child_ex(ctx, '', .false., id, opt_r(size_x), opt_r(size_y), opt_i(child_flags), opt_i(window_flags))
   endfunction ui_begin_child_id

   pure function opt_r(v) result(r)
   !< An optional real, 0 when absent.
   real(c_float), intent(in), optional :: v !< Value.
   real(c_float)                       :: r !< Value or 0.

   r = 0.0_c_float
   if (present(v)) r = v
   endfunction opt_r

   pure function opt_i(v) result(r)
   !< An optional integer, 0 when absent.
   integer(int32), intent(in), optional :: v !< Value.
   integer(int32)                       :: r !< Value or 0.

   r = 0_int32
   if (present(v)) r = v
   endfunction opt_i

   function ui_begin_child_ex(ctx, name, has_name, id, size_x, size_y, child_flags, window_flags) result(visible)
   !< `BeginChildEx(name, id, size_arg, child_flags, window_flags)`: a child window of a given name and ID (a table's
   !< scrolling region, figure_ui_table).
   type(ui_context), intent(inout) :: ctx          !< Context.
   character(len=*), intent(in)    :: name         !< Name in the parent.
   logical,          intent(in)    :: has_name     !< A name given (else the ID alone).
   integer(int32),   intent(in)    :: id           !< Child ID.
   real(c_float),    intent(in)    :: size_x       !< Width asked.
   real(c_float),    intent(in)    :: size_y       !< Height asked.
   integer(int32),   intent(in)    :: child_flags  !< ImGuiChildFlags.
   integer(int32),   intent(in)    :: window_flags !< ImGuiWindowFlags.
   logical                         :: visible      !< Items are to be submitted.

   visible = begin_child_ex(ctx, name, has_name, id, size_x, size_y, child_flags, window_flags)
   endfunction ui_begin_child_ex

   function begin_child_ex(ctx, name, has_name, id, size_x, size_y, child_flags_in, window_flags_in) result(visible)
   !< `BeginChildEx(name, id, size_arg, child_flags, window_flags)`.
   type(ui_context), intent(inout) :: ctx             !< Context.
   character(len=*), intent(in)    :: name            !< Name in the parent.
   logical,          intent(in)    :: has_name        !< A name given (else the ID alone).
   integer(int32),   intent(in)    :: id              !< Child ID.
   real(c_float),    intent(in)    :: size_x          !< Width asked.
   real(c_float),    intent(in)    :: size_y          !< Height asked.
   integer(int32),   intent(in)    :: child_flags_in  !< ImGuiChildFlags.
   integer(int32),   intent(in)    :: window_flags_in !< ImGuiWindowFlags.
   logical                         :: visible         !< Items are to be submitted.
   integer(int32)                  :: cf              !< Child flags.
   integer(int32)                  :: wf              !< Window flags.
   integer(int32)                  :: parent          !< Parent window.
   integer(int32)                  :: child           !< Child window.
   integer(int32)                  :: n               !< Name length.
   integer(int32)                  :: pn              !< Parent name length.
   real(c_float)                   :: avail(2)        !< Space available.
   real(c_float)                   :: sd(2)           !< Default size.
   real(c_float)                   :: sz(2)           !< Size.
   real(c_float)                   :: backup_border   !< ChildBorderSize kept.
   real(c_float)                   :: backup_rounding !< ChildRounding kept.
   real(c_float)                   :: backup_cbs      !< ChildBorderSize kept (frame style).
   real(c_float)                   :: backup_pad(2)   !< WindowPadding kept.
   real(c_float)                   :: backup_bg(4)    !< ChildBg kept.
   character(len=8)                :: hex             !< ID in hexadecimal.

   parent = ctx%current_window
   cf = child_flags_in
   wf = window_flags_in
   if (iand(ctx%nw_has, UI_NWD_HAS_CHILD_FLAGS) /= 0_int32) &
      cf = iand(ior(cf, ctx%nw_child_flags_set), not(ctx%nw_child_flags_clear))
   if (iand(cf, ImGuiChildFlags_AutoResizeX) /= 0_int32) cf = iand(cf, not(ImGuiChildFlags_ResizeX))
   if (iand(cf, ImGuiChildFlags_AutoResizeY) /= 0_int32) cf = iand(cf, not(ImGuiChildFlags_ResizeY))
   wf = ior(wf, ior(ior(ImGuiWindowFlags_ChildWindow, ImGuiWindowFlags_NoTitleBar), ImGuiWindowFlags_NoDocking))
   wf = ior(wf, iand(ctx%windows(parent)%flags, ImGuiWindowFlags_NoMove))
   if (iand(cf, ior(ior(ImGuiChildFlags_AutoResizeX, ImGuiChildFlags_AutoResizeY), ImGuiChildFlags_AlwaysAutoResize)) /= 0_int32) &
      wf = ior(wf, ImGuiWindowFlags_AlwaysAutoResize)
   if (iand(cf, ior(ImGuiChildFlags_ResizeX, ImGuiChildFlags_ResizeY)) == 0_int32) &
      wf = ior(wf, ior(ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoSavedSettings))
   if (iand(cf, ImGuiChildFlags_FrameStyle) /= 0_int32) then
      backup_bg = ctx%style%colors(:, 3)
      backup_rounding = ctx%style%child_rounding
      backup_cbs = ctx%style%child_border_size
      backup_pad = ctx%style%window_padding
      ctx%style%colors(:, 3) = ctx%style%colors(:, 7)
      ctx%style%child_rounding = ctx%style%frame_rounding
      ctx%style%child_border_size = ctx%style%frame_border_size
      ctx%style%window_padding = ctx%style%frame_padding
      cf = ior(cf, ior(ImGuiChildFlags_Borders, ImGuiChildFlags_AlwaysUseWindowPadding))
      wf = ior(wf, ImGuiWindowFlags_NoMove)
   endif
   avail = ui_get_content_region_avail(ctx)
   sd(1) = merge(0.0_c_float, avail(1), iand(cf, ImGuiChildFlags_AutoResizeX) /= 0_int32)
   sd(2) = merge(0.0_c_float, avail(2), iand(cf, ImGuiChildFlags_AutoResizeY) /= 0_int32)
   sz = ui_calc_item_size(ctx, size_x, size_y, sd(1), sd(2))
   if (iand(ctx%nw_has, UI_NWD_HAS_SIZE) /= 0_int32 .and. iand(ctx%nw_size_cond, ImGuiCond_Always) /= 0_int32) then
      if (ctx%nw_size(1) > 0.0_c_float) then
         sz(1) = ctx%nw_size(1)
         cf = iand(cf, not(ImGuiChildFlags_ResizeX))
      endif
      if (ctx%nw_size(2) > 0.0_c_float) then
         sz(2) = ctx%nw_size(2)
         cf = iand(cf, not(ImGuiChildFlags_ResizeY))
      endif
   endif
   call ui_set_next_window_size(ctx, sz(1), sz(2))
   call set_next_window_child_flags(ctx, cf)
   ! "%s/%s_%08X" (or "%s/%08X") written in place: no formatted write, no concatenation's temporaries
   hex = ui_id_hex8(id)
   pn = len(ctx%windows(parent)%name, kind=int32)
   ctx%name_buf(1:pn) = ctx%windows(parent)%name
   ctx%name_buf(pn + 1_int32:pn + 1_int32) = '/'
   n = pn + 1_int32
   if (has_name) then
      ctx%name_buf(n + 1_int32:n + len(name, kind=int32)) = name
      n = n + len(name, kind=int32) + 1_int32
      ctx%name_buf(n:n) = '_'
   endif
   ctx%name_buf(n + 1_int32:n + 8_int32) = hex
   n = n + 8_int32
   backup_border = ctx%style%child_border_size
   if (iand(cf, ImGuiChildFlags_Borders) == 0_int32) ctx%style%child_border_size = 0.0_c_float
   visible = ui_begin(ctx, ctx%name_buf(1:n), wf)
   ctx%style%child_border_size = backup_border
   if (iand(cf, ImGuiChildFlags_FrameStyle) /= 0_int32) then
      ctx%style%colors(:, 3) = backup_bg
      ctx%style%child_rounding = backup_rounding
      ctx%style%child_border_size = backup_cbs
      ctx%style%window_padding = backup_pad
   endif
   child = ctx%current_window
   ctx%windows(child)%child_id = id
   if (ctx%windows(child)%begin_count == 1_int32) ctx%windows(parent)%cursor_pos = ctx%windows(child)%pos
   if (ctx%active_id == ui_hash_str('##Child', id)) call ui_clear_active_id(ctx)
   if (ctx%nav_activate_id == id .and. iand(ctx%windows(child)%child_flags, ImGuiChildFlags_NavFlattened) == 0_int32 .and. &
       (ctx%windows(child)%nav_layers_active_mask /= 0_int32 .or. ctx%windows(child)%nav_window_has_scroll_y)) then
      call ui_focus_window(ctx, child) ! the child entered by the keyboard (P23): its first item focused
      call ui_nav_init_window(ctx, child, .false.)
      call ui_set_active_id(ctx, ui_hash_str('##Child', id), child)
      ctx%active_id_source = ctx%nav_input_source
   endif
   endfunction begin_child_ex

   subroutine ui_end_child(ctx)
   !< `EndChild()`: end the child window and submit it as an item of its parent.
   type(ui_context), intent(inout) :: ctx       !< Context.
   integer(int32)                  :: child     !< Child window.
   integer(int32)                  :: parent    !< Parent window.
   real(c_float)                   :: cs(2)     !< Child size.
   real(c_float)                   :: bb(4)     !< Child rect in the parent.
   logical                         :: flattened !< Navigation flattened.
   logical                         :: vis       !< ItemAdd's result.

   child = ctx%current_window
   cs = ctx%windows(child)%size
   call ui_end(ctx)
   if (ctx%windows(child)%begin_count == 1_int32) then
      parent = ctx%current_window
      bb = [ctx%windows(parent)%cursor_pos(1), ctx%windows(parent)%cursor_pos(2), &
            ctx%windows(parent)%cursor_pos(1) + cs(1), ctx%windows(parent)%cursor_pos(2) + cs(2)]
      call ui_item_size(ctx, cs(1), cs(2))
      flattened = iand(ctx%windows(child)%child_flags, ImGuiChildFlags_NavFlattened) /= 0_int32
      if ((ctx%windows(child)%nav_layers_active_mask /= 0_int32 .or. ctx%windows(child)%nav_window_has_scroll_y) .and. &
          .not. flattened) then
         vis = ui_item_add(ctx, bb, ctx%windows(child)%child_id)
         call ui_render_nav_cursor(ctx, bb, ctx%windows(child)%child_id) ! P23
         if (ctx%windows(child)%nav_layers_active_mask == 0_int32 .and. child == ctx%nav_window) & ! scroll only
            call ui_render_nav_cursor(ctx, [bb(1) - 2.0_c_float, bb(2) - 2.0_c_float, bb(3) + 2.0_c_float, &
                                            bb(4) + 2.0_c_float], ctx%nav_id, UI_NAV_CURSOR_COMPACT)
      else
         vis = ui_item_add(ctx, bb, ctx%windows(child)%child_id, ImGuiItemFlags_NoNav)
         if (flattened) ctx%windows(parent)%nav_layers_active_mask_next = &
            ior(ctx%windows(parent)%nav_layers_active_mask_next, ctx%windows(child)%nav_layers_active_mask_next)
      endif
      if (ctx%hovered_window == child) ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HOVERED_WINDOW)
      ctx%windows(child)%child_item_status_flags = ctx%last_item_status
   else
      call ui_set_last_item_data(ctx, ctx%windows(child)%child_id, ctx%current_item_flags, &
                                 ctx%windows(child)%child_item_status_flags, ui_window_rect(ctx%windows(child)))
   endif
   endsubroutine ui_end_child

   ! settings

   pure function find_settings(ctx, id) result(s)
   !< `FindWindowSettingsByID(id)` (0: none).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< Window ID.
   integer(int32)               :: s   !< Entry.

   do s = 1_int32, ctx%n_settings
      if (ctx%settings_id(s) == id) return
   enddo
   s = 0_int32
   endfunction find_settings

   function new_settings(ctx, name) result(s)
   !< `CreateNewWindowSettings(name)`: an entry (the name after its last `###`, if any).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: name !< Window name.
   integer(int32)                  :: s    !< Entry.
   character(len=:), allocatable   :: gn(:) !< Names grown.
   integer(int32), allocatable     :: gi(:) !< IDs grown.
   real(c_float), allocatable      :: g2(:,:) !< Pairs grown.
   logical, allocatable            :: gl(:) !< Flags grown.
   integer(int32)                  :: cap  !< Capacity.
   integer(int32)                  :: k    !< Start of the contributing name.

   if (.not. allocated(ctx%settings_id)) then
      allocate(character(len=NAME_LEN) :: ctx%settings_name(SETTINGS_FIRST))
      allocate(ctx%settings_id(SETTINGS_FIRST), ctx%settings_pos(2, SETTINGS_FIRST), ctx%settings_size(2, SETTINGS_FIRST))
      allocate(ctx%settings_collapsed(SETTINGS_FIRST), ctx%settings_is_child(SETTINGS_FIRST))
      allocate(ctx%settings_want_apply(SETTINGS_FIRST))
   endif
   if (.not. allocated(ctx%settings_dock_id)) then ! P24
      allocate(ctx%settings_dock_id(size(ctx%settings_id)), ctx%settings_dock_order(size(ctx%settings_id)))
   elseif (size(ctx%settings_dock_id) < size(ctx%settings_id)) then
      allocate(gi(size(ctx%settings_id)))
      gi(1:ctx%n_settings) = ctx%settings_dock_id(1:ctx%n_settings)
      call move_alloc(gi, ctx%settings_dock_id)
      allocate(gi(size(ctx%settings_id)))
      gi(1:ctx%n_settings) = ctx%settings_dock_order(1:ctx%n_settings)
      call move_alloc(gi, ctx%settings_dock_order)
   endif
   if (ctx%n_settings >= size(ctx%settings_id, kind=int32)) then
      cap = 2_int32 * size(ctx%settings_id, kind=int32)
      allocate(character(len=NAME_LEN) :: gn(cap))
      gn(1:ctx%n_settings) = ctx%settings_name(1:ctx%n_settings)
      call move_alloc(gn, ctx%settings_name)
      allocate(gi(cap))
      gi(1:ctx%n_settings) = ctx%settings_id(1:ctx%n_settings)
      call move_alloc(gi, ctx%settings_id)
      allocate(g2(2, cap))
      g2(:, 1:ctx%n_settings) = ctx%settings_pos(:, 1:ctx%n_settings)
      call move_alloc(g2, ctx%settings_pos)
      allocate(g2(2, cap))
      g2(:, 1:ctx%n_settings) = ctx%settings_size(:, 1:ctx%n_settings)
      call move_alloc(g2, ctx%settings_size)
      allocate(gl(cap))
      gl(1:ctx%n_settings) = ctx%settings_collapsed(1:ctx%n_settings)
      call move_alloc(gl, ctx%settings_collapsed)
      allocate(gl(cap))
      gl(1:ctx%n_settings) = ctx%settings_is_child(1:ctx%n_settings)
      call move_alloc(gl, ctx%settings_is_child)
      allocate(gl(cap))
      gl(1:ctx%n_settings) = ctx%settings_want_apply(1:ctx%n_settings)
      call move_alloc(gl, ctx%settings_want_apply)
      allocate(gi(cap)) ! P24
      gi(1:ctx%n_settings) = ctx%settings_dock_id(1:ctx%n_settings)
      call move_alloc(gi, ctx%settings_dock_id)
      allocate(gi(cap))
      gi(1:ctx%n_settings) = ctx%settings_dock_order(1:ctx%n_settings)
      call move_alloc(gi, ctx%settings_dock_order)
   endif
   ctx%n_settings = ctx%n_settings + 1_int32
   s = ctx%n_settings
   k = index(name, '###', back=.true., kind=int32) ! ImHashSkipUncontributingPrefix: after the last `###`
   k = merge(k + 3_int32, 1_int32, k > 0_int32)
   ctx%settings_name(s) = name(k:)
   ctx%settings_id(s) = ui_hash_str(name(k:), 0_int32)
   ctx%settings_pos(:, s) = 0.0_c_float
   ctx%settings_size(:, s) = 0.0_c_float
   ctx%settings_collapsed(s) = .false.
   ctx%settings_is_child(s) = .false.
   ctx%settings_want_apply(s) = .false.
   ctx%settings_dock_id(s) = 0_int32 ! P24
   ctx%settings_dock_order(s) = -1_int32
   endfunction new_settings

   pure function ui_find_window_settings(ctx, id) result(s)
   !< `FindWindowSettingsByID(id)` (0: none; P24, figure_ui_dock).
   type(ui_context), intent(in) :: ctx !< Context.
   integer(int32),   intent(in) :: id  !< Window ID.
   integer(int32)               :: s   !< Entry.

   s = find_settings(ctx, id)
   endfunction ui_find_window_settings

   function ui_create_window_settings(ctx, name) result(s)
   !< `CreateNewWindowSettings(name)` (P24, figure_ui_dock: `DockBuilderDockWindow` of a window not created yet).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: name !< Window name.
   integer(int32)                  :: s    !< Entry.

   s = new_settings(ctx, name)
   endfunction ui_create_window_settings

   subroutine ui_render_window_outer_borders(ctx, w)
   !< `RenderWindowOuterBorders(window)` (P24, figure_ui_dock: a dock node's host window).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: w   !< Window.

   call render_window_outer_borders(ctx, w)
   endsubroutine ui_render_window_outer_borders

   pure function short_trunc(v) result(i)
   !< `(short)v`: a float truncated to a 16-bit integer (wrapped as two's complement; beyond the 32-bit range, clamped
   !< first: C leaves that case undefined).
   real(c_float), intent(in) :: v !< Value.
   integer(int32)            :: i !< Truncated, wrapped to 16 bits.

   i = int(max(min(v, 2147483520.0_c_float), -2147483648.0_c_float), int32)
   i = iand(i, 65535_int32)
   if (i > 32767_int32) i = i - 65536_int32
   endfunction short_trunc

   subroutine ui_settings_gather(ctx, as_ini_shorts)
   !< `WindowSettingsHandler_WriteAll`'s first half: the entries of the windows without NoSavedSettings (created when
   !< missing) updated from the windows: the position, the full size, collapsed, a child. `as_ini_shorts` true keeps
   !< the values as Dear ImGui's `ImVec2ih` keeps them (truncated to 16-bit integers: Dear ImGui's text), false as
   !< the windows have them (FIGURE's INI, figure_ui_settings).
   type(ui_context), intent(inout) :: ctx           !< Context.
   logical,          intent(in)    :: as_ini_shorts !< Values as Dear ImGui's 16-bit integers.
   integer(int32)                  :: i             !< Counter.
   integer(int32)                  :: w             !< Window.
   integer(int32)                  :: s             !< Entry.

   do i = 1_int32, ctx%n_windows
      w = ctx%order(i)
      if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_NoSavedSettings) /= 0_int32) cycle
      s = ctx%windows(w)%settings
      if (s == 0_int32) s = find_settings(ctx, ctx%windows(w)%id)
      if (s == 0_int32) then
         s = new_settings(ctx, ctx%windows(w)%name)
         ctx%windows(w)%settings = s
      endif
      if (as_ini_shorts) then
         ctx%settings_pos(1, s) = real(short_trunc(ctx%windows(w)%pos(1)), c_float)
         ctx%settings_pos(2, s) = real(short_trunc(ctx%windows(w)%pos(2)), c_float)
         ctx%settings_size(1, s) = real(short_trunc(ctx%windows(w)%size_full(1)), c_float)
         ctx%settings_size(2, s) = real(short_trunc(ctx%windows(w)%size_full(2)), c_float)
      else
         ctx%settings_pos(1, s) = ctx%windows(w)%pos(1)
         ctx%settings_pos(2, s) = ctx%windows(w)%pos(2)
         ctx%settings_size(1, s) = ctx%windows(w)%size_full(1)
         ctx%settings_size(2, s) = ctx%windows(w)%size_full(2)
      endif
      ctx%settings_collapsed(s) = ctx%windows(w)%collapsed
      ctx%settings_is_child(s) = ctx%windows(w)%root /= w
      ctx%settings_dock_id(s) = ctx%windows(w)%dock_id ! P24
      ctx%settings_dock_order(s) = ctx%windows(w)%dock_order
   enddo
   endsubroutine ui_settings_gather

   function ui_settings_open(ctx, name, id) result(s)
   !< `WindowSettingsHandler_ReadOpen`: the entry of a window ID (found, or created with the name), cleared (no
   !< position, no size, expanded, not a child) and marked to be applied to its window if it exists.
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: name !< Window name (kept for the entry's text; the ID identifies it).
   integer(int32),   intent(in)    :: id   !< Window ID.
   integer(int32)                  :: s    !< Entry.

   s = find_settings(ctx, id)
   if (s == 0_int32) s = new_settings(ctx, name)
   ctx%settings_id(s) = id
   ctx%settings_pos(:, s) = 0.0_c_float
   ctx%settings_size(:, s) = 0.0_c_float
   ctx%settings_collapsed(s) = .false.
   ctx%settings_is_child(s) = .false.
   ctx%settings_want_apply(s) = .true.
   ctx%settings_dock_id(s) = 0_int32 ! P24
   ctx%settings_dock_order(s) = -1_int32
   endfunction ui_settings_open

   subroutine ui_settings_apply_all(ctx)
   !< `WindowSettingsHandler_ApplyAll`: the entries read applied to the windows that exist (the others are applied
   !< when their windows are created).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: s   !< Entry.
   integer(int32)                  :: w   !< Window.

   do s = 1_int32, ctx%n_settings
      if (.not. ctx%settings_want_apply(s)) cycle
      w = ui_find_window_by_id(ctx, ctx%settings_id(s))
      if (w > 0_int32) call apply_window_settings(ctx, w, s)
      ctx%settings_want_apply(s) = .false.
   enddo
   endsubroutine ui_settings_apply_all

   subroutine ui_settings_save(ctx, text)
   !< `SaveIniSettingsToMemory()` (`WindowSettingsHandler_WriteAll`, then `TableSettingsHandler_WriteAll`): the
   !< windows' entries, gathered from the windows without NoSavedSettings, as `[Window][name]` sections, then the
   !< tables' entries as `[Table]` sections (figure_ui_table_core, P21).
   type(ui_context),              intent(inout) :: ctx  !< Context.
   character(len=:), allocatable, intent(out)   :: text !< Ini text.
   character(len=64)                            :: line !< A line.
   integer(int32)                               :: s    !< Entry.

   ctx%settings_dirty_timer = 0.0_c_float ! saved: no longer dirty (SaveIniSettingsToMemory)
   call ui_settings_gather(ctx, .true.)
   text = ''
   do s = 1_int32, ctx%n_settings
      text = text // '[Window][' // trim(ctx%settings_name(s)) // ']' // new_line('a')
      if (ctx%settings_is_child(s)) then
         text = text // 'IsChild=1' // new_line('a')
         write(line, '(A,I0,A,I0)') 'Size=', short_trunc(ctx%settings_size(1, s)), ',', &
                                    short_trunc(ctx%settings_size(2, s))
         text = text // trim(line) // new_line('a')
      else
         write(line, '(A,I0,A,I0)') 'Pos=', short_trunc(ctx%settings_pos(1, s)), ',', short_trunc(ctx%settings_pos(2, s))
         text = text // trim(line) // new_line('a')
         if (short_trunc(ctx%settings_size(1, s)) /= 0_int32 .or. short_trunc(ctx%settings_size(2, s)) /= 0_int32) then
            write(line, '(A,I0,A,I0)') 'Size=', short_trunc(ctx%settings_size(1, s)), ',', &
                                       short_trunc(ctx%settings_size(2, s))
            text = text // trim(line) // new_line('a')
         endif
         text = text // 'Collapsed=' // merge('1', '0', ctx%settings_collapsed(s)) // new_line('a')
         if (ctx%settings_dock_id(s) /= 0_int32) then ! P24
            if (ctx%settings_dock_order(s) == -1_int32) then
               write(line, '(A,Z8.8)') 'DockId=0x', iand(int(ctx%settings_dock_id(s), int64), 4294967295_int64)
            else
               write(line, '(A,Z8.8,A,I0)') 'DockId=0x', iand(int(ctx%settings_dock_id(s), int64), 4294967295_int64), ',', &
                                          ctx%settings_dock_order(s)
            endif
            text = text // trim(line) // new_line('a')
         endif
      endif
      text = text // new_line('a')
   enddo
   call ui_table_settings_write(ctx, text)
   endsubroutine ui_settings_save

   subroutine ui_settings_load(ctx, text)
   !< `LoadIniSettingsFromMemory(text)`: read the `[Window]` sections and the `[Table]` ones (P21, figure_ui_table_core;
   !< other sections skipped), apply them to the windows that exist (`WindowSettingsHandler_ApplyAll`; new windows read
   !< them when created) and to the tables (`TableSettingsHandler_ApplyAll`: they reload at their next Begin).
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=*), intent(in)    :: text  !< Ini text.
   integer(int32)                  :: p     !< Line start.
   integer(int32)                  :: q     !< Line end.
   integer(int32)                  :: s     !< Entry (0: not a window section).
   integer(int32)                  :: ts    !< Table entry (0: not a table section).
   integer(int32)                  :: k     !< Closing bracket.

   p = 1_int32
   s = 0_int32
   ts = 0_int32
   do while (p <= len(text, kind=int32))
      q = index(text(p:), new_line('a'), kind=int32)
      if (q == 0_int32) then
         q = len(text, kind=int32)
      else
         q = p + q - 2_int32
      endif
      if (q >= p) then
         if (text(p:p) == '[') then
            ts = 0_int32
            if (q - p + 1_int32 > 8_int32) then
               if (text(p:p + 7_int32) == '[Table][') then
                  k = index(text(p:q), ']', back=.true., kind=int32)
                  if (k > 9_int32) ts = ui_table_settings_read_open(ctx, text(p + 8_int32:p + k - 2_int32))
               endif
            endif
         elseif (ts > 0_int32) then
            call ui_table_settings_read_line(ctx, ts, text(p:q))
         endif
         call settings_line(ctx, text(p:q), s)
      endif
      p = q + 2_int32
   enddo
   call ui_settings_apply_all(ctx)
   call ui_table_settings_apply_all(ctx)
   endsubroutine ui_settings_load

   subroutine settings_line(ctx, line, s)
   !< One line of ini text: a section header (`[Window][name]` opens an entry, any other closes it) or a field of the
   !< open entry (`Pos=`, `Size=`, `Collapsed=`, `IsChild=`).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: line !< Line (no newline).
   integer(int32),   intent(inout) :: s    !< Entry open (0: none).
   integer(int32)                  :: n    !< Line length.
   integer(int32)                  :: k    !< Comma, bracket.
   integer(int32)                  :: a    !< First value.
   integer(int32)                  :: b    !< Second value.
   integer(int32)                  :: ios  !< Read status.

   n = len(line, kind=int32)
   if (line(1:1) == '[') then
      s = 0_int32
      if (n <= 9_int32) return
      if (line(1:9) /= '[Window][') return
      k = index(line, ']', back=.true., kind=int32)
      if (k <= 10_int32) return
      s = ui_settings_open(ctx, line(10:k - 1_int32), ui_hash_str(line(10:k - 1_int32), 0_int32))
      return
   endif
   if (s == 0_int32) return
   k = index(line, ',', kind=int32)
   ios = 1_int32
   if (n > 4_int32 .and. k > 5_int32) then
      if (line(1:4) == 'Pos=') then
         read(line(5:k - 1_int32), *, iostat=ios) a
         if (ios == 0_int32) read(line(k + 1_int32:n), *, iostat=ios) b
         if (ios == 0_int32) then
            ctx%settings_pos(1, s) = real(a, c_float)
            ctx%settings_pos(2, s) = real(b, c_float)
         endif
         return
      endif
   endif
   if (n > 5_int32 .and. k > 6_int32) then
      if (line(1:5) == 'Size=') then
         read(line(6:k - 1_int32), *, iostat=ios) a
         if (ios == 0_int32) read(line(k + 1_int32:n), *, iostat=ios) b
         if (ios == 0_int32) then
            ctx%settings_size(1, s) = real(a, c_float)
            ctx%settings_size(2, s) = real(b, c_float)
         endif
         return
      endif
   endif
   if (n > 10_int32) then
      if (line(1:10) == 'Collapsed=') then
         read(line(11:n), *, iostat=ios) a
         if (ios == 0_int32) ctx%settings_collapsed(s) = a /= 0_int32
         return
      endif
   endif
   if (n > 8_int32) then
      if (line(1:8) == 'IsChild=') then
         read(line(9:n), *, iostat=ios) a
         if (ios == 0_int32) ctx%settings_is_child(s) = a /= 0_int32
      endif
   endif
   endsubroutine settings_line
endmodule figure_ui_window
