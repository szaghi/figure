!< figure_test_foresight_picture, an unchanged foresight page drawn from a picture of it (szaghi/figure#17 2.6, D8).
program figure_test_foresight_picture
!< figure_test_foresight_picture, an unchanged foresight page drawn from a picture of it (szaghi/figure#17 2.6, D8).
!<
!< A figure of a dense series (20000 points over some 550 pixels, below the device's thinning) in a `foresight_view`,
!< headless: laid out on the first frame and drawn from its tape there, its picture drawn on the second frame (still
!< drawn from the tape, the texture showing from the next frame) and none over the next 98 (the view's `pictures`); the
!< frames drawn from the picture (the third, the 100th) equal to the frame drawn from the tape (threshold 0), with a
!< tenth of its vertices at most on the window's list (one quad for the page); the area moved
!< down by 10 pixels: the same picture drawn lower, none drawn again; another size and a changed figure: laid out and
!< pictured again, once each; a page whose background is not opaque (`set_pdf(background='none')`) and a view with
!< `as_picture` false: no picture, the tape drawn every frame. The captures are `figure_test_foresight_picture.*.png.tmp`,
!< removed at the end.
use, intrinsic :: iso_fortran_env, only : int8, int32, real64, output_unit, error_unit
use figure, only : app_object, FIG_OK, fig_read_image, figure_last_error, ig_begin, ig_end, ig_set_next_window, &
                   ImGuiWindowFlags_NoDecoration
use figure_core, only : core_draw_vertices, CORE_LAYER_WINDOW
use figure_drawlist, only : draw_vert
use figure_foresight, only : foresight_view
use figure_testing, only : test_capture, test_compare_image
use foresight, only : I4P, R8P, script_object

implicit none
character(len=*), parameter :: TAPE = 'figure_test_foresight_picture.tape.png.tmp'       !< The frame from the tape.
character(len=*), parameter :: PICTURE = 'figure_test_foresight_picture.picture.png.tmp' !< A frame from the picture.
character(len=*), parameter :: LATER = 'figure_test_foresight_picture.later.png.tmp'     !< The 100th frame.
integer(int32),   parameter :: W = 640_int32 !< Display width [pixels].
integer(int32),   parameter :: H = 420_int32 !< Display height [pixels].
integer(int32),   parameter :: NC = 9_int32  !< Checks.
type(app_object)              :: app        !< Application.
type(script_object)           :: script     !< foresight's interpreter, its figure.
type(foresight_view)          :: view       !< The view.
character(len=:), allocatable :: iomsg      !< A script's message.
integer(I4P)                  :: iostat     !< A script's status.
integer(int32)                :: s          !< Status.
integer(int32)                :: k          !< Frame, check.
integer(int32)                :: r0, p0     !< Renders and pictures before a step.
integer(int32)                :: nv(3)      !< The window's vertices on frames 1, 2 and 3.
real(real64)                  :: gap        !< Space above the figure [pixels].
real(real64)                  :: area(2)    !< The area's size (negative: the figure's page).
logical                       :: changed    !< The figure changed on this frame.
logical                       :: ok(NC)     !< Per check.

ok = .false.
call script%init('figure_test_foresight_picture.svg')
call script%run_text('set title "Picture"'//new_line('a')//'set samples 20000'//new_line('a')// &
                     'plot [0:6.3] sin(40*x) + 0.1*sin(900*x) w l t "dense"', iostat, iomsg)
if (iostat /= 0_I4P) then
   write(error_unit, '(2A)') 'script: ', iomsg
   error stop 1
endif
script%figure%width = 600.0_R8P
script%figure%height = 360.0_R8P
gap = 0.0_real64
area = -1.0_real64
changed = .false.
nv = 0_int32

call app%init_headless(W, H)
! 100 unchanged frames: one layout (frame 1, drawn from the tape), one picture (made on frame 2, drawn from the tape
! there), the picture drawn from frame 3 on
s = FIG_OK
do k = 1_int32, 100_int32
   if (.not. app%next_frame()) error stop 'figure_test_foresight_picture: next_frame returned false'
   call scene()
   if (k <= 3_int32) nv(k) = window_vertices()
   if (k == 1_int32) call test_capture(TAPE, s)
   if (k == 3_int32) call test_capture(PICTURE, s)
   if (k == 100_int32) call test_capture(LATER, s)
enddo
ok(1) = view%renders == 1_int32 .and. view%pictures == 1_int32 .and. s == FIG_OK
write(output_unit, '(A,3(1X,I0))') 'window vertices, frames 1 to 3:', nv
ok(2) = nv(1) > 10000_int32 .and. nv(2) >= nv(1) .and. 10_int32 * nv(3) <= nv(1)
! moved down 10 pixels: the picture drawn lower, not drawn again, no layout
gap = 10.0_real64
call frames(3_int32)
ok(3) = view%renders == 1_int32 .and. view%pictures == 1_int32
! another size: laid out and pictured again, once
area = [500.0_real64, 300.0_real64]
r0 = view%renders
p0 = view%pictures
call frames(10_int32)
ok(4) = view%renders == r0 + 1_int32 .and. view%pictures == p0 + 1_int32
! the figure changed: laid out and pictured again, once
call script%run_text('set title "Changed"', iostat, iomsg)
changed = .true.
r0 = view%renders
p0 = view%pictures
call frames(1_int32)
changed = .false.
call frames(10_int32)
ok(5) = view%renders == r0 + 1_int32 .and. view%pictures == p0 + 1_int32 .and. iostat == 0_I4P
! a page without an opaque background: no picture, the tape every frame
call script%figure%set_pdf(background='none')
changed = .true.
p0 = view%pictures
call frames(1_int32)
changed = .false.
call frames(5_int32)
ok(6) = view%pictures == p0 .and. .not. view%device%opaque
! a view that keeps no picture
call script%figure%set_pdf(background='white')
view%as_picture = .false.
changed = .true.
p0 = view%pictures
call frames(1_int32)
changed = .false.
call frames(5_int32)
ok(7) = view%pictures == p0 .and. view%device%opaque
call app%destroy()
! the pictures: the frames from the picture equal to the frame from the tape
ok(8) = test_compare_image(PICTURE, TAPE, threshold=0_int32, stat=s) .and. s == FIG_OK
if (.not. ok(8)) call differences(PICTURE, TAPE)
ok(8) = ok(8) .and. test_compare_image(LATER, TAPE, threshold=0_int32, stat=s) .and. s == FIG_OK
ok(9) = view%picture_seconds > 0.0_real64 .and. view%picture_seconds < 5.0_real64
write(output_unit, '(A,F0.4,A,F0.4,A)') 'layout: ', 1000.0_real64 * view%render_seconds, ' ms, picture: ', &
   1000.0_real64 * view%picture_seconds, ' ms'
call view%release()
call remove(TAPE)
call remove(PICTURE)
call remove(LATER)
call remove('figure_test_foresight_picture.svg')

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
   if (ig_begin('picture', flags=ImGuiWindowFlags_NoDecoration)) then
      if (area(1) > 0.0_real64) then
         call view%draw('fig', script%figure, width=area(1), height=area(2), changed=changed, stat=st)
      else
         call view%draw('fig', script%figure, changed=changed, stat=st)
      endif
      if (st /= FIG_OK) write(error_unit, '(2A)') 'draw: ', figure_last_error()
   endif
   call ig_end()
   endsubroutine scene

   function window_vertices() result(n)
   !< The vertices on the window's list after the scene.
   integer(int32)                     :: n      !< Vertices.
   type(draw_vert), pointer, contiguous :: vtx(:) !< They.

   if (ig_begin('picture', flags=ImGuiWindowFlags_NoDecoration)) then
      call core_draw_vertices(CORE_LAYER_WINDOW, vtx, n)
   else
      n = -1_int32
   endif
   call ig_end()
   endfunction window_vertices

   subroutine frames(n)
   !< `n` frames of the scene.
   integer(int32), intent(in) :: n !< Frames.
   integer(int32)             :: j !< Frame.

   do j = 1_int32, n
      if (.not. app%next_frame()) error stop 'figure_test_foresight_picture: next_frame returned false'
      call scene()
   enddo
   endsubroutine frames

   subroutine differences(a, b)
   !< Where pictures `a` and `b` differ: the pixels, the largest difference of a channel, their bounding box.
   character(len=*), intent(in) :: a, b  !< Pictures.
   integer(int8), allocatable   :: pa(:,:,:), pb(:,:,:) !< Pixels.
   integer(int32), allocatable  :: d(:,:) !< Largest difference of each pixel.
   integer(int32)               :: sa, sb, i, j !< Statuses, column, row.
   integer(int32)               :: box(4) !< Columns and rows differing: first, last.

   call fig_read_image(a, pa, sa)
   call fig_read_image(b, pb, sb)
   if (sa /= FIG_OK .or. sb /= FIG_OK) return
   if (any(shape(pa) /= shape(pb))) return
   d = maxval(abs(unsigned(pa) - unsigned(pb)), dim=1)
   box = [huge(1_int32), 0_int32, huge(1_int32), 0_int32]
   do j = 1_int32, size(d, 2, kind=int32)
      do i = 1_int32, size(d, 1, kind=int32)
         if (d(i, j) == 0_int32) cycle
         box = [min(box(1), i), max(box(2), i), min(box(3), j), max(box(4), j)]
      enddo
   enddo
   write(error_unit, '(A,I0,A,I0,A,4(1X,I0))') 'differences: ', count(d > 0_int32), ' pixels, largest ', maxval(d), &
      ', columns and rows', box
   endsubroutine differences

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
endprogram figure_test_foresight_picture
