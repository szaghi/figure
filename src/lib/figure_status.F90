!< figure_status, the status codes FIGURE's procedures return and the event records of the canvas and of the last item.
module figure_status
!< figure_status, the status codes FIGURE's procedures return and the event records of the canvas and of the last item.
!<
!< The values and the `bind(C)` layouts are those of the C header of the native layer up to v0.9 (native/figure_native.h,
!< removed with the C++ layer, szaghi/figure#15 P27): they do not change.
use, intrinsic :: iso_c_binding, only : c_double, c_int

implicit none
private
public :: FIG_OK, FIG_ERR_STATE, FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_EXCEPTION
public :: fig_item_status, fig_canvas_event

! Status codes (the values of the native layer's C header up to v0.9).
integer(c_int), parameter :: FIG_OK            = 0_c_int !< Success.
integer(c_int), parameter :: FIG_ERR_STATE     = 1_c_int !< Call not allowed in the current state.
integer(c_int), parameter :: FIG_ERR_ARGUMENT  = 2_c_int !< Invalid argument.
integer(c_int), parameter :: FIG_ERR_FAILED    = 3_c_int !< The platform (SDL, OpenGL) reported a failure.
integer(c_int), parameter :: FIG_ERR_EXCEPTION = 4_c_int !< A C++ exception caught at the boundary: never returned since v0.10.

type, bind(C) :: fig_item_status
   !< The status of the item drawn last, with the layout of the C struct `fig_item_status`: 1 or 0 each.
   integer(c_int) :: hovered = 0_c_int                !< IsItemHovered.
   integer(c_int) :: active = 0_c_int                 !< IsItemActive.
   integer(c_int) :: focused = 0_c_int                !< IsItemFocused.
   integer(c_int) :: visible = 0_c_int                !< IsItemVisible.
   integer(c_int) :: activated = 0_c_int              !< IsItemActivated.
   integer(c_int) :: edited = 0_c_int                 !< IsItemEdited.
   integer(c_int) :: deactivated = 0_c_int            !< IsItemDeactivated.
   integer(c_int) :: deactivated_after_edit = 0_c_int !< IsItemDeactivatedAfterEdit.
   integer(c_int) :: toggled_open = 0_c_int           !< IsItemToggledOpen.
   integer(c_int) :: clicked(3) = 0_c_int             !< IsItemClicked, per button (left, right, middle).
   integer(c_int) :: double_clicked(3) = 0_c_int      !< Double-clicked over the item, per button.
   real(c_double) :: rect(4) = 0.0_c_double           !< x, y, width, height [pixels].
endtype fig_item_status

type, bind(C) :: fig_canvas_event
   !< The event of a canvas in a frame, with the layout of the C struct `fig_canvas_event`: flags 1 or 0, per button (left,
   !< right, middle).
   integer(c_int) :: hovered = 0_c_int           !< The pointer is over it.
   integer(c_int) :: active = 0_c_int            !< A button pressed over it is held.
   integer(c_int) :: clicked(3) = 0_c_int        !< Pressed over it on this frame.
   integer(c_int) :: double_clicked(3) = 0_c_int !< Double-clicked over it on this frame.
   integer(c_int) :: down(3) = 0_c_int           !< Held, pressed over it.
   integer(c_int) :: released(3) = 0_c_int       !< Released on this frame, pressed over it.
   integer(c_int) :: ctrl = 0_c_int              !< Ctrl held.
   integer(c_int) :: shift = 0_c_int             !< Shift held.
   integer(c_int) :: alt = 0_c_int               !< Alt held.
   integer(c_int) :: super = 0_c_int             !< Super (cmd, windows key) held.
   real(c_double) :: mouse(2) = 0.0_c_double     !< The pointer from the canvas's top-left [pixels].
   real(c_double) :: drag(2) = 0.0_c_double      !< The pointer from where the held button was pressed [pixels].
   real(c_double) :: delta(2) = 0.0_c_double     !< The pointer's motion this frame, while held [pixels].
   real(c_double) :: wheel = 0.0_c_double        !< Vertical wheel steps this frame, while hovered.
   real(c_double) :: wheel_h = 0.0_c_double      !< Horizontal wheel steps this frame, while hovered.
   real(c_double) :: origin(2) = 0.0_c_double    !< The canvas's top-left on the screen [pixels].
   real(c_double) :: size(2) = 0.0_c_double      !< Its width and height [pixels].
endtype fig_canvas_event
endmodule figure_status
