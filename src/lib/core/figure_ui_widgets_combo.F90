!< figure_ui_widgets_combo, the core's combo boxes and list boxes.
module figure_ui_widgets_combo
!< figure_ui_widgets_combo, the core's combo boxes and list boxes.
!<
!< szaghi/figure#15 P19, Implementation B of the core, over figure_ui_popup, figure_ui_clipper and figure_ui_window:
!< Dear ImGui 1.93's imgui_widgets.cpp sections ComboBox and ListBox, laid out (`ItemSize`, `ItemAdd`), driven
!< (`ButtonBehavior`) and drawn as Dear ImGui does, its arithmetic in `real(c_float)` in the same order:
!<
!< - `ui_begin_combo` (`BeginCombo(label, preview_value, flags)`: the preview frame, the arrow button, the label; a
!<   click opens the popup `##ComboPopup` of the combo's ID, begun as the window `##Combo_%02d` of the combo depth:
!<   at least the combo's width, at most the height of 8 items (`ImGuiComboFlags` `HeightSmall`: 4, `HeightLarge`: 20,
!<   `HeightLargest`: no limit; a size or constraints set by `SetNextWindowSize*` kept), the window padding's x the
!<   frame padding's, placed below the combo (`PopupAlignLeft`: aligned to its right edge; else above, then to the
!<   other side, as `FindBestWindowPosForPopupEx`'s `ComboBox` policy); the flags `NoArrowButton`, `NoPreview`,
!<   `WidthFitPreview`), `ui_end_combo` (`EndCombo`);
!< - `ui_combo` (`Combo(label, current_item, items, items_count, popup_max_height_in_items)`, the items a Fortran array
!<   of strings, each trimmed of its trailing blanks), `ui_combo_zeros` (`Combo(label, current_item,
!<   items_separated_by_zeros, popup_max_height_in_items)`, the items separated by `char(0)`): the items submitted
!<   through a list clipper (figure_ui_clipper), selectables, the current one the default focus (`SetItemDefaultFocus`:
!<   scrolled into view when the popup appears);
!< - `ui_begin_list_box` (`BeginListBox(label, size)`: a framed child window, about 7.25 items high by default, its
!<   label to its right, in a group), `ui_end_list_box` (`EndListBox`), `ui_list_box` (`ListBox(label, current_item,
!<   items, items_count, height_in_items)`, the items a Fortran array of strings, clipped as Dear ImGui's).
!<
!< `current_item` is 0-based, as Dear ImGui's (-1: none). Not modelled: `BeginComboPreview`/`EndComboPreview` (a
!< custom preview), the combo's keyboard navigation (P23), logging.
use, intrinsic :: iso_c_binding, only : c_float, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiComboFlags_PopupAlignLeft, ImGuiComboFlags_HeightSmall, ImGuiComboFlags_HeightRegular, &
                                ImGuiComboFlags_HeightLarge, ImGuiComboFlags_NoArrowButton, ImGuiComboFlags_NoPreview,     &
                                ImGuiComboFlags_WidthFitPreview, ImGuiComboFlags_HeightMask_, ImGuiCol_FrameBg,           &
                                ImGuiCol_FrameBgHovered, ImGuiCol_Button, ImGuiCol_ButtonHovered, ImGuiCol_Text,          &
                                ImGuiDir_Down, ImGuiDir_Left, ImDrawFlags_RoundAll, ImDrawFlags_RoundLeft,                &
                                ImDrawFlags_RoundRight, ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_Popup,        &
                                ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoSavedSettings, &
                                ImGuiWindowFlags_NoMove, ImGuiItemFlags_MixedValue, ImGuiChildFlags_FrameStyle
use figure_ui_clipper
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_rect_filled
use figure_ui_hash, only : ui_hash_str
use figure_ui_layout, only : ui_calc_item_width, ui_get_frame_height, ui_get_text_line_height_with_spacing, &
                             ui_begin_group, ui_end_group, ui_align_text_to_frame_padding
use figure_ui_popup, only : ui_open_popup_ex, ui_end_popup, ui_set_item_default_focus
use figure_ui_render, only : ui_color_u32, ui_render_nav_cursor, ui_render_arrow, ui_render_frame_border, &
                             ui_render_text_clipped, ui_render_text
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_window, only : ui_begin, ui_begin_child_id, ui_end_child, ui_set_next_window_pos,                    &
                             ui_set_next_window_size_constraints, ui_find_best_window_pos_for_popup_ex,             &
                             ui_get_popup_allowed_extent_rect, ui_calc_window_next_auto_fit_size, UI_POPUP_POLICY_COMBO_BOX

implicit none
private
public :: ui_begin_combo, ui_end_combo, ui_combo, ui_combo_zeros, ui_combo_window_name
public :: ui_begin_list_box, ui_end_list_box, ui_list_box

character(len=*), parameter :: UNKNOWN_ITEM = '*Unknown item*' !< An item a getter has no text for.

contains
   ! combo boxes

   pure function calc_max_popup_height_from_item_count(ctx, items_count) result(h)
   !< `CalcMaxPopupHeightFromItemCount(items_count)`: the height of a popup of so many items (<= 0: FLT_MAX).
   type(ui_context), intent(in) :: ctx         !< Context.
   integer(int32),   intent(in) :: items_count !< Items.
   real(c_float)                :: h           !< Height [pixels].

   if (items_count <= 0_int32) then
      h = FLT_MAX
   else
      h = (ctx%font_size + ctx%style%item_spacing(2)) * real(items_count, c_float) - ctx%style%item_spacing(2) + &
          (ctx%style%window_padding(2) * 2.0_c_float)
   endif
   endfunction calc_max_popup_height_from_item_count

   pure function ui_combo_window_name(depth) result(name)
   !< The window of the combo popups at a depth, `##Combo_%02d`.
   integer(int32), intent(in) :: depth !< Combo depth.
   character(len=10)          :: name  !< Name.

   write(name, '(A,I2.2)') '##Combo_', depth
   endfunction ui_combo_window_name

   function ui_begin_combo(ctx, label, preview_value, flags) result(is_open)
   !< `BeginCombo(label, preview_value, flags)`: the combo box; true while its popup is open (then the items to
   !< submit and `ui_end_combo` to call).
   type(ui_context), intent(inout)        :: ctx           !< Context.
   character(len=*), intent(in)           :: label         !< Label (shown up to `##`, hashed whole).
   character(len=*), intent(in), optional :: preview_value !< Preview text (absent: none).
   integer(int32),   intent(in), optional :: flags         !< `ImGuiComboFlags`.
   logical                                :: is_open       !< The popup is begun.
   integer(int32)                         :: f             !< Flags.
   integer(int32)                         :: backup        !< The next window data's flags kept.
   integer(int32)                         :: w             !< Window.
   integer(int32)                         :: id            !< ID.
   integer(int32)                         :: n             !< Label shown.
   integer(int32)                         :: popup_id      !< Popup ID.
   integer(c_int32_t)                     :: col           !< Colour.
   real(c_float)                          :: arrow_size    !< Arrow button's size.
   real(c_float)                          :: ls(2)         !< Label size.
   real(c_float)                          :: preview_w     !< Preview's width.
   real(c_float)                          :: wd            !< Width.
   real(c_float)                          :: bb(4)         !< Frame rect.
   real(c_float)                          :: tb(4)         !< Total rect.
   real(c_float)                          :: value_x2      !< Preview's right edge.
   logical                                :: pressed       !< Pressed.
   logical                                :: hovered       !< Hovered.
   logical                                :: held          !< Held.
   logical                                :: popup_open    !< The popup is open.
   logical                                :: opened        !< Opened now.

   is_open = .false.
   f = 0_int32
   if (present(flags)) f = flags
   backup = ctx%nw_has
   ctx%nw_has = 0_int32
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   id = ui_window_get_id(ctx%windows(w), label)
   arrow_size = 0.0_c_float
   if (iand(f, ImGuiComboFlags_NoArrowButton) == 0_int32) arrow_size = ui_get_frame_height(ctx)
   n = ui_find_rendered_text_end(label)
   ls = ui_calc_text_size(ctx, label(1:n))
   preview_w = 0.0_c_float
   if (iand(f, ImGuiComboFlags_WidthFitPreview) /= 0_int32 .and. present(preview_value)) then
      tb(1:2) = ui_calc_text_size(ctx, preview_value)
      preview_w = tb(1)
   endif
   if (iand(f, ImGuiComboFlags_NoPreview) /= 0_int32) then
      wd = arrow_size
   elseif (iand(f, ImGuiComboFlags_WidthFitPreview) /= 0_int32) then
      wd = arrow_size + preview_w + ctx%style%frame_padding(1) * 2.0_c_float
   else
      wd = ui_calc_item_width(ctx)
   endif
   associate(cp => ctx%windows(w)%cursor_pos, st => ctx%style)
   bb = [cp(1), cp(2), cp(1) + wd, cp(2) + (ls(2) + st%frame_padding(2) * 2.0_c_float)]
   tb = bb
   if (ls(1) > 0.0_c_float) tb(3) = bb(3) + (st%item_inner_spacing(1) + ls(1))
   endassociate
   call ui_item_size(ctx, tb(3) - tb(1), tb(4) - tb(2), ctx%style%frame_padding(2))
   if (.not. ui_item_add(ctx, tb, id, nav_bb=bb)) return
   ! open on a click
   pressed = ui_button_behavior(ctx, bb, id, hovered, held)
   popup_id = ui_hash_str('##ComboPopup', id)
   popup_open = ui_is_popup_open_id(ctx, popup_id, 0_int32)
   if (pressed .and. .not. popup_open) then
      opened = ui_open_popup_ex(ctx, popup_id, 0_int32)
      popup_open = .true.
   endif
   ! the shape
   if (hovered) then
      col = ui_color_u32(ctx, ImGuiCol_FrameBgHovered)
   else
      col = ui_color_u32(ctx, ImGuiCol_FrameBg)
   endif
   value_x2 = im_max(bb(1), bb(3) - arrow_size)
   call ui_render_nav_cursor(ctx, bb, id)
   associate(dl => ctx%windows(ctx%windows(w)%dl_window)%draw_list)
   if (iand(f, ImGuiComboFlags_NoPreview) == 0_int32) &
      call ui_dl_add_rect_filled(dl, bb(1), bb(2), value_x2, bb(4), col, ctx%style%frame_rounding, &
                                 merge(ImDrawFlags_RoundAll, ImDrawFlags_RoundLeft, &
                                       iand(f, ImGuiComboFlags_NoArrowButton) /= 0_int32))
   if (iand(f, ImGuiComboFlags_NoArrowButton) == 0_int32) then
      if (popup_open .or. hovered) then
         col = ui_color_u32(ctx, ImGuiCol_ButtonHovered)
      else
         col = ui_color_u32(ctx, ImGuiCol_Button)
      endif
      call ui_dl_add_rect_filled(dl, value_x2, bb(2), bb(3), bb(4), col, ctx%style%frame_rounding, &
                                 merge(ImDrawFlags_RoundAll, ImDrawFlags_RoundRight, wd <= arrow_size))
   endif
   endassociate
   if (iand(f, ImGuiComboFlags_NoArrowButton) == 0_int32) then
      if (value_x2 + arrow_size - ctx%style%frame_padding(1) <= bb(3)) &
         call ui_render_arrow(ctx, value_x2 + ctx%style%frame_padding(2), bb(2) + ctx%style%frame_padding(2), &
                              ui_color_u32(ctx, ImGuiCol_Text), ImGuiDir_Down, 1.0_c_float)
   endif
   call ui_render_frame_border(ctx, bb(1), bb(2), bb(3), bb(4), ctx%style%frame_rounding)
   ! the preview and the label
   if (present(preview_value) .and. iand(f, ImGuiComboFlags_NoPreview) == 0_int32) &
      call ui_render_text_clipped(ctx, [bb(1) + ctx%style%frame_padding(1), bb(2) + ctx%style%frame_padding(2)], &
                                  [value_x2, bb(4)], preview_value)
   if (ls(1) > 0.0_c_float) call ui_render_text(ctx, bb(3) + ctx%style%item_inner_spacing(1), &
                                                bb(2) + ctx%style%frame_padding(2), label(1:n), .false.)
   if (.not. popup_open) return
   ctx%nw_has = backup
   is_open = begin_combo_popup(ctx, popup_id, bb, f)
   endfunction ui_begin_combo

   function begin_combo_popup(ctx, popup_id, bb, flags_in) result(is_open)
   !< `BeginComboPopup(popup_id, bb, flags)`: the combo's popup sized and placed, begun.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: popup_id   !< Popup ID.
   real(c_float),    intent(in)    :: bb(4)      !< Combo's frame.
   integer(int32),   intent(in)    :: flags_in   !< `ImGuiComboFlags`.
   logical                         :: is_open    !< Begun.
   integer(int32)                  :: f          !< Flags.
   integer(int32)                  :: n_items    !< Height in items (-1: none).
   integer(int32)                  :: pw         !< Popup window.
   real(c_float)                   :: wd         !< Combo's width.
   real(c_float)                   :: cmin(2)    !< Least size.
   real(c_float)                   :: cmax(2)    !< Largest size.
   real(c_float)                   :: expected(2) !< Popup's size expected.
   real(c_float)                   :: r_outer(4) !< Rect allowed.
   real(c_float)                   :: pos(2)     !< Position.
   real(c_float)                   :: kept       !< WindowPadding.x kept.
   character(len=10)               :: name       !< Window name.

   is_open = .false.
   f = flags_in
   if (.not. ui_is_popup_open_id(ctx, popup_id, 0_int32)) then
      ctx%nw_has = 0_int32
      return
   endif
   wd = bb(3) - bb(1)
   if (iand(ctx%nw_has, UI_NWD_HAS_SIZE_CONSTRAINT) /= 0_int32) then
      ctx%nw_size_constraint(1) = im_max(ctx%nw_size_constraint(1), wd)
   else
      if (iand(f, ImGuiComboFlags_HeightMask_) == 0_int32) f = ior(f, ImGuiComboFlags_HeightRegular)
      n_items = -1_int32
      if (iand(f, ImGuiComboFlags_HeightRegular) /= 0_int32) then
         n_items = 8_int32
      elseif (iand(f, ImGuiComboFlags_HeightSmall) /= 0_int32) then
         n_items = 4_int32
      elseif (iand(f, ImGuiComboFlags_HeightLarge) /= 0_int32) then
         n_items = 20_int32
      endif
      cmin = 0.0_c_float
      cmax = FLT_MAX
      if (iand(ctx%nw_has, UI_NWD_HAS_SIZE) == 0_int32 .or. ctx%nw_size(1) <= 0.0_c_float) cmin(1) = wd
      if (iand(ctx%nw_has, UI_NWD_HAS_SIZE) == 0_int32 .or. ctx%nw_size(2) <= 0.0_c_float) &
         cmax(2) = calc_max_popup_height_from_item_count(ctx, n_items)
      call ui_set_next_window_size_constraints(ctx, cmin(1), cmin(2), cmax(1), cmax(2))
   endif
   name = ui_combo_window_name(ctx%begin_combo_depth)
   ! placed by the size expected (once the window was seen)
   pw = ui_find_window_by_name(ctx, name)
   if (pw > 0_int32) then
      if (ctx%windows(pw)%was_active) then
         expected = ui_calc_window_next_auto_fit_size(ctx, pw)
         ctx%windows(pw)%auto_pos_last_direction = merge(ImGuiDir_Left, ImGuiDir_Down, &
                                                         iand(f, ImGuiComboFlags_PopupAlignLeft) /= 0_int32)
         r_outer = ui_get_popup_allowed_extent_rect(ctx)
         pos = ui_find_best_window_pos_for_popup_ex([bb(1), bb(4)], expected, ctx%windows(pw)%auto_pos_last_direction, &
                                                    r_outer, bb, UI_POPUP_POLICY_COMBO_BOX)
         call ui_set_next_window_pos(ctx, pos(1), pos(2))
      endif
   endif
   kept = ctx%style%window_padding(1)
   ctx%style%window_padding(1) = ctx%style%frame_padding(1) ! horizontally aligned with the framed text
   is_open = ui_begin(ctx, name, ior(ior(ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_Popup), &
                                         ior(ImGuiWindowFlags_NoTitleBar, ImGuiWindowFlags_NoResize)), &
                                     ior(ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoMove)))
   ctx%style%window_padding(1) = kept
   if (.not. is_open) then
      call ui_end_popup(ctx)
      return
   endif
   ctx%begin_combo_depth = ctx%begin_combo_depth + 1_int32
   endfunction begin_combo_popup

   subroutine ui_end_combo(ctx)
   !< `EndCombo()`: end the combo's popup.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%begin_combo_depth = ctx%begin_combo_depth - 1_int32
   call ui_end_popup(ctx)
   endsubroutine ui_end_combo

   function ui_combo(ctx, label, current_item, items, popup_max_height_in_items) result(changed)
   !< `Combo(label, &current_item, items, items_count, popup_max_height_in_items)`: a combo of an array of strings
   !< (each trimmed); true when an item is picked (`current_item` set, 0-based).
   type(ui_context), intent(inout)        :: ctx                       !< Context.
   character(len=*), intent(in)           :: label                     !< Label.
   integer(int32),   intent(inout)        :: current_item              !< Current item (0-based, -1: none).
   character(len=*), intent(in)           :: items(:)                  !< Items.
   integer(int32),   intent(in), optional :: popup_max_height_in_items !< Popup's height in items (-1: default).
   logical                                :: changed                   !< An item picked.
   type(ui_list_clipper)                  :: clip                      !< Clipper.
   integer(int32)                         :: count                     !< Items.
   integer(int32)                         :: i                         !< Item.
   integer(int32)                         :: n                         !< Item's length.
   logical                                :: opened                    !< The popup is begun.

   changed = .false.
   count = size(items, kind=int32)
   call combo_constraints(ctx, popup_max_height_in_items)
   if (iand(ior(ctx%next_item_flags_set, ctx%current_item_flags), ImGuiItemFlags_MixedValue) /= 0_int32) then
      opened = ui_begin_combo(ctx, label, '', 0_int32)
   elseif (current_item >= 0_int32 .and. current_item < count) then
      n = len_trim(items(current_item + 1_int32), kind=int32)
      opened = ui_begin_combo(ctx, label, items(current_item + 1_int32)(1:n), 0_int32)
   else
      opened = ui_begin_combo(ctx, label, flags=0_int32)
   endif
   if (.not. opened) return
   call ui_clipper_begin(clip, ctx, count)
   call ui_clipper_include_item(clip, current_item)
   do while (ui_clipper_step(clip, ctx))
      do i = clip%display_start, clip%display_end - 1_int32
         n = len_trim(items(i + 1_int32), kind=int32)
         call combo_item(ctx, i, items(i + 1_int32)(1:n), current_item, changed)
      enddo
   enddo
   call ui_end_combo(ctx)
   if (changed) call ui_mark_item_edited(ctx, ctx%last_item_id)
   endfunction ui_combo

   function ui_combo_zeros(ctx, label, current_item, items_separated_by_zeros, popup_max_height_in_items) result(changed)
   !< `Combo(label, &current_item, items_separated_by_zeros, popup_max_height_in_items)`: a combo of the items of a
   !< string separated by `char(0)` (ended by two, or by the string's end).
   type(ui_context), intent(inout)        :: ctx                       !< Context.
   character(len=*), intent(in)           :: label                     !< Label.
   integer(int32),   intent(inout)        :: current_item              !< Current item (0-based, -1: none).
   character(len=*), intent(in)           :: items_separated_by_zeros  !< Items.
   integer(int32),   intent(in), optional :: popup_max_height_in_items !< Popup's height in items (-1: default).
   logical                                :: changed                   !< An item picked.
   type(ui_list_clipper)                  :: clip                      !< Clipper.
   integer(int32)                         :: count                     !< Items.
   integer(int32)                         :: i                         !< Item.
   integer(int32)                         :: s, e                      !< Item's bounds.
   logical                                :: opened                    !< The popup is begun.

   changed = .false.
   count = 0_int32
   s = 1_int32
   do while (s <= len(items_separated_by_zeros, kind=int32))
      if (items_separated_by_zeros(s:s) == char(0)) exit
      s = s + zlen(items_separated_by_zeros, s) + 1_int32
      count = count + 1_int32
   enddo
   call combo_constraints(ctx, popup_max_height_in_items)
   if (iand(ior(ctx%next_item_flags_set, ctx%current_item_flags), ImGuiItemFlags_MixedValue) /= 0_int32) then
      opened = ui_begin_combo(ctx, label, '', 0_int32)
   elseif (current_item >= 0_int32 .and. current_item < count) then
      call zero_item_bounds(items_separated_by_zeros, current_item, s, e)
      opened = ui_begin_combo(ctx, label, items_separated_by_zeros(s:e), 0_int32)
   else
      opened = ui_begin_combo(ctx, label, flags=0_int32)
   endif
   if (.not. opened) return
   call ui_clipper_begin(clip, ctx, count)
   call ui_clipper_include_item(clip, current_item)
   do while (ui_clipper_step(clip, ctx))
      do i = clip%display_start, clip%display_end - 1_int32
         call zero_item_bounds(items_separated_by_zeros, i, s, e)
         if (e < s - 1_int32) then
            call combo_item(ctx, i, UNKNOWN_ITEM, current_item, changed)
         else
            call combo_item(ctx, i, items_separated_by_zeros(s:e), current_item, changed)
         endif
      enddo
   enddo
   call ui_end_combo(ctx)
   if (changed) call ui_mark_item_edited(ctx, ctx%last_item_id)
   endfunction ui_combo_zeros

   pure function zlen(s, p) result(n)
   !< The length of the item of a zero-separated string starting at `p` (up to its `char(0)` or the end).
   character(len=*), intent(in) :: s !< String.
   integer(int32),   intent(in) :: p !< Start.
   integer(int32)               :: n !< Length.

   n = 0_int32
   do while (p + n <= len(s, kind=int32))
      if (s(p + n:p + n) == char(0)) exit
      n = n + 1_int32
   enddo
   endfunction zlen

   pure subroutine zero_item_bounds(zeros, i, s, e)
   !< The bounds of item `i` (0-based) of a zero-separated string (`e < s - 1`: no such item).
   character(len=*), intent(in)  :: zeros !< Items.
   integer(int32),   intent(in)  :: i     !< Item.
   integer(int32),   intent(out) :: s     !< First byte.
   integer(int32),   intent(out) :: e     !< Last byte.
   integer(int32)                :: k     !< Counter.

   s = 1_int32
   e = -1_int32
   k = 0_int32
   do while (s <= len(zeros, kind=int32))
      if (zeros(s:s) == char(0)) exit
      if (k == i) then
         e = s + zlen(zeros, s) - 1_int32
         return
      endif
      s = s + zlen(zeros, s) + 1_int32
      k = k + 1_int32
   enddo
   s = 1_int32
   endsubroutine zero_item_bounds

   subroutine combo_constraints(ctx, popup_max_height_in_items)
   !< The old `Combo` API's popup height in items, as size constraints (unless constraints are set).
   type(ui_context), intent(inout)        :: ctx                       !< Context.
   integer(int32),   intent(in), optional :: popup_max_height_in_items !< Popup's height in items (-1: default).
   integer(int32)                         :: h                         !< Height in items.

   h = -1_int32
   if (present(popup_max_height_in_items)) h = popup_max_height_in_items
   if (h /= -1_int32 .and. iand(ctx%nw_has, UI_NWD_HAS_SIZE_CONSTRAINT) == 0_int32) &
      call ui_set_next_window_size_constraints(ctx, 0.0_c_float, 0.0_c_float, FLT_MAX, &
                                               calc_max_popup_height_from_item_count(ctx, h))
   endsubroutine combo_constraints

   subroutine combo_item(ctx, i, text, current_item, changed)
   !< An item of the old `Combo` API: a selectable under `PushID(i)`, the current one the default focus.
   type(ui_context), intent(inout) :: ctx          !< Context.
   integer(int32),   intent(in)    :: i            !< Item (0-based).
   character(len=*), intent(in)    :: text         !< Its text.
   integer(int32),   intent(inout) :: current_item !< Current item.
   logical,          intent(inout) :: changed      !< An item picked.
   logical                         :: sel          !< The item is the current one.

   call ui_push_id_int(ctx, i)
   sel = i == current_item
   if (ui_selectable(ctx, text, sel)) then
      if (current_item /= i) then
         changed = .true.
         current_item = i
      endif
   endif
   if (sel) call ui_set_item_default_focus(ctx)
   call ui_pop_id(ctx)
   endsubroutine combo_item

   ! list boxes

   function ui_begin_list_box(ctx, label, size_x, size_y) result(is_open)
   !< `BeginListBox(label, size)`: a framed child window (size 0: the item width, about 7.25 items high; < 0: the
   !< available less it), its label to its right; true when visible (then `ui_end_list_box` to call).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(c_float),    intent(in), optional :: size_x  !< Width.
   real(c_float),    intent(in), optional :: size_y  !< Height.
   logical                                :: is_open !< Visible.
   integer(int32)                         :: w       !< Window.
   integer(int32)                         :: id      !< ID.
   integer(int32)                         :: n       !< Label shown.
   real(c_float)                          :: sa(2)   !< Size asked.
   real(c_float)                          :: ls(2)   !< Label size.
   real(c_float)                          :: sz(2)   !< Size.
   real(c_float)                          :: fb(4)   !< Frame rect.
   real(c_float)                          :: bb(4)   !< Total rect.
   real(c_float)                          :: lp(2)   !< Label position.
   logical                                :: vis     !< ItemAdd's result.

   is_open = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sa = 0.0_c_float
   if (present(size_x)) sa(1) = size_x
   if (present(size_y)) sa(2) = size_y
   id = ui_window_get_id(ctx%windows(w), label)
   n = ui_find_rendered_text_end(label)
   ls = ui_calc_text_size(ctx, label(1:n))
   sz = im_trunc(ui_calc_item_size(ctx, sa(1), sa(2), ui_calc_item_width(ctx), &
                                   ui_get_text_line_height_with_spacing(ctx) * 7.25_c_float + &
                                   ctx%style%frame_padding(2) * 2.0_c_float))
   associate(cp => ctx%windows(w)%cursor_pos)
   fb = [cp(1), cp(2), cp(1) + sz(1), cp(2) + im_max(sz(2), ls(2))]
   endassociate
   bb = fb
   if (ls(1) > 0.0_c_float) bb(3) = fb(3) + (ctx%style%item_inner_spacing(1) + ls(1))
   ctx%next_item_has = 0_int32
   ctx%next_item_flags_set = 0_int32
   if (.not. rect_overlaps(ctx%windows(w)%clip_rect, bb)) then
      call ui_item_size(ctx, bb(3) - bb(1), bb(4) - bb(2), ctx%style%frame_padding(2))
      vis = ui_item_add(ctx, bb, 0_int32, nav_bb=fb)
      ctx%nw_has = 0_int32
      return
   endif
   call ui_begin_group(ctx)
   if (ls(1) > 0.0_c_float) then
      lp = [fb(3) + ctx%style%item_inner_spacing(1), fb(2) + ctx%style%frame_padding(2)]
      call ui_render_text(ctx, lp(1), lp(2), label(1:n), .false.)
      ctx%windows(w)%cursor_max_pos(1) = im_max(ctx%windows(w)%cursor_max_pos(1), lp(1) + ls(1))
      ctx%windows(w)%cursor_max_pos(2) = im_max(ctx%windows(w)%cursor_max_pos(2), lp(2) + ls(2))
      call ui_align_text_to_frame_padding(ctx)
   endif
   is_open = ui_begin_child_id(ctx, id, fb(3) - fb(1), fb(4) - fb(2), ImGuiChildFlags_FrameStyle)
   is_open = .true.
   endfunction ui_begin_list_box

   subroutine ui_end_list_box(ctx)
   !< `EndListBox()`: end the list box's child window and its group.
   type(ui_context), intent(inout) :: ctx !< Context.

   call ui_end_child(ctx)
   call ui_end_group(ctx)
   endsubroutine ui_end_list_box

   function ui_list_box(ctx, label, current_item, items, height_in_items) result(changed)
   !< `ListBox(label, &current_item, items, items_count, height_in_items)`: a list box of an array of strings (each
   !< trimmed), `height_in_items` high (+ a quarter; default -1: up to 7); true when an item is picked.
   type(ui_context), intent(inout)        :: ctx             !< Context.
   character(len=*), intent(in)           :: label           !< Label.
   integer(int32),   intent(inout)        :: current_item    !< Current item (0-based, -1: none).
   character(len=*), intent(in)           :: items(:)        !< Items.
   integer(int32),   intent(in), optional :: height_in_items !< Height in items (-1: up to 7).
   logical                                :: changed         !< An item picked.
   type(ui_list_clipper)                  :: clip            !< Clipper.
   integer(int32)                         :: h               !< Height in items.
   integer(int32)                         :: count           !< Items.
   integer(int32)                         :: i               !< Item.
   real(c_float)                          :: hf              !< Height in items, fractional.
   real(c_float)                          :: sy              !< Height [pixels].
   logical                                :: sel             !< The item is the current one.

   changed = .false.
   count = size(items, kind=int32)
   h = -1_int32
   if (present(height_in_items)) h = height_in_items
   if (h < 0_int32) h = min(count, 7_int32)
   hf = real(h, c_float) + 0.25_c_float
   sy = im_trunc(ui_get_text_line_height_with_spacing(ctx) * hf + ctx%style%frame_padding(2) * 2.0_c_float)
   if (.not. ui_begin_list_box(ctx, label, 0.0_c_float, sy)) return
   call ui_clipper_begin(clip, ctx, count, ui_get_text_line_height_with_spacing(ctx))
   call ui_clipper_include_item(clip, current_item)
   do while (ui_clipper_step(clip, ctx))
      do i = clip%display_start, clip%display_end - 1_int32
         call ui_push_id_int(ctx, i)
         sel = i == current_item
         if (ui_selectable(ctx, items(i + 1_int32)(1:len_trim(items(i + 1_int32))), sel)) then
            current_item = i
            changed = .true.
         endif
         if (sel) call ui_set_item_default_focus(ctx)
         call ui_pop_id(ctx)
      enddo
   enddo
   call ui_end_list_box(ctx)
   if (changed) call ui_mark_item_edited(ctx, ctx%last_item_id)
   endfunction ui_list_box
endmodule figure_ui_widgets_combo
