!< figure_test_render, the Fortran CPU renderer's pictures of frames of several kinds, headless, as recorded.
program figure_test_render
!< figure_test_render, the Fortran CPU renderer's pictures of frames of several kinds, headless, as recorded.
!<
!< szaghi/figure#15 P9's gate on the CPU renderer, P27 (K12). Frames of several kinds, each captured headless
!< (`test_capture`: on the Fortran path the app's pictures are the Fortran renderer's, figure_render_cpu, which
!< figure_renderer installs) and compared with the picture recorded from it where it equalled the native layer's C++
!< renderer (figure_swrast.cpp) on the same draw data, to the bit (figure_test_expect's `expect_picture`, src/tests/data/
!< sbs, at the defaults: |d| <= 2, no pixel failing): widgets and text; a line plot and a heatmap; a field image
!< (`ip_field_image`: a texture and the samplers' callbacks); a user texture drawn nearest (scaled up 8 times) and
!< linear; a drawing with a vertex far beyond the picture (the clipped path); a frame rendered with 3 threads (the
!< renderer's threads set by `loop_render_threads`, the default again after it). Pixels of each scene are checked to be
!< drawn (not the clear colour only). The captures are `figure_test_render.*.png.tmp`, removed at the end
!< (FIGURE_TEST_KEEP=1 keeps them).
use, intrinsic :: iso_c_binding, only : c_int
use, intrinsic :: iso_fortran_env, only : int8, int32, real64, output_unit
use figure, only : app_object, fig_read_image, figure_last_error, ig_begin, ig_button, ig_checkbox, ig_draw_line, &
                   ig_draw_polygon, ig_end, ig_image, ig_set_next_window, ig_text, ip_begin_plot, ip_end_plot,      &
                   ip_field_image, ip_heatmap, ip_line, texture_object, ImGuiWindowFlags_NoDecoration, FIG_OK
use figure_hub_loop, only : loop_render_threads
use figure_test_expect, only : expect_done, expect_picture
use figure_testing, only : test_capture, test_mouse_move

implicit none
integer(int32),   parameter :: W = 480_int32     !< Display width [pixels].
integer(int32),   parameter :: H = 360_int32     !< Display height [pixels].
integer(int32),   parameter :: NSCENE = 6_int32  !< Scenes.
character(len=8), parameter :: SCENES(NSCENE) = [character(len=8) :: 'widgets', 'plot', 'field', 'texture', 'far', &
                                                 'threads'] !< Their names.
type(app_object)            :: app               !< Application.
type(texture_object)        :: tex               !< A user texture, nearest.
type(texture_object)        :: tex_smooth        !< ... linear.
integer(int8), allocatable  :: rgba(:,:,:)       !< Its pixels.
real(real64)                :: x(200), y(200)    !< A line.
real(real64)                :: f(40, 30)         !< A field.
logical                     :: drawn(NSCENE)     !< Per-scene: the picture is not the clear colour only.
integer(int32)              :: scene, fr, s, i, j !< Counters, status.
logical                     :: check             !< A check box.
character(len=16)           :: keep              !< FIGURE_TEST_KEEP.

do i = 1, 200
   x(i) = real(i - 1, real64) * 0.05_real64
   y(i) = sin(x(i)) + 0.2_real64 * sin(7.0_real64 * x(i))
enddo
do j = 1, 30
   do i = 1, 40
      f(i, j) = sin(0.2_real64 * real(i, real64)) * cos(0.25_real64 * real(j, real64))
   enddo
enddo
allocate(rgba(4, 8, 6))
do j = 1, 6
   do i = 1, 8
      rgba(:, i, j) = int([mod(37 * i, 256) - 128, mod(53 * j, 256) - 128, mod(17 * (i + j), 256) - 128, 127], int8)
   enddo
enddo
check = .true.

call app%init_headless(W, H)
call tex%init(8_int32, 6_int32, smooth=.false.)
call tex%update(rgba)
call tex_smooth%init(8_int32, 6_int32, smooth=.true.)
call tex_smooth%update(rgba)
call test_mouse_move(-100.0_real64, -100.0_real64)
drawn = .false.
do scene = 1_int32, NSCENE
   s = int(loop_render_threads(merge(3_c_int, 0_c_int, SCENES(scene) == 'threads')), int32)
   do fr = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_render: next_frame returned false in headless mode'
      call ig_set_next_window(0.0_real64, 0.0_real64, real(W, real64), real(H, real64), always=.true.)
      if (ig_begin('render', flags=ImGuiWindowFlags_NoDecoration)) call draw(SCENES(scene))
      call ig_end()
      if (fr == 3_int32) call test_capture(shot(scene), s)
   enddo
   if (.not. app%next_frame()) error stop 'figure_test_render: next_frame returned false in headless mode' ! renders
   drawn(scene) = check_picture(scene)
   if (.not. drawn(scene)) write(output_unit, '(A,A,A,A)') 'scene ', trim(SCENES(scene)), ': not drawn: ', &
                                                         figure_last_error()
enddo
s = int(loop_render_threads(0_c_int), int32)
call tex%destroy()
call tex_smooth%destroy()
call app%destroy()
call get_environment_variable('FIGURE_TEST_KEEP', keep)
if (len_trim(keep) == 0) call remove_files()

write(output_unit, '(A,*(L2))') 'figure_test_render drawn:', drawn
call expect_done()
if (.not. all(drawn)) error stop 1
write(output_unit, '(A)') 'figure_test_render: all checks passed'

contains
   function shot(k) result(name)
   !< A scene's capture.
   integer(int32), intent(in)    :: k    !< Scene.
   character(len=:), allocatable :: name !< File.

   name = 'figure_test_render.'//trim(SCENES(k))//'.png.tmp'
   endfunction shot

   function check_picture(k) result(drawn)
   !< A scene's capture checked against the recording (`expect_picture`, label the scene's name); its pixels not the
   !< clear colour only.
   integer(int32), intent(in) :: k     !< Scene.
   logical                    :: drawn !< Not the clear colour only.
   integer(int8), allocatable :: px(:,:,:) !< The capture, rgba(4, width, height).
   integer(int8), allocatable :: rgb(:)    !< ... RGB, rows from the top.
   integer(int32)             :: st, n, p  !< Status, pixels, pixel.

   drawn = .false.
   call fig_read_image(shot(k), px, st)
   if (st /= FIG_OK) return
   n = size(px, 2, int32) * size(px, 3, int32)
   rgb = reshape(px(1:3, :, :), [3 * n])
   call expect_picture(trim(SCENES(k)), rgb, size(px, 2, int32), size(px, 3, int32))
   do p = 2_int32, n
      if (any(rgb(3 * p - 2:3 * p) /= rgb(1:3))) then
         drawn = .true.
         exit
      endif
   enddo
   endfunction check_picture

   subroutine draw(what)
   !< One scene's content.
   character(len=*), intent(in) :: what !< Scene.
   logical                      :: clicked !< A button (never clicked).

   select case (what)
   case ('widgets', 'threads')
      call ig_text('Widgets and text: the quick brown fox jumps over the lazy dog 0123456789')
      clicked = ig_button('A button')
      if (ig_checkbox('A check box', check)) continue
   case ('plot')
      if (ip_begin_plot('line', width=460.0_real64, height=160.0_real64)) then
         call ip_line('sin', x, y)
         call ip_end_plot()
      endif
      if (ip_begin_plot('heat', width=460.0_real64, height=160.0_real64)) then
         call ip_heatmap('f', f, 0.0_real64, 4.0_real64, 0.0_real64, 3.0_real64, label_format='%.1f')
         call ip_end_plot()
      endif
   case ('field')
      if (ip_begin_plot('field', width=460.0_real64, height=320.0_real64)) then
         call ip_field_image('f', f, 0.0_real64, 4.0_real64, 0.0_real64, 3.0_real64)
         call ip_end_plot()
      endif
   case ('texture')
      call ig_image(tex, width=64.0_real64, height=48.0_real64)
      call ig_image(tex_smooth, width=200.0_real64, height=150.0_real64)
   case ('far')
      call ig_draw_line(10.0_real64, 300.0_real64, 9.0e6_real64, 4.0e6_real64, [1.0_real64, 0.8_real64, 0.2_real64])
      call ig_draw_polygon([20.0_real64, 400.0_real64, -3.0e6_real64], [20.0_real64, 60.0_real64, 5.0e6_real64], &
                           [0.3_real64, 0.6_real64, 1.0_real64, 0.7_real64], filled=.true.)
   endselect
   endsubroutine draw

   subroutine remove_files()
   !< The captures.
   integer(int32) :: unit, ios, k !< Unit, status, counter.

   do k = 1_int32, NSCENE
      open(newunit=unit, file=shot(k), status='old', iostat=ios)
      if (ios == 0) close(unit, status='delete')
   enddo
   endsubroutine remove_files
endprogram figure_test_render
