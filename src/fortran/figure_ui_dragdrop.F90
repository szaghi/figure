!< figure_ui_dragdrop, the core's drag and drop: sources, payloads, targets, the target's highlight.
module figure_ui_dragdrop
!< figure_ui_dragdrop, the core's drag and drop: sources, payloads, targets, the target's highlight.
!<
!< szaghi/figure#15 P22, Implementation B of the core, over figure_ui_window: Dear ImGui 1.93's imgui.cpp section DRAG
!< AND DROP. The state is figure_ui_context's (`ctx%drag_drop_*`, the payload `ctx%dd_payload_*`: its type, at most 32
!< characters, and its bytes copied); `NewFrame` keeps last frame's acceptance and `EndFrame` clears a payload delivered
!< or whose source stopped (its button released, or not submitted with `PayloadAutoExpire`), and shows `...` as the
!< preview of a source no longer submitted (figure_ui_window).
!<
!< - `ui_begin_drag_drop_source` (`BeginDragDropSource(flags)`): true while the last item (active, held by the mouse
!<   button that activated it; an item without ID with `SourceAllowNullID`, its ID from its rect) is dragged past the
!<   threshold; the preview's tooltip begun (`##Tooltip_DragDrop_%02d` off the mouse, its background at 60%), unless
!<   `SourceNoPreviewTooltip` (or hidden when the target asks it with `AcceptNoPreviewTooltip`); the source not hovered
!<   (unless `SourceNoDisableHover`); then `ui_set_drag_drop_payload` once and `ui_end_drag_drop_source`;
!< - `ui_set_drag_drop_payload` (`SetDragDropPayload(type, data, size, cond)`: copied at every call with
!<   `ImGuiCond_Always`, the first only with `ImGuiCond_Once`; true when a target accepted it this frame or the last);
!< - `ui_begin_drag_drop_target` (`BeginDragDropTarget`: the last item, hovered with a payload dragged over the window
!<   hovered (its display rect, an item without ID given one from its rect, not the source itself),
!<   `ui_begin_drag_drop_target_custom` (a rect and an ID), `ui_accept_drag_drop_payload` (`AcceptDragDropPayload(type,
!<   flags)`: the smallest target under the mouse takes it; the target's highlight drawn from the second frame
!<   (`RenderDragDropTargetRectForItem`: `DragDropTargetBg` filled, a `DragDropTarget` border, padded and clipped);
!<   true on the delivery, the button released over it, or before with `AcceptBeforeDelivery`; the data in
!<   `ctx%dd_payload_data(1:ctx%dd_payload_data_size)`), `ui_end_drag_drop_target` (a delivered payload cleared);
!< - `ui_get_drag_drop_payload` (`GetDragDropPayload() != NULL`), `ui_is_drag_drop_payload_being_accepted`.
!<
!< Not modelled: Escape cancelling a drag (the keyboard's shortcuts, P23); the docking's payloads (P24); a target over a
!< whole viewport (`BeginDragDropTargetViewport`).
use, intrinsic :: iso_c_binding, only : c_float, c_int
use, intrinsic :: iso_fortran_env, only : int8, int32
use figure_cimgui_enums, only : ImGuiDragDropFlags_SourceNoPreviewTooltip, ImGuiDragDropFlags_SourceNoDisableHover,  &
                                ImGuiDragDropFlags_SourceAllowNullID, ImGuiDragDropFlags_SourceExtern,               &
                                ImGuiDragDropFlags_AcceptBeforeDelivery, ImGuiDragDropFlags_AcceptNoDrawDefaultRect, &
                                ImGuiDragDropFlags_AcceptNoPreviewTooltip, ImGuiCond_Always, ImGuiCond_Once,          &
                                ImGuiCol_DragDropTarget, ImGuiCol_DragDropTargetBg
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_rect, ui_dl_add_rect_filled, ui_dl_pop_clip_rect, ui_dl_push_clip_rect_fullscreen
use figure_ui_hash, only : ui_hash_str
use figure_ui_idstack, only : ids_top
use figure_ui_render, only : ui_color_u32
use figure_ui_window, only : ui_begin_tooltip, ui_begin_tooltip_hidden, ui_end_tooltip

implicit none
private
public :: ui_begin_drag_drop_source, ui_set_drag_drop_payload, ui_end_drag_drop_source
public :: ui_begin_drag_drop_target, ui_begin_drag_drop_target_custom, ui_accept_drag_drop_payload
public :: ui_end_drag_drop_target, ui_get_drag_drop_payload, ui_is_drag_drop_payload_being_accepted

contains
   function ui_begin_drag_drop_source(ctx, flags) result(begun)
   !< `BeginDragDropSource(flags)`: the last item dragged as a source; true while it is (then the payload, the preview,
   !< `ui_end_drag_drop_source`).
   type(ui_context), intent(inout)        :: ctx    !< Context.
   integer(int32),   intent(in), optional :: flags  !< `ImGuiDragDropFlags`.
   logical                                :: begun  !< A drag is on.
   integer(int32)                         :: f      !< Flags.
   integer(int32)                         :: w      !< Window (0: an external source).
   integer(int32)                         :: mb     !< Mouse button.
   integer(int32)                         :: source_id, source_parent_id !< The source's IDs.
   logical                                :: drag_active !< Dragged past the threshold.
   logical                                :: is_hovered  !< An item without ID hovered.
   real(c_float)                          :: rect(4) !< The last item's rect, copied (a hover can change it).
   logical                                :: shown  !< The tooltip's Begin.

   begun = .false.
   f = 0_int32
   if (present(flags)) f = flags
   w = ctx%current_window
   mb = 0_int32
   source_parent_id = 0_int32
   if (iand(f, ImGuiDragDropFlags_SourceExtern) == 0_int32) then
      source_id = ctx%last_item_id
      if (source_id /= 0_int32) then
         ! the common path: an item with an ID, active
         if (ctx%active_id /= source_id) return
         if (ctx%active_id_mouse_button /= -1_int32) mb = ctx%active_id_mouse_button
         if (.not. ctx%io%mouse_down(mb) .or. ctx%windows(w)%skip_items) return
         ctx%active_id_allow_overlap = .false.
      else
         ! an item without an ID: one made from its rect
         if (.not. ctx%io%mouse_down(mb) .or. ctx%windows(w)%skip_items) return
         if (iand(ctx%last_item_status, UI_ISF_HOVERED_RECT) == 0_int32 .and. &
             (ctx%active_id == 0_int32 .or. ctx%active_id_window /= w)) return
         if (iand(f, ImGuiDragDropFlags_SourceAllowNullID) == 0_int32) return
         source_id = ui_window_get_id_from_rect(ctx%windows(w), ctx%last_item_rect)
         ctx%last_item_id = source_id
         call ui_keep_alive_id(ctx, source_id)
         rect = ctx%last_item_rect
         is_hovered = ui_item_hoverable(ctx, rect, source_id, (ctx%last_item_flags))
         if (is_hovered .and. ctx%io%mouse_clicked(mb)) then
            call ui_set_active_id(ctx, source_id, w)
            call ui_focus_window(ctx, w)
         endif
         if (ctx%active_id == source_id) ctx%active_id_allow_overlap = is_hovered
      endif
      if (ctx%active_id /= source_id) return
      source_parent_id = ids_top(ctx%windows(w)%ids)
      drag_active = ui_is_mouse_dragging(ctx, mb)
      ctx%active_id_using_all_keys = .true. ! SetActiveIdUsingAllKeyboardKeys
   else
      w = 0_int32
      source_id = ui_hash_str('#SourceExtern', 0_int32)
      drag_active = .true.
      mb = -1_int32
      if (ctx%io%mouse_down(0)) mb = 0_int32
      call ui_keep_alive_id(ctx, source_id)
      call ui_set_active_id(ctx, source_id, 0_int32)
   endif
   if (.not. drag_active) return
   if (.not. ctx%drag_drop_active) then
      call ui_clear_drag_drop(ctx)
      ctx%dd_payload_source_id = source_id
      ctx%dd_payload_source_parent_id = source_parent_id
      ctx%drag_drop_active = .true.
      ctx%drag_drop_source_flags = f
      ctx%drag_drop_mouse_button = mb
      if (ctx%dd_payload_source_id == ctx%active_id) ctx%active_id_no_clear_on_focus_loss = .true.
   endif
   ctx%drag_drop_source_frame_count = ctx%frame_count
   ctx%drag_drop_within_source = .true.
   if (iand(f, ImGuiDragDropFlags_SourceNoPreviewTooltip) == 0_int32) then
      if (ctx%drag_drop_accept_id_prev /= 0_int32 .and. &
          iand(ctx%drag_drop_accept_flags_prev, ImGuiDragDropFlags_AcceptNoPreviewTooltip) /= 0_int32) then
         shown = ui_begin_tooltip_hidden(ctx)
      else
         shown = ui_begin_tooltip(ctx)
      endif
   endif
   if (iand(f, ImGuiDragDropFlags_SourceNoDisableHover) == 0_int32 .and. iand(f, ImGuiDragDropFlags_SourceExtern) == 0_int32) &
      ctx%last_item_status = iand(ctx%last_item_status, not(UI_ISF_HOVERED_RECT))
   begun = .true.
   endfunction ui_begin_drag_drop_source

   subroutine ui_end_drag_drop_source(ctx)
   !< `EndDragDropSource()`: the preview's tooltip ended; a drag without a payload discarded.
   type(ui_context), intent(inout) :: ctx !< Context.

   if (iand(ctx%drag_drop_source_flags, ImGuiDragDropFlags_SourceNoPreviewTooltip) == 0_int32) call ui_end_tooltip(ctx)
   if (ctx%dd_payload_data_frame_count == -1_int32) call ui_clear_drag_drop(ctx)
   ctx%drag_drop_within_source = .false.
   endsubroutine ui_end_drag_drop_source

   function ui_set_drag_drop_payload(ctx, data_type, data, cond) result(accepted)
   !< `SetDragDropPayload(type, data, size, cond)`: the payload's type and bytes (copied with `ImGuiCond_Always`, the
   !< default, or the first time with `ImGuiCond_Once`); true when a target accepted it this frame or the last.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: data_type !< Type (at most 31 characters kept, as `ImStrncpy` into 32).
   integer(int8),    intent(in)           :: data(:)   !< Bytes (none: no data).
   integer(int32),   intent(in), optional :: cond      !< `ImGuiCond` (0: Always).
   logical                                :: accepted  !< Accepted.
   integer(int32)                         :: c         !< Condition.
   integer(int32)                         :: n         !< Bytes.
   integer(int8), allocatable             :: grown(:)  !< Buffer grown.

   c = ImGuiCond_Always
   if (present(cond)) then
      if (cond /= 0_int32) c = cond
   endif
   if (c == ImGuiCond_Always .or. ctx%dd_payload_data_frame_count == -1_int32) then
      ctx%dd_payload_data_type = data_type(1:min(len(data_type), 31))
      n = size(data, kind=int32)
      if (.not. allocated(ctx%dd_payload_data)) allocate(ctx%dd_payload_data(max(64_int32, n)))
      if (size(ctx%dd_payload_data, kind=int32) < n) then
         allocate(grown(max(n, 2_int32 * size(ctx%dd_payload_data, kind=int32))))
         call move_alloc(grown, ctx%dd_payload_data)
      endif
      ctx%dd_payload_data = 0_int8
      if (n > 0_int32) ctx%dd_payload_data(1:n) = data
      ctx%dd_payload_data_size = n
   endif
   ctx%dd_payload_data_frame_count = ctx%frame_count
   accepted = ctx%drag_drop_accept_frame_count == ctx%frame_count .or. &
              ctx%drag_drop_accept_frame_count == ctx%frame_count - 1_int32
   endfunction ui_set_drag_drop_payload

   function ui_begin_drag_drop_target_custom(ctx, bb, id) result(begun)
   !< `BeginDragDropTargetCustom(bb, id)`: a rect of an ID as a target while a payload is dragged over it.
   type(ui_context), intent(inout) :: ctx   !< Context.
   real(c_float),    intent(in)    :: bb(4) !< Rect.
   integer(int32),   intent(in)    :: id    !< ID (not 0).
   logical                         :: begun !< `ui_end_drag_drop_target` follows.
   integer(int32)                  :: w     !< Window.
   integer(int32)                  :: hw    !< Hovered window under the moving one.

   begun = .false.
   if (.not. ctx%drag_drop_active) return
   w = ctx%current_window
   hw = ctx%hovered_window_under_moving
   if (hw == 0_int32) return
   if (root_dock_tree(ctx, w) /= root_dock_tree(ctx, hw)) return
   if (.not. ui_is_mouse_hovering_rect(ctx, bb(1), bb(2), bb(3), bb(4)) .or. id == ctx%dd_payload_source_id) return
   if (ctx%windows(w)%skip_items) return
   ctx%drag_drop_target_rect = bb
   ctx%drag_drop_target_clip_rect = ctx%windows(w)%clip_rect
   ctx%drag_drop_target_id = id
   ctx%drag_drop_within_target = .true.
   begun = .true.
   endfunction ui_begin_drag_drop_target_custom

   function ui_begin_drag_drop_target(ctx) result(begun)
   !< `BeginDragDropTarget()`: the last item as a target while a payload is dragged over it.
   type(ui_context), intent(inout) :: ctx   !< Context.
   logical                         :: begun !< `ui_end_drag_drop_target` follows.
   integer(int32)                  :: w     !< Window.
   integer(int32)                  :: hw    !< Hovered window under the moving one.
   integer(int32)                  :: id    !< Target ID.
   real(c_float)                   :: r(4)  !< Display rect.

   begun = .false.
   if (.not. ctx%drag_drop_active) return
   w = ctx%current_window
   if (iand(ctx%last_item_status, UI_ISF_HOVERED_RECT) == 0_int32) return
   hw = ctx%hovered_window_under_moving
   if (hw == 0_int32) return
   if (root_dock_tree(ctx, w) /= root_dock_tree(ctx, hw) .or. ctx%windows(w)%skip_items) return
   r = ctx%last_item_rect
   if (iand(ctx%last_item_status, UI_ISF_HAS_DISPLAY_RECT) /= 0_int32) r = ctx%last_item_display_rect
   id = ctx%last_item_id
   if (id == 0_int32) then
      id = ui_window_get_id_from_rect(ctx%windows(w), r)
      call ui_keep_alive_id(ctx, id)
   endif
   if (ctx%dd_payload_source_id == id) return
   ctx%drag_drop_target_rect = r
   if (iand(ctx%last_item_status, UI_ISF_HAS_CLIP_RECT) /= 0_int32) then
      ctx%drag_drop_target_clip_rect = ctx%last_item_clip_rect
   else
      ctx%drag_drop_target_clip_rect = ctx%windows(w)%clip_rect
   endif
   ctx%drag_drop_target_id = id
   ctx%drag_drop_within_target = .true.
   begun = .true.
   endfunction ui_begin_drag_drop_target

   pure function ui_is_drag_drop_payload_being_accepted(ctx) result(yes)
   !< `IsDragDropPayloadBeingAccepted()`.
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< A target accepted the payload last frame.

   yes = ctx%drag_drop_active .and. ctx%drag_drop_accept_id_prev /= 0_int32
   endfunction ui_is_drag_drop_payload_being_accepted

   function ui_accept_drag_drop_payload(ctx, data_type, flags) result(accepted)
   !< `AcceptDragDropPayload(type, flags) != NULL`: the payload of a type (any type: '') taken by the target when it is
   !< the smallest under the mouse; its highlight drawn from the second frame; true on the delivery (or before it with
   !< `AcceptBeforeDelivery`): the data in `ctx%dd_payload_data(1:ctx%dd_payload_data_size)`.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: data_type !< Type ('': any).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiDragDropFlags`.
   logical                                :: accepted  !< The payload is delivered (or peeked).
   integer(int32)                         :: f         !< Flags.
   real(c_float)                          :: r(4)      !< Target rect.
   real(c_float)                          :: r_surface !< Its surface.
   logical                                :: was_accepted_previously !< Accepted last frame.

   accepted = .false.
   f = 0_int32
   if (present(flags)) f = flags
   if (len(data_type) > 0) then ! IsDataType
      if (ctx%dd_payload_data_frame_count == -1_int32) return
      if (ctx%dd_payload_data_type /= data_type(1:min(len(data_type), 31))) return
   endif
   was_accepted_previously = ctx%drag_drop_accept_id_prev == ctx%drag_drop_target_id
   r = ctx%drag_drop_target_rect
   r_surface = (r(3) - r(1)) * (r(4) - r(2))
   if (r_surface > ctx%drag_drop_accept_id_curr_rect_surface) return
   ctx%drag_drop_accept_flags_curr = f
   ctx%drag_drop_accept_id_curr = ctx%drag_drop_target_id
   ctx%drag_drop_accept_id_curr_rect_surface = r_surface
   ctx%dd_payload_preview = was_accepted_previously
   f = ior(f, iand(ctx%drag_drop_source_flags, ImGuiDragDropFlags_AcceptNoDrawDefaultRect))
   if (ctx%dd_payload_preview .and. iand(f, ImGuiDragDropFlags_AcceptNoDrawDefaultRect) == 0_int32) &
      call render_drag_drop_target_rect_for_item(ctx, r)
   ctx%drag_drop_accept_frame_count = ctx%frame_count
   if (iand(ctx%drag_drop_source_flags, ImGuiDragDropFlags_SourceExtern) /= 0_int32 .and. &
       ctx%drag_drop_mouse_button == -1_int32) then
      ctx%dd_payload_delivery = was_accepted_previously .and. ctx%drag_drop_source_frame_count < ctx%frame_count
   else
      ctx%dd_payload_delivery = was_accepted_previously
      if (ctx%dd_payload_delivery) ctx%dd_payload_delivery = .not. ctx%io%mouse_down(ctx%drag_drop_mouse_button)
   endif
   if (.not. ctx%dd_payload_delivery .and. iand(f, ImGuiDragDropFlags_AcceptBeforeDelivery) == 0_int32) return
   accepted = .true.
   endfunction ui_accept_drag_drop_payload

   subroutine render_drag_drop_target_rect_for_item(ctx, bb)
   !< `RenderDragDropTargetRectForItem(bb)`: the target's rect clipped, padded, filled and bordered (full screen clip when
   !< it overflows the window's).
   type(ui_context), intent(inout) :: ctx   !< Context.
   real(c_float),    intent(in)    :: bb(4) !< Target rect.
   real(c_float)                   :: d(4)  !< Rect displayed.
   real(c_float)                   :: pad   !< Padding.
   integer(int32)                  :: w     !< Window.
   logical                         :: push  !< Clip to the full screen.

   w = ctx%current_window
   d = bb
   call rect_clip_with(d, ctx%drag_drop_target_clip_rect)
   pad = ctx%style%drag_drop_target_padding
   d = [d(1) - pad, d(2) - pad, d(3) + pad, d(4) + pad]
   associate(c => ctx%windows(w)%clip_rect)
   push = .not. (d(1) >= c(1) .and. d(2) >= c(2) .and. d(3) <= c(3) .and. d(4) <= c(4))
   endassociate
   associate(l => ctx%windows(ctx%windows(w)%dl_window)%draw_list)
   if (push) call ui_dl_push_clip_rect_fullscreen(l)
   call ui_dl_add_rect_filled(l, d(1), d(2), d(3), d(4), ui_color_u32(ctx, ImGuiCol_DragDropTargetBg), &
                              ctx%style%drag_drop_target_rounding, 0_c_int)
   call ui_dl_add_rect(l, d(1), d(2), d(3), d(4), ui_color_u32(ctx, ImGuiCol_DragDropTarget), &
                       ctx%style%drag_drop_target_rounding, ctx%style%drag_drop_target_border_size, 0_c_int)
   if (push) call ui_dl_pop_clip_rect(l)
   endassociate
   endsubroutine render_drag_drop_target_rect_for_item

   function ui_get_drag_drop_payload(ctx) result(yes)
   !< `GetDragDropPayload() != NULL`: a payload is being dragged (its type `ctx%dd_payload_data_type`).
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< A payload is dragged.

   yes = ctx%drag_drop_active .and. ctx%dd_payload_data_frame_count /= -1_int32
   endfunction ui_get_drag_drop_payload

   subroutine ui_end_drag_drop_target(ctx)
   !< `EndDragDropTarget()`: a payload delivered is cleared.
   type(ui_context), intent(inout) :: ctx !< Context.

   ctx%drag_drop_within_target = .false.
   if (ctx%dd_payload_delivery) call ui_clear_drag_drop(ctx)
   endsubroutine ui_end_drag_drop_target
endmodule figure_ui_dragdrop
