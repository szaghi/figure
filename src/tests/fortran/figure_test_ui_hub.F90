!< figure_test_ui_hub_state, figure_test_ui_hub's UI, events and checks.
module figure_test_ui_hub_state
!< figure_test_ui_hub_state, figure_test_ui_hub's UI, events and checks.
!<
!< szaghi/figure#15 G3 H2, implementation B's counterparts of the hub's own logic (figure_ui_hub) against the hub's
!< entries over Dear ImGui (native/figure_native.cpp through figure_c_native), in one program (figure_ui_pop_harness: the
!< same UI on both sides, the frames' draw lists to the bit, the pictures at 0 pixels over threshold 2).
!<
!< The UI: a window `Hub` with a button and a selectable (the last item's status, `fig_last_item`, after each, and once
!< after `fig_mark_last_item_edited`); a child window of 200 rows drawn through a clipper (`fig_clipper_*`, a row kept
!< drawn by `fig_clipper_include`), scrolled by the wheel; a clipper of 50 rows left after its first step
!< (`fig_clipper_delete` ending it); a sortable, hideable table (`fig_table_sort` with its columns not all declared, then
!< each frame; `fig_table_row_color` before a row, on a row, on a cell, a column out of range; `fig_table_column_enabled`
!< hiding and showing a column, a column out of range; `fig_table_hovered_column`), its `Kind` header clicked twice; a
!< table neither sortable nor hideable and the calls outside any table (their codes); a multi-line field over a text
!< (`fig_widget_input_text_multiline` over a text buffer of the hub, `ui_fig_input_text_multiline` over the test's
!< text), clicked, typed into, its text set while it is edited (reloaded keeping the selection), typed into again; the
!< extent of style colours drawn in the window (`fig_drawn_extent`, an unknown name); glyphs of the current font
!< (`fig_test_glyph`: source, pixels, advance, height, FNV-1a hash; not one character). A window `Side` with a button
!< that opens a popup. Each frame begins with the innermost popup's rectangle (`fig_popup_rect`) and windows' rectangles
!< by name (`fig_window_rect`, one missing).
!<
!< Layouts: at F_SAVE both save (`fig_save_layout`: Dear ImGui's ini text; `ui_fig_save_layout`: FIGURE's INI, K8) with
!< comment lines to a file each in the system's temporary directory: the comment lines are the same bytes, the rest is
!< each core's settings text of that moment. The errors of both on the same paths (none, a missing directory, a missing
!< file, a file without a layout) are the same codes. `Side` is then dragged away by its title bar, and at F_LOAD both
!< load their file: the hub applies it before the next frame, B in the frame hook (`ui_fig_apply_layout`, the same
!< place); `Side` is back at its saved place on both.
!<
!< Every answer is compared to the bit (rectangles, heights, codes, flags, texts, hashes).
use, intrinsic :: iso_c_binding, only : c_bool, c_char, c_double, c_f_pointer, c_float, c_int, c_loc, c_long_long, c_null_char, &
                                        c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, output_unit, real64
use figure_c_native, only : fig_clipper_begin, fig_clipper_delete, fig_clipper_include, fig_clipper_new,          &
                            fig_clipper_step, fig_drawn_extent, fig_item_status, fig_last_item, fig_load_layout,   &
                            fig_mark_last_item_edited, fig_popup_rect, fig_save_layout, fig_table_column_enabled, &
                            fig_table_hovered_column, fig_table_row_color, fig_table_sort, fig_test_glyph,        &
                            fig_widget_input_text_multiline, fig_window_rect
use figure_hub_c_ref, only : fig_text_get, fig_text_set
use figure_cimgui, only : im_vec2, igBeginChild_Str, igBeginPopup, igBeginTable, igButton, igEndChild, igEndPopup,     &
                          igEndTable, igOpenPopup_Str, igSaveIniSettingsToMemory, igTableHeadersRow,                  &
                          igTableNextColumn, igTableNextRow, igTableSetupColumn, igTextUnformatted
use figure_cimgui_enums, only : ImGuiChildFlags_Borders, ImGuiTableColumnFlags_DefaultSort, ImGuiTableFlags_Borders, &
                                ImGuiTableFlags_Hideable, ImGuiTableFlags_Resizable, ImGuiTableFlags_RowBg,          &
                                ImGuiTableFlags_Sortable
use figure_ui_clipper, only : ui_list_clipper, ui_clipper_begin, ui_clipper_include_item
use figure_ui_context, only : ui_context
use figure_ui_hub
use figure_ui_io, only : io_add_char
use figure_ui_popup, only : ui_open_popup, ui_begin_popup, ui_end_popup
use figure_ui_settings, only : ui_settings_save_string
use figure_ui_table, only : ui_begin_table, ui_table_setup_column, ui_table_headers_row, ui_table_next_row, &
                            ui_table_next_column, ui_end_table
use figure_ui_widgets, only : ui_text, ui_button
use figure_ui_layout, only : ui_get_window_pos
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
endinterface

integer(int32), parameter :: NF = 60_int32     !< Frames.
integer(int32), parameter :: NROWS = 200_int32 !< Rows of the clipped list.
integer(int32), parameter :: KEEP = 150_int32  !< The row kept drawn (from 1).
integer(int32), parameter :: F_MARK = 6_int32  !< The frame the button is marked edited.
integer(int32), parameter :: F_HIDE = 8_int32  !< The frame a column is hidden.
integer(int32), parameter :: F_SHOW = 12_int32 !< The frame it is shown again.
integer(int32), parameter :: F_SET = 26_int32  !< The frame the field's text is set while it is edited.
integer(int32), parameter :: F_SAVE = 30_int32 !< The frame the layouts are saved.
integer(int32), parameter :: F_LOAD = 44_int32 !< The frame they are loaded.
integer(int32), parameter :: NGLYPH = 6_int32  !< Glyphs asked.
character(len=*), parameter :: GLYPH_TEXT(NGLYPH) = [character(len=2) :: 'a', 'W', ' ', 'k', 'ab', ''] !< ...
integer(int32), parameter :: NCOLOR = 6_int32  !< Colours asked.
character(len=*), parameter :: COLORS(NCOLOR) = [character(len=16) :: 'Button', 'Text', 'FrameBg', 'TableRowBg', &
                                                                    'TableHeaderBg', 'Nope'] !< ...
character(len=*), parameter :: COMMENT = 'figure_test_ui_hub' // new_line('a') // new_line('a') // 'third; line' // &
                                         new_line('a') !< The layouts' comment lines (an empty one, a last newline).

integer(c_int)                :: text_id = 0_c_int  !< The hub's text buffer.
character(len=:), allocatable :: text_b             !< B's text.
integer(int32)                :: gen_b = 0_int32    !< B's text's generation.
integer(int32)                :: shown_b = 0_int32  !< The generation B's field showed last.
character(len=512)            :: tmpdir = ''        !< The system's temporary directory.
character(len=:), allocatable :: path_g, path_b     !< The layouts' files.
character(len=:), allocatable :: pending_b          !< B's layout to apply between frames.
integer(int32)                :: ncmp = 0_int32     !< Answers compared.
integer(int32)                :: nsteps = 0_int32   !< Clipper steps compared.
integer(int32)                :: nsort_changed = 0_int32 !< Frames a new sort order was reported.
integer(int32)                :: ncodes(0:5) = 0_int32 !< Table codes seen (both agreeing).
integer(int32)                :: npopup = 0_int32   !< Frames with a popup rect found.
integer(int32)                :: nextent = 0_int32  !< Extents found.
integer(int32)                :: nglyph_px = 0_int32 !< Glyphs with pixels.
integer(int32)                :: ntext = 0_int32    !< Frames the texts were compared.
integer(int32)                :: nedited = 0_int32  !< Frames the field reported an edit.
integer(int32)                :: nlayout = 0_int32  !< Layout checks passed.
logical                       :: restored = .false. !< `Side` back at its saved place after the load.
real(c_float)                 :: side_saved(2) = 0.0_c_float !< `Side`'s position when saved.

contains
   subroutine run()
   !< The test.
   logical :: ok !< Passed.

   call temp_paths()
   allocate(character(len=0) :: text_b)
   call h_run('figure_test_ui_hub', NF, inject, script, rendered)
   write(output_unit, '(A,I0,A,I0,A,I0,A,6(1X,I0))') 'figure_test_ui_hub: answers compared ', ncmp, &
      ', clipper steps ', nsteps, ', sort changes ', nsort_changed, ', table codes 0..5', ncodes
   write(output_unit, '(A,I0,A,I0,A,I0,A,I0,A,I0,A,I0,A,L1)') 'figure_test_ui_hub: popup frames ', npopup, &
      ', extents found ', nextent, ', glyphs with pixels ', nglyph_px, ', texts compared ', ntext, ', edits ', &
      nedited, ', layout checks ', nlayout, ', restored ', restored
   ok = h_summary_line(NF) .and. nsteps > 2_int32 * NF .and. nsort_changed >= 3_int32 .and. ncodes(0) > 0_int32 .and. &
        ncodes(1) > 0_int32 .and. ncodes(2) > 0_int32 .and. ncodes(3) > 0_int32 .and. ncodes(4) > 0_int32 .and.      &
        ncodes(5) > 0_int32 .and. npopup > 3_int32 .and. nextent > 0_int32 .and. nglyph_px > 0_int32 .and.           &
        ntext >= NF - 2_int32 .and. nedited >= 3_int32 .and. nlayout == 6_int32 .and. restored
   call remove_file(path_g)
   call remove_file(path_b)
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine click(f, f0)
   !< A left click: pressed at `f0`, released at `f0 + 1`.
   integer(int32), intent(in) :: f  !< Frame.
   integer(int32), intent(in) :: f0 !< Press frame.

   if (f == f0) call h_btn(0_int32, .true.)
   if (f == f0 + 1_int32) call h_btn(0_int32, .false.)
   endsubroutine click

   subroutine typed(c)
   !< A character typed, to both.
   character(len=1), intent(in) :: c !< Character.

   call ImGuiIO_AddInputCharacter(io_ptr, int(iachar(c), c_int))
   call io_add_char(ctx%io, int(iachar(c), int32))
   endsubroutine typed

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   case (3)
      call h_aim('Alpha')
   case (5)
      call h_aim('List', fy=0.5_c_float)
   case (6, 7, 9)
      call h_wheel(0.0_c_float, -2.0_c_float)
   case (10)
      call h_aim('Kind', fx=0.3_c_float)
   case (18)
      call h_aim('Notes', fx=0.3_c_float, fy=0.3_c_float)
   case (21)
      call typed('a')
   case (22)
      call typed('b')
   case (23)
      call typed('c')
   case (28)
      call typed('X')
   case (32) ! `Side`'s title bar (the window at 430, 40)
      call h_pos(460.0_c_float, 48.0_c_float)
   case (34, 35, 36)
      call h_pos(460.0_c_float + 20.0_c_float * real(f - 33_int32, c_float), &
                 48.0_c_float + 25.0_c_float * real(f - 33_int32, c_float))
   case (39)
      call h_aim('Open')
   case (50)
      call h_pos(780.0_c_float, 580.0_c_float)
   endselect
   call click(f, 11_int32)  ! the Kind header: sorted by it
   call click(f, 14_int32)  ! again: descending
   call click(f, 19_int32)  ! into the field
   call click(f, 40_int32)  ! the popup opened
   call click(f, 51_int32)  ! outside: the popup closed
   if (f == 33_int32) call h_btn(0_int32, .true.)  ! `Side` dragged by its title bar
   if (f == 37_int32) call h_btn(0_int32, .false.)
   endsubroutine inject

   subroutine rendered(f)
   !< After B's frame `f`: B's layout applied where the hub applies its (before the next frame).
   integer(int32), intent(in) :: f !< Frame.

   if (f == F_LOAD .and. allocated(pending_b)) then
      call ui_fig_apply_layout(ctx, pending_b)
      deallocate(pending_b)
   endif
   endsubroutine rendered

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`, on both sides.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: vg, vb !< Begin's results.

   call rects()
   call outside_tables()
   call h_both_window('Hub', 10.0_c_float, 30.0_c_float, 400.0_c_float, 560.0_c_float, vg, vb)
   if (vb) call hub_window(f)
   call h_both_end()
   call h_both_window('Side', 430.0_c_float, 40.0_c_float, 220.0_c_float, 140.0_c_float, vg, vb)
   if (vb) call side_window(f)
   call h_both_end()
   if (f == F_SAVE) call save_layouts()
   if (f == F_SAVE + 1_int32) call layout_errors()
   if (f == F_LOAD) call load_layouts()
   endsubroutine script

   subroutine hub_window(f)
   !< The window `Hub`.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: k !< Counter.

   if (h_both_button('Alpha')) continue
   if (f == F_MARK) then
      call fig_mark_last_item_edited()
      call ui_fig_mark_last_item_edited(ctx)
   endif
   call last_item('Alpha')
   if (h_both_sel('Beta')) continue
   call last_item('Beta')
   call clipped_list()
   call clipper_left_early()
   if (h_both_button('After')) continue
   call sortable_table(f)
   call plain_table()
   call notes(f)
   do k = 1_int32, NCOLOR
      call extent(trim(COLORS(k)))
   enddo
   call extent('Text ') ! a name compared whole: refused
   if (mod(f, 10_int32) == 5_int32) then
      do k = 1_int32, NGLYPH
         call glyph(trim(GLYPH_TEXT(k)))
      enddo
   endif
   endsubroutine hub_window

   subroutine side_window(f)
   !< The window `Side`: a text, a button opening a popup, the popup.
   integer(int32), intent(in) :: f      !< Frame.
   logical                    :: og, ob !< Results.
   real(c_float)              :: p(2)   !< B's position.

   p = ui_get_window_pos(ctx)
   if (f == F_SAVE) side_saved = p
   if (f == F_LOAD + 2_int32) restored = all(p == side_saved)
   call h_window_cmp('Side')
   call h_both_text('Side text')
   if (h_both_button('Open')) then
      og = logical(igOpenPopup_Str('Menu' // c_null_char, 0_c_int))
      call ui_open_popup(ctx, 'Menu')
   endif
   og = logical(igBeginPopup('Menu' // c_null_char, 0_c_int))
   ob = ui_begin_popup(ctx, 'Menu')
   call h_check_l('BeginPopup(Menu)', og, ob)
   if (ob) then
      if (h_both_sel('First')) continue
      if (h_both_sel('Second')) continue
      call igEndPopup()
      call ui_end_popup(ctx)
   endif
   endsubroutine side_window

   ! the last item

   subroutine last_item(label)
   !< The status of the item drawn last, on both sides.
   character(len=*), intent(in) :: label !< The item.
   type(fig_item_status)        :: g     !< The hub's.
   type(ui_fig_item_status)     :: b     !< B's.
   integer(c_int)               :: st    !< The hub's status.

   st = fig_last_item(g)
   b = ui_fig_last_item(ctx)
   call cmp_i(label // ' status', int(st, int32), UI_FIG_OK)
   call cmp_l(label // ' hovered', g%hovered /= 0_c_int, b%hovered)
   call cmp_l(label // ' active', g%active /= 0_c_int, b%active)
   call cmp_l(label // ' focused', g%focused /= 0_c_int, b%focused)
   call cmp_l(label // ' visible', g%visible /= 0_c_int, b%visible)
   call cmp_l(label // ' activated', g%activated /= 0_c_int, b%activated)
   call cmp_l(label // ' edited', g%edited /= 0_c_int, b%edited)
   call cmp_l(label // ' deactivated', g%deactivated /= 0_c_int, b%deactivated)
   call cmp_l(label // ' deactivated_after_edit', g%deactivated_after_edit /= 0_c_int, b%deactivated_after_edit)
   call cmp_l(label // ' toggled_open', g%toggled_open /= 0_c_int, b%toggled_open)
   call cmp_l(label // ' clicked(1)', g%clicked(1) /= 0_c_int, b%clicked(1))
   call cmp_l(label // ' clicked(2)', g%clicked(2) /= 0_c_int, b%clicked(2))
   call cmp_l(label // ' clicked(3)', g%clicked(3) /= 0_c_int, b%clicked(3))
   call cmp_l(label // ' double_clicked(1)', g%double_clicked(1) /= 0_c_int, b%double_clicked(1))
   call cmp_l(label // ' double_clicked(2)', g%double_clicked(2) /= 0_c_int, b%double_clicked(2))
   call cmp_l(label // ' double_clicked(3)', g%double_clicked(3) /= 0_c_int, b%double_clicked(3))
   call cmp_d(label // ' rect x', g%rect(1), b%rect(1))
   call cmp_d(label // ' rect y', g%rect(2), b%rect(2))
   call cmp_d(label // ' rect w', g%rect(3), b%rect(3))
   call cmp_d(label // ' rect h', g%rect(4), b%rect(4))
   endsubroutine last_item

   ! clippers

   subroutine clipped_list()
   !< A child window of NROWS rows drawn through a clipper, row KEEP kept drawn.
   logical               :: vg, vb        !< BeginChild's results.
   type(c_ptr)           :: cg            !< The hub's clipper.
   type(ui_list_clipper) :: cb            !< B's.
   integer(c_int)        :: fg, lg        !< The hub's rows.
   integer(int32)        :: fb, lb, i     !< B's rows, a row.
   real(c_double)        :: hg            !< The hub's row height.
   real(real64)          :: hb            !< B's.
   logical               :: mg, mb        !< More rows.
   character(len=16)     :: row           !< A row's text.

   vg = logical(igBeginChild_Str('List' // c_null_char, im_vec2(0.0_c_float, 110.0_c_float), &
                                 int(ImGuiChildFlags_Borders, c_int), 0_c_int))
   vb = ui_begin_child(ctx, 'List', 0.0_c_float, 110.0_c_float, int(ImGuiChildFlags_Borders, int32))
   call h_check_l('BeginChild(List)', vg, vb)
   call h_record('List', ctx%windows(ctx%current_window)%inner_rect)
   cg = fig_clipper_new()
   call fig_clipper_begin(cg, int(NROWS, c_int), -1.0_c_double)
   call fig_clipper_include(cg, int(KEEP, c_int) - 1_c_int)
   call ui_clipper_begin(cb, ctx, NROWS, -1.0_c_float)
   call ui_clipper_include_item(cb, KEEP - 1_int32)
   fg = 0_c_int
   lg = 0_c_int
   fb = 0_int32
   lb = 0_int32
   do
      hg = 0.0_c_double
      mg = fig_clipper_step(cg, fg, lg, hg) == 1_c_int
      mb = ui_fig_clipper_step(ctx, cb, fb, lb, hb)
      call cmp_l('clipper more', mg, mb)
      call cmp_d('clipper height', real(hg, real64), hb)
      if (.not. (mg .and. mb)) exit
      nsteps = nsteps + 1_int32
      call cmp_i('clipper first', int(fg, int32), fb)
      call cmp_i('clipper last', int(lg, int32), lb)
      do i = fb, lb
         write(row, '(A,I0)') 'Row ', i
         call igTextUnformatted(trim(row) // c_null_char, c_null_ptr)
         call ui_text(ctx, trim(row))
      enddo
   enddo
   call fig_clipper_delete(cg)
   call ui_fig_clipper_end(ctx, cb)
   call igEndChild()
   call ui_end_child(ctx)
   endsubroutine clipped_list

   subroutine clipper_left_early()
   !< A clipper of 50 rows, of a given height, left after its first step: deleting it ends it (the cursor past them).
   type(c_ptr)           :: cg     !< The hub's clipper.
   type(ui_list_clipper) :: cb     !< B's.
   integer(c_int)        :: fg, lg !< The hub's rows.
   integer(int32)        :: fb, lb !< B's rows.
   real(c_double)        :: hg     !< The hub's row height.
   real(real64)          :: hb     !< B's.
   logical               :: mg, mb !< More rows.

   cg = fig_clipper_new()
   call fig_clipper_begin(cg, 50_c_int, 3.0_c_double)
   call ui_clipper_begin(cb, ctx, 50_int32, 3.0_c_float)
   fg = 0_c_int
   lg = 0_c_int
   fb = 0_int32
   lb = 0_int32
   mg = fig_clipper_step(cg, fg, lg, hg) == 1_c_int
   mb = ui_fig_clipper_step(ctx, cb, fb, lb, hb)
   call cmp_l('early more', mg, mb)
   call cmp_d('early height', real(hg, real64), hb)
   call cmp_i('early first', int(fg, int32), fb)
   call cmp_i('early last', int(lg, int32), lb)
   nsteps = nsteps + 1_int32
   call fig_clipper_delete(cg)
   call ui_fig_clipper_end(ctx, cb)
   call ui_fig_clipper_end(ctx, cb) ! a second end does nothing
   endsubroutine clipper_left_early

   ! tables

   subroutine sortable_table(f)
   !< A sortable, hideable table of three columns and five rows, its codes compared.
   integer(int32), intent(in) :: f       !< Frame.
   logical                    :: vg, vb  !< BeginTable's results.
   integer(int32)             :: flags   !< Its flags.
   integer(int32)             :: r, c    !< Row, column.
   character(len=16)          :: cell    !< A cell's text.

   flags = ior(ior(ImGuiTableFlags_Sortable, ImGuiTableFlags_Hideable), &
               ior(ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_Borders), ImGuiTableFlags_RowBg))
   vg = logical(igBeginTable('Grid' // c_null_char, 3_c_int, int(flags, c_int), im_vec2(0.0_c_float, 0.0_c_float), &
                             0.0_c_float))
   vb = ui_begin_table(ctx, 'Grid', 3_int32, flags)
   call h_check_l('BeginTable(Grid)', vg, vb)
   if (.not. vb) return
   call igTableSetupColumn('Name' // c_null_char, int(ImGuiTableColumnFlags_DefaultSort, c_int), 0.0_c_float, 0_c_int)
   call ui_table_setup_column(ctx, 'Name', ImGuiTableColumnFlags_DefaultSort)
   call sort('sort, one column declared', .false.)
   call igTableSetupColumn('Size' // c_null_char, 0_c_int, 0.0_c_float, 0_c_int)
   call ui_table_setup_column(ctx, 'Size')
   call igTableSetupColumn('Kind' // c_null_char, 0_c_int, 0.0_c_float, 0_c_int)
   call ui_table_setup_column(ctx, 'Kind')
   call row_color('before a row', 0_int32)
   call igTableHeadersRow()
   call ui_table_headers_row(ctx)
   call h_record('Kind', ctx%last_item_rect)
   call sort('sort', .true.)
   call hovered('hovered column, headers')
   if (f == F_HIDE) call column_enabled('hide Size', 2_int32, .false.)
   if (f == F_SHOW) call column_enabled('show Size', 2_int32, .true.)
   call column_enabled('column 9', 9_int32, .true.)
   do r = 1_int32, 5_int32
      call igTableNextRow(0_c_int, 0.0_c_float)
      call ui_table_next_row(ctx)
      if (r == 2_int32) call row_color('row 2', 0_int32)
      if (r == 3_int32) call row_color('row 3, cell 2', 2_int32)
      if (r == 4_int32) call row_color('row 4, column 7', 7_int32)
      do c = 1_int32, 3_int32
         vg = logical(igTableNextColumn())
         vb = ui_table_next_column(ctx)
         call h_check_l('TableNextColumn', vg, vb)
         write(cell, '(A,I0,A,I0)') 'c', r, '.', c
         call igTextUnformatted(trim(cell) // c_null_char, c_null_ptr)
         call ui_text(ctx, trim(cell))
      enddo
      call hovered('hovered column, row')
   enddo
   call igEndTable()
   call ui_end_table(ctx)
   endsubroutine sortable_table

   subroutine plain_table()
   !< A table neither sortable nor hideable: the codes of its refusals.
   logical :: vg, vb !< BeginTable's results.

   vg = logical(igBeginTable('Plain' // c_null_char, 1_c_int, 0_c_int, im_vec2(0.0_c_float, 0.0_c_float), 0.0_c_float))
   vb = ui_begin_table(ctx, 'Plain', 1_int32)
   call h_check_l('BeginTable(Plain)', vg, vb)
   if (.not. vb) return
   call sort('plain sort', .false.)
   call column_enabled('plain column', 1_int32, .false.)
   call igTableNextRow(0_c_int, 0.0_c_float)
   call ui_table_next_row(ctx)
   vg = logical(igTableNextColumn())
   vb = ui_table_next_column(ctx)
   call igTextUnformatted('plain' // c_null_char, c_null_ptr)
   call ui_text(ctx, 'plain')
   call hovered('plain hovered')
   call igEndTable()
   call ui_end_table(ctx)
   endsubroutine plain_table

   subroutine outside_tables()
   !< The table calls outside any table (a frame begun, no window but the fallback one).
   call sort('sort outside', .false.)
   call row_color('row colour outside', 0_int32)
   call column_enabled('column outside', 1_int32, .true.)
   call hovered('hovered outside')
   endsubroutine outside_tables

   subroutine sort(what, count)
   !< `fig_table_sort` on both sides.
   character(len=*), intent(in) :: what   !< Where.
   logical,          intent(in) :: count  !< Count a new order.
   integer(c_int)               :: cg, dg, chg, codeg !< The hub's answer.
   integer(int32)               :: cb, codeb          !< B's.
   logical                      :: db, chb            !< B's.

   codeg = fig_table_sort(cg, dg, chg)
   codeb = ui_fig_table_sort(ctx, cb, db, chb)
   call code(what, codeg, codeb)
   call cmp_i(what // ' column', int(cg, int32), cb)
   call cmp_l(what // ' descending', dg /= 0_c_int, db)
   call cmp_l(what // ' changed', chg /= 0_c_int, chb)
   if (count .and. chb .and. chg /= 0_c_int) nsort_changed = nsort_changed + 1_int32
   endsubroutine sort

   subroutine row_color(what, column)
   !< `fig_table_row_color` on both sides.
   character(len=*), intent(in) :: what   !< Where.
   integer(int32),   intent(in) :: column !< 0 the row, else a cell.
   real(real64), parameter      :: RGBA(4) = [0.9_real64, 0.3_real64, 0.2_real64, 0.6_real64] !< A colour.

   call code(what, fig_table_row_color(real(RGBA, c_double), int(column, c_int)), &
             ui_fig_table_row_color(ctx, RGBA, column))
   endsubroutine row_color

   subroutine column_enabled(what, column, enabled)
   !< `fig_table_column_enabled` on both sides.
   character(len=*), intent(in) :: what    !< Where.
   integer(int32),   intent(in) :: column  !< Column.
   logical,          intent(in) :: enabled !< Shown.

   call code(what, fig_table_column_enabled(int(column, c_int), merge(1_c_int, 0_c_int, enabled)), &
             ui_fig_table_column_enabled(ctx, column, enabled))
   endsubroutine column_enabled

   subroutine hovered(what)
   !< `fig_table_hovered_column` on both sides.
   character(len=*), intent(in) :: what !< Where.
   integer(c_int)               :: cg   !< The hub's column.
   integer(int32)               :: cb   !< B's.
   integer(c_int)               :: k    !< The hub's code.

   k = fig_table_hovered_column(cg)
   call code(what, k, ui_fig_table_hovered_column(ctx, cb))
   call cmp_i(what // ' column', int(cg, int32), cb)
   endsubroutine hovered

   subroutine code(what, g, b)
   !< Two codes of a table call equal; counted.
   character(len=*), intent(in) :: what !< Where.
   integer(c_int),   intent(in) :: g    !< The hub's.
   integer(int32),   intent(in) :: b    !< B's.

   call cmp_i(what // ' code', int(g, int32), b)
   if (g == b .and. b >= 0_int32 .and. b <= 5_int32) ncodes(b) = ncodes(b) + 1_int32
   endsubroutine code

   ! the multi-line field

   subroutine notes(f)
   !< The multi-line field over the hub's text buffer and over B's text; the texts compared after it.
   integer(int32), intent(in) :: f      !< Frame.
   character(len=*), parameter :: SET = 'set while edited' !< The text set at F_SET.
   logical                    :: eg, eb !< Edited.
   integer(c_int)             :: st     !< The hub's status.
   character(len=256)         :: buf    !< The hub's text.
   integer(c_long_long)       :: n      !< Its length.

   if (f == F_SET) then
      st = fig_text_set(text_id, SET, int(len(SET), c_long_long))
      text_b = SET
      gen_b = gen_b + 1_int32
   endif
   eg = fig_widget_input_text_multiline(text_id, 'Notes', 5_c_int, 0.0_c_double, 80.0_c_double, 0_c_int) == 1_c_int
   eb = ui_fig_input_text_multiline(ctx, 'Notes', text_b, gen_b, shown_b, 0.0_real64, 80.0_real64, 0_int32)
   call cmp_l('Notes edited', eg, eb)
   if (eg .and. eb) nedited = nedited + 1_int32
   call h_record('Notes', ctx%last_item_rect)
   n = fig_text_get(text_id, buf, int(len(buf), c_long_long))
   ntext = ntext + 1_int32
   if (n /= int(len(text_b), c_long_long)) then
      call h_fail('frame ' // itoa(frame_now) // ' Notes: lengths differ')
   elseif (buf(1:n) /= text_b) then
      call h_fail('frame ' // itoa(frame_now) // ' Notes: texts differ: "' // buf(1:n) // '" B "' // text_b // '"')
   endif
   endsubroutine notes

   ! queries

   subroutine rects()
   !< The innermost popup's rectangle and windows' rectangles by name, as drawn in the last frame.
   real(c_float)  :: rg(4), rb(4) !< Rectangles.
   integer(c_int) :: fg           !< The hub's found flag.
   logical        :: fb           !< B's.
   integer(int32) :: k            !< Window.
   character(len=8), parameter :: NAMES(3) = [character(len=8) :: 'Hub', 'Side', 'Nope'] !< Windows asked.

   rg = -1.0_c_float
   rb = -1.0_c_float
   call cmp_i('popup rect status', int(fig_popup_rect(rg, fg), int32), UI_FIG_OK)
   call ui_fig_popup_rect(ctx, rb, fb)
   call cmp_l('popup found', fg == 1_c_int, fb)
   call cmp_rect('popup rect', rg, rb)
   if (fb) npopup = npopup + 1_int32
   do k = 1_int32, 3_int32
      rg = -1.0_c_float
      rb = -1.0_c_float
      call cmp_i('window rect status', int(fig_window_rect(trim(NAMES(k)), len_trim(NAMES(k), c_int), rg, fg), int32), &
                 UI_FIG_OK)
      call ui_fig_window_rect(ctx, trim(NAMES(k)), rb, fb)
      call cmp_l(trim(NAMES(k)) // ' found', fg == 1_c_int, fb)
      call cmp_rect(trim(NAMES(k)) // ' rect', rg, rb)
   enddo
   endsubroutine rects

   subroutine extent(color)
   !< The extent drawn so far in the current window in a style colour, on both sides.
   character(len=*), intent(in) :: color  !< Colour name.
   real(c_float)                :: rg(4), rb(4) !< Rectangles.
   integer(c_int)               :: fg     !< The hub's found flag.
   logical                      :: fb     !< B's.
   integer(int32)               :: sb     !< B's status.

   rg = -1.0_c_float
   rb = -1.0_c_float
   fg = 0_c_int
   sb = ui_fig_drawn_extent(ctx, color, rb, fb)
   call cmp_i(color // ' extent status', int(fig_drawn_extent(color, len(color, c_int), rg, fg), int32), sb)
   call cmp_l(color // ' extent found', fg == 1_c_int, fb)
   call cmp_rect(color // ' extent', rg, rb)
   if (fb) nextent = nextent + 1_int32
   endsubroutine extent

   subroutine glyph(text)
   !< A glyph of the current font at its size, on both sides (the hub's `plex-sans`, B's current font).
   character(len=*), intent(in) :: text !< One character (or not).
   character(len=64)            :: sg, sb !< Sources.
   integer(c_int)               :: ng, stg !< The hub's source length, status.
   integer(int32)               :: nb, stb !< B's.
   integer(c_long_long)         :: pg, hg  !< The hub's pixels, hash.
   integer(int64)               :: pb, hb  !< B's.
   real(c_double)               :: wg, tg  !< The hub's advance, height.
   real(real64)                 :: wb, tb  !< B's.

   ng = 0_c_int
   pg = 0_c_long_long
   hg = 0_c_long_long
   wg = 0.0_c_double
   tg = 0.0_c_double
   stg = fig_test_glyph(text, len(text, c_int), 'plex-sans', 9_c_int, sg, len(sg, c_int), ng, pg, wg, tg, hg)
   stb = ui_fig_test_glyph(ctx, ctx%font, text, sb, nb, pb, wb, tb, hb)
   call cmp_i('glyph "' // text // '" status', int(stg, int32), stb)
   call cmp_i('glyph "' // text // '" source length', int(ng, int32), nb)
   if (ng == nb .and. ng > 0_c_int) then
      if (sg(1:ng) /= sb(1:nb)) call h_fail('glyph "' // text // '": sources differ ' // sg(1:ng) // ' B ' // sb(1:nb))
   endif
   if (int(pg, int64) /= pb .or. int(hg, int64) /= hb) call h_fail('glyph "' // text // '": pixels or hash differ: ' // &
                                                                   i8toa(int(pg, int64)) // ' ' // i8toa(int(hg, int64)) // &
                                                                   ' B ' // i8toa(pb) // ' ' // i8toa(hb))
   call cmp_d('glyph "' // text // '" advance', real(wg, real64), wb)
   call cmp_d('glyph "' // text // '" height', real(tg, real64), tb)
   ncmp = ncmp + 2_int32
   if (pb > 0_int64) nglyph_px = nglyph_px + 1_int32
   endsubroutine glyph

   ! layouts

   subroutine save_layouts()
   !< Both layouts saved with the same comment lines: the comments' bytes equal, the rest each core's settings text.
   character(len=:), allocatable :: tg, tb   !< The files' texts.
   character(len=:), allocatable :: ini_b    !< B's settings text.
   character(len=:), allocatable :: ini_g    !< Dear ImGui's.
   integer(int32)                :: kg, kb   !< The end of the comment lines.

   call cmp_i('save status', int(fig_save_layout(path_g, len(path_g, c_int), COMMENT, len(COMMENT, c_int)), int32), &
              ui_fig_save_layout(ctx, path_b, COMMENT))
   ini_g = dear_ini()
   call ui_settings_save_string(ctx, ini_b)
   call read_file(path_g, tg)
   call read_file(path_b, tb)
   kg = len(tg, kind=int32) - len(ini_g, kind=int32)
   kb = len(tb, kind=int32) - len(ini_b, kind=int32)
   if (kg < 0_int32 .or. kb < 0_int32) then
      call h_fail('a saved layout is shorter than its settings')
      return
   endif
   call layout_check('comment lines', tg(1:kg) == tb(1:kb) .and. kg == kb)
   call layout_check('comment bytes', tg(1:kg) == '; figure_test_ui_hub' // new_line('a') // '; ' // new_line('a') // &
                                                 '; third; line' // new_line('a'))
   call layout_check('Dear ImGui''s settings follow', tg(kg + 1:) == ini_g)
   call layout_check('B''s settings follow', tb(kb + 1:) == ini_b)
   endsubroutine save_layouts

   subroutine layout_errors()
   !< The same codes for the same bad paths.
   character(len=:), allocatable :: bad    !< A file without a layout.
   character(len=:), allocatable :: nodir  !< A file in a missing directory.
   character(len=:), allocatable :: text   !< B's text read.
   integer(int32)                :: u      !< Unit.

   bad = trim(tmpdir) // '/figure_test_ui_hub_bad.txt'
   nodir = trim(tmpdir) // '/figure_test_ui_hub_no_such_dir/x.ini'
   open(newunit=u, file=bad, status='replace', action='write')
   write(u, '(A)') 'no layout here'
   close(u)
   call cmp_i('save without a path', int(fig_save_layout('', 0_c_int, '', 0_c_int), int32), &
              ui_fig_save_layout(ctx, '', ''))
   call cmp_i('save in a missing directory', int(fig_save_layout(nodir, len(nodir, c_int), '', 0_c_int), int32), &
              ui_fig_save_layout(ctx, nodir, ''))
   call cmp_i('load without a path', int(fig_load_layout('', 0_c_int), int32), ui_fig_load_layout('', text))
   call cmp_i('load a missing file', int(fig_load_layout(path_g // '.none', len(path_g, c_int) + 5_c_int), int32), &
              ui_fig_load_layout(path_b // '.none', text))
   call cmp_i('load a file without a layout', int(fig_load_layout(bad, len(bad, c_int)), int32), &
              ui_fig_load_layout(bad, text))
   call layout_check('the refused texts are not kept', .not. allocated(text))
   call remove_file(bad)
   endsubroutine layout_errors

   subroutine load_layouts()
   !< Both layouts loaded (applied before the next frame).
   call cmp_i('load status', int(fig_load_layout(path_g, len(path_g, c_int)), int32), ui_fig_load_layout(path_b, pending_b))
   call layout_check('B''s layout kept for the frame hook', allocated(pending_b))
   endsubroutine load_layouts

   subroutine layout_check(what, ok)
   !< A layout check.
   character(len=*), intent(in) :: what !< What.
   logical,          intent(in) :: ok   !< Passed.

   if (ok) then
      nlayout = nlayout + 1_int32
   else
      call h_fail('layout: ' // what)
   endif
   endsubroutine layout_check

   function dear_ini() result(s)
   !< Dear ImGui's settings text now (`SaveIniSettingsToMemory`).
   character(len=:), allocatable :: s    !< Text.
   integer(c_size_t), target     :: n    !< Its length.
   type(c_ptr)                   :: p    !< Its bytes.
   character(kind=c_char), pointer :: c(:) !< ...
   integer(int64)                :: i    !< Byte.

   n = 0_c_size_t
   p = igSaveIniSettingsToMemory(c_loc(n))
   allocate(character(len=n) :: s)
   if (n == 0_c_size_t) return
   call c_f_pointer(p, c, [n])
   do i = 1_int64, int(n, int64)
      s(i:i) = c(i)
   enddo
   endfunction dear_ini

   pure function i8toa(i) result(s)
   !< A 64-bit integer as text.
   integer(int64), intent(in)    :: i !< Value.
   character(len=:), allocatable :: s !< Text.
   character(len=24)             :: b !< Buffer.

   write(b, '(I0)') i
   s = trim(b)
   endfunction i8toa

   ! files

   subroutine temp_paths()
   !< The layouts' files in the system's temporary directory (TMPDIR, TEMP, TMP; /tmp otherwise), named per run.
   character(len=512) :: buf   !< A variable's value.
   integer(int32)     :: n, st !< Its length, status.
   integer(int32)     :: dt(8) !< Date and time.
   character(len=32)  :: tag   !< The run's tag.

   call get_environment_variable('TMPDIR', buf, n, st)
   if (st /= 0_int32 .or. n == 0_int32) call get_environment_variable('TEMP', buf, n, st)
   if (st /= 0_int32 .or. n == 0_int32) call get_environment_variable('TMP', buf, n, st)
   tmpdir = '/tmp'
   if (st == 0_int32 .and. n > 0_int32) tmpdir = buf(1:n)
   call date_and_time(values=dt)
   write(tag, '(I0)') ((dt(5) * 60_int32 + dt(6)) * 60_int32 + dt(7)) * 1000_int32 + dt(8)
   path_g = trim(tmpdir) // '/figure_test_ui_hub_' // trim(tag) // '_dear.ini'
   path_b = trim(tmpdir) // '/figure_test_ui_hub_' // trim(tag) // '_b.ini'
   endsubroutine temp_paths

   subroutine read_file(path, text)
   !< A file's bytes ('' if it cannot be read).
   character(len=*),              intent(in)  :: path !< File.
   character(len=:), allocatable, intent(out) :: text !< Its bytes.
   integer(int32)                             :: u, ios !< Unit, status.
   integer(int64)                             :: n    !< Bytes.

   open(newunit=u, file=path, access='stream', form='unformatted', status='old', action='read', iostat=ios)
   if (ios /= 0_int32) then
      allocate(character(len=0) :: text)
      return
   endif
   inquire(unit=u, size=n)
   allocate(character(len=max(n, 0_int64)) :: text)
   if (n > 0_int64) read(u, iostat=ios) text
   close(u)
   endsubroutine read_file

   subroutine remove_file(path)
   !< A file removed (nothing if it does not exist).
   character(len=*), intent(in) :: path !< File.
   integer(int32)               :: u, ios !< Unit, status.

   open(newunit=u, file=path, status='old', iostat=ios)
   if (ios == 0_int32) close(u, status='delete')
   endsubroutine remove_file

   ! comparisons

   subroutine cmp_l(what, g, b)
   !< Two flags equal.
   character(len=*), intent(in) :: what !< What.
   logical,          intent(in) :: g, b !< The hub's, B's.

   ncmp = ncmp + 1_int32
   call h_check_l(what, g, b)
   endsubroutine cmp_l

   subroutine cmp_i(what, g, b)
   !< Two integers equal.
   character(len=*), intent(in) :: what !< What.
   integer(int32),   intent(in) :: g, b !< The hub's, B's.

   ncmp = ncmp + 1_int32
   call h_check_i(what, g, b)
   endsubroutine cmp_i

   subroutine cmp_d(what, g, b)
   !< Two doubles equal to the bit.
   character(len=*), intent(in) :: what !< What.
   real(real64),     intent(in) :: g, b !< The hub's, B's.

   ncmp = ncmp + 1_int32
   if (g /= b) call h_fail('frame ' // itoa(frame_now) // ' ' // what // ' differs (Dear, B) ' // &
                           ftoa(real(g, c_float)) // ' ' // ftoa(real(b, c_float)))
   endsubroutine cmp_d

   subroutine cmp_rect(what, g, b)
   !< Two rectangles equal to the bit.
   character(len=*), intent(in) :: what !< What.
   real(c_float),    intent(in) :: g(4), b(4) !< The hub's, B's.
   integer(int32)               :: k    !< Component.

   do k = 1_int32, 4_int32
      call h_check_f(what, g(k), b(k))
   enddo
   ncmp = ncmp + 1_int32
   endsubroutine cmp_rect

endmodule figure_test_ui_hub_state

program figure_test_ui_hub
!< figure_test_ui_hub, the Fortran core's counterparts of the hub's own logic (figure_ui_hub) against the hub's entries
!< over Dear ImGui.
!<
!< szaghi/figure#15 G3 H2: see figure_test_ui_hub_state.
use figure_test_ui_hub_state, only : run

implicit none

call run()
endprogram figure_test_ui_hub
