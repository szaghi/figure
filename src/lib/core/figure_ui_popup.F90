!< figure_ui_popup, the core's popups: opening, beginning and ending them, context popups, the default focus.
module figure_ui_popup
!< figure_ui_popup, the core's popups: opening, beginning and ending them, context popups, the default focus.
!<
!< szaghi/figure#15 P19 (the combos' and list boxes' base) and P22 (popups), Implementation B of the core, over
!< figure_ui_window: Dear ImGui 1.93's popups (imgui.cpp section POPUPS) with its arithmetic in `real(c_float)` in the
!< same order. The open popup stack (`ctx%open_popups`, Dear ImGui's `g.OpenPopupStack`: one popup open per level) and
!< the begin stack (`ctx%begin_popups`, `g.BeginPopupStack`: the popups begun, nested) live in the context, where
!< focusing a window closes the popups over it (`FocusWindow` calls `ClosePopupsOverWindow`; a click outside the open
!< popups closes them, a right click closes those over the hovered window): `ui_is_popup_open_id`,
!< `ui_close_popups_over_window`, `ui_close_popup_to_level`, `ui_close_current_popup` are figure_ui_context's. A popup
!< is a window of the `Popup` flag, recycled by level: appearing (when its popup ID changes) it is hidden for a frame
!< while its size is measured, latched at the mouse (`OpenPopupPos`), then placed by figure_ui_window's
!< `FindBestWindowPosForPopup` (`ui_find_best_window_pos_for_popup_ex`) and focused; it is drawn as a root window after
!< the windows below it in the display order.
!<
!< - `ui_open_popup` (`OpenPopup(str_id, popup_flags)`), `ui_open_popup_id` (`OpenPopup(ImGuiID)`),
!<   `ui_open_popup_ex` (`OpenPopupEx`: the flags `NoReopen`, `NoOpenOverExistingPopup`), `ui_open_popup_on_item_click`
!<   (`OpenPopupOnItemClick`);
!< - `ui_begin_popup` (`BeginPopup`: `AlwaysAutoResize`, `NoTitleBar`, `NoSavedSettings` added), `ui_begin_popup_ex`
!<   (`BeginPopupEx(id, extra_window_flags)`, the window `##Popup_%08x`), `ui_end_popup` (`EndPopup`);
!< - `ui_begin_popup_context_item`, `ui_begin_popup_context_window`, `ui_begin_popup_context_void`
!<   (`BeginPopupContextItem/Window/Void`: the mouse button of the `MouseButton*` popup flags, the right one by default;
!<   `NoOpenOverItems`);
!< - `ui_is_popup_open` (`IsPopupOpen(str_id, popup_flags)`), `ui_get_mouse_pos_on_opening_current_popup`;
!< - `ui_set_item_default_focus` (`SetItemDefaultFocus`: the last item of an appearing window as the focus the window's
!<   navigation starts from, scrolled into view), `ui_scroll_to_rect_ex` (`ScrollToRectEx`, the parents scrolled too).
!<
!< - `ui_begin_popup_modal` (`BeginPopupModal(name, p_open, flags)`: centred on the display the first time, a title bar
!<   with a close button when `p_open` is given; the windows below it blocked (figure_ui_context's `FindBlockingModal` in
!<   `FocusWindow`, the hovered window cleared under it), the display dimmed behind it by figure_ui_render);
!<   `ui_begin_popup_menu_ex` (`BeginPopupMenuEx`: a menu's window `label###Menu_%02d`, recycled by depth, for
!<   figure_ui_menu).
!<
!< Not modelled: the keyboard's context menu requests and the navigation's wrapping (P23).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64
use figure_cimgui_enums, only : ImGuiWindowFlags_Popup, ImGuiWindowFlags_NoDocking, ImGuiWindowFlags_AlwaysAutoResize, &
                                ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoSavedSettings,                     &
                                ImGuiWindowFlags_ChildWindow, ImGuiPopupFlags_NoReopen,                            &
                                ImGuiPopupFlags_NoOpenOverExistingPopup, ImGuiPopupFlags_NoOpenOverItems,          &
                                ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_MouseButtonShift_,                     &
                                ImGuiPopupFlags_MouseButtonMask_, ImGuiPopupFlags_InvalidMask_,                    &
                                ImGuiHoveredFlags_AllowWhenBlockedByPopup, ImGuiHoveredFlags_AnyWindow,            &
                                ImGuiWindowFlags_Modal, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_ChildMenu,   &
                                ImGuiChildFlags_AlwaysAutoResize, ImGuiCond_FirstUseEver
use figure_ui_context
use figure_ui_idstack, only : ids_top
use figure_ui_io, only : io_mouse_pos_valid
use figure_ui_window, only : ui_begin, ui_end, ui_calc_next_scroll, ui_set_next_window_pos, set_next_window_child_flags

implicit none
private
public :: ui_open_popup, ui_open_popup_id, ui_open_popup_ex, ui_open_popup_on_item_click
public :: ui_begin_popup, ui_begin_popup_ex, ui_end_popup, ui_begin_popup_modal, ui_begin_popup_menu_ex
public :: ui_begin_popup_context_item, ui_begin_popup_context_window, ui_begin_popup_context_void
public :: ui_is_popup_open, ui_get_mouse_pos_on_opening_current_popup, ui_popup_window_name
public :: ui_set_item_default_focus, ui_scroll_to_rect_ex
public :: UI_SCROLL_KEEP_VISIBLE_EDGE_X, UI_SCROLL_KEEP_VISIBLE_EDGE_Y, UI_SCROLL_KEEP_VISIBLE_CENTER_X
public :: UI_SCROLL_KEEP_VISIBLE_CENTER_Y, UI_SCROLL_ALWAYS_CENTER_X, UI_SCROLL_ALWAYS_CENTER_Y, UI_SCROLL_NO_SCROLL_PARENT

! ImGuiScrollFlags_ (imgui_internal.h)
integer(int32), parameter :: UI_SCROLL_KEEP_VISIBLE_EDGE_X = 1_int32    !< ImGuiScrollFlags_KeepVisibleEdgeX.
integer(int32), parameter :: UI_SCROLL_KEEP_VISIBLE_EDGE_Y = 2_int32    !< ImGuiScrollFlags_KeepVisibleEdgeY.
integer(int32), parameter :: UI_SCROLL_KEEP_VISIBLE_CENTER_X = 4_int32  !< ImGuiScrollFlags_KeepVisibleCenterX.
integer(int32), parameter :: UI_SCROLL_KEEP_VISIBLE_CENTER_Y = 8_int32  !< ImGuiScrollFlags_KeepVisibleCenterY.
integer(int32), parameter :: UI_SCROLL_ALWAYS_CENTER_X = 16_int32       !< ImGuiScrollFlags_AlwaysCenterX.
integer(int32), parameter :: UI_SCROLL_ALWAYS_CENTER_Y = 32_int32       !< ImGuiScrollFlags_AlwaysCenterY.
integer(int32), parameter :: UI_SCROLL_NO_SCROLL_PARENT = 64_int32      !< ImGuiScrollFlags_NoScrollParent.
integer(int32), parameter :: SCROLL_MASK_X = 21_int32                   !< ImGuiScrollFlags_MaskX_.
integer(int32), parameter :: SCROLL_MASK_Y = 42_int32                   !< ImGuiScrollFlags_MaskY_.
integer(int32), parameter :: POPUP_DEFAULT_FLAGS = ior(ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoTitleBar), &
                                                       ImGuiWindowFlags_NoSavedSettings) !< Context popups' window flags.

contains
   ! opening

   subroutine ui_open_popup(ctx, str_id, popup_flags)
   !< `OpenPopup(str_id, popup_flags)`: mark the popup of an identifier in the current window open.
   type(ui_context), intent(inout)        :: ctx         !< Context.
   character(len=*), intent(in)           :: str_id      !< Identifier.
   integer(int32),   intent(in), optional :: popup_flags !< `ImGuiPopupFlags`.
   logical                                :: opened      !< Opened (or reopened).

   opened = ui_open_popup_ex(ctx, ui_window_get_id(ctx%windows(ctx%current_window), str_id), popup_flags)
   endsubroutine ui_open_popup

   subroutine ui_open_popup_id(ctx, id, popup_flags)
   !< `OpenPopup(ImGuiID id, popup_flags)`.
   type(ui_context), intent(inout)        :: ctx         !< Context.
   integer(int32),   intent(in)           :: id          !< Popup ID.
   integer(int32),   intent(in), optional :: popup_flags !< `ImGuiPopupFlags`.
   logical                                :: opened      !< Opened (or reopened).

   opened = ui_open_popup_ex(ctx, id, popup_flags)
   endsubroutine ui_open_popup_id

   function ui_open_popup_ex(ctx, id, popup_flags) result(opened)
   !< `OpenPopupEx(id, popup_flags)`: the popup open at the current level of the begin stack (the popups above it closed
   !< when another opens there); opened again on the frame after it last opened is no reopening.
   type(ui_context), intent(inout)        :: ctx         !< Context.
   integer(int32),   intent(in)           :: id          !< Popup ID.
   integer(int32),   intent(in), optional :: popup_flags !< `ImGuiPopupFlags`.
   logical                                :: opened      !< Toggled open (false: kept as it was).
   type(ui_popup_data)                    :: pd          !< The popup's data.
   integer(int32)                         :: f           !< Flags.
   integer(int32)                         :: cur         !< Begin stack's depth.
   logical                                :: keep        !< Keep the popup open as it is.

   f = 0_int32
   if (present(popup_flags)) f = popup_flags
   opened = .false.
   cur = ctx%n_begin_popups
   if (iand(f, ImGuiPopupFlags_NoOpenOverExistingPopup) /= 0_int32) then
      if (ui_is_popup_open_id(ctx, 0_int32, ImGuiPopupFlags_AnyPopupId)) return
   endif
   pd = ui_popup_data()
   pd%popup_id = id
   pd%window = 0_int32
   pd%restore_nav_window = ctx%nav_window
   pd%open_frame_count = ctx%frame_count
   pd%open_parent_id = ids_top(ctx%windows(ctx%current_window)%ids)
   pd%open_popup_pos = nav_calc_preferred_ref_pos(ctx)
   if (io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))) then
      pd%open_mouse_pos = ctx%io%mouse_pos
   else
      pd%open_mouse_pos = pd%open_popup_pos
   endif
   if (ctx%n_open_popups < cur + 1_int32) then
      call ui_push_popup_data(ctx%open_popups, ctx%n_open_popups, pd)
      opened = .true.
      return
   endif
   keep = .false.
   if (ctx%open_popups(cur + 1_int32)%popup_id == id) then
      if (ctx%open_popups(cur + 1_int32)%open_frame_count == ctx%frame_count - 1_int32 .or. &
          iand(f, ImGuiPopupFlags_NoReopen) /= 0_int32) keep = .true.
   endif
   if (keep) then
      ctx%open_popups(cur + 1_int32)%open_frame_count = pd%open_frame_count
   else
      call ui_close_popup_to_level(ctx, cur, .true.)
      call ui_push_popup_data(ctx%open_popups, ctx%n_open_popups, pd)
   endif
   opened = .not. keep
   endfunction ui_open_popup_ex

   function nav_calc_preferred_ref_pos(ctx) result(p)
   !< `NavCalcPreferredRefPos(ImGuiWindowFlags_Popup)`: the mouse (+ 1 in x) unless the keyboard's navigation cursor is
   !< shown (then below the focused item's left, or the item activated by a shortcut).
   type(ui_context), intent(in) :: ctx     !< Context.
   real(c_float)                :: p(2)    !< Position.
   real(c_float)                :: r(4)    !< Reference rect.
   real(c_float)                :: ns(2)   !< Next scroll.
   integer(int32)               :: w       !< Focused window.
   logical                      :: by_shortcut !< The last item activated by a shortcut.

   w = ctx%nav_window
   by_shortcut = ctx%active_id /= 0_int32 .and. ctx%active_id_from_shortcut .and. ctx%active_id == ctx%last_item_id
   if (.not. by_shortcut .and. (.not. ctx%nav_cursor_visible .or. .not. ctx%nav_highlight_item_under_nav .or. &
                                w == 0_int32)) then
      if (io_mouse_pos_valid(ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))) then
         p = ctx%io%mouse_pos
      else
         p = ctx%mouse_last_valid_pos
      endif
      p(1) = p(1) + 1.0_c_float
      return
   endif
   r = 0.0_c_float
   if (by_shortcut) then
      r = ctx%last_item_nav_rect
   elseif (w > 0_int32) then
      associate(win => ctx%windows(w))
      r = win%nav_rect_rel(:, ctx%nav_layer)
      r = [r(1) + win%cursor_start_pos(1), r(2) + win%cursor_start_pos(2), r(3) + win%cursor_start_pos(1), &
           r(4) + win%cursor_start_pos(2)]
      endassociate
   endif
   if (w > 0_int32) then
      if (ctx%windows(w)%last_frame_active /= ctx%frame_count .and. &
          (ctx%windows(w)%scroll_target(1) /= FLT_MAX .or. ctx%windows(w)%scroll_target(2) /= FLT_MAX)) then
         ns = ui_calc_next_scroll(ctx%windows(w))
         r(1) = r(1) + (ctx%windows(w)%scroll(1) - ns(1))
         r(3) = r(3) + (ctx%windows(w)%scroll(1) - ns(1))
         r(2) = r(2) + (ctx%windows(w)%scroll(2) - ns(2))
         r(4) = r(4) + (ctx%windows(w)%scroll(2) - ns(2))
      endif
   endif
   p(1) = r(1) + im_min(ctx%style%frame_padding(1) * 4.0_c_float, r(3) - r(1))
   p(2) = r(4) - im_min(ctx%style%frame_padding(2), r(4) - r(2))
   if (w > 0_int32) then
      p(1) = im_clamp(p(1), 0.0_c_float, ctx%display_size(1))
      p(2) = im_clamp(p(2), 0.0_c_float, ctx%display_size(2))
   endif
   p = im_trunc(p)
   endfunction nav_calc_preferred_ref_pos

   pure function mouse_button_from_popup_flags(flags) result(button)
   !< `GetMouseButtonFromPopupFlags(flags)`: the `MouseButton*` flags' button (the right one by default).
   integer(int32), intent(in) :: flags  !< `ImGuiPopupFlags`.
   integer(int32)             :: button !< `ImGuiMouseButton`.

   if (iand(flags, ImGuiPopupFlags_InvalidMask_) /= 0_int32) then
      button = iand(flags, ImGuiPopupFlags_InvalidMask_)
   elseif (iand(flags, ImGuiPopupFlags_MouseButtonMask_) /= 0_int32) then
      button = ishft(iand(flags, ImGuiPopupFlags_MouseButtonMask_), -ImGuiPopupFlags_MouseButtonShift_) - 1_int32
   else
      button = 1_int32
   endif
   endfunction mouse_button_from_popup_flags

   function is_popup_open_request_for_item(ctx, popup_flags, id) result(request)
   !< `IsPopupOpenRequestForItem(popup_flags, id)`: the button released over the last item, or the keyboard's context
   !< menu request (P23: the Menu key, Shift+F10) on the focused item.
   type(ui_context), intent(inout) :: ctx         !< Context.
   integer(int32),   intent(in)    :: popup_flags !< `ImGuiPopupFlags`.
   integer(int32),   intent(in)    :: id          !< Item ID.
   logical                         :: request     !< Open the popup.

   request = .false.
   if (ui_is_mouse_released(ctx, mouse_button_from_popup_flags(popup_flags), id)) &
      request = ui_is_item_hovered(ctx, ImGuiHoveredFlags_AllowWhenBlockedByPopup)
   if (request) return
   if (ctx%nav_open_context_menu_item_id == id) &
      request = ui_is_item_focused(ctx) .or. id == ctx%windows(ctx%current_window)%move_id
   endfunction is_popup_open_request_for_item

   function is_popup_open_request_for_window(ctx, popup_flags) result(request)
   !< `IsPopupOpenRequestForWindow(popup_flags)`: the button released over the current window (not over an item with
   !< `NoOpenOverItems`), or the keyboard's context menu request in it (P23).
   type(ui_context), intent(inout) :: ctx         !< Context.
   integer(int32),   intent(in)    :: popup_flags !< `ImGuiPopupFlags`.
   logical                         :: request     !< Open the popup.

   request = .false.
   if (ui_is_mouse_released(ctx, mouse_button_from_popup_flags(popup_flags), UI_OWNER_NONE)) then
      if (ui_is_window_hovered(ctx, ImGuiHoveredFlags_AllowWhenBlockedByPopup)) then
         request = iand(popup_flags, ImGuiPopupFlags_NoOpenOverItems) == 0_int32
         if (.not. request) request = .not. ui_is_any_item_hovered(ctx)
         if (request) return
      endif
   endif
   if (ctx%nav_open_context_menu_window_id /= 0_int32 .and. ctx%windows(ctx%current_window)%id /= 0_int32 .and. &
       ctx%nav_window > 0_int32) & ! P23: the keyboard's context menu request in the window (or a child of it)
      request = ui_is_window_child_of(ctx, ctx%nav_window, ctx%current_window, .false.)
   endfunction is_popup_open_request_for_window

   function ui_open_popup_on_item_click(ctx, str_id, popup_flags) result(opened)
   !< `OpenPopupOnItemClick(str_id, popup_flags)`: open a popup when the button is released over the last item (its ID
   !< the popup's without `str_id`).
   type(ui_context), intent(inout)        :: ctx         !< Context.
   character(len=*), intent(in), optional :: str_id      !< Popup identifier (default: the last item's ID).
   integer(int32),   intent(in), optional :: popup_flags !< `ImGuiPopupFlags` (default: the right button).
   logical                                :: opened      !< Opened.
   integer(int32)                         :: f           !< Flags.
   integer(int32)                         :: id          !< Popup ID.

   f = 0_int32
   if (present(popup_flags)) f = popup_flags
   opened = .false.
   if (.not. is_popup_open_request_for_item(ctx, f, ctx%last_item_id)) return
   if (present(str_id)) then
      id = ui_window_get_id(ctx%windows(ctx%current_window), str_id)
   else
      id = ctx%last_item_id
   endif
   opened = ui_open_popup_ex(ctx, id, f)
   endfunction ui_open_popup_on_item_click

   ! beginning, ending

   function ui_popup_window_name(id) result(name)
   !< The name of a popup's window, `##Popup_%08x`.
   integer(int32), intent(in) :: id   !< Popup ID.
   character(len=16)          :: name !< Name.
   character(len=16), parameter :: HEX = '0123456789abcdef' !< Hexadecimal digits.
   integer(int64)             :: u    !< ID as unsigned.
   integer(int32)             :: k    !< Digit.

   name = '##Popup_'
   u = iand(int(id, int64), 4294967295_int64)
   do k = 8_int32, 1_int32, -1_int32
      name(8 + k:8 + k) = HEX(int(iand(u, 15_int64), int32) + 1:int(iand(u, 15_int64), int32) + 1)
      u = ishft(u, -4)
   enddo
   endfunction ui_popup_window_name

   function ui_begin_popup_ex(ctx, id, extra_window_flags) result(is_open)
   !< `BeginPopupEx(id, extra_window_flags)`: begin the popup of an ID if open (its window `##Popup_%08x`, of the flags
   !< `Popup`, `NoDocking` and the extra ones); `ui_end_popup` only when true.
   type(ui_context), intent(inout) :: ctx                !< Context.
   integer(int32),   intent(in)    :: id                 !< Popup ID.
   integer(int32),   intent(in)    :: extra_window_flags !< `ImGuiWindowFlags`.
   logical                         :: is_open            !< Begun.

   is_open = .false.
   if (.not. ui_is_popup_open_id(ctx, id, 0_int32)) then
      ctx%nw_has = 0_int32
      return
   endif
   is_open = ui_begin(ctx, ui_popup_window_name(id), &
                      ior(ior(extra_window_flags, ImGuiWindowFlags_Popup), ImGuiWindowFlags_NoDocking))
   if (.not. is_open) call ui_end_popup(ctx)
   endfunction ui_begin_popup_ex

   function ui_begin_popup(ctx, str_id, flags) result(is_open)
   !< `BeginPopup(str_id, flags)`: begin the popup of an identifier in the current window if open, auto-resized, with
   !< no title bar and no saved settings; `ui_end_popup` only when true.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: str_id  !< Identifier.
   integer(int32),   intent(in), optional :: flags   !< `ImGuiWindowFlags`.
   logical                                :: is_open !< Begun.
   integer(int32)                         :: f       !< Flags.

   is_open = .false.
   if (ctx%n_open_popups <= ctx%n_begin_popups) then
      ctx%nw_has = 0_int32
      return
   endif
   f = 0_int32
   if (present(flags)) f = flags
   f = ior(f, POPUP_DEFAULT_FLAGS)
   is_open = ui_begin_popup_ex(ctx, ui_window_get_id(ctx%windows(ctx%current_window), str_id), f)
   endfunction ui_begin_popup

   subroutine ui_end_popup(ctx)
   !< `EndPopup()`: end the popup begun (a move without a result in it loops in y, P23).
   type(ui_context), intent(inout) :: ctx !< Context.

   if (ctx%nav_window == ctx%current_window) &
      call ui_nav_move_request_try_wrapping(ctx, ctx%current_window, UI_NAV_MOVE_LOOP_Y)
   call ui_end(ctx)
   endsubroutine ui_end_popup

   function ui_begin_popup_modal(ctx, name, flags, p_open) result(is_open)
   !< `BeginPopupModal(name, p_open, flags)`: begin the modal of a name (its ID the current window's) if open, centred
   !< on the display the first time unless a position is set, with the flags `Popup`, `Modal`, `NoCollapse`; `p_open`
   !< is set false when the popup is not open, and its close button closes it; `ui_end_popup` only when true.
   type(ui_context), intent(inout)           :: ctx     !< Context.
   character(len=*), intent(in)              :: name    !< Name (title and identifier).
   integer(int32),   intent(in),    optional :: flags   !< `ImGuiWindowFlags`.
   logical,          intent(inout), optional :: p_open  !< Close button's flag.
   logical                                   :: is_open !< Begun.
   integer(int32)                            :: f       !< Flags.
   integer(int32)                            :: id      !< Popup ID.
   logical                                   :: closed  !< The close button was clicked.

   is_open = .false.
   id = ui_window_get_id(ctx%windows(ctx%current_window), name)
   if (.not. ui_is_popup_open_id(ctx, id, 0_int32)) then
      ctx%nw_has = 0_int32
      if (present(p_open)) p_open = .false.
      return
   endif
   if (iand(ctx%nw_has, UI_NWD_HAS_POS) == 0_int32) &
      call ui_set_next_window_pos(ctx, ctx%display_size(1) * 0.5_c_float, ctx%display_size(2) * 0.5_c_float, &
                                  ImGuiCond_FirstUseEver, 0.5_c_float, 0.5_c_float)
   f = 0_int32
   if (present(flags)) f = flags
   f = ior(ior(f, ior(ImGuiWindowFlags_Popup, ImGuiWindowFlags_Modal)), ior(ImGuiWindowFlags_NoCollapse, &
           ImGuiWindowFlags_NoDocking))
   if (present(p_open)) then
      is_open = ui_begin(ctx, name, f, p_open)
      closed = .not. p_open
   else
      is_open = ui_begin(ctx, name, f)
      closed = .false.
   endif
   if (.not. is_open .or. closed) then
      call ui_end_popup(ctx)
      if (is_open) call ui_close_popup_to_level(ctx, ctx%n_begin_popups, .true.)
      is_open = .false.
   endif
   endfunction ui_begin_popup_modal

   function ui_begin_popup_menu_ex(ctx, id, label, extra_window_flags) result(is_open)
   !< `BeginPopupMenuEx(id, label, extra_window_flags)`: begin a menu's popup of an ID if open, its window
   !< `label###Menu_%02d` (recycled by the menus' depth); `ui_end_popup` only when true.
   type(ui_context), intent(inout) :: ctx                !< Context.
   integer(int32),   intent(in)    :: id                 !< Popup ID.
   character(len=*), intent(in)    :: label              !< Label.
   integer(int32),   intent(in)    :: extra_window_flags !< `ImGuiWindowFlags` (with `ChildMenu`).
   logical                         :: is_open            !< Begun.
   character(len=160)              :: name               !< The window's name: `label###Menu_%02d` cut to 127 bytes,
                                                         !< as Dear ImGui's `char name[128]` and `ImFormatString`.
   integer(int32)                  :: n, d, k, m         !< Length, depth, digit, digits.

   is_open = .false.
   if (.not. ui_is_popup_open_id(ctx, id, 0_int32)) then
      ctx%nw_has = 0_int32
      return
   endif
   if (iand(extra_window_flags, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. &
       iand(extra_window_flags, ImGuiWindowFlags_AlwaysAutoResize) /= 0_int32) &
      call set_next_window_child_flags(ctx, ImGuiChildFlags_AlwaysAutoResize)
   ! the name written piece by piece, the depth as `%02d` by hand: a concatenation of non-constant lengths (gfortran's
   ! temporary) and an internal write (nvfortran's I/O run time) allocate on every frame a menu is open (#15 §5)
   n = min(len(label, kind=int32), 127_int32)
   name(1:n) = label(1:n)
   name(n + 1_int32:n + 8_int32) = '###Menu_'
   n = n + 8_int32
   d = max(ctx%begin_menu_depth, 0_int32)
   m = 2_int32
   do while (d >= 10_int32**m .and. m < 9_int32)
      m = m + 1_int32
   enddo
   do k = m, 1_int32, -1_int32
      name(n + k:n + k) = achar(iachar('0') + mod(d, 10_int32))
      d = d / 10_int32
   enddo
   n = min(n + m, 127_int32)
   is_open = ui_begin(ctx, name(1:n), ior(extra_window_flags, ImGuiWindowFlags_Popup))
   if (.not. is_open) call ui_end_popup(ctx)
   endfunction ui_begin_popup_menu_ex

   ! context popups

   function ui_begin_popup_context_item(ctx, str_id, popup_flags) result(is_open)
   !< `BeginPopupContextItem(str_id, popup_flags)`: open on the button released over the last item and begin the popup
   !< (its ID the last item's without `str_id`).
   type(ui_context), intent(inout)        :: ctx         !< Context.
   character(len=*), intent(in), optional :: str_id      !< Identifier (default: the last item's ID).
   integer(int32),   intent(in), optional :: popup_flags !< `ImGuiPopupFlags` (default: the right button).
   logical                                :: is_open     !< Begun.
   integer(int32)                         :: f           !< Flags.
   integer(int32)                         :: id          !< Popup ID.
   logical                                :: opened      !< Opened.

   is_open = .false.
   if (ctx%windows(ctx%current_window)%skip_items) return
   f = 0_int32
   if (present(popup_flags)) f = popup_flags
   if (present(str_id)) then
      id = ui_window_get_id(ctx%windows(ctx%current_window), str_id)
   else
      id = ctx%last_item_id
   endif
   if (is_popup_open_request_for_item(ctx, f, ctx%last_item_id)) opened = ui_open_popup_ex(ctx, id, f)
   is_open = ui_begin_popup_ex(ctx, id, POPUP_DEFAULT_FLAGS)
   endfunction ui_begin_popup_context_item

   function ui_begin_popup_context_window(ctx, str_id, popup_flags) result(is_open)
   !< `BeginPopupContextWindow(str_id, popup_flags)`: open on the button released over the current window (default
   !< identifier `window_context`) and begin the popup.
   type(ui_context), intent(inout)        :: ctx         !< Context.
   character(len=*), intent(in), optional :: str_id      !< Identifier.
   integer(int32),   intent(in), optional :: popup_flags !< `ImGuiPopupFlags` (default: the right button).
   logical                                :: is_open     !< Begun.
   integer(int32)                         :: f           !< Flags.
   integer(int32)                         :: id          !< Popup ID.
   logical                                :: opened      !< Opened.

   f = 0_int32
   if (present(popup_flags)) f = popup_flags
   if (present(str_id)) then
      id = ui_window_get_id(ctx%windows(ctx%current_window), str_id)
   else
      id = ui_window_get_id(ctx%windows(ctx%current_window), 'window_context')
   endif
   if (is_popup_open_request_for_window(ctx, f)) opened = ui_open_popup_ex(ctx, id, f)
   is_open = ui_begin_popup_ex(ctx, id, POPUP_DEFAULT_FLAGS)
   endfunction ui_begin_popup_context_window

   function ui_begin_popup_context_void(ctx, str_id, popup_flags) result(is_open)
   !< `BeginPopupContextVoid(str_id, popup_flags)`: open on the button released over no window (default identifier
   !< `void_context`, no modal open) and begin the popup.
   type(ui_context), intent(inout)        :: ctx         !< Context.
   character(len=*), intent(in), optional :: str_id      !< Identifier.
   integer(int32),   intent(in), optional :: popup_flags !< `ImGuiPopupFlags` (default: the right button).
   logical                                :: is_open     !< Begun.
   integer(int32)                         :: f           !< Flags.
   integer(int32)                         :: id          !< Popup ID.
   logical                                :: opened      !< Opened.

   f = 0_int32
   if (present(popup_flags)) f = popup_flags
   if (present(str_id)) then
      id = ui_window_get_id(ctx%windows(ctx%current_window), str_id)
   else
      id = ui_window_get_id(ctx%windows(ctx%current_window), 'void_context')
   endif
   if (ui_is_mouse_released(ctx, mouse_button_from_popup_flags(f), id)) then
      if (.not. ui_is_window_hovered(ctx, ImGuiHoveredFlags_AnyWindow)) then
         if (ui_get_top_most_popup_modal(ctx) == 0_int32) opened = ui_open_popup_ex(ctx, id, f)
      endif
   endif
   is_open = ui_begin_popup_ex(ctx, id, POPUP_DEFAULT_FLAGS)
   endfunction ui_begin_popup_context_void

   ! queries

   function ui_is_popup_open(ctx, str_id, popup_flags) result(is_open)
   !< `IsPopupOpen(str_id, popup_flags)`: the popup of an identifier in the current window open at the current level
   !< (`AnyPopupId`: any popup, `str_id` ignored; `AnyPopupLevel`: with `AnyPopupId` only, at any level).
   type(ui_context), intent(inout)        :: ctx         !< Context.
   character(len=*), intent(in)           :: str_id      !< Identifier.
   integer(int32),   intent(in), optional :: popup_flags !< `ImGuiPopupFlags`.
   logical                                :: is_open     !< Open.
   integer(int32)                         :: f           !< Flags.
   integer(int32)                         :: id          !< Popup ID.

   f = 0_int32
   if (present(popup_flags)) f = popup_flags
   id = 0_int32
   if (iand(f, ImGuiPopupFlags_AnyPopupId) == 0_int32) id = ui_window_get_id(ctx%windows(ctx%current_window), str_id)
   is_open = ui_is_popup_open_id(ctx, id, f)
   endfunction ui_is_popup_open

   pure function ui_get_mouse_pos_on_opening_current_popup(ctx) result(p)
   !< `GetMousePosOnOpeningCurrentPopup()`.
   type(ui_context), intent(in) :: ctx  !< Context.
   real(c_float)                :: p(2) !< Position.

   if (ctx%n_begin_popups > 0_int32) then
      p = ctx%begin_popups(ctx%n_begin_popups)%open_mouse_pos
   else
      p = ctx%io%mouse_pos
   endif
   endfunction ui_get_mouse_pos_on_opening_current_popup

   ! default focus, scrolling to a rect

   subroutine ui_set_item_default_focus(ctx)
   !< `SetItemDefaultFocus()`: in an appearing window being focused, the last item as the focus its navigation starts
   !< from (instead of the first item), scrolled into view (centred) when clipped.
   type(ui_context), intent(inout) :: ctx      !< Context.
   integer(int32)                  :: w        !< Window.
   real(c_float)                   :: d(2)     !< Scroll's change.
   real(c_float)                   :: r(4)     !< The item's rect.

   w = ctx%current_window
   if (.not. ctx%windows(w)%appearing) return
   if (ctx%nav_window /= ctx%windows(w)%root_nav .or. (.not. ctx%nav_init_request .and. ctx%nav_init_result_id == 0_int32) &
       .or. ctx%nav_layer /= ctx%windows(w)%nav_layer_current) return
   ctx%nav_init_request = .false.
   call ui_nav_apply_item_to_init_result(ctx) ! NavApplyItemToResult (P23: with its focus scope and flags)
   call ui_nav_update_any_request_flag(ctx)
   associate(c => ctx%windows(w)%clip_rect, r => ctx%last_item_rect)
   if (r(1) >= c(1) .and. r(2) >= c(2) .and. r(3) <= c(3) .and. r(4) <= c(4)) return
   endassociate
   r = ctx%last_item_rect
   d = ui_scroll_to_rect_ex(ctx, w, r, 0_int32)
   endsubroutine ui_set_item_default_focus

   recursive function ui_scroll_to_rect_ex(ctx, w, item_rect, flags) result(delta)
   !< `ScrollToRectEx(window, item_rect, flags)`: scroll a window (and its parents, unless `NoScrollParent`) so that a
   !< rect is visible: by the least on the edges, or centred (`UI_SCROLL_*` flags; by default the edge, centred in y in
   !< an appearing window); the scroll's change.
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: w            !< Window.
   real(c_float),    intent(in)    :: item_rect(4) !< Rect.
   integer(int32),   intent(in)    :: flags        !< `UI_SCROLL_*` flags.
   real(c_float)                   :: delta(2)     !< Scroll's change.
   real(c_float)                   :: sr(4)        !< Scroll rect.
   real(c_float)                   :: ns(2)        !< Next scroll.
   real(c_float)                   :: r(4)         !< Rect for the parent.
   integer(int32)                  :: f            !< Flags.
   integer(int32)                  :: fin          !< Flags given.
   logical                         :: vis_x, vis_y !< Fully visible.
   logical                         :: can_x, can_y !< Can be fully visible.

   f = flags
   fin = flags
   associate(win => ctx%windows(w), st => ctx%style)
   sr = [win%inner_rect(1) - 1.0_c_float, win%inner_rect(2) - 1.0_c_float, win%inner_rect(3) + 1.0_c_float, &
         win%inner_rect(4) + 1.0_c_float]
   sr(1) = im_min(sr(1) + win%deco_inner_x1, sr(3))
   sr(2) = im_min(sr(2) + win%deco_inner_y1, sr(4))
   if (iand(f, SCROLL_MASK_X) == 0_int32 .and. win%scrollbar_x) f = ior(f, UI_SCROLL_KEEP_VISIBLE_EDGE_X)
   if (iand(f, SCROLL_MASK_Y) == 0_int32) then
      if (win%appearing) then
         f = ior(f, UI_SCROLL_ALWAYS_CENTER_Y)
      else
         f = ior(f, UI_SCROLL_KEEP_VISIBLE_EDGE_Y)
      endif
   endif
   vis_x = item_rect(1) >= sr(1) .and. item_rect(3) <= sr(3)
   vis_y = item_rect(2) >= sr(2) .and. item_rect(4) <= sr(4)
   can_x = (item_rect(3) - item_rect(1)) + st%item_spacing(1) * 2.0_c_float <= sr(3) - sr(1) .or. &
           win%auto_fit_frames_x > 0_int32 .or. iand(win%flags, ImGuiWindowFlags_AlwaysAutoResize) /= 0_int32
   can_y = (item_rect(4) - item_rect(2)) + st%item_spacing(2) * 2.0_c_float <= sr(4) - sr(2) .or. &
           win%auto_fit_frames_y > 0_int32 .or. iand(win%flags, ImGuiWindowFlags_AlwaysAutoResize) /= 0_int32
   endassociate
   if (iand(f, UI_SCROLL_KEEP_VISIBLE_EDGE_X) /= 0_int32 .and. .not. vis_x) then
      if (item_rect(1) < sr(1) .or. .not. can_x) then
         call set_scroll_from_pos(ctx%windows(w), 1_int32, item_rect(1) - ctx%style%item_spacing(1) - ctx%windows(w)%pos(1), &
                                  0.0_c_float)
      elseif (item_rect(3) >= sr(3)) then
         call set_scroll_from_pos(ctx%windows(w), 1_int32, item_rect(3) + ctx%style%item_spacing(1) - ctx%windows(w)%pos(1), &
                                  1.0_c_float)
      endif
   elseif ((iand(f, UI_SCROLL_KEEP_VISIBLE_CENTER_X) /= 0_int32 .and. .not. vis_x) .or. &
           iand(f, UI_SCROLL_ALWAYS_CENTER_X) /= 0_int32) then
      if (can_x) then
         call set_scroll_from_pos(ctx%windows(w), 1_int32, &
                                  im_trunc((item_rect(1) + item_rect(3)) * 0.5_c_float) - ctx%windows(w)%pos(1), 0.5_c_float)
      else
         call set_scroll_from_pos(ctx%windows(w), 1_int32, item_rect(1) - ctx%windows(w)%pos(1), 0.0_c_float)
      endif
   endif
   if (iand(f, UI_SCROLL_KEEP_VISIBLE_EDGE_Y) /= 0_int32 .and. .not. vis_y) then
      if (item_rect(2) < sr(2) .or. .not. can_y) then
         call set_scroll_from_pos(ctx%windows(w), 2_int32, item_rect(2) - ctx%style%item_spacing(2) - ctx%windows(w)%pos(2), &
                                  0.0_c_float)
      elseif (item_rect(4) >= sr(4)) then
         call set_scroll_from_pos(ctx%windows(w), 2_int32, item_rect(4) + ctx%style%item_spacing(2) - ctx%windows(w)%pos(2), &
                                  1.0_c_float)
      endif
   elseif ((iand(f, UI_SCROLL_KEEP_VISIBLE_CENTER_Y) /= 0_int32 .and. .not. vis_y) .or. &
           iand(f, UI_SCROLL_ALWAYS_CENTER_Y) /= 0_int32) then
      if (can_y) then
         call set_scroll_from_pos(ctx%windows(w), 2_int32, &
                                  im_trunc((item_rect(2) + item_rect(4)) * 0.5_c_float) - ctx%windows(w)%pos(2), 0.5_c_float)
      else
         call set_scroll_from_pos(ctx%windows(w), 2_int32, item_rect(2) - ctx%windows(w)%pos(2), 0.0_c_float)
      endif
   endif
   ns = ui_calc_next_scroll(ctx%windows(w))
   delta = ns - ctx%windows(w)%scroll
   if (iand(f, UI_SCROLL_NO_SCROLL_PARENT) == 0_int32 .and. &
       iand(ctx%windows(w)%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. ctx%windows(w)%parent > 0_int32) then
      if (iand(fin, ior(UI_SCROLL_ALWAYS_CENTER_X, UI_SCROLL_KEEP_VISIBLE_CENTER_X)) /= 0_int32) &
         fin = ior(iand(fin, not(SCROLL_MASK_X)), UI_SCROLL_KEEP_VISIBLE_EDGE_X)
      if (iand(fin, ior(UI_SCROLL_ALWAYS_CENTER_Y, UI_SCROLL_KEEP_VISIBLE_CENTER_Y)) /= 0_int32) &
         fin = ior(iand(fin, not(SCROLL_MASK_Y)), UI_SCROLL_KEEP_VISIBLE_EDGE_Y)
      r = [item_rect(1) - delta(1), item_rect(2) - delta(2), item_rect(3) - delta(1), item_rect(4) - delta(2)]
      delta = delta + ui_scroll_to_rect_ex(ctx, ctx%windows(w)%parent, r, fin)
   endif
   endfunction ui_scroll_to_rect_ex

   pure subroutine set_scroll_from_pos(win, axis, local, ratio)
   !< `SetScrollFromPosX/Y(window, local, center_ratio)`: a window's scroll target on an axis.
   type(ui_window), intent(inout) :: win   !< Window.
   integer(int32),  intent(in)    :: axis  !< Axis (1: x, 2: y).
   real(c_float),   intent(in)    :: local !< Position in the window's coordinates.
   real(c_float),   intent(in)    :: ratio !< Centre ratio (0 top/left, 0.5 centre, 1 bottom/right).

   if (axis == 1_int32) then
      win%scroll_target(1) = im_trunc(local - win%deco_outer_x1 - win%deco_inner_x1 + win%scroll(1))
   else
      win%scroll_target(2) = im_trunc(local - win%deco_outer_y1 - win%deco_inner_y1 + win%scroll(2))
   endif
   win%scroll_target_center_ratio(axis) = ratio
   win%scroll_target_edge_snap_dist(axis) = 0.0_c_float
   endsubroutine set_scroll_from_pos
endmodule figure_ui_popup
