!< figure_core_numbers, the core's fields, drag boxes and sliders of numbers by data type, angles and integers.
module figure_core_numbers
!< figure_core_numbers, the core's fields, drag boxes and sliders of numbers by data type, angles and integers.
!<
!< szaghi/figure#15 G3 H9 (K11), implementation A (over Dear ImGui, through cimgui, with no behaviour of its own): what
!< src/lib's figure_numbers and figure_player ask of the core about numeric widgets, each procedure the one Dear ImGui
!< call src/lib made before, with the same arguments: `InputScalar`/`InputScalarN` (`core_input_scalar`,
!< `core_input_scalar_n`), `DragScalar`/`DragScalarN` (`core_drag_scalar`, `core_drag_scalar_n`),
!< `SliderScalar`/`SliderScalarN` (`core_slider_scalar`, `core_slider_scalar_n`), `SliderAngle` (`core_slider_angle`)
!< and `SliderInt` (`core_slider_int`).
!<
!< The values, steps and bounds of the scalar widgets are C pointers to the caller's data of the `ImGuiDataType` given,
!< and their format a NUL-terminated C string or null (Dear ImGui's default), as figure_core_widgets' `core_drag_range`
!< takes them. Kept beside figure_core (one module per subject, as figure_core_scope): implementation B of the core
!< provides the same names (src/paths/fortran/core/seam/figure_core_numbers.F90) when the Fortran path moves to it.
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_loc, c_ptr
use, intrinsic :: iso_fortran_env, only : int32, real32, real64
use figure_base, only : cstr
use figure_cimgui, only : igDragScalar, igDragScalarN, igInputScalar, igInputScalarN, igSliderAngle, igSliderInt, &
                          igSliderScalar, igSliderScalarN

implicit none
private
public :: core_input_scalar, core_input_scalar_n, core_drag_scalar, core_drag_scalar_n
public :: core_slider_scalar, core_slider_scalar_n, core_slider_angle, core_slider_int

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

   changed = logical(igInputScalar(cstr(label), int(data_type, c_int), p, step, step_fast, format, int(flags, c_int)))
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

   changed = logical(igInputScalarN(cstr(label), int(data_type, c_int), p, int(n, c_int), step, step_fast, format, &
                                    int(flags, c_int)))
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

   changed = logical(igDragScalar(cstr(label), int(data_type, c_int), p, real(speed, c_float), vmin, vmax, format, &
                                  int(flags, c_int)))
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

   changed = logical(igDragScalarN(cstr(label), int(data_type, c_int), p, int(n, c_int), real(speed, c_float), vmin, &
                                   vmax, format, int(flags, c_int)))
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

   changed = logical(igSliderScalar(cstr(label), int(data_type, c_int), p, vmin, vmax, format, int(flags, c_int)))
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

   changed = logical(igSliderScalarN(cstr(label), int(data_type, c_int), p, int(n, c_int), vmin, vmax, format, &
                                     int(flags, c_int)))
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

   changed = logical(igSliderAngle(cstr(label), c_loc(v), real(deg_min, c_float), real(deg_max, c_float), &
                                   cstr(format), int(flags, c_int)))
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
   integer(c_int), target          :: cv      !< C copy of `v`.

   cv = int(v, c_int)
   changed = logical(igSliderInt(cstr(label), c_loc(cv), int(vmin, c_int), int(vmax, c_int), cstr(format), &
                                 int(flags, c_int)))
   v = int(cv, int32)
   endfunction core_slider_int
endmodule figure_core_numbers
