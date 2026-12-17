!< figure_ui_widgets_basic, the core's basic widgets: check boxes, radio buttons, selectables, trees, headers, images.
module figure_ui_widgets_basic
!< figure_ui_widgets_basic, the core's basic widgets: check boxes, radio buttons, selectables, trees, headers, images.
!<
!< szaghi/figure#15 P19, Implementation B of the core, over figure_ui_layout and figure_ui_render: Dear ImGui 1.93's
!< imgui_widgets.cpp widgets of the first half of FIGURE's public `ig_*` API, laid out (`ItemSize`, `ItemAdd`), driven
!< (`ButtonBehavior`) and drawn as Dear ImGui does, its arithmetic in `real(c_float)` in the same order:
!<
!< - `ui_checkbox` (`Checkbox`), `ui_checkbox_flags` (`CheckboxFlags`, `int32` and `int64` flags: a mixed state drawn
!<   when some of the bits are set);
!< - `ui_radio_button` (`RadioButton(label, active)` and `RadioButton(label, &v, v_button)`);
!< - `ui_selectable` (`Selectable(label, selected, flags, size)`), `ui_selectable_toggle` (the `bool*` form): the
!<   `ImGuiSelectableFlags` `SpanAllColumns` (the parent's work rect: the window's outside tables), `AllowDoubleClick`,
!<   `Disabled`, `AllowOverlap`, `Highlight`, `NoHoldingActiveID`, `SelectOnClick`, `SelectOnRelease`,
!<   `SpanAvailWidth`, `SetNavIdOnHover`, `NoPadWithHalfSpacing`, `NoSetKeyOwner`;
!< - trees: `ui_tree_node` (`TreeNode(label)`), `ui_tree_node_ex` (`TreeNodeEx(label, flags)`, `TreeNodeEx(str_id,
!<   flags, "%s", label)`), `ui_tree_node_behavior` (`TreeNodeBehavior`) with the `ImGuiTreeNodeFlags` `Selected`,
!<   `Framed`, `AllowOverlap`, `NoTreePushOnOpen`, `DefaultOpen`, `OpenOnDoubleClick`, `OpenOnArrow`, `Leaf`, `Bullet`,
!<   `FramePadding`, `SpanAvailWidth`, `SpanFullWidth`, `SpanLabelWidth`, `NoNavFocus`, `ClipLabelForTrailingButton`,
!<   `UpsideDownArrow`; `ui_tree_push`, `ui_tree_push_override_id`, `ui_tree_pop` (`TreePush`, `TreePushOverrideID`,
!<   `TreePop`: indentation and the ID stack), `ui_get_tree_node_to_label_spacing`; the open states kept in the
!<   window's storage (`ui_tree_node_get_open`, `ui_tree_node_set_open`: `TreeNodeGetOpen`, `TreeNodeSetOpen`),
!<   `ui_set_next_item_open` (`SetNextItemOpen`, conditions `Always`, `Once`, `FirstUseEver`, `Appearing`),
!<   `ui_set_next_item_storage_id` (`SetNextItemStorageID`);
!< - `ui_collapsing_header` (`CollapsingHeader(label, flags)`), `ui_collapsing_header_close` (with its close button:
!<   `CollapsingHeader(label, p_visible, flags)`), `ui_close_button` (`CloseButton`);
!< - `ui_progress_bar` (`ProgressBar`: a fraction, its percentage or an overlay text; a negative fraction animates an
!<   indeterminate bar), `ui_image` (`Image`, `ImageWithBg`), `ui_image_button` (`ImageButton`, `ImageButtonEx`), a
!<   texture referenced as `ImTextureRef` (its data, or null and its id);
!< - `ui_color_button` (`ColorButton`) with the `ImGuiColorEditFlags` `NoAlpha`, `AlphaOpaque`, `AlphaNoBg`,
!<   `AlphaPreviewHalf`, `InputHSV`, `NoBorder` (the alpha checkerboard, the mixed value, the swatch not dimmed in a
!<   disabled block); `ui_color_convert_hsv_to_rgb` (`ColorConvertHSVtoRGB`).
!<
!< `Bullet` is figure_ui_widgets'; the item flags, `BeginDisabled`/`EndDisabled` and the last item's queries are
!< figure_ui_context's. P21: a selectable or a tree node given selection data inside a multi-selection
!< (figure_ui_multiselect_item's header and footer: its requests, its shown state, its focus rectangle always drawn; a
!< tree node then opens by its arrow or a double click only), a tree node spanning a table's columns
!< (`ImGuiTreeNodeFlags_SpanAllColumns`: the row's width, drawn into the table's background channel as a selectable
!< spanning them, figure_ui_table_core). Not modelled: keyboard and gamepad navigation (a tree node opened by the arrow
!< keys, `NavLeftJumpsToParent`, `SelectOnNav`), `LabelSpanAllColumns`, the tree lines (`ImGuiTreeNodeFlags_DrawLines*`,
!< `Style.TreeLinesFlags`: FIGURE's style draws none), drag and drop (a tree node opened by a payload held over it, a
!< colour button as a drag source), the
!< colour button's tooltip (P22), logging; a `Selectable` pressed in a popup closes it (`CloseCurrentPopup`). All act
!< on the context's current window and return at once when it skips its items.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t, c_long_long, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64
use, intrinsic :: ieee_arithmetic, only : ieee_is_nan
use figure_cimgui_enums, only : ImGuiWindowFlags_Popup, ImGuiSelectableFlags_NoAutoClosePopups, ImGuiItemFlags_AutoClosePopups
use figure_cimgui_enums, only : ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCol_Border, ImGuiCol_BorderShadow,        &
                                ImGuiCol_FrameBg, ImGuiCol_FrameBgHovered, ImGuiCol_FrameBgActive, ImGuiCol_CheckMark, &
                                ImGuiCol_CheckboxSelectedBg, ImGuiCol_Button, ImGuiCol_ButtonHovered,                 &
                                ImGuiCol_ButtonActive, ImGuiCol_Header, ImGuiCol_HeaderHovered, ImGuiCol_HeaderActive, &
                                ImGuiCol_PlotHistogram, ImGuiDir_Right, ImGuiDir_Down, ImGuiDir_Up, ImGuiCond_Always,  &
                                ImDrawFlags_RoundLeft, ImDrawFlags_RoundRight, ImGuiItemFlags_MixedValue,             &
                                ImGuiItemFlags_Disabled, ImGuiSelectableFlags_SpanAllColumns,                         &
                                ImGuiSelectableFlags_AllowDoubleClick, ImGuiSelectableFlags_Disabled,                 &
                                ImGuiSelectableFlags_AllowOverlap, ImGuiSelectableFlags_Highlight,                    &
                                ImGuiTreeNodeFlags_Selected, ImGuiTreeNodeFlags_Framed, ImGuiTreeNodeFlags_AllowOverlap, &
                                ImGuiTreeNodeFlags_NoTreePushOnOpen, ImGuiTreeNodeFlags_DefaultOpen,                  &
                                ImGuiTreeNodeFlags_OpenOnDoubleClick, ImGuiTreeNodeFlags_OpenOnArrow,                 &
                                ImGuiTreeNodeFlags_Leaf, ImGuiTreeNodeFlags_Bullet, ImGuiTreeNodeFlags_FramePadding,  &
                                ImGuiTreeNodeFlags_SpanAvailWidth, ImGuiTreeNodeFlags_SpanFullWidth,                  &
                                ImGuiTreeNodeFlags_SpanLabelWidth, ImGuiTreeNodeFlags_SpanAllColumns,                 &
                                ImGuiTreeNodeFlags_CollapsingHeader, ImGuiColorEditFlags_NoAlpha,                     &
                                ImGuiColorEditFlags_AlphaOpaque, ImGuiColorEditFlags_AlphaNoBg,                       &
                                ImGuiColorEditFlags_AlphaPreviewHalf, ImGuiColorEditFlags_InputHSV,                   &
                                ImGuiColorEditFlags_NoBorder
use figure_cimgui_core_enums, only : ImGuiButtonFlags_PressedOnClick, ImGuiButtonFlags_PressedOnClickRelease,          &
                                     ImGuiButtonFlags_PressedOnRelease, ImGuiButtonFlags_PressedOnDoubleClick,         &
                                     ImGuiButtonFlags_PressedOnDragDropHold, ImGuiButtonFlags_NoKeyModsAllowed,        &
                                     ImGuiButtonFlags_NoHoldingActiveId, ImGuiButtonFlags_NoNavFocus,                  &
                                     ImGuiButtonFlags_NoSetKeyOwner, ImGuiItemFlags_AllowOverlap
use figure_cimgui_enums, only : ImGuiButtonFlags_AllowOverlap
use figure_cimgui_enums, only : ImGuiColorEditFlags_NoDragDrop, ImGuiColorEditFlags_NoTooltip, ImGuiColorEditFlags_InputRGB, &
                                ImGuiColorEditFlags_InputMask_, ImGuiColorEditFlags_AlphaMask_, ImGuiCond_Once,         &
                                ImGuiHoveredFlags_ForTooltip
use figure_ui_dragdrop, only : ui_begin_drag_drop_source, ui_set_drag_drop_payload, ui_end_drag_drop_source
use figure_ui_window, only : ui_begin_tooltip_ex, ui_end_tooltip, UI_TOOLTIP_OVERRIDE_PREVIOUS
use figure_ui_widgets, only : ui_separator
use figure_plot_format, only : plot_format, fmt_parse, fmt_real
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_rect, ui_dl_add_rect_filled, ui_dl_add_line, ui_dl_add_circle, &
                               ui_dl_add_circle_filled, ui_dl_calc_circle_auto_segment_count, ui_dl_add_image, &
                               ui_dl_add_image_rounded
use figure_ui_hash, only : ui_hash_str
use figure_ui_idstack, only : ids_push_override, ids_pop
use figure_ui_layout, only : ui_get_frame_height, ui_calc_item_width, ui_indent, ui_unindent, ui_same_line, ui_text_item, &
                             UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT
use figure_ui_render, only : ui_color_u32, ui_color_vec_u32, ui_color_convert_u32, ui_render_frame, &
                             ui_render_frame_border, ui_render_nav_cursor, ui_render_text, ui_render_text_clipped, &
                             ui_render_check_mark, ui_render_arrow, ui_render_bullet, ui_render_rect_filled_in_range_h, &
                             ui_render_color_rect_with_alpha_checkerboard, UI_NAV_CURSOR_COMPACT, UI_NAV_CURSOR_ALWAYS_DRAW
use figure_ui_storage, only : storage_get_int, storage_set_int
use figure_ui_table_core, only : ui_table_push_background_channel, ui_table_pop_background_channel
use figure_ui_multiselect_item, only : ui_is_multi_select_item, ui_box_select_unclipped, ui_multi_select_item_header, &
                                       ui_multi_select_item_footer
use figure_cimgui_enums, only : ImGuiDir_Left, ImGuiSelectableFlags_SelectOnNav, ImGuiMod_Ctrl

implicit none
private
public :: ui_checkbox, ui_checkbox_flags, ui_radio_button, ui_selectable, ui_selectable_toggle
public :: ui_tree_node, ui_tree_node_ex, ui_tree_node_behavior, ui_tree_push, ui_tree_push_override_id, ui_tree_pop
public :: ui_get_tree_node_to_label_spacing, ui_tree_node_get_open, ui_tree_node_set_open
public :: ui_set_next_item_open, ui_set_next_item_storage_id
public :: ui_collapsing_header, ui_collapsing_header_close, ui_close_button
public :: ui_progress_bar, ui_image, ui_image_button, ui_color_button, ui_color_convert_hsv_to_rgb, ui_color_tooltip
public :: UI_SELECTABLE_NO_HOLDING_ACTIVE_ID, UI_SELECTABLE_SELECT_ON_CLICK, UI_SELECTABLE_SELECT_ON_RELEASE
public :: UI_SELECTABLE_SPAN_AVAIL_WIDTH, UI_SELECTABLE_SET_NAV_ID_ON_HOVER, UI_SELECTABLE_NO_PAD_WITH_HALF_SPACING
public :: UI_SELECTABLE_NO_SET_KEY_OWNER, UI_TREE_NODE_NO_NAV_FOCUS, UI_TREE_NODE_CLIP_LABEL_FOR_TRAILING_BUTTON
public :: UI_TREE_NODE_UPSIDE_DOWN_ARROW

! imgui_internal.h's flags (not in the public enumerations)
integer(int32), parameter :: UI_SELECTABLE_NO_HOLDING_ACTIVE_ID = 1048576_int32      !< ImGuiSelectableFlags_NoHoldingActiveID.
integer(int32), parameter :: UI_SELECTABLE_SELECT_ON_CLICK = 4194304_int32           !< ImGuiSelectableFlags_SelectOnClick.
integer(int32), parameter :: UI_SELECTABLE_SELECT_ON_RELEASE = 8388608_int32         !< ImGuiSelectableFlags_SelectOnRelease.
integer(int32), parameter :: UI_SELECTABLE_SPAN_AVAIL_WIDTH = 16777216_int32         !< ImGuiSelectableFlags_SpanAvailWidth.
integer(int32), parameter :: UI_SELECTABLE_SET_NAV_ID_ON_HOVER = 33554432_int32      !< ImGuiSelectableFlags_SetNavIdOnHover.
integer(int32), parameter :: UI_SELECTABLE_NO_PAD_WITH_HALF_SPACING = 67108864_int32 !< ...NoPadWithHalfSpacing.
integer(int32), parameter :: UI_SELECTABLE_NO_SET_KEY_OWNER = 134217728_int32        !< ImGuiSelectableFlags_NoSetKeyOwner.
integer(int32), parameter :: UI_TREE_NODE_NO_NAV_FOCUS = 134217728_int32             !< ImGuiTreeNodeFlags_NoNavFocus.
integer(int32), parameter :: UI_TREE_NODE_CLIP_LABEL_FOR_TRAILING_BUTTON = 268435456_int32 !< ...ClipLabelForTrailingButton.
integer(int32), parameter :: UI_TREE_NODE_UPSIDE_DOWN_ARROW = 536870912_int32        !< ImGuiTreeNodeFlags_UpsideDownArrow.
integer(int32), parameter :: TREE_OPEN_ON_MASK = int(ior(ImGuiTreeNodeFlags_OpenOnDoubleClick, &
                                                         ImGuiTreeNodeFlags_OpenOnArrow), int32) !< ...OpenOnMask_.
integer(int32), parameter :: TREE_SPAN_MASK = int(ior(ior(ior(ior(ImGuiTreeNodeFlags_Framed, &
                                                  ImGuiTreeNodeFlags_SpanAvailWidth), ImGuiTreeNodeFlags_SpanFullWidth), &
                                                  ImGuiTreeNodeFlags_SpanLabelWidth), ImGuiTreeNodeFlags_SpanAllColumns), &
                                              int32) !< The flags that keep a tree node's interaction rect its frame's.

interface ui_checkbox_flags
   !< `CheckboxFlags(label, flags, flags_value)`: a check box of some bits of the flags.
   module procedure checkbox_flags_i32, checkbox_flags_i64
endinterface ui_checkbox_flags

interface ui_radio_button
   !< `RadioButton(label, active)` and `RadioButton(label, &v, v_button)`.
   module procedure radio_button_bool, radio_button_int
endinterface ui_radio_button

interface ui_tree_node_ex
   !< `TreeNodeEx(label, flags)` and `TreeNodeEx(str_id, flags, "%s", label)`.
   module procedure tree_node_ex_label, tree_node_ex_id
endinterface ui_tree_node_ex

interface
   pure function c_fmodf(x, y) result(r) bind(C, name='fmodf')
   !< C's `fmodf` (`ImFmod`).
   import :: c_float
   implicit none
   real(c_float), value :: x !< Dividend.
   real(c_float), value :: y !< Divisor.
   real(c_float)        :: r !< Remainder.
   endfunction c_fmodf
endinterface

contains
   ! check boxes and radio buttons

   function ui_checkbox(ctx, label, v) result(pressed)
   !< `Checkbox(label, v)`: a framed square, checked when `v`, its label after it; a click toggles `v`.
   type(ui_context), intent(inout) :: ctx     !< Context.
   character(len=*), intent(in)    :: label   !< Label (shown up to `##`, hashed whole).
   logical,          intent(inout) :: v       !< Value.
   logical                         :: pressed !< Toggled this frame.
   real(c_float)                   :: ls(2)   !< Label size.
   real(c_float)                   :: pos(2)  !< Position.
   real(c_float)                   :: sq      !< Square's side.
   real(c_float)                   :: tb(4)   !< Whole item.
   real(c_float)                   :: cb(4)   !< Square.
   real(c_float)                   :: lx      !< Label's extra width.
   real(c_float)                   :: pad     !< Mark's padding.
   integer(c_int32_t)              :: bg      !< Square's colour.
   integer(c_int32_t)              :: ck      !< Mark's colour.
   integer(int32)                  :: w       !< Window.
   integer(int32)                  :: id      !< ID.
   integer(int32)                  :: n       !< Label shown.
   integer(int32)                  :: lw      !< Window drawn into.
   logical                         :: checked !< Value after the click.
   logical                         :: mixed   !< Mixed value.
   logical                         :: hovered !< Hovered.
   logical                         :: held    !< Held.

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   id = ui_window_get_id(ctx%windows(w), label)
   n = ui_find_rendered_text_end(label)
   ls = ui_calc_text_size(ctx, label(1:n))
   sq = ui_get_frame_height(ctx)
   pos = ctx%windows(w)%cursor_pos
   lx = 0.0_c_float
   if (ls(1) > 0.0_c_float) lx = ctx%style%item_inner_spacing(1) + ls(1)
   tb = [pos(1), pos(2), pos(1) + (sq + lx), pos(2) + (ls(2) + ctx%style%frame_padding(2) * 2.0_c_float)]
   call ui_item_size(ctx, tb(3) - tb(1), tb(4) - tb(2), ctx%style%frame_padding(2))
   if (.not. ui_item_add(ctx, tb, id)) then
      if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, label, & ! G3 H8
         ior(ior(ctx%last_item_status, UI_ISF_CHECKABLE), merge(UI_ISF_CHECKED, 0_int32, v)))
      return
   endif
   checked = v
   pressed = ui_button_behavior(ctx, tb, id, hovered, held)
   if (pressed) checked = .not. checked
   if (v .neqv. checked) then
      v = checked
      pressed = .true.
      call ui_mark_item_edited(ctx, id)
   endif
   cb = [pos(1), pos(2), pos(1) + sq, pos(2) + sq]
   mixed = iand(ctx%last_item_flags, ImGuiItemFlags_MixedValue) /= 0_int32
   call ui_render_nav_cursor(ctx, tb, id)
   if (held .and. hovered) then
      bg = ui_color_u32(ctx, ImGuiCol_FrameBgActive)
   elseif (hovered) then
      bg = ui_color_u32(ctx, ImGuiCol_FrameBgHovered)
   elseif (mixed .or. checked) then
      bg = ui_color_u32(ctx, ImGuiCol_CheckboxSelectedBg)
   else
      bg = ui_color_u32(ctx, ImGuiCol_FrameBg)
   endif
   ck = ui_color_u32(ctx, ImGuiCol_CheckMark)
   call ui_render_frame(ctx, cb(1), cb(2), cb(3), cb(4), bg, .true., ctx%style%frame_rounding)
   lw = ctx%windows(w)%dl_window
   if (mixed) then
      pad = im_max(1.0_c_float, im_trunc(sq / 3.6_c_float))
      call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, cb(1) + pad, cb(2) + pad, cb(3) - pad, cb(4) - pad, ck, &
                                 0.0_c_float, 0_c_int)
   elseif (v) then
      pad = im_max(1.0_c_float, im_trunc(sq / 6.0_c_float))
      call ui_render_check_mark(ctx, cb(1) + pad, cb(2) + pad, ck, sq - pad * 2.0_c_float)
   endif
   if (ls(1) > 0.0_c_float) call ui_render_text(ctx, cb(3) + ctx%style%item_inner_spacing(1), &
                                                cb(2) + ctx%style%frame_padding(2), label(1:n), .false.)
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, label, & ! G3 H8
      ior(ior(ctx%last_item_status, UI_ISF_CHECKABLE), merge(UI_ISF_CHECKED, 0_int32, v)))
   endfunction ui_checkbox

   function checkbox_flags_i32(ctx, label, flags, flags_value) result(pressed)
   !< `CheckboxFlags(label, int* flags, flags_value)`: checked when all the bits are set, mixed when some are.
   type(ui_context), intent(inout) :: ctx         !< Context.
   character(len=*), intent(in)    :: label       !< Label.
   integer(int32),   intent(inout) :: flags       !< Flags.
   integer(int32),   intent(in)    :: flags_value !< Bits shown.
   logical                         :: pressed     !< Toggled this frame.
   logical                         :: all_on      !< All the bits set.
   logical                         :: any_on      !< Some.

   all_on = iand(flags, flags_value) == flags_value
   any_on = iand(flags, flags_value) /= 0_int32
   if (.not. all_on .and. any_on) ctx%next_item_flags_set = ior(ctx%next_item_flags_set, ImGuiItemFlags_MixedValue)
   pressed = ui_checkbox(ctx, label, all_on)
   if (pressed) then
      if (all_on) then
         flags = ior(flags, flags_value)
      else
         flags = iand(flags, not(flags_value))
      endif
   endif
   endfunction checkbox_flags_i32

   function checkbox_flags_i64(ctx, label, flags, flags_value) result(pressed)
   !< `CheckboxFlags(label, ImS64* flags, flags_value)`.
   type(ui_context), intent(inout) :: ctx         !< Context.
   character(len=*), intent(in)    :: label       !< Label.
   integer(int64),   intent(inout) :: flags       !< Flags.
   integer(int64),   intent(in)    :: flags_value !< Bits shown.
   logical                         :: pressed     !< Toggled this frame.
   logical                         :: all_on      !< All the bits set.
   logical                         :: any_on      !< Some.

   all_on = iand(flags, flags_value) == flags_value
   any_on = iand(flags, flags_value) /= 0_int64
   if (.not. all_on .and. any_on) ctx%next_item_flags_set = ior(ctx%next_item_flags_set, ImGuiItemFlags_MixedValue)
   pressed = ui_checkbox(ctx, label, all_on)
   if (pressed) then
      if (all_on) then
         flags = ior(flags, flags_value)
      else
         flags = iand(flags, not(flags_value))
      endif
   endif
   endfunction checkbox_flags_i64

   function radio_button_bool(ctx, label, active) result(pressed)
   !< `RadioButton(label, active)`: a framed disc, filled when `active`, its label after it.
   type(ui_context), intent(inout) :: ctx     !< Context.
   character(len=*), intent(in)    :: label   !< Label.
   logical,          intent(in)    :: active  !< Selected.
   logical                         :: pressed !< Clicked this frame.
   real(c_float)                   :: ls(2)   !< Label size.
   real(c_float)                   :: pos(2)  !< Position.
   real(c_float)                   :: sq      !< Disc's box side.
   real(c_float)                   :: tb(4)   !< Whole item.
   real(c_float)                   :: cb(4)   !< Disc's box.
   real(c_float)                   :: lx      !< Label's extra width.
   real(c_float)                   :: c(2)    !< Centre.
   real(c_float)                   :: r       !< Radius.
   real(c_float)                   :: pad     !< Inner disc's inset.
   real(c_float)                   :: bs      !< Border size.
   integer(c_int32_t)              :: col     !< Colour.
   integer(int32)                  :: w       !< Window.
   integer(int32)                  :: id      !< ID.
   integer(int32)                  :: n       !< Label shown.
   integer(int32)                  :: lw      !< Window drawn into.
   integer(int32)                  :: ns      !< Segments.
   logical                         :: hovered !< Hovered.
   logical                         :: held    !< Held.

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   id = ui_window_get_id(ctx%windows(w), label)
   n = ui_find_rendered_text_end(label)
   ls = ui_calc_text_size(ctx, label(1:n))
   sq = ui_get_frame_height(ctx)
   pos = ctx%windows(w)%cursor_pos
   cb = [pos(1), pos(2), pos(1) + sq, pos(2) + sq]
   lx = 0.0_c_float
   if (ls(1) > 0.0_c_float) lx = ctx%style%item_inner_spacing(1) + ls(1)
   tb = [pos(1), pos(2), pos(1) + (sq + lx), pos(2) + (ls(2) + ctx%style%frame_padding(2) * 2.0_c_float)]
   call ui_item_size(ctx, tb(3) - tb(1), tb(4) - tb(2), ctx%style%frame_padding(2))
   if (.not. ui_item_add(ctx, tb, id)) return
   c = [im_round((cb(1) + cb(3)) * 0.5_c_float), im_round((cb(2) + cb(4)) * 0.5_c_float)]
   r = (sq - 1.0_c_float) * 0.5_c_float
   pressed = ui_button_behavior(ctx, tb, id, hovered, held)
   if (pressed) call ui_mark_item_edited(ctx, id)
   call ui_render_nav_cursor(ctx, tb, id)
   lw = ctx%windows(w)%dl_window
   ns = ui_dl_calc_circle_auto_segment_count(ctx%windows(lw)%draw_list, r)
   if (held .and. hovered) then
      col = ui_color_u32(ctx, ImGuiCol_FrameBgActive)
   elseif (hovered) then
      col = ui_color_u32(ctx, ImGuiCol_FrameBgHovered)
   else
      col = ui_color_u32(ctx, ImGuiCol_FrameBg)
   endif
   call ui_dl_add_circle_filled(ctx%windows(lw)%draw_list, c(1), c(2), r, col, ns)
   if (active .and. iand(ctx%last_item_flags, ImGuiItemFlags_MixedValue) == 0_int32) then
      pad = im_max(1.0_c_float, im_trunc(sq / 6.0_c_float))
      call ui_dl_add_circle_filled(ctx%windows(lw)%draw_list, c(1), c(2), r - pad, ui_color_u32(ctx, ImGuiCol_CheckMark), &
                                   0_int32)
   endif
   bs = ctx%style%frame_border_size
   if (bs > 0.0_c_float) then
      call ui_dl_add_circle(ctx%windows(lw)%draw_list, c(1) + 1.0_c_float, c(2) + 1.0_c_float, r, &
                            ui_color_u32(ctx, ImGuiCol_BorderShadow), ns, bs, 0_c_int)
      call ui_dl_add_circle(ctx%windows(lw)%draw_list, c(1), c(2), r, ui_color_u32(ctx, ImGuiCol_Border), ns, bs, 0_c_int)
   endif
   if (ls(1) > 0.0_c_float) call ui_render_text(ctx, cb(3) + ctx%style%item_inner_spacing(1), &
                                                cb(2) + ctx%style%frame_padding(2), label(1:n), .false.)
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, label, ctx%last_item_status) ! G3 H8
   endfunction radio_button_bool

   function radio_button_int(ctx, label, v, v_button) result(pressed)
   !< `RadioButton(label, &v, v_button)`: selected when `v == v_button`; a click sets `v = v_button`.
   type(ui_context), intent(inout) :: ctx      !< Context.
   character(len=*), intent(in)    :: label    !< Label.
   integer(int32),   intent(inout) :: v        !< Value.
   integer(int32),   intent(in)    :: v_button !< This button's value.
   logical                         :: pressed  !< Clicked this frame.

   pressed = radio_button_bool(ctx, label, v == v_button)
   if (pressed) v = v_button
   endfunction radio_button_int

   ! selectables

   function ui_selectable(ctx, label, selected, flags, size_x, size_y) result(pressed)
   !< `Selectable(label, selected, flags, size)`: a label over a header-coloured frame when selected or hovered, the
   !< frame spanning the available width (padded by half the item spacing); pressed on a click and release.
   type(ui_context), intent(inout)        :: ctx      !< Context.
   character(len=*), intent(in)           :: label    !< Label (shown up to `##`, hashed whole).
   logical,          intent(in), optional :: selected !< Selected (default false).
   integer(int32),   intent(in), optional :: flags    !< `ImGuiSelectableFlags` (default 0).
   real(c_float),    intent(in), optional :: size_x   !< Width (default 0: the available width).
   real(c_float),    intent(in), optional :: size_y   !< Height (default 0: the label's).
   logical                                :: pressed  !< Pressed this frame.
   real(c_float)                          :: sa(2)    !< Size asked.
   real(c_float)                          :: ls(2)    !< Label size.
   real(c_float)                          :: sz(2)    !< Size.
   real(c_float)                          :: pos(2)   !< Label's position.
   real(c_float)                          :: bb(4)    !< Item rect.
   real(c_float)                          :: clip_x(2) !< Clip rect's x kept.
   real(c_float)                          :: min_x    !< Left.
   real(c_float)                          :: max_x    !< Right.
   real(c_float)                          :: spx, spy, spl, spu !< Spacing, its halves.
   integer(c_int32_t)                     :: col      !< Colour.
   integer(int32)                         :: f        !< Flags.
   integer(int32)                         :: bf       !< Button flags.
   integer(int32)                         :: w        !< Window.
   integer(int32)                         :: id       !< ID.
   integer(int32)                         :: n        !< Label shown.
   integer(int32)                         :: extra    !< Item flags added.
   logical                                :: sel      !< Selected.
   logical                                :: span_all !< Span the parent's work rect.
   logical                                :: dis_item !< Disabled by its flag.
   logical                                :: dis_glob !< Disabled by a block.
   logical                                :: visible  !< ItemAdd's result.
   logical                                :: hovered  !< Hovered.
   logical                                :: held     !< Held.
   logical                                :: hl       !< Highlighted.
   logical                                :: ms_item  !< An item of a multi-selection (P21).
   logical                                :: was_sel  !< Selected before the multi-selection's header and footer.
   logical                                :: auto_sel !< Selected by the keyboard moving into it (P23).

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sel = .false.
   if (present(selected)) sel = selected
   f = 0_int32
   if (present(flags)) f = flags
   sa = 0.0_c_float
   if (present(size_x)) sa(1) = size_x
   if (present(size_y)) sa(2) = size_y
   id = ui_window_get_id(ctx%windows(w), label)
   n = ui_find_rendered_text_end(label)
   ls = ui_calc_text_size(ctx, label(1:n))
   sz = ls
   if (sa(1) /= 0.0_c_float) sz(1) = sa(1)
   if (sa(2) /= 0.0_c_float) sz(2) = sa(2)
   pos = ctx%windows(w)%cursor_pos
   pos(2) = pos(2) + ctx%windows(w)%curr_line_text_base_offset
   call ui_item_size(ctx, sz(1), sz(2), 0.0_c_float)
   span_all = iand(f, ImGuiSelectableFlags_SpanAllColumns) /= 0_int32
   if (span_all) then
      min_x = ctx%windows(w)%parent_work_rect(1)
      max_x = ctx%windows(w)%parent_work_rect(3)
   else
      min_x = pos(1)
      max_x = ctx%windows(w)%work_rect(3)
   endif
   if (sa(1) == 0.0_c_float .or. iand(f, UI_SELECTABLE_SPAN_AVAIL_WIDTH) /= 0_int32) sz(1) = im_max(ls(1), max_x - min_x)
   bb = [min_x, pos(2), min_x + sz(1), pos(2) + sz(2)]
   if (iand(f, UI_SELECTABLE_NO_PAD_WITH_HALF_SPACING) == 0_int32) then
      spx = ctx%style%item_spacing(1)
      if (span_all) spx = 0.0_c_float
      spy = ctx%style%item_spacing(2)
      spl = im_trunc(spx * 0.5_c_float)
      spu = im_trunc(spy * 0.5_c_float)
      bb(1) = bb(1) - spl
      bb(2) = bb(2) - spu
      bb(3) = bb(3) + (spx - spl)
      bb(4) = bb(4) + (spy - spu)
   endif
   dis_item = iand(f, ImGuiSelectableFlags_Disabled) /= 0_int32
   extra = 0_int32
   if (dis_item) extra = ImGuiItemFlags_Disabled
   if (span_all) then
      clip_x = [ctx%windows(w)%clip_rect(1), ctx%windows(w)%clip_rect(3)]
      ctx%windows(w)%clip_rect(1) = ctx%windows(w)%parent_work_rect(1)
      ctx%windows(w)%clip_rect(3) = ctx%windows(w)%parent_work_rect(3)
      visible = ui_item_add(ctx, bb, id, extra)
      ctx%windows(w)%clip_rect(1) = clip_x(1)
      ctx%windows(w)%clip_rect(3) = clip_x(2)
   else
      visible = ui_item_add(ctx, bb, id, extra)
   endif
   ms_item = ui_is_multi_select_item(ctx) ! P21
   if (.not. visible) then ! a multi-selection's item under a scrolled box-selection is processed though clipped
      if (.not. ui_box_select_unclipped(ctx, bb)) return
   endif
   dis_glob = iand(ctx%current_item_flags, ImGuiItemFlags_Disabled) /= 0_int32
   if (dis_item .and. .not. dis_glob) call ui_begin_disabled(ctx)
   if (span_all) then
      if (ui_current_table(ctx) > 0_int32) call ui_table_push_background_channel(ctx) ! P21
      ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HAS_CLIP_RECT)
      ctx%last_item_clip_rect = ctx%windows(w)%clip_rect
   endif
   bf = 0_int32
   if (iand(f, UI_SELECTABLE_NO_HOLDING_ACTIVE_ID) /= 0_int32) bf = ior(bf, ImGuiButtonFlags_NoHoldingActiveId)
   if (iand(f, UI_SELECTABLE_NO_SET_KEY_OWNER) /= 0_int32) bf = ior(bf, ImGuiButtonFlags_NoSetKeyOwner)
   if (iand(f, UI_SELECTABLE_SELECT_ON_CLICK) /= 0_int32) bf = ior(bf, ImGuiButtonFlags_PressedOnClick)
   if (iand(f, UI_SELECTABLE_SELECT_ON_RELEASE) /= 0_int32) bf = ior(bf, ImGuiButtonFlags_PressedOnRelease)
   if (iand(f, ImGuiSelectableFlags_AllowDoubleClick) /= 0_int32) &
      bf = ior(bf, ior(ImGuiButtonFlags_PressedOnClickRelease, ImGuiButtonFlags_PressedOnDoubleClick))
   if (iand(f, ImGuiSelectableFlags_AllowOverlap) /= 0_int32 .or. &
       iand(ctx%last_item_flags, ImGuiItemFlags_AllowOverlap) /= 0_int32) bf = ior(bf, ImGuiButtonFlags_AllowOverlap)
   was_sel = sel
   auto_sel = .false.
   if (ms_item) call ui_multi_select_item_header(ctx, id, sel, bf) ! P21
   pressed = ui_button_behavior(ctx, bb, id, hovered, held, bf)
   if (ms_item) then
      call ui_multi_select_item_footer(ctx, id, sel, pressed) ! P21
   elseif (iand(f, ImGuiSelectableFlags_SelectOnNav) /= 0_int32 .and. ctx%nav_just_moved_to_id /= 0_int32 .and. & ! P23
           ctx%nav_just_moved_to_focus_scope_id == ui_current_focus_scope(ctx) .and. .not. ctx%nav_just_moved_to_is_init) then
      if (ctx%nav_just_moved_to_id == id .and. iand(ctx%nav_just_moved_to_key_mods, ImGuiMod_Ctrl) == 0_int32) then
         sel = .true. ! auto-selected when moved into
         pressed = .true.
         auto_sel = .true.
      endif
   endif
   if (pressed .or. (hovered .and. iand(f, UI_SELECTABLE_SET_NAV_ID_ON_HOVER) /= 0_int32)) then
      if (.not. ctx%nav_highlight_item_under_nav .and. ctx%nav_window == w .and. &
          ctx%nav_layer == ctx%windows(w)%nav_layer_current) then
         call ui_set_nav_id(ctx, id, ctx%windows(w)%nav_layer_current, ui_current_focus_scope(ctx), & ! P21, P23
                            ui_window_rect_abs_to_rel(ctx%windows(w), bb))
         if (ctx%config_nav_cursor_visible_auto) ctx%nav_cursor_visible = .false.
      endif
   endif
   if (pressed) call ui_mark_item_edited(ctx, id)
   if (sel .neqv. was_sel) ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_TOGGLED_SELECTION) ! P21
   hl = hovered .or. iand(f, ImGuiSelectableFlags_Highlight) /= 0_int32
   if (visible .and. (hl .or. sel)) then
      if (held .and. hl) then
         col = ui_color_u32(ctx, ImGuiCol_HeaderActive)
      elseif (hl) then
         col = ui_color_u32(ctx, ImGuiCol_HeaderHovered)
      else
         col = ui_color_u32(ctx, ImGuiCol_Header)
      endif
      call ui_render_frame(ctx, bb(1), bb(2), bb(3), bb(4), col, .false., ctx%style%selectable_rounding)
   endif
   if (visible .and. ctx%nav_id == id) then
      if (ms_item) then ! a multi-selection's focused item: its rectangle always drawn
         call ui_render_nav_cursor(ctx, bb, id, ior(UI_NAV_CURSOR_COMPACT, UI_NAV_CURSOR_ALWAYS_DRAW), &
                                   ctx%style%selectable_rounding)
      else
         call ui_render_nav_cursor(ctx, bb, id, UI_NAV_CURSOR_COMPACT, ctx%style%selectable_rounding)
      endif
   endif
   if (span_all .and. ui_current_table(ctx) > 0_int32) call ui_table_pop_background_channel(ctx) ! P21
   if (visible) call ui_render_text_clipped(ctx, pos, [im_min(pos(1) + sz(1), ctx%windows(w)%work_rect(3)), &
                                            pos(2) + sz(2)], label(1:n), ls, ctx%style%selectable_text_align, bb)
   ! a press closes the popup it is in (unless asked not to)
   if (pressed .and. .not. auto_sel .and. iand(ctx%windows(w)%flags, ImGuiWindowFlags_Popup) /= 0_int32 .and. &
       iand(f, ImGuiSelectableFlags_NoAutoClosePopups) == 0_int32 .and. &
       iand(ctx%last_item_flags, ImGuiItemFlags_AutoClosePopups) /= 0_int32) call ui_close_current_popup(ctx)
   if (dis_item .and. .not. dis_glob) call ui_end_disabled(ctx)
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, label, ctx%last_item_status) ! G3 H8
   endfunction ui_selectable

   function ui_selectable_toggle(ctx, label, p_selected, flags, size_x, size_y) result(pressed)
   !< `Selectable(label, &p_selected, flags, size)`: a press toggles `p_selected`.
   type(ui_context), intent(inout)        :: ctx        !< Context.
   character(len=*), intent(in)           :: label      !< Label.
   logical,          intent(inout)        :: p_selected !< Selected.
   integer(int32),   intent(in), optional :: flags      !< `ImGuiSelectableFlags`.
   real(c_float),    intent(in), optional :: size_x     !< Width.
   real(c_float),    intent(in), optional :: size_y     !< Height.
   logical                                :: pressed    !< Pressed this frame.

   pressed = ui_selectable(ctx, label, p_selected, flags, size_x, size_y)
   if (pressed) p_selected = .not. p_selected
   endfunction ui_selectable_toggle

   ! trees

   function ui_tree_node(ctx, label) result(is_open)
   !< `TreeNode(label)`: an arrow and a label; open, its children indented, until `TreePop`.
   type(ui_context), intent(inout) :: ctx     !< Context.
   character(len=*), intent(in)    :: label   !< Label (shown up to `##`, hashed whole).
   logical                         :: is_open !< Open (call `ui_tree_pop` then).
   integer(int32)                  :: w       !< Window.

   is_open = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   is_open = ui_tree_node_behavior(ctx, ui_window_get_id(ctx%windows(w), label), 0_int32, label)
   endfunction ui_tree_node

   function tree_node_ex_label(ctx, label, flags) result(is_open)
   !< `TreeNodeEx(label, flags)`.
   type(ui_context), intent(inout) :: ctx     !< Context.
   character(len=*), intent(in)    :: label   !< Label (shown up to `##`, hashed whole).
   integer(int32),   intent(in)    :: flags   !< `ImGuiTreeNodeFlags`.
   logical                         :: is_open !< Open.
   integer(int32)                  :: w       !< Window.

   is_open = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   is_open = ui_tree_node_behavior(ctx, ui_window_get_id(ctx%windows(w), label), flags, label)
   endfunction tree_node_ex_label

   function tree_node_ex_id(ctx, str_id, flags, label) result(is_open)
   !< `TreeNodeEx(str_id, flags, "%s", label)`: the ID of `str_id`, the whole `label` shown.
   type(ui_context), intent(inout) :: ctx     !< Context.
   character(len=*), intent(in)    :: str_id  !< Identifier.
   integer(int32),   intent(in)    :: flags   !< `ImGuiTreeNodeFlags`.
   character(len=*), intent(in)    :: label   !< Label (shown whole).
   logical                         :: is_open !< Open.
   integer(int32)                  :: w       !< Window.

   is_open = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   is_open = ui_tree_node_behavior(ctx, ui_window_get_id(ctx%windows(w), str_id), flags, label, len(label, kind=int32))
   endfunction tree_node_ex_id

   pure function ui_tree_node_get_open(ctx, storage_id, flags) result(is_open)
   !< `TreeNodeGetOpen(storage_id, flags)`: a tree node's open state in the current window's storage.
   type(ui_context), intent(in) :: ctx        !< Context.
   integer(int32),   intent(in) :: storage_id !< Storage ID (the node's ID).
   integer(int32),   intent(in) :: flags      !< `ImGuiTreeNodeFlags` (`Leaf`: open; `DefaultOpen`: the default).
   logical                      :: is_open    !< Open.

   is_open = .true.
   if (iand(flags, ImGuiTreeNodeFlags_Leaf) /= 0_int32) return
   is_open = storage_get_int(ctx%windows(ctx%current_window)%state_storage, storage_id, &
                             merge(1_int32, 0_int32, iand(flags, ImGuiTreeNodeFlags_DefaultOpen) /= 0_int32)) /= 0_int32
   endfunction ui_tree_node_get_open

   subroutine ui_tree_node_set_open(ctx, storage_id, is_open)
   !< `TreeNodeSetOpen(storage_id, is_open)`.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: storage_id !< Storage ID.
   logical,          intent(in)    :: is_open    !< Open.

   call storage_set_int(ctx%windows(ctx%current_window)%state_storage, storage_id, merge(1_int32, 0_int32, is_open))
   endsubroutine ui_tree_node_set_open

   function tree_node_update_next_open(ctx, storage_id, flags) result(is_open)
   !< `TreeNodeUpdateNextOpen(storage_id, flags)`: the open state, `SetNextItemOpen`'s value applied (and stored) as
   !< its condition says (`Once`, `FirstUseEver` and `Appearing` alike: only when nothing is stored yet).
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: storage_id !< Storage ID.
   integer(int32),   intent(in)    :: flags      !< `ImGuiTreeNodeFlags`.
   logical                         :: is_open    !< Open.
   integer(int32)                  :: stored     !< Stored value (-1: none).

   is_open = .true.
   if (iand(flags, ImGuiTreeNodeFlags_Leaf) /= 0_int32) return
   if (iand(ctx%next_item_has, UI_NID_HAS_OPEN) /= 0_int32) then
      if (iand(ctx%next_item_open_cond, ImGuiCond_Always) /= 0_int32) then
         is_open = ctx%next_item_open_val
         call ui_tree_node_set_open(ctx, storage_id, is_open)
      else
         stored = storage_get_int(ctx%windows(ctx%current_window)%state_storage, storage_id, -1_int32)
         if (stored == -1_int32) then
            is_open = ctx%next_item_open_val
            call ui_tree_node_set_open(ctx, storage_id, is_open)
         else
            is_open = stored /= 0_int32
         endif
      endif
   else
      is_open = ui_tree_node_get_open(ctx, storage_id, flags)
   endif
   endfunction tree_node_update_next_open

   function ui_tree_node_behavior(ctx, id, flags_in, label, label_len) result(is_open)
   !< `TreeNodeBehavior(id, flags, label, label_end)`: a tree node or a collapsing header; toggled by a click (on the
   !< label, its release; on the arrow, the press), the arrow alone or a double click as the flags say; its open state
   !< stored in the window's storage; open and without `NoTreePushOnOpen`, its ID pushed and the cursor indented.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   integer(int32),   intent(in)           :: id        !< ID.
   integer(int32),   intent(in)           :: flags_in  !< `ImGuiTreeNodeFlags`.
   character(len=*), intent(in)           :: label     !< Label.
   integer(int32),   intent(in), optional :: label_len !< Characters shown (default: up to `##`).
   logical                                :: is_open   !< Open.
   real(c_float)                          :: pad(2)    !< Padding.
   real(c_float)                          :: ls(2)     !< Label size.
   real(c_float)                          :: icon_w    !< Arrow's width.
   real(c_float)                          :: tox, toy  !< Text offsets.
   real(c_float)                          :: tw        !< Text width (with the arrow).
   real(c_float)                          :: fh        !< Frame height.
   real(c_float)                          :: fb(4)     !< Frame rect.
   real(c_float)                          :: ib(4)     !< Interaction rect.
   real(c_float)                          :: tp(2)     !< Text position.
   real(c_float)                          :: oe        !< Framed header's outer extension.
   real(c_float)                          :: ax1, ax2  !< Arrow's hit range.
   real(c_float)                          :: cur(2)    !< Cursor.
   integer(c_int32_t)                     :: tc, bg    !< Text and frame colours.
   integer(int32)                         :: flags     !< Flags.
   integer(int32)                         :: w         !< Window.
   integer(int32)                         :: n         !< Label shown.
   integer(int32)                         :: sid       !< Storage ID.
   integer(int32)                         :: bf        !< Button flags.
   integer(int32)                         :: dir       !< Arrow's direction.
   logical                                :: framed    !< Display a frame.
   logical                                :: use_fp    !< Use the frame padding.
   logical                                :: visible   !< ItemAdd's result.
   logical                                :: leaf      !< A leaf.
   logical                                :: over_arrow !< The mouse over the arrow.
   logical                                :: selected  !< Selected.
   logical                                :: hovered   !< Hovered.
   logical                                :: held      !< Held.
   logical                                :: pressed   !< Pressed.
   logical                                :: toggled   !< Toggled.
   logical                                :: span_all  !< Span the table's columns (P21).
   logical                                :: ms_item   !< An item of a multi-selection (P21).
   logical                                :: was_sel   !< Selected before the multi-selection's header and footer.
   logical                                :: prs_copy  !< Pressed, not toggled: the footer's press.
   real(c_float)                          :: clip_x(2) !< Clip rect's x kept.
   integer(int32)                         :: ncf       !< Navigation cursor's flags.

   is_open = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   flags = flags_in
   framed = iand(flags, ImGuiTreeNodeFlags_Framed) /= 0_int32
   use_fp = framed .or. iand(flags, ImGuiTreeNodeFlags_FramePadding) /= 0_int32
   if (use_fp) then
      pad = ctx%style%frame_padding
   else
      pad = [ctx%style%frame_padding(1), im_min(ctx%windows(w)%curr_line_text_base_offset, ctx%style%frame_padding(2))]
   endif
   if (present(label_len)) then
      n = label_len
   else
      n = ui_find_rendered_text_end(label)
   endif
   ls = ui_calc_text_size(ctx, label(1:n))
   icon_w = ctx%font_size + pad(1) * 2.0_c_float
   tox = icon_w
   if (framed) tox = icon_w + pad(1)
   if (use_fp) then
      toy = im_max(ctx%style%frame_padding(2), ctx%windows(w)%curr_line_text_base_offset)
   else
      toy = ctx%windows(w)%curr_line_text_base_offset
   endif
   tw = icon_w + ls(1)
   fh = ls(2) + pad(2) * 2.0_c_float
   cur = ctx%windows(w)%cursor_pos
   span_all = iand(flags, ImGuiTreeNodeFlags_SpanAllColumns) /= 0_int32 .and. ui_current_table(ctx) > 0_int32
   associate(win => ctx%windows(w))
   if (span_all) then
      fb(1) = win%parent_work_rect(1)
   elseif (iand(flags, ImGuiTreeNodeFlags_SpanFullWidth) /= 0_int32) then
      fb(1) = win%work_rect(1)
   else
      fb(1) = cur(1)
   endif
   fb(2) = cur(2) + (toy - pad(2))
   if (span_all) then
      fb(3) = win%parent_work_rect(3)
   elseif (iand(flags, ImGuiTreeNodeFlags_SpanLabelWidth) /= 0_int32) then
      fb(3) = cur(1) + tw + pad(1)
   else
      fb(3) = win%work_rect(3)
   endif
   fb(4) = cur(2) + (toy - pad(2)) + fh
   if (framed) then
      oe = im_trunc(win%window_padding(1) * 0.5_c_float)
      fb(1) = fb(1) - oe
      fb(3) = fb(3) + oe
   endif
   endassociate
   tp = [cur(1) + tox, cur(2) + toy]
   call ui_item_size(ctx, tw, fh, pad(2))
   ib = fb
   if (iand(flags, TREE_SPAN_MASK) == 0_int32) then
      if (ls(1) > 0.0_c_float) then
         ib(3) = fb(1) + tw + ctx%style%item_spacing(1) * 2.0_c_float
      else
         ib(3) = fb(1) + tw + 0.0_c_float
      endif
   endif
   sid = id
   if (iand(ctx%next_item_has, UI_NID_HAS_STORAGE_ID) /= 0_int32) sid = ctx%next_item_storage_id
   is_open = tree_node_update_next_open(ctx, sid, flags)
   if (span_all) then ! the clip rect widened to the row for ItemAdd
      clip_x = [ctx%windows(w)%clip_rect(1), ctx%windows(w)%clip_rect(3)]
      ctx%windows(w)%clip_rect(1) = ctx%windows(w)%parent_work_rect(1)
      ctx%windows(w)%clip_rect(3) = ctx%windows(w)%parent_work_rect(3)
      visible = ui_item_add(ctx, ib, id)
      ctx%windows(w)%clip_rect(1) = clip_x(1)
      ctx%windows(w)%clip_rect(3) = clip_x(2)
   else
      visible = ui_item_add(ctx, ib, id)
   endif
   ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HAS_DISPLAY_RECT)
   ctx%last_item_display_rect = fb
   leaf = iand(flags, ImGuiTreeNodeFlags_Leaf) /= 0_int32
   if (.not. visible) then
      if (is_open .and. iand(flags, ImGuiTreeNodeFlags_NoTreePushOnOpen) == 0_int32) call ui_tree_push_override_id(ctx, id)
      if (ctx%test_engine_hook_items) call tree_node_info(ctx, ctx%last_item_id, label, leaf, is_open) ! G3 H8
      return
   endif
   if (span_all) then ! P21: drawn in the table's background channel
      call ui_table_push_background_channel(ctx)
      ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_HAS_CLIP_RECT)
      ctx%last_item_clip_rect = ctx%windows(w)%clip_rect
   endif
   bf = 0_int32
   if (iand(flags, ImGuiTreeNodeFlags_AllowOverlap) /= 0_int32 .or. &
       iand(ctx%last_item_flags, ImGuiItemFlags_AllowOverlap) /= 0_int32) bf = ior(bf, ImGuiButtonFlags_AllowOverlap)
   if (.not. leaf) bf = ior(bf, ImGuiButtonFlags_PressedOnDragDropHold)
   ax1 = (tp(1) - tox) - ctx%style%touch_extra_padding(1)
   ax2 = (tp(1) - tox) + (ctx%font_size + pad(1) * 2.0_c_float) + ctx%style%touch_extra_padding(1)
   over_arrow = ctx%io%mouse_pos(1) >= ax1 .and. ctx%io%mouse_pos(1) < ax2
   ms_item = ui_is_multi_select_item(ctx) ! P21: open and select kept apart, the arrow opens
   if (ms_item) then
      if (iand(flags, TREE_OPEN_ON_MASK) == 0_int32) then
         flags = ior(flags, TREE_OPEN_ON_MASK)
      else
         flags = ior(flags, ImGuiTreeNodeFlags_OpenOnArrow)
      endif
   endif
   if (over_arrow) then
      bf = ior(bf, ImGuiButtonFlags_PressedOnClick)
   elseif (iand(flags, ImGuiTreeNodeFlags_OpenOnDoubleClick) /= 0_int32) then
      bf = ior(bf, ior(ImGuiButtonFlags_PressedOnClickRelease, ImGuiButtonFlags_PressedOnDoubleClick))
   else
      bf = ior(bf, ImGuiButtonFlags_PressedOnClickRelease)
   endif
   if (iand(flags, UI_TREE_NODE_NO_NAV_FOCUS) /= 0_int32) bf = ior(bf, ImGuiButtonFlags_NoNavFocus)
   selected = iand(flags, ImGuiTreeNodeFlags_Selected) /= 0_int32
   was_sel = selected
   if (ms_item) then ! P21
      call ui_multi_select_item_header(ctx, id, selected, bf)
      if (over_arrow) bf = iand(ior(bf, ImGuiButtonFlags_PressedOnClick), not(ImGuiButtonFlags_PressedOnClickRelease))
   elseif (w /= ctx%hovered_window .or. .not. over_arrow) then
      bf = ior(bf, ImGuiButtonFlags_NoKeyModsAllowed)
   endif
   pressed = ui_button_behavior(ctx, ib, id, hovered, held, bf)
   toggled = .false.
   if (.not. leaf) then
      if (pressed .and. ctx%drag_drop_hold_just_pressed_id /= id) then
         if (iand(flags, TREE_OPEN_ON_MASK) == 0_int32 .or. (ctx%nav_activate_id == id .and. .not. ms_item)) &
            toggled = .true.
         if (iand(flags, ImGuiTreeNodeFlags_OpenOnArrow) /= 0_int32) &
            toggled = toggled .or. (over_arrow .and. .not. ctx%nav_highlight_item_under_nav)
         if (iand(flags, ImGuiTreeNodeFlags_OpenOnDoubleClick) /= 0_int32 .and. ctx%io%mouse_clicked_count(0) == 2_int32) &
            toggled = .true.
      elseif (pressed .and. ctx%drag_drop_hold_just_pressed_id == id) then ! a payload held over it: opened, never closed
         if (.not. is_open) then
            toggled = .true.
         else
            pressed = .false.
         endif
      endif
      if (ctx%nav_id == id .and. ((ctx%nav_move_dir == ImGuiDir_Left .and. is_open) .or. & ! P23: Left closes,
                                  (ctx%nav_move_dir == ImGuiDir_Right .and. .not. is_open))) then ! Right opens
         toggled = .true.
         call ui_nav_clear_preferred_pos_for_axis(ctx, 1_int32)
         call ui_nav_move_request_cancel(ctx)
      endif
      if (toggled) then
         is_open = .not. is_open
         call ui_tree_node_set_open(ctx, sid, is_open)
         ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_TOGGLED_OPEN)
      endif
   endif
   if (ms_item) then ! P21: the footer's requests; a press focuses the node (SetNavID, its rect as Dear ImGui passes it)
      prs_copy = pressed .and. .not. toggled
      call ui_multi_select_item_footer(ctx, id, selected, prs_copy)
      if (pressed .and. ctx%nav_window > 0_int32) &
         call ui_set_nav_id(ctx, id, ctx%windows(w)%nav_layer_current, ui_current_focus_scope(ctx), ib) ! P23
   endif
   if (selected .neqv. was_sel) ctx%last_item_status = ior(ctx%last_item_status, UI_ISF_TOGGLED_SELECTION)
   ! render
   tc = ui_color_u32(ctx, ImGuiCol_Text)
   if (is_open) then
      dir = ImGuiDir_Down
      if (iand(flags, UI_TREE_NODE_UPSIDE_DOWN_ARROW) /= 0_int32) dir = ImGuiDir_Up
   else
      dir = ImGuiDir_Right
   endif
   if (held .and. hovered) then
      bg = ui_color_u32(ctx, ImGuiCol_HeaderActive)
   elseif (hovered) then
      bg = ui_color_u32(ctx, ImGuiCol_HeaderHovered)
   else
      bg = ui_color_u32(ctx, ImGuiCol_Header)
   endif
   ncf = UI_NAV_CURSOR_COMPACT
   if (ms_item) ncf = ior(ncf, UI_NAV_CURSOR_ALWAYS_DRAW)
   if (framed) then
      call ui_render_frame(ctx, fb(1), fb(2), fb(3), fb(4), bg, .true., ctx%style%frame_rounding)
      call ui_render_nav_cursor(ctx, fb, id, ncf)
      if (span_all) call ui_table_pop_background_channel(ctx)
      if (iand(flags, ImGuiTreeNodeFlags_Bullet) /= 0_int32) then
         call ui_render_bullet(ctx, tp(1) - tox * 0.60_c_float, tp(2) + ctx%font_size * 0.5_c_float, tc)
      elseif (.not. leaf) then
         call ui_render_arrow(ctx, tp(1) - tox + pad(1), tp(2), tc, dir, 1.0_c_float)
      else
         tp(1) = tp(1) - (tox - pad(1))
      endif
      if (iand(flags, UI_TREE_NODE_CLIP_LABEL_FOR_TRAILING_BUTTON) /= 0_int32) &
         fb(3) = fb(3) - (ctx%font_size + ctx%style%frame_padding(1))
      call ui_render_text_clipped(ctx, tp, fb(3:4), label(1:n), ls)
   else
      if (hovered .or. selected) call ui_render_frame(ctx, fb(1), fb(2), fb(3), fb(4), bg, .false., 0.0_c_float)
      call ui_render_nav_cursor(ctx, fb, id, ncf, 0.0_c_float)
      if (span_all) call ui_table_pop_background_channel(ctx)
      if (iand(flags, ImGuiTreeNodeFlags_Bullet) /= 0_int32) then
         call ui_render_bullet(ctx, tp(1) - tox * 0.5_c_float, tp(2) + ctx%font_size * 0.5_c_float, tc)
      elseif (.not. leaf) then
         call ui_render_arrow(ctx, tp(1) + ctx%font_size * 0.15_c_float - tox + pad(1), &
                              tp(2) + ctx%font_size * 0.15_c_float, tc, dir, 0.70_c_float)
      endif
      call ui_render_text(ctx, tp(1), tp(2), label(1:n), .false.)
   endif
   if (is_open .and. iand(flags, ImGuiTreeNodeFlags_NoTreePushOnOpen) == 0_int32) call ui_tree_push_override_id(ctx, id)
   if (ctx%test_engine_hook_items) call tree_node_info(ctx, id, label, leaf, is_open) ! G3 H8
   endfunction ui_tree_node_behavior

   subroutine tree_node_info(ctx, id, label, leaf, is_open)
   !< A tree node's item information for the test engine (G3 H8): openable unless a leaf, opened when open.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: id      !< ID.
   character(len=*), intent(in)    :: label   !< Label.
   logical,          intent(in)    :: leaf    !< A leaf.
   logical,          intent(in)    :: is_open !< Open.

   call ctx%item_info_hook(ctx, id, label, ior(ior(ctx%last_item_status, merge(0_int32, UI_ISF_OPENABLE, leaf)), &
                                               merge(UI_ISF_OPENED, 0_int32, is_open)))
   endsubroutine tree_node_info

   subroutine ui_tree_push(ctx, str_id)
   !< `TreePush(str_id)`: indent, one level deeper, the identifier pushed on the ID stack.
   type(ui_context), intent(inout) :: ctx    !< Context.
   character(len=*), intent(in)    :: str_id !< Identifier.
   integer(int32)                  :: w      !< Window.

   w = ui_write_window(ctx)
   call ui_indent(ctx)
   ctx%windows(w)%tree_depth = ctx%windows(w)%tree_depth + 1_int32
   call ui_push_id(ctx, str_id)
   endsubroutine ui_tree_push

   subroutine ui_tree_push_override_id(ctx, id)
   !< `TreePushOverrideID(id)`: indent, one level deeper, the ID pushed as it is.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32),   intent(in)    :: id  !< ID.
   integer(int32)                  :: w   !< Window.

   w = ctx%current_window
   call ui_indent(ctx)
   ctx%windows(w)%tree_depth = ctx%windows(w)%tree_depth + 1_int32
   call ids_push_override(ctx%windows(w)%ids, id)
   endsubroutine ui_tree_push_override_id

   subroutine ui_tree_pop(ctx)
   !< `TreePop()`: unindent, one level up, the ID stack popped.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< Window.

   w = ctx%current_window
   call ui_unindent(ctx)
   ctx%windows(w)%tree_depth = ctx%windows(w)%tree_depth - 1_int32
   call ids_pop(ctx%windows(w)%ids)
   endsubroutine ui_tree_pop

   pure function ui_get_tree_node_to_label_spacing(ctx) result(spacing)
   !< `GetTreeNodeToLabelSpacing()`: the arrow's width before a tree node's label.
   type(ui_context), intent(in) :: ctx     !< Context.
   real(c_float)                :: spacing !< Spacing [pixels].

   spacing = ctx%font_size + ctx%style%frame_padding(1) * 2.0_c_float
   endfunction ui_get_tree_node_to_label_spacing

   subroutine ui_set_next_item_open(ctx, is_open, cond)
   !< `SetNextItemOpen(is_open, cond)`: the next tree node's or header's open state (cond 0: `Always`).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   logical,          intent(in)           :: is_open !< Open.
   integer(int32),   intent(in), optional :: cond    !< `ImGuiCond` (default 0: `Always`).
   integer(int32)                         :: c       !< Condition.

   if (ctx%windows(ctx%current_window)%skip_items) return
   c = 0_int32
   if (present(cond)) c = cond
   if (c == 0_int32) c = ImGuiCond_Always
   ctx%next_item_has = ior(ctx%next_item_has, UI_NID_HAS_OPEN)
   ctx%next_item_open_val = is_open
   ctx%next_item_open_cond = iand(c, 255_int32)
   endsubroutine ui_set_next_item_open

   subroutine ui_set_next_item_storage_id(ctx, storage_id)
   !< `SetNextItemStorageID(storage_id)`: the next tree node's open state kept under another ID.
   type(ui_context), intent(inout) :: ctx        !< Context.
   integer(int32),   intent(in)    :: storage_id !< Storage ID.

   if (ctx%windows(ctx%current_window)%skip_items) return
   ctx%next_item_has = ior(ctx%next_item_has, UI_NID_HAS_STORAGE_ID)
   ctx%next_item_storage_id = storage_id
   endsubroutine ui_set_next_item_storage_id

   ! collapsing headers

   function ui_collapsing_header(ctx, label, flags) result(is_open)
   !< `CollapsingHeader(label, flags)`: a framed tree node that pushes no ID and does not indent.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(in), optional :: flags   !< `ImGuiTreeNodeFlags` (default 0).
   logical                                :: is_open !< Open.
   integer(int32)                         :: f       !< Flags.
   integer(int32)                         :: w       !< Window.

   is_open = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   f = 0_int32
   if (present(flags)) f = flags
   is_open = ui_tree_node_behavior(ctx, ui_window_get_id(ctx%windows(w), label), &
                                   ior(f, ImGuiTreeNodeFlags_CollapsingHeader), label)
   endfunction ui_collapsing_header

   function ui_collapsing_header_close(ctx, label, p_visible, flags) result(is_open)
   !< `CollapsingHeader(label, &p_visible, flags)`: a header with a close button at its right (clicked: `p_visible`
   !< false); nothing when `p_visible` is false.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label.
   logical,          intent(inout)        :: p_visible !< Visible.
   integer(int32),   intent(in), optional :: flags     !< `ImGuiTreeNodeFlags` (default 0).
   logical                                :: is_open   !< Open.
   real(c_float)                          :: bs        !< Button size.
   real(c_float)                          :: bx, by    !< Button position.
   real(c_float)                          :: kr(4), kn(4) !< Last item's rects kept.
   integer(int32)                         :: kid, kfl, kst !< Last item's ID, flags, status kept.
   integer(int32)                         :: f         !< Flags.
   integer(int32)                         :: w         !< Window.
   integer(int32)                         :: id        !< ID.

   is_open = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   if (.not. p_visible) return
   f = 0_int32
   if (present(flags)) f = flags
   id = ui_window_get_id(ctx%windows(w), label)
   f = ior(ior(f, ImGuiTreeNodeFlags_CollapsingHeader), ior(ImGuiTreeNodeFlags_AllowOverlap, &
                                                            UI_TREE_NODE_CLIP_LABEL_FOR_TRAILING_BUTTON))
   is_open = ui_tree_node_behavior(ctx, id, f, label)
   kid = ctx%last_item_id
   kfl = ctx%last_item_flags
   kst = ctx%last_item_status
   kr = ctx%last_item_rect
   kn = ctx%last_item_nav_rect
   bs = ctx%font_size
   bx = im_max(ctx%last_item_rect(1), ctx%last_item_rect(3) - ctx%style%frame_padding(1) - bs)
   by = ctx%last_item_rect(2) + ctx%style%frame_padding(2)
   if (ui_close_button(ctx, ui_hash_str('#CLOSE', id), bx, by)) p_visible = .false.
   ctx%last_item_id = kid
   ctx%last_item_flags = kfl
   ctx%last_item_status = kst
   ctx%last_item_rect = kr
   ctx%last_item_nav_rect = kn
   endfunction ui_collapsing_header_close

   function ui_close_button(ctx, id, x, y) result(pressed)
   !< `CloseButton(id, pos)`: a cross a font size wide at (x, y), its square lit when hovered; its hit area shrunk
   !< when it covers much of the window; it reacts even when clipped.
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: id      !< ID.
   real(c_float),    intent(in)    :: x, y    !< Upper-left corner [pixels].
   logical                         :: pressed !< Pressed.
   real(c_float)                   :: bb(4)   !< Rect.
   real(c_float)                   :: bi(4)   !< Interaction rect.
   real(c_float)                   :: ratio   !< Visible area over the button's.
   real(c_float)                   :: ex, ey  !< Shrink.
   real(c_float)                   :: cc(2)   !< Cross centre.
   real(c_float)                   :: ce      !< Cross extent.
   real(c_float)                   :: cth     !< Cross thickness.
   integer(c_int32_t)              :: col     !< Colour.
   integer(int32)                  :: w       !< Window.
   integer(int32)                  :: lw      !< Window drawn into.
   logical                         :: clipped !< Clipped.
   logical                         :: hovered !< Hovered.
   logical                         :: held    !< Held.

   w = ctx%current_window
   bb = [x, y, x + ctx%font_size, y + ctx%font_size]
   bi = bb
   associate(o => ctx%windows(w)%outer_rect_clipped)
   ratio = ((o(3) - o(1)) * (o(4) - o(2))) / ((bb(3) - bb(1)) * (bb(4) - bb(2)))
   endassociate
   if (ratio < 1.5_c_float) then
      ex = im_trunc((bi(3) - bi(1)) * (-0.25_c_float))
      ey = im_trunc((bi(4) - bi(2)) * (-0.25_c_float))
      bi = [bi(1) - ex, bi(2) - ey, bi(3) + ex, bi(4) + ey]
   endif
   clipped = .not. ui_item_add(ctx, bi, id)
   pressed = ui_button_behavior(ctx, bi, id, hovered, held)
   if (clipped) return
   lw = ctx%windows(w)%dl_window
   if (held) then
      col = ui_color_u32(ctx, ImGuiCol_ButtonActive)
   else
      col = ui_color_u32(ctx, ImGuiCol_ButtonHovered)
   endif
   if (hovered) call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1), bb(2), bb(3), bb(4), col, 0.0_c_float, 0_c_int)
   call ui_render_nav_cursor(ctx, bb, id, UI_NAV_CURSOR_COMPACT)
   col = ui_color_u32(ctx, ImGuiCol_Text)
   cc = [(bb(1) + bb(3)) * 0.5_c_float, (bb(2) + bb(4)) * 0.5_c_float]
   ce = ctx%font_size * 0.5_c_float * 0.7071_c_float - 1.0_c_float
   cth = 1.0_c_float * real(int(ctx%style%main_scale, int32), c_float)
   call ui_dl_add_line(ctx%windows(lw)%draw_list, cc(1) + ce, cc(2) + ce, cc(1) + (-ce), cc(2) + (-ce), col, cth, 0_c_int)
   call ui_dl_add_line(ctx%windows(lw)%draw_list, cc(1) + ce, cc(2) + (-ce), cc(1) + (-ce), cc(2) + ce, col, cth, 0_c_int)
   endfunction ui_close_button

   ! progress bar, images

   subroutine ui_progress_bar(ctx, fraction, size_x, size_y, overlay)
   !< `ProgressBar(fraction, size, overlay)`: a frame filled to the fraction, its percentage (or `overlay`) after the
   !< fill; a negative fraction (minus a time) slides a fifth of the bar across it, without text unless `overlay`.
   type(ui_context), intent(inout)        :: ctx      !< Context.
   real(c_float),    intent(in)           :: fraction !< Fraction, [0, 1] (< 0: indeterminate).
   real(c_float),    intent(in), optional :: size_x   !< Width (default -FLT_MIN: the available width).
   real(c_float),    intent(in), optional :: size_y   !< Height (default 0: the frame height).
   character(len=*), intent(in), optional :: overlay  !< Text shown (default: the percentage).
   real(c_float),    parameter            :: FILL_W = 0.2_c_float !< Indeterminate fill's width, a fraction.
   real(c_float)                          :: sa(2)    !< Size asked.
   real(c_float)                          :: sz(2)    !< Size.
   real(c_float)                          :: pos(2)   !< Position.
   real(c_float)                          :: bb(4)    !< Rect.
   real(c_float)                          :: fr       !< Fraction.
   real(c_float)                          :: n0, n1   !< Fill's range, fractions.
   real(c_float)                          :: x0, x1   !< Fill's range [pixels].
   real(c_float)                          :: os(2)    !< Overlay size.
   real(c_float)                          :: tx       !< Overlay's x.
   real(c_float)                          :: fb       !< Frame border size.
   character(len=32)                      :: buf      !< The percentage.
   type(plot_format)                      :: pf       !< Its format.
   integer(int32)                         :: nb       !< Its length.
   integer(int32)                         :: w        !< Window.
   logical                                :: indet    !< Indeterminate.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sa = [-tiny(1.0_c_float), 0.0_c_float]
   if (present(size_x)) sa(1) = size_x
   if (present(size_y)) sa(2) = size_y
   pos = ctx%windows(w)%cursor_pos
   sz = ui_calc_item_size(ctx, sa(1), sa(2), ui_calc_item_width(ctx), ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float)
   bb = [pos(1), pos(2), pos(1) + sz(1), pos(2) + sz(2)]
   call ui_item_size(ctx, sz(1), sz(2), ctx%style%frame_padding(2))
   if (.not. ui_item_add(ctx, bb, 0_int32)) return
   fr = fraction
   indet = fr < 0.0_c_float
   if (.not. indet) fr = im_saturate(fr)
   n0 = 0.0_c_float
   if (ieee_is_nan(fr)) then
      n1 = 0.0_c_float
   else
      n1 = fr
   endif
   if (indet) then
      n0 = c_fmodf(-fr, 1.0_c_float) * (1.0_c_float + FILL_W) - FILL_W
      n1 = im_saturate(n0 + FILL_W)
      n0 = im_saturate(n0)
   endif
   call ui_render_frame(ctx, bb(1), bb(2), bb(3), bb(4), ui_color_u32(ctx, ImGuiCol_FrameBg), .true., &
                        ctx%style%frame_rounding)
   fb = ctx%style%frame_border_size
   bb = [bb(1) - (-fb), bb(2) - (-fb), bb(3) + (-fb), bb(4) + (-fb)]
   x0 = bb(1) + (bb(3) - bb(1)) * n0
   x1 = bb(1) + (bb(3) - bb(1)) * n1
   if (x0 < x1) call ui_render_rect_filled_in_range_h(ctx, bb, ui_color_u32(ctx, ImGuiCol_PlotHistogram), x0, x1, &
                                                       ctx%style%frame_rounding)
   if (indet .and. .not. present(overlay)) return
   if (present(overlay)) then
      os = ui_calc_text_size(ctx, overlay)
   else
      call fmt_parse('%.0f%%', pf)
      nb = 0_int32
      buf = ''
      call fmt_real(buf, nb, pf, real(fr * 100.0_c_float + 0.01_c_float, real64))
      os = ui_calc_text_size(ctx, buf(1:nb))
   endif
   if (os(1) <= 0.0_c_float) return
   if (indet) then
      tx = (bb(1) + bb(3) - os(1)) * 0.5_c_float
   else
      tx = x1 + ctx%style%item_spacing(1)
   endif
   tx = im_clamp(tx, bb(1), bb(3) - os(1) - ctx%style%item_inner_spacing(1))
   if (present(overlay)) then
      call ui_render_text_clipped(ctx, [tx, bb(2)], bb(3:4), overlay, os, [0.0_c_float, 0.5_c_float], bb)
   else
      call ui_render_text_clipped(ctx, [tx, bb(2)], bb(3:4), buf(1:nb), os, [0.0_c_float, 0.5_c_float], bb)
   endif
   endsubroutine ui_progress_bar

   subroutine ui_image(ctx, tex_data, tex_id, size_x, size_y, uv0, uv1, bg_col, tint_col)
   !< `Image(tex_ref, size, uv0, uv1)` (`ImageWithBg(tex_ref, size, uv0, uv1, bg_col, tint_col)`): a texture's
   !< rectangle drawn at the cursor (rounded, bordered as the style's `Image*` say), on a background colour.
   type(ui_context),     intent(inout)        :: ctx         !< Context.
   type(c_ptr),          intent(in)           :: tex_data    !< `ImTextureRef._TexData` (null: a user texture).
   integer(c_long_long), intent(in)           :: tex_id      !< `ImTextureRef._TexID`.
   real(c_float),        intent(in)           :: size_x      !< Width [pixels].
   real(c_float),        intent(in)           :: size_y      !< Height [pixels].
   real(c_float),        intent(in), optional :: uv0(2)      !< Upper-left texture coordinates (default 0, 0).
   real(c_float),        intent(in), optional :: uv1(2)      !< Lower-right ones (default 1, 1).
   real(c_float),        intent(in), optional :: bg_col(4)   !< Background (default none: 0, 0, 0, 0).
   real(c_float),        intent(in), optional :: tint_col(4) !< Tint (default white).
   real(c_float)                              :: u0(2), u1(2) !< Texture coordinates.
   real(c_float)                              :: bgc(4), tc(4) !< Colours.
   real(c_float)                              :: p        !< Border padding.
   real(c_float)                              :: bb(4)    !< Rect.
   real(c_float)                              :: r        !< Rounding.
   integer(int32)                             :: w        !< Window.
   integer(int32)                             :: lw       !< Window drawn into.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   u0 = 0.0_c_float
   if (present(uv0)) u0 = uv0
   u1 = 1.0_c_float
   if (present(uv1)) u1 = uv1
   bgc = 0.0_c_float
   if (present(bg_col)) bgc = bg_col
   tc = 1.0_c_float
   if (present(tint_col)) tc = tint_col
   p = ctx%style%image_border_size
   associate(cp => ctx%windows(w)%cursor_pos)
   bb = [cp(1), cp(2), cp(1) + size_x + p * 2.0_c_float, cp(2) + size_y + p * 2.0_c_float]
   endassociate
   call ui_item_size(ctx, bb(3) - bb(1), bb(4) - bb(2))
   if (.not. ui_item_add(ctx, bb, 0_int32)) return
   lw = ctx%windows(w)%dl_window
   r = ctx%style%image_rounding
   associate(l => ctx%windows(lw)%draw_list)
   if (bgc(4) > 0.0_c_float) call ui_dl_add_rect_filled(l, bb(1) + p, bb(2) + p, bb(3) - p, bb(4) - p, &
                                                        ui_color_vec_u32(ctx, bgc), r, 0_c_int)
   if (r > 0.0_c_float) then
      call ui_dl_add_image_rounded(l, tex_data, tex_id, bb(1) + p, bb(2) + p, bb(3) - p, bb(4) - p, u0(1), u0(2), u1(1), &
                                   u1(2), ui_color_vec_u32(ctx, tc), r, 0_c_int)
   else
      call ui_dl_add_image(l, tex_data, tex_id, bb(1) + p, bb(2) + p, bb(3) - p, bb(4) - p, u0(1), u0(2), u1(1), u1(2), &
                           ui_color_vec_u32(ctx, tc))
   endif
   if (p > 0.0_c_float) call ui_dl_add_rect(l, bb(1), bb(2), bb(3), bb(4), ui_color_u32(ctx, ImGuiCol_Border), r, p, 0_c_int)
   endassociate
   endsubroutine ui_image

   function ui_image_button(ctx, str_id, tex_data, tex_id, size_x, size_y, uv0, uv1, bg_col, tint_col, flags) &
      result(pressed)
   !< `ImageButton(str_id, tex_ref, size, uv0, uv1, bg_col, tint_col)` (`ImageButtonEx`): a button framed around a
   !< texture's rectangle (the frame padding added to the size).
   type(ui_context),     intent(inout)        :: ctx         !< Context.
   character(len=*),     intent(in)           :: str_id      !< Identifier.
   type(c_ptr),          intent(in)           :: tex_data    !< `ImTextureRef._TexData`.
   integer(c_long_long), intent(in)           :: tex_id      !< `ImTextureRef._TexID`.
   real(c_float),        intent(in)           :: size_x      !< Image's width [pixels].
   real(c_float),        intent(in)           :: size_y      !< Image's height [pixels].
   real(c_float),        intent(in), optional :: uv0(2)      !< Upper-left texture coordinates (default 0, 0).
   real(c_float),        intent(in), optional :: uv1(2)      !< Lower-right ones (default 1, 1).
   real(c_float),        intent(in), optional :: bg_col(4)   !< Image's background (default none).
   real(c_float),        intent(in), optional :: tint_col(4) !< Tint (default white).
   integer(int32),       intent(in), optional :: flags       !< `ImGuiButtonFlags` (default 0).
   logical                                    :: pressed     !< Pressed.
   real(c_float)                              :: u0(2), u1(2) !< Texture coordinates.
   real(c_float)                              :: bgc(4), tc(4) !< Colours.
   real(c_float)                              :: p(2)     !< Padding.
   real(c_float)                              :: bb(4)    !< Rect.
   real(c_float)                              :: r        !< Image's rounding.
   integer(c_int32_t)                         :: col      !< Frame's colour.
   integer(int32)                             :: w        !< Window.
   integer(int32)                             :: lw       !< Window drawn into.
   integer(int32)                             :: id       !< ID.
   integer(int32)                             :: f        !< Flags.
   logical                                    :: hovered  !< Hovered.
   logical                                    :: held     !< Held.

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   id = ui_window_get_id(ctx%windows(w), str_id)
   u0 = 0.0_c_float
   if (present(uv0)) u0 = uv0
   u1 = 1.0_c_float
   if (present(uv1)) u1 = uv1
   bgc = 0.0_c_float
   if (present(bg_col)) bgc = bg_col
   tc = 1.0_c_float
   if (present(tint_col)) tc = tint_col
   f = 0_int32
   if (present(flags)) f = flags
   p = ctx%style%frame_padding
   associate(cp => ctx%windows(w)%cursor_pos)
   bb = [cp(1), cp(2), cp(1) + size_x + p(1) * 2.0_c_float, cp(2) + size_y + p(2) * 2.0_c_float]
   endassociate
   call ui_item_size(ctx, bb(3) - bb(1), bb(4) - bb(2))
   if (.not. ui_item_add(ctx, bb, id)) return
   pressed = ui_button_behavior(ctx, bb, id, hovered, held, f)
   if (held .and. hovered) then
      col = ui_color_u32(ctx, ImGuiCol_ButtonActive)
   elseif (hovered) then
      col = ui_color_u32(ctx, ImGuiCol_ButtonHovered)
   else
      col = ui_color_u32(ctx, ImGuiCol_Button)
   endif
   call ui_render_nav_cursor(ctx, bb, id)
   call ui_render_frame(ctx, bb(1), bb(2), bb(3), bb(4), col, .true., ctx%style%frame_rounding)
   lw = ctx%windows(w)%dl_window
   associate(l => ctx%windows(lw)%draw_list)
   if (bgc(4) > 0.0_c_float) call ui_dl_add_rect_filled(l, bb(1) + p(1), bb(2) + p(2), bb(3) - p(1), bb(4) - p(2), &
                                                        ui_color_vec_u32(ctx, bgc), 0.0_c_float, 0_c_int)
   r = im_max(ctx%style%frame_rounding - im_max(p(1), p(2)), ctx%style%image_rounding)
   if (r > 0.0_c_float) then
      call ui_dl_add_image_rounded(l, tex_data, tex_id, bb(1) + p(1), bb(2) + p(2), bb(3) - p(1), bb(4) - p(2), u0(1), &
                                   u0(2), u1(1), u1(2), ui_color_vec_u32(ctx, tc), r, 0_c_int)
   else
      call ui_dl_add_image(l, tex_data, tex_id, bb(1) + p(1), bb(2) + p(2), bb(3) - p(1), bb(4) - p(2), u0(1), u0(2), &
                           u1(1), u1(2), ui_color_vec_u32(ctx, tc))
   endif
   endassociate
   endfunction ui_image_button

   ! colour button

   pure subroutine ui_color_convert_hsv_to_rgb(h_in, s, v, r, g, b)
   !< `ColorConvertHSVtoRGB(h, s, v, r, g, b)`: hue, saturation and value in [0, 1] to red, green and blue.
   real(c_float), intent(in)  :: h_in    !< Hue.
   real(c_float), intent(in)  :: s       !< Saturation.
   real(c_float), intent(in)  :: v       !< Value.
   real(c_float), intent(out) :: r, g, b !< Red, green, blue.
   real(c_float)              :: h       !< Hue, sixths.
   real(c_float)              :: f, p, q, t !< Fraction, the components.
   integer(int32)             :: i       !< Sextant.

   if (s == 0.0_c_float) then
      r = v
      g = v
      b = v
      return
   endif
   h = c_fmodf(h_in, 1.0_c_float) / (60.0_c_float / 360.0_c_float)
   i = int(h, int32)
   f = h - real(i, c_float)
   p = v * (1.0_c_float - s)
   q = v * (1.0_c_float - s * f)
   t = v * (1.0_c_float - s * (1.0_c_float - f))
   select case (i)
   case (0)
      r = v ; g = t ; b = p
   case (1)
      r = q ; g = v ; b = p
   case (2)
      r = p ; g = v ; b = t
   case (3)
      r = p ; g = q ; b = v
   case (4)
      r = t ; g = p ; b = v
   case default
      r = v ; g = p ; b = q
   endselect
   endsubroutine ui_color_convert_hsv_to_rgb

   recursive function ui_color_button(ctx, desc_id, col, flags, size_x, size_y) result(pressed)
   !< `ColorButton(desc_id, col, flags, size)`: a swatch of the colour (an alpha below 1 over a checkerboard, or half
   !< of it opaque with `AlphaPreviewHalf`), its border; a button. Not dimmed by a disabled block. Dragged (unless
   !< `NoDragDrop`) it is a drag and drop source of the payload `_COL4F` (`_COL3F` with `NoAlpha`), its preview the
   !< swatch and `Color`; resting on it shows the colour's tooltip (`ColorTooltip`, unless `NoTooltip`).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: desc_id !< Identifier (and the tooltip's text, up to `##`).
   real(c_float),    intent(in)           :: col(4)  !< Colour, r, g, b, a (h, s, v, a with `InputHSV`).
   integer(int32),   intent(in), optional :: flags   !< `ImGuiColorEditFlags` (default 0).
   real(c_float),    intent(in), optional :: size_x  !< Width (default 0: the frame height).
   real(c_float),    intent(in), optional :: size_y  !< Height (default 0: the frame height).
   logical                                :: pressed !< Pressed.
   real(c_float)                          :: dsz     !< Default size.
   real(c_float)                          :: sz(2)   !< Size.
   real(c_float)                          :: bb(4)   !< Rect.
   real(c_float)                          :: rgb(4)  !< Colour as RGB.
   real(c_float)                          :: opq(4)  !< Without its alpha.
   real(c_float)                          :: src(4)  !< Colour shown.
   real(c_float)                          :: grid    !< Checkerboard's step.
   real(c_float)                          :: rnd     !< Rounding.
   real(c_float)                          :: mid     !< Half's abscissa.
   real(c_float)                          :: kept_alpha !< The style's alpha kept.
   real(c_float)                          :: kept_text(4) !< The text colour kept.
   integer(int32)                         :: f       !< Flags.
   integer(int32)                         :: w       !< Window.
   integer(int32)                         :: lw      !< Window drawn into.
   integer(int32)                         :: id      !< ID.
   logical                                :: mixed   !< Mixed value.
   logical                                :: dis     !< In a disabled block.
   logical                                :: hovered !< Hovered.
   logical                                :: held    !< Held.
   logical                                :: dd      !< Payload accepted (unused).
   integer(int8)                          :: bytes(16) !< The colour's bytes.

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   f = 0_int32
   if (present(flags)) f = flags
   id = ui_window_get_id(ctx%windows(w), desc_id)
   dsz = ui_get_frame_height(ctx)
   sz = dsz
   if (present(size_x)) then
      if (size_x /= 0.0_c_float) sz(1) = size_x
   endif
   if (present(size_y)) then
      if (size_y /= 0.0_c_float) sz(2) = size_y
   endif
   associate(cp => ctx%windows(w)%cursor_pos)
   bb = [cp(1), cp(2), cp(1) + sz(1), cp(2) + sz(2)]
   endassociate
   if (sz(2) >= dsz) then
      call ui_item_size(ctx, bb(3) - bb(1), bb(4) - bb(2), ctx%style%frame_padding(2))
   else
      call ui_item_size(ctx, bb(3) - bb(1), bb(4) - bb(2), 0.0_c_float)
   endif
   if (.not. ui_item_add(ctx, bb, id)) return
   pressed = ui_button_behavior(ctx, bb, id, hovered, held)
   if (iand(f, ior(ImGuiColorEditFlags_NoAlpha, ImGuiColorEditFlags_AlphaOpaque)) /= 0_int32) &
      f = iand(f, not(ior(ImGuiColorEditFlags_AlphaNoBg, ImGuiColorEditFlags_AlphaPreviewHalf)))
   rgb = col
   if (iand(f, ImGuiColorEditFlags_InputHSV) /= 0_int32) call ui_color_convert_hsv_to_rgb(col(1), col(2), col(3), rgb(1), &
                                                                                          rgb(2), rgb(3))
   opq = [rgb(1), rgb(2), rgb(3), 1.0_c_float]
   grid = im_min(sz(1), sz(2)) / 2.99_c_float
   rnd = im_min(ctx%style%frame_rounding, grid * 0.5_c_float)
   mixed = iand(ctx%last_item_flags, ImGuiItemFlags_MixedValue) /= 0_int32
   kept_alpha = ctx%style%alpha
   dis = iand(ctx%current_item_flags, ImGuiItemFlags_Disabled) /= 0_int32 .and. ctx%disabled_stack_size > 0_int32
   if (dis) ctx%style%alpha = ctx%disabled_alpha_backup
   lw = ctx%windows(w)%dl_window
   if (mixed) then
      call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1), bb(2), bb(3), bb(4), ui_color_u32(ctx, ImGuiCol_FrameBg), &
                                 rnd, 0_c_int)
      kept_text = ctx%style%colors(:, ImGuiCol_Text)
      ctx%style%colors(:, ImGuiCol_Text) = ctx%style%colors(:, ImGuiCol_TextDisabled)
      call ui_render_text_clipped(ctx, [bb(1), bb(2) + ctx%style%frame_padding(2)], bb(3:4), '-', &
                                  align=[0.5_c_float, 0.0_c_float])
      ctx%style%colors(:, ImGuiCol_Text) = kept_text
   elseif (iand(f, ImGuiColorEditFlags_AlphaPreviewHalf) /= 0_int32 .and. rgb(4) < 1.0_c_float) then
      mid = im_round((bb(1) + bb(3)) * 0.5_c_float)
      if (iand(f, ImGuiColorEditFlags_AlphaNoBg) == 0_int32) then
         call ui_render_color_rect_with_alpha_checkerboard(ctx, [bb(1) + grid, bb(2)], bb(3:4), ui_color_convert_u32(rgb), &
                                                           ctx%style%alpha, grid, [-grid, 0.0_c_float], rnd, &
                                                           ImDrawFlags_RoundRight)
      else
         call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1) + grid, bb(2), bb(3), bb(4), ui_color_vec_u32(ctx, rgb), &
                                    rnd, ImDrawFlags_RoundRight)
      endif
      call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1), bb(2), mid, bb(4), ui_color_vec_u32(ctx, opq), rnd, &
                                 ImDrawFlags_RoundLeft)
   else
      src = rgb
      if (iand(f, ImGuiColorEditFlags_AlphaOpaque) /= 0_int32) src = opq
      if (src(4) < 1.0_c_float .and. iand(f, ImGuiColorEditFlags_AlphaNoBg) == 0_int32) then
         call ui_render_color_rect_with_alpha_checkerboard(ctx, bb(1:2), bb(3:4), ui_color_convert_u32(src), &
                                                           ctx%style%alpha, grid, [0.0_c_float, 0.0_c_float], rnd, 0_c_int)
      else
         call ui_dl_add_rect_filled(ctx%windows(lw)%draw_list, bb(1), bb(2), bb(3), bb(4), ui_color_vec_u32(ctx, src), rnd, &
                                    0_c_int)
      endif
   endif
   if (dis) ctx%style%alpha = kept_alpha
   call ui_render_nav_cursor(ctx, bb, id)
   if (iand(f, ImGuiColorEditFlags_NoBorder) == 0_int32) then
      if (ctx%style%frame_border_size > 0.0_c_float) then
         call ui_render_frame_border(ctx, bb(1), bb(2), bb(3), bb(4), rnd)
      else
         call ui_dl_add_rect(ctx%windows(lw)%draw_list, bb(1), bb(2), bb(3), bb(4), ui_color_u32(ctx, ImGuiCol_FrameBg), rnd, &
                             1.0_c_float * real(int(ctx%style%main_scale, int32), c_float), 0_c_int)
      endif
   endif
   ! drag and drop source (P22)
   if (ctx%active_id == id .and. iand(f, ImGuiColorEditFlags_NoDragDrop) == 0_int32) then
      if (ui_begin_drag_drop_source(ctx)) then
         bytes = transfer(rgb, bytes)
         if (iand(f, ImGuiColorEditFlags_NoAlpha) /= 0_int32) then
            dd = ui_set_drag_drop_payload(ctx, '_COL3F', bytes(1:12), ImGuiCond_Once)
         else
            dd = ui_set_drag_drop_payload(ctx, '_COL4F', bytes(1:16), ImGuiCond_Once)
         endif
         call ui_push_item_flag(ctx, ImGuiItemFlags_MixedValue, .false.)
         dd = ui_color_button(ctx, desc_id, col, f)
         call ui_pop_item_flag(ctx)
         call ui_same_line(ctx)
         call ui_text_item(ctx, 'Color')
         call ui_end_drag_drop_source(ctx)
      endif
   endif
   ! tooltip (P22)
   if (iand(f, ImGuiColorEditFlags_NoTooltip) == 0_int32 .and. hovered) then
      if (ui_is_item_hovered(ctx, ImGuiHoveredFlags_ForTooltip)) &
         call ui_color_tooltip(ctx, desc_id, col, &
                               iand(f, ior(ImGuiColorEditFlags_InputMask_, ImGuiColorEditFlags_AlphaMask_)))
   endif
   endfunction ui_color_button

   recursive subroutine ui_color_tooltip(ctx, text, col, flags)
   !< `ColorTooltip(text, col, flags)`: a tooltip (replacing the one before) of the text (up to `##`, then a separator),
   !< a swatch three lines high and the colour's hexadecimal, byte and float values (or its HSV floats).
   type(ui_context), intent(inout) :: ctx    !< Context.
   character(len=*), intent(in)    :: text   !< Text.
   real(c_float),    intent(in)    :: col(4) !< Colour (the alpha unused with `NoAlpha`).
   integer(int32),   intent(in)    :: flags  !< `ImGuiColorEditFlags` (input and alpha ones).
   real(c_float)                   :: sz     !< Swatch's side.
   real(c_float)                   :: cf(4)  !< Colour shown.
   integer(int32)                  :: c8(4)  !< Bytes.
   integer(int32)                  :: n      !< Text shown.
   logical                         :: pr     !< The swatch pressed (unused).
   logical                         :: no_alpha !< `NoAlpha`.
   character(len=160)              :: buf    !< Text.
   integer(int32)                  :: nb     !< Its length.

   if (.not. ui_begin_tooltip_ex(ctx, UI_TOOLTIP_OVERRIDE_PREVIOUS, 0_int32)) return
   n = ui_find_rendered_text_end(text)
   if (n > 0_int32) then
      call ui_text_item(ctx, text(1:n))
      call ui_separator(ctx)
   endif
   no_alpha = iand(flags, ImGuiColorEditFlags_NoAlpha) /= 0_int32
   sz = ctx%font_size * 3.0_c_float + ctx%style%frame_padding(2) * 2.0_c_float
   cf = col
   if (no_alpha) cf(4) = 1.0_c_float
   c8 = [int(im_saturate(col(1)) * 255.0_c_float + 0.5_c_float, int32), &
         int(im_saturate(col(2)) * 255.0_c_float + 0.5_c_float, int32), &
         int(im_saturate(col(3)) * 255.0_c_float + 0.5_c_float, int32), 255_int32]
   if (.not. no_alpha) c8(4) = int(im_saturate(col(4)) * 255.0_c_float + 0.5_c_float, int32)
   call ui_push_item_flag(ctx, ImGuiItemFlags_MixedValue, .false.)
   pr = ui_color_button(ctx, '##preview', cf, &
                        ior(iand(flags, ior(ImGuiColorEditFlags_InputMask_, ImGuiColorEditFlags_AlphaMask_)), &
                            ImGuiColorEditFlags_NoTooltip), sz, sz)
   call ui_pop_item_flag(ctx)
   call ui_same_line(ctx)
   buf = ''
   nb = 0_int32
   if (iand(flags, ImGuiColorEditFlags_InputRGB) /= 0_int32 .or. iand(flags, ImGuiColorEditFlags_InputMask_) == 0_int32) then
      if (no_alpha) then
         call put(buf, nb, '#' // hex2(c8(1)) // hex2(c8(2)) // hex2(c8(3)) // achar(10) // 'R: ' // itoa(c8(1)) // &
                  ', G: ' // itoa(c8(2)) // ', B: ' // itoa(c8(3)) // achar(10) // '(')
         call put_f3(buf, nb, col(1:3))
         call put(buf, nb, ')')
      else
         call put(buf, nb, '#' // hex2(c8(1)) // hex2(c8(2)) // hex2(c8(3)) // hex2(c8(4)) // achar(10) // 'R:' // &
                  itoa(c8(1)) // ', G:' // itoa(c8(2)) // ', B:' // itoa(c8(3)) // ', A:' // itoa(c8(4)) // achar(10) // '(')
         call put_f3(buf, nb, col(1:4))
         call put(buf, nb, ')')
      endif
   elseif (iand(flags, ImGuiColorEditFlags_InputHSV) /= 0_int32) then
      call put(buf, nb, 'H: ')
      call put_f3(buf, nb, col(1:1))
      call put(buf, nb, ', S: ')
      call put_f3(buf, nb, col(2:2))
      call put(buf, nb, ', V: ')
      call put_f3(buf, nb, col(3:3))
      if (.not. no_alpha) then
         call put(buf, nb, ', A: ')
         call put_f3(buf, nb, col(4:4))
      endif
   endif
   if (nb > 0_int32) call ui_text_item(ctx, buf(1:nb), UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT)
   call ui_end_tooltip(ctx)
   contains
      pure function hex2(v) result(h)
      !< `%02X`.
      integer(int32), intent(in) :: v !< Byte.
      character(len=2)           :: h !< Hexadecimal digits.
      character(len=16), parameter :: D = '0123456789ABCDEF' !< Digits.

      h = D(ishft(iand(v, 255_int32), -4) + 1:ishft(iand(v, 255_int32), -4) + 1) // D(iand(v, 15_int32) + 1:iand(v, 15_int32) + 1)
      endfunction hex2

      pure function itoa(v) result(t)
      !< `%d`.
      integer(int32), intent(in)    :: v !< Value.
      character(len=:), allocatable :: t !< Text.
      character(len=12)             :: b !< Buffer.

      write(b, '(I0)') v
      t = trim(b)
      endfunction itoa

      pure subroutine put(b, m, t)
      !< Text appended.
      character(len=*), intent(inout) :: b !< Buffer.
      integer(int32),   intent(inout) :: m !< Its length.
      character(len=*), intent(in)    :: t !< Text.

      b(m + 1:m + len(t)) = t
      m = m + len(t, kind=int32)
      endsubroutine put

      pure subroutine put_f3(b, m, v)
      !< Floats as `%.3f`, separated by `, `.
      character(len=*), intent(inout) :: b    !< Buffer.
      integer(int32),   intent(inout) :: m    !< Its length.
      real(c_float),    intent(in)    :: v(:) !< Values.
      type(plot_format)               :: pf   !< Format.
      integer(int32)                  :: k    !< Counter.

      call fmt_parse('%.3f', pf)
      do k = 1_int32, size(v, kind=int32)
         if (k > 1_int32) call put(b, m, ', ')
         call fmt_real(b, m, pf, real(v(k), real64))
      enddo
      endsubroutine put_f3
   endsubroutine ui_color_tooltip
endmodule figure_ui_widgets_basic
