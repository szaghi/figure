!< figure_ui_settings, the windows' settings in FIGURE's own INI, read and written by FiNeR, to and from files and strings.
module figure_ui_settings
!< figure_ui_settings, the windows' settings in FIGURE's own INI, read and written by FiNeR, to and from files and strings.
!<
!< szaghi/figure#15 P18, Implementation B of the core; K8: the saved layout is a plain INI of FIGURE's own, read and
!< written by FiNeR (src/third_party/FiNeR), not Dear ImGui's `imgui.ini`. The windows' settings live in the context
!< as entries (figure_ui_window: the position, the full size, collapsed, a child window, by window ID); this module
!< writes them as FIGURE's INI and reads them back, to and from a file (`ui_settings_save_file`,
!< `ui_settings_load_file`) and a string (`ui_settings_save_string`, `ui_settings_load_string`). Dear ImGui's ini
!< text of the same entries stays available (figure_ui_window's `ui_settings_save`, `ui_settings_load`) for the
!< side-by-side tests.
!<
!< The format (`UI_SETTINGS_FORMAT` 1), one `name = value` per line, as FiNeR writes it, each line ended by
!< `new_line('a')` on every system (the file holds `ui_settings_save_string`'s bytes):
!<
!<```ini
!< [figure]
!< format = 1
!< [window.1A2B3C4D]
!< name = Alpha
!< pos = 60.0 42.0
!< size = 250.0 220.0
!< collapsed = F
!< [window.0D4C2B1A]
!< name = Alpha/child_9F86D081
!< pos = 68.0 90.0
!< size = 234.0 80.0
!< collapsed = F
!< child = T
!<```
!<
!< - `[figure]`, first: `format`, the format's version. A text without it, or of another version, is not read
!<   (`UI_SETTINGS_ERR_FORMAT`): Dear ImGui's `imgui.ini` and the layouts of earlier versions are reset (K8).
!< - `[window.XXXXXXXX]`, one per entry: the window's ID (`ImHashStr` of its name: of the part after its last `###`, if
!<   any) as 8 upper-case hexadecimal digits, the key that identifies the entry, as K2's tiling tree (P24) will
!<   identify windows and nodes; `name`, the name the entry was made with (its text form only: with Dear ImGui's ini
!<   text it is written back, and an ID read here is never recomputed from it); `pos` and `size`, two `real(c_float)`
!<   values each in the shortest decimal form that reads back to the same bits (FiNeR's and PENF's), as the windows
!<   have them (not truncated to Dear ImGui's 16-bit integers; -0.0 keeps its sign only where the compiler writes it,
!<   ifx needs `-assume minus0`, and subnormals survive only where they are not flushed to zero, nvfortran needs
!<   `-Mnoflushz -Mnodaz`); `collapsed`; `child = T` for a child window's entry (written only then). In `name`, `%`,
!<   `;` (FiNeR's inline comment), control characters and a leading blank are written as `%XX` (two hexadecimal
!<   digits) and read back.
!< - Reading: an entry is found by its ID or created (Dear ImGui's `ReadOpen`: cleared first), its keys set, and the
!<   entries read are applied to the windows that exist (`ApplyAll`); a window created later reads its entry at
!<   creation (`ApplyWindowSettings`). A known key that does not read as its type (or `pos`, `size` without two values)
!<   is ignored. Entries not in the text are left as they are.
!< - `[table.XXXXXXXX]`, one per table entry (P21, figure_ui_table_core's `[Table]` entries): the table's ID as above;
!<   `columns`, its columns' count; `saved`, the `ImGuiTableFlags` of what the entry saves (Dear ImGui's `SaveFlags`:
!<   `Resizable` widths, `Reorderable` orders, `Hideable` visibility, `Sortable` sort keys); `ref_scale`, the font size
!<   the widths were taken at (`RefScale`, 0: none); `last_used`, the session date (0: none); then one value per column,
!<   in the columns' order: `id` (the label's ID, as a signed 32-bit integer), `width` (a fixed column's width or a
!<   stretched one's weight, to the bit), `stretch` (1: a weight), `order` (display order), `visible` (-1: not saved, 0,
!<   1), `sort_order` (-1: none) and `sort_direction` (`ImGuiSortDirection`). Read, an entry is created or recycled as
!<   Dear ImGui's `TableSettingsHandler_ReadOpen` does and every table reloads its settings at its next Begin
!<   (`ApplyAll`); a key with a count of values other than `columns` is ignored.
!< - `[dock.XXXXXXXX]`, one per dock node (P24, K2's tiling tree: figure_ui_dock's `ui_dock_settings_*`), the trees'
!<   roots in the order of their IDs, each tree depth first (a parent before its children): the node's ID as above;
!<   `parent`, its parent's ID (8 hexadecimal digits, `00000000` for a root); `axis`, a split node's axis (0 x, 1 y, -1 a
!<   leaf); `flags`, its saved `ImGuiDockNodeFlags` (`DockSpace`, `CentralNode`, `NoTabBar`, `HiddenTabBar`, ...);
!<   `selected`, a leaf's selected tab (a window's `TabId`, 8 hexadecimal digits); `pos`, `size`, `size_ref` as the
!<   windows' (two values each, to the bit). A window section docked has `dock_id` (its node's ID, 8 hexadecimal
!<   digits) and `dock_order` (its tab's order, -1: none). Read, the nodes are cleared first (the windows that exist
!<   undocked, their dock IDs cleared: the docking handler's `ReadInitFn`, `DockSettingsHandler_ClearAll`), then
!<   rebuilt once the windows' entries are applied (the windows docked again where their `dock_id`s name: Dear ImGui's
!<   `DockSettingsHandler_ApplyAll`); a node whose parent was not read before it is a root.
!< - Kept: every other section and every other key of a window section (FiNeR's values: trimmed, without inline
!<   comments) are kept in the context (`ctx%settings_extra`) and written back with the next save, after the windows'
!<   entries, so that sections of later versions or of the application survive a save; each read replaces them.
!<   Comments are not kept. A repeated section is read once, as its first occurrence (FiNeR finds sections by name).
!<
!< Saving gathers the windows' values into their entries first (`WindowSettingsHandler_WriteAll`) and stops the dirty
!< timer (a save is no longer due), as Dear ImGui's `SaveIniSettingsToMemory`.
!< FiNeR allocates while loading and saving only; nothing here runs per frame. `ui_settings_set_file` is Dear ImGui's
!< `io.IniFilename` (FIGURE's `fig_set_ini_file`): the file is read when it is set (Dear ImGui reads it at the first
!< frame), and the frame saves the settings to it `io.IniSavingRate` seconds after a change (figure_ui_window's
!< `ui_new_frame` through `ctx%settings_save_hook`) instead of setting `want_save_ini`; without a file the program is
!< told by `want_save_ini` and saves with these procedures when it wants.
!<
!< `ui_settings_clear` is Dear ImGui's `ClearIniSettings` (FIGURE's `apply_layout` clears before it loads a layout):
!< every handler's `ClearAllFn`, the windows' entries (`WindowSettingsHandler_ClearAll`), the tables'
!< (`TableSettingsHandler_ClearAll`), the dock nodes' with the nodes themselves (`DockSettingsHandler_ClearAll`:
!< `DockContextClearNodes(0, true)`), and the kept sections and keys (`ctx%settings_extra`, as `SettingsIniData`).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64
use finer, only : file_ini
use figure_ui_context, only : ui_context
use figure_ui_window, only : ui_settings_gather, ui_settings_open, ui_settings_apply_all
use figure_ui_table_core, only : ui_table_settings_create, ui_table_settings_apply_all
use figure_ui_dock_data, only : ui_dock_node_settings
use figure_ui_dock, only : ui_dock_settings_count, ui_dock_settings_get, ui_dock_settings_clear, ui_dock_settings_add, &
                           ui_dock_settings_apply

implicit none
private
public :: ui_settings_save_file, ui_settings_load_file, ui_settings_save_string, ui_settings_load_string
public :: ui_settings_set_file, ui_settings_clear
public :: UI_SETTINGS_FORMAT, UI_SETTINGS_ERR_READ, UI_SETTINGS_ERR_FORMAT, UI_SETTINGS_ERR_WRITE

integer(int32), parameter :: UI_SETTINGS_FORMAT = 1_int32     !< The format's version, `[figure] format`.
integer(int32), parameter :: UI_SETTINGS_ERR_READ = 1_int32   !< Status: the file or the text could not be read.
integer(int32), parameter :: UI_SETTINGS_ERR_FORMAT = 2_int32 !< Status: not FIGURE's INI, or of another format.
integer(int32), parameter :: UI_SETTINGS_ERR_WRITE = 3_int32  !< Status: the file could not be written.
character(len=*), parameter :: SEC_FIGURE = 'figure'          !< The format's section.
character(len=*), parameter :: KEY_FORMAT = 'format'          !< The format's key.
character(len=*), parameter :: SEC_WINDOW = 'window.'         !< A window entry's section prefix.
character(len=*), parameter :: SEC_TABLE = 'table.'           !< A table entry's section prefix (P21).
character(len=*), parameter :: SEC_DOCK = 'dock.'             !< A dock node's section prefix (P24).
character(len=*), parameter :: HEX = '0123456789ABCDEF'       !< Hexadecimal digits.

contains
   ! public

   subroutine ui_settings_save_file(ctx, filename, stat)
   !< The settings written to a file as FIGURE's INI: `ui_settings_save_string`'s bytes, as a stream. Not FiNeR's
   !< `save`, whose formatted records gfortran ends with CR LF on Windows: the file is the same on every system.
   type(ui_context),         intent(inout) :: ctx      !< Context.
   character(len=*),         intent(in)    :: filename !< File.
   integer(int32), optional, intent(out)   :: stat     !< 0, or `UI_SETTINGS_ERR_WRITE`.
   character(len=:), allocatable           :: text     !< INI text.
   integer(int32)                          :: u, ios   !< Unit, status of the first open, write or close that failed.
   integer(int32)                          :: ios2     !< Status of a flush after a failed write (not reported).

   call ui_settings_save_string(ctx, text)
   open(newunit=u, file=filename, access='stream', form='unformatted', status='replace', action='write', iostat=ios)
   if (ios == 0_int32) then
      write(u, iostat=ios) text
      if (ios == 0_int32) then
         flush(u, iostat=ios) ! nvfortran: a close that cannot write its bytes frees its buffer twice (#21)
      else
         flush(u, iostat=ios2)
      endif
      if (ios == 0_int32) then
         close(u, iostat=ios)
      else
         close(u) ! the write error is the one reported
      endif
   endif
   if (present(stat)) stat = merge(0_int32, UI_SETTINGS_ERR_WRITE, ios == 0_int32)
   endsubroutine ui_settings_save_file

   subroutine ui_settings_save_string(ctx, text)
   !< The settings as FIGURE's INI text, the bytes `ui_settings_save_file` writes (lines ended by `new_line`).
   type(ui_context),              intent(inout) :: ctx  !< Context.
   character(len=:), allocatable, intent(out)   :: text !< INI text.
   type(file_ini)                               :: fini !< The INI.

   call build_ini(ctx, fini)
   call ini_text(fini, text)
   call fini%free()
   endsubroutine ui_settings_save_string

   subroutine ui_settings_load_file(ctx, filename, stat)
   !< The settings read from a file of FIGURE's INI (by FiNeR's `load`), applied to the windows that exist.
   type(ui_context),         intent(inout) :: ctx      !< Context.
   character(len=*),         intent(in)    :: filename !< File.
   integer(int32), optional, intent(out)   :: stat     !< 0, `UI_SETTINGS_ERR_READ` or `UI_SETTINGS_ERR_FORMAT`.
   type(file_ini)                          :: fini     !< The INI.
   integer(int32)                          :: err      !< FiNeR's status.
   integer(int32)                          :: st       !< Status.

   call fini%load(filename=filename, error=err)
   st = UI_SETTINGS_ERR_READ
   if (err == 0_int32) call read_ini(ctx, fini, st)
   call fini%free()
   if (present(stat)) stat = st
   endsubroutine ui_settings_load_file

   subroutine ui_settings_load_string(ctx, text, stat)
   !< The settings read from FIGURE's INI text (by FiNeR's `load`), applied to the windows that exist.
   type(ui_context),         intent(inout) :: ctx  !< Context.
   character(len=*),         intent(in)    :: text !< INI text.
   integer(int32), optional, intent(out)   :: stat !< 0, `UI_SETTINGS_ERR_READ` or `UI_SETTINGS_ERR_FORMAT`.
   type(file_ini)                          :: fini !< The INI.
   integer(int32)                          :: err  !< FiNeR's status.
   integer(int32)                          :: st   !< Status.

   call fini%load(source=text, error=err)
   st = UI_SETTINGS_ERR_READ
   if (err == 0_int32) call read_ini(ctx, fini, st)
   call fini%free()
   if (present(stat)) stat = st
   endsubroutine ui_settings_load_string

   subroutine ui_settings_clear(ctx)
   !< `ClearIniSettings`: the settings forgotten, the handlers' `ClearAllFn` in Dear ImGui's order: the windows' entries
   !< (each window's reference to its entry dropped), the tables' (likewise), the dock nodes' settings and the nodes
   !< (the docked windows undocked, the settings' references cleared); the kept sections and keys too.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: k   !< Window, table.

   ctx%settings_extra = ''
   do k = 1_int32, ctx%n_windows ! WindowSettingsHandler_ClearAll
      ctx%windows(k)%settings = 0_int32
   enddo
   ctx%n_settings = 0_int32
   do k = 1_int32, ctx%n_tables ! TableSettingsHandler_ClearAll
      ctx%tables(k)%settings_offset = -1_int32
   enddo
   ctx%n_table_settings = 0_int32
   call ui_dock_settings_clear(ctx) ! DockSettingsHandler_ClearAll
   endsubroutine ui_settings_clear

   subroutine ui_settings_set_file(ctx, filename, stat)
   !< `io.IniFilename` (FIGURE's `fig_set_ini_file`): the settings file, read now if it exists, then saved by the
   !< frame `io.IniSavingRate` seconds after a change. An empty name unsets it (the program is told by `want_save_ini`).
   type(ui_context),         intent(inout) :: ctx      !< Context.
   character(len=*),         intent(in)    :: filename !< File (empty: none).
   integer(int32), optional, intent(out)   :: stat     !< 0 (also: no file yet), or the status of its reading.
   character(len=:), allocatable           :: fname    !< File, a copy (not part of `ctx` while it is changed).
   logical                                 :: found    !< The file exists.
   integer(int32)                          :: st       !< Status.

   st = 0_int32
   if (len_trim(filename) == 0) then
      if (allocated(ctx%settings_file)) deallocate(ctx%settings_file)
      ctx%settings_save_hook => null()
   else
      fname = trim(filename)
      ctx%settings_file = fname
      ctx%settings_save_hook => save_hook
      inquire(file=fname, exist=found)
      if (found) call ui_settings_load_file(ctx, fname, st)
   endif
   if (present(stat)) stat = st
   endsubroutine ui_settings_set_file

   ! private

   subroutine save_hook(ctx)
   !< `SaveIniSettingsToDisk(io.IniFilename)`: the frame's save to the settings file (its failure ignored, as Dear
   !< ImGui's; the program can save again with `ui_settings_save_file` and read the status).
   type(ui_context), intent(inout) :: ctx   !< Context.
   character(len=:), allocatable   :: fname !< File, a copy.

   if (.not. allocated(ctx%settings_file)) return
   fname = ctx%settings_file
   call ui_settings_save_file(ctx, fname)
   endsubroutine save_hook

   subroutine build_ini(ctx, fini)
   !< FIGURE's INI of the context's settings: the windows' values gathered into their entries, the format's section,
   !< one section per entry, then the sections and keys kept from the last read.
   type(ui_context), intent(inout) :: ctx      !< Context.
   type(file_ini),   intent(inout) :: fini     !< The INI.
   type(file_ini)                  :: extra    !< The kept sections and keys.
   character(len=:), allocatable   :: pairs(:) !< A key and its value.
   character(len=:), allocatable   :: sec      !< Section name.
   character(len=:), allocatable   :: value    !< A value.
   real(c_float)                   :: v2(2)    !< A pair of values.
   integer(int32)                  :: s        !< Entry, section.
   integer(int32)                  :: err      !< FiNeR's status.

   ctx%settings_dirty_timer = 0.0_c_float ! saved: no longer dirty (Dear ImGui's SaveIniSettingsToMemory)
   call ui_settings_gather(ctx, .false.)
   call fini%initialize()
   call fini%add(section_name=SEC_FIGURE, option_name=KEY_FORMAT, val=UI_SETTINGS_FORMAT)
   do s = 1_int32, ctx%n_settings
      sec = window_section(ctx%settings_id(s))
      value = escape(trim(ctx%settings_name(s))) ! named: nvfortran 26.9 passes a deferred-length function result
      call fini%add(section_name=sec, option_name='name', val=value) ! to a class(*) dummy with a wrong length
      v2(1) = ctx%settings_pos(1, s)
      v2(2) = ctx%settings_pos(2, s)
      call fini%add(section_name=sec, option_name='pos', val=v2)
      v2(1) = ctx%settings_size(1, s)
      v2(2) = ctx%settings_size(2, s)
      call fini%add(section_name=sec, option_name='size', val=v2)
      call fini%add(section_name=sec, option_name='collapsed', val=ctx%settings_collapsed(s))
      if (ctx%settings_is_child(s)) call fini%add(section_name=sec, option_name='child', val=.true.)
      if (ctx%settings_dock_id(s) /= 0_int32) then ! P24
         value = window_section(ctx%settings_dock_id(s))
         value = value(len(SEC_WINDOW) + 1:)
         call fini%add(section_name=sec, option_name='dock_id', val=value)
         call fini%add(section_name=sec, option_name='dock_order', val=ctx%settings_dock_order(s))
      endif
   enddo
   call build_tables(ctx, fini)
   call build_docks(ctx, fini)
   if (.not. allocated(ctx%settings_extra)) return
   if (len(ctx%settings_extra) == 0) return
   call extra%load(source=ctx%settings_extra, error=err)
   if (err /= 0_int32) return
   do s = 1_int32, extra%sections_number()
      sec = extra%section(s)
      do while (extra%loop(section_name=sec, option_pairs=pairs))
         value = trim(pairs(2))
         call fini%add(section_name=sec, option_name=trim(pairs(1)), val=value)
      enddo
   enddo
   call extra%free()
   endsubroutine build_ini

   subroutine ini_text(fini, text)
   !< An INI as text, line by line as FiNeR's `save` writes it to a file (FiNeR saves to units only): `[section]`
   !< (none for the unnamed section first), then `name = value`.
   type(file_ini),                intent(inout) :: fini     !< The INI.
   character(len=:), allocatable, intent(out)   :: text     !< Text.
   character(len=:), allocatable                :: pairs(:) !< A key and its value.
   character(len=:), allocatable                :: sec      !< Section name.
   integer(int32)                               :: s        !< Section.

   text = ''
   do s = 1_int32, fini%sections_number()
      sec = fini%section(s)
      if (s > 1_int32 .or. len(sec) > 0) text = text // '[' // sec // ']' // new_line('a')
      do while (fini%loop(section_name=sec, option_pairs=pairs))
         text = text // trim(pairs(1)) // ' = ' // trim(pairs(2)) // new_line('a')
      enddo
   enddo
   endsubroutine ini_text

   subroutine read_ini(ctx, fini, stat)
   !< FIGURE's INI read into the context's entries (`ReadOpen`, `ReadLine`), the other sections and keys kept, the
   !< entries read applied to the windows that exist (`ApplyAll`).
   type(ui_context), intent(inout) :: ctx      !< Context.
   type(file_ini),   intent(inout) :: fini     !< The INI loaded.
   integer(int32),   intent(out)   :: stat     !< 0 or `UI_SETTINGS_ERR_FORMAT`.
   character(len=:), allocatable   :: pairs(:) !< A key and its value.
   character(len=:), allocatable   :: sec      !< Section name.
   character(len=:), allocatable   :: name     !< Entry's name.
   character(len=:), allocatable   :: extra    !< Kept sections and keys, INI text.
   character(len=:), allocatable   :: kept     !< Kept keys of one section, INI lines.
   character(len=:), allocatable   :: key      !< A key.
   real(c_float)                   :: v2(2)    !< A pair of values.
   logical                         :: flag     !< A logical value.
   integer(int32)                  :: fmt      !< Format's version.
   integer(int32)                  :: id       !< Window ID.
   integer(int32)                  :: k        !< Section.
   integer(int32)                  :: s        !< Entry.
   integer(int32)                  :: err      !< FiNeR's status.

   stat = UI_SETTINGS_ERR_FORMAT
   fmt = 0_int32
   call fini%get(section_name=SEC_FIGURE, option_name=KEY_FORMAT, val=fmt, error=err)
   if (err /= 0_int32 .or. fmt /= UI_SETTINGS_FORMAT) return
   stat = 0_int32
   extra = ''
   call ui_dock_settings_clear(ctx) ! P24: DockSettingsHandler_ClearAll
   do k = 1_int32, fini%sections_number()
      sec = fini%section(k)
      if (fini%index(section_name=sec) /= k) cycle ! a repeated section: read as its first occurrence
      kept = ''
      if (sec == SEC_FIGURE) then
         do while (fini%loop(section_name=sec, option_pairs=pairs))
            if (trim(pairs(1)) /= KEY_FORMAT) kept = kept // trim(pairs(1)) // ' = ' // trim(pairs(2)) // new_line('a')
         enddo
      elseif (table_id(sec, id)) then
         call read_table(ctx, fini, sec, id, kept)
      elseif (dock_id(sec, id)) then
         call read_dock(ctx, fini, sec, id, kept)
      elseif (window_id(sec, id)) then
         name = ''
         call fini%get_string(section_name=sec, option_name='name', val=name, error=err)
         s = ui_settings_open(ctx, unescape(name), id)
         if (fini%count_values(section_name=sec, option_name='pos') == 2_int32) then
            call fini%get(section_name=sec, option_name='pos', val=v2, error=err)
            if (err == 0_int32) then
               ctx%settings_pos(1, s) = v2(1)
               ctx%settings_pos(2, s) = v2(2)
            endif
         endif
         if (fini%count_values(section_name=sec, option_name='size') == 2_int32) then
            call fini%get(section_name=sec, option_name='size', val=v2, error=err)
            if (err == 0_int32) then
               ctx%settings_size(1, s) = v2(1)
               ctx%settings_size(2, s) = v2(2)
            endif
         endif
         flag = .false.
         call fini%get(section_name=sec, option_name='collapsed', val=flag, error=err)
         if (err == 0_int32) ctx%settings_collapsed(s) = flag
         flag = .false.
         call fini%get(section_name=sec, option_name='child', val=flag, error=err)
         if (err == 0_int32) ctx%settings_is_child(s) = flag
         name = ''
         call fini%get_string(section_name=sec, option_name='dock_id', val=name, error=err) ! P24
         if (err == 0_int32) then
            if (window_id(SEC_WINDOW // trim(name), id)) ctx%settings_dock_id(s) = id
         endif
         fmt = -1_int32
         call fini%get(section_name=sec, option_name='dock_order', val=fmt, error=err)
         if (err == 0_int32) ctx%settings_dock_order(s) = fmt
         do while (fini%loop(section_name=sec, option_pairs=pairs))
            key = trim(pairs(1))
            if (key == 'name' .or. key == 'pos' .or. key == 'size' .or. key == 'collapsed' .or. key == 'child' .or. &
                key == 'dock_id' .or. key == 'dock_order') cycle
            kept = kept // key // ' = ' // trim(pairs(2)) // new_line('a')
         enddo
      else
         do while (fini%loop(section_name=sec, option_pairs=pairs))
            kept = kept // trim(pairs(1)) // ' = ' // trim(pairs(2)) // new_line('a')
         enddo
      endif
      if (len(kept) == 0) cycle
      if (k == 1_int32 .and. len(sec) == 0) then ! the unnamed section, first: no header
         extra = kept // extra
      else
         extra = extra // '[' // sec // ']' // new_line('a') // kept
      endif
   enddo
   ctx%settings_extra = extra
   call ui_settings_apply_all(ctx)
   call ui_table_settings_apply_all(ctx)
   call ui_dock_settings_apply(ctx) ! P24: DockSettingsHandler_ApplyAll
   endsubroutine read_ini

   subroutine build_docks(ctx, fini)
   !< The dock nodes' sections (P24): the trees' roots in the order of their IDs, each tree depth first.
   type(ui_context), intent(inout) :: ctx   !< Context.
   type(file_ini),   intent(inout) :: fini  !< The INI.
   type(ui_dock_node_settings)     :: rec   !< A node.
   character(len=:), allocatable   :: sec   !< Section name.
   character(len=:), allocatable   :: value !< A value.
   real(c_float)                   :: v2(2) !< A pair of values.
   integer(int32)                  :: k     !< Node.

   do k = 1_int32, ui_dock_settings_count(ctx)
      rec = ui_dock_settings_get(ctx, k)
      value = window_section(rec%id)
      sec = SEC_DOCK // value(len(SEC_WINDOW) + 1:)
      value = window_section(rec%parent_id)
      value = value(len(SEC_WINDOW) + 1:)
      call fini%add(section_name=sec, option_name='parent', val=value)
      call fini%add(section_name=sec, option_name='axis', val=rec%split_axis)
      call fini%add(section_name=sec, option_name='flags', val=rec%flags)
      value = window_section(rec%selected_tab_id)
      value = value(len(SEC_WINDOW) + 1:)
      call fini%add(section_name=sec, option_name='selected', val=value)
      v2 = rec%pos
      call fini%add(section_name=sec, option_name='pos', val=v2)
      v2 = rec%size
      call fini%add(section_name=sec, option_name='size', val=v2)
      v2 = rec%size_ref
      call fini%add(section_name=sec, option_name='size_ref', val=v2)
   enddo
   endsubroutine build_docks

   subroutine read_dock(ctx, fini, sec, id, kept)
   !< A dock node's section read (P24: `DockSettingsHandler_ReadLine`), its other keys kept.
   type(ui_context),              intent(inout) :: ctx      !< Context.
   type(file_ini),                intent(inout) :: fini     !< The INI loaded.
   character(len=*),              intent(in)    :: sec      !< Section name.
   integer(int32),                intent(in)    :: id       !< Node ID.
   character(len=:), allocatable, intent(inout) :: kept     !< Kept keys of the section.
   type(ui_dock_node_settings)                  :: rec      !< The node.
   character(len=:), allocatable                :: pairs(:) !< A key and its value.
   character(len=:), allocatable                :: value    !< A value.
   character(len=:), allocatable                :: key      !< A key.
   real(c_float)                                :: v2(2)    !< A pair of values.
   integer(int32)                               :: i        !< A value.
   integer(int32)                               :: err      !< FiNeR's status.

   rec%id = id
   value = ''
   call fini%get_string(section_name=sec, option_name='parent', val=value, error=err)
   if (err == 0_int32) then
      if (window_id(SEC_WINDOW // trim(value), i)) rec%parent_id = i
   endif
   value = ''
   call fini%get_string(section_name=sec, option_name='selected', val=value, error=err)
   if (err == 0_int32) then
      if (window_id(SEC_WINDOW // trim(value), i)) rec%selected_tab_id = i
   endif
   i = -1_int32
   call fini%get(section_name=sec, option_name='axis', val=i, error=err)
   if (err == 0_int32) rec%split_axis = i
   i = 0_int32
   call fini%get(section_name=sec, option_name='flags', val=i, error=err)
   if (err == 0_int32) rec%flags = i
   if (fini%count_values(section_name=sec, option_name='pos') == 2_int32) then
      call fini%get(section_name=sec, option_name='pos', val=v2, error=err)
      if (err == 0_int32) rec%pos = v2
   endif
   if (fini%count_values(section_name=sec, option_name='size') == 2_int32) then
      call fini%get(section_name=sec, option_name='size', val=v2, error=err)
      if (err == 0_int32) rec%size = v2
   endif
   if (fini%count_values(section_name=sec, option_name='size_ref') == 2_int32) then
      call fini%get(section_name=sec, option_name='size_ref', val=v2, error=err)
      if (err == 0_int32) rec%size_ref = v2
   endif
   call ui_dock_settings_add(ctx, rec)
   do while (fini%loop(section_name=sec, option_pairs=pairs))
      key = trim(pairs(1))
      if (key == 'parent' .or. key == 'axis' .or. key == 'flags' .or. key == 'selected' .or. key == 'pos' .or. &
          key == 'size' .or. key == 'size_ref') cycle
      kept = kept // key // ' = ' // trim(pairs(2)) // new_line('a')
   enddo
   endsubroutine read_dock

   function dock_id(sec, id) result(is_dock)
   !< Whether a section is a dock node's (`dock.` and 8 hexadecimal digits), and its ID (P24).
   character(len=*), intent(in)  :: sec     !< Section name.
   integer(int32),   intent(out) :: id      !< Node ID (0 if not).
   logical                       :: is_dock !< A dock node's section.

   id = 0_int32
   is_dock = .false.
   if (len(sec) /= len(SEC_DOCK) + 8) return
   if (sec(1:len(SEC_DOCK)) /= SEC_DOCK) return
   is_dock = window_id(SEC_WINDOW // sec(len(SEC_DOCK) + 1:), id)
   endfunction dock_id

   subroutine build_tables(ctx, fini)
   !< The tables' entries (not discarded) as `[table.XXXXXXXX]` sections.
   type(ui_context), intent(in)    :: ctx  !< Context.
   type(file_ini),   intent(inout) :: fini !< The INI.
   character(len=:), allocatable   :: sec  !< Section name.
   character(len=15)               :: wsec !< The window entry's section of the same ID.
   integer(int32), allocatable     :: iv(:) !< A column's integers.
   real(c_float), allocatable      :: rv(:) !< A column's reals.
   integer(int32)                  :: s, n !< Entry, columns.

   do s = 1_int32, ctx%n_table_settings
      associate(st => ctx%table_settings(s))
      if (st%id == 0_int32) cycle
      n = st%columns_count
      wsec = window_section(st%id)
      sec = SEC_TABLE // wsec(len(SEC_WINDOW) + 1:)
      call fini%add(section_name=sec, option_name='columns', val=n)
      call fini%add(section_name=sec, option_name='saved', val=st%save_flags)
      call fini%add(section_name=sec, option_name='ref_scale', val=st%ref_scale)
      call fini%add(section_name=sec, option_name='last_used', val=st%last_used_date)
      iv = st%col_id(0:n - 1_int32)
      call fini%add(section_name=sec, option_name='id', val=iv)
      rv = st%width_or_weight(0:n - 1_int32)
      call fini%add(section_name=sec, option_name='width', val=rv)
      iv = merge(1_int32, 0_int32, st%is_stretch(0:n - 1_int32))
      call fini%add(section_name=sec, option_name='stretch', val=iv)
      iv = st%display_order(0:n - 1_int32)
      call fini%add(section_name=sec, option_name='order', val=iv)
      iv = st%is_enabled(0:n - 1_int32)
      call fini%add(section_name=sec, option_name='visible', val=iv)
      iv = st%sort_order(0:n - 1_int32)
      call fini%add(section_name=sec, option_name='sort_order', val=iv)
      iv = st%sort_direction(0:n - 1_int32)
      call fini%add(section_name=sec, option_name='sort_direction', val=iv)
      endassociate
   enddo
   endsubroutine build_tables

   subroutine read_table(ctx, fini, sec, id, kept)
   !< A `[table.XXXXXXXX]` section read into its entry (created or recycled, `ReadOpen`); its unknown keys kept.
   type(ui_context),              intent(inout) :: ctx      !< Context.
   type(file_ini),                intent(inout) :: fini     !< The INI.
   character(len=*),              intent(in)    :: sec      !< Section name.
   integer(int32),                intent(in)    :: id       !< Table ID.
   character(len=:), allocatable, intent(inout) :: kept     !< Kept keys, INI lines.
   character(len=:), allocatable                :: pairs(:) !< A key and its value.
   character(len=:), allocatable                :: key      !< A key.
   integer(int32), allocatable                  :: iv(:)    !< A column's integers.
   real(c_float), allocatable                   :: rv(:)    !< A column's reals.
   real(c_float)                                :: f        !< A real.
   integer(int32)                               :: n, s, v, err !< Columns, entry, an integer, FiNeR's status.

   n = 0_int32
   call fini%get(section_name=sec, option_name='columns', val=n, error=err)
   if (err /= 0_int32 .or. n <= 0_int32 .or. n >= 512_int32) return
   s = ui_table_settings_create(ctx, id, n)
   allocate(iv(n), rv(n))
   associate(st => ctx%table_settings(s))
   call fini%get(section_name=sec, option_name='saved', val=v, error=err)
   if (err == 0_int32) st%save_flags = v
   call fini%get(section_name=sec, option_name='ref_scale', val=f, error=err)
   if (err == 0_int32) st%ref_scale = f
   call fini%get(section_name=sec, option_name='last_used', val=v, error=err)
   if (err == 0_int32) st%last_used_date = v
   if (fini%count_values(section_name=sec, option_name='id') == n) then
      call fini%get(section_name=sec, option_name='id', val=iv, error=err)
      if (err == 0_int32) st%col_id(0:n - 1_int32) = iv
   endif
   if (fini%count_values(section_name=sec, option_name='width') == n) then
      call fini%get(section_name=sec, option_name='width', val=rv, error=err)
      if (err == 0_int32) st%width_or_weight(0:n - 1_int32) = rv
   endif
   if (fini%count_values(section_name=sec, option_name='stretch') == n) then
      call fini%get(section_name=sec, option_name='stretch', val=iv, error=err)
      if (err == 0_int32) st%is_stretch(0:n - 1_int32) = iv /= 0_int32
   endif
   if (fini%count_values(section_name=sec, option_name='order') == n) then
      call fini%get(section_name=sec, option_name='order', val=iv, error=err)
      if (err == 0_int32) st%display_order(0:n - 1_int32) = iv
   endif
   if (fini%count_values(section_name=sec, option_name='visible') == n) then
      call fini%get(section_name=sec, option_name='visible', val=iv, error=err)
      if (err == 0_int32) st%is_enabled(0:n - 1_int32) = iv
   endif
   if (fini%count_values(section_name=sec, option_name='sort_order') == n) then
      call fini%get(section_name=sec, option_name='sort_order', val=iv, error=err)
      if (err == 0_int32) st%sort_order(0:n - 1_int32) = iv
   endif
   if (fini%count_values(section_name=sec, option_name='sort_direction') == n) then
      call fini%get(section_name=sec, option_name='sort_direction', val=iv, error=err)
      if (err == 0_int32) st%sort_direction(0:n - 1_int32) = iv
   endif
   do v = 0_int32, n - 1_int32
      st%col_index(v) = v
   enddo
   endassociate
   do while (fini%loop(section_name=sec, option_pairs=pairs))
      key = trim(pairs(1))
      if (key == 'columns' .or. key == 'saved' .or. key == 'ref_scale' .or. key == 'last_used' .or. key == 'id' .or. &
          key == 'width' .or. key == 'stretch' .or. key == 'order' .or. key == 'visible' .or. key == 'sort_order' .or. &
          key == 'sort_direction') cycle
      kept = kept // key // ' = ' // trim(pairs(2)) // new_line('a')
   enddo
   endsubroutine read_table

   function table_id(sec, id) result(is_table)
   !< Whether a section is a table entry's (`table.` and 8 hexadecimal digits), and its ID.
   character(len=*), intent(in)  :: sec      !< Section name.
   integer(int32),   intent(out) :: id       !< Table ID (0 if not).
   logical                       :: is_table !< A table entry's section.

   id = 0_int32
   is_table = .false.
   if (len(sec) /= len(SEC_TABLE) + 8) return
   if (sec(1:len(SEC_TABLE)) /= SEC_TABLE) return
   is_table = window_id(SEC_WINDOW // sec(len(SEC_TABLE) + 1:), id)
   endfunction table_id

   pure function window_section(id) result(sec)
   !< A window entry's section name: `window.` and its ID as 8 upper-case hexadecimal digits.
   integer(int32), intent(in) :: id  !< Window ID.
   character(len=15)          :: sec !< Section name.
   integer(int64)             :: u   !< The ID as an unsigned value.
   integer(int32)             :: i   !< Counter.

   u = iand(int(id, int64), 4294967295_int64)
   sec = SEC_WINDOW // '00000000'
   do i = 15_int32, 8_int32, -1_int32
      sec(i:i) = HEX(int(iand(u, 15_int64), int32) + 1:int(iand(u, 15_int64), int32) + 1)
      u = ishft(u, -4)
   enddo
   endfunction window_section

   function window_id(sec, id) result(is_window)
   !< Whether a section is a window entry's (`window.` and 8 hexadecimal digits, either case), and its ID.
   character(len=*), intent(in)  :: sec       !< Section name.
   integer(int32),   intent(out) :: id        !< Window ID (0 if not).
   logical                       :: is_window !< A window entry's section.
   integer(int64)                :: u         !< The ID as an unsigned value.
   integer(int32)                :: i         !< Counter.
   integer(int32)                :: d         !< A digit.

   id = 0_int32
   is_window = .false.
   if (len(sec) /= 15) return
   if (sec(1:7) /= SEC_WINDOW) return
   u = 0_int64
   do i = 8_int32, 15_int32
      d = index(HEX, sec(i:i), kind=int32)
      if (d == 0_int32) d = index('0123456789abcdef', sec(i:i), kind=int32)
      if (d == 0_int32) return
      u = ior(ishft(u, 4), int(d - 1_int32, int64))
   enddo
   if (u > 2147483647_int64) u = u - 4294967296_int64
   id = int(u, int32)
   is_window = .true.
   endfunction window_id

   pure function escape(name) result(text)
   !< A name as a value of FIGURE's INI: `%`, `;`, control characters and a leading blank as `%XX`.
   character(len=*), intent(in)  :: name !< Name.
   character(len=:), allocatable :: text !< Value.
   integer(int32)                :: i    !< Counter.
   integer(int32)                :: c    !< A character's code.

   text = ''
   do i = 1_int32, len(name, kind=int32)
      c = iachar(name(i:i), kind=int32)
      if (name(i:i) == '%' .or. name(i:i) == ';' .or. c < 32_int32 .or. c == 127_int32 .or. &
          (i == 1_int32 .and. name(i:i) == ' ')) then
         text = text // '%' // HEX(ishft(c, -4) + 1:ishft(c, -4) + 1) // HEX(iand(c, 15_int32) + 1:iand(c, 15_int32) + 1)
      else
         text = text // name(i:i)
      endif
   enddo
   endfunction escape

   pure function unescape(text) result(name)
   !< A name from its value in FIGURE's INI: `%XX` read back (a `%` not followed by two hexadecimal digits kept).
   character(len=*), intent(in)  :: text !< Value.
   character(len=:), allocatable :: name !< Name.
   integer(int32)                :: i    !< Counter.
   integer(int32)                :: hi   !< High digit.
   integer(int32)                :: lo   !< Low digit.
   character(len=1)              :: ch   !< A character read back.

   name = ''
   i = 1_int32
   do while (i <= len(text, kind=int32))
      if (text(i:i) == '%' .and. i + 2_int32 <= len(text, kind=int32)) then
         hi = index(HEX, text(i + 1_int32:i + 1_int32), kind=int32)
         lo = index(HEX, text(i + 2_int32:i + 2_int32), kind=int32)
         if (hi > 0_int32 .and. lo > 0_int32) then
            ch = achar(16_int32 * (hi - 1_int32) + lo - 1_int32) ! a len=1 local first (szaghi/figure#4)
            name = name // ch
            i = i + 3_int32
            cycle
         endif
      endif
      name = name // text(i:i)
      i = i + 1_int32
   enddo
   endfunction unescape
endmodule figure_ui_settings
