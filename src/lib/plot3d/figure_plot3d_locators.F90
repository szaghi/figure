!< figure_plot3d_locators, the 3-D plot's ticks: ImPlot3D's ticker and locators.
module figure_plot3d_locators
!< figure_plot3d_locators, the 3-D plot's ticks: ImPlot3D's ticker and locators.
!<
!< szaghi/figure#15 P13. ImPlot3D places ticks its own way, not ImPlot's: `Locator_Default` takes its major count from
!< the axis's length (one per 80 pixels, at least 2) and up to 5 minor intervals (one per 30 pixels), labels minors
!< too, and thins the labels every other one from the first major outwards past 7 ticks; `Locator_Log10` and
!< `Locator_SymLog` (decades, their minors unlabelled; a symlog range across zero split at -1 and 1). Reproduced here with
!< figure_plot_locators' `nice_num` (ImPlot's and ImPlot3D's `NiceNum` are the same), `floor`/`ceil`, and the labels
!< through figure_plot_format (glibc's printf of one real: "%g", ImPlot3D's `IMPLOT3D_LABEL_FORMAT`, or the axis's
!< format), measured with figure_core's `core_text_size` (`CalcTextSize`).
!<
!< The ticker (`ticks3d`, `ImPlot3DTicker`) keeps its arrays between frames (grown, never per frame).
use, intrinsic :: iso_fortran_env, only : int32, real32, real64
use, intrinsic :: ieee_arithmetic, only : ieee_next_after, ieee_positive_inf, ieee_value
use figure_plot_format, only : plot_format, fmt_real

implicit none
private
public :: ticks3d, ticks3_reset, ticks3_add, locate3_default, locate3_log10, locate3_symlog
public :: TICK3_LABEL_LEN

integer(int32), parameter :: TICK3_LABEL_LEN = 31_int32 !< IMPLOT3D_LABEL_MAX_SIZE less its NUL.

type :: ticks3d
   !< An axis's ticks (`ImPlot3DTicker`).
   integer(int32)                              :: n = 0_int32    !< Ticks.
   real(real64),                   allocatable :: pos(:)         !< Value (PlotPos).
   logical,                        allocatable :: major(:)       !< A major tick.
   logical,                        allocatable :: show(:)        !< Its label shown.
   character(len=TICK3_LABEL_LEN), allocatable :: label(:)       !< Label (its first `label_len` characters).
   integer(int32),                 allocatable :: label_len(:)   !< Its length.
   real(real32),                   allocatable :: label_size(:,:) !< Its size (2, n) [pixels].
endtype ticks3d

interface
   pure function c_log10(x) result(r) bind(C, name='log10')
   !< C's `log10`.
   import :: real64
   implicit none
   real(real64), value :: x !< Value.
   real(real64)        :: r !< Logarithm.
   endfunction c_log10
endinterface

interface
   module subroutine ticks3_reset(t)
   !< `ImPlot3DTicker::Reset`: no ticks.
   type(ticks3d), intent(inout) :: t !< Ticks.
   endsubroutine ticks3_reset

   module subroutine ticks3_add(t, v, major, show, f, label)
   !< `AddTick`: a tick, its label (shown ones only) the given text or the value through the format, measured.
   type(ticks3d),     intent(inout)        :: t     !< Ticks.
   real(real64),      intent(in)           :: v     !< Value.
   logical,           intent(in)           :: major !< A major tick.
   logical,           intent(in)           :: show  !< Label shown.
   type(plot_format), intent(in)           :: f     !< The axis's format.
   character(len=*),  intent(in), optional :: label !< Given label.
   endsubroutine ticks3_add

   module subroutine locate3_default(t, rmin, rmax, pixels, f)
   !< `Locator_Default`: majors at a nice interval for the axis's length, up to 5 minors between them, every tick
   !< labelled; past 7 ticks every other label hidden, from the first major outwards.
   type(ticks3d),     intent(inout) :: t          !< Ticks (appended to custom ones).
   real(real64),      intent(in)    :: rmin, rmax !< Range.
   real(real32),      intent(in)    :: pixels     !< The axis's length [pixels].
   type(plot_format), intent(in)    :: f          !< The axis's format.
   endsubroutine locate3_default

   module subroutine locate3_log10(t, rmin, rmax, pixels, f)
   !< `Locator_Log10`: decades (a step of a multiple of three when there are many), their minors unlabelled; nothing
   !< for a range that crosses or touches zero.
   type(ticks3d),     intent(inout) :: t          !< Ticks.
   real(real64),      intent(in)    :: rmin, rmax !< Range.
   real(real32),      intent(in)    :: pixels     !< The axis's length [pixels].
   type(plot_format), intent(in)    :: f          !< The axis's format.
   endsubroutine locate3_log10

   module subroutine locate3_symlog(t, rmin, rmax, pixels, f)
   !< `Locator_SymLog`: within [-1, 1] the default ticks; across zero 0 and the decades on both sides (each side's
   !< share of the pixels from `CalcSymLogPixel`, the larger step); else the log10 ticks.
   type(ticks3d),     intent(inout) :: t          !< Ticks.
   real(real64),      intent(in)    :: rmin, rmax !< Range.
   real(real32),      intent(in)    :: pixels     !< The axis's length [pixels].
   type(plot_format), intent(in)    :: f          !< The axis's format.
   endsubroutine locate3_symlog
endinterface
endmodule figure_plot3d_locators
