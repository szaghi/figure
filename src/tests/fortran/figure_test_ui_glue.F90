!< figure_test_ui_glue_state, figure_test_ui_glue's UI, events and checks.
module figure_test_ui_glue_state
!< figure_test_ui_glue_state, figure_test_ui_glue's UI, events and checks.
!<
!< szaghi/figure#15 G3 H9, implementation B's counterparts of the Markdown renderer's and the code editor's native glue
!< (figure_ui_glue's `ui_fig_core_*`, figure_ui_layout's `ui_is_rect_visible`, figure_ui_window's `ui_scrollbar_ex`)
!< against the C++ helpers over Dear ImGui (native/figure_markdown.cpp's `fig_core_*`, native/figure_core_text.cpp's
!< `fig_core_text_*`, `IsRectVisible`), in one program (figure_ui_pop_harness: the same UI on both sides, the frames'
!< draw lists to the bit, the pictures at 0 pixels over threshold 2).
!<
!< The UI: a window `Glue` taller in contents than its height (a vertical scroll bar, scrolled by the wheel) with two
!< texts on one line (the line left open after `SameLine`, closed after the second), the window's, the style's and the
!< input's state, the font scale with a size pushed, a text whose vertices are shifted right (counted before and after),
!< rectangles in, across and out of the clip rect, the vertical scroll bar's rect, imgui_rich_md's find field (clicked
!< with its text to select, typed into, the up and down arrows: its step, its list asked, its text); a child window
!< `Code` (bordered, a horizontal scroll bar of TextDiff's at its bottom, dragged) with the editor's state, the
!< characters typed (taken), a run of glyphs, the navigation cursor's workaround, the vertical scroll bar's reads.
!<
!< Every answer is compared to the bit (floats, flags, counts, texts, the scroll and the held state).
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_float, c_int, c_int32_t, c_long_long, c_loc, c_null_char, c_null_ptr, &
                                        c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure_cimgui, only : im_vec2, igBeginChild_Str, igDummy, igEndChild, igIsRectVisible_Vec2, igPopFont, igPushFont, &
                          igSameLine, igTextUnformatted
use figure_cimgui_enums, only : ImGuiChildFlags_Borders, ImGuiConfigFlags_DockingEnable, ImGuiKey_DownArrow, ImGuiKey_UpArrow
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

interface
   subroutine ImGuiIO_AddInputCharacter(self, c) bind(C, name='ImGuiIO_AddInputCharacter')
   !< ImGuiIO::AddInputCharacter, imgui.h.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self !< C `ImGuiIO*`.
   integer(c_int), value :: c    !< C `unsigned int`.
   endsubroutine ImGuiIO_AddInputCharacter

   subroutine ImGuiIO_AddKeyEvent(self, key, down) bind(C, name='ImGuiIO_AddKeyEvent')
   !< ImGuiIO::AddKeyEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self !< C `ImGuiIO*`.
   integer(c_int),  value :: key  !< C `ImGuiKey`.
   logical(c_bool), value :: down !< C `bool`.
   endsubroutine ImGuiIO_AddKeyEvent

   ! native/figure_markdown.cpp
   function fig_core_font_scale() result(res) bind(C, name='fig_core_font_scale')
   !< `PushFont(NULL, size)`'s scale.
   import :: c_float
   implicit none
   real(c_float) :: res !< Scale.
   endfunction fig_core_font_scale

   function fig_core_line_open() result(res) bind(C, name='fig_core_line_open')
   !< `DC.IsSameLine`.
   import :: c_int
   implicit none
   integer(c_int) :: res !< 0 or 1.
   endfunction fig_core_line_open

   subroutine fig_core_window_state(s) bind(C, name='fig_core_window_state')
   !< The current window's state.
   import :: c_float
   implicit none
   real(c_float), intent(out) :: s(14) !< State.
   endsubroutine fig_core_window_state

   subroutine fig_core_io_state(f, i) bind(C, name='fig_core_io_state')
   !< The input state.
   import :: c_float, c_int
   implicit none
   real(c_float),  intent(out) :: f(4) !< Values.
   integer(c_int), intent(out) :: i(6) !< Flags.
   endsubroutine fig_core_io_state

   function fig_core_vtx_count() result(res) bind(C, name='fig_core_vtx_count')
   !< The window's list's vertices.
   import :: c_int
   implicit none
   integer(c_int) :: res !< Vertices.
   endfunction fig_core_vtx_count

   subroutine fig_core_vtx_shift(start, dx) bind(C, name='fig_core_vtx_shift')
   !< The vertices from `start` moved right.
   import :: c_float, c_int
   implicit none
   integer(c_int), value :: start !< First vertex, 0-based.
   real(c_float),  value :: dx    !< Shift.
   endsubroutine fig_core_vtx_shift

   subroutine fig_core_style(s) bind(C, name='fig_core_style')
   !< The style's values.
   import :: c_float
   implicit none
   real(c_float), intent(out) :: s(12) !< Values.
   endsubroutine fig_core_style

   subroutine fig_core_scrollbar_rect(r) bind(C, name='fig_core_scrollbar_rect')
   !< The vertical scroll bar's rect.
   import :: c_float
   implicit none
   real(c_float), intent(out) :: r(4) !< Rect.
   endsubroutine fig_core_scrollbar_rect

   function fig_core_find_field(label, hint, buf, size, step, dropdown, select_query) result(changed) &
      bind(C, name='fig_core_find_field')
   !< imgui_rich_md's find field.
   import :: c_char, c_int, c_ptr
   implicit none
   character(kind=c_char), intent(in)    :: label(*)     !< NUL-terminated.
   character(kind=c_char), intent(in)    :: hint(*)      !< NUL-terminated.
   type(c_ptr),            value         :: buf          !< The text.
   integer(c_int),         value         :: size         !< Room.
   integer(c_int),         intent(inout) :: step         !< Step.
   integer(c_int),         intent(inout) :: dropdown     !< The list asked.
   integer(c_int),         intent(inout) :: select_query !< Select at the first callback.
   integer(c_int)                        :: changed      !< Changed.
   endfunction fig_core_find_field

   ! native/figure_core_text.cpp
   subroutine fig_core_text_state(f, i) bind(C, name='fig_core_text_state')
   !< The editor's reads.
   import :: c_float, c_int
   implicit none
   real(c_float),  intent(out) :: f(16) !< Values.
   integer(c_int), intent(out) :: i(5)  !< Flags.
   endsubroutine fig_core_text_state

   function fig_core_text_chars(out, cap, take) result(n) bind(C, name='fig_core_text_chars')
   !< The characters typed.
   import :: c_int
   implicit none
   integer(c_int), intent(out) :: out(*) !< Characters.
   integer(c_int), value       :: cap    !< Room.
   integer(c_int), value       :: take   !< Empty the queue.
   integer(c_int)              :: n      !< Typed.
   endfunction fig_core_text_chars

   subroutine fig_core_text_glyphs(n, x, y, col, cp) bind(C, name='fig_core_text_glyphs')
   !< A run of glyphs.
   import :: c_float, c_int
   implicit none
   integer(c_int), value      :: n      !< Glyphs.
   real(c_float),  intent(in) :: x(*)   !< Their x.
   real(c_float),  value      :: y      !< The row's y.
   integer(c_int), intent(in) :: col(*) !< Colours.
   integer(c_int), intent(in) :: cp(*)  !< Code points.
   endsubroutine fig_core_text_glyphs

   subroutine fig_core_text_nav(scale) bind(C, name='fig_core_text_nav')
   !< The navigation cursor's workaround.
   import :: c_float
   implicit none
   real(c_float), value :: scale !< Thickness.
   endsubroutine fig_core_text_nav

   function fig_core_text_hscroll(x0, x1, id, scroll, visible, total) result(held) bind(C, name='fig_core_text_hscroll')
   !< TextDiff's horizontal scroll bar.
   import :: c_char, c_float, c_int, c_long_long
   implicit none
   real(c_float),          value         :: x0, x1  !< Ends.
   character(kind=c_char), intent(in)    :: id(*)   !< ID.
   integer(c_long_long),   intent(inout) :: scroll  !< Scroll.
   real(c_float),          value         :: visible !< Visible width.
   real(c_float),          value         :: total   !< Total width.
   integer(c_int)                        :: held    !< Held.
   endfunction fig_core_text_hscroll

   function fig_core_text_vscroll(r) result(has) bind(C, name='fig_core_text_vscroll')
   !< The vertical scroll bar's reads.
   import :: c_float, c_int
   implicit none
   real(c_float), intent(inout) :: r(7) !< Values.
   integer(c_int)               :: has  !< A vertical scroll bar.
   endfunction fig_core_text_vscroll
endinterface

integer(int32), parameter :: NF = 70_int32     !< Frames.
integer(int32), parameter :: ROOM = 64_int32   !< The find field's room.
real(c_float),  parameter :: VIS = 200.0_c_float, TOT = 640.0_c_float !< The horizontal bar's visible and total widths.

character(kind=c_char), target :: find_g(ROOM) = c_null_char !< Dear ImGui's find field.
character(len=ROOM)            :: find_b = repeat(c_null_char, ROOM) !< B's.
integer(c_int)                 :: step_g = 0_c_int, drop_g = 0_c_int, sel_g = 0_c_int !< Dear ImGui's field state.
integer(int32)                 :: step_b = 0_int32  !< B's.
logical                        :: drop_b = .false., sel_b = .false. !< ...
integer(c_long_long)           :: hs_g = 0_c_long_long !< Dear ImGui's horizontal scroll.
integer(int64)                 :: hs_b = 0_int64     !< B's.
integer(int32)                 :: ncmp = 0_int32     !< Answers compared.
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
   write(output_unit, '(A,I0,A,I0,A,2(1X,I0),A,I0,A,3(1X,I0),A,I0)') 'figure_test_ui_glue: answers compared ', ncmp, &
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
   !< A character typed, to both.
   character(len=1), intent(in) :: c !< Character.

   call ImGuiIO_AddInputCharacter(io_ptr, int(iachar(c), c_int))
   call io_add_char(ctx%io, int(iachar(c), int32))
   endsubroutine typed

   subroutine key(k, down)
   !< A key to both.
   integer(c_int), intent(in) :: k    !< Key.
   logical,        intent(in) :: down !< Pressed.

   call ImGuiIO_AddKeyEvent(io_ptr, k, logical(down, c_bool))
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
      sel_g = 1_c_int
      sel_b = .true.
   case (50)
      call h_btn(0_int32, .false.)
   case (52)
      call typed('z')
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vg, vb !< Begin's results.

   call h_both_window('Glue', 10.0_c_float, 10.0_c_float, 420.0_c_float, 360.0_c_float, vg, vb)
   if (vb) then
      call h_window_cmp('Glue')
      call markdown_glue(f)
      call code_glue()
      call igDummy(im_vec2(10.0_c_float, 500.0_c_float))
      call ui_dummy(ctx, 10.0_c_float, 500.0_c_float)
   endif
   call h_both_end()
   endsubroutine script

   subroutine markdown_glue(f)
   !< native/figure_markdown.cpp's reads and calls, compared.
   integer(int32), intent(in) :: f !< Frame (the find field's text compared at it).
   real(c_float)              :: sg(14), sb(14), fg(4), fb(4), r4g(4), r4b(4), st_g(12), st_b(12) !< Answers.
   integer(c_int)             :: ig(6), ib(6) !< Flags.
   integer(int32)             :: k, n0g, n0b, ng, nb !< Counter, vertex counts.
   logical                    :: cg, cb       !< Field changed.
   real(c_float), parameter   :: RECTS(4, 4) = reshape([20.0_c_float, 40.0_c_float, 60.0_c_float, 70.0_c_float,    &
                                                        400.0_c_float, 40.0_c_float, 500.0_c_float, 70.0_c_float,  &
                                                        30.0_c_float, 330.0_c_float, 80.0_c_float, 420.0_c_float,  &
                                                        30.0_c_float, 600.0_c_float, 80.0_c_float, 640.0_c_float], [4, 4])

   ! the line left open
   call h_both_text('alpha')
   call igSameLine(0.0_c_float, -1.0_c_float)
   call ui_same_line(ctx)
   call check_l('line open', fig_core_line_open() /= 0_c_int, ui_fig_core_line_open(ctx))
   if (ui_fig_core_line_open(ctx)) nopen = nopen + 1_int32
   call h_both_text('beta')
   call check_l('line closed', fig_core_line_open() /= 0_c_int, ui_fig_core_line_open(ctx))
   ! the window's, the style's, the input's state
   call fig_core_window_state(sg)
   call ui_fig_core_window_state(ctx, sb)
   call check_fs('window state', sg, sb)
   if (sb(12) > 0.0_c_float) nvsb = nvsb + 1_int32
   call fig_core_style(st_g)
   call ui_fig_core_style(ctx, st_b)
   call check_fs('style', st_g, st_b)
   call fig_core_io_state(fg, ig)
   call ui_fig_core_io_state(ctx, fb, ib)
   call check_fs('io state', fg, fb)
   call check_is('io flags', ig, ib)
   ! the font scale with a size pushed
   call igPushFont(c_null_ptr, 20.0_c_float)
   call ui_push_font(ctx, 0_int32, 20.0_c_float)
   call check_f('font scale', fig_core_font_scale(), ui_fig_core_font_scale(ctx))
   maxscale = max(maxscale, ui_fig_core_font_scale(ctx))
   call igPopFont()
   call ui_pop_font(ctx)
   call check_f('font scale after the pop', fig_core_font_scale(), ui_fig_core_font_scale(ctx))
   ! a text shifted right
   n0g = fig_core_vtx_count()
   n0b = ui_fig_core_vtx_count(ctx)
   call check_i('vertices before', n0g, n0b)
   call h_both_text('shifted')
   call fig_core_vtx_shift(n0g, 7.5_c_float)
   call ui_fig_core_vtx_shift(ctx, n0b, 7.5_c_float)
   ng = fig_core_vtx_count()
   nb = ui_fig_core_vtx_count(ctx)
   call check_i('vertices after', ng, nb)
   if (nb > n0b) nshift = nshift + 1_int32
   ! rectangles in, across and out of the clip rect (window coordinates from its position)
   do k = 1_int32, 4_int32
      cg = logical(igIsRectVisible_Vec2(im_vec2(RECTS(1, k), RECTS(2, k)), im_vec2(RECTS(3, k), RECTS(4, k))))
      cb = ui_is_rect_visible(ctx, RECTS(1, k), RECTS(2, k), RECTS(3, k), RECTS(4, k))
      call check_l('IsRectVisible ' // itoa(k), cg, cb)
      if (cb) then
         nvis(0) = nvis(0) + 1_int32
      else
         nvis(1) = nvis(1) + 1_int32
      endif
   enddo
   ! the vertical scroll bar
   call fig_core_scrollbar_rect(r4g)
   call ui_fig_core_scrollbar_rect(ctx, r4b)
   call check_fs('scrollbar rect', r4g, r4b)
   ! the find field
   cg = fig_core_find_field('##query' // c_null_char, 'Find in the document' // c_null_char, c_loc(find_g), ROOM, step_g, &
                            drop_g, sel_g) /= 0_c_int
   cb = ui_fig_core_find_field(ctx, '##query', 'Find in the document', find_b, step_b, drop_b, sel_b)
   call h_record('find', ctx%last_item_rect)
   call check_l('find changed', cg, cb)
   call check_i('find step', int(step_g, int32), step_b)
   call check_l('find dropdown', drop_g /= 0_c_int, drop_b)
   call check_l('find select', sel_g /= 0_c_int, sel_b)
   do k = 1_int32, ROOM
      if (find_g(k) /= find_b(k:k)) then
         call h_fail('frame ' // itoa(f) // ' find text differs at byte ' // itoa(k))
         exit
      endif
   enddo
   if (cb) nfind = nfind + 1_int32
   if (step_b /= 0_int32) nstep(step_b) = nstep(step_b) + 1_int32
   if (drop_b) ndrop = ndrop + 1_int32
   step_g = 0_c_int
   step_b = 0_int32
   drop_g = 0_c_int
   drop_b = .false.
   endsubroutine markdown_glue

   subroutine code_glue()
   !< native/figure_core_text.cpp's reads and calls in a child window, compared.
   real(c_float)              :: fg(16), fb(16), rg(7), rb(7) !< Answers.
   integer(c_int)             :: ig(5), ib(5)                 !< Flags.
   integer(c_int)             :: cg(8), cb(8)                 !< Characters.
   integer(c_int)             :: ng, nb                       !< Typed.
   logical                    :: vg, vb, hg, hb               !< Results.
   real(c_float)              :: p(2), x(5)                   !< The child's position, the glyphs' x.
   integer(c_int), parameter  :: CP(5) = [102, 105, 103, 117, 114] !< `figur`.
   integer(c_int), parameter  :: COL(5) = [-1, -16711936, -16776961, -65536, -2139062144] !< Colours.
   integer(int32)             :: k                             !< Counter.

   vg = logical(igBeginChild_Str('Code' // c_null_char, im_vec2(360.0_c_float, 140.0_c_float), &
                                 int(ImGuiChildFlags_Borders, c_int), 0_c_int))
   vb = ui_begin_child(ctx, 'Code', 360.0_c_float, 140.0_c_float, ImGuiChildFlags_Borders, 0_int32)
   call check_l('Code BeginChild', vg, vb)
   call h_window_cmp('Code')
   ! the editor's state
   call fig_core_text_state(fg, ig)
   call ui_fig_core_text_state(ctx, fb, ib)
   ! the harness's B context is not a docking one (the hub's is: `ui_dock_enable`): Dear ImGui's DockingEnable bit
   ! compared with B's setting
   if (.not. ctx%config_docking_enable) ig(4) = iand(ig(4), not(int(ImGuiConfigFlags_DockingEnable, c_int)))
   call check_fs('text state', fg, fb)
   call check_is('text flags', ig, ib)
   ! the characters typed, taken
   cg = 0_c_int
   cb = 0_c_int
   ng = fig_core_text_chars(cg, 8_c_int, 1_c_int)
   nb = ui_fig_core_text_chars(ctx, cb, .true.)
   call check_i('characters typed', int(ng, int32), int(nb, int32))
   call check_is('characters', cg, cb)
   nchars = nchars + int(nb, int32)
   ! a run of glyphs
   p = ctx%windows(ctx%current_window)%pos
   do k = 1_int32, 5_int32
      x(k) = p(1) + 12.0_c_float + 9.25_c_float * real(k - 1_int32, c_float)
   enddo
   call fig_core_text_glyphs(5_c_int, x, p(2) + 30.0_c_float, COL, CP)
   call ui_fig_core_text_glyphs(ctx, 5_int32, x, p(2) + 30.0_c_float, int(COL, c_int32_t), int(CP, int32))
   ! the navigation cursor's workaround
   call fig_core_text_nav(1.0_c_float)
   call ui_fig_core_text_nav(ctx, 1.0_c_float)
   ! TextDiff's horizontal scroll bar
   hg = fig_core_text_hscroll(p(1) + 40.0_c_float, p(1) + 300.0_c_float, 'hs' // c_null_char, hs_g, VIS, TOT) /= 0_c_int
   hb = ui_fig_core_text_hscroll(ctx, p(1) + 40.0_c_float, p(1) + 300.0_c_float, 'hs', hs_b, VIS, TOT)
   call h_record('hbar', [p(1) + 40.0_c_float, ctx%last_item_rect(2), p(1) + 300.0_c_float, ctx%last_item_rect(4)])
   call check_l('hscroll held', hg, hb)
   call check_i('hscroll', int(hs_g, int32), int(hs_b, int32))
   if (hb) nheld = nheld + 1_int32
   if (hs_b > 0_int64) nscrolled = nscrolled + 1_int32
   ! the vertical scroll bar's reads
   rg = 0.0_c_float
   rb = 0.0_c_float
   vg = fig_core_text_vscroll(rg) /= 0_c_int
   vb = ui_fig_core_text_vscroll(ctx, rb)
   call check_l('vscroll has', vg, vb)
   call check_fs('vscroll', rg, rb)
   call igTextUnformatted('a line of code' // c_null_char, c_null_ptr)
   call ui_text(ctx, 'a line of code')
   call igEndChild()
   call ui_end_child(ctx)
   call h_record('Code', ctx%last_item_rect)
   endsubroutine code_glue

   ! checks

   subroutine check_l(label, a, b)
   !< Two logicals.
   character(len=*), intent(in) :: label !< What.
   logical,          intent(in) :: a, b  !< Dear ImGui's, B's.

   ncmp = ncmp + 1_int32
   call h_check_l(label, a, b)
   endsubroutine check_l

   subroutine check_i(label, a, b)
   !< Two integers.
   character(len=*), intent(in) :: label !< What.
   integer(int32),   intent(in) :: a, b  !< Dear ImGui's, B's.

   ncmp = ncmp + 1_int32
   call h_check_i(label, a, b)
   endsubroutine check_i

   subroutine check_f(label, a, b)
   !< Two floats, to the bit.
   character(len=*), intent(in) :: label !< What.
   real(c_float),    intent(in) :: a, b  !< Dear ImGui's, B's.

   ncmp = ncmp + 1_int32
   call h_check_f(label, a, b)
   endsubroutine check_f

   subroutine check_fs(label, a, b)
   !< Two float arrays, to the bit.
   character(len=*), intent(in) :: label !< What.
   real(c_float),    intent(in) :: a(:), b(:) !< Dear ImGui's, B's.
   integer(int32)               :: k     !< Element.

   do k = 1_int32, size(a, kind=int32)
      call check_f(label // '(' // itoa(k) // ')', a(k), b(k))
   enddo
   endsubroutine check_fs

   subroutine check_is(label, a, b)
   !< Two integer arrays.
   character(len=*), intent(in) :: label !< What.
   integer(c_int),   intent(in) :: a(:), b(:) !< Dear ImGui's, B's.
   integer(int32)               :: k     !< Element.

   do k = 1_int32, size(a, kind=int32)
      call check_i(label // '(' // itoa(k) // ')', int(a(k), int32), int(b(k), int32))
   enddo
   endsubroutine check_is
endmodule figure_test_ui_glue_state

program figure_test_ui_glue
!< figure_test_ui_glue, the Markdown renderer's and the code editor's native glue on the Fortran core against the C++.
!<
!< szaghi/figure#15 G3 H9: see figure_test_ui_glue_state.
use figure_test_ui_glue_state, only : run

implicit none

call run()
endprogram figure_test_ui_glue
