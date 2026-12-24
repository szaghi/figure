!< figure_test_foresight_widget, a foresight figure in a window, laid out again only when it changes (szaghi/figure#17 1.3).
program figure_test_foresight_widget
!< figure_test_foresight_widget, a foresight figure in a window, laid out again only when it changes (szaghi/figure#17 1.3).
!<
!< A gallery-like figure (foresight's script interpreter: a title, a key, two curves, one dashed, points) in a
!< `foresight_view`, headless: laid out once over 100 unchanged frames (the view's `renders`), again when its area
!< changes size, when the program says the figure changed and after `invalidate`, and not after; a frame drawn from the view's tape (no
!< layout) is the same picture as the frame that laid it out (threshold 0), and the area moved down by 10 pixels draws
!< the same picture moved (the tape replayed elsewhere, no layout; within 2 a channel); `ig_foresight` keeps its own view by label (one
!< layout over 10 frames, through `figure_last_error` nothing reported); the same window in remote mode (no client)
!< gives the same picture as in headless mode (test_compare_image's defaults). The captures are
!< `figure_test_foresight_widget.*.png.tmp`, removed at the end.
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, real64, output_unit, error_unit
use figure, only : app_object, FIG_OK, fig_read_image, figure_last_error, ig_begin, ig_end, &
                   ig_set_next_window, ImGuiWindowFlags_NoDecoration
use figure_foresight, only : foresight_view, ig_foresight
use figure_testing, only : test_capture, test_compare_image
use foresight, only : I4P, R8P, script_object

implicit none
character(len=*), parameter :: LAID = 'figure_test_foresight_widget.laid.png.tmp'     !< The frame that lays out.
character(len=*), parameter :: KEPT = 'figure_test_foresight_widget.kept.png.tmp'     !< A frame from the tape.
character(len=*), parameter :: MOVED = 'figure_test_foresight_widget.moved.png.tmp'   !< The area 10 pixels down.
character(len=*), parameter :: REMOTE = 'figure_test_foresight_widget.remote.png.tmp' !< Remote mode's.
integer(int32),   parameter :: W = 640_int32 !< Display width [pixels].
integer(int32),   parameter :: H = 420_int32 !< Display height [pixels].
integer(int32),   parameter :: NC = 10_int32 !< Checks.
type(app_object)              :: app        !< Application.
type(script_object)           :: script     !< foresight's interpreter, its figure.
type(foresight_view)          :: view       !< The view.
character(len=:), allocatable :: iomsg      !< A script's message.
integer(I4P)                  :: iostat     !< A script's status.
integer(int32)                :: s          !< Status.
integer(int32)                :: k          !< Frame, check.
integer(int32)                :: r0         !< Renders before a step.
real(real64)                  :: gap        !< Space above the figure [pixels].
real(real64)                  :: area(2)    !< The area's size (negative: the figure's page).
logical                       :: changed    !< The figure changed on this frame.
logical                       :: widget     !< Draw through ig_foresight.
logical                       :: ok(NC)     !< Per check.

ok = .false.
call script%init('figure_test_foresight_widget.svg')
call script%run_text('set title "Widget"'//new_line('a')//'set key top left'//new_line('a')// &
                     'set xlabel "x"; set ylabel "y"'//new_line('a')// &
                     'plot [0:6.3] sin(x) w lp pt 7 t "sin", cos(x) w l dt 2 t "cos"', iostat, iomsg)
if (iostat /= 0_I4P) then
   write(error_unit, '(2A)') 'script: ', iomsg
   error stop 1
endif
script%figure%width = 600.0_R8P
script%figure%height = 360.0_R8P
gap = 0.0_real64
area = -1.0_real64
changed = .false.
widget = .false.

call app%init_headless(W, H)
! 100 unchanged frames: one layout; the frame after it from the tape, the same picture
s = FIG_OK
do k = 1_int32, 100_int32
   if (.not. app%next_frame()) error stop 'figure_test_foresight_widget: next_frame returned false'
   call scene()
   if (k == 1_int32) call test_capture(LAID, s)
   if (k == 2_int32) call test_capture(KEPT, s)
enddo
ok(1) = view%renders == 1_int32 .and. s == FIG_OK
! moved down: the tape drawn 10 pixels lower, no layout
gap = 10.0_real64
call frames(2_int32, MOVED)
ok(2) = view%renders == 1_int32
! another size: laid out again, once
area = [500.0_real64, 300.0_real64]
r0 = view%renders
call frames(10_int32)
ok(3) = view%renders == r0 + 1_int32
! the figure changed: laid out again, once
call script%run_text('set title "Changed"', iostat, iomsg)
changed = .true.
r0 = view%renders
call frames(1_int32)
changed = .false.
call frames(10_int32)
ok(4) = view%renders == r0 + 1_int32 .and. iostat == 0_I4P
! invalidated: laid out again, once
call view%invalidate()
r0 = view%renders
call frames(5_int32)
ok(10) = view%renders == r0 + 1_int32
! ig_foresight: its own view, one layout over 10 frames, nothing reported
area = -1.0_real64
gap = 0.0_real64
widget = .true.
call frames(10_int32)
ok(5) = len(figure_last_error()) == 0
widget = .false.
call frames(1_int32)
call app%destroy()
! the pictures: the tape's frame equal to the layout's, the moved one equal to it shifted down 10 pixels
ok(6) = test_compare_image(KEPT, LAID, threshold=0_int32, stat=s) .and. s == FIG_OK
ok(7) = shifted(MOVED, LAID, 10_int32)
! remote mode: the same window, the same picture
call remote_mode(ok(8))
ok(9) = view%render_seconds > 0.0_real64 .and. view%render_seconds < 5.0_real64
write(output_unit, '(A,F0.4,A)') 'render on change: ', 1000.0_real64 * view%render_seconds, ' ms'
call view%release()
call remove(LAID)
call remove(KEPT)
call remove(MOVED)
call remove(REMOTE)
call remove('figure_test_foresight_widget.svg')

do k = 1_int32, NC
   write(output_unit, '(A,I0,A,L1)') 'check ', k, ': ', ok(k)
enddo
write(output_unit, '(A,L1)') 'Are all tests passed? ', all(ok)
if (.not. all(ok)) error stop 1

contains
   subroutine scene()
   !< The window, `gap` pixels below the display's top: the figure at its page size (or `area`).
   integer(int32) :: st !< Status.

   call ig_set_next_window(0.0_real64, gap, real(W, real64), real(H, real64), always=.true.)
   if (ig_begin('widget', flags=ImGuiWindowFlags_NoDecoration)) then
      if (widget) then
         call ig_foresight('fig', script%figure, stat=st)
      elseif (area(1) > 0.0_real64) then
         call view%draw('fig', script%figure, width=area(1), height=area(2), changed=changed, stat=st)
      else
         call view%draw('fig', script%figure, changed=changed, stat=st)
      endif
      if (st /= FIG_OK) write(error_unit, '(2A)') 'draw: ', figure_last_error()
   endif
   call ig_end()
   endsubroutine scene

   subroutine frames(n, shot)
   !< `n` frames of the scene, the last captured to `shot` (written when the next frame begins).
   integer(int32),   intent(in)           :: n    !< Frames.
   character(len=*), intent(in), optional :: shot !< Capture of the last.
   integer(int32)                         :: j    !< Frame.

   do j = 1_int32, n
      if (.not. app%next_frame()) error stop 'figure_test_foresight_widget: next_frame returned false'
      call scene()
      if (j == n .and. present(shot)) call test_capture(shot)
   enddo
   endsubroutine frames

   subroutine remote_mode(same)
   !< The first scene in remote mode (no browser connected): its capture equal to headless mode's.
   logical, intent(out)  :: same !< Equal.
   type(foresight_view)  :: fresh !< A new view (a new display).
   integer(int32)        :: port  !< Port.
   integer(int32)        :: st    !< Status.

   same = .false.
   call view%release()
   view = fresh
   gap = 0.0_real64
   area = -1.0_real64
   call script%run_text('set title "Widget"', iostat, iomsg)
   call app%init_remote(port=0_int32, port_used=port, width=W, height=H, quiet=.true., stat=st)
   if (st /= FIG_OK) then
      write(error_unit, '(A,I0)') 'remote: init_remote status ', st
      return
   endif
   call app%set_lazy(.false.)
   call frames(2_int32, REMOTE)
   call frames(1_int32)
   call app%destroy()
   same = test_compare_image(REMOTE, KEPT, stat=st) .and. st == FIG_OK
   if (.not. same) write(error_unit, '(2A)') 'remote: ', figure_last_error()
   endsubroutine remote_mode

   function shifted(a, b, dy) result(same)
   !< Whether picture `a` is picture `b` moved down by `dy` rows, over the rows both show.
   character(len=*), intent(in) :: a, b  !< Pictures.
   integer(int32),   intent(in) :: dy    !< Rows.
   logical                      :: same  !< Equal.
   integer(int8), allocatable   :: pa(:,:,:), pb(:,:,:) !< Pixels.
   integer(int32)               :: sa, sb !< Statuses.

   same = .false.
   call fig_read_image(a, pa, sa)
   call fig_read_image(b, pb, sb)
   if (sa /= FIG_OK .or. sb /= FIG_OK) return
   if (any(shape(pa) /= shape(pb))) return
   ! within 2 a channel, test_compare_image's default (the vertices' single-precision positions round apart in the
   ! last bit once moved)
   same = all(abs(unsigned(pa(:, :, dy + 1:size(pa, 3))) - unsigned(pb(:, :, 1:size(pb, 3) - dy))) <= 2_int32)
   endfunction shifted

   elemental function unsigned(b) result(v)
   !< A byte's value, 0..255.
   integer(int8), intent(in) :: b !< Byte.
   integer(int32)            :: v !< Value.

   v = int(b, int32)
   if (v < 0_int32) v = v + 256_int32
   endfunction unsigned

   subroutine remove(path)
   !< Delete a file if it exists.
   character(len=*), intent(in) :: path !< File.
   integer(int32)               :: u, ios !< Unit, status.
   logical                      :: there  !< Exists.

   inquire(file=path, exist=there)
   if (.not. there) return
   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete')
   endsubroutine remove
endprogram figure_test_foresight_widget
