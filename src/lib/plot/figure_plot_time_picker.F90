!< figure_plot_time_picker, a time axis's date and time pickers in the Fortran frame's axis menu, as ImPlot's.
module figure_plot_time_picker
!< figure_plot_time_picker, a time axis's date and time pickers in the Fortran frame's axis menu, as ImPlot's.
!<
!< szaghi/figure#15: `ShowAxisContextMenu`'s branch of a time axis (implot.cpp): in place of the Min and Max drags, the
!< menus "Min Time" and "Max Time", each a time picker (`ShowTimePicker`: hour, minute and second combos, am/pm) over
!< a date picker (`ShowDatePicker`: a month of days, a year of months, twenty years). The frame calls
!< `pf_time_picker_menu` for each end, between its lock box and the end's disabled scope, and sets the axis's range
!< when it returns true (`SetRange`).
!<
!< Times are UTC (the frame's time axes: `UseLocalTime` false) on a 12-hour clock (`Use24HourClock` false: ImPlot's
!< default, the frame's), through figure_plot_locators' ImPlotTime helpers. ImPlot keeps an axis's picker state
!< (`PickerLevel`, `PickerTimeMin`, `PickerTimeMax`) in the axis and resets the picker times on every `SetMin`,
!< `SetMax` and `SetRange`; here the state is kept per plot and axis, and the picker times are reset when the axis's
!< range differs from the one last seen (a range set again to the same values does not reset a month browsed to).
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use figure_plot_locators, only : plot_time, time_from_double, time_to_double, time_lt, gm_time, mk_time, make_time, &
                                 time_year, days_in_month, leap_year, add_time, floor_time, TU_S, TU_DAY, TU_MO, TU_YR

implicit none
private
public :: pf_time_picker_menu

integer(int32), parameter :: NSTATE = 32_int32   !< Axes whose picker state is kept.

type :: picker_state
   !< An axis's picker state (ImPlotAxis' PickerLevel, PickerTimeMin, PickerTimeMax) and the range last seen.
   integer(int32)  :: plot = 0_int32       !< The plot's ID.
   integer(int32)  :: axis = 0_int32       !< The axis.
   logical         :: used = .false.       !< In use.
   integer(int64)  :: stamp = 0_int64      !< Last use.
   integer(int32)  :: level = 0_int32      !< PickerLevel: 0 days, 1 months, 2 years.
   type(plot_time) :: pick_min             !< PickerTimeMin.
   type(plot_time) :: pick_max             !< PickerTimeMax.
   real(real64)    :: seen_min = 0.0_real64 !< The axis's range when last seen.
   real(real64)    :: seen_max = 0.0_real64 !< ...
endtype picker_state


interface
   module function pf_time_picker_menu(plot_id, axis, is_max, rmin, rmax, vmin, vmax) result(changed)
   !< The menu "Min Time" (or "Max Time", `is_max`) of a time axis of range [rmin, rmax]: a time picker, a separator, a
   !< date picker. True when a pick changed the range: the new one is [vmin, vmax] (to `SetRange`).
   integer(int32), intent(in)  :: plot_id    !< The plot's ID.
   integer(int32), intent(in)  :: axis       !< The axis (the frame's index).
   logical,        intent(in)  :: is_max     !< The menu of the range's max.
   real(real64),   intent(in)  :: rmin, rmax !< The axis's range.
   real(real64),   intent(out) :: vmin, vmax !< The range picked.
   logical                     :: changed    !< Picked.
   endfunction pf_time_picker_menu
endinterface
endmodule figure_plot_time_picker
