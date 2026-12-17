!< figure_ui_menu, the core's menus: menus in menu bars and in popups, sub-menus, menu items.
module figure_ui_menu
!< figure_ui_menu, the core's menus: menus in menu bars and in popups, sub-menus, menu items.
!<
!< szaghi/figure#15 P22, Implementation B of the core, over figure_ui_popup, figure_ui_window and
!< figure_ui_widgets_basic: Dear ImGui 1.93's imgui_widgets.cpp section MenuItem, BeginMenu, EndMenu, with its
!< arithmetic in `real(c_float)` in the same order. A menu is a selectable (`Selectable("")` in the scope of its label,
!< whose ID is the label's) and a popup of the flag `ChildMenu` begun by figure_ui_popup's `ui_begin_popup_menu_ex`
!< (the window `label###Menu_%02d`, recycled by depth, placed beside its parent by figure_ui_window's
!< `FindBestWindowPosForPopup`: below a menu bar, to the right of a menu); a menu begun twice in a frame appends to
!< its window (`MenusIdSubmittedThisFrame`).
!<
!< - `ui_begin_menu` (`BeginMenu(label, enabled)`), `ui_begin_menu_ex` (`BeginMenuEx(label, icon, enabled)`),
!<   `ui_end_menu` (`EndMenu`): in a menu bar (a horizontal layout) a click opens a menu, a click on it again closes it,
!<   hovering another menu of the bar opens that one while one is open; in a vertical menu hovering opens a sub-menu
!<   (or a click, or resting on it for 0.30 s), leaving it closes it unless the mouse moves toward the sub-menu (the
!<   hover-intent triangle, `ImTriangleContainsPoint`); a disabled menu is greyed and closes;
!< - `ui_menu_item` (`MenuItem(label, shortcut, selected, enabled)`), `ui_menu_item_toggle` (`MenuItem(label, shortcut,
!<   &p_selected, enabled)`), `ui_menu_item_ex` (`MenuItemEx`): the label, the shortcut's text (in the disabled text
!<   colour, right-aligned in its column) and the check mark of a selected item laid out in the window's menu columns
!<   (`ImGuiMenuColumns`, figure_ui_window's `ui_menu_columns_decl`: widths declared this frame, offsets of last
!<   frame); picked on the release (closing the popups it is in, through the selectable), held across items (a press on
!<   one item, a release on another).
!<
!< Menu bars are figure_ui_window's (`ui_begin_menu_bar`, `ui_begin_main_menu_bar`). Not modelled: the keyboard's
!< navigation of menus (the arrows opening and closing them, the nav-init of an opened menu: P23).
use, intrinsic :: iso_c_binding, only : c_float, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiWindowFlags_ChildMenu, ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoMove, &
                                ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoSavedSettings,                       &
                                ImGuiWindowFlags_NoNavFocus, ImGuiWindowFlags_ChildWindow, ImGuiPopupFlags_NoReopen, &
                                ImGuiSelectableFlags_NoAutoClosePopups, ImGuiStyleVar_ItemSpacing,                   &
                                ImGuiStyleVar_ChildRounding, ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCond_Always, &
                                ImGuiDir_Right, ImGuiDir_Down, ImGuiDir_Left
use figure_cimgui_core_enums, only : ImGuiItemFlags_NoWindowHoverableCheck
use figure_ui_context
use figure_ui_popup, only : ui_begin_popup_menu_ex, ui_end_popup, ui_open_popup_ex
use figure_ui_render, only : ui_color_u32, ui_render_arrow, ui_render_check_mark, ui_render_text
use figure_ui_stack, only : ui_pop_style_color, ui_pop_style_var, ui_push_style_color, ui_push_style_var, &
                            ui_push_style_var_x
use figure_ui_widgets_basic, only : ui_selectable, UI_SELECTABLE_SELECT_ON_CLICK, UI_SELECTABLE_SELECT_ON_RELEASE, &
                                    UI_SELECTABLE_SPAN_AVAIL_WIDTH, UI_SELECTABLE_SET_NAV_ID_ON_HOVER
use figure_ui_window, only : ui_menu_columns_decl, ui_set_next_window_pos

implicit none
private
public :: ui_begin_menu, ui_begin_menu_ex, ui_end_menu, ui_menu_item, ui_menu_item_ex, ui_menu_item_toggle

contains
   function is_root_of_open_menu_set(ctx) result(yes)
   !< `IsRootOfOpenMenuSet()`: the current window holds the menu set whose child menu is open at the next level (in
   !< the same navigation layer): its menus are hovered across their windows.
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Root of an open menu set.
   integer(int32)               :: w   !< Current window.
   integer(int32)               :: uw  !< The upper popup's window.

   yes = .false.
   w = ctx%current_window
   if (ctx%n_open_popups <= ctx%n_begin_popups) return
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_ChildMenu) /= 0_int32) return
   associate(up => ctx%open_popups(ctx%n_begin_popups + 1_int32))
   if (ctx%windows(w)%nav_layer_current /= up%parent_nav_layer) return
   uw = up%window
   endassociate
   if (uw <= 0_int32) return
   if (iand(ctx%windows(uw)%flags, ImGuiWindowFlags_ChildMenu) == 0_int32) return
   yes = ui_is_window_child_of(ctx, uw, w, .true.)
   endfunction is_root_of_open_menu_set

   pure function triangle_contains_point(a, b, c, p) result(yes)
   !< `ImTriangleContainsPoint(a, b, c, p)`.
   real(c_float), intent(in) :: a(2), b(2), c(2) !< Vertices.
   real(c_float), intent(in) :: p(2)             !< Point.
   logical                   :: yes              !< Inside.
   logical                   :: b1, b2, b3       !< Sides.

   b1 = ((p(1) - b(1)) * (a(2) - b(2)) - (p(2) - b(2)) * (a(1) - b(1))) < 0.0_c_float
   b2 = ((p(1) - c(1)) * (b(2) - c(2)) - (p(2) - c(2)) * (b(1) - c(1))) < 0.0_c_float
   b3 = ((p(1) - a(1)) * (c(2) - a(2)) - (p(2) - a(2)) * (c(1) - a(1))) < 0.0_c_float
   yes = (b1 .eqv. b2) .and. (b2 .eqv. b3)
   endfunction triangle_contains_point

   function submitted_this_frame(ctx, id) result(yes)
   !< `MenusIdSubmittedThisFrame.contains(id)`, else the ID added.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< Menu ID.
   logical                         :: yes !< Submitted before this frame.
   integer(int32), allocatable     :: grown(:) !< List grown.
   integer(int32)                  :: k   !< Counter.

   yes = .false.
   if (.not. allocated(ctx%menus_id_submitted)) allocate(ctx%menus_id_submitted(16))
   do k = 1_int32, ctx%n_menus_id_submitted
      if (ctx%menus_id_submitted(k) == id) then
         yes = .true.
         return
      endif
   enddo
   if (ctx%n_menus_id_submitted >= size(ctx%menus_id_submitted, kind=int32)) then
      allocate(grown(2_int32 * size(ctx%menus_id_submitted, kind=int32)))
      grown(1:ctx%n_menus_id_submitted) = ctx%menus_id_submitted(1:ctx%n_menus_id_submitted)
      call move_alloc(grown, ctx%menus_id_submitted)
   endif
   ctx%n_menus_id_submitted = ctx%n_menus_id_submitted + 1_int32
   ctx%menus_id_submitted(ctx%n_menus_id_submitted) = id
   endfunction submitted_this_frame

   function ui_begin_menu(ctx, label, enabled) result(menu_is_open)
   !< `BeginMenu(label, enabled)`: a menu (in a menu bar, or a sub-menu); true while open: its items, then
   !< `ui_end_menu`.
   type(ui_context), intent(inout)        :: ctx          !< Context.
   character(len=*), intent(in)           :: label        !< Label (shown up to `##`, hashed whole).
   logical,          intent(in), optional :: enabled      !< The menu can be opened (default true).
   logical                                :: menu_is_open !< Open (`ui_end_menu` follows).

   menu_is_open = ui_begin_menu_ex(ctx, label, '', enabled)
   endfunction ui_begin_menu

   function ui_begin_menu_ex(ctx, label, icon, enabled) result(menu_is_open)
   !< `BeginMenuEx(label, icon, enabled)`: `ui_begin_menu` with an icon's text before the label (in a vertical menu).
   type(ui_context), intent(inout)        :: ctx          !< Context.
   character(len=*), intent(in)           :: label        !< Label.
   character(len=*), intent(in)           :: icon         !< Icon's text ('': none).
   logical,          intent(in), optional :: enabled      !< The menu can be opened (default true).
   logical                                :: menu_is_open !< Open (`ui_end_menu` follows).
   integer(int32)  :: w                 !< Window.
   integer(int32)  :: id                !< Menu ID.
   integer(int32)  :: n                 !< Label shown.
   integer(int32)  :: wflags            !< The menu's window flags.
   integer(int32)  :: sflags            !< Selectable flags.
   integer(int32)  :: cw                !< The child menu's window.
   integer(int32)  :: bk_id, bk_flags, bk_status !< The last item's data kept.
   real(c_float)   :: bk_rect(4), bk_nav(4) !< ... its rects.
   real(c_float)   :: label_size(2)     !< Label's size.
   real(c_float)   :: popup_pos(2)      !< Reference position of the menu's popup.
   real(c_float)   :: pos(2)            !< Cursor at the start.
   real(c_float)   :: text_pos(2)       !< Label's position.
   real(c_float)   :: backup_rounding   !< Selectable rounding kept.
   real(c_float)   :: icon_w, checkmark_w, min_w, extra_w !< Columns.
   real(c_float)   :: sx                !< Item spacing x.
   real(c_float)   :: ref_unit          !< Font size.
   real(c_float)   :: child_dir         !< Direction of the child menu.
   real(c_float)   :: r(4)              !< The child menu's rect.
   real(c_float)   :: ta(2), tb(2), tc(2) !< The hover-intent triangle.
   real(c_float)   :: pad_farmost_h     !< Its slack.
   logical         :: en                !< Enabled.
   logical         :: menuset_is_open   !< Root of an open menu set.
   logical         :: pressed           !< The selectable pressed.
   logical         :: hovered           !< The menu hovered.
   logical         :: moving_toward     !< The mouse moves toward the child menu.
   logical         :: want_open, want_close !< Requests.
   logical         :: want_open_nav_init !< Opened by the keyboard: its first item focused (P23).
   logical         :: opened            !< OpenPopup's result.

   menu_is_open = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   en = .true.
   if (present(enabled)) en = enabled
   id = ui_window_get_id(ctx%windows(w), label)
   menu_is_open = ui_is_popup_open_id(ctx, id, 0_int32)
   wflags = ior(ior(ior(ImGuiWindowFlags_ChildMenu, ImGuiWindowFlags_AlwaysAutoResize), ImGuiWindowFlags_NoMove), &
                ior(ior(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoSavedSettings), ImGuiWindowFlags_NoNavFocus))
   if (iand(ctx%windows(w)%flags, ImGuiWindowFlags_ChildMenu) /= 0_int32) wflags = ior(wflags, ImGuiWindowFlags_ChildWindow)
   ! a menu submitted again this frame appends to its window
   if (submitted_this_frame(ctx, id)) then
      if (menu_is_open) then
         menu_is_open = ui_begin_popup_menu_ex(ctx, id, label, wflags)
      else
         ctx%nw_has = 0_int32
      endif
      return
   endif
   n = ui_find_rendered_text_end(label)
   label_size = ui_calc_text_size(ctx, label(1:n))
   menuset_is_open = is_root_of_open_menu_set(ctx)
   if (menuset_is_open) ctx%next_item_flags_set = ior(ctx%next_item_flags_set, ImGuiItemFlags_NoWindowHoverableCheck)
   pos = ctx%windows(w)%cursor_pos
   call ui_push_id(ctx, label)
   if (.not. en) call ui_begin_disabled(ctx)
   backup_rounding = ctx%style%selectable_rounding
   ctx%style%selectable_rounding = ctx%style%menu_item_rounding
   sflags = ior(ImGuiSelectableFlags_NoAutoClosePopups, UI_SELECTABLE_SELECT_ON_CLICK)
   sx = ctx%style%item_spacing(1)
   if (ctx%windows(w)%layout_type == UI_LAYOUT_HORIZONTAL) then
      ! a menu of a menu bar: the selectable's highlight extended by half the spacing on each side
      ctx%windows(w)%cursor_pos(1) = ctx%windows(w)%cursor_pos(1) + im_trunc(sx * 0.5_c_float)
      call ui_push_style_var_x(ctx, ImGuiStyleVar_ItemSpacing, sx * 2.0_c_float)
      text_pos = [ctx%windows(w)%cursor_pos(1) + real(ctx%windows(w)%menu_offsets(1), c_float), &
                  pos(2) + ctx%windows(w)%curr_line_text_base_offset]
      pressed = ui_selectable(ctx, '', menu_is_open, sflags, label_size(1), label_size(2))
      call ui_render_text(ctx, text_pos(1), text_pos(2), label(1:n), .false.)
      call ui_pop_style_var(ctx)
      sx = ctx%style%item_spacing(1)
      ctx%windows(w)%cursor_pos(1) = ctx%windows(w)%cursor_pos(1) + im_trunc(sx * (-1.0_c_float + 0.5_c_float))
      popup_pos = [pos(1) - 1.0_c_float - im_trunc(sx * 0.5_c_float), &
                   text_pos(2) - ctx%style%frame_padding(2) + ctx%windows(w)%menu_bar_height]
   else
      ! a menu of a vertical menu: the label, the icon and the arrow in the menu columns
      icon_w = 0.0_c_float
      if (len(icon) > 0) then
         r(1:2) = ui_calc_text_size(ctx, icon)
         icon_w = r(1)
      endif
      checkmark_w = im_trunc(ctx%font_size * 1.20_c_float)
      min_w = ui_menu_columns_decl(ctx%windows(w), icon_w, label_size(1), 0.0_c_float, checkmark_w)
      extra_w = im_max(0.0_c_float, ui_get_avail_x(ctx) - min_w)
      text_pos = [ctx%windows(w)%cursor_pos(1), pos(2) + ctx%windows(w)%curr_line_text_base_offset]
      pressed = ui_selectable(ctx, '', menu_is_open, ior(sflags, UI_SELECTABLE_SPAN_AVAIL_WIDTH), min_w, label_size(2))
      call ui_render_text(ctx, text_pos(1) + real(ctx%windows(w)%menu_offsets(1), c_float), text_pos(2), label(1:n), &
                          .false.)
      if (icon_w > 0.0_c_float) &
         call ui_render_text(ctx, text_pos(1) + real(ctx%windows(w)%menu_offsets(0), c_float), text_pos(2), icon)
      call ui_render_arrow(ctx, text_pos(1) + real(ctx%windows(w)%menu_offsets(3), c_float) + extra_w + &
                           ctx%font_size * 0.30_c_float, text_pos(2), ui_color_u32(ctx, ImGuiCol_Text), ImGuiDir_Right)
      popup_pos = [pos(1), text_pos(2) - ctx%style%window_padding(2)]
   endif
   ctx%style%selectable_rounding = backup_rounding
   if (.not. en) call ui_end_disabled(ctx)
   ! dragged off it: the menu releases the mouse (a press on a menu, a release on an item)
   if (ctx%active_id == id .and. ctx%hovered_id /= id .and. ctx%active_id_source == UI_SOURCE_MOUSE) then
      if (ui_is_mouse_dragging(ctx, 0_int32)) then
         call ui_clear_active_id(ctx)
         call ui_set_key_owner(ctx, 1_int32, UI_OWNER_NONE)
      endif
   endif
   hovered = ctx%hovered_id == id .and. en .and. .not. ctx%nav_highlight_item_under_nav
   want_open = .false.
   want_open_nav_init = .false.
   want_close = .false.
   if (ctx%windows(w)%layout_type == UI_LAYOUT_VERTICAL) then
      ! closed when no longer hovered, unless the mouse moves toward the open child menu
      moving_toward = .false.
      cw = 0_int32
      if (ctx%n_begin_popups < ctx%n_open_popups) then
         cw = ctx%open_popups(ctx%n_begin_popups + 1_int32)%window
         if (cw > 0_int32) then
            if (ctx%windows(cw)%parent /= w) cw = 0_int32
         endif
      endif
      if (ctx%hovered_window == w .and. cw > 0_int32) then
         ref_unit = ctx%font_size
         child_dir = -1.0_c_float
         if (ctx%windows(w)%pos(1) < ctx%windows(cw)%pos(1)) child_dir = 1.0_c_float
         r = ui_window_rect(ctx%windows(cw))
         ta = ctx%io%mouse_pos - ctx%io%mouse_delta
         if (child_dir > 0.0_c_float) then
            tb = [r(1), r(2)]
            tc = [r(1), r(4)]
         else
            tb = [r(3), r(2)]
            tc = [r(3), r(4)]
         endif
         pad_farmost_h = im_clamp(abs(ta(1) - tb(1)) * 0.30_c_float, ref_unit * 0.5_c_float, ref_unit * 2.5_c_float)
         ta(1) = ta(1) + child_dir * (-0.5_c_float)
         tb(1) = tb(1) + child_dir * ref_unit
         tc(1) = tc(1) + child_dir * ref_unit
         tb(2) = ta(2) + im_max((tb(2) - pad_farmost_h) - ta(2), -ref_unit * 8.0_c_float)
         tc(2) = ta(2) + im_min((tc(2) + pad_farmost_h) - ta(2), ref_unit * 8.0_c_float)
         moving_toward = triangle_contains_point(ta, tb, tc, ctx%io%mouse_pos)
      endif
      if (menu_is_open .and. .not. hovered .and. ctx%hovered_window == w .and. .not. moving_toward .and. &
          .not. ctx%nav_highlight_item_under_nav .and. ctx%active_id == 0_int32) want_close = .true.
      if (.not. menu_is_open .and. pressed) then
         want_open = .true.
      elseif (.not. menu_is_open .and. hovered .and. .not. moving_toward) then
         want_open = .true.
      elseif (.not. menu_is_open .and. hovered .and. ctx%hovered_id_timer >= 0.30_c_float .and. &
              ctx%mouse_stationary_timer >= 0.30_c_float) then
         want_open = .true.
      endif
      if (ctx%nav_id == id .and. ctx%nav_move_dir == ImGuiDir_Right) then ! P23: Right opens
         want_open = .true.
         want_open_nav_init = .true.
         call ui_nav_move_request_cancel(ctx)
         call ui_set_nav_cursor_visible_after_move(ctx)
      endif
   else
      ! a menu bar: a click opens, a click again closes; hovering opens another while one is open
      if (menu_is_open .and. pressed .and. menuset_is_open) then
         want_close = .true.
         want_open = .false.
         menu_is_open = .false.
      elseif (pressed .or. (hovered .and. menuset_is_open .and. .not. menu_is_open)) then
         want_open = .true.
      elseif (ctx%nav_id == id .and. ctx%nav_move_dir == ImGuiDir_Down) then ! P23: Down opens
         want_open = .true.
         call ui_nav_move_request_cancel(ctx)
      endif
   endif
   if (.not. en) want_close = .true.
   if (want_close) then
      if (ui_is_popup_open_id(ctx, id, 0_int32)) call ui_close_popup_to_level(ctx, ctx%n_begin_popups, .true.)
   endif
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, label, & ! G3 H8
      ior(ior(ctx%last_item_status, UI_ISF_OPENABLE), merge(UI_ISF_OPENED, 0_int32, menu_is_open)))
   call ui_pop_id(ctx)
   if (ctx%active_id == id .and. want_open) ctx%active_id_no_clear_on_focus_loss = .true.
   if (want_open .and. .not. menu_is_open .and. ctx%n_open_popups > ctx%n_begin_popups) then
      opened = ui_open_popup_ex(ctx, id, 0_int32) ! another menu open at this level: replaced, shown next frame
   elseif (want_open) then
      menu_is_open = .true.
      opened = ui_open_popup_ex(ctx, id, ImGuiPopupFlags_NoReopen)
   endif
   if (menu_is_open) then
      bk_id = ctx%last_item_id
      bk_flags = ctx%last_item_flags
      bk_status = ctx%last_item_status
      bk_rect = ctx%last_item_rect
      bk_nav = ctx%last_item_nav_rect
      call ui_set_next_window_pos(ctx, popup_pos(1), popup_pos(2), ImGuiCond_Always)
      ! alias-ok: PopupRounding read, ChildRounding set
      call ui_push_style_var(ctx, ImGuiStyleVar_ChildRounding, ctx%style%popup_rounding)
      menu_is_open = ui_begin_popup_menu_ex(ctx, id, label, wflags)
      call ui_pop_style_var(ctx)
      if (menu_is_open) then
         if (want_open .and. want_open_nav_init .and. .not. ctx%nav_init_request) then ! P23: the init of a menu
            call ui_focus_window(ctx, ctx%current_window, UI_FOCUS_UNLESS_BELOW_MODAL) ! already open (hovered)
            call ui_nav_init_window(ctx, ctx%current_window, .false.)
         endif
         ctx%last_item_id = bk_id
         ctx%last_item_flags = bk_flags
         ctx%last_item_status = bk_status
         ctx%last_item_rect = bk_rect
         ctx%last_item_nav_rect = bk_nav
         if (ctx%hovered_window == w) ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HOVERED_WINDOW)
      endif
   else
      ctx%nw_has = 0_int32
   endif
   endfunction ui_begin_menu_ex

   subroutine ui_end_menu(ctx)
   !< `EndMenu()`: end the menu begun (only after `ui_begin_menu` returned true); a Left move without a result in a
   !< sub-menu of a vertical menu closes the sub-menu (P23).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< The menu's window.
   integer(int32)                  :: p   !< Its parent.

   w = ctx%current_window
   p = ctx%windows(w)%parent
   if (ctx%windows(w)%begin_count == ctx%windows(w)%begin_count_previous_frame .and. &
       ctx%nav_move_dir == ImGuiDir_Left .and. ui_nav_move_request_but_no_result_yet(ctx)) then
      if (ctx%nav_window > 0_int32 .and. p > 0_int32) then
         if (ctx%windows(ctx%nav_window)%root_nav == w .and. ctx%windows(p)%layout_type == UI_LAYOUT_VERTICAL) then
            call ui_close_popup_to_level(ctx, ctx%n_begin_popups - 1_int32, .true.)
            call ui_nav_move_request_cancel(ctx)
         endif
      endif
   endif
   call ui_end_popup(ctx)
   endsubroutine ui_end_menu

   function ui_get_avail_x(ctx) result(x)
   !< `GetContentRegionAvail().x`.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: x    !< Width available.
   real(c_float)                :: a(2) !< Available.

   a = ui_get_content_region_avail(ctx)
   x = a(1)
   endfunction ui_get_avail_x

   function ui_menu_item(ctx, label, shortcut, selected, enabled) result(pressed)
   !< `MenuItem(label, shortcut, selected, enabled)`: true on the frame it is picked (the menu then closes).
   type(ui_context), intent(inout)        :: ctx      !< Context.
   character(len=*), intent(in)           :: label    !< Label (shown up to `##`, hashed whole).
   character(len=*), intent(in), optional :: shortcut !< Shortcut's text (shown only).
   logical,          intent(in), optional :: selected !< Check mark shown (default false).
   logical,          intent(in), optional :: enabled  !< The item can be picked (default true).
   logical                                :: pressed  !< Picked.
   logical                                :: sel, en  !< Selected, enabled.

   sel = .false.
   if (present(selected)) sel = selected
   en = .true.
   if (present(enabled)) en = enabled
   if (present(shortcut)) then
      pressed = ui_menu_item_ex(ctx, label, '', shortcut, sel, en)
   else
      pressed = ui_menu_item_ex(ctx, label, '', '', sel, en)
   endif
   endfunction ui_menu_item

   function ui_menu_item_toggle(ctx, label, shortcut, p_selected, enabled) result(pressed)
   !< `MenuItem(label, shortcut, &p_selected, enabled)`: a pick toggles `p_selected`.
   type(ui_context), intent(inout)        :: ctx        !< Context.
   character(len=*), intent(in)           :: label      !< Label.
   character(len=*), intent(in)           :: shortcut   !< Shortcut's text ('': none).
   logical,          intent(inout)        :: p_selected !< Selected, toggled by a pick.
   logical,          intent(in), optional :: enabled    !< The item can be picked (default true).
   logical                                :: pressed    !< Picked.
   logical                                :: en         !< Enabled.

   en = .true.
   if (present(enabled)) en = enabled
   pressed = ui_menu_item_ex(ctx, label, '', shortcut, p_selected, en)
   if (pressed) p_selected = .not. p_selected
   endfunction ui_menu_item_toggle

   function ui_menu_item_ex(ctx, label, icon, shortcut, selected, enabled) result(pressed)
   !< `MenuItemEx(label, icon, shortcut, selected, enabled)`.
   type(ui_context), intent(inout) :: ctx      !< Context.
   character(len=*), intent(in)    :: label    !< Label.
   character(len=*), intent(in)    :: icon     !< Icon's text ('': none).
   character(len=*), intent(in)    :: shortcut !< Shortcut's text ('': none).
   logical,          intent(in)    :: selected !< Check mark shown.
   logical,          intent(in)    :: enabled  !< The item can be picked.
   logical                         :: pressed  !< Picked.
   integer(int32)  :: w                 !< Window.
   integer(int32)  :: n                 !< Label shown.
   integer(int32)  :: id                !< The item's ID.
   integer(int32)  :: sflags            !< Selectable flags.
   real(c_float)   :: pos(2)            !< Cursor at the start.
   real(c_float)   :: label_size(2)     !< Label's size.
   real(c_float)   :: text_pos(2)       !< Label's position.
   real(c_float)   :: backup_rounding   !< Selectable rounding kept.
   real(c_float)   :: icon_w, shortcut_w, checkmark_w, min_w, stretch_w !< Columns.
   real(c_float)   :: sx                !< Item spacing x.
   real(c_float)   :: ts(2)             !< A text's size.

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   pos = ctx%windows(w)%cursor_pos
   n = ui_find_rendered_text_end(label)
   label_size = ui_calc_text_size(ctx, label(1:n))
   if (is_root_of_open_menu_set(ctx)) &
      ctx%next_item_flags_set = ior(ctx%next_item_flags_set, ImGuiItemFlags_NoWindowHoverableCheck)
   call ui_push_id(ctx, label)
   if (.not. enabled) call ui_begin_disabled(ctx)
   backup_rounding = ctx%style%selectable_rounding
   ctx%style%selectable_rounding = ctx%style%menu_item_rounding
   sflags = ior(UI_SELECTABLE_SELECT_ON_RELEASE, UI_SELECTABLE_SET_NAV_ID_ON_HOVER)
   sx = ctx%style%item_spacing(1)
   if (ctx%windows(w)%layout_type == UI_LAYOUT_HORIZONTAL) then
      ! an item of a menu bar: laid out as a menu, its label only (no shortcut, the selection as a highlight)
      ctx%windows(w)%cursor_pos(1) = ctx%windows(w)%cursor_pos(1) + im_trunc(sx * 0.5_c_float)
      text_pos = [ctx%windows(w)%cursor_pos(1) + real(ctx%windows(w)%menu_offsets(1), c_float), &
                  ctx%windows(w)%cursor_pos(2) + ctx%windows(w)%curr_line_text_base_offset]
      call ui_push_style_var_x(ctx, ImGuiStyleVar_ItemSpacing, sx * 2.0_c_float)
      pressed = ui_selectable(ctx, '', selected, sflags, label_size(1), 0.0_c_float)
      call ui_pop_style_var(ctx)
      if (iand(ctx%last_item_status, UI_ISF_VISIBLE) /= 0_int32) &
         call ui_render_text(ctx, text_pos(1), text_pos(2), label(1:n), .false.)
      sx = ctx%style%item_spacing(1)
      ctx%windows(w)%cursor_pos(1) = ctx%windows(w)%cursor_pos(1) + im_trunc(sx * (-1.0_c_float + 0.5_c_float))
   else
      ! an item of a vertical menu: the label, the icon, the shortcut and the check mark in the menu columns
      icon_w = 0.0_c_float
      if (len(icon) > 0) then
         ts = ui_calc_text_size(ctx, icon)
         icon_w = ts(1)
      endif
      shortcut_w = 0.0_c_float
      if (len(shortcut) > 0) then
         ts = ui_calc_text_size(ctx, shortcut)
         shortcut_w = ts(1)
      endif
      checkmark_w = im_trunc(ctx%font_size * 1.20_c_float)
      min_w = ui_menu_columns_decl(ctx%windows(w), icon_w, label_size(1), shortcut_w, checkmark_w)
      stretch_w = im_max(0.0_c_float, ui_get_avail_x(ctx) - min_w)
      text_pos = [pos(1), pos(2) + ctx%windows(w)%curr_line_text_base_offset]
      pressed = ui_selectable(ctx, '', .false., ior(sflags, UI_SELECTABLE_SPAN_AVAIL_WIDTH), min_w, label_size(2))
      if (iand(ctx%last_item_status, UI_ISF_VISIBLE) /= 0_int32) then
         call ui_render_text(ctx, text_pos(1) + real(ctx%windows(w)%menu_offsets(1), c_float), text_pos(2), label(1:n), &
                             .false.)
         if (icon_w > 0.0_c_float) &
            call ui_render_text(ctx, text_pos(1) + real(ctx%windows(w)%menu_offsets(0), c_float), text_pos(2), icon)
         if (shortcut_w > 0.0_c_float) then
            ! alias-ok: TextDisabled read, Text set
            call ui_push_style_color(ctx, ImGuiCol_Text, ctx%style%colors(:, ImGuiCol_TextDisabled))
            call ui_render_text(ctx, text_pos(1) + (real(ctx%windows(w)%menu_offsets(2), c_float) + stretch_w), &
                                text_pos(2), shortcut, .false.)
            call ui_pop_style_color(ctx)
         endif
         if (selected) &
            call ui_render_check_mark(ctx, text_pos(1) + (real(ctx%windows(w)%menu_offsets(3), c_float) + stretch_w + &
                                      ctx%font_size * 0.40_c_float), text_pos(2) + ctx%font_size * 0.134_c_float * &
                                      0.5_c_float, ui_color_u32(ctx, ImGuiCol_Text), ctx%font_size * 0.866_c_float)
      endif
   endif
   ctx%style%selectable_rounding = backup_rounding
   ! dragged off it: the item releases the mouse (a press on one item, a release on another)
   id = ctx%last_item_id
   if (ctx%active_id == id .and. ctx%hovered_id /= id .and. ctx%active_id_source == UI_SOURCE_MOUSE) then
      if (ui_is_mouse_dragging(ctx, 0_int32)) then
         call ui_clear_active_id(ctx)
         call ui_set_key_owner(ctx, 1_int32, UI_OWNER_NONE)
      endif
   endif
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, ctx%last_item_id, label, & ! G3 H8
      ior(ior(ctx%last_item_status, UI_ISF_CHECKABLE), merge(UI_ISF_CHECKED, 0_int32, selected)))
   if (.not. enabled) call ui_end_disabled(ctx)
   call ui_pop_id(ctx)
   endfunction ui_menu_item_ex
endmodule figure_ui_menu
