!< figure_test_ui_stacks_state, figure_test_ui_stacks's state and checks.
module figure_test_ui_stacks_state
!< figure_test_ui_stacks_state, figure_test_ui_stacks's state and checks.
!<
!< szaghi/figure#15 P18, P27 (K12): implementation B's style and font stacks (figure_ui_stack) and FIGURE's aligned
!< groups (figure_ui_widgets_figure's `ui_fig_align_*`), checked against the values recorded from B where it equalled
!< Dear ImGui's and the native layer's (figure_test_expect, src/tests/data/sbs: the frames' draw lists to the bit, the
!< last picture at 0 pixels over threshold 2). A headless application gives the fonts (its context's default font and
!< ProggyClean, with the sources and configurations Dear ImGui's had); B's context runs NF frames at the headless time
!< step; before each frame scripted mouse events are queued to it, then the UI is built in four windows:
!<
!< - colours and variables: nested `PushStyleColor` (the `ImU32` and the `ImVec4` forms), `PushStyleVar` (the float
!<   and the `ImVec2` forms: frame padding and rounding, item spacing changing with the frame, alpha, disabled alpha),
!<   `PushStyleVarX`, `PushStyleVarY`, popped one and several at a time around buttons and check boxes, a disabled
!<   block inside them, `PushItemFlag` and `PushTextWrapPos`; FIGURE's by-name pushes (`ui_push_style_color`,
!<   `ui_push_style_field` of a float, a pair, a logical and an integer field);
!< - fonts: `PushFont` of FIGURE's font at 20, 9.4 (rounded to 9) and a size cycling 12, 18, 24 with the frame, of
!<   ProggyClean at the current size and at 13, nested, the last around a child window;
!< - aligned groups: `ui_fig_align_begin`, `ui_fig_align_end`, `ui_fig_align_next` (centred and right: a title whose
!<   width changes with the frame, buttons at the right, items of a known width, a group of a cycling font size, a
!<   group wider than the line, nested groups);
!< - error recovery: on some frames pushes left open in a child window (a colour, a variable, a font) and in a window
!<   (an item flag, a disabled block, a group, a colour, a variable, a font), repaired by `EndChild` and `End`: their
!<   number and B's messages (Dear ImGui's texts, through its error callback, figure_ui_stack's `ui_error_log`) checked.
!<
!< Checked against the recording: after every push and pop the style whole (a 64-bit digest of every field FIGURE
!< names and every colour; `FontSizeBase`, the current font and its size, `: style`); after each item its rect, the
!< last item's queries and the mouse cursor (`: item`, `: cursor`), each widget's result and the check boxes' values;
!< the errors repaired per frame and their messages; the glyphs' text size at every size loaded; after each frame's
!< `Render` its draw data (`f<n> frame`); the last frame's picture; the glyph vertices drawn per font and size (B's
!< texture coordinates mapped to its atlas' glyph rectangles). A last part runs B alone, with checks of its own: pops
!< without pushes, a window left open at the end of the frame, the stacks grown past their first allocation; B's
!< messages of these errors (Dear ImGui's texts) checked in order.
!<
!< The glyphs are loaded before the frames, every size of every font in the order the side-by-side test loaded them
!< (characters never shown first: the atlas layout the recorded texture coordinates keep).
use, intrinsic :: iso_c_binding, only : c_associated, c_char, c_f_pointer, c_float, c_funloc, c_int32_t, c_null_char, &
                                        c_ptr
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure, only : app_object, ig_push_font, ig_pop_font
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiCol_COUNT, ImGuiCol_Button,     &
                                ImGuiCol_Text, ImGuiCol_ButtonHovered, ImGuiCol_CheckMark,                               &
                                ImGuiStyleVar_FramePadding, ImGuiStyleVar_FrameRounding, ImGuiStyleVar_ItemSpacing,      &
                                ImGuiStyleVar_Alpha, ImGuiStyleVar_DisabledAlpha, ImGuiStyleVar_ItemInnerSpacing,        &
                                ImGuiStyleVar_FrameBorderSize, ImGuiItemFlags_ButtonRepeat, ImGuiChildFlags_Borders
use figure_core_state, only : cs_ctx, cs_font_default
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_atlas, only : font_config, atlas_init, atlas_add_font, atlas_set_density, atlas_baked, atlas_rect, &
                            atlas_find_glyph
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos
use figure_ui_layout, only : ui_same_line, ui_begin_group, ui_push_text_wrap_pos, ui_pop_text_wrap_pos
use figure_ui_render, only : ui_render, ui_set_font, ui_texture_of
use figure_ui_stack
use figure_ui_style, only : style_default_theme, style_get_var, style_var_index, UI_STYLE_VARS
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_widgets_basic, only : ui_checkbox
use figure_ui_widgets_figure, only : ui_fig_align_begin, ui_fig_align_end, ui_fig_align_next, UI_ALIGN_CENTRE, &
                                     UI_ALIGN_RIGHT
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 150_int32          !< Frames.
integer(int32), parameter :: MAXREC = 96_int32       !< Item rects recorded.
integer(int32), parameter :: MAXPAIR = 4096_int32    !< Texture rectangles.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
real(c_float),  parameter :: TOL = 1.0e-3_c_float    !< Texel tolerance of a texture coordinate in a rectangle.
integer(int32), parameter :: NQ = 6_int32            !< Item queries checked.
integer(int32), parameter :: NSIZES = 6_int32        !< Sizes of FIGURE's font the UI uses.
integer(int32), parameter :: NPSIZES = 2_int32       !< Sizes of ProggyClean the UI uses.
integer(int32), parameter :: NREC_FRAMES = 4_int32   !< Frames with pushes left open.
real(c_float),  parameter :: FSIZES(NSIZES) = [15.0_c_float, 20.0_c_float, 9.0_c_float, 12.0_c_float, 18.0_c_float, &
                                               24.0_c_float] !< FIGURE's font's sizes (the base first).
real(c_float),  parameter :: PSIZES(NPSIZES) = [20.0_c_float, 13.0_c_float] !< ProggyClean's sizes.
real(c_float),  parameter :: CYCLE(3) = [12.0_c_float, 18.0_c_float, 24.0_c_float] !< The cycling size.
integer(int32), parameter :: REC_FRAMES(NREC_FRAMES) = [33_int32, 34_int32, 80_int32, 121_int32] !< Pushes left open.
character(len=*), parameter :: SACRIFICE = '~`^|\$@#' !< Characters loaded first and never shown.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"%&()*+-/<=>[]_' &
                                        //'{}' !< The characters the UI may use, loaded before the frames.
character(len=*), parameter :: QNAME(NQ) = [character(len=12) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'clicked', 'visible'] !< The queries' names.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: bfont = 0_int32   !< B's FIGURE font.
integer(int32)             :: bprog = 0_int32   !< B's ProggyClean.
integer(int32)             :: nfail = 0_int32   !< Failures of the test's own.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
integer(int64)             :: nglyphv = 0_int64 !< Vertices mapped through a glyph's rectangle.
integer(int64)             :: nprogv = 0_int64  !< ... through a glyph of ProggyClean.
integer(int64)             :: nsizev(NSIZES) = 0_int64 !< ... through a glyph of FIGURE's font of each size.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int32)             :: npairs = 0_int32  !< Texture rectangles.
real(c_float)              :: pb(4, MAXPAIR)    !< B's rectangles [texels].
integer(int32)             :: pk(MAXPAIR)       !< Their kind (0: special, else the glyph's code point).
integer(int32)             :: ps(MAXPAIR)       !< Their font and size (0: special, -1: ProggyClean, k: FSIZES(k)).
integer(int64)             :: nitems = 0_int64  !< Items whose queries were checked.
integer(int64)             :: nstyles = 0_int64 !< Styles checked whole.
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true.
integer(int32)             :: npressed = 0_int32 !< Widgets returning true.
integer(int32)             :: nredraw = 0_int32 !< Aligned groups asking for one more frame.
integer(int32)             :: nshift = 0_int32  !< Aligned groups and items moved right.
integer(int32)             :: berr_frame = 0_int32 !< B's errors repaired in the frame being built.
integer(int32)             :: berr_prev = 0_int32  !< ... in the frame before.
integer(int32)             :: nerr_b = 0_int32  !< B's errors repaired in the frames checked.
integer(int32), parameter  :: BMSG_MAX = 32_int32 !< B's error messages kept per frame.
character(len=64)          :: bmsg(BMSG_MAX) = ''      !< B's error messages (its error callback) as they come.
character(len=64)          :: bmsg_f(BMSG_MAX) = ''    !< ... those of the frame built (its script).
character(len=64)          :: bmsg_prev(BMSG_MAX) = '' !< ... of the frame before.
integer(int32)             :: nbmsg = 0_int32      !< B's error messages as they come.
integer(int32)             :: nbmsg_f = 0_int32    !< ... of the frame built.
integer(int32)             :: nbmsg_prev = 0_int32 !< ... of the frame before.
logical                    :: chk_b(3) = .false. !< Check boxes.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, status.
   integer(int32) :: e0   !< B's errors before a frame's UI.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_stacks: next_frame returned false headless'
   enddo
   call setup()
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => ui_texture_of
         call check_frame()
      endif
      berr_prev = berr_frame
      bmsg_prev = bmsg_f
      nbmsg_prev = nbmsg_f
      call next(f)
      call ui_new_frame(ctx, B_DT, .false.)
      frame_now = f
      e0 = ctx%error_count
      nbmsg = 0_int32
      call script(f)
      berr_frame = ctx%error_count - e0
      bmsg_f = bmsg
      nbmsg_f = nbmsg
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   call check_frame()
   berr_prev = berr_frame
   bmsg_prev = bmsg_f
   nbmsg_prev = nbmsg_f
   call next(NF + 1_int32)
   call b_ui_picture('last frame', bframe, W, H)
   call expect('glyph vertices: all, ProggyClean, per size', int([nglyphv, nprogv, nsizev], int32))
   call app%destroy()
   call b_alone()
   write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_stacks: frames checked ', nframes, ', glyph vertices ', &
      nglyphv, ', ProggyClean ', nprogv
   write(output_unit, '(A,6(1X,I0))') 'figure_test_ui_stacks: glyph vertices per size 15 20 9 12 18 24:', nsizev
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_stacks: items queried ', nitems, &
      ', styles checked ', nstyles, ', pressed ', npressed, ', aligned moves ', nshift, ', redraws asked ', nredraw
   write(output_unit, '(A,I0)') 'figure_test_ui_stacks: errors repaired ', nerr_b
   do s = 1_int32, NQ
      write(output_unit, '(3A,I0)') 'figure_test_ui_stacks: query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   call expect_done(ok_e)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. nprogv > 0_int64 .and. &
        all(nsizev > 0_int64) .and. npressed >= 4_int32 .and. all(qtrue > 0_int32) .and. nshift > 0_int32 .and. &
        nredraw > 0_int32 .and. nerr_b == 9_int32 * NREC_FRAMES .and. any(chk_b)
   write(output_unit, '(A,I0)') 'figure_test_ui_stacks: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine next(f)
   !< Before frame `f`: the usage errors B repaired in the frame before, and their messages, checked.
   integer(int32), intent(in) :: f !< The frame about to begin.

   call errors_check(f)
   nerr_b = nerr_b + berr_prev
   if (nbmsg_prev /= berr_prev) call fail('frame ' // itoa(f - 1_int32) // ': B''s error callback called ' // &
                                          itoa(nbmsg_prev) // ' times, errors ' // itoa(berr_prev))
   endsubroutine next

   subroutine errors_check(f)
   !< The errors B repaired in the frame before `f` and their messages checked (`f<f - 1> errors repaired`, `f<f - 1>
   !< error message`).
   integer(int32), intent(in) :: f !< The frame about to begin.
   integer(int32)             :: k !< B's message.

   call expect('f' // itoa(f - 1_int32) // ' errors repaired', berr_prev)
   do k = 1_int32, min(nbmsg_prev, BMSG_MAX)
      call expect('f' // itoa(f - 1_int32) // ' error message', trim(bmsg_prev(k)))
   enddo
   endsubroutine errors_check

   ! setup

   subroutine setup()
   !< B's context as Dear ImGui's was: the dark style, the display, the IO configuration, the fonts (FIGURE's default
   !< font and ProggyClean, from the headless application's sources); every size's glyphs loaded.
   integer(int32)           :: k, dprog !< Counter, the application's ProggyClean.

   call style_default_theme(ctx%style, 1.0_c_float)
   ctx%error_callback = c_funloc(on_b_error) ! Dear ImGui's error texts (figure_ui_stack's ui_error_log)
   ctx%display_size = [real(W, c_float), real(H, c_float)]
   ctx%config_windows_resize_from_edges = .true.
   ctx%config_windows_move_from_title_bar_only = .false.
   ctx%config_scrollbar_scroll_by_page = .true.
   call atlas_init(ctx%atlas)
   if (.not. allocated(cs_ctx)) error stop 'figure_test_ui_stacks: the application has no context'
   bfont = add_font(max(cs_font_default, 1_int32))
   call ig_push_font('proggy') ! loaded by the application's font registry, as FIGURE's 'proggy'
   dprog = cs_ctx%font
   call ig_pop_font()
   if (dprog == max(cs_font_default, 1_int32)) error stop 'figure_test_ui_stacks: ProggyClean is FIGURE''s font'
   bprog = add_font(dprog)
   call ui_set_font(ctx, bfont, cs_ctx%font_size)
   write(output_unit, '(A,F6.2,A,F6.2)') 'figure_test_ui_stacks: font size ', ctx%font_size, ', size base ', &
      ctx%style%font_size_base
   call check_style('setup')
   ! the glyphs of every size: the characters never shown first, then those the UI shows, then the ellipsis
   do k = 1_int32, NSIZES
      call preload(bfont, FSIZES(k))
   enddo
   do k = 1_int32, NPSIZES
      call preload(bprog, PSIZES(k))
   enddo
   call check_style('glyphs loaded')
   endsubroutine setup

   function add_font(df) result(bf)
   !< The application's font `df` added to B's atlas from its sources (their bytes and configurations).
   integer(int32), intent(in) :: df       !< The application's font.
   integer(int32)             :: bf       !< B's font.
   type(font_config)          :: cfg      !< Configuration.
   integer(int32)             :: j, s, g  !< Counter, source, font.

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
      write(output_unit, '(A,I0,2A)') 'figure_test_ui_stacks: font source ', j, ': ', trim(cfg%name)
   enddo
   if (bf == 0_int32) error stop 'figure_test_ui_stacks: a font not added'
   call atlas_set_density(ctx%atlas, bf, at%font(df)%density)
   endassociate
   endfunction add_font

   subroutine preload(bf, size)
   !< A font's glyphs at a size loaded (pushed as the UI pushes it), their text size checked.
   integer(int32), intent(in) :: bf    !< B's font.
   real(c_float),  intent(in) :: size  !< Size before scaling [pixels].
   real(c_float)              :: ts(2) !< Size.
   integer(int32)             :: bk, g !< Bake, glyph.

   call ui_push_font(ctx, bf, size)
   call check_style('preload push ' // ftoa(size))
   ts = ui_calc_text_size(ctx, SACRIFICE // GLYPHS)
   call expect('glyphs: text size ' // ftoa(size), ts)
   bk = atlas_baked(ctx%atlas, bf, ctx%font_size)
   g = atlas_find_glyph(ctx%atlas, bk, ctx%atlas%font(bf)%ellipsis_char)
   call ui_pop_font(ctx)
   endsubroutine preload

   ! the frames' checks

   subroutine check_frame()
   !< A frame's draw data checked; its glyph vertices counted per font and size.
   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   call make_rects()
   call count_glyphs()
   endsubroutine check_frame

   subroutine make_rects()
   !< B's atlas' texture rectangles: the white pixels and cursors, the lines', the corners', each glyph of every bake
   !< of either font.
   integer(int32) :: bx, by, bw, bh, bk, g, k, kind !< A rectangle, bake, glyph, counter, size.
   real(c_float)  :: btw, bth !< Texture size.
   logical        :: found    !< Found.

   btw = real(ctx%atlas%tex_w, c_float)
   bth = real(ctx%atlas%tex_h, c_float)
   npairs = 0_int32
   call atlas_rect(ctx%atlas, ctx%atlas%pack_cursors, bx, by, bw, bh, found)
   call add_rect(real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float))
   call atlas_rect(ctx%atlas, ctx%atlas%pack_lines, bx, by, bw, bh, found)
   call add_rect(real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float))
   call atlas_rect(ctx%atlas, ctx%atlas%pack_corners, bx, by, bw, bh, found)
   call add_rect(real(bx, c_float), real(by, c_float), real(bw, c_float), real(bh, c_float))
   do bk = 1_int32, ctx%atlas%nbaked
      if (ctx%atlas%baked(bk)%nglyph <= 0_int32) cycle
      if (ctx%atlas%baked(bk)%font == bfont) then
         kind = 0_int32
         do k = 1_int32, NSIZES
            if (ctx%atlas%baked(bk)%size == FSIZES(k)) kind = k
         enddo
      elseif (ctx%atlas%baked(bk)%font == bprog) then
         kind = -1_int32
      else
         cycle
      endif
      associate(bb => ctx%atlas%baked(bk))
      do g = 1_int32, bb%nglyph
         if (.not. bb%g_visible(g)) cycle
         if (npairs >= MAXPAIR) exit
         npairs = npairs + 1_int32
         pb(:, npairs) = [bb%g_uv(1, g) * btw, bb%g_uv(2, g) * bth, bb%g_uv(3, g) * btw, bb%g_uv(4, g) * bth]
         pk(npairs) = bb%g_cp(g)
         ps(npairs) = kind
      enddo
      endassociate
   enddo
   endsubroutine make_rects

   subroutine add_rect(bx, by, bw, bh)
   !< A special rectangle [texels].
   real(c_float), intent(in) :: bx, by !< Upper-left corner.
   real(c_float), intent(in) :: bw, bh !< Size.

   npairs = npairs + 1_int32
   pb(:, npairs) = [bx, by, bx + bw, by + bh]
   pk(npairs) = 0_int32
   ps(npairs) = 0_int32
   endsubroutine add_rect

   subroutine count_glyphs()
   !< The frame's vertices mapped to the atlas' rectangles: those of glyphs counted per font and size.
   integer(int32) :: l, j, p, q !< List, vertex, rectangles.
   real(c_float)  :: bt(2)      !< Texels.

   do l = 1_int32, bframe%nlists
      associate(b => bframe%lists(l))
      do j = 1_int32, size(b%vtx, kind=int32)
         bt = [b%vtx(j)%u * real(ctx%atlas%tex_w, c_float), b%vtx(j)%v * real(ctx%atlas%tex_h, c_float)]
         q = 0_int32
         do p = 1_int32, npairs
            if (bt(1) >= pb(1, p) - TOL .and. bt(1) <= pb(3, p) + TOL .and. bt(2) >= pb(2, p) - TOL .and. &
                bt(2) <= pb(4, p) + TOL) then
               q = p
               exit
            endif
         enddo
         if (q == 0_int32) then
            call fail('frame ' // itoa(nframes) // ': vertex ' // itoa(j) // ': texture coordinates in no rectangle')
            exit
         endif
         if (pk(q) /= 0_int32) then
            nglyphv = nglyphv + 1_int64
            if (ps(q) < 0_int32) nprogv = nprogv + 1_int64
            if (ps(q) > 0_int32) nsizev(ps(q)) = nsizev(ps(q)) + 1_int64
         endif
      enddo
      endassociate
   enddo
   endsubroutine count_glyphs

   ! events

   subroutine e_pos(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_btn(button, down)
   !< A mouse button event.
   integer(int32), intent(in) :: button !< Button (0 left, 1 right, 2 middle).
   logical,        intent(in) :: down   !< Pressed.

   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine e_btn

   subroutine aim(label, fx, fy)
   !< The mouse to a recorded item (at fractions of its rect).
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: fx    !< Fraction of the width (default 0.5).
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height (default 0.5).
   real(c_float)                          :: r(4), ax, ay !< Rect, fractions.
   integer(int32)                         :: i     !< Counter.

   ax = 0.5_c_float
   ay = 0.5_c_float
   if (present(fx)) ax = fx
   if (present(fy)) ay = fy
   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   if (all(r == 0.0_c_float)) call fail('the script aims at an item never recorded: ' // label)
   call e_pos(r(1) + (r(3) - r(1)) * ax, r(2) + (r(4) - r(2)) * ay)
   endsubroutine aim

   subroutine inject(f)
   !< The events queued before frame `f`: hovers and clicks over the styled items.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   case (4)
      call aim('Coloured')
   case (6, 12, 19, 26, 41, 48, 55, 62, 70, 87, 94, 101, 108, 130, 137)
      call e_btn(0_int32, .true.)
   case (7, 14, 20, 28, 42, 50, 56, 63, 71, 88, 95, 102, 109, 131, 138)
      call e_btn(0_int32, .false.)
   case (10)
      call aim('Faded')
   case (17)
      call aim('Check')
   case (24)
      call aim('Aligned text')
   case (39)
      call aim('Big')
   case (46)
      call aim('Proggy box')
   case (53)
      call aim('Slide')
   case (60)
      call aim('Inner key')
   case (68)
      call aim('Inner spaced')
   case (85)
      call aim('OK')
   case (92)
      call aim('Right 120')
   case (99)
      call aim('Centre 80')
   case (106)
      call aim('Sized')
   case (115)
      call aim('Greyed out')
   case (128)
      call aim('Fix up')
   case (135)
      call aim('Wrapped at 140 pixels: a long line of words.', 0.3_c_float, 0.3_c_float)
   case (142)
      call e_pos(5.0_c_float, 595.0_c_float)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f  !< Frame.

   call win_colours(f)
   call win_fonts(f)
   call win_align(f)
   call win_recover(f)
   endsubroutine script

   subroutine win_colours(f)
   !< Colours and variables pushed and popped, nested, around items; FIGURE's by-name pushes.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.

   call do_window('Colours', 10.0_c_float, 10.0_c_float, 380.0_c_float, 280.0_c_float, vb)
   if (vb) then
      call do_text('Plain text')
      call push_color_u32(int(ImGuiCol_Button, int32), packed(200_int32, 60_int32, 40_int32, 255_int32))
      call push_color_vec4(int(ImGuiCol_Text, int32), [0.95_c_float, 0.9_c_float, 0.3_c_float, 1.0_c_float])
      call do_button('Coloured')
      call push_var_vec2(int(ImGuiStyleVar_FramePadding, int32), [10.0_c_float, 6.0_c_float])
      call push_var_float(int(ImGuiStyleVar_FrameRounding, int32), 6.0_c_float)
      call do_button('Padded')
      call do_same_line()
      call do_checkbox('Check', 1_int32)
      call push_var_vec2(int(ImGuiStyleVar_ItemSpacing, int32), [14.0_c_float, real(2_int32 + mod(f, 5_int32), c_float)])
      call push_var_float(int(ImGuiStyleVar_Alpha, int32), 0.55_c_float)
      call do_button('Faded')
      call do_same_line()
      call do_button('Faded too')
      call pop_var(2_int32)
      call pop_color(1_int32)
      call do_text('Text colour restored')
      call push_var_x(int(ImGuiStyleVar_ItemInnerSpacing, int32), 12.0_c_float)
      call push_var_y(int(ImGuiStyleVar_FramePadding, int32), 1.0_c_float)
      call do_checkbox('Inner spaced', 2_int32)
      call pop_var(2_int32)
      call pop_var(2_int32)
      call pop_color(1_int32)
      ! FIGURE's by-name pushes (as fig_push_style_color, fig_push_style_var, fig_pop_style)
      call ui_push_style_color(ctx, int(ImGuiCol_ButtonHovered, int32), [0.2_c_float, 0.7_c_float, 0.3_c_float, 1.0_c_float])
      call check_style('fig_push_style_color ButtonHovered')
      call push_field('GrabRounding', [3.0_c_float, 0.0_c_float])
      call push_field('ButtonTextAlign', [0.1_c_float, 0.9_c_float])
      call push_field('AntiAliasedLines', [0.0_c_float, 0.0_c_float])
      call push_field('WindowMenuButtonPosition', [1.0_c_float, 0.0_c_float])
      call push_field('FrameBorderSize', [real(mod(f, 3_int32), c_float), 0.0_c_float])
      call do_button('Aligned text', 200.0_c_float, 32.0_c_float)
      call ui_pop_style_var(ctx, 5_int32)
      call check_style('fig_pop_style(1, 5)')
      call ui_pop_style_color(ctx)
      call check_style('fig_pop_style(0, 1)')
      ! a disabled block under a pushed alpha, an item flag, a wrap position
      call push_var_float(int(ImGuiStyleVar_DisabledAlpha, int32), 0.3_c_float)
      call push_var_float(int(ImGuiStyleVar_Alpha, int32), 0.8_c_float)
      call ui_begin_disabled(ctx)
      call check_style('BeginDisabled')
      call do_button('Greyed out')
      call ui_end_disabled(ctx)
      call pop_var(1_int32)
      call pop_var(1_int32)
      call ui_push_item_flag(ctx, int(ImGuiItemFlags_ButtonRepeat, int32), .true.)
      call do_button('Repeat')
      call ui_pop_item_flag(ctx)
      call ui_push_text_wrap_pos(ctx, 140.0_c_float)
      call do_text('Wrapped at 140 pixels: a long line of words.')
      call ui_pop_text_wrap_pos(ctx)
      call do_text('After the wrapped text')
   endif
   call do_end()
   endsubroutine win_colours

   subroutine win_fonts(f)
   !< Fonts pushed and popped, nested, at several sizes, one around a child window.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.

   call do_window('Fonts', 400.0_c_float, 10.0_c_float, 390.0_c_float, 290.0_c_float, vb)
   if (vb) then
      call do_text('Base font')
      call push_font(.false., 20.0_c_float)
      call do_text('Twenty pixels')
      call do_button('Big')
      call ui_push_font(ctx, bprog)
      call check_style('fig_push_font(proggy, 0)')
      call do_text('Proggy, large')
      call push_font(.true., 13.0_c_float)
      call do_text('Proggy, small')
      call do_checkbox('Proggy box', 3_int32)
      call pop_font()
      call ui_pop_font(ctx)
      call check_style('fig_pop_font')
      call pop_font()
      call push_font(.false., 9.4_c_float)
      call do_text('Tiny nine')
      call pop_font()
      call push_font(.false., CYCLE(mod(f / 7_int32, 3_int32) + 1_int32))
      call do_text('Sliding size')
      call do_button('Slide')
      vb = ui_begin_child(ctx, 'fchild', 0.0_c_float, 70.0_c_float, int(ImGuiChildFlags_Borders, int32))
      call check_l('fchild BeginChild', vb)
      if (vb) then
         call do_text('Inside')
         call do_button('Inner key')
      endif
      call ui_end_child(ctx)
      call status('fchild')
      call pop_font()
      call do_text('After the child')
   endif
   call do_end()
   endsubroutine win_fonts

   subroutine win_align(f)
   !< FIGURE's aligned groups and items.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.
   character(len=40)          :: title !< A title of a width changing with the frame.

   call do_window('Align', 10.0_c_float, 300.0_c_float, 380.0_c_float, 290.0_c_float, vb)
   if (vb) then
      title = 'Title' // repeat('=', mod(f / 3_int32, 9_int32))
      call align_begin('title', UI_ALIGN_CENTRE)
      call do_text(trim(title))
      call align_end('title')
      call align_begin('buttons', UI_ALIGN_RIGHT)
      call do_button('Cancel')
      call do_same_line()
      call do_button('OK')
      call align_end('buttons')
      call align_next(120.0_real64, UI_ALIGN_RIGHT)
      call do_button('Right 120', 120.0_c_float, 0.0_c_float)
      call align_next(80.0_real64, UI_ALIGN_CENTRE)
      call do_button('Centre 80', 80.0_c_float, 0.0_c_float)
      call align_next(77.3_real64, UI_ALIGN_CENTRE)
      call do_text('Odd width')
      call push_font(.false., CYCLE(mod(f / 5_int32, 3_int32) + 1_int32))
      call align_begin('sized', UI_ALIGN_RIGHT)
      call do_button('Sized')
      call align_end('sized')
      call pop_font()
      call align_begin('wide', UI_ALIGN_CENTRE)
      call do_button('Wider than the line', 500.0_c_float, 0.0_c_float)
      call align_end('wide')
      call align_begin('outer', UI_ALIGN_RIGHT)
      call do_text('Outer')
      call align_begin('inner', UI_ALIGN_CENTRE)
      call do_text('Inner' // repeat('+', mod(f / 4_int32, 5_int32)))
      call align_end('inner')
      call align_end('outer')
      call align_begin('nowhere', 0_int32)
      call do_text('Kept in place')
      call align_end('nowhere')
   endif
   call do_end()
   endsubroutine win_align

   subroutine win_recover(f)
   !< On some frames, pushes left open in a child window and in the window, repaired by their ends.
   integer(int32), intent(in) :: f    !< Frame.
   logical                    :: vb   !< Begin's result.
   logical                    :: leak !< This frame leaves pushes open.

   leak = any(REC_FRAMES == f)
   call do_window('Recover', 400.0_c_float, 310.0_c_float, 390.0_c_float, 280.0_c_float, vb)
   if (vb) then
      call do_text('Recovery')
      vb = ui_begin_child(ctx, 'rchild', 0.0_c_float, 90.0_c_float, int(ImGuiChildFlags_Borders, int32))
      call check_l('rchild BeginChild', vb)
      if (vb) then
         if (leak) then
            call push_color_vec4(int(ImGuiCol_Text, int32), [0.4_c_float, 0.9_c_float, 0.9_c_float, 1.0_c_float])
            call push_var_vec2(int(ImGuiStyleVar_FramePadding, int32), [9.0_c_float, 9.0_c_float])
            call push_font(.false., 18.0_c_float)
         endif
         call do_button('In the child')
      endif
      call ui_end_child(ctx)
      call status('rchild')
      call check_style('after EndChild')
      if (leak) then
         call ui_push_item_flag(ctx, int(ImGuiItemFlags_ButtonRepeat, int32), .true.)
         call ui_begin_disabled(ctx)
         call ui_begin_group(ctx)
         call push_color_u32(int(ImGuiCol_CheckMark, int32), packed(10_int32, 250_int32, 90_int32, 255_int32))
         call push_var_float(int(ImGuiStyleVar_FrameBorderSize, int32), 2.0_c_float)
         call push_font(.true., 13.0_c_float)
         call do_text('Left open')
      endif
      call do_button('Fix up')
   endif
   call do_end()
   call check_style('after End of Recover')
   endsubroutine win_recover


   ! the calls, checked

   subroutine do_window(name, x, y, sx, sy, vb)
   !< `Begin` of a window placed and sized once, its result checked.
   character(len=*), intent(in)  :: name   !< Name.
   real(c_float),    intent(in)  :: x, y   !< Position.
   real(c_float),    intent(in)  :: sx, sy !< Size.
   logical,          intent(out) :: vb     !< Result.

   call ui_set_next_window_pos(ctx, x, y, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, sx, sy, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, name, ImGuiWindowFlags_NoDocking)
   call check_l(name // ' Begin', vb)
   endsubroutine do_window

   subroutine do_end()
   !< `End`.

   call ui_end(ctx)
   endsubroutine do_end

   subroutine do_text(text)
   !< `TextUnformatted`, checked.
   character(len=*), intent(in) :: text !< Text.

   call ui_text(ctx, text)
   call status(text)
   endsubroutine do_text

   subroutine do_same_line()
   !< `SameLine()`.

   call ui_same_line(ctx)
   endsubroutine do_same_line

   subroutine do_button(label, sx, sy)
   !< `Button`, checked.
   character(len=*), intent(in)           :: label  !< Label.
   real(c_float),    intent(in), optional :: sx, sy !< Size.
   real(c_float)                          :: s(2)   !< Size.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   call pressed(label, ui_button(ctx, label, s(1), s(2)))
   call status(label)
   endsubroutine do_button

   subroutine do_checkbox(label, k)
   !< `Checkbox` of the value `k`, checked.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: k     !< Value.

   call pressed(label, ui_checkbox(ctx, label, chk_b(k)))
   call expect(fl() // label // ': value', chk_b(k))
   call status(label)
   endsubroutine do_checkbox

   subroutine push_color_u32(idx, col)
   !< `PushStyleColor(idx, ImU32)`.
   integer(int32),     intent(in) :: idx !< Colour.
   integer(c_int32_t), intent(in) :: col !< Packed colour.

   call ui_push_style_color(ctx, idx, col)
   call check_style('PushStyleColor(U32) ' // itoa(idx))
   endsubroutine push_color_u32

   subroutine push_color_vec4(idx, col)
   !< `PushStyleColor(idx, ImVec4)`.
   integer(int32), intent(in) :: idx    !< Colour.
   real(c_float),  intent(in) :: col(4) !< Colour.

   call ui_push_style_color(ctx, idx, col)
   call check_style('PushStyleColor(Vec4) ' // itoa(idx))
   endsubroutine push_color_vec4

   subroutine pop_color(n)
   !< `PopStyleColor(n)`.
   integer(int32), intent(in) :: n !< Pops.

   call ui_pop_style_color(ctx, n)
   call check_style('PopStyleColor ' // itoa(n))
   endsubroutine pop_color

   subroutine push_var_float(idx, v)
   !< `PushStyleVar(idx, float)`.
   integer(int32), intent(in) :: idx !< Variable.
   real(c_float),  intent(in) :: v   !< Value.

   call ui_push_style_var(ctx, idx, v)
   call check_style('PushStyleVar(float) ' // itoa(idx))
   endsubroutine push_var_float

   subroutine push_var_vec2(idx, v)
   !< `PushStyleVar(idx, ImVec2)`.
   integer(int32), intent(in) :: idx  !< Variable.
   real(c_float),  intent(in) :: v(2) !< Value.

   call ui_push_style_var(ctx, idx, v)
   call check_style('PushStyleVar(ImVec2) ' // itoa(idx))
   endsubroutine push_var_vec2

   subroutine push_var_x(idx, v)
   !< `PushStyleVarX`.
   integer(int32), intent(in) :: idx !< Variable.
   real(c_float),  intent(in) :: v   !< Value.

   call ui_push_style_var_x(ctx, idx, v)
   call check_style('PushStyleVarX ' // itoa(idx))
   endsubroutine push_var_x

   subroutine push_var_y(idx, v)
   !< `PushStyleVarY`.
   integer(int32), intent(in) :: idx !< Variable.
   real(c_float),  intent(in) :: v   !< Value.

   call ui_push_style_var_y(ctx, idx, v)
   call check_style('PushStyleVarY ' // itoa(idx))
   endsubroutine push_var_y

   subroutine pop_var(n)
   !< `PopStyleVar(n)`.
   integer(int32), intent(in) :: n !< Pops.

   call ui_pop_style_var(ctx, n)
   call check_style('PopStyleVar ' // itoa(n))
   endsubroutine pop_var

   subroutine push_field(name, v)
   !< FIGURE's by-name push (`fig_push_style_var`), by field index.
   character(len=*), intent(in) :: name  !< Field.
   real(c_float),    intent(in) :: v(2)  !< Value(s).

   call ui_push_style_field(ctx, style_var_index(name), v)
   call check_style('fig_push_style_var ' // name)
   endsubroutine push_field

   subroutine push_font(proggy, size)
   !< `PushFont(font, size)` (FIGURE's font or ProggyClean).
   logical,       intent(in) :: proggy !< ProggyClean (else FIGURE's font).
   real(c_float), intent(in) :: size   !< Size before scaling (0: the current).

   if (proggy) then
      call ui_push_font(ctx, bprog, size)
   else
      call ui_push_font(ctx, size_base=size)
   endif
   call check_style('PushFont ' // ftoa(size))
   endsubroutine push_font

   subroutine pop_font()
   !< `PopFont`.

   call ui_pop_font(ctx)
   call check_style('PopFont')
   endsubroutine pop_font

   subroutine align_begin(id, where)
   !< `ui_fig_align_begin`.
   character(len=*), intent(in) :: id    !< Group.
   integer(int32),   intent(in) :: where !< 1 centre, 2 right, 0 not moved.
   real(c_float)                :: x0    !< The cursor before.

   x0 = ctx%windows(ctx%current_window)%cursor_pos(1)
   if (.not. ui_fig_align_begin(ctx, id, where)) call fail('ui_fig_align_begin ' // id // ' refused')
   if (ctx%windows(ctx%current_window)%cursor_pos(1) /= x0) nshift = nshift + 1_int32
   endsubroutine align_begin

   subroutine align_end(id)
   !< `ui_fig_align_end`; the group's rect checked.
   character(len=*), intent(in) :: id !< Group.
   logical                      :: rd !< One more frame wanted.

   call ui_fig_align_end(ctx, rd)
   if (rd) nredraw = nredraw + 1_int32
   call status('align ' // id)
   endsubroutine align_end

   subroutine align_next(width, where)
   !< `ui_fig_align_next`.
   real(real64),   intent(in) :: width !< Item's width.
   integer(int32), intent(in) :: where !< 1 centre, 2 right.
   real(c_float)              :: x0    !< The cursor before.

   x0 = ctx%windows(ctx%current_window)%cursor_pos(1)
   call ui_fig_align_next(ctx, width, where)
   if (ctx%windows(ctx%current_window)%cursor_pos(1) /= x0) nshift = nshift + 1_int32
   endsubroutine align_next

   ! checks

   subroutine check_style(where)
   !< The style checked whole (a digest of every field FIGURE names and every colour; FontSizeBase), and the current
   !< font and its size (`: style`).
   character(len=*), intent(in) :: where !< After what.

   nstyles = nstyles + 1_int64
   call expect(fl() // where // ': style', style_text())
   endsubroutine check_style

   subroutine status(label)
   !< The last item's queries and rect, and the mouse cursor, checked; the rect recorded for the script.
   character(len=*), intent(in) :: label !< The item.
   logical                      :: qb(NQ) !< Answers.
   integer(int32)               :: k      !< Query.

   qb(1) = ui_is_item_hovered(ctx)
   qb(2) = ui_is_item_active(ctx)
   qb(3) = ui_is_item_activated(ctx)
   qb(4) = ui_is_item_deactivated(ctx)
   qb(5) = ui_is_item_clicked(ctx, 0_int32)
   qb(6) = ui_is_item_visible(ctx)
   nitems = nitems + 1_int64
   do k = 1_int32, NQ
      if (qb(k)) qtrue(k) = qtrue(k) + 1_int32
   enddo
   call expect(fl() // label // ': item', qb, ctx%last_item_rect)
   call record(label, ctx%last_item_rect)
   call expect(fl() // label // ': cursor', ctx%mouse_cursor)
   endsubroutine status

   subroutine pressed(label, pb)
   !< A widget's result checked; counted when true.
   character(len=*), intent(in) :: label !< The widget.
   logical,          intent(in) :: pb    !< Result.

   call expect(fl() // label // ': pressed', pb)
   if (pb) npressed = npressed + 1_int32
   endsubroutine pressed

   subroutine record(label, r)
   !< Keep B's rect of an item by label.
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
   endsubroutine record

   ! B alone

   subroutine b_alone()
   !< B's stacks and repairs where Dear ImGui's would assert or be reached by FIGURE's own repair: pops without
   !< pushes, a wrong kind of variable, a window and a child left open at the end of the frame, the stacks grown past
   !< their first allocation and brought back.
   integer(int32)  :: e0, k    !< Errors before, counter.
   real(c_float)   :: kept(4)  !< A colour kept.
   real(c_float)   :: fp(2)    !< Frame padding kept.
   real(c_float)   :: fs, fb   !< Font size, size base kept.
   logical         :: v        !< Begin's result.

   call ui_new_frame(ctx, 1.0_c_float / 60.0_c_float)
   v = ui_begin(ctx, 'Alone')
   kept = ctx%style%colors(:, ImGuiCol_Button)
   fp = ctx%style%frame_padding
   fs = ctx%font_size
   fb = ctx%style%font_size_base
   e0 = ctx%error_count
   nbmsg = 0_int32
   call ui_pop_style_color(ctx)
   call ui_pop_style_var(ctx, 3_int32)
   call ui_pop_font(ctx)
   call ui_push_style_var(ctx, int(ImGuiStyleVar_FramePadding, int32), 3.0_c_float) ! a pair's variable, one number
   call ui_push_style_var(ctx, int(ImGuiStyleVar_Alpha, int32), [1.0_c_float, 1.0_c_float]) ! a number's, a pair
   call ui_push_style_var_x(ctx, int(ImGuiStyleVar_Alpha, int32), 1.0_c_float)
   call ui_push_style_var(ctx, 99_int32, 1.0_c_float)
   call ui_push_style_color(ctx, -1_int32, kept)
   if (ctx%error_count - e0 /= 8_int32) call fail('B alone: wrong pops and pushes counted ' // itoa(ctx%error_count - e0))
   call b_messages('wrong pops and pushes', [character(len=64) :: 'Calling PopStyleColor() too many times!', &
                   'Calling PopStyleVar() too many times!', 'Calling PopFont() too many times!',          &
                   'Calling PushStyleVar() variant with wrong type!', 'Calling PushStyleVar() variant with wrong type!', &
                   'Calling PushStyleVar() variant with wrong type!', 'Calling PushStyleVar() variant with wrong type!'])
   if (ctx%n_color_stack /= 0_int32 .or. ctx%n_var_stack /= 0_int32 .or. ctx%n_font_stack /= 0_int32) &
      call fail('B alone: a wrong push or pop changed a stack')
   ! the stacks grown past their first allocation (16) and popped back
   do k = 1_int32, 40_int32
      call ui_push_style_color(ctx, int(ImGuiCol_Button, int32), [real(k, c_float) / 40.0_c_float, 0.0_c_float, &
                                                                  0.0_c_float, 1.0_c_float])
      call ui_push_style_var(ctx, int(ImGuiStyleVar_FramePadding, int32), [real(k, c_float), 1.0_c_float])
      call ui_push_font(ctx, size_base=real(8_int32 + k, c_float))
   enddo
   if (ctx%font_size /= 48.0_c_float .or. ctx%style%frame_padding(1) /= 40.0_c_float) &
      call fail('B alone: the 40th pushes not current')
   call ui_pop_style_color(ctx, 40_int32)
   call ui_pop_style_var(ctx, 40_int32)
   do k = 1_int32, 40_int32
      call ui_pop_font(ctx)
   enddo
   if (any(ctx%style%colors(:, ImGuiCol_Button) /= kept) .or. any(ctx%style%frame_padding /= fp) .or. &
       ctx%font_size /= fs .or. ctx%style%font_size_base /= fb) call fail('B alone: 40 pushes not undone')
   ! a window and a child left open, pushes in both: the frame's end repairs them
   e0 = ctx%error_count
   nbmsg = 0_int32
   call ui_push_style_color(ctx, int(ImGuiCol_Button, int32), [1.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float])
   v = ui_begin(ctx, 'Left open')
   call ui_push_style_var(ctx, int(ImGuiStyleVar_FramePadding, int32), [7.0_c_float, 7.0_c_float])
   v = ui_begin_child(ctx, 'open child', 0.0_c_float, 50.0_c_float)
   call ui_push_font(ctx, size_base=30.0_c_float)
   call ui_end_frame(ctx)
   ! errors: 3 windows (the child, 'Left open', 'Alone'), the font, the variable, the colour
   if (ctx%error_count - e0 /= 6_int32) call fail('B alone: the frame''s end repaired ' // itoa(ctx%error_count - e0))
   call b_messages('the frame''s end', [character(len=64) :: 'Missing EndChild()', 'Missing PopFont()', &
                   'Missing End()', 'Missing PopStyleVar()', 'Missing End()', 'Missing PopStyleColor()'])
   if (ctx%n_stack /= 0_int32 .or. ctx%n_color_stack /= 0_int32 .or. ctx%n_var_stack /= 0_int32 .or. &
       ctx%n_font_stack /= 0_int32) call fail('B alone: stacks left after the frame''s end')
   if (any(ctx%style%colors(:, ImGuiCol_Button) /= kept) .or. any(ctx%style%frame_padding /= fp) .or. &
       ctx%font_size /= fs .or. ctx%style%font_size_base /= fb) call fail('B alone: the frame''s end did not restore')
   ! recovery off: nothing repaired
   ctx%config_error_recovery = .false.
   call ui_new_frame(ctx, 1.0_c_float / 60.0_c_float)
   v = ui_begin(ctx, 'No recovery')
   call ui_push_style_var(ctx, int(ImGuiStyleVar_FramePadding, int32), [5.0_c_float, 5.0_c_float])
   call ui_end(ctx)
   if (ctx%n_var_stack /= 1_int32) call fail('B alone: repaired with the recovery off')
   call ui_pop_style_var(ctx)
   call ui_end_frame(ctx)
   ctx%config_error_recovery = .true.
   write(output_unit, '(A,I0)') 'figure_test_ui_stacks: B alone, errors counted ', ctx%error_count
   endsubroutine b_alone

   ! helpers

   subroutine on_b_error(c, user_data, msg) bind(C)
   !< B's error callback (`ctx%error_callback`, Dear ImGui's `ImGuiErrorCallback`): the message kept for the frame.
   type(c_ptr), value              :: c         !< Context (null).
   type(c_ptr), value              :: user_data !< User data (null).
   type(c_ptr), value              :: msg       !< Message, NUL-terminated.
   character(kind=c_char), pointer :: m(:)      !< Its bytes.
   integer                         :: k         !< Byte.

   nbmsg = nbmsg + 1_int32
   if (nbmsg > BMSG_MAX) return
   bmsg(nbmsg) = ''
   call c_f_pointer(msg, m, [64])
   do k = 1, 64
      if (m(k) == c_null_char) exit
      bmsg(nbmsg)(k:k) = m(k)
   enddo
   if (c_associated(c) .or. c_associated(user_data)) call fail('B''s error callback: a context or user data given')
   endsubroutine on_b_error

   subroutine b_messages(what, expected)
   !< B's error messages since `nbmsg` was reset: `expected`, in order (Dear ImGui's texts).
   character(len=*),  intent(in) :: what        !< The case.
   character(len=64), intent(in) :: expected(:) !< Messages.
   integer(int32)                :: k           !< Message.

   if (nbmsg /= size(expected, kind=int32)) then
      call fail('B alone: ' // what // ': error messages ' // itoa(nbmsg) // ', expected ' // &
                itoa(size(expected, kind=int32)))
      return
   endif
   do k = 1_int32, nbmsg
      if (bmsg(k) /= expected(k)) call fail('B alone: ' // what // ': message ' // itoa(k) // ' "' // trim(bmsg(k)) // &
                                            '", expected "' // trim(expected(k)) // '"')
   enddo
   endsubroutine b_messages


   ! helpers

   function style_text() result(t)
   !< The style as checked: a 64-bit digest (FNV-1a) of every colour and every field FIGURE names (both components),
   !< then the current font (1 FIGURE's, 2 ProggyClean, 0 another), its size and `FontSizeBase`.
   character(len=:), allocatable :: t      !< Text.
   integer(int64)                :: h(2)   !< Digest.
   real(c_float)                 :: bv(2)  !< A field.
   integer(int32)                :: i, k, fk !< Field, colour, font.

   h = fnv_start()
   do k = 0_int32, int(ImGuiCol_COUNT, int32) - 1_int32
      do i = 1_int32, 4_int32
         call fnv_word(h, transfer(ctx%style%colors(i, k), 0_int32))
      enddo
   enddo
   do i = 1_int32, UI_STYLE_VARS
      bv = 0.0_c_float
      call style_get_var(ctx%style, i, bv)
      call fnv_word(h, transfer(bv(1), 0_int32))
      call fnv_word(h, transfer(bv(2), 0_int32))
   enddo
   fk = 0_int32
   if (ctx%font == bfont) fk = 1_int32
   if (ctx%font == bprog) fk = 2_int32
   t = 'digest ' // fnv_hex(h) // ' font ' // itoa(fk) // ' size ' // ftoa(ctx%font_size) // ' base ' // &
       ftoa(ctx%style%font_size_base)
   endfunction style_text

   pure function fnv_start() result(h)
   !< FNV-1a's 64-bit offset basis, as two 32-bit halves (high, low) in int64s.
   integer(int64) :: h(2) !< State.

   h = [3421674724_int64, 2216829733_int64] ! 0xCBF29CE4, 0x84222325
   endfunction fnv_start

   pure subroutine fnv_word(h, w)
   !< FNV-1a's step over a 32-bit word: h = (h xor w) * 0x100000001B3 mod 2**64, in 32-bit halves (no overflow).
   integer(int64), intent(inout) :: h(2) !< State (high, low), each in [0, 2**32).
   integer(int32), intent(in)    :: w    !< Word.
   integer(int64), parameter     :: M32 = 4294967295_int64 !< 2**32 - 1.
   integer(int64), parameter     :: P = 435_int64          !< 0x1B3, the prime's low part (its high part: 2**40).
   integer(int64)                :: lo, hi, plo           !< Halves, a product.

   lo = ieor(h(2), iand(int(w, int64), M32))
   hi = h(1)
   plo = lo * P
   hi = iand(hi * P + ishft(plo, -32) + ishft(iand(lo, 16777215_int64), 8), M32)
   h = [hi, iand(plo, M32)]
   endsubroutine fnv_word

   pure function fnv_hex(h) result(s)
   !< A digest as 16 hexadecimal digits.
   integer(int64), intent(in) :: h(2) !< State.
   character(len=16)          :: s    !< Digits.

   write(s, '(Z8.8,Z8.8)') h(1), h(2)
   endfunction fnv_hex

   function fl() result(s)
   !< The labels' prefix: `f<frame> `.
   character(len=:), allocatable :: s !< Prefix.

   s = 'f' // itoa(frame_now) // ' '
   endfunction fl

   subroutine check_l(label, b)
   !< A logical checked.
   character(len=*), intent(in) :: label !< What.
   logical,          intent(in) :: b     !< Value.

   call expect(fl() // label, b)
   endsubroutine check_l

   subroutine fail(msg)
   !< A failure (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_stacks: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   pure function packed(r, g, b, a) result(col)
   !< `IM_COL32(r, g, b, a)`.
   integer(int32), intent(in) :: r, g, b, a !< Components, 0-255.
   integer(c_int32_t)         :: col        !< Packed colour.

   col = ior(ior(r, ishft(g, 8_int32)), ior(ishft(b, 16_int32), ishft(a, 24_int32)))
   endfunction packed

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

endmodule figure_test_ui_stacks_state

program figure_test_ui_stacks
!< figure_test_ui_stacks, the Fortran core's style and font stacks and FIGURE's aligned groups, checked against values
!< recorded where they equalled Dear ImGui's and the native layer's: style values, item rects, lists, pictures, error
!< recovery.
!<
!< szaghi/figure#15 P18, P27 (K12): see figure_test_ui_stacks_state.
use figure_test_ui_stacks_state, only : run

implicit none

call run()
endprogram figure_test_ui_stacks
