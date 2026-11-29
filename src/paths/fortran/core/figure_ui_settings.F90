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
!< The format (`UI_SETTINGS_FORMAT` 1), one `name = value` per line, as FiNeR writes it:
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
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, int64
use finer, only : file_ini
use figure_ui_context, only : ui_context
use figure_ui_window, only : ui_settings_gather, ui_settings_open, ui_settings_apply_all

implicit none
private
public :: ui_settings_save_file, ui_settings_load_file, ui_settings_save_string, ui_settings_load_string
public :: ui_settings_set_file
public :: UI_SETTINGS_FORMAT, UI_SETTINGS_ERR_READ, UI_SETTINGS_ERR_FORMAT, UI_SETTINGS_ERR_WRITE

integer(int32), parameter :: UI_SETTINGS_FORMAT = 1_int32     !< The format's version, `[figure] format`.
integer(int32), parameter :: UI_SETTINGS_ERR_READ = 1_int32   !< Status: the file or the text could not be read.
integer(int32), parameter :: UI_SETTINGS_ERR_FORMAT = 2_int32 !< Status: not FIGURE's INI, or of another format.
integer(int32), parameter :: UI_SETTINGS_ERR_WRITE = 3_int32  !< Status: the file could not be written.
character(len=*), parameter :: SEC_FIGURE = 'figure'          !< The format's section.
character(len=*), parameter :: KEY_FORMAT = 'format'          !< The format's key.
character(len=*), parameter :: SEC_WINDOW = 'window.'         !< A window entry's section prefix.
character(len=*), parameter :: HEX = '0123456789ABCDEF'       !< Hexadecimal digits.

contains
   ! public

   subroutine ui_settings_save_file(ctx, filename, stat)
   !< The settings written to a file as FIGURE's INI (by FiNeR's `save`).
   type(ui_context),         intent(inout) :: ctx      !< Context.
   character(len=*),         intent(in)    :: filename !< File.
   integer(int32), optional, intent(out)   :: stat     !< 0, or `UI_SETTINGS_ERR_WRITE`.
   type(file_ini)                          :: fini     !< The INI.
   integer(int32)                          :: ios      !< FiNeR's status.

   call build_ini(ctx, fini)
   call fini%save(filename=filename, iostat=ios)
   call fini%free()
   if (present(stat)) stat = merge(0_int32, UI_SETTINGS_ERR_WRITE, ios == 0_int32)
   endsubroutine ui_settings_save_file

   subroutine ui_settings_save_string(ctx, text)
   !< The settings as FIGURE's INI text, the same bytes `ui_settings_save_file` writes (lines ended by `new_line`).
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
   enddo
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
   do k = 1_int32, fini%sections_number()
      sec = fini%section(k)
      if (fini%index(section_name=sec) /= k) cycle ! a repeated section: read as its first occurrence
      kept = ''
      if (sec == SEC_FIGURE) then
         do while (fini%loop(section_name=sec, option_pairs=pairs))
            if (trim(pairs(1)) /= KEY_FORMAT) kept = kept // trim(pairs(1)) // ' = ' // trim(pairs(2)) // new_line('a')
         enddo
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
         do while (fini%loop(section_name=sec, option_pairs=pairs))
            key = trim(pairs(1))
            if (key == 'name' .or. key == 'pos' .or. key == 'size' .or. key == 'collapsed' .or. key == 'child') cycle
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
   endsubroutine read_ini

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
