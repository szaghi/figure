!< figure_test_ui_table_state, figure_test_ui_table's state and checks.
module figure_test_ui_table_state
!< figure_test_ui_table_state, figure_test_ui_table's state and checks.
!<
!< szaghi/figure#15 P21 (tables and the list clipper), P27 (K12): implementation B checked against the values recorded
!< from B where it equalled Dear ImGui's (figure_test_expect, src/tests/data/sbs). A headless application gives the
!< fonts; B's context, set up as Dear ImGui's was (figure_test_b_ui), runs NF frames; before each frame the scripted
!< mouse and key events are queued to it, and the UI is built in three windows:
!<
!< - "Files": FIGURE's file dialog table (`Sortable | ScrollY | RowBg | BordersOuter | Resizable | SizingFixedFit`, a
!<   fixed height, the header row frozen, a stretched and two fixed columns with user IDs, a headers row of
!<   `TableHeader(TableGetColumnName(c))`, the sort specs read and cleared, the rows through a list clipper:
!<   `Selectable(SpanAllColumns | AllowDoubleClick)`, text drawn into the window's list, disabled rows, `TextDisabled`
!<   cells);
!< - "Matrix": the sizing policies (`SizingFixedFit` with `NoHostExtendX`, `SizingFixedSame`, `SizingStretchProp`,
!<   whose first frame hits FIGURE's patch for #11, ocornut/imgui#8718: every auto width is 0, and `SizingStretchSame`
!<   with `PadOuterX` and the inner horizontal borders), and the table `ig_begin_table` builds (borders, row
!<   background, resizable, sortable with `SortMulti` and `SortTristate`, hideable, reorderable,
!<   `HighlightHoveredColumn`; stretched columns of weights 1 and 2, a fixed one, one hidden by default), its row and
!<   cell colours (`TableSetBgColor`), its hovered column, columns hidden and shown by the program
!<   (`TableSetColumnEnabled`);
!< - "Scroll": a table scrolling on both axes (`ScrollX | ScrollY`) with a column and a row frozen
!<   (`TableSetupScrollFreeze(1, 1)`), reorderable, its rows through a list clipper.
!<
!< The mouse resizes columns by their borders (fixed, stretched, in a scrolled table), auto-fits one by a double click,
!< reorders columns by dragging their headers, sorts by clicking headers (Shift for a second key, a third click for no
!< order), scrolls the tables (both axes: the frozen rows and columns take effect), picks and double-clicks rows. At
!< one frame the context loads its own ini text with a table's width and another's order changed (the tables reload
!< their settings; its `[Table]` sections checked: `ini loaded`). The api table's context menu is opened by a right
!< click on a header (its sizing items, the "Reset" menu, the columns' visibility items), an item hovered, a column's
!< visibility toggled from it, the menu closed by a click outside.
!<
!< Checked on each frame (labels `f<frame> ...`): after each `EndTable` the whole table in `ImGuiTable`'s and
!< `ImGuiTableColumn`'s field order (rects, widths, positions, clip rects, contents' extents, display orders, visibility,
!< sort orders and directions, auto-fit queues, draw channels, hovered and resized columns, frozen counts, row
!< positions, the instance's heights; floats as their bit patterns: `<table>: table`, `<table>: column <c>`), the sort
!< specs (keys, directions, user IDs, dirty), every `TableNextColumn` / `TableSetColumnIndex` result and the cursor
!< after it, the hovered column and each column's flags, the columns' names, the clippers' steps, each item's rect and
!< hover; each frame's draw data (`f<n> frame`); the last frame's picture drawn by figure_render_cpu; at frames F_INI
!< and NF the `[Table]` sections of the context's ini text (`ui_settings_save`, the session date line left out); and
!< FIGURE's INI (figure_ui_settings, FiNeR) of the tables read back to the same `[Table]` text.
use, intrinsic :: iso_c_binding, only : c_float, c_int32_t
use, intrinsic :: iso_fortran_env, only : int8, int16, int32, int64, output_unit
use figure, only : app_object
use figure_cimgui_enums, only : ImGuiCond_FirstUseEver, ImGuiWindowFlags_NoDocking, ImGuiCol_Text,                     &
                                ImGuiCol_TextDisabled, ImGuiCol_PlotLines, ImGuiCol_CheckMark,                        &
                                ImGuiTableFlags_Sortable, ImGuiTableFlags_ScrollY, ImGuiTableFlags_ScrollX,            &
                                ImGuiTableFlags_RowBg, ImGuiTableFlags_BordersOuter, ImGuiTableFlags_Resizable,        &
                                ImGuiTableFlags_SizingFixedFit, ImGuiTableFlags_SizingFixedSame,                      &
                                ImGuiTableFlags_SizingStretchProp, ImGuiTableFlags_SizingStretchSame,                 &
                                ImGuiTableFlags_NoHostExtendX, ImGuiTableFlags_PadOuterX, ImGuiTableFlags_BordersInnerH, &
                                ImGuiTableFlags_Borders, ImGuiTableFlags_Hideable, ImGuiTableFlags_Reorderable,        &
                                ImGuiTableFlags_SortMulti, ImGuiTableFlags_SortTristate,                              &
                                ImGuiTableFlags_HighlightHoveredColumn, ImGuiTableFlags_BordersV,                     &
                                ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_WidthFixed,                 &
                                ImGuiTableColumnFlags_DefaultSort, ImGuiTableColumnFlags_DefaultHide,                 &
                                ImGuiTableColumnFlags_PreferSortDescending, ImGuiTableColumnFlags_NoHide,             &
                                ImGuiTableRowFlags_Headers, ImGuiTableBgTarget_RowBg1, ImGuiTableBgTarget_CellBg,     &
                                ImGuiSelectableFlags_SpanAllColumns, ImGuiSelectableFlags_AllowDoubleClick,           &
                                ImGuiMod_Shift
use figure_render, only : render_frame
use figure_test_b_ui, only : B_DT, b_ui_setup, b_ui_drawdata, b_ui_picture
use figure_test_expect, only : expect, expect_done
use figure_ui_clipper
use figure_ui_context
use figure_ui_io, only : io_add_mouse_button, io_add_mouse_pos, io_add_mouse_wheel, io_add_key
use figure_ui_layout, only : ui_get_cursor_screen_pos, ui_get_cursor_pos
use figure_ui_render, only : ui_render, ui_texture_of, ui_add_text, ui_color_u32
use figure_ui_settings, only : ui_settings_save_string, ui_settings_load_string
use figure_ui_stack, only : ui_push_style_color, ui_pop_style_color
use figure_ui_table
use figure_ui_table_data, only : ui_table, ui_table_column
use figure_ui_widgets, only : ui_text
use figure_ui_widgets_basic, only : ui_selectable
use figure_ui_window

implicit none
private
public :: run

integer(int32), parameter :: W = 800_int32           !< Display width [pixels].
integer(int32), parameter :: H = 600_int32           !< Display height [pixels].
integer(int32), parameter :: NF = 240_int32          !< Frames.
integer(int32), parameter :: F_INI = 150_int32       !< Frame of the first ini check.
integer(int32), parameter :: F_LOAD = 200_int32      !< Frame the context loads an ini text.
integer(int32), parameter :: MAXREC = 512_int32      !< Item rects recorded.
integer(int32), parameter :: MAXLIST = 64_int32      !< Lists of a frame.
integer(int32), parameter :: NFILES = 40_int32       !< The files' entries.
integer(int32), parameter :: NSCROLL = 30_int32      !< The scrolling table's rows.
integer(int32), parameter :: NT = 7_int32            !< Tables: files, 4 policies, api, scroll.
character(len=*), parameter :: GLYPHS = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?''"#%&()*+-/<=>[]_' &
                                        //'{|}~@$^' !< The characters the UI uses, loaded before the frames.
character(len=*), parameter :: TNAME(NT) = [character(len=12) :: '##entries', '##pol1', '##pol2', '##pol3', '##pol4', &
                                            '##api', '##scroll'] !< Tables' ID labels.
! ImGuiTable's fields checked, by their offsets in imgui_internal.h 1.93 (x86-64): floats, ints, shorts, bools
integer(int32), parameter :: TF32(49) = [124, 128, 172, 176, 188, 192, 196, 200, 204, 212, 216, 220, 224, 232, &
                                         244, 248, 252, 256, 260, 264, 268, 272, 276, 280, 284, 288, 292, 296, 300, 304, &
                                         308, 312, 316, 320, 324, 328, 332, 336, 340, 344, 348, 352, 356, 360, 364, 368, &
                                         436, 440, 444] !< Float fields.
integer(int32), parameter :: TI32(6) = [4, 108, 112, 116, 152, 448] !< Int fields.
integer(int32), parameter :: TI16(24) = [516, 518, 520, 522, 526, 528, 530, 532, 534, 536, 538, 542, 544, 546, 548, 550, &
                                         552, 556, 558, 560, 562, 566, 568, 570] !< Short fields.
integer(int32), parameter :: TBOOL(6) = [573, 579, 589, 584, 585, 580] !< Bool fields.
integer(int32), parameter :: CF32(19) = [4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 60, 64, 68, 72, 76, 80, 84] !< ...
integer(int32), parameter :: CI32(3) = [0, 52, 56] !< Column int fields.
integer(int32), parameter :: CI16(8) = [90, 92, 94, 96, 98, 100, 102, 104] !< Column short fields.
integer(int32), parameter :: CBYTE(10) = [106, 107, 108, 109, 110, 111, 112, 114, 115, 116] !< Column byte fields.

type(app_object)           :: app               !< Application (the fonts).
type(ui_context), target   :: ctx               !< B's context.
type(render_frame)         :: bframe            !< B's frame.
integer(int32)             :: owners(MAXLIST)   !< B's lists' windows.
integer(int32)             :: nfail = 0_int32   !< The test's own failures.
integer(int32)             :: nprint = 0_int32  !< Failures printed.
integer(int32)             :: nframes = 0_int32 !< Frames checked.
integer(int32)             :: frame_now = 0_int32 !< The frame being built.
character(len=64)          :: rec_label(MAXREC) !< Items recorded: labels.
real(c_float)              :: rec_rect(4, MAXREC) !< Items recorded: rects.
integer(int32)             :: nrec = 0_int32    !< Items recorded.
integer(int64)             :: nitems = 0_int64  !< Items whose rects were checked.
integer(int64)             :: ntables = 0_int64 !< Tables checked (after EndTable).
integer(int64)             :: ncells = 0_int64  !< Cells begun (NextColumn, SetColumnIndex results checked).
integer(int32)             :: nsort = 0_int32   !< Sort specs checked.
integer(int32)             :: nsort_dirty = 0_int32 !< Sort specs found dirty.
integer(int32)             :: nclip_steps = 0_int32 !< Clipper steps checked.
integer(int32)             :: nhovered = 0_int32 !< Frames a table column was hovered.
integer(int32)             :: nresized = 0_int32 !< Frames a column was being resized.
integer(int32)             :: nreorder = 0_int32 !< Frames a column was being reordered.
integer(int32)             :: nfrozen = 0_int32  !< Frames a table had frozen rows and columns in effect.
integer(int32)             :: nini = 0_int32     !< `[Table]` sections checked.
integer(int32)             :: npicked = 0_int32  !< Rows picked.
integer(int32)             :: ndouble = 0_int32  !< Rows double-clicked.
integer(int32)             :: tb_handle(NT) = 0_int32 !< B's tables.
integer(int32)             :: sorted_log(64) = 0_int32 !< The files' sort keys asked (user ID * 2 + descending).
integer(int32)             :: nsorted = 0_int32  !< Keys logged.
integer(int32)             :: api_sorted_log(32) = 0_int32 !< The api table's sort specs when dirty (see check_sort).
integer(int32)             :: napi_sorted = 0_int32 !< Specs logged.
integer(int32)             :: nmenu = 0_int32    !< Frames a table's context menu was open.
integer(int32)             :: npatch = 0_int32   !< Stretched columns weighted 1 by FIGURE's patch for #11 (frame 1).
! the program's variables
character(len=16)          :: fname(NFILES)     !< Files' names.
integer(int32)             :: fsize(NFILES)     !< Their sizes.
integer(int32)             :: fdate(NFILES)     !< Their dates.
logical                    :: ffolder(NFILES)   !< Folders.
integer(int32)             :: shown_b(NFILES)   !< The files in their shown order (1-based).
integer(int32)             :: sel_b = 0_int32   !< The file selected (0: none).

contains
   subroutine run()
   !< The test.
   integer(int32) :: f    !< Frame.
   logical        :: ok   !< Passed.
   logical        :: ok_e !< The recorded checks passed.

   call app%init_headless(W, H)
   do f = 1_int32, 3_int32
      if (.not. app%next_frame()) error stop 'figure_test_ui_table: next_frame returned false headless'
   enddo
   call b_ui_setup(ctx, W, H, GLYPHS)
   call expect('style colours', reshape(ctx%style%colors, [size(ctx%style%colors)]))
   call make_files()
   do f = 1_int32, NF
      call inject(f)
      if (f > 1_int32) then
         call ui_end_frame(ctx)
         call ui_render(ctx, bframe, owners)
         bframe%texture_of => ui_texture_of
         nframes = nframes + 1_int32
         call b_ui_drawdata(nframes, bframe)
      endif
      call ui_new_frame(ctx, B_DT)
      frame_now = f
      if (f == F_LOAD) call load_ini()
      call script(f)
      if (f == F_INI .or. f == NF) call check_ini()
   enddo
   call ui_end_frame(ctx)
   call ui_render(ctx, bframe, owners)
   bframe%texture_of => ui_texture_of
   nframes = nframes + 1_int32
   call b_ui_drawdata(nframes, bframe)
   call b_ui_picture('last frame', bframe, W, H)
   call check_figure_ini()
   call app%destroy()
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_table: frames checked ', nframes, &
      ', tables ', ntables, ', cells ', ncells, ', items ', nitems, ', sort specs ', nsort, ' (dirty ', nsort_dirty
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,I0)') 'figure_test_ui_table: clipper steps ', nclip_steps, &
      ', frames hovered ', nhovered, ', resizing ', nresized, ', reordering ', nreorder, ', frozen ', nfrozen, &
      ', [Table] sections ', nini, ', rows picked ', npicked, ', double-clicked ', ndouble
   write(output_unit, '(A,64(1X,I0))') 'figure_test_ui_table: files sorted by', sorted_log(1:nsorted)
   write(output_unit, '(A,32(1X,I0))') 'figure_test_ui_table: api sort specs', api_sorted_log(1:napi_sorted)
   write(output_unit, '(A,I0)') 'figure_test_ui_table: frames with a context menu open ', nmenu
   write(output_unit, '(A,I0)') 'figure_test_ui_table: columns weighted 1 by the patch for #11 (ocornut/imgui#8718) ', &
      npatch
   call expect_done(ok_e)
   ok = ok_e .and. nfail == 0_int32 .and. nframes >= NF - 2_int32 .and. &
        ntables >= int(NT, int64) * int(NF - 2_int32, int64) .and. nresized > 10_int32 .and. nreorder > 2_int32 .and. &
        nfrozen > 20_int32 .and. nini >= 10_int32 .and. nclip_steps > 100_int32 .and. npicked >= 1_int32 .and. &
        ndouble >= 1_int32 .and. nsort_dirty >= 6_int32 .and. npatch == 3_int32 .and. nmenu >= 5_int32
   write(output_unit, '(A,I0)') 'figure_test_ui_table: failures of its own ', nfail
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   subroutine make_files()
   !< The files' entries, and their shown order (the declaration's).
   integer(int32) :: i !< Counter.

   do i = 1_int32, NFILES
      ffolder(i) = mod(i, 5_int32) == 1_int32
      if (ffolder(i)) then
         write(fname(i), '(A,I2.2)') 'folder_', i
      else
         write(fname(i), '(A,I2.2,A)') 'file_', mod(i * 17_int32, NFILES), '.txt'
      endif
      fsize(i) = mod(i * 7919_int32, 9973_int32)
      fdate(i) = 20261100_int32 + mod(i * 13_int32, 30_int32) + 1_int32
      shown_b(i) = i
   enddo
   endsubroutine make_files

   subroutine sort_files(shown, column, descending)
   !< The files' shown order sorted by a column (0 name, 1 size, 2 date), ascending or not (an insertion sort: stable).
   integer(int32), intent(inout) :: shown(:)   !< Order.
   integer(int32), intent(in)    :: column     !< Key column (its user ID).
   logical,        intent(in)    :: descending !< Largest first.
   integer(int32)                :: i, j, k    !< Counters.

   do i = 2_int32, NFILES
      k = shown(i)
      j = i - 1_int32
      do while (j >= 1_int32)
         if (.not. before(k, shown(j))) exit
         shown(j + 1_int32) = shown(j)
         j = j - 1_int32
      enddo
      shown(j + 1_int32) = k
   enddo

   contains
      function before(a, b) result(yes)
      !< File a sorts before file b.
      integer(int32), intent(in) :: a, b !< Files.
      logical                    :: yes  !< a first.

      select case (column)
      case (1_int32)
         yes = merge(fsize(a) > fsize(b), fsize(a) < fsize(b), descending)
      case (2_int32)
         yes = merge(fdate(a) > fdate(b), fdate(a) < fdate(b), descending)
      case default
         yes = merge(lgt(fname(a), fname(b)), llt(fname(a), fname(b)), descending)
      endselect
      endfunction before
   endsubroutine sort_files

   ! the script's events

   subroutine inject(f)
   !< The events queued before frame `f`: the mouse placed, then its button, the wheel and Shift.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   case (5)                           ! the files sorted by size (twice: ascending, descending), then by name
      call aim_header(1_int32, 1_int32)
   case (12)
      call aim_header(1_int32, 0_int32)
   case (17)                          ! a fixed column of the first policy table resized by its border
      call aim_border(2_int32, 0_int32)
   case (19)
      call move_by(10.0_c_float, 0.0_c_float)
   case (20, 21, 22)
      call move_by(8.0_c_float, 0.0_c_float)
   case (28)                          ! the second policy table: a border double-clicked (auto-fit)
      call aim_border(3_int32, 1_int32)
   case (39)                          ! the stretched policy table: a border dragged left
      call aim_border(4_int32, 0_int32)
   case (42, 43, 44)
      call move_by(-7.0_c_float, 0.0_c_float)
   case (60)                          ! the api table: the first header dragged right past the second
      call aim_header(6_int32, 0_int32)
   case (64, 65, 66, 67)
      call move_by(30.0_c_float, 0.0_c_float)
   case (72)                          ! sorted by Unit, Shift + Key (a second key), Key (descending), Key (none)
      call aim_header(6_int32, 2_int32)
   case (77)
      call aim_header(6_int32, 0_int32)
   case (92)                          ! the scrolling table scrolled down and right
      call e_pos(200.0_c_float, 480.0_c_float)
   case (100)                         ! a border resized while scrolled
      call aim_border(7_int32, 2_int32)
   case (102, 103, 104)
      call move_by(9.0_c_float, 0.0_c_float)
   case (106)                         ! a header dragged left
      call aim_header(7_int32, 3_int32)
   case (108)
      call move_by(-40.0_c_float, 0.0_c_float)
   case (109)
      call move_by(-10.0_c_float, 0.0_c_float)
   case (115)                         ! the files: a row picked, another double-clicked
      call aim_row(3_int32)
   case (119)
      call aim_row(6_int32)
   case (126)                         ! the files scrolled under their frozen header
      call e_pos(150.0_c_float, 150.0_c_float)
   case (132)                         ! hovering: the api table's columns, a policy table's header
      call aim_header(6_int32, 1_int32)
   case (134)
      call e_pos(560.0_c_float, 460.0_c_float)
   case (136)
      call aim_header(5_int32, 2_int32)
   case (140)
      call e_pos(700.0_c_float, 160.0_c_float)
   case (160)                         ! a stretched column of the api table resized (its neighbour follows)
      call aim_border(6_int32, 0_int32)
   case (162, 163, 164)
      call move_by(-6.0_c_float, 0.0_c_float)
   case (170, 220)
      call e_pos(5.0_c_float, 595.0_c_float)
   case (180)                         ! the api table's context menu: opened on a header, an item hovered, a
      call aim_header(6_int32, 2_int32) ! column's visibility toggled, closed by a click outside
   case (185)
      call aim_menu(1_int32)
   case (188)
      call aim_menu(-3_int32)
   case (193)
      call e_pos(700.0_c_float, 560.0_c_float)
   case (210)                         ! after the settings are loaded: the first policy table resized again
      call aim_border(2_int32, 1_int32)
   case (212, 213)
      call move_by(6.0_c_float, 0.0_c_float)
   endselect
   select case (f)
   case (6, 9, 13, 18, 30, 32, 41, 63, 73, 79, 83, 87, 101, 107, 116, 120, 122, 161, 211)
      call e_btn2(0_int32, .true.)
   case (7, 10, 14, 23, 31, 33, 46, 68, 74, 80, 84, 88, 105, 110, 117, 121, 123, 165, 214)
      call e_btn2(0_int32, .false.)
   case (93)
      call e_wheel(0.0_c_float, -2.0_c_float)
   case (96)
      call e_wheel(-1.0_c_float, 0.0_c_float)
   case (127, 128)
      call e_wheel(0.0_c_float, -1.0_c_float)
   endselect
   if (f == 181_int32) call e_btn2(1_int32, .true.)
   if (f == 182_int32) call e_btn2(1_int32, .false.)
   if (f == 189_int32 .or. f == 194_int32) call e_btn2(0_int32, .true.)
   if (f == 190_int32 .or. f == 195_int32) call e_btn2(0_int32, .false.)
   if (f == 78_int32) call e_shift(.true.)
   if (f == 81_int32) call e_shift(.false.)
   endsubroutine inject

   subroutine aim_header(k, c)
   !< The mouse over the middle of a column's header (B's table `k`, column `c`, as laid out last frame).
   integer(int32), intent(in) :: k !< Table.
   integer(int32), intent(in) :: c !< Column (0-based).
   integer(int32)             :: t !< B's table.

   t = tb_handle(k)
   if (t == 0_int32) call fail('the script aims at a table never begun: ' // trim(TNAME(k)))
   if (t == 0_int32) return
   associate(tb => ctx%tables(t))
   call e_pos(im_trunc(0.5_c_float * (tb%columns(c)%min_x + tb%columns(c)%max_x)), &
              tb%outer_rect(2) + 0.5_c_float * ctx%font_size + 2.0_c_float)
   endassociate
   endsubroutine aim_header

   subroutine aim_border(k, c)
   !< The mouse on a column's right border, in its header row.
   integer(int32), intent(in) :: k !< Table.
   integer(int32), intent(in) :: c !< Column (0-based).
   integer(int32)             :: t !< B's table.

   t = tb_handle(k)
   if (t == 0_int32) call fail('the script aims at a table never begun: ' // trim(TNAME(k)))
   if (t == 0_int32) return
   associate(tb => ctx%tables(t))
   call e_pos(tb%columns(c)%max_x, tb%outer_rect(2) + 0.5_c_float * ctx%font_size + 2.0_c_float)
   endassociate
   endsubroutine aim_border

   subroutine aim_row(i)
   !< The mouse over a shown row of the files' table (1-based, as last laid out): the first from it not disabled.
   integer(int32), intent(in) :: i !< Row.
   integer(int32)             :: r !< Row aimed.

   r = i
   do while (mod(shown_b(r), 9_int32) == 4_int32)
      r = r + 1_int32
   enddo
   call aim('row ' // itoa(r), 0.3_c_float, 0.5_c_float)
   endsubroutine aim_row

   subroutine aim(label, fx, fy)
   !< The mouse to a recorded item.
   character(len=*), intent(in) :: label !< Label.
   real(c_float),    intent(in) :: fx    !< Fraction of the width.
   real(c_float),    intent(in) :: fy    !< Fraction of the height.
   real(c_float)                :: r(4)  !< Rect.
   integer(int32)               :: i     !< Counter.

   r = 0.0_c_float
   do i = 1_int32, nrec
      if (rec_label(i) == label) r = rec_rect(:, i)
   enddo
   if (all(r == 0.0_c_float)) call fail('the script aims at an item never recorded: ' // label)
   call e_pos(r(1) + (r(3) - r(1)) * fx, r(2) + (r(4) - r(2)) * fy)
   endsubroutine aim

   subroutine aim_menu(k)
   !< The mouse over an item of the open popup (B's top one): `k` >= 0 the k-th of the first rows (sizing, reset),
   !< `k` < 0 the (-k)-th visibility item, after the separator.
   integer(int32), intent(in) :: k  !< Item.
   integer(int32)             :: w  !< Popup window.
   real(c_float)              :: y, line !< Ordinate, line height.

   if (ctx%n_open_popups < 1_int32) then
      call fail('frame ' // itoa(frame_now) // ': the script aims at a menu not open')
      return
   endif
   w = ctx%open_popups(ctx%n_open_popups)%window
   if (w == 0_int32) return
   line = ctx%font_size + ctx%style%item_spacing(2)
   y = ctx%windows(w)%pos(2) + ctx%windows(w)%window_padding(2) + 0.5_c_float * ctx%font_size
   if (k >= 0_int32) then
      y = y + real(k, c_float) * line
   else
      y = y + 3.0_c_float * line + 1.0_c_float + ctx%style%item_spacing(2) + real(-k - 1_int32, c_float) * line
   endif
   call e_pos(ctx%windows(w)%pos(1) + 20.0_c_float, y)
   endsubroutine aim_menu

   subroutine move_by(dx, dy)
   !< The mouse moved from where it is.
   real(c_float), intent(in) :: dx, dy !< Displacement [pixels].

   call e_pos(ctx%io%mouse_pos(1) + dx, ctx%io%mouse_pos(2) + dy)
   endsubroutine move_by


   ! the UI

   subroutine script(f)
   !< The windows and tables of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.
   integer(int32)             :: k  !< Policy table.

   call window_at('Files', 10.0_c_float, 10.0_c_float, 420.0_c_float, 300.0_c_float, vb)
   if (vb) then
      call put_text('Entries')
      call files_table(200.0_c_float)
   endif
   call ui_end(ctx)
   call window_at('Matrix', 440.0_c_float, 10.0_c_float, 350.0_c_float, 580.0_c_float, vb)
   if (vb) then
      do k = 1_int32, 4_int32
         call policy_table(k)
      enddo
      call api_table(f)
   endif
   call ui_end(ctx)
   call window_at('Scroll', 10.0_c_float, 320.0_c_float, 420.0_c_float, 270.0_c_float, vb)
   if (vb) call scroll_table()
   call ui_end(ctx)
   call expect(fl() // 'DPI scale', ctx%current_dpi_scale)
   endsubroutine script

   subroutine window_at(name, x, y, sx, sy, vb)
   !< `Begin` of a window placed and sized once, its result checked.
   character(len=*), intent(in)  :: name   !< Name.
   real(c_float),    intent(in)  :: x, y   !< Position.
   real(c_float),    intent(in)  :: sx, sy !< Size.
   logical,          intent(out) :: vb     !< Result.

   call ui_set_next_window_pos(ctx, x, y, ImGuiCond_FirstUseEver)
   call ui_set_next_window_size(ctx, sx, sy, ImGuiCond_FirstUseEver)
   vb = ui_begin(ctx, name, ImGuiWindowFlags_NoDocking)
   call expect(fl() // name // ' Begin', vb)
   endsubroutine window_at

   function begin_table(k, columns, flags, sx, sy) result(visible)
   !< `BeginTable`, its ID and result checked, the table's handle kept.
   integer(int32), intent(in) :: k       !< Table.
   integer(int32), intent(in) :: columns !< Columns.
   integer(int32), intent(in) :: flags   !< Flags.
   real(c_float),  intent(in) :: sx, sy  !< Outer size.
   logical                    :: visible !< Begun.

   call expect(fl() // trim(TNAME(k)) // ' ID', ui_get_id(ctx, trim(TNAME(k))))
   visible = ui_begin_table(ctx, trim(TNAME(k)), columns, flags, sx, sy)
   call expect(fl() // trim(TNAME(k)) // ' BeginTable', visible)
   if (visible) tb_handle(k) = ui_current_table(ctx)
   endfunction begin_table

   subroutine end_table(k)
   !< `EndTable`, then the table checked.
   integer(int32), intent(in) :: k !< Table.

   call ui_end_table(ctx)
   call check_table(k)
   call check_cursor(trim(TNAME(k)) // ' EndTable')
   endsubroutine end_table

   subroutine next_row(flags, min_height)
   !< `TableNextRow`.
   integer(int32), intent(in) :: flags      !< Row flags.
   real(c_float),  intent(in) :: min_height !< Minimum height.

   call ui_table_next_row(ctx, flags, min_height)
   call check_cursor('NextRow')
   endsubroutine next_row

   subroutine next_column(where)
   !< `TableNextColumn`, its result checked.
   character(len=*), intent(in) :: where !< Where.
   logical                      :: lb    !< Result.

   lb = ui_table_next_column(ctx)
   call expect(fl() // where // ' NextColumn', lb)
   ncells = ncells + 1_int64
   call check_cursor(where // ' NextColumn')
   endsubroutine next_column

   subroutine set_column(c, where)
   !< `TableSetColumnIndex`, its result checked.
   integer(int32),   intent(in) :: c     !< Column.
   character(len=*), intent(in) :: where !< Where.
   logical                      :: lb    !< Result.

   lb = ui_table_set_column_index(ctx, c)
   call expect(fl() // where // ' SetColumnIndex', lb)
   ncells = ncells + 1_int64
   call check_cursor(where // ' SetColumnIndex')
   endsubroutine set_column

   subroutine headers_row(where)
   !< `TableHeadersRow`.
   character(len=*), intent(in) :: where !< Where.

   call ui_table_headers_row(ctx)
   call check_cursor(where // ' HeadersRow')
   endsubroutine headers_row

   subroutine put_text(text)
   !< `TextUnformatted(text)`, its rect checked.
   character(len=*), intent(in) :: text !< Text.

   call ui_text(ctx, text)
   call item_rect(text)
   endsubroutine put_text

   subroutine put_text_disabled(text)
   !< `TextDisabled("%s", text)`: the text in the disabled colour.
   character(len=*), intent(in) :: text !< Text.

   call ui_push_style_color(ctx, ImGuiCol_Text, ui_color_u32(ctx, ImGuiCol_TextDisabled))
   call ui_text(ctx, text)
   call ui_pop_style_color(ctx, 1_int32)
   call item_rect(text)
   endsubroutine put_text_disabled

   subroutine check_sort(k, where)
   !< `TableGetSortSpecs`: the specs checked, cleared when dirty; the files sorted (table 1).
   integer(int32),   intent(in) :: k     !< Table.
   character(len=*), intent(in) :: where !< Where.
   integer(int32)               :: t, i  !< Table, key.
   logical                      :: desc  !< Descending.

   t = ui_table_get_sort_specs(ctx)
   call expect(fl() // where // ': sort specs', t > 0_int32)
   if (t == 0_int32) return
   nsort = nsort + 1_int32
   call x_sort(where, t)
   associate(tb => ctx%tables(t))
   if (tb%specs_dirty) then
      nsort_dirty = nsort_dirty + 1_int32
      if (k == 6_int32 .and. napi_sorted < size(api_sorted_log)) then
         napi_sorted = napi_sorted + 1_int32 ! the api table's keys: count, then each key's column and direction
         api_sorted_log(napi_sorted) = 100_int32 * tb%specs_count
         do i = 0_int32, min(tb%specs_count, 2_int32) - 1_int32
            api_sorted_log(napi_sorted) = api_sorted_log(napi_sorted) + merge(10_int32, 1_int32, i == 0_int32) * &
                                          (2_int32 * tb%spec_column(i) + tb%spec_direction(i))
         enddo
      endif
      if (k == 1_int32 .and. tb%specs_count > 0_int32) then
         desc = tb%spec_direction(0) == 2_int32
         call sort_files(shown_b, tb%spec_user_id(0), desc)
         if (nsorted < size(sorted_log)) then
            nsorted = nsorted + 1_int32
            sorted_log(nsorted) = 2_int32 * tb%spec_user_id(0) + merge(1_int32, 0_int32, desc)
         endif
      endif
   endif
   tb%specs_dirty = .false.
   endassociate
   call expect(fl() // 'files order', shown_b)
   endsubroutine check_sort

   ! the tables

   subroutine files_table(height)
   !< FIGURE's file dialog table (`draw_entries` of native/figure_files.cpp).
   real(c_float), intent(in)     :: height !< Height.
   type(ui_list_clipper)         :: clip   !< Clipper.
   real(c_float)                 :: atb(2) !< Cursor.
   real(c_float)                 :: fs     !< Font size.
   logical                       :: sb, hb, off !< Step, hit, a disabled row.
   integer(int32)                :: r, i, c, flags !< Row, entry, column, flags.
   integer(c_int32_t)            :: icol, tcol !< Colours.
   character(len=:), allocatable :: nb     !< Column name.

   fs = ctx%font_size
   flags = ior(ior(ior(ImGuiTableFlags_Sortable, ImGuiTableFlags_ScrollY), ior(ImGuiTableFlags_RowBg, &
               ImGuiTableFlags_BordersOuter)), ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_SizingFixedFit))
   if (.not. begin_table(1_int32, 3_int32, flags, 0.0_c_float, height)) return
   call ui_table_setup_scroll_freeze(ctx, 0_int32, 1_int32)
   call ui_table_setup_column(ctx, 'Name', ior(ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_DefaultSort), &
                              0.0_c_float, 0_int32)
   call ui_table_setup_column(ctx, 'Size', ImGuiTableColumnFlags_WidthFixed, 5.5_c_float * fs, 1_int32)
   call ui_table_setup_column(ctx, 'Modified', ImGuiTableColumnFlags_WidthFixed, 8.0_c_float * fs, 2_int32)
   call next_row(ImGuiTableRowFlags_Headers, 0.0_c_float)
   do c = 0_int32, 2_int32
      call set_column(c, 'files header')
      nb = ui_table_get_column_name(ctx, c)
      call expect(fl() // 'files column name ' // itoa(c), nb)
      call ui_table_header(ctx, nb)
      call item_rect('files header ' // nb)
   enddo
   call check_sort(1_int32, 'files')
   icol = ui_color_u32(ctx, ImGuiCol_PlotLines)
   tcol = ui_color_u32(ctx, ImGuiCol_Text)
   call ui_clipper_begin(clip, ctx, NFILES)
   do
      sb = ui_clipper_step(clip, ctx)
      call expect(fl() // 'files clipper step', [merge(1_int32, 0_int32, sb), clip%display_start, clip%display_end])
      if (.not. sb) exit
      nclip_steps = nclip_steps + 1_int32
      do r = clip%display_start, clip%display_end - 1_int32
         i = shown_b(r + 1_int32)
         off = mod(i, 9_int32) == 4_int32
         call next_row(0_int32, 0.0_c_float)
         call set_column(0_int32, 'files row')
         call ui_push_id_int(ctx, r)
         if (off) call ui_begin_disabled(ctx, .true.)
         atb = ui_get_cursor_screen_pos(ctx)
         call expect(fl() // 'files row cursor', atb)
         hb = ui_selectable(ctx, '##entry', sel_b == i, ior(ImGuiSelectableFlags_SpanAllColumns, &
                                                             ImGuiSelectableFlags_AllowDoubleClick))
         call expect(fl() // 'files row ' // itoa(r + 1_int32), hb)
         call item_rect('row ' // itoa(r + 1_int32))
         call ui_add_text(ctx, atb(1), atb(2), merge(icol, tcol, ffolder(i)), merge('D', 'F', ffolder(i)))
         call ui_add_text(ctx, atb(1) + 1.6_c_float * fs, atb(2), tcol, trim(fname(i)))
         if (off) call ui_end_disabled(ctx)
         if (hb) then
            sel_b = i
            npicked = npicked + 1_int32
            call expect(fl() // 'files double click', ui_is_mouse_double_clicked(ctx, 0_int32))
            if (ui_is_mouse_double_clicked(ctx, 0_int32)) ndouble = ndouble + 1_int32
         endif
         call set_column(1_int32, 'files row')
         call put_text_disabled(itoa(fsize(i)) // ' B')
         call set_column(2_int32, 'files row')
         call put_text_disabled(itoa(fdate(i)))
         call ui_pop_id(ctx)
      enddo
   enddo
   call end_table(1_int32)
   endsubroutine files_table

   subroutine policy_table(k)
   !< A sizing policy's table: three columns declared without widths, a headers row, three rows of texts.
   integer(int32), intent(in) :: k     !< Policy (1 to 4).
   integer(int32)              :: flags, r, c !< Flags, row, column.
   character(len=*), parameter :: CELLS(9) = [character(len=14) :: 'x', 'wide text', 'mid', 'a longer one', 'b', &
                                              'cc', 'zz', 'quite wide', 'q'] !< The cells' texts.

   select case (k)
   case (1_int32)
      flags = ior(ImGuiTableFlags_SizingFixedFit, ImGuiTableFlags_NoHostExtendX)
   case (2_int32)
      flags = ImGuiTableFlags_SizingFixedSame
   case (3_int32)
      flags = ImGuiTableFlags_SizingStretchProp
   case default
      flags = ior(ior(ImGuiTableFlags_SizingStretchSame, ImGuiTableFlags_PadOuterX), ImGuiTableFlags_BordersInnerH)
   endselect
   flags = ior(flags, ior(ior(ImGuiTableFlags_BordersV, ImGuiTableFlags_BordersOuter), &
                          ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_RowBg)))
   if (.not. begin_table(k + 1_int32, 3_int32, flags, 0.0_c_float, 0.0_c_float)) return
   call ui_table_setup_column(ctx, 'A', 0_int32, 0.0_c_float, 0_int32)
   call ui_table_setup_column(ctx, 'Bb', 0_int32, 0.0_c_float, 0_int32)
   call ui_table_setup_column(ctx, 'Ccc', 0_int32, 0.0_c_float, 0_int32)
   call headers_row(trim(TNAME(k + 1_int32)))
   do r = 1_int32, 3_int32
      do c = 1_int32, 3_int32
         call next_column(trim(TNAME(k + 1_int32)))
         call put_text(trim(CELLS(mod(3_int32 * (r - 1_int32) + c + k, 9_int32) + 1_int32)))
      enddo
   enddo
   call end_table(k + 1_int32)
   if (k == 3_int32 .and. frame_now == 1_int32) then ! SizingStretchProp's first frame: every auto width is 0
      do c = 0_int32, 2_int32
         if (transfer(ctx%tables(tb_handle(4))%columns(c)%stretch_weight, 0_int32) == transfer(1.0_c_float, 0_int32)) &
            npatch = npatch + 1_int32
      enddo
   endif
   endsubroutine policy_table

   subroutine api_table(f)
   !< The table `ig_begin_table` builds: borders, row background, resizable, sortable (several keys, tristate),
   !< hideable, reorderable, the hovered column highlighted; row and cell colours; columns hidden and shown.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: flags, r, c, hb !< Flags, row, column, hovered column.
   integer(c_int32_t)         :: col !< A colour.
   character(len=*), parameter :: ROWS(4, 5) = reshape([character(len=10) :: &
      'alfa', '1.5', 'm', 'first', 'beta', '22.25', 'km', 'second', 'gamma', '0.125', 's', 'iii', &
      'delta', '7', 'kg', 'iv', 'epsilon', '31.0', 'N', 'v'], [4, 5]) !< Cells (no lowercase `h`).

   flags = ior(ior(ior(ImGuiTableFlags_Borders, ImGuiTableFlags_RowBg), ior(ImGuiTableFlags_Resizable, &
               ImGuiTableFlags_Sortable)), ior(ior(ImGuiTableFlags_Hideable, ImGuiTableFlags_Reorderable), &
               ior(ior(ImGuiTableFlags_SortMulti, ImGuiTableFlags_SortTristate), ImGuiTableFlags_HighlightHoveredColumn)))
   if (.not. begin_table(6_int32, 4_int32, flags, 0.0_c_float, 0.0_c_float)) return
   call ui_table_setup_column(ctx, 'Key', ImGuiTableColumnFlags_WidthStretch, 1.0_c_float, 10_int32)
   call ui_table_setup_column(ctx, 'Value', ior(ImGuiTableColumnFlags_WidthStretch, &
                              ImGuiTableColumnFlags_PreferSortDescending), 2.0_c_float, 11_int32)
   call ui_table_setup_column(ctx, 'Unit', ior(ImGuiTableColumnFlags_WidthFixed, ImGuiTableColumnFlags_NoHide), &
                              40.0_c_float, 12_int32)
   call ui_table_setup_column(ctx, 'Note', ior(ImGuiTableColumnFlags_WidthStretch, ImGuiTableColumnFlags_DefaultHide), &
                              1.0_c_float, 13_int32)
   if (f == 124_int32 .or. f == 176_int32) call ui_table_set_column_enabled(ctx, 1_int32, .false.)
   if (f == 140_int32) call ui_table_set_column_enabled(ctx, 3_int32, .true.)
   if (f == 150_int32) call ui_table_set_column_enabled(ctx, 1_int32, .true.)
   call headers_row('api')
   do c = 0_int32, 3_int32
      call expect(fl() // 'api header flags ' // itoa(c), ui_table_get_column_flags(ctx, c))
   enddo
   call expect(fl() // 'api column flags past the last', ui_table_get_column_flags(ctx, 4_int32))
   call check_sort(6_int32, 'api')
   do r = 1_int32, 5_int32
      call next_row(0_int32, 0.0_c_float)
      if (r == 2_int32) then
         col = ui_color_u32(ctx, ImGuiCol_CheckMark, 0.35_c_float)
         call ui_table_set_bg_color(ctx, ImGuiTableBgTarget_RowBg1, col)
      endif
      do c = 1_int32, 4_int32
         call next_column('api')
         if (r == 4_int32 .and. c == 2_int32) then
            col = ui_color_u32(ctx, ImGuiCol_PlotLines, 0.5_c_float)
            call ui_table_set_bg_color(ctx, ImGuiTableBgTarget_CellBg, col, 1_int32)
         endif
         call put_text(trim(ROWS(c, r)))
      enddo
   enddo
   hb = ui_table_get_hovered_column(ctx)
   call expect(fl() // 'api hovered column', hb)
   if (hb >= 0_int32) nhovered = nhovered + 1_int32
   call end_table(6_int32)
   endsubroutine api_table

   subroutine scroll_table()
   !< A table scrolling on both axes, a column and a row frozen, its rows through a list clipper.
   type(ui_list_clipper)        :: clip   !< Clipper.
   integer(int32)               :: flags, r, c !< Flags, row, column.
   logical                      :: sb     !< Step.

   flags = ior(ior(ior(ImGuiTableFlags_ScrollX, ImGuiTableFlags_ScrollY), ior(ImGuiTableFlags_Borders, &
               ImGuiTableFlags_RowBg)), ior(ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_Reorderable), &
               ImGuiTableFlags_SizingFixedFit))
   if (.not. begin_table(7_int32, 8_int32, flags, 0.0_c_float, 0.0_c_float)) return
   call ui_table_setup_scroll_freeze(ctx, 1_int32, 1_int32)
   do c = 0_int32, 7_int32
      call ui_table_setup_column(ctx, 'C' // itoa(c), ImGuiTableColumnFlags_WidthFixed, 70.0_c_float, 0_int32)
   enddo
   call headers_row('scroll')
   call ui_clipper_begin(clip, ctx, NSCROLL)
   do
      sb = ui_clipper_step(clip, ctx)
      call expect(fl() // 'scroll clipper step', [merge(1_int32, 0_int32, sb), clip%display_start, clip%display_end])
      if (.not. sb) exit
      nclip_steps = nclip_steps + 1_int32
      do r = clip%display_start, clip%display_end - 1_int32
         call next_row(0_int32, 0.0_c_float)
         do c = 0_int32, 7_int32
            call next_column('scroll')
            call put_text('R' // itoa(r) // ' c' // itoa(c))
         enddo
      enddo
   enddo
   associate(tb => ctx%tables(tb_handle(7)))
   if (tb%freeze_rows_count > 0_int32 .and. tb%freeze_columns_count > 0_int32) nfrozen = nfrozen + 1_int32
   endassociate
   call end_table(7_int32)
   endsubroutine scroll_table

   ! the tables' data checked

   subroutine check_table(k)
   !< B's table after EndTable: its fields and columns' (`x_table`), the counters of its states.
   integer(int32), intent(in) :: k !< Table.
   integer(int32)             :: t !< Table.

   t = tb_handle(k)
   if (t == 0_int32) then
      call fail('frame ' // itoa(frame_now) // ' ' // trim(TNAME(k)) // ': a table is missing')
      return
   endif
   ntables = ntables + 1_int64
   call x_table(k)
   associate(tb => ctx%tables(t))
   if (tb%resized_column >= 0_int32) nresized = nresized + 1_int32
   if (tb%is_context_popup_open) nmenu = nmenu + 1_int32
   if (tb%reorder_column >= 0_int32 .and. ctx%active_id /= 0_int32) nreorder = nreorder + 1_int32
   endassociate
   endsubroutine check_table

   function table_f32(tb, off) result(v)
   !< B's table float field at Dear ImGui's offset.
   type(ui_table), intent(in) :: tb  !< Table.
   integer(int32), intent(in) :: off !< Offset.
   real(c_float)              :: v   !< Value.

   select case (off)
   case (124) ; v = tb%row_pos_y1
   case (128) ; v = tb%row_pos_y2
   case (172) ; v = tb%border_x1
   case (176) ; v = tb%border_x2
   case (188) ; v = tb%min_column_width
   case (192) ; v = tb%outer_padding_x
   case (196) ; v = tb%cell_padding_x
   case (200) ; v = tb%cell_spacing_x1
   case (204) ; v = tb%cell_spacing_x2
   case (212) ; v = tb%columns_given_width
   case (216) ; v = tb%columns_auto_fit_width
   case (220) ; v = tb%columns_stretch_sum_weights
   case (224) ; v = tb%resized_column_next_width
   case (232) ; v = tb%ref_scale
   case (244:256) ; v = tb%outer_rect((off - 244) / 4 + 1)
   case (260:272) ; v = tb%inner_rect((off - 260) / 4 + 1)
   case (276:288) ; v = tb%work_rect((off - 276) / 4 + 1)
   case (292:304) ; v = tb%inner_clip_rect((off - 292) / 4 + 1)
   case (308:320) ; v = tb%bg_clip_rect((off - 308) / 4 + 1)
   case (324:336) ; v = tb%bg0_clip_rect_for_draw_cmd((off - 324) / 4 + 1)
   case (340:352) ; v = tb%bg2_clip_rect_for_draw_cmd((off - 340) / 4 + 1)
   case (356:368) ; v = tb%host_clip_rect((off - 356) / 4 + 1)
   case (436) ; v = tb%instances(0)%last_outer_height
   case (440) ; v = tb%instances(0)%last_top_headers_row_height
   case (444) ; v = tb%instances(0)%last_frozen_height
   case default ; v = -12345.0_c_float
   endselect
   endfunction table_f32

   function table_i32(tb, off) result(v)
   !< B's table int field at Dear ImGui's offset.
   type(ui_table), intent(in) :: tb  !< Table.
   integer(int32), intent(in) :: off !< Offset.
   integer(int32)             :: v   !< Value.

   select case (off)
   case (4) ; v = tb%flags
   case (108) ; v = tb%columns_count
   case (112) ; v = tb%current_row
   case (116) ; v = tb%current_column
   case (152) ; v = tb%row_bg_color_counter
   case (448) ; v = tb%instances(0)%hovered_row_last
   case default ; v = -12345_int32
   endselect
   endfunction table_i32

   function table_i16(tb, off) result(v)
   !< B's table short field at Dear ImGui's offset.
   type(ui_table), intent(in) :: tb  !< Table.
   integer(int32), intent(in) :: off !< Offset.
   integer(int32)             :: v   !< Value.

   select case (off)
   case (516) ; v = tb%sort_specs_count
   case (518) ; v = tb%columns_enabled_count
   case (520) ; v = tb%columns_enabled_fixed_count
   case (522) ; v = tb%decl_columns_count
   case (526) ; v = tb%hovered_column_body
   case (528) ; v = tb%hovered_column_border
   case (530) ; v = tb%highlight_column_header
   case (532) ; v = tb%auto_fit_single_column
   case (534) ; v = tb%resized_column
   case (536) ; v = tb%last_resized_column
   case (538) ; v = tb%held_header_column
   case (542) ; v = tb%reorder_column
   case (544) ; v = tb%reorder_column_dst_order
   case (546) ; v = tb%left_most_enabled_column
   case (548) ; v = tb%right_most_enabled_column
   case (550) ; v = tb%left_most_stretched_column
   case (552) ; v = tb%right_most_stretched_column
   case (556) ; v = tb%freeze_rows_request
   case (558) ; v = tb%freeze_rows_count
   case (560) ; v = tb%freeze_columns_request
   case (562) ; v = tb%freeze_columns_count
   case (566) ; v = tb%dummy_draw_channel
   case (568) ; v = tb%bg2_draw_channel_current
   case (570) ; v = tb%bg2_draw_channel_unfrozen
   case default ; v = -12345_int32
   endselect
   endfunction table_i16

   function table_bool(tb, off) result(v)
   !< B's table bool field at Dear ImGui's offset.
   type(ui_table), intent(in) :: tb  !< Table.
   integer(int32), intent(in) :: off !< Offset.
   logical                    :: v   !< Value.

   select case (off)
   case (573) ; v = tb%is_layout_locked
   case (579) ; v = tb%is_using_headers
   case (589) ; v = tb%is_unfrozen_rows
   case (584) ; v = tb%is_default_display_order
   case (585) ; v = tb%is_default_visibility
   case (580) ; v = tb%is_context_popup_open
   case default ; v = .false.
   endselect
   endfunction table_bool

   function column_f32(col, off) result(v)
   !< B's column float field at Dear ImGui's offset.
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32),        intent(in) :: off !< Offset.
   real(c_float)                     :: v   !< Value.

   select case (off)
   case (4) ; v = col%width_given
   case (8) ; v = col%min_x
   case (12) ; v = col%max_x
   case (16) ; v = col%width_request
   case (20) ; v = col%width_auto
   case (24) ; v = col%width_max
   case (28) ; v = col%stretch_weight
   case (32) ; v = col%init_stretch_weight_or_width
   case (36:48) ; v = col%clip_rect((off - 36) / 4 + 1)
   case (60) ; v = col%work_min_x
   case (64) ; v = col%work_max_x
   case (68) ; v = col%item_width
   case (72) ; v = col%content_max_x_frozen
   case (76) ; v = col%content_max_x_unfrozen
   case (80) ; v = col%content_max_x_headers_used
   case (84) ; v = col%content_max_x_headers_ideal
   case default ; v = -12345.0_c_float
   endselect
   endfunction column_f32

   function column_i32(col, off) result(v)
   !< B's column int field at Dear ImGui's offset.
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32),        intent(in) :: off !< Offset.
   integer(int32)                    :: v   !< Value.

   select case (off)
   case (0) ; v = col%flags
   case (52) ; v = col%id
   case (56) ; v = col%user_data
   case default ; v = -12345_int32
   endselect
   endfunction column_i32

   function column_i16(col, off) result(v)
   !< B's column short field at Dear ImGui's offset.
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32),        intent(in) :: off !< Offset.
   integer(int32)                    :: v   !< Value.

   select case (off)
   case (90) ; v = col%display_order
   case (92) ; v = col%index_within_enabled_set
   case (94) ; v = col%prev_enabled_column
   case (96) ; v = col%next_enabled_column
   case (98) ; v = col%sort_order
   case (100) ; v = col%draw_channel_current
   case (102) ; v = col%draw_channel_frozen
   case (104) ; v = col%draw_channel_unfrozen
   case default ; v = -12345_int32
   endselect
   endfunction column_i16

   function column_byte(col, off) result(v)
   !< B's column byte field at Dear ImGui's offset (bools, the bit fields' bytes).
   type(ui_table_column), intent(in) :: col !< Column.
   integer(int32),        intent(in) :: off !< Offset.
   integer(int32)                    :: v   !< Value.

   select case (off)
   case (106) ; v = merge(1_int32, 0_int32, col%is_enabled)
   case (107) ; v = merge(1_int32, 0_int32, col%is_user_enabled)
   case (108) ; v = merge(1_int32, 0_int32, col%is_user_enabled_next_frame)
   case (109) ; v = merge(1_int32, 0_int32, col%is_visible_x)
   case (110) ; v = merge(1_int32, 0_int32, col%is_visible_y)
   case (111) ; v = merge(1_int32, 0_int32, col%is_request_output)
   case (112) ; v = merge(1_int32, 0_int32, col%is_skip_items)
   case (114) ; v = iand(col%nav_layer_current, 255_int32)
   case (115) ; v = ior(iand(col%auto_fit_queue, 15_int32), ishft(iand(col%cannot_skip_items_queue, 15_int32), 4))
   case (116) ; v = ior(iand(col%sort_direction, 3_int32), ishft(iand(col%sort_directions_avail_count, 3_int32), 2))
   case default ; v = -12345_int32
   endselect
   endfunction column_byte

   subroutine item_rect(label)
   !< The last item's rect and hover checked; the rect recorded for the script.
   character(len=*), intent(in) :: label !< The item.

   nitems = nitems + 1_int64
   call expect(fl() // label // ': item', [ui_is_item_hovered(ctx)], ctx%last_item_rect)
   call record(label, ctx%last_item_rect)
   endsubroutine item_rect

   subroutine check_cursor(where)
   !< The cursor's position checked.
   character(len=*), intent(in) :: where !< Where.
   real(c_float)                :: pb(2) !< Position.

   pb = ui_get_cursor_pos(ctx)
   call expect(fl() // where // ': cursor', pb)
   endsubroutine check_cursor

   ! settings

   function table_sections(text) result(s)
   !< The `[Table]` sections of an ini text, without their session date lines (`LastUsed=`).
   character(len=*), intent(in)  :: text !< Ini text.
   character(len=:), allocatable :: s    !< Sections.
   integer(int32)                :: p, q !< Line bounds.
   logical                       :: in_table !< In a table section.

   s = ''
   in_table = .false.
   p = 1_int32
   do while (p <= len(text, kind=int32))
      q = index(text(p:), new_line('a'), kind=int32)
      if (q == 0_int32) then
         q = len(text, kind=int32)
      else
         q = p + q - 2_int32
      endif
      if (q >= p) then
         if (text(p:p) == '[') in_table = index(text(p:q), '[Table]') == 1
         if (in_table) then
            if (index(text(p:q), 'LastUsed=') /= 1) s = s // text(p:q) // new_line('a')
         endif
      endif
      p = q + 2_int32
   enddo
   endfunction table_sections

   pure function count_sections(text) result(n)
   !< The sections of an ini text.
   character(len=*), intent(in) :: text !< Text.
   integer(int32)               :: n    !< Sections.
   integer(int32)               :: i    !< Counter.

   n = 0_int32
   do i = 1_int32, len(text, kind=int32) - 6_int32
      if (text(i:i + 6_int32) == '[Table]') n = n + 1_int32
   enddo
   endfunction count_sections

   subroutine check_ini()
   !< The `[Table]` sections of the context's ini text.
   character(len=:), allocatable :: tb_text, btxt !< Texts.

   call ui_settings_save(ctx, btxt)
   tb_text = table_sections(btxt)
   nini = nini + count_sections(tb_text)
   call expect(fl() // '[Table] settings', tb_text)
   if (len(tb_text) == 0) call fail('frame ' // itoa(frame_now) // ': no [Table] settings')
   if (frame_now == NF) write(output_unit, '(2A)') 'figure_test_ui_table: B [Table] settings:' // new_line('a'), tb_text
   endsubroutine check_ini

   subroutine load_ini()
   !< The context loads its own ini text (its windows and tables), a table's width and another's order changed (the
   !< tables reload their settings at their next Begin).
   character(len=:), allocatable :: text, edited !< Texts.
   integer(int32)                :: p             !< Position.

   call ui_settings_save(ctx, text)
   edited = text
   p = index(edited, 'Width=')
   if (p > 0) edited = edited(1:p + 5) // '61' // edited(p + 6 + verify(edited(p + 6:), '0123456789') - 1:)
   p = index(edited, 'Order=1', back=.true.)
   if (p > 0) edited = edited(1:p + 5) // '2' // edited(p + 7:)
   call ui_settings_load(ctx, edited)
   if (edited == text) call fail('the loaded ini text is not edited')
   call expect('ini loaded: [Table] sections', table_sections(edited))
   endsubroutine load_ini

   subroutine check_figure_ini()
   !< FIGURE's INI of the tables' settings read back into B: the `[Table]` text as before.
   character(len=:), allocatable :: before, after, fig, btxt !< Texts.
   integer(int32)                :: st                       !< Status.

   call ui_settings_save(ctx, btxt)
   before = table_sections(btxt)
   call ui_settings_save_string(ctx, fig)
   call ui_settings_load_string(ctx, fig, st)
   if (st /= 0_int32) call fail('FIGURE''s INI not read back: status ' // itoa(st))
   call ui_settings_save(ctx, btxt)
   after = table_sections(btxt)
   if (before /= after) then
      call fail('the [Table] settings after FIGURE''s INI read back differ')
      write(output_unit, '(A)') before, after
   endif
   if (index(fig, '[table.') == 0) call fail('FIGURE''s INI has no table section')
   write(output_unit, '(2A)') 'figure_test_ui_table: FIGURE''s INI:' // new_line('a'), fig
   endsubroutine check_figure_ini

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

   subroutine e_pos(x, y)
   !< A mouse move.
   real(c_float), intent(in) :: x !< Abscissa.
   real(c_float), intent(in) :: y !< Ordinate.

   call io_add_mouse_pos(ctx%io, x, y)
   endsubroutine e_pos

   subroutine e_wheel(x, y)
   !< A wheel event.
   real(c_float), intent(in) :: x !< Horizontal steps.
   real(c_float), intent(in) :: y !< Vertical steps.

   call io_add_mouse_wheel(ctx%io, x, y)
   endsubroutine e_wheel

   subroutine e_btn2(button, down)
   !< A button event (0 left, 1 right).
   integer(int32), intent(in) :: button !< Button.
   logical,        intent(in) :: down   !< Pressed.

   call io_add_mouse_button(ctx%io, button, down)
   endsubroutine e_btn2

   subroutine e_shift(down)
   !< The Shift modifier.
   logical, intent(in) :: down !< Pressed.

   call io_add_key(ctx%io, int(ImGuiMod_Shift, int32), down)
   endsubroutine e_shift

   subroutine fail(msg)
   !< A failure of the test's own (the first ones printed).
   character(len=*), intent(in) :: msg !< Message.

   nfail = nfail + 1_int32
   if (nprint < 40_int32) write(output_unit, '(2A)') 'figure_test_ui_table: FAIL ', msg
   nprint = nprint + 1_int32
   endsubroutine fail

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=16)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   ! the recorded checks' helpers

   function fl() result(s)
   !< The labels' prefix of the frame being built: `f<frame> `.
   character(len=:), allocatable :: s !< Prefix.

   s = 'f' // itoa(frame_now) // ' '
   endfunction fl

   subroutine x_table(k)
   !< B's table `k` after EndTable checked: its fields (floats as their bit patterns) in `ImGuiTable`'s order
   !< (`<table>: table`), then each column's (`<table>: column <c>`).
   integer(int32), intent(in) :: k        !< Table.
   integer(int32)             :: tv(85)   !< The table's values.
   integer(int32)             :: cv(40)   !< A column's values.
   integer(int32)             :: t, i, c, n, off !< Table, counters, offset.

   t = tb_handle(k)
   if (t == 0_int32) return
   associate(tb => ctx%tables(t))
   n = 0_int32
   do i = 1_int32, size(TF32, kind=int32)
      n = n + 1_int32
      tv(n) = transfer(table_f32(tb, TF32(i)), 0_int32)
   enddo
   do i = 1_int32, size(TI32, kind=int32)
      n = n + 1_int32
      tv(n) = table_i32(tb, TI32(i))
   enddo
   do i = 1_int32, size(TI16, kind=int32)
      n = n + 1_int32
      tv(n) = table_i16(tb, TI16(i))
   enddo
   do i = 1_int32, size(TBOOL, kind=int32)
      n = n + 1_int32
      tv(n) = merge(1_int32, 0_int32, table_bool(tb, TBOOL(i)))
   enddo
   call expect(fl() // trim(TNAME(k)) // ': table', tv(1:n))
   do c = 0_int32, tb%columns_count - 1_int32
      associate(col => tb%columns(c))
      n = 0_int32
      do i = 1_int32, size(CF32, kind=int32)
         n = n + 1_int32
         cv(n) = transfer(column_f32(col, CF32(i)), 0_int32)
      enddo
      do i = 1_int32, size(CI32, kind=int32)
         n = n + 1_int32
         cv(n) = column_i32(col, CI32(i))
      enddo
      do i = 1_int32, size(CI16, kind=int32)
         off = CI16(i)
         n = n + 1_int32
         cv(n) = column_i16(col, off)
         if (off >= 100_int32) cv(n) = iand(cv(n), 65535_int32) ! draw channels: unsigned shorts, -1 as 65535
      enddo
      do i = 1_int32, size(CBYTE, kind=int32)
         n = n + 1_int32
         cv(n) = column_byte(col, CBYTE(i))
      enddo
      call expect(fl() // trim(TNAME(k)) // ': column ' // itoa(c), cv(1:n))
      endassociate
   enddo
   endassociate
   endsubroutine x_table

   subroutine x_sort(where, t)
   !< B's sort specs of table `t` checked: count, dirty, then each key's user ID, column, direction and order.
   character(len=*), intent(in) :: where    !< Where.
   integer(int32),   intent(in) :: t        !< B's table.
   integer(int32)               :: v(2 + 4 * 16) !< Values.
   integer(int32)               :: i, n     !< Key, values.

   associate(tb => ctx%tables(t))
   v(1) = tb%specs_count
   v(2) = merge(1_int32, 0_int32, tb%specs_dirty)
   n = 2_int32
   do i = 0_int32, min(tb%specs_count, 16_int32) - 1_int32
      v(n + 1_int32:n + 4_int32) = [tb%spec_user_id(i), tb%spec_column(i), tb%spec_direction(i), tb%spec_order(i)]
      n = n + 4_int32
   enddo
   endassociate
   call expect(fl() // where // ': sort keys', v(1:n))
   endsubroutine x_sort
endmodule figure_test_ui_table_state

program figure_test_ui_table
!< figure_test_ui_table, the Fortran core's tables and the list clipper in tables, recorded: the tables' data, sort
!< specs, cells, items, lists, picture, settings.
!<
!< szaghi/figure#15 P21, P27 (K12): see figure_test_ui_table_state.
use figure_test_ui_table_state, only : run

implicit none

call run()
endprogram figure_test_ui_table
