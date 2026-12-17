!< figure_core_numbers, implementation B of the seam: numeric fields, drags and sliders of a value's address and data type.
module figure_core_numbers
!< figure_core_numbers, implementation B of the seam: numeric fields, drags and sliders of a value's address and data type.
!<
!< szaghi/figure#15 G3 H9 (K11): the same module name and public interface as implementation A
!< (v0.9.0's src/paths/imgui/core/figure_core_numbers.F90), each procedure Dear ImGui's call of A as implementation B's procedure
!< of the same name over the seam's context (figure_core_state's `cs_ctx`): figure_ui_widgets_number's `ui_input_scalar`,
!< `ui_input_scalar_n`; figure_ui_widgets_value's `ui_drag_scalar`, `ui_drag_scalar_n`, `ui_slider_scalar`,
!< `ui_slider_scalar_n`, `ui_slider_angle`, `ui_slider_int`. A's `void*` arguments (Dear ImGui's) are read as the
!< data type says: `S32`, `S64`, `Float` and `Double` (src/lib's four; another data type draws nothing and changes
!< nothing); a null step or bound is B's absent argument (a disassociated pointer actual, Fortran 2008), a null format
!< Dear ImGui's default of the data type (`DataTypeGetInfo(data_type)->PrintFmt`). A format is copied out of its C
!< string into a fixed buffer (no allocation).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_f_pointer, c_float, c_null_char, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_cimgui_enums, only : ImGuiDataType_Double, ImGuiDataType_Float, ImGuiDataType_S32, ImGuiDataType_S64
use figure_core_state, only : cs_ctx
use figure_ui_widgets_number, only : ui_input_scalar, ui_input_scalar_n
use figure_ui_widgets_value, only : ui_drag_scalar, ui_drag_scalar_n, ui_slider_angle, ui_slider_int, ui_slider_scalar, &
                                    ui_slider_scalar_n

implicit none
private
public :: core_input_scalar, core_input_scalar_n, core_drag_scalar, core_drag_scalar_n
public :: core_slider_scalar, core_slider_scalar_n, core_slider_angle, core_slider_int

integer, parameter :: FMT_LEN = 64 !< A format's room (Dear ImGui's formats are short).

contains
   recursive function core_input_scalar(label, data_type, p, step, step_fast, format, flags) result(changed)
   !< `InputScalar(label, data_type, p, step, step_fast, format, flags)`.
   character(len=*), intent(in) :: label     !< Label.
   integer(int32),   intent(in) :: data_type !< `ImGuiDataType` of the value, step and fast step.
   type(c_ptr),      intent(in) :: p         !< The value.
   type(c_ptr),      intent(in) :: step      !< Step (null: no buttons).
   type(c_ptr),      intent(in) :: step_fast !< Fast step (ctrl).
   type(c_ptr),      intent(in) :: format    !< printf format (NUL-terminated), or null: Dear ImGui's default.
   integer(int32),   intent(in) :: flags     !< `ImGuiInputTextFlags`.
   logical                      :: changed   !< Changed this frame.
   character(len=FMT_LEN)       :: fb        !< The format.
   integer                      :: nf        !< Its length.

   call c_format(format, data_type, fb, nf)
   changed = .false.
   select case (data_type)
   case (ImGuiDataType_S32)
      block
      integer(int32), pointer :: v, a, b !< Value, steps.
      call c_f_pointer(p, v)
      call ptr_i32(step, a)
      call ptr_i32(step_fast, b)
      changed = ui_input_scalar(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_S64)
      block
      integer(int64), pointer :: v, a, b !< Value, steps.
      call c_f_pointer(p, v)
      call ptr_i64(step, a)
      call ptr_i64(step_fast, b)
      changed = ui_input_scalar(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Float)
      block
      real(real32), pointer :: v, a, b !< Value, steps.
      call c_f_pointer(p, v)
      call ptr_r32(step, a)
      call ptr_r32(step_fast, b)
      changed = ui_input_scalar(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Double)
      block
      real(real64), pointer :: v, a, b !< Value, steps.
      call c_f_pointer(p, v)
      call ptr_r64(step, a)
      call ptr_r64(step_fast, b)
      changed = ui_input_scalar(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   endselect
   endfunction core_input_scalar

   recursive function core_input_scalar_n(label, data_type, p, n, step, step_fast, format, flags) result(changed)
   !< `InputScalarN(label, data_type, p, n, step, step_fast, format, flags)`.
   character(len=*), intent(in) :: label     !< Label.
   integer(int32),   intent(in) :: data_type !< `ImGuiDataType` of the values, step and fast step.
   type(c_ptr),      intent(in) :: p         !< The values.
   integer(int32),   intent(in) :: n         !< How many.
   type(c_ptr),      intent(in) :: step      !< Step (null: no buttons).
   type(c_ptr),      intent(in) :: step_fast !< Fast step (ctrl).
   type(c_ptr),      intent(in) :: format    !< printf format (NUL-terminated), or null: Dear ImGui's default.
   integer(int32),   intent(in) :: flags     !< `ImGuiInputTextFlags`.
   logical                      :: changed   !< Changed this frame.
   character(len=FMT_LEN)       :: fb        !< The format.
   integer                      :: nf        !< Its length.

   call c_format(format, data_type, fb, nf)
   changed = .false.
   select case (data_type)
   case (ImGuiDataType_S32)
      block
      integer(int32), pointer :: v(:), a, b !< Values, steps.
      call c_f_pointer(p, v, [n])
      call ptr_i32(step, a)
      call ptr_i32(step_fast, b)
      changed = ui_input_scalar_n(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_S64)
      block
      integer(int64), pointer :: v(:), a, b !< Values, steps.
      call c_f_pointer(p, v, [n])
      call ptr_i64(step, a)
      call ptr_i64(step_fast, b)
      changed = ui_input_scalar_n(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Float)
      block
      real(real32), pointer :: v(:), a, b !< Values, steps.
      call c_f_pointer(p, v, [n])
      call ptr_r32(step, a)
      call ptr_r32(step_fast, b)
      changed = ui_input_scalar_n(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Double)
      block
      real(real64), pointer :: v(:), a, b !< Values, steps.
      call c_f_pointer(p, v, [n])
      call ptr_r64(step, a)
      call ptr_r64(step_fast, b)
      changed = ui_input_scalar_n(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   endselect
   endfunction core_input_scalar_n

   recursive function core_drag_scalar(label, data_type, p, speed, vmin, vmax, format, flags) result(changed)
   !< `DragScalar(label, data_type, p, speed, vmin, vmax, format, flags)`.
   character(len=*), intent(in) :: label     !< Label.
   integer(int32),   intent(in) :: data_type !< `ImGuiDataType` of the value and bounds.
   type(c_ptr),      intent(in) :: p         !< The value.
   real(real32),     intent(in) :: speed     !< Change per pixel.
   type(c_ptr),      intent(in) :: vmin      !< Lower bound.
   type(c_ptr),      intent(in) :: vmax      !< Upper bound.
   type(c_ptr),      intent(in) :: format    !< printf format (NUL-terminated), or null: Dear ImGui's default.
   integer(int32),   intent(in) :: flags     !< `ImGuiSliderFlags`.
   logical                      :: changed   !< Changed this frame.
   character(len=FMT_LEN)       :: fb        !< The format.
   integer                      :: nf        !< Its length.

   call c_format(format, data_type, fb, nf)
   changed = .false.
   select case (data_type)
   case (ImGuiDataType_S32)
      block
      integer(int32), pointer :: v, a, b !< Value(s), bounds.
      call c_f_pointer(p, v)
      call ptr_i32(vmin, a)
      call ptr_i32(vmax, b)
      changed = ui_drag_scalar(cs_ctx, label, v, real(speed, c_float), a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_S64)
      block
      integer(int64), pointer :: v, a, b !< Value(s), bounds.
      call c_f_pointer(p, v)
      call ptr_i64(vmin, a)
      call ptr_i64(vmax, b)
      changed = ui_drag_scalar(cs_ctx, label, v, real(speed, c_float), a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Float)
      block
      real(real32), pointer :: v, a, b !< Value(s), bounds.
      call c_f_pointer(p, v)
      call ptr_r32(vmin, a)
      call ptr_r32(vmax, b)
      changed = ui_drag_scalar(cs_ctx, label, v, real(speed, c_float), a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Double)
      block
      real(real64), pointer :: v, a, b !< Value(s), bounds.
      call c_f_pointer(p, v)
      call ptr_r64(vmin, a)
      call ptr_r64(vmax, b)
      changed = ui_drag_scalar(cs_ctx, label, v, real(speed, c_float), a, b, fb(1:nf), flags)
      endblock
   endselect
   endfunction core_drag_scalar

   recursive function core_drag_scalar_n(label, data_type, p, n, speed, vmin, vmax, format, flags) result(changed)
   !< `DragScalarN(label, data_type, p, n, speed, vmin, vmax, format, flags)`.
   character(len=*), intent(in) :: label     !< Label.
   integer(int32),   intent(in) :: data_type !< `ImGuiDataType` of the values and bounds.
   type(c_ptr),      intent(in) :: p         !< The values.
   integer(int32),   intent(in) :: n         !< How many.
   real(real32),     intent(in) :: speed     !< Change per pixel.
   type(c_ptr),      intent(in) :: vmin      !< Lower bound.
   type(c_ptr),      intent(in) :: vmax      !< Upper bound.
   type(c_ptr),      intent(in) :: format    !< printf format (NUL-terminated), or null: Dear ImGui's default.
   integer(int32),   intent(in) :: flags     !< `ImGuiSliderFlags`.
   logical                      :: changed   !< Changed this frame.
   character(len=FMT_LEN)       :: fb        !< The format.
   integer                      :: nf        !< Its length.

   call c_format(format, data_type, fb, nf)
   changed = .false.
   select case (data_type)
   case (ImGuiDataType_S32)
      block
      integer(int32), pointer :: v(:), a, b !< Value(s), bounds.
      call c_f_pointer(p, v, [n])
      call ptr_i32(vmin, a)
      call ptr_i32(vmax, b)
      changed = ui_drag_scalar_n(cs_ctx, label, v, real(speed, c_float), a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_S64)
      block
      integer(int64), pointer :: v(:), a, b !< Value(s), bounds.
      call c_f_pointer(p, v, [n])
      call ptr_i64(vmin, a)
      call ptr_i64(vmax, b)
      changed = ui_drag_scalar_n(cs_ctx, label, v, real(speed, c_float), a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Float)
      block
      real(real32), pointer :: v(:), a, b !< Value(s), bounds.
      call c_f_pointer(p, v, [n])
      call ptr_r32(vmin, a)
      call ptr_r32(vmax, b)
      changed = ui_drag_scalar_n(cs_ctx, label, v, real(speed, c_float), a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Double)
      block
      real(real64), pointer :: v(:), a, b !< Value(s), bounds.
      call c_f_pointer(p, v, [n])
      call ptr_r64(vmin, a)
      call ptr_r64(vmax, b)
      changed = ui_drag_scalar_n(cs_ctx, label, v, real(speed, c_float), a, b, fb(1:nf), flags)
      endblock
   endselect
   endfunction core_drag_scalar_n

   recursive function core_slider_scalar(label, data_type, p, vmin, vmax, format, flags) result(changed)
   !< `SliderScalar(label, data_type, p, vmin, vmax, format, flags)`.
   character(len=*), intent(in) :: label     !< Label.
   integer(int32),   intent(in) :: data_type !< `ImGuiDataType` of the value and ends.
   type(c_ptr),      intent(in) :: p         !< The value.
   type(c_ptr),      intent(in) :: vmin      !< Left end.
   type(c_ptr),      intent(in) :: vmax      !< Right end.
   type(c_ptr),      intent(in) :: format    !< printf format (NUL-terminated), or null: Dear ImGui's default.
   integer(int32),   intent(in) :: flags     !< `ImGuiSliderFlags`.
   logical                      :: changed   !< Changed this frame.
   character(len=FMT_LEN)       :: fb        !< The format.
   integer                      :: nf        !< Its length.

   call c_format(format, data_type, fb, nf)
   changed = .false.
   if (.not. (c_associated(vmin) .and. c_associated(vmax))) return
   select case (data_type)
   case (ImGuiDataType_S32)
      block
      integer(int32), pointer :: v, a, b !< Value(s), ends.
      call c_f_pointer(p, v)
      call c_f_pointer(vmin, a)
      call c_f_pointer(vmax, b)
      changed = ui_slider_scalar(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_S64)
      block
      integer(int64), pointer :: v, a, b !< Value(s), ends.
      call c_f_pointer(p, v)
      call c_f_pointer(vmin, a)
      call c_f_pointer(vmax, b)
      changed = ui_slider_scalar(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Float)
      block
      real(real32), pointer :: v, a, b !< Value(s), ends.
      call c_f_pointer(p, v)
      call c_f_pointer(vmin, a)
      call c_f_pointer(vmax, b)
      changed = ui_slider_scalar(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Double)
      block
      real(real64), pointer :: v, a, b !< Value(s), ends.
      call c_f_pointer(p, v)
      call c_f_pointer(vmin, a)
      call c_f_pointer(vmax, b)
      changed = ui_slider_scalar(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   endselect
   endfunction core_slider_scalar

   recursive function core_slider_scalar_n(label, data_type, p, n, vmin, vmax, format, flags) result(changed)
   !< `SliderScalarN(label, data_type, p, n, vmin, vmax, format, flags)`.
   character(len=*), intent(in) :: label     !< Label.
   integer(int32),   intent(in) :: data_type !< `ImGuiDataType` of the values and ends.
   type(c_ptr),      intent(in) :: p         !< The values.
   integer(int32),   intent(in) :: n         !< How many.
   type(c_ptr),      intent(in) :: vmin      !< Left end.
   type(c_ptr),      intent(in) :: vmax      !< Right end.
   type(c_ptr),      intent(in) :: format    !< printf format (NUL-terminated), or null: Dear ImGui's default.
   integer(int32),   intent(in) :: flags     !< `ImGuiSliderFlags`.
   logical                      :: changed   !< Changed this frame.
   character(len=FMT_LEN)       :: fb        !< The format.
   integer                      :: nf        !< Its length.

   call c_format(format, data_type, fb, nf)
   changed = .false.
   if (.not. (c_associated(vmin) .and. c_associated(vmax))) return
   select case (data_type)
   case (ImGuiDataType_S32)
      block
      integer(int32), pointer :: v(:), a, b !< Value(s), ends.
      call c_f_pointer(p, v, [n])
      call c_f_pointer(vmin, a)
      call c_f_pointer(vmax, b)
      changed = ui_slider_scalar_n(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_S64)
      block
      integer(int64), pointer :: v(:), a, b !< Value(s), ends.
      call c_f_pointer(p, v, [n])
      call c_f_pointer(vmin, a)
      call c_f_pointer(vmax, b)
      changed = ui_slider_scalar_n(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Float)
      block
      real(real32), pointer :: v(:), a, b !< Value(s), ends.
      call c_f_pointer(p, v, [n])
      call c_f_pointer(vmin, a)
      call c_f_pointer(vmax, b)
      changed = ui_slider_scalar_n(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   case (ImGuiDataType_Double)
      block
      real(real64), pointer :: v(:), a, b !< Value(s), ends.
      call c_f_pointer(p, v, [n])
      call c_f_pointer(vmin, a)
      call c_f_pointer(vmax, b)
      changed = ui_slider_scalar_n(cs_ctx, label, v, a, b, fb(1:nf), flags)
      endblock
   endselect
   endfunction core_slider_scalar_n

   recursive function core_slider_angle(label, v, deg_min, deg_max, format, flags) result(changed)
   !< `SliderAngle(label, &v, deg_min, deg_max, format, flags)`: an angle in radians shown in degrees.
   character(len=*),     intent(in)    :: label   !< Label.
   real(real32), target, intent(inout) :: v       !< The angle [radians].
   real(real64),         intent(in)    :: deg_min !< Left end [degrees].
   real(real64),         intent(in)    :: deg_max !< Right end [degrees].
   character(len=*),     intent(in)    :: format  !< printf format of the degrees.
   integer(int32),       intent(in)    :: flags   !< `ImGuiSliderFlags`.
   logical                             :: changed !< Changed this frame.

   changed = ui_slider_angle(cs_ctx, label, v, real(deg_min, real32), real(deg_max, real32), format, flags)
   endfunction core_slider_angle

   recursive function core_slider_int(label, v, vmin, vmax, format, flags) result(changed)
   !< `SliderInt(label, &v, vmin, vmax, format, flags)`.
   character(len=*), intent(in)    :: label   !< Label.
   integer(int32),   intent(inout) :: v       !< Value.
   integer(int32),   intent(in)    :: vmin    !< Left end.
   integer(int32),   intent(in)    :: vmax    !< Right end.
   character(len=*), intent(in)    :: format  !< printf format.
   integer(int32),   intent(in)    :: flags   !< `ImGuiSliderFlags`.
   logical                         :: changed !< Changed this frame.

   changed = ui_slider_int(cs_ctx, label, v, vmin, vmax, format, flags)
   endfunction core_slider_int

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   recursive subroutine c_format(format, data_type, fb, nf)
   !< A format's C string copied into `fb(1:nf)`; a null one: Dear ImGui's default of the data type
   !< (`DataTypeGetInfo(data_type)->PrintFmt`).
   type(c_ptr),            intent(in)  :: format    !< printf format (NUL-terminated), or null.
   integer(int32),         intent(in)  :: data_type !< `ImGuiDataType`.
   character(len=FMT_LEN), intent(out) :: fb        !< The format.
   integer,                intent(out) :: nf        !< Its length.
   character(kind=c_char), pointer     :: c(:)      !< The C string.

   fb = ''
   if (c_associated(format)) then
      call c_f_pointer(format, c, [FMT_LEN])
      nf = 0
      do while (nf < FMT_LEN)
         if (c(nf + 1) == c_null_char) exit
         nf = nf + 1
         fb(nf:nf) = c(nf)
      enddo
      return
   endif
   select case (data_type) ! the lengths set with the texts (no len_trim: a runtime call on nvfortran)
   case (ImGuiDataType_S64)
      fb = '%lld'
      nf = 4
   case (ImGuiDataType_Float)
      fb = '%.3f'
      nf = 4
   case (ImGuiDataType_Double)
      fb = '%f'
      nf = 2
   case default
      fb = '%d'
      nf = 2
   endselect
   endsubroutine c_format

   recursive subroutine ptr_i32(c, f)
   !< An `int*` as a pointer, disassociated when null (an absent argument when passed on).
   type(c_ptr),             intent(in)  :: c !< C address.
   integer(int32), pointer, intent(out) :: f !< Pointer.

   f => null()
   if (c_associated(c)) call c_f_pointer(c, f)
   endsubroutine ptr_i32

   recursive subroutine ptr_i64(c, f)
   !< An `int64_t*` as a pointer, disassociated when null (an absent argument when passed on).
   type(c_ptr),             intent(in)  :: c !< C address.
   integer(int64), pointer, intent(out) :: f !< Pointer.

   f => null()
   if (c_associated(c)) call c_f_pointer(c, f)
   endsubroutine ptr_i64

   recursive subroutine ptr_r32(c, f)
   !< A `float*` as a pointer, disassociated when null (an absent argument when passed on).
   type(c_ptr),           intent(in)  :: c !< C address.
   real(real32), pointer, intent(out) :: f !< Pointer.

   f => null()
   if (c_associated(c)) call c_f_pointer(c, f)
   endsubroutine ptr_r32

   recursive subroutine ptr_r64(c, f)
   !< A `double*` as a pointer, disassociated when null (an absent argument when passed on).
   type(c_ptr),           intent(in)  :: c !< C address.
   real(real64), pointer, intent(out) :: f !< Pointer.

   f => null()
   if (c_associated(c)) call c_f_pointer(c, f)
   endsubroutine ptr_r64
endmodule figure_core_numbers
