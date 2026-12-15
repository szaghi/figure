!< figure_test_markdown_frame, the Fortran path's Markdown renderer (`md_markdown`), recorded where it equalled imgui_rich_md.
program figure_test_markdown_frame
!< figure_test_markdown_frame, the Fortran path's Markdown renderer (`md_markdown`), recorded where it equalled imgui_rich_md.
!<
!< szaghi/figure#15 P15, P27 (K12). Each case draws one Markdown text on a few frames with the Fortran renderer
!< (figure_markdown_render's `md_markdown`) in a window `Markdown###fortran`, 40 frames apart, checked against the
!< values recorded from B where it equalled imgui_rich_md (`ig_markdown`, drawn by the same calls in a window of its
!< own; figure_test_expect). Checked on every frame: the cursor where the text starts and where it ends, whether a link
!< was clicked, to the bit; per case the URL reported and the last frame's picture (|d| <= 2, no pixel failing).
!< Scripted input, the same frames after each case's start: a click on a link (reported), on a link to a heading
!< (scrolled to, not reported) and to a missing one (reported as `#` and its anchor), a mouse resting on a link (its
!< tooltip), a double click (a word selected), a drag (a range selected), a right click (the menu). The cases:
!<
!< 1. headings `#` to `######`, paragraphs wrapped, emphasis, strong, both, code spans, strikethrough, underline, words
!<    glued across the markup, soft and hard breaks;
!< 2. lists: `*`, `-`, `+` bullets, ordered (`1.`, `3)`), nested, loose, tasks done and not;
!< 3. a code block (and one in a list), quotes nested, the five admonitions, thematic breaks;
!< 4. tables: header, left, centred and right-aligned cells, emphasis and code in cells, a wide one wrapped;
!< 5. imgui_rich_md's HTML: `<br>`, `<hr>`, `<u>`, `<sub>`, `<sup>`, `<kbd>`, `<mark>`, `<md-error>`, `<details>` (closed
!<    and open), `<pre>`, `<center>`, `<div>`, comments, `&nbsp;`, entities;
!< 6. images: a file at its size, one wider than the window (scaled down), `<img>` with a width, a URL (not drawn), a
!<    missing file (broken), an image in a link;
!< 7. figure_test_markdown's golden text;
!< 8. a click on a link; 9. a click on a link to a heading below (the window scrolls); 10. a link to a missing heading;
!< 11. the mouse resting on a link (the tooltip); 12. a double click on a word, then a drag (a selection); 13. a right
!< click on the text (the menu).
!<
!< The pictures are `figure_test_markdown_frame.*.png.tmp`, removed once checked (FIGURE_TEST_KEEP=1 keeps them), and
!< the images of case 6, removed at the end.
use, intrinsic :: iso_c_binding, only : c_int, c_loc
use, intrinsic :: iso_fortran_env, only : int8, int32, real64, output_unit
use figure, only : app_object, FIG_OK, ig_begin, ig_cursor_screen_pos, ig_end, ig_set_next_window
use figure_image_files, only : img_write
use figure_markdown_render, only : md_markdown
use figure_testing, only : test_capture, test_click, test_drag, test_mouse_move
use figure_core_state, only : cs_ctx
use figure_test_b_ui, only : b_ui_linux_keys
use figure_test_expect, only : expect, expect_done
use figure_test_expect_capture, only : expect_capture

implicit none
integer(int32),   parameter :: W = 640_int32        !< Display width [pixels].
integer(int32),   parameter :: H = 400_int32        !< Display height [pixels].
integer(int32),   parameter :: NCASE = 13_int32     !< Cases.
integer(int32),   parameter :: NFMAX = 48_int32     !< Frames of a case at most.
integer(int32),   parameter :: NSTATE = 5_int32     !< Values checked per frame.
character(len=*), parameter :: LF = achar(10)       !< Line feed.
character(len=*), parameter :: IMAGE = 'figure_test_markdown_frame.image.png.tmp' !< A picture.
character(len=*), parameter :: WIDE = 'figure_test_markdown_frame.wide.png.tmp'   !< A picture wider than the window.
character(len=*), parameter :: RHO = char(207)//char(129)              !< U+03C1.
character(len=*), parameter :: NABLA = char(226)//char(136)//char(135) !< U+2207.
type(app_object)              :: app                 !< Application.
real(real64)                  :: state(NSTATE, NFMAX) !< Per frame: start x, y, end x, y, clicked.
character(len=256)            :: url_reported        !< The URL reported.
character(len=:), allocatable :: text                !< The case's Markdown.
real(real64)                  :: x0, y0              !< Where the text starts (the first frame's).
integer(int32)                :: c, f, s, i          !< Case, frame, status, counter.
character(len=16)             :: keep                !< FIGURE_TEST_KEEP.

call app%init_headless(W, H)
if (.not. allocated(cs_ctx)) error stop 'figure_test_markdown_frame: the application has no context'
call b_ui_linux_keys(cs_ctx) ! the recordings' (Linux) keyboard, on every platform: figure_test_b_ui
call test_mouse_move(-100.0_real64, -100.0_real64)
call write_images()
do c = 1_int32, NCASE
   text = case_text(c)
   state = 0.0_real64
   url_reported = ''
   do f = 1_int32, nframes(c)
      if (.not. app%next_frame()) error stop 'figure_test_markdown_frame: next_frame returned false headless'
      call draw_case(c, f)
      if (f == nframes(c)) call test_capture(picture(c), s)
      if (f == 1_int32) then
         x0 = state(1, 1)
         y0 = state(2, 1)
      endif
      call act(c, f)
   enddo
   call test_mouse_move(-100.0_real64, -100.0_real64)
   do i = 1_int32, 40_int32 ! the cases apart
      if (.not. app%next_frame()) error stop 'figure_test_markdown_frame: next_frame returned false headless'
   enddo
   do f = 1_int32, nframes(c)
      call expect('f' // itoa(f) // ' case ' // itoa(c) // ' state', state(:, f))
   enddo
   call expect('case ' // itoa(c) // ' url', trim(url_reported))
   call expect_capture('case ' // itoa(c) // ' picture', picture(c))
enddo
call app%destroy()
call get_environment_variable('FIGURE_TEST_KEEP', keep)
if (len_trim(keep) == 0) call remove_files()
call expect_done()

write(output_unit, '(A)') 'figure_test_markdown_frame: every recorded check passed'

contains
   pure function nframes(k) result(n)
   !< A case's frames.
   integer(int32), intent(in) :: k !< Case.
   integer(int32)             :: n !< Frames.

   select case (k)
   case (8_int32:10_int32)
      n = 24_int32
   case (11_int32)
      n = 40_int32
   case (12_int32, 13_int32)
      n = NFMAX
   case default
      n = 4_int32
   endselect
   endfunction nframes

   subroutine draw_case(k, fr)
   !< A case's text on a frame; the state recorded.
   integer(int32), intent(in)    :: k, fr       !< Case, frame.
   character(len=:), allocatable :: url         !< A link clicked.
   logical                       :: clicked     !< ... this frame.
   real(real64)                  :: x, y        !< Cursor.

   call ig_set_next_window(10.0_real64, 10.0_real64, 620.0_real64, 380.0_real64, always=.true.)
   if (ig_begin('Markdown###fortran')) then
      call ig_cursor_screen_pos(x, y)
      state(1:2, fr) = [x, y]
      clicked = md_markdown(text, url)
      call ig_cursor_screen_pos(x, y)
      state(3:4, fr) = [x, y]
      if (clicked) then
         state(5, fr) = state(5, fr) + 1.0_real64
         url_reported = url
      endif
   endif
   call ig_end()
   if (k < 0_int32) continue
   endsubroutine draw_case

   subroutine act(k, fr)
   !< The scripted input of a case, queued at the end of a frame (applied over the next ones).
   integer(int32), intent(in) :: k, fr !< Case, frame.

   select case (k)
   case (8_int32, 9_int32, 10_int32)
      if (fr == 2_int32) call test_click(x0 + 20.0_real64, y0 + 8.0_real64)
   case (11_int32)
      if (fr == 2_int32) call test_mouse_move(x0 + 30.0_real64, y0 + 8.0_real64)
   case (12_int32)
      if (fr == 2_int32) then
         call test_click(x0 + 60.0_real64, y0 + 30.0_real64)
         call test_click(x0 + 60.0_real64, y0 + 30.0_real64)
      endif
      if (fr == 20_int32) call test_drag(x0 + 30.0_real64, y0 + 8.0_real64, x0 + 200.0_real64, y0 + 50.0_real64)
   case (13_int32)
      if (fr == 2_int32) call test_drag(x0 + 10.0_real64, y0 + 8.0_real64, x0 + 150.0_real64, y0 + 30.0_real64)
      if (fr == 20_int32) call test_click(x0 + 100.0_real64, y0 + 30.0_real64, button='right')
   endselect
   endsubroutine act

   function case_text(k) result(t)
   !< A case's Markdown.
   integer(int32), intent(in)    :: k !< Case.
   character(len=:), allocatable :: t !< Markdown.
   integer(int32)                :: j !< Counter.

   select case (k)
   case (1_int32)
      t = '# Heading one'//LF//LF//'Text below the first heading, long enough to wrap: the solver reads an *input file* '// &
          'of **key = value** lines, ***both*** at once, with `code spans`, ~~struck~~ and _underlined_ words, and '// &
          'a word glued across the markup (**alignment**), which goes whole to the next line.'//LF//LF// &
          '## Heading two'//LF//'A soft'//LF//'break, then a hard one  '//LF//'here.'//LF//LF// &
          '### Three'//LF//LF//'#### Four'//LF//LF//'##### Five'//LF//LF//'###### Six'//LF//LF//'Last line.'
   case (2_int32)
      t = '* star one'//LF//'* star two'//LF//'  * nested star'//LF//'    1. nested number'//LF//LF// &
          '- dash'//LF//'- dash two'//LF//LF//'+ plus'//LF//LF//'1. first'//LF//'2. second'//LF//LF// &
          '3) three'//LF//'4) four'//LF//LF//'- [x] done task'//LF//'- [ ] open task'//LF//LF// &
          '* loose item'//LF//LF//'  its second paragraph'//LF//LF//'* another'
   case (3_int32)
      t = 'Before the code:'//LF//LF//'```fortran'//LF//'program p'//LF//'  print *, 1'//LF//'end program'//LF// &
          '```'//LF//LF//'* in a list:'//LF//LF//'  ```'//LF//'  x = 1'//LF//'  ```'//LF//LF// &
          '> a quote'//LF//'> > nested'//LF//LF//'---'//LF//LF//'> [!NOTE]'//LF//'> A note.'//LF//LF// &
          '> [!TIP] on the line'//LF//LF//'> [!IMPORTANT]'//LF//'> Important.'//LF//LF// &
          '> [!WARNING]'//LF//'> Careful.'//LF//LF//'> [!caution]'//LF//'> Danger.'//LF//LF//'***'
   case (4_int32)
      t = '| left | centre | right |'//LF//'|:---|:---:|---:|'//LF//'| a | b | c |'//LF// &
          '| **bold** | `code` | *it* |'//LF//'| longer text | x | 12345 |'//LF//LF// &
          '| quantity | value |'//LF//'|---|---|'//LF//'| Mach number | 0.3 |'//LF// &
          '| a cell long enough to wrap inside its column of the table | 1 |'
   case (5_int32)
      t = 'line<br>broken, <u>under</u>, H<sub>2</sub>O, x<sup>2</sup>, <kbd>Ctrl</kbd>, <mark>marked</mark>, '// &
          '<md-error title="why">error</md-error> &amp; &lt;tag&gt; a&nbsp;b'//LF//LF//'<hr>'//LF//LF// &
          '<details>'//LF//'<summary>Closed &amp; hidden</summary>'//LF//LF//'Hidden text.'//LF//LF// &
          '## Hidden heading'//LF//LF//'</details>'//LF//LF//'<details open>'//LF//'<summary>Open</summary>'//LF//LF// &
          'Shown text.'//LF//LF//'</details>'//LF//LF//'<pre>'//LF//'pre line 1'//LF//'  pre line 2'//LF//'</pre>'// &
          LF//LF//'<!-- a comment -->'//LF//LF//'<center>centred</center>'//LF//LF//'<div class="x">in a div</div>'// &
          LF//LF//'after <!-- inline comment --> it'
   case (6_int32)
      t = 'An image: ![file]('//IMAGE//') then text.'//LF//LF//'![wide]('//WIDE//')'//LF//LF// &
          '<img src="'//IMAGE//'" width="32">'//LF//LF//'![url](https://example.org/figure.png) after the URL.'// &
          LF//LF//'![missing](figure_test_markdown_frame.missing.png) after the missing one.'//LF//LF// &
          '[![linked]('//IMAGE//')](https://example.org/image)'
   case (7_int32)
      t = '# Solver help'//LF//LF// &
          'The solver reads an **input file** of *key = value* lines; see [the manual](https://example.org).'// &
          LF//LF//'## Keys'//LF//LF// &
          '* `reynolds number`: positive'//LF// &
          '* `mach number`: below 0.3 for '//RHO//' constant, '//NABLA//'p small'//LF//LF// &
          '| key | default |'//LF//'|---|---|'//LF//'| save frequency | 100 |'//LF//'| cfl | 0.8 |'//LF//LF// &
          '> [!NOTE]'//LF//'> Keys are case-insensitive.'//LF//LF// &
          '```'//LF//'reynolds number = 1e6'//LF//'```'
   case (8_int32)
      t = '[the manual](https://example.org/manual) of the solver'
   case (9_int32)
      t = '[below](#the-end)'//LF//LF
      do j = 1_int32, 20_int32
         t = t//'A paragraph to fill the window, long enough to be seen.'//LF//LF
      enddo
      t = t//'## The end'//LF//LF//'last'
   case (10_int32)
      t = '[nowhere](#no-such-heading)'
   case (11_int32)
      t = 'See [the manual](https://example.org/manual) for more.'
   case default
      t = 'Select a word in this text: the solver reads an input file, line by line, and reports.'//LF//LF// &
          'A second paragraph, with [a link](https://example.org) in it.'
   endselect
   endfunction case_text

   subroutine write_images()
   !< The pictures of case 6: a gradient of 64 x 40 pixels, one of 900 x 30.
   integer(int8), allocatable, target :: p(:,:,:) !< Pixels.
   integer(c_int)                     :: st       !< Status.
   integer(int32)                     :: i, j     !< Pixel.

   allocate(p(4, 64, 40))
   do j = 1_int32, 40_int32
      do i = 1_int32, 64_int32
         p(:, i, j) = [int(mod(i * 4, 256) - merge(256, 0, mod(i * 4, 256) > 127), int8), &
                       int(mod(j * 6, 256) - merge(256, 0, mod(j * 6, 256) > 127), int8), 64_int8, -1_int8]
      enddo
   enddo
   st = img_write(IMAGE, c_loc(p), 4_c_int, 64_c_int, 40_c_int, 0_c_int)
   if (st /= FIG_OK) error stop 'figure_test_markdown_frame: cannot write the image'
   deallocate(p)
   allocate(p(4, 900, 30))
   do j = 1_int32, 30_int32
      do i = 1_int32, 900_int32
         p(:, i, j) = [int(mod(i, 128), int8), int(mod(j * 8, 128), int8), int(mod(i + j, 128), int8), -1_int8]
      enddo
   enddo
   st = img_write(WIDE, c_loc(p), 4_c_int, 900_c_int, 30_c_int, 0_c_int)
   if (st /= FIG_OK) error stop 'figure_test_markdown_frame: cannot write the wide image'
   endsubroutine write_images

   function picture(k) result(name)
   !< A case's picture (its last frame).
   integer(int32), intent(in)    :: k    !< Case.
   character(len=:), allocatable :: name !< File name.

   name = 'figure_test_markdown_frame.' // itoa(k) // '.1.fortran.png.tmp'
   endfunction picture

   pure function itoa(n) result(t)
   !< An integer as text.
   integer(int32), intent(in)    :: n   !< Integer.
   character(len=:), allocatable :: t   !< Text.
   character(len=16)             :: buf !< Buffer.

   write(buf, '(I0)') n
   t = trim(buf)
   endfunction itoa

   subroutine remove_files()
   !< The images of case 6.
   integer(int32) :: unit, ios !< Unit, status.

   open(newunit=unit, file=IMAGE, status='old', iostat=ios)
   if (ios == 0) close(unit, status='delete')
   open(newunit=unit, file=WIDE, status='old', iostat=ios)
   if (ios == 0) close(unit, status='delete')
   endsubroutine remove_files
endprogram figure_test_markdown_frame
