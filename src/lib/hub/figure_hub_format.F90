!< figure_hub_format, the hub's shortest round-trip text of a float (`short_float`), byte for byte as the C++'s.
module figure_hub_format
!< figure_hub_format, the hub's shortest round-trip text of a float (`short_float`), byte for byte as the C++'s.
!<
!< szaghi/figure#15 G3, H3 (H0 c). native/figure_native.cpp's `short_float`, which `save_style` writes every number of
!< a theme file with, prints the float with `%.*g` (the float promoted to a double, as C passes it) at 6, 7, 8 then 9
!< significant digits and stops at the first text libc's `strtof` reads back to the same float (`==`: -0 stops at once
!< as 0 does, a NaN never stops and is printed at 9). Here each half is the Fortran core's C-library twin:
!<
!< - the printing is `ui_data_type_format_string` of a real32 (figure_ui_scalar_format: glibc's `snprintf` of one
!<   value, its real conversion foresight's formatter in its allocation-free form, K4: the digits of the exact binary
!<   value, rounded half to even; `inf`, `-inf`, `nan` and `-nan` by the sign bit, as glibc);
!< - the reading is `ui_strtof` (figure_ui_scalar_text: glibc's `strtof`, the decimal rounded once to a float, not
!<   through a double; overflow to infinity, underflow to a subnormal or zero).
!<
!< So the text is the same on every compiler, without the C library: Fortran's own G editing and list-directed READ
!< are processor-dependent (the exponent's form, a double rounding through `real64`). No allocation in
!< `short_float_text`; `short_float` returns the text as an allocatable string (as W3's `save_style` takes it).
use, intrinsic :: iso_fortran_env, only : int32, real32
use figure_ui_scalar_format, only : ui_data_type_format_string
use figure_ui_scalar_text, only : ui_strtof

implicit none
private
public :: SHORT_FLOAT_LEN
public :: short_float, short_float_text

integer(int32), parameter :: SHORT_FLOAT_LEN = 31_int32 !< Room of the text (the C++'s `char out[32]`).
character(len=*), parameter :: G_FORMATS(6:9) = ['%.6g', '%.7g', '%.8g', '%.9g'] !< `%.*g` at 6 to 9 digits.

contains
   recursive subroutine short_float_text(v, text, n, digits)
   !< `short_float(v)` into `text(1:n)` (at most `SHORT_FLOAT_LEN` characters; `%.9g` of a float needs 15), and the
   !< precision the loop stopped at (9 for a NaN, which never reads back equal).
   real(real32),     intent(in)            :: v      !< Value.
   character(len=*), intent(out)           :: text   !< Text (room for `SHORT_FLOAT_LEN` characters).
   integer(int32),   intent(out)           :: n      !< Its length.
   integer(int32),   intent(out), optional :: digits !< Significant digits printed: 6 to 9.
   character(len=SHORT_FLOAT_LEN)          :: buf    !< `out`.
   real(real32)                            :: back   !< The text read back.
   integer(int32)                          :: d, used !< Precision, characters read.
   logical                                 :: nan    !< `v` is a NaN.

   nan = iand(transfer(v, 0_int32), 2147483647_int32) > 2139095040_int32 ! (by its bits: `==` signals invalid on a
   n = 0_int32                                                          ! signaling NaN)
   do d = 6_int32, 9_int32
      call ui_data_type_format_string(buf, n, v, G_FORMATS(d))
      call ui_strtof(buf(1:n), back, used)
      if (nan) cycle ! never equal
      if (back == v) exit
   enddo
   if (present(digits)) digits = min(d, 9_int32)
   n = min(n, len(text, kind=int32))
   text = buf(1:n)
   endsubroutine short_float_text

   recursive function short_float(v) result(text)
   !< The shortest of `%.6g` to `%.9g` of `v` that reads back to `v` (0.97, not 0.970000029): the hub's `short_float`.
   real(real32),     intent(in)  :: v    !< Value.
   character(len=:), allocatable :: text !< Text.
   character(len=SHORT_FLOAT_LEN) :: buf !< Text written.
   integer(int32)                :: n    !< Its length.

   call short_float_text(v, buf, n)
   text = buf(1:n)
   endfunction short_float
endmodule figure_hub_format
