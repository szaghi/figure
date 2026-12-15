!< figure_ui_pop_harness, the harness of the recorded P22 tests (menus, tooltips, modals, drag and drop, ...).
module figure_ui_pop_harness
!< figure_ui_pop_harness, the harness of the recorded P22 tests (menus, tooltips, modals, drag and drop, ...).
!<
!< szaghi/figure#15 P22, P27 (K12). Once the side-by-side harness of implementation B against Dear ImGui (each frame's
!< draw lists to the bit, the pictures at 0 pixels over threshold 2); since K12 B runs alone and its values are checked
!< against those recorded from it where it equalled Dear ImGui (figure_test_expect, src/tests/data/sbs). A headless
!< application gives the fonts (its context's default font, with the sources and the configuration Dear ImGui's had);
!< B's context, set up as Dear ImGui's was, runs `nf` frames at the headless time step (1/60 s): before each frame
!< the test's `inject` queues mouse events to B's context, then its `script` builds the UI. After each frame's
!< `ui_render` its draw data are checked (`expect_drawdata`, label `f<frame> frame`); after the last one its picture,
!< drawn by figure_render_cpu (`expect_picture`).
!<
!< The glyphs are loaded in an order (`GLYPHS`) that put at Dear ImGui's atlas' left border (x = 0, without a padding
!< column there) characters the UIs never show: B's atlas layout, and with it the texture coordinates recorded, keeps
!< that order.
!<
!< The helpers check as they go, each value recorded under a label that starts with the frame (`f<frame> `):
!< `h_status` (the last item's queries and rect, `: item`; the rect kept by label for `h_aim`), `h_window_cmp` (the
!< current window's `Appearing`, position, size and scroll, `: window`), `h_check_l`, `h_check_i`, `h_check_f`,
!< `h_check_any_popup` (`: any popup`), `h_pressed` (`: pressed`); `h_window`, `h_text`, `h_button`, `h_sel`, ... make
!< a call and check it. `h_fail` counts a failure of the test's own (a script aiming at an item never recorded).
use, intrinsic :: iso_c_binding, only : c_float, c_int8_t
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiPopupFlags_AnyPopupId, &
                                ImGuiPopupFlags_AnyPopupLevel
use figure_core_state, only : cs_ctx, cs_font_default
use figure_render, only : render_frame
use figure_render_cpu, only : cpu_renderer
use figure_test_b_ui, only : b_ui_linux_keys
use figure_test_expect, only : expect, expect_done, expect_drawdata, expect_picture
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line, ui_get_window_pos, ui_get_window_size, ui_get_scroll_y
use figure_ui_popup, only : ui_is_popup_open
use figure_ui_render, only : ui_render, ui_set_font, ui_texture_of
use figure_ui_style, only : style_default_theme
use figure_ui_widgets, only : ui_text, ui_button, ui_separator
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_window, only : ui_new_frame, ui_end_frame, ui_begin, ui_end, ui_set_next_window_pos, ui_set_next_window_size

implicit none
private
public :: ctx, app, nfail, frame_now, nrec, h_frame_proc, bframe, owners
public :: h_run, h_fail, h_check_l, h_check_i, h_check_f, h_status, h_record, h_aim, h_has, h_rect, h_pos, h_btn, h_wheel
public :: h_window_cmp, h_check_any_popup, h_pressed, h_window, h_end, h_text, h_button
public :: h_same_line, h_separator, h_sel, h_wnd, itoa, ftoa, h_summary_line, fl
public :: QNAME, NQ, qtrue, npressed, nitems, nwin_cmp, nappearing, nopen_frames

abstract interface
   subroutine h_frame_proc(f)
   !< A test's per-frame procedure (its events, or its UI).
   import :: int32
   implicit none
   integer(int32), intent(in) :: f !< Frame.
   endsubroutine h_frame_proc
endinterface

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: MAXREC = 256_int32      !< Item rects recorded.
integer(int32), parameter :: NQ = 10_int32           !< Item queries checked.
integer(int32), parameter :: ANY_POPUP = ior(ImGuiPopupFlags_AnyPopupId, ImGuiPopupFlags_AnyPopupLevel) !< Any popup.
real(c_float),  parameter :: DT = 1.0_c_float / 60.0_c_float !< The headless time step [s] (Dear ImGui's io.DeltaTime).
real(c_float),  parameter :: CLEAR(3) = [20.0_c_float, 18.0_c_float, 15.0_c_float] / 255.0_c_float !< The pictures'
                                                     !< clear colour (the headless application's, the dark theme's).
character(len=*), parameter :: GLYPHS = 'abcdefg{i^|l]nopqrstuvwxyzABCDEFGH=J[LMN}PQRSTUV>~Y_@123/<67m9 .,;:!?''"#%&()k+-K5IW$0Z' &
                                        //'h4OX8*j' !< The characters the UIs use, loaded before the frames (ordered so
                                                    !< that those at Dear ImGui's atlas' left border were never shown).
character(len=*), parameter :: QNAME(NQ) = [character(len=20) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'deactivated-edit', 'edited', 'toggled-open', 'clicked', 'visible', &
                                            'focused'] !< The queries' names.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(cpu_renderer)         :: cpu               !< The CPU renderer.
integer(int32)             :: owners(64)        !< B's lists' windows.
character(len=40)          :: tag = 'figure_test_ui'  !< The test's name (messages' prefix).
integer(int32)             :: nfail = 0_int32   !< The test's own failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were checked.
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true.
integer(int32)             :: npressed = 0_int32 !< Widgets returning true.
integer(int32)             :: nwin_cmp = 0_int32 !< Windows checked (position, size, scroll, appearing).
integer(int32)             :: nappearing = 0_int32 !< Windows appearing.
integer(int32)             :: nopen_frames = 0_int32 !< Frames with a popup open.

contains
   subroutine h_run(name, nf, inject, script, rendered)
   !< The test's frames: the headless application (the fonts), B's context set up, `nf` frames of events and UI.
   character(len=*),        intent(in) :: name   !< Test's name.
   integer(int32),          intent(in) :: nf     !< Frames.
   procedure(h_frame_proc)             :: inject !< Events before a frame.
   procedure(h_frame_proc)             :: script !< UI of a frame.
   procedure(h_frame_proc), optional   :: rendered !< After B's `Render` of a frame (its draw data `bframe`, `owners`).
   integer(int32)                      :: f, s   !< Frame, counter.

   tag = name
   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_ui_pop_harness: next_frame returned false headless'
   enddo
   call setup()
   do f = 1_int32, nf
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => ui_texture_of
         if (present(rendered)) call rendered(f - 1_int32)
         call check_frame(.false.)
      endif
      call ui_new_frame(ctx, DT)
      frame_now = f
      call script(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   call check_frame(.true.)
   call app%destroy()
   write(output_unit, '(2A,I0,A,I0,A,I0,A,I0,A,I0)') trim(tag), ': frames checked ', nframes, ', items queried ', &
      nitems, ', pressed ', npressed, ', windows checked ', nwin_cmp, ' (appearing ', nappearing, &
      '), frames with a popup open ', nopen_frames
   do s = 1_int32, NQ
      write(output_unit, '(4A,I0)') trim(tag), ': query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   endsubroutine h_run

   function h_summary_line(nf) result(ok)
   !< The harness's own pass conditions: the recorded checks passed (figure_test_expect's `expect_done`), no failure of
   !< the test's own, every frame checked.
   integer(int32), intent(in) :: nf !< Frames run.
   logical                    :: ok !< Passed.

   call expect_done(ok)
   ok = ok .and. nfail == 0_int32 .and. nframes >= nf - 2_int32
   write(output_unit, '(2A,I0)') trim(tag), ': failures of its own ', nfail
   endfunction h_summary_line

   ! setup

   subroutine setup()
   !< B's context as Dear ImGui's was: the dark style, the display, the configuration, the application's default font
   !< (its sources' bytes and configuration), the characters the UI uses loaded.
   type(font_config) :: cfg     !< Configuration.
   real(c_float)     :: ts(2)   !< Size.
   integer(int32)    :: df      !< The application's default font.
   integer(int32)    :: j, s, g, bf, bk !< Counters, source, font, bake.

   if (.not. allocated(cs_ctx)) error stop 'figure_ui_pop_harness: the application has no context'
   call style_default_theme(ctx%style, 1.0_c_float)
   ctx%display_size = [real(W, c_float), real(H, c_float)]
   ctx%config_windows_resize_from_edges = .true.
   ctx%config_windows_move_from_title_bar_only = .false.
   ctx%config_scrollbar_scroll_by_page = .true.
   call b_ui_linux_keys(ctx) ! the recordings' (Linux) keyboard, on every platform
   df = max(cs_font_default, 1_int32)
   call atlas_init(ctx%atlas)
   bf = 0_int32
   associate(at => cs_ctx%atlas)
   do j = 1_int32, at%font(df)%nsrc
      s = at%font(df)%src(j)
      associate(c => at%src(s)%cfg)
      cfg = font_config()
      cfg%name = c%name
      cfg%merge_mode = c%merge_mode
      cfg%pixel_snap_h = c%pixel_snap_h
      cfg%oversample_h = c%oversample_h
      cfg%oversample_v = c%oversample_v
      cfg%ellipsis_char = c%ellipsis_char
      cfg%size_pixels = c%size_pixels
      cfg%glyph_offset = c%glyph_offset
      cfg%glyph_min_advance_x = c%glyph_min_advance_x
      cfg%glyph_max_advance_x = c%glyph_max_advance_x
      cfg%glyph_extra_advance_x = c%glyph_extra_advance_x
      cfg%font_no = c%font_no
      cfg%rasterizer_multiply = c%rasterizer_multiply
      cfg%rasterizer_density = c%rasterizer_density
      cfg%extra_size_scale = c%extra_size_scale
      cfg%flags = c%flags
      endassociate
      if (cfg%merge_mode) cfg%dst_font = bf
      g = atlas_add_font(ctx%atlas, at%src(s)%data, 0.0_c_float, cfg)
      if (j == 1_int32) bf = g
   enddo
   call atlas_set_density(ctx%atlas, bf, at%font(df)%density)
   endassociate
   call ui_set_font(ctx, bf, cs_ctx%font_size)
   ts = ui_calc_text_size(ctx, GLYPHS)
   call expect('glyphs: text size', ts)
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   endsubroutine setup

   subroutine check_frame(last)
   !< A frame's draw data checked; the last one's picture too.
   logical, intent(in)        :: last  !< The last frame.
   integer(int8), allocatable :: rb(:) !< Picture.

   nframes = nframes + 1_int32
   call expect_drawdata('f' // itoa(nframes) // ' frame', bframe)
   if (.not. last) return
   allocate(rb(3 * W * H))
   call cpu%render(bframe, W, H, CLEAR, rb)
   call expect_picture('last frame', rb, W, H)
   endsubroutine check_frame

   ! events

   subroutine h_pos(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine h_pos

   subroutine h_btn(button, down)
   !< A button event (0 left, 1 right).
   integer(int32), intent(in) :: button !< Button.
   logical,        intent(in) :: down   !< Pressed.

   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine h_btn

   subroutine h_wheel(x, y)
   !< A wheel event.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine h_wheel

   function h_has(label) result(yes)
   !< An item of a label recorded.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: yes   !< Recorded.
   integer(int32)               :: i     !< Counter.

   yes = .false.
   do i = 1_int32, nrec
      if (rec_label(i) == label) yes = .true.
   enddo
   endfunction h_has

   function h_rect(label) result(r)
   !< The rect recorded for a label (zeros: none).
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   endfunction h_rect

   subroutine h_aim(label, fx, fy, dx, dy)
   !< The mouse to a recorded item (at fractions of its rect, or offsets from its upper-left corner).
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: fx    !< Fraction of the width (default 0.5).
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height (default 0.5).
   real(c_float),    intent(in), optional :: dx    !< Offset from the left [pixels] (instead of `fx`).
   real(c_float),    intent(in), optional :: dy    !< Offset from the top [pixels] (instead of `fy`).
   real(c_float)                          :: r(4), p(2) !< Rect, position.

   r = h_rect(label)
   if (all(r == 0.0_c_float)) call h_fail('the script aims at an item never recorded: ' // label)
   p = [r(1) + (r(3) - r(1)) * 0.5_c_float, r(2) + (r(4) - r(2)) * 0.5_c_float]
   if (present(fx)) p(1) = r(1) + (r(3) - r(1)) * fx
   if (present(fy)) p(2) = r(2) + (r(4) - r(2)) * fy
   if (present(dx)) p(1) = r(1) + dx
   if (present(dy)) p(2) = r(2) + dy
   call h_pos(p(1), p(2))
   endsubroutine h_aim

   function h_wnd(name) result(w)
   !< B's window of a name (0: none).
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   endfunction h_wnd

   ! calls checked

   subroutine h_window(name, x, y, sx, sy, v, flags)
   !< `Begin` of a window placed and sized once, its result checked.
   character(len=*), intent(in)           :: name   !< Name.
   real(c_float),    intent(in)           :: x, y   !< Position.
   real(c_float),    intent(in)           :: sx, sy !< Size.
   logical,          intent(out)          :: v      !< Result.
   integer(int32),   intent(in), optional :: flags  !< Window flags added (`NoDocking` always).
   integer(int32)                         :: f      !< Flags.

   f = ImGuiWindowFlags_NoDocking
   if (present(flags)) f = ior(f, flags)
   call ui_set_next_window_pos(ctx, x, y, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, sx, sy, ImGuiCond_FirstUseEver)
   v = ui_begin(ctx, name, f)
   call h_check_l(name // ' Begin', v)
   endsubroutine h_window

   subroutine h_end()
   !< `End`.

   call ui_end(ctx)
   endsubroutine h_end

   subroutine h_text(text)
   !< `TextUnformatted(text)` (its rect kept).
   character(len=*), intent(in) :: text !< Text.

   call ui_text(ctx, text)
   call h_record(text, ctx%last_item_rect)
   endsubroutine h_text

   function h_button(label) result(res)
   !< `Button(label)`, checked; its result.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: res   !< Pressed.

   res = ui_button(ctx, label)
   call h_pressed(label, res)
   call h_status(label)
   endfunction h_button

   function h_sel(label, selected) result(res)
   !< `Selectable(label, selected)`, checked; its result.
   character(len=*), intent(in)           :: label    !< Label.
   logical,          intent(in), optional :: selected !< Selected.
   logical                                :: res      !< Pressed.
   logical                                :: sel      !< Selected.

   sel = .false.
   if (present(selected)) sel = selected
   res = ui_selectable(ctx, label, sel)
   call h_pressed(label, res)
   call h_status(label)
   endfunction h_sel

   subroutine h_same_line(offset)
   !< `SameLine(offset)`.
   real(c_float), intent(in), optional :: offset !< Offset from the window's left (default 0: after the item).
   real(c_float)                       :: o      !< Offset.

   o = 0.0_c_float
   if (present(offset)) o = offset
   call ui_same_line(ctx, o)
   endsubroutine h_same_line

   subroutine h_separator()
   !< `Separator()`.

   call ui_separator(ctx)
   endsubroutine h_separator

   ! checks

   subroutine h_check_any_popup(where, count)
   !< `IsPopupOpen("", AnyPopupId | AnyPopupLevel)` checked.
   character(len=*), intent(in) :: where !< Where.
   logical,          intent(in) :: count !< Count the frame when open.
   logical                      :: pb    !< Result.

   pb = ui_is_popup_open(ctx, '', ANY_POPUP)
   call expect(fl() // where // ': any popup', pb)
   if (pb .and. count) nopen_frames = nopen_frames + 1_int32
   endsubroutine h_check_any_popup

   subroutine h_window_cmp(label)
   !< The current window's `Appearing`, position, size and scroll checked; its rect kept.
   character(len=*), intent(in) :: label !< Label.
   real(c_float)                :: bp(2), bs(2) !< Position, size.
   logical                      :: ap    !< Appearing.

   bp = ui_get_window_pos(ctx)
   bs = ui_get_window_size(ctx)
   ap = ctx%windows(ctx%current_window)%appearing
   nwin_cmp = nwin_cmp + 1_int32
   if (ap) nappearing = nappearing + 1_int32
   call expect(fl() // label // ': window', [ap], [bp, bs, ui_get_scroll_y(ctx)])
   call h_record(label, ui_window_rect(ctx%windows(ctx%current_window)))
   endsubroutine h_window_cmp

   subroutine h_status(label)
   !< The last item's queries and rect checked; the rect kept for the script.
   character(len=*), intent(in) :: label  !< The item.
   logical                      :: qb(NQ) !< Answers.
   integer(int32)               :: k      !< Query.

   qb(1) = ui_is_item_hovered(ctx)
   qb(2) = ui_is_item_active(ctx)
   qb(3) = ui_is_item_activated(ctx)
   qb(4) = ui_is_item_deactivated(ctx)
   qb(5) = ui_is_item_deactivated_after_edit(ctx)
   qb(6) = ui_is_item_edited(ctx)
   qb(7) = ui_is_item_toggled_open(ctx)
   qb(8) = ui_is_item_clicked(ctx, 0_int32)
   qb(9) = ui_is_item_visible(ctx)
   qb(10) = ui_is_item_focused(ctx)
   nitems = nitems + 1_int64
   do k = 1_int32, NQ
      if (qb(k)) qtrue(k) = qtrue(k) + 1_int32
   enddo
   call expect(fl() // label // ': item', qb, ctx%last_item_rect)
   call h_record(label, ctx%last_item_rect)
   endsubroutine h_status

   subroutine h_pressed(label, pb)
   !< A widget's result checked; counted when true.
   character(len=*), intent(in) :: label !< The widget.
   logical,          intent(in) :: pb    !< Result.

   call expect(fl() // label // ': pressed', pb)
   if (pb) npressed = npressed + 1_int32
   endsubroutine h_pressed

   subroutine h_record(label, r)
   !< Keep an item's rect by label.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   do i = 1_int32, nrec
      if (rec_label(i) == label) then
         rec_rect(:, i) = r
         return
      endif
   enddo
   if (nrec >= MAXREC) return
   nrec = nrec + 1_int32
   rec_label(nrec) = label
   rec_rect(:, nrec) = r
   endsubroutine h_record

   subroutine h_check_l(label, b)
   !< A logical checked.
   character(len=*), intent(in) :: label !< What.
   logical,          intent(in) :: b     !< Value.

   call expect(fl() // label, b)
   endsubroutine h_check_l

   subroutine h_check_i(label, b)
   !< An integer checked.
   character(len=*), intent(in) :: label !< What.
   integer(int32),   intent(in) :: b     !< Value.

   call expect(fl() // label, b)
   endsubroutine h_check_i

   subroutine h_check_f(label, b)
   !< A float checked, to the bit.
   character(len=*), intent(in) :: label !< What.
   real(c_float),    intent(in) :: b     !< Value.

   call expect(fl() // label, b)
   endsubroutine h_check_f

   subroutine h_fail(msg)
   !< A failure of the test's own (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(3A)') trim(tag), ': FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine h_fail

   ! helpers

   function fl() result(s)
   !< The labels' prefix: `f<frame> `.
   character(len=:), allocatable :: s !< Prefix.

   s = 'f' // itoa(frame_now) // ' '
   endfunction fl

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   pure function ftoa(x) result(s)
   !< A float as text.
   real(c_float), intent(in)     :: x !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=24)             :: b !< Buffer.

   write(b, '(ES15.8)') x
   s = trim(adjustl(b))
   endfunction ftoa
endmodule figure_ui_pop_harness
