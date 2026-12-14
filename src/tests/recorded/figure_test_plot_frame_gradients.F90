!< figure_test_plot_frame_gradients, the Fortran plot frame's edited colormaps (`ig_gradient_edit`), as recorded.
program figure_test_plot_frame_gradients
!< figure_test_plot_frame_gradients, the Fortran plot frame's edited colormaps (`ig_gradient_edit`), as recorded.
!<
!< szaghi/figure#15 P10 (what P10-P12 left, night 2026-11-23 step 08), P27 (K12). Three maps (ImPlot's Viridis, the
!< bundled batlow, a user's loaded from a CSV) are edited with FIGURE's gradient editor (`ig_gradient_edit`,
!< figure_gradient_edit; scripted: a double click on the stops' row adds a stop, a drag moves the first one), which
!< edits the Fortran frame's registry. Checked against the values recorded where the registry, given the stops of the
!< former path's editor (ImGradient), equalled ImPlot's (figure_test_expect), to the bit:
!<
!< 1. the stops of each map after the edit (`cm_stops`; an edit made: more stops than before);
!< 2. the keys of each map and of its variants registered before the edit (`_r`, levels: rewritten from the edited
!<    keys) and after it (`cm_key`);
!< 3. the registry's `cm_generation` raised by the edits, not by giving the same stops again (`cm_edit_stops`); the
!<    refusals (a reversed map, a qualitative one) with their messages.
!<
!< The CSV is `figure_test_plot_frame_gradients.csv.tmp`, removed at the end (FIGURE_TEST_KEEP=1 keeps it).
use, intrinsic :: iso_fortran_env, only : int32, real64, output_unit
use figure, only : app_object, ig_begin, ig_end, ig_gradient_edit, ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_cimgui_enums, only : ImGuiStyleVar_ItemSpacing
use figure_core, only : core_frame_height, core_style_vec2
use figure_plot_colormaps, only : cm_colormap, cm_edit_stops, cm_generation, cm_key, cm_load, cm_size, cm_stops
use figure_test_expect, only : expect, expect_done
use figure_testing, only : test_drag, test_mouse_button, test_mouse_move, test_next_frame

implicit none
integer(int32), parameter :: W = 640_int32      !< Display width [pixels].
integer(int32), parameter :: H = 200_int32      !< Display height [pixels].
character(len=*), parameter :: CSV = 'figure_test_plot_frame_gradients.csv.tmp' !< The user's map.
character(len=8), parameter :: MAPS(3) = ['Viridis ', 'batlow  ', 'grad_u  '] !< The maps edited.
type(app_object)          :: app                !< Application.
logical                   :: test_passed(4)     !< Outcome: edits made, generations, refusals, recorded checks.
integer(int32)            :: m, f, st, g0, i, n0 !< Map, frame, status, a generation, counter, stops before.
real(real64)              :: row, sp(2)         !< The editor's row, the item spacing.
real(real64),     allocatable :: p(:), c(:,:)   !< Stops.
character(len=:), allocatable :: msg           !< A message.
character(len=16)         :: keep               !< FIGURE_TEST_KEEP.
logical                   :: moved              !< An edit.

call app%init_headless(W, H)
call test_mouse_move(-100.0_real64, -100.0_real64)
call write_csv()
call cm_load('grad_u', CSV, st, msg)
call variants() ! registered before the edits
test_passed = .true.
do m = 1_int32, 3_int32
   call cm_stops(trim(MAPS(m)), p, c, st, msg)
   n0 = size(p)
   g0 = cm_generation()
   do f = 1_int32, 14_int32
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_gradients: next_frame returned false headless'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('gradient', flags=ImGuiWindowFlags_NoDecoration)) &
         moved = ig_gradient_edit('##g'//trim(MAPS(m)), trim(MAPS(m)), width=500.0_real64)
      call ig_end()
      if (f == 1_int32) then
         row = core_frame_height()
         call core_style_vec2(ImGuiStyleVar_ItemSpacing, sp(1), sp(2))
         call double_click(8.0_real64 + 190.0_real64, 8.0_real64 + row + sp(2) + 0.5_real64 * row)
      endif
      if (f == 7_int32) call test_drag(8.0_real64 + 0.5_real64 * row, 8.0_real64 + row + sp(2) + 0.5_real64 * row, &
                                       8.0_real64 + 0.5_real64 * row + 70.0_real64, &
                                       8.0_real64 + row + sp(2) + 0.5_real64 * row)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 20_int32
      if (.not. app%next_frame()) error stop 'figure_test_plot_frame_gradients: next_frame returned false headless'
   enddo
   call cm_stops(trim(MAPS(m)), p, c, st, msg)
   test_passed(2) = test_passed(2) .and. st == 0_int32 .and. cm_generation() > g0
   call cm_edit_stops(trim(MAPS(m)), p, c, st, msg) ! the stops sorted (the editor keeps its own order): the same map
   g0 = cm_generation()
   call cm_edit_stops(trim(MAPS(m)), p, c, st, msg) ! the same stops again: nothing done
   test_passed(2) = test_passed(2) .and. st == 0_int32 .and. cm_generation() == g0
   call expect('map '//trim(MAPS(m))//' stops positions', p)
   call expect('map '//trim(MAPS(m))//' stops colours', reshape(c, [size(c)]))
   if (size(p) <= n0) then
      test_passed(1) = .false.
      write(output_unit, '(A,2(I0,1X))') 'stops of '//trim(MAPS(m))//' (before, after): ', n0, size(p)
   endif
enddo
call variants() ! registered after the edits
call keys()
call cm_edit_stops('Viridis_r', p, c, st, msg)
test_passed(3) = msg == "ig_gradient_edit: 'Viridis_r' is a reversed map: edit 'Viridis'"
call cm_edit_stops('Deep', p, c, st, msg)
test_passed(3) = test_passed(3) .and. &
                 msg == "ig_gradient_edit: 'Deep' is qualitative (a list of colours, not a scale): it has no gradient"
call app%destroy()
call get_environment_variable('FIGURE_TEST_KEEP', keep)
if (len_trim(keep) == 0) call remove_csv()
call expect_done(test_passed(4))

write(output_unit, '(A,*(L2))') 'figure_test_plot_frame_gradients checks:', test_passed
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(test_passed)
if (.not. all(test_passed)) error stop 1

contains
   function itoa(i) result(t)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Integer.
   character(len=:), allocatable :: t !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   t = trim(b)
   endfunction itoa

   subroutine write_csv()
   !< The user's map: five colours.
   integer(int32) :: u !< Unit.

   open(newunit=u, file=CSV, status='replace', action='write')
   write(u, '(A)') '0.1 0.1 0.3'
   write(u, '(A)') '0.2 0.5 0.6'
   write(u, '(A)') '0.9 0.9 0.8'
   write(u, '(A)') '0.8 0.4 0.1'
   write(u, '(A)') '0.5 0.0 0.1'
   close(u)
   endsubroutine write_csv

   subroutine remove_csv()
   !< The user's map's file.
   integer(int32) :: u, ios !< Unit, status.

   open(newunit=u, file=CSV, status='old', iostat=ios)
   if (ios == 0) close(u, status='delete')
   endsubroutine remove_csv

   subroutine double_click(x, y)
   !< A double click queued at (x, y).
   real(real64), intent(in) :: x, y !< Pixel.

   call test_mouse_move(x, y)
   call test_next_frame()
   call test_mouse_button(.true.)
   call test_next_frame()
   call test_mouse_button(.false.)
   call test_next_frame()
   call test_mouse_button(.true.)
   call test_next_frame()
   call test_mouse_button(.false.)
   endsubroutine double_click

   subroutine variants()
   !< The maps' variants registered (their ids found again by name).
   integer(int32) :: k, id !< Map, id.

   do k = 1_int32, 3_int32
      id = cm_colormap(trim(MAPS(k))//'_r')
      id = cm_colormap(trim(MAPS(k)), 7_int32)
      id = cm_colormap(trim(MAPS(k))//'_r', 5_int32)
   enddo
   id = cm_colormap('Viridis', 9_int32)
   endsubroutine variants

   subroutine keys()
   !< The keys of each map and its variants.
   integer(int32)                :: k, v, lv, id, j !< Map, variant, levels, id, key.
   character(len=:), allocatable :: nm              !< Name.
   integer(int32), parameter     :: LEVS(4) = [0_int32, 0_int32, 7_int32, 5_int32] !< Variants' levels.

   do k = 1_int32, 3_int32
      do v = 1_int32, 5_int32
         nm = trim(MAPS(k))
         if (v == 2_int32 .or. v == 4_int32) nm = nm//'_r'
         lv = 0_int32
         if (v <= 4_int32) lv = LEVS(v)
         if (v == 5_int32) then
            if (k /= 1_int32) cycle
            lv = 9_int32
         endif
         if (lv > 0_int32) then
            id = cm_colormap(nm, lv)
         else
            id = cm_colormap(nm)
         endif
         call expect('keys '//nm//' levels '//itoa(lv), [(cm_key(id, j), j = 0_int32, cm_size(id) - 1_int32)])
      enddo
   enddo
   endsubroutine keys
endprogram figure_test_plot_frame_gradients
