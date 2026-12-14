!< figure_test_ui_dock_state, figure_test_ui_dock's state and checks.
module figure_test_ui_dock_state
!< figure_test_ui_dock_state, figure_test_ui_dock's state and checks.
!<
!< szaghi/figure#15 P24 (K2), P27 (K12): implementation B's docking as a tiling tree, checked against the values
!< recorded from B where it equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs). A headless application
!< gives the fonts; B's context, set up as Dear ImGui's was (figure_test_b_ui), runs NF frames; before each frame
!< scripted mouse events are queued to it, and the UI is built:
!< - the dock layout FIGURE builds (figure_ui_dock's `ui_fig_dock_layout_begin`, `ui_dock_builder_split_node`,
!<   `_dock_window`, `_finish`, `ui_fig_dock_space`): the dock space 'main' over the main viewport (pass-through central
!<   node, `NoTabBar`: a node shows its first window, the tab bars are figure_test_ui_dock_tabs'), split left 0.35
!<   ('Tree'), the rest split down 0.3 ('Log' below, 'Mesh' in the central node above); 'Notes' and 'Extra' floating;
!< - the splitters dragged: Tree's against the right part, Mesh's against Log's (the touching nodes limit it, the nodes
!<   beyond keep their size), later the left part's (Tree's node and Notes' after the drop) against the right one: Tree's
!<   node keeps its size, Notes' takes the change (`WantLockSizeOnce`);
!< - 'Notes' dragged by its title bar onto Tree's node's right drop rectangle (a split of that node, the previews drawn
!<   on the foreground list), 'Extra' onto the dock space's outer bottom one (a split of the root);
!< - 'Props' dragged onto the bottom drop rectangle of Notes' node (a split of a split);
!< - 'Log' not submitted for some frames (its node hidden, its sibling taking the space, then shown again where it was);
!< - 'Mesh' moved by `SetNextWindowPos`: undocked, an ordinary floating window; the central node left empty passes the
!<   mouse through to what is behind (the dock space's hit-test hole, its background drawn around it); 'Mesh' clicked
!<   last, focused;
!< - the main menu bar from frame 108 on: the work area shrinks, the dock space with it, the nodes without the central
!<   node resized by their `SizeRef` ratios (rounded).
!<
!< Checked, to the bit (labels `f<frame> ...`): after each Begin the window's position, size, dock ID and docked state;
!< after the windows the dock tree from the root (each node's ID, flags, split axis, position, size, `SizeRef`,
!< visibility, windows, host, visible window, central node, selected tab, tab bar), the count of nodes, the hovered
!< window; each frame's draw lists (figure_test_expect's digests) and the last frame's picture; at F_INI the ini text of
!< the windows (`[Window]`, with `DockId`); the style's colours. B's own conditions too (the scenario's counters).
!<
!< The saved layout (K8): at the end B's settings are saved as FIGURE's INI (printed), read into a fresh context, and the
!< same UI run there for six frames: its dock tree and its last frame equal the session's to the bit. The same text is
!< then read back into the session's own context, its windows docked (cleared first, as FIGURE's `apply_layout`:
!< `ClearIniSettings`, `LoadIniSettingsFromMemory`), and the UI run there for six frames: its dock tree (each node's
!< windows too) equals the fresh context's.
!<
!< The characters are loaded in figure_test_ui_dock's order (`GLYPHS`), which kept the shown glyphs off the atlases'
!< left edge when the values were recorded.
use, intrinsic :: iso_c_binding, only : c_double, c_float, c_int
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiCol_COUNT, ImGuiCond_Always, ImGuiCond_FirstUseEver, ImGuiDir_Down, ImGuiDir_Left, &
                                ImGuiDir_Right
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_context
use figure_ui_dock
use figure_ui_dock_data, only : ui_dock_find_node, ui_dock_node, UI_DNF_NO_TAB_BAR
use figure_ui_hash, only : ui_hash_str
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos
use figure_ui_render, only : ui_render, ui_texture_of
use figure_ui_settings, only : ui_settings_clear, ui_settings_save_string, ui_settings_load_string
use figure_ui_widgets, only : ui_text
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 124_int32          !< Frames.
integer(int32), parameter :: F_INI = 118_int32       !< The frame the ini text is checked.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
logical,        parameter :: RT_CLICK = .false.  !< The round trip clicks the window under the mouse (not here: Mesh, focused
                                                 !< at the end of the session, is the last window begun, focused there too).
character(len=*), parameter :: GLYPHS = 'abcdefgq@hijklmnopqrstuvwxyzABCDEFGHIJKLMNWOPQRSTUVXYZ01234567~89 .,;:!?''"#%&()' &
                                        //'*+-/<=>[]_{|}@$^' !< The characters the UI uses, loaded first (see the header).
integer(int32), parameter :: NWINS = 6_int32         !< Windows.
character(len=5), parameter :: NAMES(NWINS) = ['Tree ', 'Log  ', 'Notes', 'Extra', 'Props', 'Mesh '] !< Windows, in Begin order.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(ui_context), target   :: ctx2              !< A fresh context reading the saved layout.
type(ui_context), pointer  :: bc => null()      !< B's context the UI is built in.
logical                    :: checking = .true. !< The UI's values checked (false: the round trip).
type(render_frame)         :: bframe            !< B's frame.
type(render_frame)         :: bframe_last       !< B's last frame of the session.
type(render_frame)         :: bframe2           !< The fresh context's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< Failures of the test's own.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
integer(int32)             :: nwin = 0_int32    !< Window rects checked.
integer(int32)             :: nnodes = 0_int32  !< Nodes checked.
integer(int32)             :: ntrees = 0_int32  !< Trees checked.
integer(int32)             :: ntabbars = 0_int32 !< Tab bars checked.
integer(int32)             :: nhover = 0_int32  !< Hovered windows checked.
integer(int32)             :: nsplit_held = 0_int32 !< Frames a dock splitter is held.
integer(int32)             :: ndocked_notes = 0_int32 !< Frames 'Notes' is docked.
integer(int32)             :: ndocked_extra = 0_int32 !< Frames 'Extra' is docked.
integer(int32)             :: ndocked_props = 0_int32 !< Frames 'Props' is docked below 'Notes'.
integer(int32)             :: nmesh_floating = 0_int32 !< Frames 'Mesh' floats after its undock.
integer(int32)             :: nlog_hidden = 0_int32 !< Frames Log's node is hidden.
integer(int32)             :: nhole = 0_int32   !< Frames the dock space has a hit-test hole.
integer(int32)             :: nhole_hover = 0_int32 !< Frames the mouse is in the hole, hovering no dock space window.
integer(int32)             :: npreview = 0_int32 !< Frames a drop is previewed on the foreground list.
integer(int32)             :: nini = 0_int32    !< Ini texts checked.
integer(int32)             :: nrt_nodes = 0_int32 !< Round trip: nodes compared.
integer(int32)             :: nrt_bad = 0_int32 !< Round trip: values differing.
integer(int64)             :: nrt_vtx = 0_int64 !< Round trip: vertices compared.
logical                    :: rt_frame_ok = .false. !< Round trip: the last frame equal.
integer(int32)             :: ids_b(4) = 0_int32 !< The nodes of the layout: Tree's, the rest, Log's, Mesh's.
real(c_float)              :: drag_to(2) = 0.0_c_float   !< The current drag's target [pixels].
real(c_float)              :: drag_from(2) = 0.0_c_float !< ... its start [pixels].
character(len=:), allocatable :: ini_text      !< The saved layout (FIGURE's INI).

contains
   subroutine run()
   !< The test.
   integer(int32) :: f    !< Frame.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_dock: next_frame returned false headless'
   enddo
   bc => ctx
   call setup(ctx)
   call ui_dock_enable(ctx, .true.)
   call e_pos(790.0_c_float, 590.0_c_float)
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) call end_frame()
      frame_now = f
      call ui_new_frame(ctx, B_DT)
      call script(f)
      call tally(f)
   enddo
   call end_frame()
   call b_ui_picture('last frame', bframe, W, H)
   bframe_last = bframe
   call round_trip()
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_dock: frames checked ', nframes, &
      ', trees checked ', ntrees, ', nodes ', nnodes, ', window rects ', nwin, ', hovered windows ', nhover, ', ini texts ', nini
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_dock: frames splitter held ', &
      nsplit_held, ', Notes docked ', ndocked_notes, ', Extra docked ', ndocked_extra, ', Props docked ', ndocked_props, &
      ', Mesh floating ', nmesh_floating, &
      ', Log''s node hidden ', nlog_hidden, ', hole ', nhole, ' (hovered through ', nhole_hover, '), drops previewed ', npreview
   write(output_unit, '(A,I0,A,I0,A,I0,A,L1)') 'figure_test_ui_dock: round trip: nodes compared ', nrt_nodes, &
      ', values differing ', nrt_bad, ', vertices ', nrt_vtx, ', frame equal ', rt_frame_ok
   call expect_done(ok_e)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= NF - 1_int32 .and. &
        nnodes > 0_int32 .and. nsplit_held >= 10_int32 .and. ndocked_notes >= 20_int32 .and. ndocked_extra >= 10_int32 .and. &
        ndocked_props >= 10_int32 .and. &
        nmesh_floating >= 10_int32 .and. nlog_hidden >= 5_int32 .and. nhole >= 10_int32 .and. nhole_hover >= 1_int32 .and. &
        npreview >= 6_int32 .and. nini == 1_int32 .and. nrt_nodes > 0_int32 .and. nrt_bad == 0_int32 .and. rt_frame_ok
   write(output_unit, '(A,I0)') 'figure_test_ui_dock: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine end_frame()
   !< The session's frame ended and rendered; its draw data checked.

   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   endsubroutine end_frame

   subroutine setup(c)
   !< A context set up as Dear ImGui's was (figure_test_b_ui); the style's colours checked.
   type(ui_context), intent(inout), target :: c !< B's context set up (the session's, or the round trip's).

   call b_ui_setup(c, W, H, GLYPHS)
   call expect('style colours', reshape(c%style%colors(:, 0:int(ImGuiCol_COUNT, int32) - 1_int32), &
                                        [4_int32 * int(ImGuiCol_COUNT, int32)]))
   write(output_unit, '(A,F6.2)') 'figure_test_ui_dock: font size ', c%font_size
   endsubroutine setup

   subroutine tally(f)
   !< The scenario's counters, from B's state after frame `f`'s UI.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: w, n !< Window, node.

   if (ctx%active_id /= 0_int32 .and. ctx%active_id_window /= 0_int32) then
      if (iand(ctx%windows(ctx%active_id_window)%flags, ImGuiWindowFlags_DockNodeHost) /= 0_int32) &
         nsplit_held = nsplit_held + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'Notes')
   if (w /= 0_int32) then
      if (ctx%windows(w)%dock_is_active) ndocked_notes = ndocked_notes + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'Extra')
   if (w /= 0_int32) then
      if (ctx%windows(w)%dock_is_active) ndocked_extra = ndocked_extra + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'Props')
   if (w /= 0_int32) then
      if (ctx%windows(w)%dock_is_active) ndocked_props = ndocked_props + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'Mesh')
   if (w /= 0_int32 .and. f > 88_int32) then
      if (.not. ctx%windows(w)%dock_is_active .and. ctx%windows(w)%dock_node == 0_int32) nmesh_floating = nmesh_floating + 1_int32
   endif
   n = ui_dock_find_node(ctx%dock, ids_b(3))
   if (n /= 0_int32) then
      if (.not. ctx%dock%nodes(n)%is_visible) nlog_hidden = nlog_hidden + 1_int32
   endif
   w = ui_find_window_by_name(ctx, 'WindowOverViewport_11111111/DockSpace_' // hex8(ui_hash_str('main', 0_int32)))
   if (w /= 0_int32) then
      if (ctx%windows(w)%hit_test_hole_size(1) /= 0_int32) then
         nhole = nhole + 1_int32
         if (f >= 92_int32 .and. f <= 94_int32 .and. ctx%hovered_window /= w .and. &
             ctx%hovered_window /= ctx%windows(w)%parent) nhole_hover = nhole_hover + 1_int32
      endif
   endif
   if (ctx%fg_frame == ctx%frame_count .and. ctx%drag_drop_active) npreview = npreview + 1_int32
   endsubroutine tally

   function hex8(id) result(s)
   !< An ID as 8 upper-case hexadecimal digits (`%08X`).
   integer(c_int), intent(in) :: id !< ID.
   character(len=8)           :: s  !< Text.

   write(s, '(Z8.8)') iand(int(id, int64), 4294967295_int64)
   endfunction hex8


   ! events

   subroutine inject(f)
   !< The events queued before frame `f` (positions from B's state at the end of the last frame).
   integer(int32), intent(in) :: f    !< Frame.
   real(c_float)              :: m(2) !< Mouse.
   integer(int32)             :: w, n !< Window, node.
   logical                    :: ok   !< Drop offered.

   m = ctx%io%mouse_pos
   select case (f)
   case (8) ! the splitter between Tree's node and the rest
      n = ui_dock_find_node(ctx%dock, ids_b(1))
      call e_pos(ctx%dock%nodes(n)%pos(1) + ctx%dock%nodes(n)%size(1) + 1.0_c_float, &
                 ctx%dock%nodes(n)%pos(2) + 0.5_c_float * ctx%dock%nodes(n)%size(2))
   case (10, 24, 36, 58, 76, 98, 111)
      call e_btn(.true.)
   case (12, 14, 16)
      call e_pos(m(1) + 15.0_c_float, m(2))
   case (19, 31, 50, 72, 88, 106, 112)
      call e_btn(.false.)
   case (22) ! the splitter between Mesh's node and Log's
      n = ui_dock_find_node(ctx%dock, ids_b(3))
      call e_pos(ctx%dock%nodes(n)%pos(1) + 0.5_c_float * ctx%dock%nodes(n)%size(1), ctx%dock%nodes(n)%pos(2) - 1.0_c_float)
   case (26, 28)
      call e_pos(m(1), m(2) - 20.0_c_float)
   case (34) ! 'Notes' by its title bar
      w = wnd('Notes')
      drag_from = [ctx%windows(w)%pos(1) + 30.0_c_float, ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%title_bar_height]
      call e_pos(drag_from(1), drag_from(2))
   case (38) ! ... to the right drop rectangle of Tree's node
      ok = ui_dock_calc_drop_pos(ctx, ids_b(1), wnd('Notes'), ImGuiDir_Right, .false., drag_to)
      if (.not. ok) call fail('no right drop offered on Tree''s node')
      call glide(1_int32)
   case (40, 42, 44)
      call glide((f - 36_int32) / 2_int32)
   case (56) ! 'Extra' by its title bar
      w = wnd('Extra')
      drag_from = [ctx%windows(w)%pos(1) + 30.0_c_float, ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%title_bar_height]
      call e_pos(drag_from(1), drag_from(2))
   case (60) ! ... to the dock space's outer bottom drop rectangle
      ok = ui_dock_calc_drop_pos(ctx, ui_hash_str('main', 0_int32), wnd('Extra'), ImGuiDir_Down, .true., drag_to)
      if (.not. ok) call fail('no outer bottom drop offered on the dock space')
      call glide(1_int32)
   case (62, 64, 66)
      call glide((f - 58_int32) / 2_int32)
   case (74) ! 'Props' by its title bar ...
      w = wnd('Props')
      drag_from = [ctx%windows(w)%pos(1) + 30.0_c_float, ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%title_bar_height]
      call e_pos(drag_from(1), drag_from(2))
   case (78) ! ... to the bottom drop rectangle of Notes' node
      ok = ui_dock_calc_drop_pos(ctx, ctx%dock%nodes(ctx%windows(wnd('Notes'))%dock_node)%id, wnd('Props'), ImGuiDir_Down, &
                                 .false., drag_to)
      if (.not. ok) call fail('no bottom drop offered on Notes'' node')
      call glide(1_int32)
   case (80, 82, 84)
      call glide((f - 76_int32) / 2_int32)
   case (92) ! into the empty central node: the hole
      n = ui_dock_find_node(ctx%dock, ids_b(4))
      call e_pos(ctx%dock%nodes(n)%pos(1) + 0.5_c_float * ctx%dock%nodes(n)%size(1), &
                 ctx%dock%nodes(n)%pos(2) + 0.5_c_float * ctx%dock%nodes(n)%size(2))
   case (96) ! the splitter between the left part (Tree's node and Notes') and the right: Tree's node keeps its size
      n = ui_dock_find_node(ctx%dock, ids_b(1))
      call e_pos(ctx%dock%nodes(n)%pos(1) + ctx%dock%nodes(n)%size(1) + 1.0_c_float, &
                 ctx%dock%nodes(n)%pos(2) + 0.5_c_float * ctx%dock%nodes(n)%size(2))
   case (100, 102, 104)
      call e_pos(m(1) - 10.0_c_float, m(2))
   case (110) ! 'Mesh' (floating) by its title bar: focused
      w = wnd('Mesh')
      call e_pos(ctx%windows(w)%pos(1) + 40.0_c_float, ctx%windows(w)%pos(2) + 0.5_c_float * ctx%windows(w)%title_bar_height)
   case (114) ! rest in Tree's contents
      w = wnd('Tree')
      call e_pos(ctx%windows(w)%pos(1) + 12.0_c_float, ctx%windows(w)%pos(2) + ctx%windows(w)%size(2) - 12.0_c_float)
   endselect
   endsubroutine inject

   subroutine glide(k)
   !< The k-th of four steps from `drag_from` to `drag_to`.
   integer(int32), intent(in) :: k !< Step (1 to 4).
   real(c_float)              :: t !< Fraction.

   t = real(k, c_float) / 4.0_c_float
   call e_pos(drag_from(1) + (drag_to(1) - drag_from(1)) * t, drag_from(2) + (drag_to(2) - drag_from(2)) * t)
   endsubroutine glide

   function wnd(name) result(w)
   !< B's window of a name.
   character(len=*), intent(in) :: name !< Name.
   integer(int32)               :: w    !< Window.

   w = ui_find_window_by_name(ctx, name)
   if (w == 0_int32) error stop 'figure_test_ui_dock: a window of the script is missing'
   endfunction wnd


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

   ! the UI

   subroutine script(f)
   !< The dock space and the windows of frame `f`.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: k !< Window.

   if (f >= 108_int32) call menu_bar() ! the work area shrinks: the dock space too, its splits by their ratios
   call layout()
   do k = 1_int32, NWINS
      if (k == 2_int32 .and. f >= 76_int32 .and. f <= 84_int32) cycle ! 'Log' not submitted
      call window_k(k, f)
   enddo
   if (.not. checking) return
   call check_tree()
   call check_hovered()
   if (f == F_INI) call check_ini()
   endsubroutine script

   subroutine layout()
   !< FIGURE's dock layout, built once, and the dock space over the viewport.
   integer(int32)  :: rb, ab, bb, cb, db, r    !< Dock space, nodes, status.
   logical         :: needed                   !< The layout to build.

   rb = ui_hash_str('main', 0_int32)
   if (checking) call expect(fl() // 'dock space ID', rb)
   needed = ui_fig_dock_layout_begin(bc, rb)
   if (checking) call expect(fl() // 'dock layout to build', needed)
   if (needed) then
      r = ui_dock_builder_split_node(bc, rb, ImGuiDir_Left, real(0.35_c_double, c_float), ab, bb)
      call ui_dock_builder_dock_window(bc, 'Tree', ab)
      r = ui_dock_builder_split_node(bc, bb, ImGuiDir_Down, real(0.3_c_double, c_float), cb, db)
      call ui_dock_builder_dock_window(bc, 'Log', cb)
      call ui_dock_builder_dock_window(bc, 'Mesh', db)
      call ui_dock_builder_finish(bc, rb)
      ids_b = [ab, bb, cb, db]
      if (checking) call expect(fl() // 'split nodes'' IDs', ids_b)
   endif
   call ui_fig_dock_space(bc, rb, UI_DNF_NO_TAB_BAR)
   endsubroutine layout

   subroutine window_k(k, f)
   !< The window `NAMES(k)` of frame `f`.
   integer(int32), intent(in) :: k    !< Window.
   integer(int32), intent(in) :: f    !< Frame.
   character(len=:), allocatable :: name !< Name.
   logical         :: vb   !< Begin.

   name = trim(NAMES(k))
   select case (name)
   case ('Notes')
      call next_window(500.0_c_float, 380.0_c_float, 220.0_c_float, 140.0_c_float, ImGuiCond_FirstUseEver)
   case ('Extra')
      call next_window(40.0_c_float, 460.0_c_float, 200.0_c_float, 110.0_c_float, ImGuiCond_FirstUseEver)
   case ('Props')
      call next_window(560.0_c_float, 250.0_c_float, 180.0_c_float, 90.0_c_float, ImGuiCond_FirstUseEver)
   case ('Mesh')
      if (f >= 88_int32) call next_window(20.0_c_float, 380.0_c_float, 180.0_c_float, 140.0_c_float, ImGuiCond_Always)
   endselect
   vb = ui_begin(bc, name)
   if (checking) then
      call expect(fl() // name // ': Begin', vb)
      call check_window(name)
      call expect(fl() // name // ': dock ID, docked', [ui_get_window_dock_id(bc), merge(1_int32, 0_int32, &
                                                       ui_is_window_docked(bc))])
   endif
   call ui_text(bc, name // ' contents')
   call ui_text(bc, 'value = 1.25, flag = on')
   call ui_end(bc)
   endsubroutine window_k

   subroutine menu_bar()
   !< The main menu bar (`BeginMainMenuBar`), a text in it.
   logical :: vb !< Begin's result.

   vb = ui_begin_main_menu_bar(bc)
   if (checking) call expect(fl() // 'BeginMainMenuBar', vb)
   if (vb) then
      call ui_text(bc, 'File')
      call ui_end_main_menu_bar(bc)
   endif
   endsubroutine menu_bar

   subroutine next_window(x, y, sx, sy, cond)
   !< The next window's position and size.
   real(c_float),  intent(in) :: x, y   !< Position [pixels].
   real(c_float),  intent(in) :: sx, sy !< Size [pixels].
   integer(c_int), intent(in) :: cond   !< ImGuiCond.

   call ui_set_next_window_pos(bc, x, y, int(cond, int32))
   call ui_set_next_window_size(bc, sx, sy, int(cond, int32))
   endsubroutine next_window

   subroutine check_window(label)
   !< The current window's position and size, after Begin, to the bit.
   character(len=*), intent(in) :: label !< What.

   nwin = nwin + 1_int32
   associate(win => bc%windows(bc%current_window))
   call expect(fl() // label // ': window', [win%pos, win%size])
   endassociate
   endsubroutine check_window

   ! the dock tree

   subroutine check_tree()
   !< The dock tree from the dock space, node by node; the nodes in use counted.
   integer(int32) :: nb, k !< Nodes counted, counter.

   ntrees = ntrees + 1_int32
   call check_node(ui_dock_find_node(bc%dock, ui_hash_str('main', 0_int32)), 'root')
   nb = 0_int32
   do k = 1_int32, bc%dock%n_nodes
      if (bc%dock%nodes(k)%in_use) nb = nb + 1_int32
   enddo
   call expect(fl() // 'nodes', nb)
   endsubroutine check_tree

   recursive subroutine check_node(bn, path)
   !< A node (its IDs, flags, axis, windows, rects, visibility, tab bar), then its children.
   integer(int32),   intent(in) :: bn   !< Node (0: none).
   character(len=*), intent(in) :: path !< Where in the tree.
   character(len=:), allocatable :: who !< Label.
   integer(int32), allocatable  :: v(:) !< Values.
   integer(int32)               :: k    !< Counter.

   if (bn == 0_int32) return
   who = fl() // 'node ' // path
   nnodes = nnodes + 1_int32
   associate(n => bc%dock%nodes(bn))
   allocate(v(11 + max(n%n_windows, 0_int32)))
   v(1:11) = [n%id, n%shared_flags, n%local_flags, n%merged_flags, n%split_axis, n%last_focused_node_id, &
              n%selected_tab_id, bwin_id(n%host_window), bwin_id(n%visible_window), bnode_id(n%central_node), n%n_windows]
   do k = 1_int32, n%n_windows
      v(11 + k) = bc%windows(n%windows(k))%id
   enddo
   call expect(who // ': ID, flags (shared, local, merged), axis, last focused, selected tab, host, visible window, ' // &
               'central node, windows', v)
   call expect(who // ': visible; pos, size, size_ref', [n%is_visible], [n%pos, n%size, n%size_ref])
   call check_tab_bar(who, n%tab_bar)
   call check_node(n%child(1), path // '.0')
   call check_node(n%child(2), path // '.1')
   endassociate
   endsubroutine check_node

   subroutine check_tab_bar(who, h)
   !< A node's tab bar (if any): the selected, next selected and visible tabs, the tabs' IDs in order, the bar's
   !< rectangle.
   character(len=*), intent(in) :: who !< Label.
   integer(int32),   intent(in) :: h   !< Tab bar (0: none).
   integer(int32), allocatable  :: v(:) !< Values.
   integer(int32)               :: k   !< Counter.

   if (h == 0_int32) return
   ntabbars = ntabbars + 1_int32
   associate(tb => bc%tab_bars(h))
   allocate(v(4 + max(tb%n_tabs, 0_int32)))
   v(1:4) = [tb%selected_tab_id, tb%next_selected_tab_id, tb%visible_tab_contents_id, tb%n_tabs]
   do k = 1_int32, tb%n_tabs
      v(4 + k) = tb%tabs(k)%id
   enddo
   call expect(who // ': tab bar selected, next selected, visible contents, tabs', v)
   call expect(who // ': tab bar rect', tb%bar_rect(1:4))
   endassociate
   endsubroutine check_tab_bar

   function bwin_id(w) result(id)
   !< A window's ID (0: none).
   integer(int32), intent(in) :: w  !< Window.
   integer(int32)             :: id !< ID.

   id = 0_int32
   if (w /= 0_int32) id = bc%windows(w)%id
   endfunction bwin_id

   function bnode_id(n) result(id)
   !< A node's ID (0: none).
   integer(int32), intent(in) :: n  !< Node.
   integer(int32)             :: id !< ID.

   id = 0_int32
   if (n /= 0_int32) id = bc%dock%nodes(n)%id
   endfunction bnode_id

   subroutine check_hovered()
   !< The hovered window, by ID.

   nhover = nhover + 1_int32
   call expect(fl() // 'hovered window', bwin_id(bc%hovered_window))
   endsubroutine check_hovered

   subroutine check_ini()
   !< The ini text of the windows (`[Window]` sections, with their `DockId`).
   character(len=:), allocatable :: btext !< The text.

   call ui_settings_save(ctx, btext)
   nini = nini + 1_int32
   call expect('ini [Window] sections', window_sections(btext))
   endsubroutine check_ini

   function window_sections(text) result(s)
   !< The `[Window]` sections of an ini text, without Dear ImGui's session dates (`LastUsed=`).
   character(len=*), intent(in)  :: text !< Ini text.
   character(len=:), allocatable :: s    !< Those sections.
   integer(int32)                :: p, q !< Line.
   logical                       :: on   !< In a window section.

   s = ''
   on = .false.
   p = 1_int32
   do while (p <= len(text, kind=int32))
      q = index(text(p:), new_line('a'), kind=int32)
      if (q == 0_int32) then
         q = len(text, kind=int32) + 1_int32
      else
         q = p + q - 1_int32
      endif
      if (q > p) then
         if (text(p:p) == '[') on = index(text(p:q - 1_int32), '[Window][') == 1
      endif
      if (on .and. q > p) then ! Dear ImGui's session date (`LastUsed`, not B's: P18) dropped
         if (index(text(p:q - 1_int32), 'LastUsed=') /= 1) s = s // text(p:q - 1_int32) // new_line('a')
      elseif (on) then
         s = s // new_line('a')
      endif
      p = q + 1_int32
   enddo
   endfunction window_sections

   ! the saved layout

   subroutine round_trip()
   !< B's settings saved as FIGURE's INI, read into a fresh context running the session's last UI for six frames (with
   !< `RT_CLICK`, the window under the mouse clicked, focused as in the session): its tree and its frame equal the
   !< session's; then read back into the session's context (cleared first), six frames: its tree equals the fresh one's.
   integer(int32) :: f, st !< Frame, status.

   call ui_settings_save_string(ctx, ini_text)
   write(output_unit, '(A)') 'figure_test_ui_dock: the saved layout (FIGURE''s INI):'
   write(output_unit, '(A)') ini_text
   call setup(ctx2)
   call ui_dock_enable(ctx2, .true.)
   call ui_settings_load_string(ctx2, ini_text, st)
   if (st /= 0_int32) call fail('the saved layout is not read: ' // itoa(st))
   bc => ctx2
   checking = .false.
   call io_add_mouse_pos(ctx2%io, ctx%io%mouse_pos(1), ctx%io%mouse_pos(2))
   do f = 1_int32, 6_int32
      if (f > 1_int32) then
         call ui_end_frame(ctx2)
         call ui_render(ctx2, bframe2, owners)
      endif
      if (RT_CLICK .and. f == 3_int32) call io_add_mouse_button(ctx2%io, 0_int32, .true.) ! the session's focus: the window
      if (RT_CLICK .and. f == 4_int32) call io_add_mouse_button(ctx2%io, 0_int32, .false.) ! under the mouse, clicked
      call ui_new_frame(ctx2, 1.0_c_float / 60.0_c_float, .false.)
      call script(NF)
   enddo
   call ui_end_frame(ctx2)
   call ui_render(ctx2, bframe2, owners)
   call rt_node(ui_dock_find_node(ctx%dock, ui_hash_str('main', 0_int32)), &
                ui_dock_find_node(ctx2%dock, ui_hash_str('main', 0_int32)))
   rt_frame_ok = same_frame(bframe_last, bframe2)
   bc => ctx
   ! the same text read back into the session's context, its windows existing and docked (the hub's apply_layout)
   call ui_settings_clear(ctx)
   call ui_settings_load_string(ctx, ini_text, st)
   if (st /= 0_int32) call fail('the saved layout is not read back: ' // itoa(st))
   do f = 1_int32, 6_int32
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
      endif
      call ui_new_frame(ctx, 1.0_c_float / 60.0_c_float, .false.)
      call script(NF)
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   call rt_node(ui_dock_find_node(ctx%dock, ui_hash_str('main', 0_int32)), &
                ui_dock_find_node(ctx2%dock, ui_hash_str('main', 0_int32)))
   checking = .true.
   endsubroutine round_trip

   recursive subroutine rt_node(a, b)
   !< The session's node against the fresh context's, then their children.
   integer(int32), intent(in) :: a !< Session's node.
   integer(int32), intent(in) :: b !< Fresh context's node.
   integer(int32)             :: k !< Counter.

   if (a == 0_int32 .or. b == 0_int32) then
      if (a /= b) nrt_bad = nrt_bad + 1_int32
      return
   endif
   nrt_nodes = nrt_nodes + 1_int32
   associate(x => ctx%dock%nodes(a), y => ctx2%dock%nodes(b))
   if (x%id /= y%id .or. x%split_axis /= y%split_axis .or. x%merged_flags /= y%merged_flags .or. &
       any(x%pos /= y%pos) .or. any(x%size /= y%size) .or. any(x%size_ref /= y%size_ref) .or. &
       (x%is_visible .neqv. y%is_visible) .or. x%n_windows /= y%n_windows .or. x%selected_tab_id /= y%selected_tab_id) then
      nrt_bad = nrt_bad + 1_int32
      write(output_unit, '(A,Z8.8,A,4ES15.8,A,4ES15.8)') 'figure_test_ui_dock: round trip: node ', x%id, ' session ', &
         x%pos, x%size, ' fresh ', y%pos, y%size
   endif
   do k = 1_int32, min(x%n_windows, y%n_windows)
      if (ctx%windows(x%windows(k))%id /= ctx2%windows(y%windows(k))%id) nrt_bad = nrt_bad + 1_int32
   enddo
   call rt_node(x%child(1), y%child(1))
   call rt_node(x%child(2), y%child(2))
   endassociate
   endsubroutine rt_node

   function same_frame(a, b) result(same)
   !< Two of B's frames equal to the bit: lists, commands, indices, vertices (positions, texture coordinates, colours).
   type(render_frame), intent(in) :: a, b !< Frames.
   logical                        :: same !< Equal.
   integer(int32)                 :: l, c, j !< List, command, counter.

   same = a%nlists == b%nlists
   if (.not. same) then
      write(output_unit, '(A,2(1X,I0))') 'figure_test_ui_dock: round trip: lists', a%nlists, b%nlists
      return
   endif
   do l = 1_int32, a%nlists
      associate(x => a%lists(l), y => b%lists(l))
      if (x%ncmd /= y%ncmd .or. size(x%vtx) /= size(y%vtx) .or. size(x%idx) /= size(y%idx)) then
         same = .false.
         write(output_unit, '(A,I0,6(1X,I0))') 'figure_test_ui_dock: round trip: list ', l, x%ncmd, y%ncmd, &
            size(x%vtx), size(y%vtx), size(x%idx), size(y%idx)
         cycle
      endif
      do c = 1_int32, x%ncmd
         if (any(x%clip(:, c) /= y%clip(:, c)) .or. x%count(c) /= y%count(c) .or. x%idx_offset(c) /= y%idx_offset(c) &
             .or. x%vtx_offset(c) /= y%vtx_offset(c)) same = .false.
      enddo
      if (any(x%idx /= y%idx)) same = .false.
      do j = 1_int32, size(x%vtx, kind=int32)
         nrt_vtx = nrt_vtx + 1_int64
         if (x%vtx(j)%x /= y%vtx(j)%x .or. x%vtx(j)%y /= y%vtx(j)%y .or. x%vtx(j)%u /= y%vtx(j)%u .or. &
             x%vtx(j)%v /= y%vtx(j)%v .or. x%vtx(j)%col /= y%vtx(j)%col) then
            if (same) write(output_unit, '(A,I0,A,I0,6ES15.7,2(1X,I0))') 'figure_test_ui_dock: round trip: list ', l, &
               ' vertex ', j, x%vtx(j)%x, x%vtx(j)%y, x%vtx(j)%u, y%vtx(j)%x, y%vtx(j)%y, y%vtx(j)%u, x%vtx(j)%col, y%vtx(j)%col
            same = .false.
         endif
      enddo
      endassociate
   enddo
   endfunction same_frame


   ! helpers

   subroutine fail(msg)
   !< A failure of the test's own (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_dock: FAIL ', msg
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
endmodule figure_test_ui_dock_state

program figure_test_ui_dock
!< figure_test_ui_dock, docking as K2's tiling tree, recorded, and the saved layout's round trip.
!<
!< szaghi/figure#15 P24, P27 (K12): see figure_test_ui_dock_state.
use figure_test_ui_dock_state, only : run

implicit none

call run()
endprogram figure_test_ui_dock
