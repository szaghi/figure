!< figure_ui_widgets_number, the core's numeric fields: `InputScalar` and its forms, with their step buttons.
module figure_ui_widgets_number
!< figure_ui_widgets_number, the core's numeric fields: `InputScalar` and its forms, with their step buttons.
!<
!< szaghi/figure#15 P20, Implementation B of the core: Dear ImGui 1.93's `InputScalar` and `InputScalarN`
!< (imgui_widgets.cpp) over figure_ui_widgets_text's `InputText` and figure_ui_scalar_format's data type helpers, for
!< the data types FIGURE uses, the value's kind: `int32` (`S32`), `int64` (`S64`), `real32` (`Float`), `real64`
!< (`Double`):
!<
!< - `ui_input_scalar` (`InputScalar`), `ui_input_scalar_n` (`InputScalarN`: a field per component on a line, the item
!<   width split by `PushMultiItemsWidths`, each component's index pushed as its ID, the label after them), generic
!<   over the kind; the step and the fast step optional (absent: Dear ImGui's `NULL`, no buttons and no fast step);
!< - the typed forms with Dear ImGui's defaults: `ui_input_int` (step 1, fast step 100, `%d`, or `%08X` with
!<   `CharsHexadecimal`), `ui_input_int2`/`3`/`4`, `ui_input_float` (no step, `%.3f`), `ui_input_float2`/`3`/`4`,
!<   `ui_input_double` (no step, `%.6f`); a step or a fast step that is not positive is none, as Dear ImGui's.
!<
!< The field shows the value printed with its format (`DataTypeFormatString`, figure_ui_scalar_format, K4) in a
!< 64-byte text, edited by an `InputText` with `AutoSelectAll` and the internal `LocalizeDecimalPoint` added to the
!< caller's flags (`EnterReturnsTrue`, `ReadOnly`, the `Chars*` filters, ...: no filter is implied by the data type in
!< 1.93), the item flag `NoMarkEdited` set for it (the field's own edits are not the value's). The text is read back
!< (`DataTypeApplyFromText`: `sscanf` as ISO C's, figure_ui_scalar_text; a text that is no number leaves the value)
!< when the field is deactivated (Enter, a click elsewhere: `DeactivatedItemData.ID` is the field's), or at every
!< edit with the item flag `ImGuiItemFlags_LiveEditOnInputScalar`; Escape reverts the text, so nothing changes. With
!< a step, the field is narrowed by two frame-height buttons and their spacing and the buttons `-` and `+` follow it
!< (`ButtonEx` with `ButtonRepeat`, the frame padding square, disabled with `ReadOnly`), adding or subtracting the step,
!< or the fast step while Ctrl is held (`DataTypeApplyOp`: the integers saturated at their limits), inside a group
!< under the label's ID, the label after them. The item (the group with a step) is marked edited when the value
!< changed; the result is the value changed, or with `EnterReturnsTrue` the field's (Enter pressed) or a button's.
!< A mixed value (`ImGuiItemFlags_MixedValue`) shows `-` and counts a validated text as a change.
!<
!< Not modelled: `SetNextItemRefVal`, `DisplayEmptyRefVal`, `ParseEmptyRefVal` (FIGURE uses none); keyboard
!< navigation (P23).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_cimgui_enums, only : ImGuiInputTextFlags_AutoSelectAll, ImGuiInputTextFlags_EnterReturnsTrue, &
                                ImGuiInputTextFlags_ReadOnly, ImGuiInputTextFlags_CharsHexadecimal,     &
                                ImGuiItemFlags_ButtonRepeat, ImGuiItemFlags_MixedValue,                  &
                                ImGuiItemFlags_LiveEditOnInputScalar
use figure_cimgui_core_enums, only : ImGuiItemFlags_NoMarkEdited
use figure_ui_context
use figure_ui_layout, only : ui_begin_group, ui_end_group, ui_calc_item_width, ui_get_frame_height, ui_same_line, &
                             ui_set_next_item_width, ui_push_multi_items_widths, ui_pop_item_width, ui_text_item
use figure_ui_scalar_format, only : UI_DATA_TYPE_S32, UI_DATA_TYPE_S64, UI_DATA_TYPE_FLOAT, UI_DATA_TYPE_DOUBLE, &
                                    ui_data_type_bits, ui_data_type_from_bits, ui_data_type_format_bits,          &
                                    ui_data_type_apply_from_text_bits, ui_data_type_apply_op_bits,               &
                                    ui_data_type_print_format
use figure_ui_widgets, only : ui_button
use figure_ui_widgets_text, only : ui_input_text, ui_input_text_state_active, UI_ITF_LOCALIZE_DECIMAL_POINT

implicit none
private
public :: ui_input_scalar, ui_input_scalar_n
public :: ui_input_int, ui_input_int2, ui_input_int3, ui_input_int4
public :: ui_input_float, ui_input_float2, ui_input_float3, ui_input_float4, ui_input_double

integer(int32), parameter :: BUF_LEN = 64_int32 !< `InputScalar`'s `buf[64]` (with its NUL).

interface ui_input_scalar
   !< `InputScalar(label, data_type, p_data, p_step, p_step_fast, format, flags)`: a field of a number, with step
   !< buttons when a step is given; true when the value changed (Enter or a button with `EnterReturnsTrue`).
   module procedure input_scalar_i32, input_scalar_i64, input_scalar_r32, input_scalar_r64
endinterface ui_input_scalar

interface ui_input_scalar_n
   !< `InputScalarN(label, data_type, p_data, components, p_step, p_step_fast, format, flags)`: a field per
   !< component, on a line, the label after them; true when a value changed.
   module procedure input_scalar_n_i32, input_scalar_n_i64, input_scalar_n_r32, input_scalar_n_r64
endinterface ui_input_scalar_n

contains
   ! the field, once for the four data types (Dear ImGui's `void*`: the value's bits and its data type)

   function input_core(ctx, label, data_type, bits, has_step, step, has_fast, fast, format, flags) result(ret)
   !< `InputScalar` of a value's bits (figure_ui_scalar_format's `ui_data_type_bits`), its format given.
   type(ui_context), intent(inout) :: ctx       !< Context.
   character(len=*), intent(in)    :: label     !< Label (shown up to `##`, hashed whole).
   integer(int32),   intent(in)    :: data_type !< `UI_DATA_TYPE_*`.
   integer(int64),   intent(inout) :: bits      !< The value's bits.
   logical,          intent(in)    :: has_step  !< A step (the buttons).
   integer(int64),   intent(in)    :: step      !< The step's bits.
   logical,          intent(in)    :: has_fast  !< A fast step.
   integer(int64),   intent(in)    :: fast      !< The fast step's bits.
   character(len=*), intent(in)    :: format    !< printf format.
   integer(int32),   intent(in)    :: flags     !< `ImGuiInputTextFlags`.
   logical                         :: ret       !< Changed (Enter or a button with `EnterReturnsTrue`).
   character(len=BUF_LEN - 1)      :: text      !< The value printed.
   character(len=BUF_LEN)          :: buf       !< The field's buffer (NUL-terminated).
   real(c_float)                   :: button_size !< The buttons' side.
   real(c_float)                   :: backup_padding(2) !< The style's frame padding kept.
   integer(int32)                  :: w, fl, n  !< Window, flags, a length.
   logical                         :: value_changed !< The value changed.

   ret = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   call ui_data_type_format_bits(text, n, data_type, bits, format)
   buf = repeat(achar(0), BUF_LEN)
   if (n > 0_int32) buf(1:n) = text(1:n)
   ctx%next_item_flags_set = ior(ctx%next_item_flags_set, ImGuiItemFlags_NoMarkEdited)
   fl = ior(ior(flags, ImGuiInputTextFlags_AutoSelectAll), UI_ITF_LOCALIZE_DECIMAL_POINT)
   button_size = 0.0_c_float
   if (has_step) button_size = ui_get_frame_height(ctx)
   if (has_step) then
      call ui_begin_group(ctx)
      call ui_push_id(ctx, label)
      call ui_set_next_item_width(ctx, im_max(1.0_c_float, ui_calc_item_width(ctx) - &
                                              (button_size + ctx%style%item_inner_spacing(1)) * 2.0_c_float))
      ret = ui_input_text(ctx, '', buf, fl)
      if (ctx%test_engine_hook_items) & ! G3 H8
         call ctx%item_info_hook(ctx, ctx%last_item_id, label, ior(ctx%last_item_status, UI_ISF_INPUTABLE))
   else
      ret = ui_input_text(ctx, label, buf, fl)
   endif

   ! the text applied
   value_changed = .false.
   if (iand(ctx%last_item_flags, ImGuiItemFlags_LiveEditOnInputScalar) /= 0_int32) then
      if (iand(ctx%last_item_status, UI_ISF_EDITED_INTERNAL) /= 0_int32) &
         call ui_data_type_apply_from_text_bits(buf, data_type, bits, format, value_changed)
   elseif (ctx%deactivated_id == ctx%last_item_id) then
      call ui_data_type_apply_from_text_bits(buf, data_type, bits, format, value_changed)
   endif
   if (iand(ctx%last_item_flags, ImGuiItemFlags_MixedValue) /= 0_int32) then
      if (ui_input_text_state_active(ctx, ctx%last_item_id)) then
         if (iand(ctx%last_item_flags, ImGuiItemFlags_LiveEditOnInputScalar) /= 0_int32) then
            value_changed = value_changed .or. ctx%input_text_state%edited_this_frame .or. &
                            ctx%input_text_state%validated_this_frame
         else
            value_changed = value_changed .or. ctx%input_text_state%validated_this_frame
         endif
      endif
   endif

   ! the step buttons
   if (has_step) then
      backup_padding = ctx%style%frame_padding
      ctx%style%frame_padding(1) = ctx%style%frame_padding(2)
      if (iand(fl, ImGuiInputTextFlags_ReadOnly) /= 0_int32) call ui_begin_disabled(ctx)
      call ui_push_item_flag(ctx, ImGuiItemFlags_ButtonRepeat, .true.)
      call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
      if (ui_button(ctx, '-', button_size, button_size)) then
         call step_op('-')
         value_changed = .true.
         ret = .true.
      endif
      call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
      if (ui_button(ctx, '+', button_size, button_size)) then
         call step_op('+')
         value_changed = .true.
         ret = .true.
      endif
      call ui_pop_item_flag(ctx)
      if (iand(fl, ImGuiInputTextFlags_ReadOnly) /= 0_int32) call ui_end_disabled(ctx)
      n = ui_find_rendered_text_end(label)
      if (n > 0_int32) then
         call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
         call ui_text_item(ctx, label(1:n))
      endif
      ctx%style%frame_padding = backup_padding
      call ui_pop_id(ctx)
      call ui_end_group(ctx)
   endif

   ctx%last_item_flags = iand(ctx%last_item_flags, not(ImGuiItemFlags_NoMarkEdited))
   if (value_changed) call ui_mark_item_edited(ctx, ctx%last_item_id)
   if (iand(fl, ImGuiInputTextFlags_EnterReturnsTrue) == 0_int32) ret = value_changed
   contains
      subroutine step_op(op)
      !< `DataTypeApplyOp(data_type, op, p_data, p_data, io.KeyCtrl && p_step_fast ? p_step_fast : p_step)`.
      character(len=1), intent(in) :: op !< `+` or `-`.

      if (ctx%io%key_ctrl .and. has_fast) then
         call ui_data_type_apply_op_bits(data_type, op, bits, fast)
      else
         call ui_data_type_apply_op_bits(data_type, op, bits, step)
      endif
      endsubroutine step_op
   endfunction input_core

   function input_n_core(ctx, label, data_type, bits, has_step, step, has_fast, fast, format, flags) result(changed)
   !< `InputScalarN` of the components' bits.
   type(ui_context), intent(inout) :: ctx       !< Context.
   character(len=*), intent(in)    :: label     !< Label (shown up to `##`, hashed whole).
   integer(int32),   intent(in)    :: data_type !< `UI_DATA_TYPE_*`.
   integer(int64),   intent(inout) :: bits(:)   !< The components' bits.
   logical,          intent(in)    :: has_step  !< A step (the buttons).
   integer(int64),   intent(in)    :: step      !< The step's bits.
   logical,          intent(in)    :: has_fast  !< A fast step.
   integer(int64),   intent(in)    :: fast      !< The fast step's bits.
   character(len=*), intent(in)    :: format    !< printf format.
   integer(int32),   intent(in)    :: flags     !< `ImGuiInputTextFlags`.
   logical                         :: changed   !< A value changed.
   integer(int32)                  :: w, i, n   !< Window, component, label shown.

   changed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   call ui_begin_group(ctx)
   call ui_push_id(ctx, label)
   call ui_push_multi_items_widths(ctx, size(bits, kind=int32), ui_calc_item_width(ctx))
   do i = 1_int32, size(bits, kind=int32)
      call ui_push_id_int(ctx, i - 1_int32)
      if (i > 1_int32) call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
      if (input_core(ctx, '', data_type, bits(i), has_step, step, has_fast, fast, format, flags)) changed = .true.
      call ui_pop_id(ctx)
      call ui_pop_item_width(ctx)
   enddo
   call ui_pop_id(ctx)
   n = ui_find_rendered_text_end(label)
   if (n > 0_int32) then
      call ui_same_line(ctx, 0.0_c_float, ctx%style%item_inner_spacing(1))
      call ui_text_item(ctx, label(1:n))
   endif
   call ui_end_group(ctx)
   endfunction input_n_core

   ! the generic forms

   function input_scalar_i32(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputScalar` of an `S32` (`int32`) value.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label (shown up to `##`, hashed whole).
   integer(int32),   intent(inout)        :: v         !< Value.
   integer(int32),   intent(in), optional :: step      !< Step (absent: no buttons).
   integer(int32),   intent(in), optional :: step_fast !< Step with Ctrl held (absent: the step).
   character(len=*), intent(in), optional :: format    !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< The value changed.
   integer(int64)                         :: b, s, f   !< Bits: value, step, fast step.
   integer(int32)                         :: fl        !< Flags.
   real(real32)                           :: r32       !< (Unused.)
   real(real64)                           :: r64       !< (Unused.)
   integer(int64)                         :: i64       !< (Unused.)

   fl = 0_int32
   if (present(flags)) fl = flags
   b = ui_data_type_bits(UI_DATA_TYPE_S32, v, 0_int64, 0.0_real32, 0.0_real64)
   s = 0_int64
   f = 0_int64
   if (present(step)) s = ui_data_type_bits(UI_DATA_TYPE_S32, step, 0_int64, 0.0_real32, 0.0_real64)
   if (present(step_fast)) f = ui_data_type_bits(UI_DATA_TYPE_S32, step_fast, 0_int64, 0.0_real32, 0.0_real64)
   if (present(format)) then
      changed = input_core(ctx, label, UI_DATA_TYPE_S32, b, present(step), s, present(step_fast), f, format, fl)
   else
      changed = input_core(ctx, label, UI_DATA_TYPE_S32, b, present(step), s, present(step_fast), f, &
                           trim(ui_data_type_print_format(UI_DATA_TYPE_S32)), fl)
   endif
   call ui_data_type_from_bits(UI_DATA_TYPE_S32, b, v, i64, r32, r64)
   endfunction input_scalar_i32

   function input_scalar_i64(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputScalar` of an `S64` (`int64`) value.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label (shown up to `##`, hashed whole).
   integer(int64),   intent(inout)        :: v         !< Value.
   integer(int64),   intent(in), optional :: step      !< Step (absent: no buttons).
   integer(int64),   intent(in), optional :: step_fast !< Step with Ctrl held (absent: the step).
   character(len=*), intent(in), optional :: format    !< printf format (default `%lld`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< The value changed.
   integer(int64)                         :: b, s, f   !< Bits: value, step, fast step.
   integer(int32)                         :: fl        !< Flags.

   fl = 0_int32
   if (present(flags)) fl = flags
   b = v
   s = 0_int64
   f = 0_int64
   if (present(step)) s = step
   if (present(step_fast)) f = step_fast
   if (present(format)) then
      changed = input_core(ctx, label, UI_DATA_TYPE_S64, b, present(step), s, present(step_fast), f, format, fl)
   else
      changed = input_core(ctx, label, UI_DATA_TYPE_S64, b, present(step), s, present(step_fast), f, &
                           trim(ui_data_type_print_format(UI_DATA_TYPE_S64)), fl)
   endif
   v = b
   endfunction input_scalar_i64

   function input_scalar_r32(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputScalar` of a `Float` (`real32`) value.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label (shown up to `##`, hashed whole).
   real(real32),     intent(inout)        :: v         !< Value.
   real(real32),     intent(in), optional :: step      !< Step (absent: no buttons).
   real(real32),     intent(in), optional :: step_fast !< Step with Ctrl held (absent: the step).
   character(len=*), intent(in), optional :: format    !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< The value changed.
   integer(int64)                         :: b, s, f   !< Bits: value, step, fast step.
   integer(int32)                         :: fl        !< Flags.
   integer(int32)                         :: i32       !< (Unused.)
   real(real64)                           :: r64       !< (Unused.)
   integer(int64)                         :: i64       !< (Unused.)

   fl = 0_int32
   if (present(flags)) fl = flags
   b = ui_data_type_bits(UI_DATA_TYPE_FLOAT, 0_int32, 0_int64, v, 0.0_real64)
   s = 0_int64
   f = 0_int64
   if (present(step)) s = ui_data_type_bits(UI_DATA_TYPE_FLOAT, 0_int32, 0_int64, step, 0.0_real64)
   if (present(step_fast)) f = ui_data_type_bits(UI_DATA_TYPE_FLOAT, 0_int32, 0_int64, step_fast, 0.0_real64)
   if (present(format)) then
      changed = input_core(ctx, label, UI_DATA_TYPE_FLOAT, b, present(step), s, present(step_fast), f, format, fl)
   else
      changed = input_core(ctx, label, UI_DATA_TYPE_FLOAT, b, present(step), s, present(step_fast), f, &
                           trim(ui_data_type_print_format(UI_DATA_TYPE_FLOAT)), fl)
   endif
   call ui_data_type_from_bits(UI_DATA_TYPE_FLOAT, b, i32, i64, v, r64)
   endfunction input_scalar_r32

   function input_scalar_r64(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputScalar` of a `Double` (`real64`) value.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label (shown up to `##`, hashed whole).
   real(real64),     intent(inout)        :: v         !< Value.
   real(real64),     intent(in), optional :: step      !< Step (absent: no buttons).
   real(real64),     intent(in), optional :: step_fast !< Step with Ctrl held (absent: the step).
   character(len=*), intent(in), optional :: format    !< printf format (default `%f`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< The value changed.
   integer(int64)                         :: b, s, f   !< Bits: value, step, fast step.
   integer(int32)                         :: fl        !< Flags.

   fl = 0_int32
   if (present(flags)) fl = flags
   b = transfer(v, 0_int64)
   s = 0_int64
   f = 0_int64
   if (present(step)) s = transfer(step, 0_int64)
   if (present(step_fast)) f = transfer(step_fast, 0_int64)
   if (present(format)) then
      changed = input_core(ctx, label, UI_DATA_TYPE_DOUBLE, b, present(step), s, present(step_fast), f, format, fl)
   else
      changed = input_core(ctx, label, UI_DATA_TYPE_DOUBLE, b, present(step), s, present(step_fast), f, &
                           trim(ui_data_type_print_format(UI_DATA_TYPE_DOUBLE)), fl)
   endif
   v = transfer(b, 0.0_real64)
   endfunction input_scalar_r64

   function input_scalar_n_i32(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputScalarN` of `S32` (`int32`) values.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label (shown up to `##`, hashed whole).
   integer(int32),   intent(inout)        :: v(:)      !< Values.
   integer(int32),   intent(in), optional :: step      !< Step (absent: no buttons).
   integer(int32),   intent(in), optional :: step_fast !< Step with Ctrl held (absent: the step).
   character(len=*), intent(in), optional :: format    !< printf format (default `%d`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< A value changed.
   integer(int64)                         :: b(size(v)) !< The components' bits.
   integer(int64)                         :: s, f      !< Bits: step, fast step.
   integer(int32)                         :: fl, i     !< Flags, component.
   real(real32)                           :: r32       !< (Unused.)
   real(real64)                           :: r64       !< (Unused.)
   integer(int64)                         :: i64       !< (Unused.)

   fl = 0_int32
   if (present(flags)) fl = flags
   do i = 1_int32, size(v, kind=int32)
      b(i) = ui_data_type_bits(UI_DATA_TYPE_S32, v(i), 0_int64, 0.0_real32, 0.0_real64)
   enddo
   s = 0_int64
   f = 0_int64
   if (present(step)) s = ui_data_type_bits(UI_DATA_TYPE_S32, step, 0_int64, 0.0_real32, 0.0_real64)
   if (present(step_fast)) f = ui_data_type_bits(UI_DATA_TYPE_S32, step_fast, 0_int64, 0.0_real32, 0.0_real64)
   if (present(format)) then
      changed = input_n_core(ctx, label, UI_DATA_TYPE_S32, b, present(step), s, present(step_fast), f, format, fl)
   else
      changed = input_n_core(ctx, label, UI_DATA_TYPE_S32, b, present(step), s, present(step_fast), f, &
                             trim(ui_data_type_print_format(UI_DATA_TYPE_S32)), fl)
   endif
   do i = 1_int32, size(v, kind=int32)
      call ui_data_type_from_bits(UI_DATA_TYPE_S32, b(i), v(i), i64, r32, r64)
   enddo
   endfunction input_scalar_n_i32

   function input_scalar_n_i64(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputScalarN` of `S64` (`int64`) values.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label (shown up to `##`, hashed whole).
   integer(int64),   intent(inout)        :: v(:)      !< Values.
   integer(int64),   intent(in), optional :: step      !< Step (absent: no buttons).
   integer(int64),   intent(in), optional :: step_fast !< Step with Ctrl held (absent: the step).
   character(len=*), intent(in), optional :: format    !< printf format (default `%lld`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< A value changed.
   integer(int64)                         :: b(size(v)) !< The components' bits.
   integer(int64)                         :: s, f      !< Bits: step, fast step.
   integer(int32)                         :: fl        !< Flags.

   fl = 0_int32
   if (present(flags)) fl = flags
   b = v
   s = 0_int64
   f = 0_int64
   if (present(step)) s = step
   if (present(step_fast)) f = step_fast
   if (present(format)) then
      changed = input_n_core(ctx, label, UI_DATA_TYPE_S64, b, present(step), s, present(step_fast), f, format, fl)
   else
      changed = input_n_core(ctx, label, UI_DATA_TYPE_S64, b, present(step), s, present(step_fast), f, &
                             trim(ui_data_type_print_format(UI_DATA_TYPE_S64)), fl)
   endif
   v = b
   endfunction input_scalar_n_i64

   function input_scalar_n_r32(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputScalarN` of `Float` (`real32`) values.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label (shown up to `##`, hashed whole).
   real(real32),     intent(inout)        :: v(:)      !< Values.
   real(real32),     intent(in), optional :: step      !< Step (absent: no buttons).
   real(real32),     intent(in), optional :: step_fast !< Step with Ctrl held (absent: the step).
   character(len=*), intent(in), optional :: format    !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< A value changed.
   integer(int64)                         :: b(size(v)) !< The components' bits.
   integer(int64)                         :: s, f      !< Bits: step, fast step.
   integer(int32)                         :: fl, i     !< Flags, component.
   integer(int32)                         :: i32       !< (Unused.)
   real(real64)                           :: r64       !< (Unused.)
   integer(int64)                         :: i64       !< (Unused.)

   fl = 0_int32
   if (present(flags)) fl = flags
   do i = 1_int32, size(v, kind=int32)
      b(i) = ui_data_type_bits(UI_DATA_TYPE_FLOAT, 0_int32, 0_int64, v(i), 0.0_real64)
   enddo
   s = 0_int64
   f = 0_int64
   if (present(step)) s = ui_data_type_bits(UI_DATA_TYPE_FLOAT, 0_int32, 0_int64, step, 0.0_real64)
   if (present(step_fast)) f = ui_data_type_bits(UI_DATA_TYPE_FLOAT, 0_int32, 0_int64, step_fast, 0.0_real64)
   if (present(format)) then
      changed = input_n_core(ctx, label, UI_DATA_TYPE_FLOAT, b, present(step), s, present(step_fast), f, format, fl)
   else
      changed = input_n_core(ctx, label, UI_DATA_TYPE_FLOAT, b, present(step), s, present(step_fast), f, &
                             trim(ui_data_type_print_format(UI_DATA_TYPE_FLOAT)), fl)
   endif
   do i = 1_int32, size(v, kind=int32)
      call ui_data_type_from_bits(UI_DATA_TYPE_FLOAT, b(i), i32, i64, v(i), r64)
   enddo
   endfunction input_scalar_n_r32

   function input_scalar_n_r64(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputScalarN` of `Double` (`real64`) values.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label (shown up to `##`, hashed whole).
   real(real64),     intent(inout)        :: v(:)      !< Values.
   real(real64),     intent(in), optional :: step      !< Step (absent: no buttons).
   real(real64),     intent(in), optional :: step_fast !< Step with Ctrl held (absent: the step).
   character(len=*), intent(in), optional :: format    !< printf format (default `%f`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< A value changed.
   integer(int64)                         :: b(size(v)) !< The components' bits.
   integer(int64)                         :: s, f      !< Bits: step, fast step.
   integer(int32)                         :: fl        !< Flags.

   fl = 0_int32
   if (present(flags)) fl = flags
   b = transfer(v, 0_int64, size(v))
   s = 0_int64
   f = 0_int64
   if (present(step)) s = transfer(step, 0_int64)
   if (present(step_fast)) f = transfer(step_fast, 0_int64)
   if (present(format)) then
      changed = input_n_core(ctx, label, UI_DATA_TYPE_DOUBLE, b, present(step), s, present(step_fast), f, format, fl)
   else
      changed = input_n_core(ctx, label, UI_DATA_TYPE_DOUBLE, b, present(step), s, present(step_fast), f, &
                             trim(ui_data_type_print_format(UI_DATA_TYPE_DOUBLE)), fl)
   endif
   v = transfer(b, 0.0_real64, size(v))
   endfunction input_scalar_n_r64

   ! the typed forms

   function ui_input_int(ctx, label, v, step, step_fast, flags) result(changed)
   !< `InputInt(label, v, step = 1, step_fast = 100, flags = 0)`: `%d` (`%08X` with `CharsHexadecimal`); a step or a
   !< fast step that is not positive is none.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label.
   integer(int32),   intent(inout)        :: v         !< Value.
   integer(int32),   intent(in), optional :: step      !< Step (default 1).
   integer(int32),   intent(in), optional :: step_fast !< Fast step (default 100).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< The value changed.
   integer(int32)                         :: s, f, fl  !< Step, fast step, flags.
   character(len=4)                       :: fmt       !< Format.

   s = 1_int32
   if (present(step)) s = step
   f = 100_int32
   if (present(step_fast)) f = step_fast
   fl = 0_int32
   if (present(flags)) fl = flags
   fmt = '%d'
   if (iand(fl, ImGuiInputTextFlags_CharsHexadecimal) /= 0_int32) fmt = '%08X'
   if (s > 0_int32 .and. f > 0_int32) then
      changed = input_scalar_i32(ctx, label, v, s, f, trim(fmt), fl)
   elseif (s > 0_int32) then
      changed = input_scalar_i32(ctx, label, v, s, format=trim(fmt), flags=fl)
   else ! (no step: the fast one is not read)
      changed = input_scalar_i32(ctx, label, v, format=trim(fmt), flags=fl)
   endif
   endfunction ui_input_int

   function ui_input_int2(ctx, label, v, flags) result(changed)
   !< `InputInt2(label, v, flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v(2)    !< Values.
   integer(int32),   intent(in), optional :: flags   !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed !< A value changed.

   changed = input_scalar_n_i32(ctx, label, v, format='%d', flags=flags)
   endfunction ui_input_int2

   function ui_input_int3(ctx, label, v, flags) result(changed)
   !< `InputInt3(label, v, flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v(3)    !< Values.
   integer(int32),   intent(in), optional :: flags   !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed !< A value changed.

   changed = input_scalar_n_i32(ctx, label, v, format='%d', flags=flags)
   endfunction ui_input_int3

   function ui_input_int4(ctx, label, v, flags) result(changed)
   !< `InputInt4(label, v, flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   integer(int32),   intent(inout)        :: v(4)    !< Values.
   integer(int32),   intent(in), optional :: flags   !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed !< A value changed.

   changed = input_scalar_n_i32(ctx, label, v, format='%d', flags=flags)
   endfunction ui_input_int4

   function ui_input_float(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputFloat(label, v, step = 0, step_fast = 0, format = "%.3f", flags = 0)`: a step or a fast step that is not
   !< positive is none.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label.
   real(real32),     intent(inout)        :: v         !< Value.
   real(real32),     intent(in), optional :: step      !< Step (default 0: no buttons).
   real(real32),     intent(in), optional :: step_fast !< Fast step (default 0: none).
   character(len=*), intent(in), optional :: format    !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< The value changed.
   real(real32)                           :: s, f      !< Step, fast step.

   s = 0.0_real32
   if (present(step)) s = step
   f = 0.0_real32
   if (present(step_fast)) f = step_fast
   if (s > 0.0_real32 .and. f > 0.0_real32) then
      changed = input_scalar_r32(ctx, label, v, s, f, format, flags)
   elseif (s > 0.0_real32) then
      changed = input_scalar_r32(ctx, label, v, s, format=format, flags=flags)
   else
      changed = input_scalar_r32(ctx, label, v, format=format, flags=flags)
   endif
   endfunction ui_input_float

   function ui_input_float2(ctx, label, v, format, flags) result(changed)
   !< `InputFloat2(label, v, format = "%.3f", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v(2)    !< Values.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed !< A value changed.

   changed = input_scalar_n_r32(ctx, label, v, format=format, flags=flags)
   endfunction ui_input_float2

   function ui_input_float3(ctx, label, v, format, flags) result(changed)
   !< `InputFloat3(label, v, format = "%.3f", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v(3)    !< Values.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed !< A value changed.

   changed = input_scalar_n_r32(ctx, label, v, format=format, flags=flags)
   endfunction ui_input_float3

   function ui_input_float4(ctx, label, v, format, flags) result(changed)
   !< `InputFloat4(label, v, format = "%.3f", flags = 0)`.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label.
   real(real32),     intent(inout)        :: v(4)    !< Values.
   character(len=*), intent(in), optional :: format  !< printf format (default `%.3f`).
   integer(int32),   intent(in), optional :: flags   !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed !< A value changed.

   changed = input_scalar_n_r32(ctx, label, v, format=format, flags=flags)
   endfunction ui_input_float4

   function ui_input_double(ctx, label, v, step, step_fast, format, flags) result(changed)
   !< `InputDouble(label, v, step = 0, step_fast = 0, format = "%.6f", flags = 0)`: a step or a fast step that is not
   !< positive is none.
   type(ui_context), intent(inout)        :: ctx       !< Context.
   character(len=*), intent(in)           :: label     !< Label.
   real(real64),     intent(inout)        :: v         !< Value.
   real(real64),     intent(in), optional :: step      !< Step (default 0: no buttons).
   real(real64),     intent(in), optional :: step_fast !< Fast step (default 0: none).
   character(len=*), intent(in), optional :: format    !< printf format (default `%.6f`).
   integer(int32),   intent(in), optional :: flags     !< `ImGuiInputTextFlags` (default 0).
   logical                                :: changed   !< The value changed.
   real(real64)                           :: s, f      !< Step, fast step.

   s = 0.0_real64
   if (present(step)) s = step
   f = 0.0_real64
   if (present(step_fast)) f = step_fast
   if (present(format)) then
      if (s > 0.0_real64 .and. f > 0.0_real64) then
         changed = input_scalar_r64(ctx, label, v, s, f, format, flags)
      elseif (s > 0.0_real64) then
         changed = input_scalar_r64(ctx, label, v, s, format=format, flags=flags)
      else
         changed = input_scalar_r64(ctx, label, v, format=format, flags=flags)
      endif
   else
      if (s > 0.0_real64 .and. f > 0.0_real64) then
         changed = input_scalar_r64(ctx, label, v, s, f, '%.6f', flags)
      elseif (s > 0.0_real64) then
         changed = input_scalar_r64(ctx, label, v, s, format='%.6f', flags=flags)
      else
         changed = input_scalar_r64(ctx, label, v, format='%.6f', flags=flags)
      endif
   endif
   endfunction ui_input_double
endmodule figure_ui_widgets_number
