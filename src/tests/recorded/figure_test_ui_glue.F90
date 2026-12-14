!< figure_test_ui_glue_state, figure_test_ui_glue's UI, events and checks.
module figure_test_ui_glue_state
!< figure_test_ui_glue_state, figure_test_ui_glue's UI, events and checks.
!<
!< szaghi/figure#15 G3 H9, P27 (K12): implementation B's counterparts of the Markdown renderer's and the code editor's
!< native glue (figure_ui_glue's `ui_fig_core_*`, figure_ui_layout's `ui_is_rect_visible`, figure_ui_window's
!< `ui_scrollbar_ex`), checked against the values recorded from B where it equalled the C++ helpers over Dear ImGui
!< (native/figure_markdown.cpp's `fig_core_*`, native/figure_core_text.cpp's `fig_core_text_*`, `IsRectVisible`;
!< figure_ui_pop_harness, figure_test_expect: the frames' draw lists to the bit, the last picture at 0 pixels over
!< threshold 2).
!<
!< The UI: a window `Glue` taller in contents than its height (a vertical scroll bar, scrolled by the wheel) with two
!< texts on one line (the line left open after `SameLine`, closed after the second), the window's, the style's and the
!< input's state, the font scale with a size pushed, a text whose vertices are shifted right (counted before and after),
!< rectangles in, across and out of the clip rect, the vertical scroll bar's rect, imgui_rich_md's find field (clicked
!< with its text to select, typed into, the up and down arrows: its step, its list asked, its text); a child window
!< `Code` (bordered, a horizontal scroll bar of TextDiff's at its bottom, dragged) with the editor's state, the
!< characters typed (taken), a run of glyphs, the navigation cursor's workaround, the vertical scroll bar's reads.
!<
!< Every answer is checked to the bit (floats, flags, counts, texts, the scroll and the held state).
use, intrinsic :: iso_c_binding, only : c_float, c_int, c_int32_t, c_null_char
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure_cimgui_enums, only : ImGuiChildFlags_Borders, ImGuiKey_DownArrow, ImGuiKey_UpArrow
use figure_test_expect, only : expect
use figure_ui_context, only : ui_context
use figure_ui_glue
use figure_ui_io, only : io_add_char, io_add_key
use figure_ui_layout, only : ui_dummy, ui_is_rect_visible, ui_same_line
use figure_ui_stack, only : ui_pop_font, ui_push_font
use figure_ui_widgets, only : ui_text
use figure_ui_window, only : ui_begin_child, ui_end_child
use figure_ui_pop_harness

implicit none
private
public :: run

integer(int32), parameter :: NF = 70_int32     !< Frames.
integer(int32), parameter :: ROOM = 64_int32   !< The find field's room.
real(c_float),  parameter :: VIS = 200.0_c_float, TOT = 640.0_c_float !< The horizontal bar's visible and total widths.

character(len=ROOM)            :: find_b = repeat(c_null_char, ROOM) !< The find field's text.
integer(int32)                 :: step_b = 0_int32  !< The find field's step.
logical                        :: drop_b = .false., sel_b = .false. !< ... its list asked, its text to select.
integer(int64)                 :: hs_b = 0_int64     !< The horizontal scroll.
integer(int32)                 :: ncmp = 0_int32     !< Answers checked.
integer(int32)                 :: nopen = 0_int32    !< Frames the line was open.
integer(int32)                 :: nshift = 0_int32   !< Frames with vertices shifted (the text not scrolled away).
integer(int32)                 :: nvis(0:1) = 0_int32 !< Rects visible, not.
integer(int32)                 :: nfind = 0_int32    !< Frames the field changed.
integer(int32)                 :: nstep(-1:1) = 0_int32 !< Steps seen.
integer(int32)                 :: ndrop = 0_int32    !< Lists asked.
integer(int32)                 :: nchars = 0_int32   !< Characters taken.
integer(int32)                 :: nheld = 0_int32    !< Frames the horizontal bar was held.
integer(int32)                 :: nscrolled = 0_int32 !< Frames with a horizontal scroll.
integer(int32)                 :: nvsb = 0_int32     !< Frames with a vertical bar (the window).
real(c_float)                  :: maxscale = 0.0_c_float !< Largest font scale seen.

contains
   subroutine run()
   !< The test.
   logical :: ok !< Passed.

   call h_run('figure_test_ui_glue', NF, inject, script)
   write(output_unit, '(A,I0,A,I0,A,2(1X,I0),A,I0,A,3(1X,I0),A,I0)') 'figure_test_ui_glue: answers checked ', ncmp, &
      ', line open ', nopen, ', rects visible/not', nvis, ', field changes ', nfind, ', steps -1 0 1', nstep, &
      ', lists ', ndrop
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,F6.3)') 'figure_test_ui_glue: characters taken ', nchars, &
      ', bar held ', nheld, ', scrolled ', nscrolled, ', vertical bar frames ', nvsb, ', font scale ', maxscale
   write(output_unit, '(A,I0)') 'figure_test_ui_glue: frames with vertices shifted ', nshift
   ok = h_summary_line(NF) .and. nopen >= NF - 2_int32 .and. nvis(0) > 0_int32 .and. nvis(1) > 0_int32 .and. &
        nfind >= 2_int32 .and. nstep(-1) > 0_int32 .and. nstep(1) > 0_int32 .and. ndrop > 0_int32 .and.        &
        nchars >= 2_int32 .and. nheld >= 2_int32 .and. nscrolled > 0_int32 .and. nvsb >= NF - 2_int32 .and.    &
        maxscale > 1.0_c_float .and. nshift >= 30_int32
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine typed(c)
   !< A character typed.
   character(len=1), intent(in) :: c !< Character.

   call io_add_char(ctx%io, int(iachar(c), int32))
   endsubroutine typed

   subroutine key(k, down)
   !< A key.
   integer(c_int), intent(in) :: k    !< Key.
   logical,        intent(in) :: down !< Pressed.

   call io_add_key(ctx%io, int(k, int32), down)
   endsubroutine key

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.
   real(c_float)              :: r(4) !< A rect.

   select case (f)
   case (3)
      call h_aim('find')
   case (4)
      call h_btn(0_int32, .true.)
   case (5)
      call h_btn(0_int32, .false.)
   case (7)
      call typed('a')
   case (8)
      call typed('b')
      call typed('/')
   case (10)
      call key(ImGuiKey_UpArrow, .true.)
   case (11)
      call key(ImGuiKey_UpArrow, .false.)
   case (13)
      call key(ImGuiKey_DownArrow, .true.)
   case (14)
      call key(ImGuiKey_DownArrow, .false.)
   case (18) ! the horizontal bar's grab, then dragged right
      r = h_rect('hbar')
      call h_pos(r(1) + 10.0_c_float, (r(2) + r(4)) * 0.5_c_float)
   case (19)
      call h_btn(0_int32, .true.)
   case (20, 21, 22, 23)
      r = h_rect('hbar')
      call h_pos(r(1) + 10.0_c_float + 25.0_c_float * real(f - 19_int32, c_float), (r(2) + r(4)) * 0.5_c_float)
   case (25)
      call h_btn(0_int32, .false.)
   case (28) ! the bar's track, right of the grab: a page
      r = h_rect('hbar')
      call h_pos(r(3) - 6.0_c_float, (r(2) + r(4)) * 0.5_c_float)
   case (29)
      call h_btn(0_int32, .true.)
   case (31)
      call h_btn(0_int32, .false.)
   case (34) ! into the child, a click (its focus)
      call h_aim('Code', fx=0.5_c_float, fy=0.3_c_float)
   case (35)
      call h_btn(0_int32, .true.)
   case (36)
      call h_btn(0_int32, .false.)
   case (38)
      call typed('x')
      call typed('y')
   case (40) ! the window scrolled
      call h_aim('Glue', fx=0.5_c_float, fy=0.1_c_float)
   case (41, 43)
      call h_wheel(0.0_c_float, -1.0_c_float)
   case (45)
      call h_wheel(1.0_c_float, 0.0_c_float)
   case (48) ! the find field again, its text to select
      call h_aim('find')
   case (49)
      call h_btn(0_int32, .true.)
      sel_b = .true.
   case (50)
      call h_btn(0_int32, .false.)
   case (52)
      call typed('z')
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.

   call h_window('Glue', 10.0_c_float, 10.0_c_float, 420.0_c_float, 360.0_c_float, vb)
   if (vb) then
      call h_window_cmp('Glue')
      call markdown_glue(f)
      call code_glue()
      call ui_dummy(ctx, 10.0_c_float, 500.0_c_float)
   endif
   call h_end()
   endsubroutine script

   subroutine markdown_glue(f)
   !< The counterparts of native/figure_markdown.cpp's reads and calls, checked.
   integer(int32), intent(in) :: f !< Frame (the find field's text checked at it).
   real(c_float)              :: sb(14), fb(4), r4b(4), st_b(12) !< Answers.
   integer(c_int)             :: ib(6)        !< Flags.
   integer(int32)             :: k, n0b, nb   !< Counter, vertex counts.
   logical                    :: cb           !< Field changed.
   real(c_float), parameter   :: RECTS(4, 4) = reshape([20.0_c_float, 40.0_c_float, 60.0_c_float, 70.0_c_float,    &
                                                        400.0_c_float, 40.0_c_float, 500.0_c_float, 70.0_c_float,  &
                                                        30.0_c_float, 330.0_c_float, 80.0_c_float, 420.0_c_float,  &
                                                        30.0_c_float, 600.0_c_float, 80.0_c_float, 640.0_c_float], [4, 4])

   ! the line left open
   call h_text('alpha')
   call ui_same_line(ctx)
   call check_l('line open', ui_fig_core_line_open(ctx))
   if (ui_fig_core_line_open(ctx)) nopen = nopen + 1_int32
   call h_text('beta')
   call check_l('line closed', ui_fig_core_line_open(ctx))
   ! the window's, the style's, the input's state
   call ui_fig_core_window_state(ctx, sb)
   call check_fs('window state', sb)
   if (sb(12) > 0.0_c_float) nvsb = nvsb + 1_int32
   call ui_fig_core_style(ctx, st_b)
   call check_fs('style', st_b)
   call ui_fig_core_io_state(ctx, fb, ib)
   call check_fs('io state', fb)
   call check_is('io flags', ib)
   ! the font scale with a size pushed
   call ui_push_font(ctx, 0_int32, 20.0_c_float)
   call check_f('font scale', ui_fig_core_font_scale(ctx))
   maxscale = max(maxscale, ui_fig_core_font_scale(ctx))
   call ui_pop_font(ctx)
   call check_f('font scale after the pop', ui_fig_core_font_scale(ctx))
   ! a text shifted right
   n0b = ui_fig_core_vtx_count(ctx)
   call check_i('vertices before', n0b)
   call h_text('shifted')
   call ui_fig_core_vtx_shift(ctx, n0b, 7.5_c_float)
   nb = ui_fig_core_vtx_count(ctx)
   call check_i('vertices after', nb)
   if (nb > n0b) nshift = nshift + 1_int32
   ! rectangles in, across and out of the clip rect (window coordinates from its position)
   do k = 1_int32, 4_int32
      cb = ui_is_rect_visible(ctx, RECTS(1, k), RECTS(2, k), RECTS(3, k), RECTS(4, k))
      call check_l('IsRectVisible ' // itoa(k), cb)
      if (cb) then
         nvis(0) = nvis(0) + 1_int32
      else
         nvis(1) = nvis(1) + 1_int32
      endif
   enddo
   ! the vertical scroll bar
   call ui_fig_core_scrollbar_rect(ctx, r4b)
   call check_fs('scrollbar rect', r4b)
   ! the find field
   cb = ui_fig_core_find_field(ctx, '##query', 'Find in the document', find_b, step_b, drop_b, sel_b)
   call h_record('find', ctx%last_item_rect)
   call check_l('find changed', cb)
   call check_i('find step', step_b)
   call check_l('find dropdown', drop_b)
   call check_l('find select', sel_b)
   ncmp = ncmp + 1_int32
   call expect('f' // itoa(f) // ' find text bytes', [(iachar(find_b(k:k)), k = 1_int32, ROOM)])
   if (cb) nfind = nfind + 1_int32
   if (step_b /= 0_int32) nstep(step_b) = nstep(step_b) + 1_int32
   if (drop_b) ndrop = ndrop + 1_int32
   step_b = 0_int32
   drop_b = .false.
   endsubroutine markdown_glue

   subroutine code_glue()
   !< The counterparts of native/figure_core_text.cpp's reads and calls in a child window, checked.
   real(c_float)              :: fb(16), rb(7)                !< Answers.
   integer(c_int)             :: ib(5)                        !< Flags.
   integer(c_int)             :: cb(8)                        !< Characters.
   integer(c_int)             :: nb                           !< Typed.
   logical                    :: vb, hb                       !< Results.
   real(c_float)              :: p(2), x(5)                   !< The child's position, the glyphs' x.
   integer(c_int), parameter  :: CP(5) = [102, 105, 103, 117, 114] !< `figur`.
   integer(c_int), parameter  :: COL(5) = [-1, -16711936, -16776961, -65536, -2139062144] !< Colours.
   integer(int32)             :: k                             !< Counter.

   vb = ui_begin_child(ctx, 'Code', 360.0_c_float, 140.0_c_float, ImGuiChildFlags_Borders, 0_int32)
   call check_l('Code BeginChild', vb)
   call h_window_cmp('Code')
   ! the editor's state (the harness's B context is not a docking one: the hub's is, `ui_dock_enable`; the
   ! DockingEnable bit of the flags is B's setting)
   call ui_fig_core_text_state(ctx, fb, ib)
   call check_fs('text state', fb)
   call check_is('text flags', ib)
   ! the characters typed, taken
   cb = 0_c_int
   nb = ui_fig_core_text_chars(ctx, cb, .true.)
   call check_i('characters typed', int(nb, int32))
   call check_is('characters', cb)
   nchars = nchars + int(nb, int32)
   ! a run of glyphs
   p = ctx%windows(ctx%current_window)%pos
   do k = 1_int32, 5_int32
      x(k) = p(1) + 12.0_c_float + 9.25_c_float * real(k - 1_int32, c_float)
   enddo
   call ui_fig_core_text_glyphs(ctx, 5_int32, x, p(2) + 30.0_c_float, int(COL, c_int32_t), int(CP, int32))
   ! the navigation cursor's workaround
   call ui_fig_core_text_nav(ctx, 1.0_c_float)
   ! TextDiff's horizontal scroll bar
   hb = ui_fig_core_text_hscroll(ctx, p(1) + 40.0_c_float, p(1) + 300.0_c_float, 'hs', hs_b, VIS, TOT)
   call h_record('hbar', [p(1) + 40.0_c_float, ctx%last_item_rect(2), p(1) + 300.0_c_float, ctx%last_item_rect(4)])
   call check_l('hscroll held', hb)
   call check_i('hscroll', int(hs_b, int32))
   if (hb) nheld = nheld + 1_int32
   if (hs_b > 0_int64) nscrolled = nscrolled + 1_int32
   ! the vertical scroll bar's reads
   rb = 0.0_c_float
   vb = ui_fig_core_text_vscroll(ctx, rb)
   call check_l('vscroll has', vb)
   call check_fs('vscroll', rb)
   call ui_text(ctx, 'a line of code')
   call ui_end_child(ctx)
   call h_record('Code', ctx%last_item_rect)
   endsubroutine code_glue

   ! checks

   subroutine check_l(label, b)
   !< A logical.
   character(len=*), intent(in) :: label !< What.
   logical,          intent(in) :: b     !< Value.

   ncmp = ncmp + 1_int32
   call h_check_l(label, b)
   endsubroutine check_l

   subroutine check_i(label, b)
   !< An integer.
   character(len=*), intent(in) :: label !< What.
   integer(int32),   intent(in) :: b     !< Value.

   ncmp = ncmp + 1_int32
   call h_check_i(label, b)
   endsubroutine check_i

   subroutine check_f(label, b)
   !< A float, to the bit.
   character(len=*), intent(in) :: label !< What.
   real(c_float),    intent(in) :: b     !< Value.

   ncmp = ncmp + 1_int32
   call h_check_f(label, b)
   endsubroutine check_f

   subroutine check_fs(label, b)
   !< A float array, to the bit.
   character(len=*), intent(in) :: label !< What.
   real(c_float),    intent(in) :: b(:)  !< Values.
   integer(int32)               :: k     !< Element.

   do k = 1_int32, size(b, kind=int32)
      call check_f(label // '(' // itoa(k) // ')', b(k))
   enddo
   endsubroutine check_fs

   subroutine check_is(label, b)
   !< An integer array.
   character(len=*), intent(in) :: label !< What.
   integer(c_int),   intent(in) :: b(:)  !< Values.
   integer(int32)               :: k     !< Element.

   do k = 1_int32, size(b, kind=int32)
      call check_i(label // '(' // itoa(k) // ')', int(b(k), int32))
   enddo
   endsubroutine check_is
endmodule figure_test_ui_glue_state

program figure_test_ui_glue
!< figure_test_ui_glue, the Markdown renderer's and the code editor's native glue on the Fortran core, recorded.
!<
!< szaghi/figure#15 G3 H9, P27 (K12): see figure_test_ui_glue_state.
use figure_test_ui_glue_state, only : run

implicit none

call run()
endprogram figure_test_ui_glue
