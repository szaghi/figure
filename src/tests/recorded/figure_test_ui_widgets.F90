!< figure_test_ui_widgets_state, figure_test_ui_widgets's state and checks.
module figure_test_ui_widgets_state
!< figure_test_ui_widgets_state, figure_test_ui_widgets's state and checks.
!<
!< szaghi/figure#15 P19, P27 (K12): implementation B's basic widgets, checked against the values recorded from B where it
!< equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs: the frames' draw lists to the bit, the last picture
!< at 0 pixels over threshold 2). A headless application gives the fonts; B's context, set up as Dear ImGui's was
!< (figure_test_b_ui), runs NF frames: before each frame scripted mouse events are queued to it, then the UI is built
!< in three windows: check boxes (one of flags, mixed), radio buttons (both forms), selectables (toggled, by value,
!< double-click, disabled, sized, overlapped by a button), tree nodes (default, open on the arrow and on a double click,
!< leaf, bullet, framed, spanning the full and the available width, selected, opened once and forced closed by
!< `SetNextItemOpen`, `TreePush`), collapsing headers (plain, open by default, with a close button), a child of tree
!< nodes most of them clipped (scrolled by the wheel), progress bars (a fraction, indeterminate with and without an
!< overlay, an overlay text), images of a user texture (plain, a part, rounded and bordered, a background), an image
!< button, colour buttons (opaque, alpha over a checkerboard, half preview, no background, HSV, no border, mixed), a
!< disabled block (a check box, a button, a colour button not dimmed, a selectable; a nested block not disabled) and
!< an item disabled by `PushItemFlag`. The mouse clicks, double-clicks, holds and drags off the items.
!<
!< Checked on each frame (labels `f<frame> ...`): every widget's return value (`: pressed`) and the program variable it
!< changes, after each widget the last item's queries (`IsItemHovered`, `IsItemActive`, `IsItemActivated`,
!< `IsItemDeactivated`, `IsItemDeactivatedAfterEdit`, `IsItemEdited`, `IsItemToggledOpen`, `IsItemClicked`,
!< `IsItemVisible`, `IsItemFocused`) and its rect (`: item`) and the style's alpha (`: alpha`), the tree nodes' IDs and
!< stored open states, `IsMouseDoubleClicked`, `GetTreeNodeToLabelSpacing`; after each frame's `Render` the draw data
!< (`f<n> frame`); the last frame's picture drawn by figure_render_cpu (the user texture's pixels in it). B's own
!< checks: the presses, toggles and double clicks counted, every query true somewhere, the program's final values.
use, intrinsic :: iso_c_binding, only : c_associated, c_f_pointer, c_float, c_int, c_long_long, c_null_ptr, c_ptr
use, intrinsic :: iso_fortran_env, only : int8, int32, int64, output_unit
use figure, only : app_object, texture_object
use figure_texture, only : texture_ref
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiCond_Once, ImGuiCond_Always, ImGuiWindowFlags_NoDocking,   &
                                ImGuiChildFlags_Borders, ImGuiItemFlags_Disabled,                                         &
                                ImGuiSelectableFlags_AllowDoubleClick, ImGuiSelectableFlags_Disabled,                     &
                                ImGuiSelectableFlags_AllowOverlap,                                                        &
                                ImGuiSelectableFlags_Highlight, ImGuiTreeNodeFlags_OpenOnArrow,                           &
                                ImGuiTreeNodeFlags_OpenOnDoubleClick, ImGuiTreeNodeFlags_Leaf, ImGuiTreeNodeFlags_Bullet, &
                                ImGuiTreeNodeFlags_NoTreePushOnOpen, ImGuiTreeNodeFlags_SpanFullWidth,                    &
                                ImGuiTreeNodeFlags_SpanAvailWidth, ImGuiTreeNodeFlags_DefaultOpen,                        &
                                ImGuiTreeNodeFlags_Selected, ImGuiTreeNodeFlags_Framed, ImGuiTreeNodeFlags_FramePadding,  &
                                ImGuiTreeNodeFlags_SpanLabelWidth, ImGuiColorEditFlags_NoTooltip,                         &
                                ImGuiColorEditFlags_NoDragDrop, ImGuiColorEditFlags_AlphaPreviewHalf,                     &
                                ImGuiColorEditFlags_AlphaNoBg, ImGuiColorEditFlags_InputHSV, ImGuiColorEditFlags_NoBorder, &
                                ImGuiColorEditFlags_AlphaOpaque, ImGuiColorEditFlags_NoAlpha, ImGuiItemFlags_MixedValue
use figure_hub_textures, only : loop_cpu_texture
use figure_render, only : render_frame, render_texture, RENDER_DRAW
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel
use figure_ui_layout, only : ui_same_line
use figure_ui_render, only : ui_render, ui_texture_of
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_widgets_basic
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 126_int32          !< Frames.
integer(int32), parameter :: MAXREC = 96_int32       !< Item rects recorded.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: NQ = 10_int32           !< Item queries checked.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters the UI uses, loaded before the frames.
character(len=*), parameter :: QNAME(NQ) = [character(len=20) :: 'hovered', 'active', 'activated', 'deactivated', &
                                            'deactivated-edit', 'edited', 'toggled-open', 'clicked', 'visible', &
                                            'focused'] !< The queries' names.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
type(texture_object)       :: tex               !< The user texture.
integer(c_long_long)       :: tex_id = 0_c_long_long !< Its id.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< The test's own failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
integer(int64)             :: nuserv = 0_int64  !< Vertices of the user texture's commands.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int64)             :: nitems = 0_int64  !< Items whose queries were checked.
integer(int64)             :: nopen = 0_int64   !< Stored open states checked.
integer(int32)             :: qtrue(NQ) = 0_int32 !< Each query found true.
integer(int32)             :: npressed = 0_int32 !< Widgets returning true.
integer(int32)             :: ntoggled = 0_int32 !< Tree nodes and headers toggled.
integer(int32)             :: ndouble = 0_int32 !< Frames with a double click.
! the program's variables
logical                    :: chk_b(4) = [.false., .true., .false., .true.] !< Check boxes.
integer(int32)             :: flg_b = 1_int32   !< Check box flags.
integer(int32)             :: rv_b = 1_int32    !< Radio value.
logical                    :: rbool = .false.   !< The bool radio's state.
logical                    :: sel_b(4) = .false. !< Selectables toggled.
logical                    :: sel2 = .false.    !< The selectable by value.
logical                    :: vis_b = .true.    !< The closable header.
integer(int32)             :: nkept = 0_int32   !< Style variables pushed.
integer(int32)             :: kept_k(8)         !< Which.
real(c_float)              :: kept_v(8)         !< Their values before.

contains
   subroutine run()
   !< The test.
   integer(int32) :: f, s !< Frame, counter.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_widgets: next_frame returned false headless'
   enddo
   call b_ui_setup(ctx, W, H, GLYPHS)
   call expect('style: colours', reshape(ctx%style%colors, [size(ctx%style%colors)]))
   call make_texture()
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => b_texture_of
         call check_frame(.false.)
      endif
      call ui_new_frame(ctx, B_DT)
      frame_now = f
      call script(f)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => b_texture_of
   call check_frame(.true.)
   call tex%destroy()
   call app%destroy()
   call expect_done(ok_e)
   write(output_unit, '(A,I0,A,I0)') 'figure_test_ui_widgets: frames checked ', nframes, ', user texture vertices ', nuserv
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_widgets: items queried ', nitems, ', pressed ', &
      npressed, ', toggled open ', ntoggled, ', double clicks ', ndouble, ', open states ', nopen
   do s = 1_int32, NQ
      write(output_unit, '(3A,I0)') 'figure_test_ui_widgets: query ', trim(QNAME(s)), ' true ', qtrue(s)
   enddo
   write(output_unit, '(A,4L2,A,I0,A,I0,A,4L2,A,L2,A,L2)') 'figure_test_ui_widgets: final check boxes', chk_b, ', flags ', &
      flg_b, ', radio ', rv_b, ', selectables', sel_b, ', by value', sel2, ', header visible', vis_b
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. nopen > 0_int64 .and. &
        nuserv > 0_int64 .and. npressed == 14_int32 .and. ntoggled == 9_int32 .and. ndouble >= 2_int32 .and. &
        all(qtrue > 0_int32) .and. .not. vis_b .and. all(chk_b .eqv. [.true., .false., .false., .true.]) .and. &
        flg_b == 0_int32 .and. rv_b == 2_int32 .and. all(sel_b .eqv. [.true., .false., .false., .false.]) .and. sel2
   write(output_unit, '(A,I0)') 'figure_test_ui_widgets: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine make_texture()
   !< The user texture: 4 x 3 pixels of distinct colours, nearest sampling.
   integer(int8)  :: px(4, 4, 3) !< Pixels.
   integer(int32) :: i, j        !< Counters.

   do j = 1_int32, 3_int32
      do i = 1_int32, 4_int32
         px(1, i, j) = int(iand(40_int32 * i + 30_int32, 255_int32) - merge(256_int32, 0_int32, &
                           iand(40_int32 * i + 30_int32, 255_int32) > 127_int32), int8)
         px(2, i, j) = int(60_int32 * j - merge(256_int32, 0_int32, 60_int32 * j > 127_int32), int8)
         px(3, i, j) = int(100_int32 - 20_int32 * i, int8)
         px(4, i, j) = -1_int8
      enddo
   enddo
   call tex%init(4_int32, 3_int32, .false.)
   call tex%update(px)
   associate(r => texture_ref(tex))
   tex_id = r%TexID
   endassociate
   endsubroutine make_texture

   function b_texture_of(tex_data, tex_id, t) result(found)
   !< B's frame's textures: its atlas, or the user texture's pixels (figure_hub_textures, as the application's lookup).
   type(c_ptr),          intent(in)  :: tex_data !< The atlas' address, or null.
   integer(c_long_long), intent(in)  :: tex_id   !< A user texture's id.
   type(render_texture), intent(out) :: t        !< Its pixels.
   logical                           :: found    !< It has pixels.
   type(c_ptr)                       :: p        !< Pixels.
   integer(c_int)                    :: tw, th, ch, smooth !< Size, channels, filter.

   if (c_associated(tex_data) .or. tex_id == 0_c_long_long) then
      found = ui_texture_of(tex_data, 0_c_long_long, t)
      return
   endif
   found = loop_cpu_texture(tex_id, tw, th, ch, p, smooth) == 1_c_int
   if (.not. found) return
   found = c_associated(p) .and. tw > 0_c_int .and. th > 0_c_int .and. (ch == 1_c_int .or. ch == 4_c_int)
   if (.not. found) return
   t%width = int(tw, int32)
   t%height = int(th, int32)
   t%channels = int(ch, int32)
   t%smooth = smooth /= 0_c_int
   call c_f_pointer(p, t%pixels, [int(tw, int32) * int(th, int32) * int(ch, int32)])
   endfunction b_texture_of

   subroutine check_frame(last)
   !< A frame's draw data checked (the user texture's vertices counted); the last one's picture too.
   logical, intent(in)  :: last !< The last frame.
   integer(int32)       :: l, c, k, j !< List, command, index, vertex.
   logical, allocatable :: user(:)    !< Vertices of a user texture's command.

   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   do l = 1_int32, bframe%nlists
      associate(b => bframe%lists(l))
      allocate(user(size(b%vtx)))
      user = .false.
      do c = 1_int32, b%ncmd
         if (b%kind(c) /= RENDER_DRAW .or. c_associated(b%tex_data(c))) cycle
         if (b%tex_id(c) /= tex_id) call fail('frame ' // itoa(nframes) // ': a command of an unknown texture')
         do k = b%idx_offset(c) + 1_int32, b%idx_offset(c) + b%count(c)
            j = b%vtx_offset(c) + iand(int(b%idx(k), int32), 65535_int32) + 1_int32
            if (j >= 1_int32 .and. j <= size(user, kind=int32)) user(j) = .true.
         enddo
      enddo
      nuserv = nuserv + count(user, kind=int64)
      deallocate(user)
      endassociate
   enddo
   if (last) call b_ui_picture('last frame', bframe, W, H)
   endsubroutine check_frame

   ! events

   subroutine e_pos(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_btn(down)
   !< A left button event.
   logical, intent(in) :: down !< Pressed.

   call io_add_mouse_button(ctx%io, 0_int32, down)
   endsubroutine e_btn

   subroutine e_wheel(x, y)
   !< A wheel event.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine e_wheel

   subroutine aim(label, fx, fy, dx)
   !< The mouse to a recorded item (at fractions of its rect, or at a distance from its left).
   character(len=*), intent(in)           :: label !< Label.
   real(c_float),    intent(in), optional :: fx    !< Fraction of the width (default 0.5).
   real(c_float),    intent(in), optional :: fy    !< Fraction of the height (default 0.5).
   real(c_float),    intent(in), optional :: dx    !< Distance from the left [pixels] (instead of `fx`).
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
   if (present(dx)) then
      call e_pos(r(1) + dx, r(2) + (r(4) - r(2)) * ay)
   else
      call e_pos(r(1) + (r(3) - r(1)) * ax, r(2) + (r(4) - r(2)) * ay)
   endif
   endsubroutine aim

   function wnd(name) result(w)
   !< B's window of a name.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   if (w == 0_int32) error stop 'figure_test_ui_widgets: a window of the script is missing'
   endfunction wnd

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: m(2) !< Mouse.

   m = ctx%io%mouse_pos
   select case (f)
   case (4)
      call aim('Check A')
   case (8)
      call aim('Check B##b')
   case (12)
      call aim('Flags 1|2')
   case (18)
      call aim('Radio 2')
   case (22)
      call aim('Bool radio')
   case (26)
      call aim('Sel 1')
   case (30)
      call aim('Sel 2')
   case (34)
      call aim('Sel dbl')
   case (40)
      call aim('Sel disabled')
   case (44)
      call aim('On row')
   case (48)
      call aim('Row##ov', 0.85_c_float)
   case (52)
      call aim('Tree A')
   case (56)
      call aim('Tree B', 0.7_c_float)
   case (60)
      call aim('Tree B', dx=4.0_c_float)
   case (64)
      call aim('Bullet node')
   case (68)
      call aim('Tree B', 0.7_c_float)
   case (74)
      call aim('Framed')
   case (78)
      call aim('Header')
   case (82)
      call aim('Header open')
   case (86)
      call aim('#HCLOSE')
   case (90)
      call aim('imgbtn')
   case (94)
      call aim('col alpha')
   case (98)
      call aim('Dis check')
   case (102)
      call aim('Flag sel')
   case (106)
      call aim('Span full', 0.9_c_float)
   case (110)
      call aim('Check A')
   case (112) ! held, dragged off the item, released outside: no press
      call e_pos(m(1), m(2) + 80.0_c_float)
   case (115)
      call aim('nodes')
   case (116, 117)
      call e_wheel(0.0_c_float, -1.0_c_float)
   case (119)
      call aim('Node 8')
   case (123)
      call e_pos(5.0_c_float, 595.0_c_float)
   endselect
   ! the clicks: a press on the frame after the aim, a release the frame after (a second click for double clicks)
   select case (f)
   case (5, 9, 13, 15, 19, 23, 27, 31, 35, 37, 41, 45, 49, 53, 57, 61, 65, 69, 71, 75, 79, 83, 87, 91, 95, 99, 103, 107, &
         111, 120)
      call e_btn(.true.)
   case (6, 10, 14, 16, 20, 24, 28, 32, 36, 38, 42, 46, 50, 54, 58, 62, 66, 70, 72, 76, 80, 84, 88, 92, 96, 100, 104, &
         108, 113, 121)
      call e_btn(.false.)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.
   integer(int32)             :: i  !< Counter.
   real(c_float)              :: r(4) !< A rect.

   call expect(fl() // 'IsMouseDoubleClicked', ui_is_mouse_double_clicked(ctx, 0_int32))
   if (ui_is_mouse_double_clicked(ctx, 0_int32)) ndouble = ndouble + 1_int32
   ! Widgets: check boxes, radio buttons, selectables, trees
   call expect(fl() // 'GetTreeNodeToLabelSpacing', ui_get_tree_node_to_label_spacing(ctx))
   call b_window('Widgets', 10.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vb)
   if (vb) then
      call b_checkbox('Check A', 1_int32)
      call b_same_line()
      call b_checkbox('Check B##b', 2_int32)
      call b_flags('Flags 1|2')
      call b_radio_int('Radio 1', 1_int32)
      call b_same_line()
      call b_radio_int('Radio 2', 2_int32)
      call b_same_line()
      call b_push_style(1_int32, 1.0_c_float) ! a frame border: the radio's circles
      call b_push_style(2_int32, 3.0_c_float)
      call b_radio_int('Radio 3', 3_int32)
      call b_pop_style(2_int32)
      call b_radio_bool('Bool radio')
      call b_sel_toggle('Sel 1', 1_int32)
      if (b_sel('Sel 2', sel2, 0_int32)) sel2 = .not. sel2
      if (b_sel('Sel dbl', .false., ImGuiSelectableFlags_AllowDoubleClick)) continue
      if (b_sel('Sel disabled', .true., ImGuiSelectableFlags_Disabled)) call fail('a disabled selectable pressed')
      if (b_sel('Sized##s', .true., 0_int32, 120.0_c_float, 0.0_c_float)) continue
      call b_same_line()
      if (b_sel('Tall##h', .false., ImGuiSelectableFlags_Highlight, 0.0_c_float, 26.0_c_float)) continue
      if (b_sel('Row##ov', .false., ImGuiSelectableFlags_AllowOverlap)) continue
      call b_same_line(40.0_c_float)
      call b_button('On row')
      if (f >= 100_int32) call b_next_open(.false., ImGuiCond_Always)
      if (b_tree('Tree A')) then
         call b_text('Inside A')
         if (b_tree_ex('Tree B', ior(ImGuiTreeNodeFlags_OpenOnArrow, ImGuiTreeNodeFlags_OpenOnDoubleClick))) then
            if (b_tree_ex('Leaf', ior(ImGuiTreeNodeFlags_Leaf, ImGuiTreeNodeFlags_NoTreePushOnOpen))) continue
            if (b_tree_ex('Bullet node', ImGuiTreeNodeFlags_Bullet)) then
               call b_text('Under the bullet')
               call b_tree_pop()
            endif
            call b_tree_pop()
         endif
         call b_tree_pop()
      endif
      if (b_tree_ex('Span full', ior(ior(ImGuiTreeNodeFlags_SpanFullWidth, ImGuiTreeNodeFlags_DefaultOpen), &
                                        ImGuiTreeNodeFlags_Selected))) then
         call b_text('Under span')
         call b_tree_pop()
      endif
      call b_next_open(.true., ImGuiCond_Once)
      if (b_tree_ex('Once', 0_int32)) then
         call b_text('Opened once')
         call b_tree_pop()
      endif
      if (b_tree_ex('Framed', ImGuiTreeNodeFlags_Framed)) then
         call b_text('In the frame')
         call b_tree_pop()
      endif
      if (b_tree_ex('Span avail', ior(ImGuiTreeNodeFlags_SpanAvailWidth, ImGuiTreeNodeFlags_OpenOnArrow))) &
         call b_tree_pop()
      if (b_tree_ex('Label width##lw', ior(ImGuiTreeNodeFlags_SpanLabelWidth, ImGuiTreeNodeFlags_FramePadding))) &
         call b_tree_pop()
      call b_tree_push('pushed')
      call b_sel_toggle('Pushed sel', 2_int32)
      call b_tree_pop()
   endif
   call b_end()
   ! Lists: headers, a child of tree nodes (most of them clipped)
   call b_window('Lists', 400.0_c_float, 10.0_c_float, 390.0_c_float, 300.0_c_float, vb)
   if (vb) then
      if (b_header('Header', 0_int32)) call b_text('Header body')
      if (b_header('Header open', ImGuiTreeNodeFlags_DefaultOpen)) call b_checkbox('In header', 3_int32)
      if (b_header_close('Closable header', 0_int32)) call b_text('Closable body')
      if (vis_b) then
         r = ctx%last_item_rect
         r(1) = max(r(1), r(3) - ctx%style%frame_padding(1) - ctx%font_size)
         r(2) = r(2) + ctx%style%frame_padding(2)
         r(3) = r(1) + ctx%font_size
         r(4) = r(2) + ctx%font_size
         call record('#HCLOSE', r)
      endif
      vb = ui_begin_child(ctx, 'nodes', 0.0_c_float, 110.0_c_float, ImGuiChildFlags_Borders)
      call expect(fl() // 'nodes BeginChild', vb)
      call record('nodes', ui_window_rect(ctx%windows(ctx%current_window)))
      if (vb) then
         do i = 1_int32, 14_int32
            call b_next_open(mod(i, 3_int32) == 0_int32, ImGuiCond_Once)
            if (b_tree_ex('Node ' // itoa(i), 0_int32)) then
               call b_text('Leaf ' // itoa(i))
               call b_tree_pop()
            endif
         enddo
      endif
      call ui_end_child(ctx)
      call b_text('After the child')
   endif
   call b_end()
   ! Media: progress bars, images, colour buttons, disabled items
   call b_window('Media', 400.0_c_float, 320.0_c_float, 390.0_c_float, 270.0_c_float, vb)
   if (vb) then
      call b_progress(0.35_c_float, 200.0_c_float, 0.0_c_float)
      call b_progress(-0.07_c_float * real(f, c_float), 200.0_c_float, 0.0_c_float, 'Busy')
      call b_progress(-0.05_c_float * real(f, c_float), 200.0_c_float, 0.0_c_float)
      call b_push_style(1_int32, 1.0_c_float)
      call b_push_style(2_int32, 4.0_c_float)
      call b_progress(0.8_c_float, -1.0_c_float, 0.0_c_float, 'Custom overlay')
      call b_pop_style(2_int32)
      call b_image('img1', 32.0_c_float, 24.0_c_float, [0.0_c_float, 0.0_c_float], [1.0_c_float, 1.0_c_float])
      call b_same_line()
      call b_image('img2', 32.0_c_float, 24.0_c_float, [0.25_c_float, 0.0_c_float], [0.75_c_float, 1.0_c_float], &
                      [0.2_c_float, 0.2_c_float, 0.2_c_float, 1.0_c_float])
      call b_same_line()
      call b_push_style(3_int32, 4.0_c_float)
      call b_push_style(4_int32, 2.0_c_float)
      call b_image('img3', 30.0_c_float, 22.0_c_float, [0.0_c_float, 0.0_c_float], [1.0_c_float, 1.0_c_float])
      call b_pop_style(2_int32)
      call b_same_line()
      call b_image_button('imgbtn', 24.0_c_float, 18.0_c_float, [0.1_c_float, 0.3_c_float, 0.5_c_float, 1.0_c_float])
      call b_color('col opaque', [0.8_c_float, 0.2_c_float, 0.1_c_float, 1.0_c_float], 0_int32)
      call b_same_line()
      call b_color('col alpha', [0.2_c_float, 0.6_c_float, 0.9_c_float, 0.5_c_float], 0_int32)
      call b_same_line()
      call b_color('col half', [0.9_c_float, 0.9_c_float, 0.2_c_float, 0.3_c_float], ImGuiColorEditFlags_AlphaPreviewHalf, &
                      40.0_c_float, 0.0_c_float)
      call b_same_line()
      call b_color('col halfnobg', [0.3_c_float, 0.9_c_float, 0.2_c_float, 0.3_c_float], &
                      ior(ImGuiColorEditFlags_AlphaPreviewHalf, ImGuiColorEditFlags_AlphaNoBg), 40.0_c_float, 0.0_c_float)
      call b_same_line()
      call b_color('col nobg', [0.7_c_float, 0.3_c_float, 0.9_c_float, 0.4_c_float], ImGuiColorEditFlags_AlphaNoBg)
      call b_same_line()
      call b_color('col hsv', [0.6_c_float, 0.7_c_float, 0.8_c_float, 1.0_c_float], ImGuiColorEditFlags_InputHSV)
      call b_same_line()
      call b_color('col noborder', [0.1_c_float, 0.8_c_float, 0.4_c_float, 1.0_c_float], ImGuiColorEditFlags_NoBorder, &
                      30.0_c_float, 14.0_c_float)
      call b_same_line()
      call b_color('col noalpha', [0.9_c_float, 0.5_c_float, 0.1_c_float, 0.5_c_float], &
                      ior(ImGuiColorEditFlags_NoAlpha, ImGuiColorEditFlags_AlphaPreviewHalf))
      call b_same_line()
      call b_color('col opq', [0.5_c_float, 0.5_c_float, 0.9_c_float, 0.2_c_float], ImGuiColorEditFlags_AlphaOpaque)
      call b_push_style(1_int32, 1.0_c_float)
      call b_push_style(2_int32, 5.0_c_float)
      call b_color('col border', [0.2_c_float, 0.2_c_float, 0.9_c_float, 0.6_c_float], 0_int32, 36.0_c_float, &
                      0.0_c_float)
      call b_same_line()
      call b_color('col halfr', [0.9_c_float, 0.2_c_float, 0.6_c_float, 0.6_c_float], &
                      ImGuiColorEditFlags_AlphaPreviewHalf, 44.0_c_float, 0.0_c_float)
      call b_pop_style(2_int32)
      call b_same_line()
      call b_push_flag(int(ImGuiItemFlags_MixedValue, int32), .true.)
      call b_color('col mixed', [0.5_c_float, 0.5_c_float, 0.5_c_float, 1.0_c_float], 0_int32, 30.0_c_float, &
                      0.0_c_float)
      call b_pop_flag()
      call b_begin_disabled(.true.)
      call b_checkbox('Dis check', 4_int32)
      call b_same_line()
      call b_button('Dis button')
      call b_same_line()
      call b_color('Dis col', [0.9_c_float, 0.4_c_float, 0.1_c_float, 0.5_c_float], 0_int32)
      call b_same_line()
      if (b_sel('Dis sel', .false., 0_int32, 60.0_c_float, 0.0_c_float)) call fail('a selectable in a disabled block pressed')
      call b_begin_disabled(.false.)
      call b_button('Nested')
      call b_end_disabled()
      call b_end_disabled()
      call b_same_line()
      call b_push_flag(int(ImGuiItemFlags_Disabled, int32), .true.)
      if (b_sel('Flag sel', .false., 0_int32, 80.0_c_float, 0.0_c_float)) call fail('a selectable disabled by its flag pressed')
      call b_pop_flag()
      call b_begin_disabled(.false.)
      call b_text('Not disabled')
      call b_end_disabled()
   endif
   call b_end()
   endsubroutine script

   ! the calls, checked

   subroutine b_window(name, x, y, sx, sy, vb)
   !< `Begin` of a window placed and sized once.
   character(len=*), intent(in)  :: name   !< Name.
   real(c_float),    intent(in)  :: x, y   !< Position.
   real(c_float),    intent(in)  :: sx, sy !< Size.
   logical,          intent(out) :: vb     !< Result.

   call ui_set_next_window_pos(ctx, x, y, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, sx, sy, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, name, ImGuiWindowFlags_NoDocking)
   call expect(fl() // name // ' Begin', vb)
   endsubroutine b_window

   subroutine b_end()
   !< `End`.

   call ui_end(ctx)
   endsubroutine b_end

   subroutine status(label)
   !< The last item's queries and rect checked; the rect recorded for the script.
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
   if (qb(7)) ntoggled = ntoggled + 1_int32
   call expect(fl() // label // ': item', qb, ctx%last_item_rect)
   call record(label, ctx%last_item_rect)
   call check_alpha(label)
   endsubroutine status

   subroutine check_alpha(label)
   !< The style's alpha checked.
   character(len=*), intent(in) :: label !< Where.

   call expect(fl() // label // ': alpha', ctx%style%alpha)
   endsubroutine check_alpha

   subroutine pressed(label, pb)
   !< A widget's result checked; counted when true.
   character(len=*), intent(in) :: label !< The widget.
   logical,          intent(in) :: pb    !< Result.

   call expect(fl() // label // ': pressed', pb)
   if (pb) npressed = npressed + 1_int32
   endsubroutine pressed

   subroutine b_checkbox(label, k)
   !< `Checkbox` of the program's check box `k`.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: k     !< Check box.

   call pressed(label, ui_checkbox(ctx, label, chk_b(k)))
   call expect(fl() // label // ': value', chk_b(k))
   call status(label)
   endsubroutine b_checkbox

   subroutine b_flags(label)
   !< `CheckboxFlags` of bits 1|2 of the program's flags.
   character(len=*), intent(in) :: label !< Label.

   call pressed(label, ui_checkbox_flags(ctx, label, flg_b, 3_int32))
   call expect(fl() // label // ': flags', flg_b)
   call status(label)
   endsubroutine b_flags

   subroutine b_radio_int(label, v)
   !< `RadioButton(label, &v, v_button)` of the program's radio value.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: v     !< This button's value.

   call pressed(label, ui_radio_button(ctx, label, rv_b, v))
   call expect(fl() // label // ': radio value', rv_b)
   call status(label)
   endsubroutine b_radio_int

   subroutine b_radio_bool(label)
   !< `RadioButton(label, active)`, the program toggling its state on a press.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: pb    !< Result.

   pb = ui_radio_button(ctx, label, rbool)
   call pressed(label, pb)
   call status(label)
   if (pb) rbool = .not. rbool
   endsubroutine b_radio_bool

   subroutine b_sel_toggle(label, k)
   !< `Selectable(label, &p_selected)` of the program's selectable `k`.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: k     !< Selectable.

   call pressed(label, ui_selectable_toggle(ctx, label, sel_b(k)))
   call expect(fl() // label // ': value', sel_b(k))
   call status(label)
   endsubroutine b_sel_toggle

   function b_sel(label, selected, flags, sx, sy) result(res)
   !< `Selectable(label, selected, flags, size)`.
   character(len=*), intent(in)           :: label    !< Label.
   logical,          intent(in)           :: selected !< Selected.
   integer(int32),   intent(in)           :: flags    !< Flags.
   real(c_float),    intent(in), optional :: sx, sy   !< Size.
   logical                                :: res      !< Pressed.
   real(c_float)                          :: s(2)     !< Size.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   res = ui_selectable(ctx, label, selected, flags, s(1), s(2))
   call pressed(label, res)
   call status(label)
   endfunction b_sel

   function b_tree(label) result(res)
   !< `TreeNode(label)`.
   character(len=*), intent(in) :: label !< Label.
   logical                      :: res   !< Open.
   integer(int32)               :: idb   !< The node's ID.

   call open_id(label, idb)
   res = ui_tree_node(ctx, label)
   call expect(fl() // label // ': open', res)
   call status(label)
   call open_state(label, idb, 0_int32)
   endfunction b_tree

   function b_tree_ex(label, flags) result(res)
   !< `TreeNodeEx(label, flags)`.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: flags !< Flags.
   logical                      :: res   !< Open.
   integer(int32)               :: idb   !< The node's ID.

   call open_id(label, idb)
   res = ui_tree_node_ex(ctx, label, flags)
   call expect(fl() // label // ': open', res)
   call status(label)
   call open_state(label, idb, flags)
   endfunction b_tree_ex

   subroutine open_id(label, idb)
   !< A tree node's ID, before it is submitted (checked).
   character(len=*), intent(in)  :: label !< Label.
   integer(int32),   intent(out) :: idb   !< ID.

   idb = ui_get_id(ctx, label)
   call expect(fl() // label // ': id', idb)
   endsubroutine open_id

   subroutine open_state(label, idb, flags)
   !< A tree node's open state in its window's storage (`TreeNodeGetOpen`), checked.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: idb   !< ID.
   integer(int32),   intent(in) :: flags !< Its flags.

   nopen = nopen + 1_int64
   call expect(fl() // label // ': stored open', ui_tree_node_get_open(ctx, idb, flags))
   endsubroutine open_state

   subroutine b_tree_pop()
   !< `TreePop`.

   call ui_tree_pop(ctx)
   endsubroutine b_tree_pop

   subroutine b_tree_push(str_id)
   !< `TreePush(str_id)`.
   character(len=*), intent(in) :: str_id !< Identifier.

   call ui_tree_push(ctx, str_id)
   endsubroutine b_tree_push

   subroutine b_next_open(is_open, cond)
   !< `SetNextItemOpen`.
   logical,        intent(in) :: is_open !< Open.
   integer(c_int), intent(in) :: cond    !< Condition.

   call ui_set_next_item_open(ctx, is_open, int(cond, int32))
   endsubroutine b_next_open

   function b_header(label, flags) result(res)
   !< `CollapsingHeader(label, flags)`.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: flags !< Flags.
   logical                      :: res   !< Open.
   integer(int32)               :: idb   !< The header's ID.

   call open_id(label, idb)
   res = ui_collapsing_header(ctx, label, flags)
   call expect(fl() // label // ': open', res)
   call status(label)
   call open_state(label, idb, flags)
   endfunction b_header

   function b_header_close(label, flags) result(res)
   !< `CollapsingHeader(label, &p_visible, flags)`.
   character(len=*), intent(in) :: label !< Label.
   integer(int32),   intent(in) :: flags !< Flags.
   logical                      :: res   !< Open.

   res = ui_collapsing_header_close(ctx, label, vis_b, flags)
   call expect(fl() // label // ': open', res)
   call expect(fl() // label // ': visible', vis_b)
   call status(label)
   endfunction b_header_close

   subroutine b_progress(fraction, sx, sy, overlay)
   !< `ProgressBar(fraction, size, overlay)`.
   real(c_float),    intent(in)           :: fraction !< Fraction.
   real(c_float),    intent(in)           :: sx, sy   !< Size.
   character(len=*), intent(in), optional :: overlay  !< Overlay.

   if (present(overlay)) then
      call ui_progress_bar(ctx, fraction, sx, sy, overlay)
   else
      call ui_progress_bar(ctx, fraction, sx, sy)
   endif
   call status('progress')
   endsubroutine b_progress

   subroutine b_image(label, sx, sy, uv0, uv1, bg)
   !< `ImageWithBg(tex, size, uv0, uv1, bg)` (`Image` without a background) of the user texture.
   character(len=*), intent(in)           :: label    !< Recorded as.
   real(c_float),    intent(in)           :: sx, sy   !< Size.
   real(c_float),    intent(in)           :: uv0(2)   !< Upper-left texture coordinates.
   real(c_float),    intent(in)           :: uv1(2)   !< Lower-right ones.
   real(c_float),    intent(in), optional :: bg(4)    !< Background.

   if (present(bg)) then
      call ui_image(ctx, c_null_ptr, tex_id, sx, sy, uv0, uv1, bg)
   else
      call ui_image(ctx, c_null_ptr, tex_id, sx, sy, uv0, uv1)
   endif
   call status(label)
   endsubroutine b_image

   subroutine b_image_button(label, sx, sy, bg)
   !< `ImageButton(label, tex, size, (0,0), (1,1), bg, white)` of the user texture.
   character(len=*), intent(in) :: label  !< Identifier.
   real(c_float),    intent(in) :: sx, sy !< Image's size.
   real(c_float),    intent(in) :: bg(4)  !< Background.

   call pressed(label, ui_image_button(ctx, label, c_null_ptr, tex_id, sx, sy, bg_col=bg))
   call status(label)
   endsubroutine b_image_button

   subroutine b_color(label, col, flags, sx, sy)
   !< `ColorButton(label, col, flags | NoTooltip | NoDragDrop, size)`.
   character(len=*), intent(in)           :: label  !< Identifier.
   real(c_float),    intent(in)           :: col(4) !< Colour.
   integer(int32),   intent(in)           :: flags  !< Flags.
   real(c_float),    intent(in), optional :: sx, sy !< Size.
   real(c_float)                          :: s(2)   !< Size.
   integer(int32)                         :: f      !< Flags.

   s = 0.0_c_float
   if (present(sx)) s(1) = sx
   if (present(sy)) s(2) = sy
   f = ior(flags, ior(ImGuiColorEditFlags_NoTooltip, ImGuiColorEditFlags_NoDragDrop))
   call pressed(label, ui_color_button(ctx, label, col, f, s(1), s(2)))
   call status(label)
   endsubroutine b_color

   subroutine b_button(label)
   !< `Button(label)`.
   character(len=*), intent(in) :: label !< Label.

   call pressed(label, ui_button(ctx, label))
   call status(label)
   endsubroutine b_button

   subroutine b_text(text)
   !< `TextUnformatted(text)`.
   character(len=*), intent(in) :: text !< Text.

   call ui_text(ctx, text)
   endsubroutine b_text

   subroutine b_same_line(offset)
   !< `SameLine(offset)`.
   real(c_float), intent(in), optional :: offset !< Offset from the window's left (default 0: after the item).
   real(c_float)                       :: o      !< Offset.

   o = 0.0_c_float
   if (present(offset)) o = offset
   call ui_same_line(ctx, o)
   endsubroutine b_same_line

   subroutine b_begin_disabled(disabled)
   !< `BeginDisabled(disabled)`.
   logical, intent(in) :: disabled !< Disabled.

   call ui_begin_disabled(ctx, disabled)
   call check_alpha('BeginDisabled')
   endsubroutine b_begin_disabled

   subroutine b_end_disabled()
   !< `EndDisabled`.

   call ui_end_disabled(ctx)
   call check_alpha('EndDisabled')
   endsubroutine b_end_disabled

   subroutine b_push_flag(option, enabled)
   !< `PushItemFlag(option, enabled)`.
   integer(int32), intent(in) :: option  !< Flag.
   logical,        intent(in) :: enabled !< Set.

   call ui_push_item_flag(ctx, option, enabled)
   endsubroutine b_push_flag

   subroutine b_pop_flag()
   !< `PopItemFlag`.

   call ui_pop_item_flag(ctx)
   endsubroutine b_pop_flag

   subroutine b_push_style(k, v)
   !< `PushStyleVar` of a float (the field set, its value kept): 1 FrameBorderSize, 2 FrameRounding, 3 ImageRounding,
   !< 4 ImageBorderSize.
   integer(int32), intent(in) :: k !< Which.
   real(c_float),  intent(in) :: v !< Value.

   nkept = nkept + 1_int32
   kept_k(nkept) = k
   select case (k)
   case (1)
      kept_v(nkept) = ctx%style%frame_border_size
      ctx%style%frame_border_size = v
   case (2)
      kept_v(nkept) = ctx%style%frame_rounding
      ctx%style%frame_rounding = v
   case (3)
      kept_v(nkept) = ctx%style%image_rounding
      ctx%style%image_rounding = v
   case default
      kept_v(nkept) = ctx%style%image_border_size
      ctx%style%image_border_size = v
   endselect
   endsubroutine b_push_style

   subroutine b_pop_style(n)
   !< `PopStyleVar(n)`.
   integer(int32), intent(in) :: n !< Variables popped.
   integer(int32)             :: i !< Counter.

   do i = 1_int32, n
      select case (kept_k(nkept))
      case (1)
         ctx%style%frame_border_size = kept_v(nkept)
      case (2)
         ctx%style%frame_rounding = kept_v(nkept)
      case (3)
         ctx%style%image_rounding = kept_v(nkept)
      case default
         ctx%style%image_border_size = kept_v(nkept)
      endselect
      nkept = nkept - 1_int32
   enddo
   endsubroutine b_pop_style

   subroutine record(label, r)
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
   endsubroutine record

   ! helpers

   subroutine fail(msg)
   !< A failure of the test's own (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_widgets: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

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
endmodule figure_test_ui_widgets_state

program figure_test_ui_widgets
!< figure_test_ui_widgets, the Fortran core's basic widgets against recorded values: results, item queries, lists, pictures.
!<
!< szaghi/figure#15 P19, P27 (K12): see figure_test_ui_widgets_state.
use figure_test_ui_widgets_state, only : run

implicit none

call run()
endprogram figure_test_ui_widgets
