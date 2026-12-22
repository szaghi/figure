!< figure_gizmo, ImGuizmo's gizmos (`Manipulate`) and view cube (`ViewManipulate`) on figure_core, with FIGURE's glue.
module figure_gizmo
!< figure_gizmo, ImGuizmo's gizmos (`Manipulate`) and view cube (`ViewManipulate`) on figure_core, with FIGURE's glue.
!<
!< szaghi/figure#15 P14. The subset of third_party/ImGuizmo/ImGuizmo.cpp FIGURE uses (`Manipulate` for TRANSLATE,
!< ROTATE and SCALE in WORLD or LOCAL space, with or without snap; `ViewManipulate`; the ID stack; FIGURE's patches
!< 0001, `BeginFrameState`, and 0002, the view cube's last frame landing on its target), in Fortran, its context a set
!< of module variables (ImGuizmo's `gContext`), its arithmetic figure_gizmo_math's (ImGuizmo's, in `real32`), drawn
!< through figure_core into the current window's list. Then the glue of `native/figure_view3d.cpp` (`fig_view3d_cube`,
!< `fig_view3d_gizmo`): `gz_view_cube` and `gz_view_gizmo`, the same arguments, statuses and messages, the view's
!< state read and written through the view's seam (`figure_view3d_native`, in Fortran on this path, #15 G3:
!< `fig_view3d_widget`, `fig_view3d_matrices`, `fig_view3d_camera`, `fig_view3d_overlay`).
!<
!< What ImGuizmo does that FIGURE does not ask is left out: orthographic cameras, the axis mask (always none), bounds,
!< the universal scale, `DrawGrid`, `DrawCubes`. ImGuizmo's defects are kept (a gizmo behind the camera returns
!< without popping its clip rectangle; one `overBox` shared by every view cube), so both draw the same. No heap
!< allocation per frame: the per-cube states grow only when a new cube appears.
use, intrinsic :: iso_c_binding, only : c_double, c_int
use, intrinsic :: iso_fortran_env, only : int32, int64, real32, real64
use, intrinsic :: ieee_arithmetic, only : ieee_is_finite

implicit none
private
public :: gz_view_cube, gz_view_gizmo
public :: GZ_TRANSLATE, GZ_ROTATE, GZ_SCALE, GZ_LOCAL, GZ_WORLD

! ImGuizmo's OPERATION bits
integer(int32), parameter :: TRANSLATE_X = 1_int32, TRANSLATE_Y = 2_int32, TRANSLATE_Z = 4_int32  !< Translations.
integer(int32), parameter :: GZ_TRANSLATE = 7_int32    !< TRANSLATE.
integer(int32), parameter :: GZ_ROTATE = 120_int32     !< ROTATE (with ROTATE_SCREEN).
integer(int32), parameter :: GZ_SCALE = 896_int32      !< SCALE.
! MODE
integer(int32), parameter :: GZ_LOCAL = 0_int32 !< LOCAL.
integer(int32), parameter :: GZ_WORLD = 1_int32 !< WORLD.
! MOVETYPE
integer(int32), parameter :: MT_NONE = 0_int32, MT_MOVE_X = 1_int32, MT_MOVE_Y = 2_int32, MT_MOVE_Z = 3_int32
! COLOR
! constants

type :: tripod_t
   !< TripodState.
   logical      :: below_axis(0:2) = .false.  !< mBelowAxisLimit.
   logical      :: below_plane(0:2) = .false. !< mBelowPlaneLimit.
   real(real32) :: axis_factor(0:2) = 1.0_real32 !< mAxisFactor.
endtype tripod_t

type :: cube_state_t
   !< ViewManipulateState.
   integer(int32) :: id = -1_int32                  !< mID.
   logical        :: dragging = .false.             !< mIsDragging.
   logical        :: clicking = .false.             !< mIsClicking.
   integer(int32) :: frames = 0_int32               !< mInterpolationFrames.
   real(real32)   :: up(4) = [0.0_real32, 0.0_real32, 0.0_real32, 0.0_real32] !< mInterpolationUp.
   real(real32)   :: dir(4) = [0.0_real32, 0.0_real32, 0.0_real32, 0.0_real32] !< mInterpolationDir.
endtype cube_state_t

! ImGuizmo's Style

! ImGuizmo's Context (gContext)
! FIGURE's glue

interface
   pure function c_atan2(y, x) result(r) bind(C, name='atan2')
   !< libm's atan2.
   import :: c_double
   implicit none
   real(c_double), value :: y, x !< Arguments.
   real(c_double)        :: r    !< Result.
   endfunction c_atan2

   pure function c_asin(x) result(r) bind(C, name='asin')
   !< libm's asin.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: r !< Result.
   endfunction c_asin

   pure function c_remainder(x, y) result(r) bind(C, name='remainder')
   !< libm's remainder.
   import :: c_double
   implicit none
   real(c_double), value :: x, y !< Arguments.
   real(c_double)        :: r    !< Result.
   endfunction c_remainder
endinterface

interface
   module function gz_view_cube(handle, size, corner, changed) result(status)
   !< `fig_view3d_cube`: a view cube (`ViewManipulate`) in a corner of the view drawn in this frame and window.
   integer(c_int), intent(in)  :: handle  !< View.
   real(c_double), intent(in)  :: size    !< Side [pixels].
   integer(c_int), intent(in)  :: corner  !< 0 top-right, 1 top-left, 2 bottom-right, 3 bottom-left.
   integer(c_int), intent(out) :: changed !< 1 when it turned the camera.
   integer(c_int)              :: status  !< Status.
   endfunction gz_view_cube

   module function gz_view_gizmo(handle, id, matrix, mode, space, has_snap, snap, changed) result(status)
   !< `fig_view3d_gizmo`: a gizmo (`Manipulate`) moving `matrix` (column-major 4 x 4), over the view drawn in this frame
   !< and window: mode 0 translate, 1 rotate, 2 scale; space 0 world, 1 local; snap (has_snap 1).
   integer(c_int),   intent(in)    :: handle      !< View.
   character(len=*), intent(in)    :: id          !< Gizmo ID.
   real(c_double),   intent(inout) :: matrix(16)  !< The matrix moved.
   integer(c_int),   intent(in)    :: mode        !< Mode.
   integer(c_int),   intent(in)    :: space       !< Space.
   integer(c_int),   intent(in)    :: has_snap    !< Snap given.
   real(c_double),   intent(in)    :: snap        !< Snap.
   integer(c_int),   intent(out)   :: changed     !< 1 when moved.
   integer(c_int)                  :: status      !< Status.
   endfunction gz_view_gizmo
endinterface
endmodule figure_gizmo
