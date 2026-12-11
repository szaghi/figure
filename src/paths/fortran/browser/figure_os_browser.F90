!< figure_os_browser, FIGURE's file browser and the system's file dialogs on the Fortran path, in Fortran.
module figure_os_browser
!< figure_os_browser, FIGURE's file browser and the system's file dialogs on the Fortran path, in Fortran.
!<
!< The seam of `figure_app`'s file dialogs and of `figure_testing`'s browser queries (szaghi/figure#15 §2, P25): the
!< same names as src/paths/imgui/browser/figure_os_browser.F90 (the native layer's C++: native/figure_files.cpp's
!< browser, native/figure_native.cpp's dialogs) and the same behaviour, messages and pictures.
!<
!< **The browser** (`app%open_file_browser`, `save_file_browser`, `prefer='figure'`): a modal drawn by FIGURE in Dear
!< ImGui at the end of each frame, so it works the same in window, remote and headless modes. The native frame loop
!< draws it through the hook registered at the first browser (fig_set_file_browser_hooks: draw, at the place of the
!< frame where the C++ browser is drawn, and reset, at init and shutdown). It draws through the Fortran path's Dear
!< ImGui calls (figure_cimgui, figure_cimgui_core, figure_c_native's clipper and sort glue) with the C++ browser's
!< calls in its order, its sizes in single precision as the C++ computes them, so its draw lists are the C++
!< browser's to the bit (figure_test_os_browser). The folder is read with SDL's filesystem API when entered and when
!< Refresh is pressed; a failure is shown in the browser, never fatal. The recent folders are kept in FIGURE's
!< settings file (settings.ini in SDL_GetPrefPath("", "figure")) in window and remote modes; in headless mode and
!< during a capture in memory only, unless a test names a file (`os_file_browser_settings`). Sizes are formatted by
!< foresight's printf (K4), dates by SDL_TimeToDateTime (localtime_r on POSIX). Filters, settings lines and paths are
!< StringiFor text (§6).
!<
!< **The system's dialogs** (`app%open_file_dialog`, ...: window mode): SDL_ShowOpenFileDialog, SDL_ShowSaveFileDialog,
!< SDL_ShowOpenFolderDialog; the callback (possibly on another thread) stores the answer under an SDL mutex and wakes
!< the loop; `os_file_dialog_result` gives it once, by id (an id with no dialog: the browser's answer).
!<
!< The C structures read here (ImGuiViewport's work rectangle, ImGuiStyle's DisabledAlpha, the input field's
!< callback data) are mirrored at their offsets in the vendored Dear ImGui 1.93 (third_party/cimgui/imgui/imgui.h).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_funptr,    &
                                        c_int, c_int32_t, c_int64_t, c_loc, c_long, c_null_char, c_null_funptr,    &
                                        c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure_c_native, only : FIG_ERR_ARGUMENT, FIG_ERR_FAILED, FIG_ERR_STATE, FIG_OK
use figure_core_widgets, only : core_clipper, core_clipper_begin, core_clipper_end, core_clipper_step, core_table_sort
use figure_style_engine, only : style_palette_color
use figure_cimgui, only : im_vec2, im_vec4, igAlignTextToFramePadding, igBeginChild_Str, igBeginCombo,               &
                          igBeginDisabled, igBeginPopupModal, igBeginTable, igButton, igCalcTextSize, igCheckbox,  &
                          igCloseCurrentPopup, igEndChild, igEndCombo, igEndDisabled, igEndPopup, igEndTable,      &
                          igEndTooltip, igGetColorU32_Col, igGetColorU32_Vec4, igGetContentRegionAvail,           &
                          igGetCursorPosX, igGetCursorScreenPos, igGetFontSize, igGetFrameHeightWithSpacing,       &
                          igGetItemRectMax, igGetItemRectMin, igGetMainViewport, igGetStyle, igGetStyleColorVec4,  &
                          igGetWindowDrawList, igIsAnyItemActive, igIsItemHovered, igIsKeyPressed_Bool,            &
                          igIsMouseDoubleClicked_Nil, igIsPopupOpen_Str, igIsWindowFocused, igOpenPopup_Str,       &
                          igPopID, igPopStyleColor, igPopTextWrapPos, igPushID_Int, igPushStyleColor_Vec4,         &
                          igPushTextWrapPos, igSameLine, igSelectable_Bool, igSetCursorPosX, igSetNextItemWidth,   &
                          igSetNextWindowPos, igSetNextWindowSize, igSpacing, igTableGetColumnName_Int,            &
                          igTableHeader, igTableNextRow, igTableSetColumnIndex, igTableSetupColumn,                &
                          igTableSetupScrollFreeze, igTextUnformatted
use figure_cimgui_core, only : igClearActiveID, ImDrawList_AddText_Vec2
use figure_cimgui_enums, only : ImGuiChildFlags_Borders, ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCond_Appearing, &
                                ImGuiFocusedFlags_RootAndChildWindows, ImGuiHoveredFlags_ForTooltip,              &
                                ImGuiInputTextFlags_CallbackCompletion, ImGuiInputTextFlags_CallbackResize,        &
                                ImGuiInputTextFlags_ElideLeft, ImGuiInputTextFlags_EnterReturnsTrue, ImGuiKey_Escape, &
                                ImGuiSelectableFlags_AllowDoubleClick, ImGuiSelectableFlags_SpanAllColumns,        &
                                ImGuiTableColumnFlags_DefaultSort, ImGuiTableColumnFlags_WidthFixed,               &
                                ImGuiTableColumnFlags_WidthStretch, ImGuiTableFlags_BordersOuter,                  &
                                ImGuiTableFlags_Resizable, ImGuiTableFlags_RowBg, ImGuiTableFlags_ScrollY,          &
                                ImGuiTableFlags_SizingFixedFit, ImGuiTableFlags_Sortable, ImGuiTableRowFlags_Headers, &
                                ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings
use figure_os_sdl, only : os_cstr, os_errno, os_fail, os_from_c, os_sdl_error, os_strerror, os_wake, sdl_date_time,  &
                          sdl_path_info, SDL_CreateDirectory, SDL_CreateMutex, SDL_EnumerateDirectory, SDL_free,    &
                          SDL_GetPathInfo, SDL_LockMutex, SDL_TimeToDateTime, SDL_UnlockMutex, SDL_PATHTYPE_DIRECTORY, &
                          SDL_ENUM_CONTINUE
use figure_os_task, only : os_task_refuse
use foresight_format, only : c_real
use stringifor, only : string

implicit none
private
public :: os_file_browser, os_file_browser_get, os_file_browser_rect, os_file_browser_settings, os_file_dialog
public :: os_file_dialog_result

! Lucide glyphs of the bundled icon font (src/lib/figure_icons.F90 names them ICON_*), as UTF-8
character(len=*), parameter :: I_FOLDER     = char(238)//char(131)//char(151) !< ICON_FOLDER, U+E0D7.
character(len=*), parameter :: I_FILE       = char(238)//char(131)//char(128) !< ICON_FILE, U+E0C0.
character(len=*), parameter :: I_UP         = char(238)//char(129)//char(138) !< ICON_ARROW_UP, U+E04A.
character(len=*), parameter :: I_REFRESH    = char(238)//char(133)//char(133) !< ICON_REFRESH_CW, U+E145.
character(len=*), parameter :: I_NEW_FOLDER = char(238)//char(131)//char(153) !< ICON_FOLDER_PLUS, U+E0D9.
character(len=*), parameter :: I_HOME       = char(238)//char(131)//char(181) !< ICON_HOUSE, U+E0F5.
character(len=*), parameter :: I_WORKING    = char(238)//char(134)//char(129) !< ICON_TERMINAL, U+E181.
character(len=*), parameter :: I_DRIVE      = char(238)//char(131)//char(173) !< ICON_HARD_DRIVE, U+E0ED.
character(len=*), parameter :: I_RECENT     = char(238)//char(130)//char(135) !< ICON_CLOCK, U+E087.
character(len=*), parameter :: I_ALERT      = char(238)//char(134)//char(147) !< ICON_TRIANGLE_ALERT, U+E193.
character(len=1), parameter :: LF = achar(10)                                    !< Newline.
integer,          parameter :: RECENT_KEEP = 8                                   !< Recent folders kept.
integer(c_int),   parameter :: TOOLTIP_OVERRIDE_PREVIOUS = 2_c_int               !< ImGuiTooltipFlags_OverridePrevious.
#ifdef _WIN32
character(len=1), parameter :: SEP = achar(92)  !< The preferred separator (std::filesystem's).
#else
character(len=1), parameter :: SEP = '/'        !< The preferred separator.
#endif

type, bind(C) :: input_callback_data
   !< ImGuiInputTextCallbackData (imgui.h, 1.93): the members read and written here, at their offsets.
   type(c_ptr)        :: ctx                    !< Ctx (offset 0).
   integer(c_int)     :: event_flag = 0_c_int   !< EventFlag (8).
   integer(c_int)     :: flags = 0_c_int        !< Flags (12).
   type(c_ptr)        :: user_data              !< UserData (16).
   integer(c_int32_t) :: pad1(4) = 0_c_int32_t  !< ID, EventActivated, EventKey, EventChar, BufDirty (24-39).
   type(c_ptr)        :: buf                    !< Buf (40).
   integer(c_int)     :: buf_text_len = 0_c_int !< BufTextLen (48).
   integer(c_int)     :: buf_size = 0_c_int     !< BufSize (52).
   integer(c_int32_t) :: pad2(4) = 0_c_int32_t  !< CursorPos, SelectionStart, SelectionEnd (56-71).
endtype input_callback_data

type, bind(C) :: dialog_filter
   !< SDL_DialogFileFilter.
   type(c_ptr) :: name    !< Its name (NUL-terminated).
   type(c_ptr) :: pattern !< Its pattern (NUL-terminated).
endtype dialog_filter

type :: text_buf
   !< A text field's buffer, given to Dear ImGui (grown by its resize callback).
   character(kind=c_char), allocatable :: b(:) !< Bytes, the text NUL-terminated.
endtype text_buf

type :: c_text
   !< A NUL-terminated string kept alive while C points to it.
   character(kind=c_char), allocatable :: s(:) !< Bytes, NUL last.
endtype c_text

type :: ext_list
   !< The extensions of a filter (lower case; "*" any).
   type(string), allocatable :: x(:) !< Extensions.
endtype ext_list

type :: entry_t
   !< An entry of a folder.
   character(len=:), allocatable :: name               !< Its name, UTF-8.
   logical                       :: folder = .false.   !< A folder.
   logical                       :: hidden = .false.   !< A dot name, or (Windows) the hidden attribute.
   logical                       :: info = .false.     !< Size and time read.
   integer(int64)                :: size = 0_int64     !< Size [bytes].
   integer(int64)                :: mtime = 0_int64    !< Modified [s since the epoch].
   character(len=:), allocatable :: size_text          !< Its size, as shown.
   character(len=:), allocatable :: date_text          !< Its time, as shown.
endtype entry_t

type :: browser_t
   !< An open browser.
   character(len=:), allocatable :: id                   !< Its id.
   integer                       :: kind = 0             !< 0 open a file, 1 save a file, 2 choose a folder.
   type(string), allocatable     :: filter_names(:)      !< Filters' names.
   type(ext_list), allocatable   :: filter_exts(:)       !< Filters' extensions.
   integer                       :: nfilter = 0          !< Filters.
   integer                       :: filter = 1           !< The filter in effect.
   character(len=:), allocatable :: folder               !< The folder shown, absolute, normal.
   type(entry_t), allocatable    :: all(:)               !< Its entries (all(1:nall)).
   integer                       :: nall = 0             !< Entries.
   integer, allocatable          :: shown(:)             !< Indices into all: filtered, sorted (shown(1:nshown)).
   integer                       :: nshown = 0           !< Entries shown.
   character(len=:), allocatable :: error                !< Shown under the path field ('' none).
   logical                       :: hidden = .false.     !< Hidden files shown.
   integer                       :: sort_column = 0      !< 0 name, 1 size, 2 modified.
   logical                       :: descending = .false. !< Descending order.
   integer                       :: selected = 0         !< Index into all (0 none).
   character(len=:), allocatable :: path_text            !< The path field.
   character(len=:), allocatable :: name_text            !< The name field.
   character(len=:), allocatable :: new_text             !< The new folder's name field.
   logical                       :: new_folder = .false. !< The new folder row is shown.
   logical                       :: asking = .false.     !< A save over an existing file asks first.
   character(len=:), allocatable :: asking_path          !< ... that file.
   logical                       :: done = .false.       !< Answered: closed at the end of this frame.
   type(text_buf)                :: tpath, tname, tnew   !< The fields' buffers.
endtype browser_t

type :: answer_t
   !< A browser's answer, kept by id until read.
   character(len=:), allocatable :: id    !< Id.
   integer                       :: state !< 1 chosen, 2 cancelled.
   character(len=:), allocatable :: path  !< Chosen path.
endtype answer_t

type :: part_t
   !< A part of the front browser, as drawn in the last frame.
   character(len=:), allocatable :: name    !< Its name.
   real(c_float)                 :: rect(4) !< xmin, ymin, xmax, ymax [pixels].
endtype part_t

type :: dialog_t
   !< A system dialog, from os_file_dialog to the poll that returns its answer (allocated alone: SDL holds its
   !< address and its filters until the callback).
   character(len=:), allocatable :: id                !< Its id.
   integer(c_int)                :: state = 0_c_int   !< 0 pending, 1 chosen, 2 cancelled, 3 failed (under dialogs_m).
   character(len=:), allocatable :: path              !< Chosen path.
   character(len=:), allocatable :: error             !< SDL's message.
   type(c_text), allocatable     :: texts(:)          !< Filters' names and patterns, NUL-terminated.
   type(dialog_filter), allocatable :: filters(:)     !< Filters, as SDL takes them.
   type(c_text)                  :: location          !< Default location.
endtype dialog_t

type :: dialog_slot
   !< An entry of the dialogs' registry.
   type(dialog_t), pointer :: d => null() !< The dialog.
endtype dialog_slot

interface
   subroutine fig_set_file_browser_hooks(draw, reset) bind(C, name='fig_set_file_browser_hooks')
   !< Native's frame loop: draw the Fortran path's browser too, and reset it at init and shutdown.
   import :: c_funptr
   implicit none
   type(c_funptr), value :: draw  !< void draw(void).
   type(c_funptr), value :: reset !< void reset(int init, int keep).
   endsubroutine fig_set_file_browser_hooks

   function fig_mode() result(m) bind(C, name='fig_mode')
   !< The mode: 0 none, 1 window, 2 headless, 3 remote.
   import :: c_int
   implicit none
   integer(c_int) :: m !< Mode.
   endfunction fig_mode

   function fig_capture_on() result(on) bind(C, name='fig_capture_on')
   !< 1 while a capture (FIGURE_CAPTURE) runs.
   import :: c_int
   implicit none
   integer(c_int) :: on !< 1: a capture.
   endfunction fig_capture_on

   function fig_window_handle() result(w) bind(C, name='fig_window_handle')
   !< The SDL window (NULL but in window mode).
   import :: c_ptr
   implicit none
   type(c_ptr) :: w !< SDL_Window.
   endfunction fig_window_handle

   function igInputTextWithHint(label, hint, buf, buf_size, flags, callback, user_data) result(res) &
            bind(C, name='igInputTextWithHint')
   !< ImGui::InputTextWithHint, with a callback.
   import :: c_bool, c_char, c_funptr, c_int, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: label(*)  !< Label, NUL-terminated.
   character(kind=c_char), intent(in) :: hint(*)   !< Hint, NUL-terminated.
   type(c_ptr),            value      :: buf       !< Buffer.
   integer(c_size_t),      value      :: buf_size  !< Its size [bytes].
   integer(c_int),         value      :: flags     !< ImGuiInputTextFlags.
   type(c_funptr),         value      :: callback  !< ImGuiInputTextCallback.
   type(c_ptr),            value      :: user_data !< Its user data.
   logical(c_bool)                    :: res       !< Edited (Enter, with EnterReturnsTrue).
   endfunction igInputTextWithHint

   subroutine ImGuiInputTextCallbackData_DeleteChars(self, pos, bytes_count) &
              bind(C, name='ImGuiInputTextCallbackData_DeleteChars')
   !< Delete bytes of the field's text (in a callback).
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: self        !< Callback data.
   integer(c_int), value :: pos         !< From.
   integer(c_int), value :: bytes_count !< Bytes.
   endsubroutine ImGuiInputTextCallbackData_DeleteChars

   subroutine ImGuiInputTextCallbackData_InsertChars(self, pos, text, text_end) &
              bind(C, name='ImGuiInputTextCallbackData_InsertChars')
   !< Insert text in the field (in a callback).
   import :: c_char, c_int, c_ptr
   implicit none
   type(c_ptr),            value      :: self     !< Callback data.
   integer(c_int),         value      :: pos      !< At.
   character(kind=c_char), intent(in) :: text(*)  !< Text, NUL-terminated.
   type(c_ptr),            value      :: text_end !< NULL.
   endsubroutine ImGuiInputTextCallbackData_InsertChars

   function igBeginTooltipEx(tooltip_flags, extra_window_flags) result(res) bind(C, name='igBeginTooltipEx')
   !< ImGui::BeginTooltipEx (imgui_internal.h).
   import :: c_bool, c_int
   implicit none
   integer(c_int), value :: tooltip_flags      !< ImGuiTooltipFlags.
   integer(c_int), value :: extra_window_flags !< ImGuiWindowFlags.
   logical(c_bool)       :: res                !< Shown.
   endfunction igBeginTooltipEx

   function SDL_GetUserFolder(folder) result(path) bind(C, name='SDL_GetUserFolder')
   !< A user folder (SDL_FOLDER_HOME 0), with a trailing separator; NULL if unknown.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: folder !< SDL_Folder.
   type(c_ptr)           :: path   !< Its path (SDL's).
   endfunction SDL_GetUserFolder

   function SDL_GetCurrentDirectory() result(path) bind(C, name='SDL_GetCurrentDirectory')
   !< The working directory, with a trailing separator (SDL_free it); NULL on failure.
   import :: c_ptr
   implicit none
   type(c_ptr) :: path !< Its path.
   endfunction SDL_GetCurrentDirectory

   function SDL_GetPrefPath(org, app) result(path) bind(C, name='SDL_GetPrefPath')
   !< The user's preferences folder of an application, made if missing (SDL_free it).
   import :: c_char, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: org(*) !< Organization, NUL-terminated.
   character(kind=c_char), intent(in) :: app(*) !< Application, NUL-terminated.
   type(c_ptr)                        :: path   !< Its path, with a trailing separator.
   endfunction SDL_GetPrefPath

   function SDL_LoadFile(file, datasize) result(data) bind(C, name='SDL_LoadFile')
   !< A whole file (SDL_free it); NULL on failure.
   import :: c_char, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in)  :: file(*)  !< File, NUL-terminated.
   integer(c_size_t),      intent(out) :: datasize !< Its size [bytes].
   type(c_ptr)                         :: data     !< Its bytes.
   endfunction SDL_LoadFile

   function SDL_SaveFile(file, data, datasize) result(ok) bind(C, name='SDL_SaveFile')
   !< Write a whole file.
   import :: c_bool, c_char, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: file(*)  !< File, NUL-terminated.
   character(kind=c_char), intent(in) :: data(*)  !< Bytes.
   integer(c_size_t),      value      :: datasize !< Their count.
   logical(c_bool)                    :: ok       !< Success.
   endfunction SDL_SaveFile

   subroutine SDL_ShowOpenFileDialog(callback, userdata, window, filters, nfilters, location, allow_many) &
              bind(C, name='SDL_ShowOpenFileDialog')
   !< The system's dialog to open a file.
   import :: c_bool, c_funptr, c_int, c_ptr
   implicit none
   type(c_funptr),  value :: callback   !< SDL_DialogFileCallback.
   type(c_ptr),     value :: userdata   !< Its argument.
   type(c_ptr),     value :: window     !< SDL_Window.
   type(c_ptr),     value :: filters    !< SDL_DialogFileFilter array.
   integer(c_int),  value :: nfilters   !< Filters.
   type(c_ptr),     value :: location   !< Default location (NULL: none).
   logical(c_bool), value :: allow_many !< Several files.
   endsubroutine SDL_ShowOpenFileDialog

   subroutine SDL_ShowSaveFileDialog(callback, userdata, window, filters, nfilters, location) &
              bind(C, name='SDL_ShowSaveFileDialog')
   !< The system's dialog to save a file.
   import :: c_funptr, c_int, c_ptr
   implicit none
   type(c_funptr), value :: callback !< SDL_DialogFileCallback.
   type(c_ptr),    value :: userdata !< Its argument.
   type(c_ptr),    value :: window   !< SDL_Window.
   type(c_ptr),    value :: filters  !< SDL_DialogFileFilter array.
   integer(c_int), value :: nfilters !< Filters.
   type(c_ptr),    value :: location !< Default location (NULL: none).
   endsubroutine SDL_ShowSaveFileDialog

   subroutine SDL_ShowOpenFolderDialog(callback, userdata, window, location, allow_many) &
              bind(C, name='SDL_ShowOpenFolderDialog')
   !< The system's dialog to choose a folder.
   import :: c_bool, c_funptr, c_ptr
   implicit none
   type(c_funptr),  value :: callback   !< SDL_DialogFileCallback.
   type(c_ptr),     value :: userdata   !< Its argument.
   type(c_ptr),     value :: window     !< SDL_Window.
   type(c_ptr),     value :: location   !< Default location (NULL: none).
   logical(c_bool), value :: allow_many !< Several folders.
   endsubroutine SDL_ShowOpenFolderDialog

#ifdef _WIN32
   function w_get_logical_drives() result(mask) bind(C, name='GetLogicalDrives')
   !< The drives present, one bit each from A.
   import :: c_int32_t
   implicit none
   integer(c_int32_t) :: mask !< Bits.
   endfunction w_get_logical_drives

   function w_get_attributes(name) result(attributes) bind(C, name='GetFileAttributesW')
   !< A path's attributes (UTF-16 name).
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr), value :: name       !< LPCWSTR.
   integer(c_int32_t) :: attributes !< Attributes.
   endfunction w_get_attributes

   function SDL_iconv_string(tocode, fromcode, inbuf, inbytesleft) result(out) bind(C, name='SDL_iconv_string')
   !< Text converted between encodings (SDL_free it).
   import :: c_char, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: tocode(*)   !< Target encoding.
   character(kind=c_char), intent(in) :: fromcode(*) !< Source encoding.
   character(kind=c_char), intent(in) :: inbuf(*)    !< Text.
   integer(c_size_t),      value      :: inbytesleft !< Its length.
   type(c_ptr)                        :: out         !< Converted.
   endfunction SDL_iconv_string
#else
   function c_access(path, mode) result(r) bind(C, name='access')
   !< Whether the process may access a path (its errno tells why not).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Path, NUL-terminated.
   integer(c_int),         value      :: mode    !< F_OK 0, R_OK 4.
   integer(c_int)                     :: r       !< 0 if allowed.
   endfunction c_access
#endif
endinterface

type(browser_t), allocatable, target, save :: browsers(:)            !< Open browsers, the first drawn.
integer,                              save :: nbrowsers = 0          !< Open browsers.
type(answer_t), allocatable,          save :: answers(:)             !< Answers not read (answers(1:nanswers)).
integer,                              save :: nanswers = 0           !< Answers.
type(part_t), allocatable,            save :: parts(:)               !< The front browser's parts (parts(1:nparts)).
integer,                              save :: nparts = 0             !< Parts.
type(string), allocatable,            save :: recent(:)              !< Recent folders, newest first.
integer,                              save :: nrecent = 0            !< Recent folders.
logical,                              save :: settings_override = .false. !< A test named the settings file.
character(len=:), allocatable,        save :: settings_named         !< ... this one ('' none: memory only).
logical,                              save :: hooks_set = .false.    !< The native hooks are registered.
type(text_buf), pointer,              save :: cb_buf => null()       !< The field being drawn (its callbacks).
logical,                              save :: cb_complete = .false.  !< ... completes paths (Tab).
type(dialog_slot), allocatable,       save :: dialogs(:)             !< Open system dialogs (dialogs(1:ndialogs)).
integer,                              save :: ndialogs = 0           !< System dialogs.
type(c_ptr),                          save :: dialogs_m = c_null_ptr !< SDL_Mutex guarding the dialogs' states.

contains
   ! ---- paths --------------------------------------------------------------------------------------------------------
   pure recursive function is_sep(c) result(yes)
   !< A path separator ('/', and on Windows the backslash).
   character(len=1), intent(in) :: c   !< Character.
   logical                      :: yes !< A separator.

#ifdef _WIN32
   yes = c == '/' .or. c == achar(92)
#else
   yes = c == '/'
#endif
   endfunction is_sep

   pure recursive function root_len(p) result(n)
   !< The length of `p`'s root: 1 for '/' (POSIX), 3 for 'C:\' (Windows); 0 for a relative path.
   character(len=*), intent(in) :: p !< Path.
   integer                      :: n !< Root's length.

   n = 0
#ifdef _WIN32
   if (len(p) >= 3) then
      if (p(2:2) == ':' .and. is_sep(p(3:3))) n = 3
   endif
   if (n == 0 .and. len(p) >= 1) then
      if (is_sep(p(1:1))) n = 1
   endif
#else
   if (len(p) >= 1) then
      if (p(1:1) == '/') n = 1
   endif
#endif
   endfunction root_len

   recursive function lexically_normal(p, keep_trailing) result(q)
   !< `p` absolute, normal (std::filesystem's lexically_normal): separators made one, '.' removed, '..' resolved; with
   !< `keep_trailing` a trailing separator stays where std::filesystem keeps it (after '.' or a separator), else none
   !< but the root's.
   character(len=*), intent(in)  :: p             !< Absolute path.
   logical,          intent(in)  :: keep_trailing !< Keep a trailing separator.
   character(len=:), allocatable :: q             !< Normal path.
   type(string)                  :: whole         !< The path.
   type(string), allocatable     :: parts_(:)     !< Its components.
   type(string), allocatable     :: kept(:)       !< Components kept.
   character(len=:), allocatable :: root          !< Its root.
   character(len=:), allocatable :: rest          !< The rest, '/' separated.
   integer                       :: n, k, r       !< Kept, component, root's length.
   logical                       :: trailing      !< A trailing separator.
   character(len=:), allocatable :: c             !< A component.

   r = root_len(p)
   root = p(1:r)
#ifdef _WIN32
   if (r == 3) root = p(1:2)//SEP
   if (r == 1) root = SEP
#endif
   rest = p(r + 1:)
   do k = 1, len(rest)
      if (is_sep(rest(k:k))) rest(k:k) = '/'
   enddo
   trailing = .false.
   if (len(rest) > 0) trailing = rest(len(rest):len(rest)) == '/'
   whole = rest
   call whole%split(tokens=parts_, sep='/')
   allocate(kept(max(size(parts_), 1)))
   n = 0
   do k = 1, size(parts_)
      c = parts_(k)%chars()
      if (len(c) == 0) cycle
      if (c == '.') then
         if (k == size(parts_)) trailing = .true. ! a last '.' leaves its separator
         cycle
      endif
      if (c == '..') then
         if (n > 0) n = n - 1
         if (k == size(parts_)) trailing = .false. ! a last '..' does not
         cycle
      endif
      n = n + 1
      kept(n) = c
   enddo
   q = root
   do k = 1, n
      if (k > 1) q = q//SEP
      q = q//kept(k)%chars()
   enddo
   if (keep_trailing .and. trailing .and. n > 0) q = q//SEP
   endfunction lexically_normal

   recursive function normal(p, base) result(q)
   !< `p` absolute (relative to `base`) and normal, without a trailing separator but a root's (the C++'s normal()).
   character(len=*), intent(in)  :: p    !< Path.
   character(len=*), intent(in)  :: base !< Absolute base.
   character(len=:), allocatable :: q    !< Absolute, normal path.

   if (root_len(p) > 0) then
      q = lexically_normal(p, .false.)
   else
      q = lexically_normal(base//'/'//p, .false.)
   endif
   endfunction normal

   pure recursive function parent_path(p) result(q)
   !< The folder of a normal absolute path (the root's is the root).
   character(len=*), intent(in)  :: p !< Path.
   character(len=:), allocatable :: q !< Its parent.
   integer                       :: k !< The last separator.

   q = p
   if (len(p) <= root_len(p)) return
   do k = len(p), 1, -1
      if (is_sep(p(k:k))) exit
   enddo
   if (k <= root_len(p)) then
      q = p(1:root_len(p))
   else
      q = p(1:k - 1)
   endif
   endfunction parent_path

   pure recursive function file_name(p) result(q)
   !< The last component of a normal path ('' for a root).
   character(len=*), intent(in)  :: p !< Path.
   character(len=:), allocatable :: q !< Its name.
   integer                       :: k !< The last separator.

   q = ''
   if (len(p) <= root_len(p)) return
   do k = len(p), 1, -1
      if (is_sep(p(k:k))) exit
   enddo
   q = p(k + 1:)
   endfunction file_name

   pure recursive function join(folder, name) result(q)
   !< `folder` / `name` (std::filesystem's operator/: an absolute name replaces the folder).
   character(len=*), intent(in)  :: folder !< Folder.
   character(len=*), intent(in)  :: name   !< Name.
   character(len=:), allocatable :: q      !< Path.

   if (root_len(name) > 0) then
      q = name
   elseif (len(folder) == 0) then
      q = name
   elseif (is_sep(folder(len(folder):len(folder)))) then
      q = folder//name
   else
      q = folder//SEP//name
   endif
   endfunction join

   recursive function path_type(p) result(t)
   !< The type of `p` (SDL_PATHTYPE_*: 0 when it does not exist).
   character(len=*), intent(in) :: p    !< Path.
   integer(c_int)               :: t    !< Type.
   type(sdl_path_info)          :: info !< Its information.

   t = 0_c_int
   if (len(p) == 0) return
   if (SDL_GetPathInfo(os_cstr(p), info)) t = info%type
   endfunction path_type

   recursive function is_dir(p) result(yes)
   !< `p` is a folder.
   character(len=*), intent(in) :: p   !< Path.
   logical                      :: yes !< A folder.

   yes = path_type(p) == SDL_PATHTYPE_DIRECTORY
   endfunction is_dir

   recursive function exists(p) result(yes)
   !< `p` exists.
   character(len=*), intent(in) :: p    !< Path.
   logical                      :: yes  !< It exists.
   type(sdl_path_info)          :: info !< Its information.

   yes = .false.
   if (len(p) > 0) yes = SDL_GetPathInfo(os_cstr(p), info)
   endfunction exists

   recursive function stat_reason(p) result(reason)
   !< Why `p` cannot be inspected, std::filesystem's way: '' when it is just missing, else the system's reason.
   character(len=*), intent(in)  :: p      !< Path.
   character(len=:), allocatable :: reason !< Reason.
#ifndef _WIN32
   integer(c_int)                :: e      !< errno.
#endif

   reason = ''
#ifndef _WIN32
   if (c_access(os_cstr(p), 0_c_int) /= 0_c_int) then
      e = os_errno()
      if (e /= 2_c_int .and. e /= 20_c_int) reason = os_strerror(e) ! not ENOENT, ENOTDIR
   endif
#endif
   endfunction stat_reason

   recursive function list_reason(p) result(reason)
   !< Why the folder `p` cannot be listed (the system's reason).
   character(len=*), intent(in)  :: p      !< Folder.
   character(len=:), allocatable :: reason !< Reason.

#ifndef _WIN32
   reason = ''
   if (c_access(os_cstr(p), 4_c_int) /= 0_c_int) reason = os_strerror(os_errno())
   if (len(reason) == 0) reason = os_sdl_error()
#else
   reason = os_sdl_error()
#endif
   endfunction list_reason

   recursive function current_dir() result(p)
   !< The working directory, normal.
   character(len=:), allocatable :: p   !< Its path.
   type(c_ptr)                   :: raw !< SDL's.

   raw = SDL_GetCurrentDirectory()
   p = os_from_c(raw)
   if (c_associated(raw)) call SDL_free(raw)
   if (len(p) == 0) p = SEP
   p = lexically_normal(p, .false.)
   endfunction current_dir

   ! ---- text ---------------------------------------------------------------------------------------------------------
   pure recursive function lower(s) result(t)
   !< ASCII lower case.
   character(len=*), intent(in) :: s !< Text.
   character(len=len(s))        :: t !< Lower case.
   integer                      :: k !< Character.

   t = s
   do k = 1, len(s)
      if (s(k:k) >= 'A' .and. s(k:k) <= 'Z') t(k:k) = achar(iachar(s(k:k)) + 32)
   enddo
   endfunction lower

   pure recursive function trim_ws(s) result(t)
   !< `s` without leading and trailing blanks, tabs and carriage returns.
   character(len=*), intent(in)  :: s    !< Text.
   character(len=:), allocatable :: t    !< Trimmed.
   integer                       :: a, b !< Ends.

   a = 1
   b = len(s)
   do while (a <= b)
      if (index(' '//achar(9)//achar(13), s(a:a)) == 0) exit
      a = a + 1
   enddo
   do while (b >= a)
      if (index(' '//achar(9)//achar(13), s(b:b)) == 0) exit
      b = b - 1
   enddo
   t = s(a:b)
   endfunction trim_ws

   pure recursive function bytes_less(a, b) result(less)
   !< `a` < `b` byte by byte (unsigned), a prefix first (std::string's order).
   character(len=*), intent(in) :: a, b !< Texts.
   logical                      :: less !< Less.
   integer                      :: k    !< Byte.

   do k = 1, min(len(a), len(b))
      if (a(k:k) /= b(k:k)) then
         less = iachar(a(k:k)) < iachar(b(k:k))
         return
      endif
   enddo
   less = len(a) < len(b)
   endfunction bytes_less

   pure recursive function name_less(a, b) result(less)
   !< Names compared without case (ASCII), then byte by byte: a stable order on every platform.
   character(len=*), intent(in) :: a, b !< Names.
   logical                      :: less !< Less.

   if (lower(a) /= lower(b) .or. len(a) /= len(b)) then
      less = bytes_less(lower(a), lower(b))
   else
      less = bytes_less(a, b)
   endif
   endfunction name_less

   pure recursive function int_text(n) result(t)
   !< The decimal digits of `n` (no Fortran I/O).
   integer(int64), intent(in)    :: n !< Number.
   character(len=:), allocatable :: t !< Digits.
   character(len=20)             :: d !< Digits from the right.
   integer(int64)                :: v !< What is left.
   integer                       :: k !< Digit.

   v = abs(n)
   k = len(d)
   do
      d(k:k) = achar(48 + int(mod(v, 10_int64)))
      v = v / 10_int64
      if (v == 0_int64) exit
      k = k - 1
   enddo
   t = d(k:)
   if (n < 0_int64) t = '-'//t
   endfunction int_text

   pure recursive function two(v) result(t)
   !< `v` in two digits.
   integer(c_int), intent(in) :: v !< Value in [0, 99].
   character(len=2)           :: t !< Digits.

   t = achar(48 + v / 10)//achar(48 + mod(v, 10))
   endfunction two

   recursive function size_text(n) result(t)
   !< A size as shown: bytes, then KiB ... PiB with one decimal under 10 (printf's %.1f, %.0f: foresight's c_real).
   integer(int64), intent(in)    :: n    !< Size [bytes].
   character(len=:), allocatable :: t    !< Text.
   character(len=3), parameter   :: UNIT(5) = ['KiB', 'MiB', 'GiB', 'TiB', 'PiB'] !< Units.
   real(real64)                  :: v    !< Size in the unit.
   integer                       :: u    !< Unit.

   if (n < 1024_int64) then
      t = int_text(n)//' B'
      return
   endif
   v = real(n, real64) / 1024.0_real64
   u = 1
   do while (v >= 1024.0_real64 .and. u < 5)
      v = v / 1024.0_real64
      u = u + 1
   enddo
   if (v < 10.0_real64) then
      t = c_real('', 0, 1, 'f', v)//' '//UNIT(u)
   else
      t = c_real('', 0, 0, 'f', v)//' '//UNIT(u)
   endif
   endfunction size_text

   recursive function date_text(t) result(s)
   !< A time as shown: local, 'YYYY-MM-DD hh:mm' (strftime's), '' when it has no local date.
   integer(int64), intent(in)    :: t  !< Seconds since the epoch.
   character(len=:), allocatable :: s  !< Text.
   type(sdl_date_time)           :: dt !< Local date.

   s = ''
   if (.not. SDL_TimeToDateTime(t * 1000000000_c_int64_t, dt, .true._c_bool)) return
   s = int_text(int(dt%year, int64))//'-'//two(dt%month)//'-'//two(dt%day)//' '//two(dt%hour)//':'//two(dt%minute)
   endfunction date_text

   ! ---- the settings file and the recent folders ---------------------------------------------------------------------
   recursive function persist() result(yes)
   !< The recent folders go to SDL's preferences (window and remote modes; not a capture).
   logical :: yes !< Persistent.

   yes = (fig_mode() == 1_c_int .and. fig_capture_on() == 0_c_int) .or. fig_mode() == 3_c_int
   endfunction persist

   recursive function settings_path() result(p)
   !< FIGURE's settings file ('' memory only).
   character(len=:), allocatable :: p    !< File.
   type(c_ptr)                   :: pref !< SDL's preferences folder.

   p = ''
   if (settings_override) then
      p = settings_named
      return
   endif
   if (.not. persist()) return
   pref = SDL_GetPrefPath(os_cstr(''), os_cstr('figure')) ! created if missing
   if (.not. c_associated(pref)) return
   p = os_from_c(pref)//'settings.ini'
   call SDL_free(pref)
   endfunction settings_path

   recursive subroutine settings_read(path, found, nfound, others, nothers)
   !< The file's recent folders (its [file browser] section's `recent` keys) and its other lines.
   character(len=*),          intent(in)    :: path    !< File.
   type(string), allocatable, intent(inout) :: found(:) !< Recent folders.
   integer,                   intent(out)   :: nfound  !< ... their number.
   type(string), allocatable, intent(inout) :: others(:) !< The other sections' lines.
   integer,                   intent(out)   :: nothers !< ... their number.
   type(c_ptr)                              :: data    !< The file's bytes.
   integer(c_size_t)                        :: n       !< Their count.
   character(kind=c_char), pointer          :: raw(:)  !< ... as characters.
   character(len=:), allocatable            :: text    !< The file.
   type(string)                             :: whole   !< ... as a string.
   type(string), allocatable                :: lines(:) !< Its lines.
   type(string)                             :: kv(3)   !< A line cut at '='.
   character(len=:), allocatable            :: line, t, v !< A line, trimmed, a value.
   logical                                  :: ours    !< In [file browser].
   integer                                  :: k       !< Line.

   nfound = 0
   nothers = 0
   if (.not. allocated(found)) allocate(found(0))
   if (.not. allocated(others)) allocate(others(0))
   data = SDL_LoadFile(os_cstr(path), n)
   if (.not. c_associated(data)) return
   allocate(character(len=n) :: text)
   if (n > 0_c_size_t) then
      call c_f_pointer(data, raw, [n])
      do k = 1, int(n)
         text(k:k) = raw(k)
      enddo
   endif
   call SDL_free(data)
   if (len(text) == 0) return
   if (text(len(text):len(text)) == LF) text = text(1:len(text) - 1) ! no empty line after the last newline
   whole = text
   call whole%split(tokens=lines, sep=LF, keep_empty=.true.)
   ours = .false.
   do k = 1, size(lines)
      line = lines(k)%chars()
      t = trim_ws(line)
      if (len(t) > 0) then
         if (t(1:1) == '[') ours = t == '[file browser]'
      endif
      if (ours) then
         kv = lines(k)%partition(sep='=')
         if (kv(2)%len() > 0) then
            if (trim_ws(kv(1)%chars()) == 'recent') then
               v = trim_ws(kv(3)%chars())
               if (len(v) > 0) call push(found, nfound, v)
            endif
         endif
      else
         if (len(t) > 0) then
            if (t(1:1) == '#' .and. nothers == 0) cycle
         endif
         call push(others, nothers, line)
      endif
   enddo
   endsubroutine settings_read

   recursive subroutine push(list, n, s)
   !< Append `s` to `list(1:n)`.
   type(string), allocatable, intent(inout) :: list(:)  !< List.
   integer,                   intent(inout) :: n        !< Its length.
   character(len=*),          intent(in)    :: s        !< Text.
   type(string), allocatable                :: grown(:) !< The list, grown.
   integer                                  :: k        !< Element.

   if (n == size(list)) then
      allocate(grown(max(8, 2 * size(list))))
      do k = 1, n
         grown(k) = list(k)
      enddo
      call move_alloc(grown, list)
   endif
   n = n + 1
   list(n) = s
   endsubroutine push

   recursive subroutine recent_load()
   !< The recent folders, from the settings file (memory only: the list of this run).
   character(len=:), allocatable :: path      !< The file.
   type(string), allocatable     :: found(:)  !< Recent folders found.
   type(string), allocatable     :: others(:) !< Other lines (not used).
   integer                       :: nfound, nothers !< Their numbers.
   integer                       :: k         !< Folder.

   path = settings_path()
   if (len(path) == 0) return
   call settings_read(path, found, nfound, others, nothers)
   if (allocated(recent)) deallocate(recent)
   allocate(recent(max(nfound, 1)))
   nrecent = min(nfound, RECENT_KEEP)
   do k = 1, nrecent
      recent(k) = found(k)
   enddo
   endsubroutine recent_load

   recursive subroutine recent_add(folder)
   !< The folder becomes the most recent; the file is rewritten (its other sections kept). A failure is ignored.
   character(len=*), intent(in)  :: folder    !< Folder.
   type(string), allocatable     :: kept(:)   !< The list, the folder first.
   type(string), allocatable     :: found(:)  !< Recent folders (not used).
   type(string), allocatable     :: others(:) !< The other sections' lines.
   integer                       :: nfound, nothers, n, k !< Counts, folder.
   character(len=:), allocatable :: path      !< The file.
   character(len=:), allocatable :: text      !< Its new text.
   logical(c_bool)               :: ok        !< SDL's answer (not used).

   call recent_load()
   allocate(kept(nrecent + 1))
   n = 1
   kept(1) = folder
   do k = 1, nrecent
      if (recent(k)%chars() == folder) cycle
      n = n + 1
      kept(n) = recent(k)
   enddo
   if (allocated(recent)) deallocate(recent)
   allocate(recent(max(n, 1)))
   nrecent = min(n, RECENT_KEEP)
   do k = 1, nrecent
      recent(k) = kept(k)
   enddo
   path = settings_path()
   if (len(path) == 0) return
   call settings_read(path, found, nfound, others, nothers)
   text = "# FIGURE's settings, kept by the programs built with FIGURE (written by FIGURE: edits are kept"//LF// &
          "# outside its sections)."//LF//"[file browser]"//LF
   do k = 1, nrecent
      text = text//'recent = '//recent(k)%chars()//LF
   enddo
   do k = 1, nothers
      if (len(trim_ws(others(k)%chars())) > 0) text = text//others(k)%chars()//LF
   enddo
   ok = SDL_SaveFile(os_cstr(path), text, int(len(text), c_size_t))
   endsubroutine recent_add

   ! ---- listing ------------------------------------------------------------------------------------------------------
   recursive function collect(userdata, dirname, fname) result(next) bind(C, name='figure_os_browser_collect')
   !< SDL_EnumerateDirectory's callback: the entry's name appended.
   type(c_ptr), value                 :: userdata   !< The browser (browser_t).
   character(kind=c_char), intent(in) :: dirname(*) !< The folder (not used).
   character(kind=c_char), intent(in) :: fname(*)   !< The name, NUL-terminated.
   integer(c_int)                     :: next       !< SDL_ENUM_CONTINUE.
   type(browser_t), pointer           :: b          !< Browser.
   type(entry_t), allocatable         :: grown(:)   !< Its entries, grown.
   integer                            :: n, k       !< Name's length, entry.

   call c_f_pointer(userdata, b)
   if (b%nall == size(b%all)) then
      allocate(grown(max(16, 2 * size(b%all))))
      do k = 1, b%nall
         call move_alloc(b%all(k)%name, grown(k)%name)
      enddo
      call move_alloc(grown, b%all)
   endif
   n = 0
   do while (fname(n + 1) /= c_null_char)
      n = n + 1
   enddo
   b%nall = b%nall + 1
   allocate(character(len=n) :: b%all(b%nall)%name)
   do k = 1, n
      b%all(b%nall)%name(k:k) = fname(k)
   enddo
   next = SDL_ENUM_CONTINUE
   endfunction collect

   recursive subroutine list_folder(b)
   !< Read the folder: its entries, their sizes and times; a failure is the browser's error.
   type(browser_t), intent(inout), target :: b    !< Browser.
   type(sdl_path_info)                    :: info !< An entry's information.
   integer                                :: k    !< Entry.

   if (allocated(b%all)) deallocate(b%all)
   allocate(b%all(16))
   b%nall = 0
   b%error = ''
   b%selected = 0
   if (.not. SDL_EnumerateDirectory(os_cstr(b%folder), c_funloc(collect), c_loc(b))) then
      b%nall = 0
      b%error = b%folder//': '//list_reason(b%folder)
      call apply_view(b)
      return
   endif
   do k = 1, b%nall
      associate(e => b%all(k))
      e%hidden = .false.
      if (len(e%name) > 0) e%hidden = e%name(1:1) == '.'
#ifdef _WIN32
      if (hidden_attribute(join(b%folder, e%name))) e%hidden = .true.
#endif
      e%info = SDL_GetPathInfo(os_cstr(join(b%folder, e%name)), info)
      e%folder = .false.
      e%size = 0_int64
      e%mtime = 0_int64
      e%size_text = ''
      e%date_text = ''
      if (e%info) then
         e%folder = info%type == SDL_PATHTYPE_DIRECTORY
         e%size = int(info%size, int64)
         e%mtime = info%modify_time / 1000000000_int64
         if (e%mtime * 1000000000_int64 > info%modify_time) e%mtime = e%mtime - 1_int64 ! floor, as st_mtime
         if (.not. e%folder) e%size_text = size_text(e%size)
         e%date_text = date_text(e%mtime)
      endif
      endassociate
   enddo
   call apply_view(b)
   endsubroutine list_folder

#ifdef _WIN32
   recursive function hidden_attribute(p) result(yes)
   !< Windows: the hidden attribute.
   character(len=*), intent(in) :: p    !< Path.
   logical                      :: yes  !< Hidden.
   type(c_ptr)                  :: wide !< The path, UTF-16.
   integer(c_int32_t)           :: a    !< Attributes.

   wide = SDL_iconv_string(os_cstr('UTF-16LE'), os_cstr('UTF-8'), os_cstr(p), int(len(p) + 1, c_size_t))
   a = w_get_attributes(wide)
   call SDL_free(wide)
   yes = a /= -1_c_int32_t .and. iand(a, 2_c_int32_t) /= 0_c_int32_t
   endfunction hidden_attribute
#endif

   recursive function filter_keeps(b, e) result(keep)
   !< The filter in effect keeps the entry (folders always; in folder mode everything).
   type(browser_t), intent(in)   :: b    !< Browser.
   type(entry_t),   intent(in)   :: e    !< Entry.
   logical                       :: keep !< Kept.
   character(len=:), allocatable :: ext  !< Its extension, lower case.
   integer                       :: k    !< Extension, the last dot.

   keep = .true.
   if (e%folder .or. b%kind == 2 .or. b%nfilter == 0) return
   k = index(e%name, '.', back=.true.)
   ext = ''
   if (k > 0) ext = lower(e%name(k + 1:))
   keep = .false.
   do k = 1, size(b%filter_exts(b%filter)%x)
      if (b%filter_exts(b%filter)%x(k)%chars() == '*' .or. b%filter_exts(b%filter)%x(k)%chars() == ext) keep = .true.
   enddo
   endfunction filter_keeps

   recursive function entry_less(b, i, j) result(less)
   !< The view's order: folders first, then by the sort column (ties by name), ascending or descending.
   type(browser_t), intent(in) :: b       !< Browser.
   integer,         intent(in) :: i, j    !< Entries.
   logical                     :: less    !< all(i) before all(j).
   logical                     :: lt, gt  !< The two orders.

   if (b%all(i)%folder .neqv. b%all(j)%folder) then
      less = b%all(i)%folder
      return
   endif
   lt = .false.
   gt = .false.
   if (b%sort_column == 1 .and. .not. b%all(i)%folder) then
      lt = b%all(i)%size < b%all(j)%size
      gt = b%all(j)%size < b%all(i)%size
   elseif (b%sort_column == 2) then
      lt = b%all(i)%mtime < b%all(j)%mtime
      gt = b%all(j)%mtime < b%all(i)%mtime
   endif
   if (.not. lt .and. .not. gt) then
      lt = name_less(b%all(i)%name, b%all(j)%name)
      gt = name_less(b%all(j)%name, b%all(i)%name)
   endif
   less = lt
   if (b%descending) less = gt
   endfunction entry_less

   recursive subroutine apply_view(b)
   !< The entries shown: hidden ones on request, files through the filter; a stable merge sort by entry_less.
   type(browser_t), intent(inout) :: b    !< Browser.
   integer, allocatable           :: tmp(:) !< Merge buffer.
   integer                        :: k, width, lo, mid, hi, p, q, o !< Merge counters.
   logical                        :: there !< The selection is shown.

   if (allocated(b%shown)) deallocate(b%shown)
   allocate(b%shown(max(b%nall, 1)), tmp(max(b%nall, 1)))
   b%nshown = 0
   do k = 1, b%nall
      if (b%all(k)%hidden .and. .not. b%hidden) cycle
      if (.not. filter_keeps(b, b%all(k))) cycle
      b%nshown = b%nshown + 1
      b%shown(b%nshown) = k
   enddo
   width = 1
   do while (width < b%nshown)
      lo = 1
      do while (lo <= b%nshown)
         mid = min(lo + width - 1, b%nshown)
         hi = min(lo + 2 * width - 1, b%nshown)
         p = lo
         q = mid + 1
         o = lo
         do while (p <= mid .and. q <= hi)
            if (entry_less(b, b%shown(q), b%shown(p))) then ! the right one first only if strictly before: stable
               tmp(o) = b%shown(q)
               q = q + 1
            else
               tmp(o) = b%shown(p)
               p = p + 1
            endif
            o = o + 1
         enddo
         do while (p <= mid)
            tmp(o) = b%shown(p)
            p = p + 1
            o = o + 1
         enddo
         do while (q <= hi)
            tmp(o) = b%shown(q)
            q = q + 1
            o = o + 1
         enddo
         lo = hi + 1
      enddo
      b%shown(1:b%nshown) = tmp(1:b%nshown)
      width = 2 * width
   enddo
   if (b%selected > 0) then
      there = .false.
      do k = 1, b%nshown
         if (b%shown(k) == b%selected) there = .true.
      enddo
      if (.not. there) b%selected = 0
   endif
   endsubroutine apply_view

   ! ---- the browser's actions ----------------------------------------------------------------------------------------
   recursive function go(b, p) result(ok)
   !< Enter a folder: listed at once; a path that is not a folder is reported and the browser stays where it is.
   type(browser_t),  intent(inout) :: b      !< Browser.
   character(len=*), intent(in)    :: p      !< Folder.
   logical                         :: ok     !< Entered.
   character(len=:), allocatable   :: f      !< ... absolute, normal.
   character(len=:), allocatable   :: reason !< Why not.

   f = normal(p, b%folder)
   ok = is_dir(f)
   if (.not. ok) then
      reason = stat_reason(f)
      if (len(reason) == 0) reason = 'not a folder'
      b%error = f//': '//reason
      return
   endif
   b%folder = f
   b%path_text = f
   b%new_folder = .false.
   if (b%kind == 0) b%name_text = ''
   call list_folder(b)
   endfunction go

   recursive subroutine answer(b, state, path)
   !< The browser is answered (kept by id until read); a chosen path's folder becomes the most recent.
   type(browser_t),  intent(inout) :: b     !< Browser.
   integer,          intent(in)    :: state !< 1 chosen, 2 cancelled.
   character(len=*), intent(in)    :: path  !< Chosen path.
   type(answer_t), allocatable     :: grown(:) !< The answers, grown.
   integer                         :: k     !< Answer.

   do k = 1, nanswers
      if (answers(k)%id == b%id) exit
   enddo
   if (k > nanswers) then
      if (.not. allocated(answers)) allocate(answers(4))
      if (nanswers == size(answers)) then
         allocate(grown(2 * nanswers))
         grown(1:nanswers) = answers(1:nanswers)
         call move_alloc(grown, answers)
      endif
      nanswers = nanswers + 1
      k = nanswers
   endif
   answers(k)%id = b%id
   answers(k)%state = state
   answers(k)%path = ''
   if (state == 1) answers(k)%path = path
   if (state == 1) then
      if (b%kind == 2) then
         call recent_add(path)
      else
         call recent_add(parent_path(path))
      endif
   endif
   b%done = .true.
   endsubroutine answer

   recursive subroutine confirm(b)
   !< The Open / Save / Choose button, Enter in the name field, a double-click on a file.
   type(browser_t), intent(inout) :: b         !< Browser.
   character(len=:), allocatable  :: p         !< The name, absolute.
   logical                        :: sel_folder !< A folder is chosen.
   logical                        :: entered   !< Entered (not used).

   sel_folder = .false.
   if (b%selected > 0) sel_folder = b%all(b%selected)%folder
   if (b%kind == 2) then
      if (sel_folder) then
         call answer(b, 1, join(b%folder, b%all(b%selected)%name))
      else
         call answer(b, 1, b%folder)
      endif
      return
   endif
   if (len(b%name_text) == 0) then
      if (sel_folder) then
         entered = go(b, join(b%folder, b%all(b%selected)%name))
      elseif (b%kind == 0) then
         b%error = 'choose a file'
      else
         b%error = 'type a name for the file'
      endif
      return
   endif
   p = normal(b%name_text, b%folder)
   if (is_dir(p)) then
      b%name_text = ''
      entered = go(b, p)
      return
   endif
   if (b%kind == 0) then
      if (.not. exists(p)) then
         b%error = p//': no such file'
         return
      endif
      call answer(b, 1, p)
      return
   endif
   if (.not. is_dir(parent_path(p))) then
      b%error = parent_path(p)//': no such folder'
      return
   endif
   if (exists(p)) then ! replacing a file is asked first
      b%asking = .true.
      b%asking_path = p
      return
   endif
   call answer(b, 1, p)
   endsubroutine confirm

   recursive subroutine path_entered(b)
   !< Enter in the path field: a folder is entered; a file (or, to save, a new name in an existing folder) is taken as
   !< the name.
   type(browser_t), intent(inout) :: b       !< Browser.
   character(len=:), allocatable  :: p       !< The path, absolute.
   logical                        :: entered !< Entered.

   p = normal(b%path_text, b%folder)
   if (is_dir(p)) then
      entered = go(b, p)
      return
   endif
   if (b%kind /= 2 .and. is_dir(parent_path(p))) then
      if (go(b, parent_path(p))) then
         b%name_text = file_name(p)
         call confirm(b)
         return
      endif
   endif
   if (b%kind == 2) then
      b%error = p//': no such folder'
   else
      b%error = p//': no such file or folder'
   endif
   b%path_text = b%folder
   endsubroutine path_entered

   recursive function complete(b, text) result(out)
   !< Tab in the path field: the last part completed to the longest prefix common to the names that start with it; a
   !< single folder gets its separator.
   type(browser_t),  intent(in)  :: b      !< Browser.
   character(len=*), intent(in)  :: text   !< The field's text.
   character(len=:), allocatable :: out    !< Completed.
   type(browser_t), target       :: listing !< The folder's names (collect's list).
   character(len=:), allocatable :: head, prefix, dir, common, name !< Parts.
   integer                       :: cut, k, m, nfound !< Separator, entry, common length, matches.
   logical                       :: last_folder !< The one match is a folder.

   cut = 0
   do k = len(text), 1, -1
      if (is_sep(text(k:k))) then
         cut = k
         exit
      endif
   enddo
   head = text(1:cut)
   prefix = text(cut + 1:)
   if (len(head) == 0) then
      dir = b%folder
   else
      dir = normal(head, b%folder)
   endif
   out = text
   allocate(listing%all(16))
   listing%nall = 0
   if (.not. SDL_EnumerateDirectory(os_cstr(dir), c_funloc(collect), c_loc(listing))) return
   nfound = 0
   last_folder = .false.
   common = ''
   do k = 1, listing%nall
      name = listing%all(k)%name
      if (len(name) < len(prefix)) cycle
      if (name(1:len(prefix)) /= prefix) cycle
      if (len(name) > 0) then
         if (name(1:1) == '.' .and. .not. b%hidden) then
            if (len(prefix) == 0) cycle
            if (prefix(1:1) /= '.') cycle
         endif
      endif
      nfound = nfound + 1
      if (nfound == 1) then
         common = name
      else
         m = 0
         do while (m < len(common) .and. m < len(name))
            if (common(m + 1:m + 1) /= name(m + 1:m + 1)) exit
            m = m + 1
         enddo
         common = common(1:m)
      endif
      last_folder = is_dir(join(dir, name))
   enddo
   if (nfound == 0) return
   out = head//common
   if (nfound == 1 .and. last_folder) out = out//SEP
   endfunction complete

   ! ---- drawing helpers ----------------------------------------------------------------------------------------------
   recursive subroutine part(name)
   !< The last item's rectangle, as the browser's part `name`.
   character(len=*), intent(in) :: name    !< Part.
   type(part_t), allocatable    :: grown(:) !< The parts, grown.
   type(im_vec2)                :: a, z    !< Corners.
   integer                      :: k       !< Part.

   a = igGetItemRectMin()
   z = igGetItemRectMax()
   do k = 1, nparts
      if (parts(k)%name == name) exit
   enddo
   if (k > nparts) then
      if (.not. allocated(parts)) allocate(parts(32))
      if (nparts == size(parts)) then
         allocate(grown(2 * nparts))
         grown(1:nparts) = parts(1:nparts)
         call move_alloc(grown, parts)
      endif
      nparts = nparts + 1
      k = nparts
      parts(k)%name = name
   endif
   parts(k)%rect = [a%x, a%y, z%x, z%y]
   endsubroutine part

   recursive function role(name) result(c)
   !< A palette role's colour, opaque.
   character(len=*), intent(in) :: name !< Role.
   type(im_vec4)                :: c    !< Colour.
   real(c_float)                :: rgba(4) !< Its components.
   integer(c_int)               :: s    !< Status (not used).

   rgba = 1.0_c_float
   s = style_palette_color(name, rgba)
   c = im_vec4(rgba(1), rgba(2), rgba(3), 1.0_c_float)
   endfunction role

   recursive function style_vec(index) result(v)
   !< Members of ImGuiStyle (floats, from 1): 5 DisabledAlpha, 20-21 FramePadding, 24-25 ItemSpacing.
   integer, intent(in)    :: index !< Float index.
   real(c_float)          :: v     !< Value.
   real(c_float), pointer :: s(:)  !< The style, as floats.

   call c_f_pointer(igGetStyle(), s, [32])
   v = s(index)
   endfunction style_vec

   recursive subroutine tooltip(text)
   !< SetItemTooltip("%s", text).
   character(len=*), intent(in) :: text !< Text.

   if (.not. igIsItemHovered(ImGuiHoveredFlags_ForTooltip)) return
   if (.not. igBeginTooltipEx(TOOLTIP_OVERRIDE_PREVIOUS, 0_c_int)) return
   call igTextUnformatted(os_cstr(text), c_null_ptr)
   call igEndTooltip()
   endsubroutine tooltip

   recursive subroutine text_colored(col, text)
   !< TextColored(col, "%s", text).
   type(im_vec4),    intent(in) :: col  !< Colour.
   character(len=*), intent(in) :: text !< Text.

   call igPushStyleColor_Vec4(ImGuiCol_Text, col)
   call igTextUnformatted(os_cstr(text), c_null_ptr)
   call igPopStyleColor(1_c_int)
   endsubroutine text_colored

   recursive subroutine text_disabled(text)
   !< TextDisabled("%s", text).
   character(len=*), intent(in) :: text !< Text.
   type(im_vec4), pointer       :: c    !< The style's disabled text colour.

   call c_f_pointer(igGetStyleColorVec4(ImGuiCol_TextDisabled), c)
   call text_colored(c, text)
   endsubroutine text_disabled

   recursive subroutine text_wrapped(text)
   !< TextWrapped("%s", text) (no wrap position set around it).
   character(len=*), intent(in) :: text !< Text.

   call igPushTextWrapPos(0.0_c_float)
   call igTextUnformatted(os_cstr(text), c_null_ptr)
   call igPopTextWrapPos()
   endsubroutine text_wrapped

   recursive function text_x(text) result(w)
   !< CalcTextSize(text).x.
   character(len=*), intent(in) :: text !< Text.
   real(c_float)                :: w    !< Width.
   type(im_vec2)                :: s    !< Size.

   s = igCalcTextSize(os_cstr(text), c_null_ptr, .false._c_bool, -1.0_c_float)
   w = s%x
   endfunction text_x

   recursive function avail_x() result(w)
   !< GetContentRegionAvail().x.
   real(c_float) :: w !< Width.
   type(im_vec2) :: a !< Region.

   a = igGetContentRegionAvail()
   w = a%x
   endfunction avail_x

   recursive function button(label, w) result(pressed)
   !< Button(label, (w, 0)).
   character(len=*), intent(in) :: label   !< Label.
   real(c_float),    intent(in) :: w       !< Width (0: the label's).
   logical                      :: pressed !< Pressed.

   pressed = igButton(os_cstr(label), im_vec2(w, 0.0_c_float))
   endfunction button

   recursive function text_callback(data) result(r) bind(C, name='figure_os_browser_text_callback')
   !< The text fields' callback: the buffer grown on Dear ImGui's request; Tab completes the path field.
   type(c_ptr), value                  :: data   !< ImGuiInputTextCallbackData.
   integer(c_int)                      :: r      !< 0.
   type(input_callback_data), pointer  :: cb     !< ... its members.
   character(kind=c_char), allocatable :: grown(:) !< The buffer, grown.
   character(kind=c_char), pointer     :: raw(:)   !< The text.
   character(len=:), allocatable       :: text, done !< The text, completed.
   integer                             :: k      !< Byte.

   r = 0_c_int
   call c_f_pointer(data, cb)
   if (iand(cb%event_flag, ImGuiInputTextFlags_CallbackResize) /= 0_c_int) then
      if (.not. associated(cb_buf)) return
      allocate(grown(max(int(cb%buf_size), int(cb%buf_text_len) + 1, size(cb_buf%b))))
      grown = c_null_char
      grown(1:size(cb_buf%b)) = cb_buf%b
      call move_alloc(grown, cb_buf%b)
      cb%buf = c_loc(cb_buf%b)
      return
   endif
   if (iand(cb%event_flag, ImGuiInputTextFlags_CallbackCompletion) /= 0_c_int .and. cb_complete .and.          &
       nbrowsers > 0) then
      allocate(character(len=max(int(cb%buf_text_len), 0)) :: text)
      if (cb%buf_text_len > 0_c_int) then
         call c_f_pointer(cb%buf, raw, [cb%buf_text_len])
         do k = 1, int(cb%buf_text_len)
            text(k:k) = raw(k)
         enddo
      endif
      done = complete(browsers(1), text)
      if (done /= text .or. len(done) /= len(text)) then
         call ImGuiInputTextCallbackData_DeleteChars(data, 0_c_int, cb%buf_text_len)
         call ImGuiInputTextCallbackData_InsertChars(data, 0_c_int, os_cstr(done), c_null_ptr)
      endif
   endif
   endfunction text_callback

   recursive function text_field(label, hint, s, tb, flags, completion) result(entered)
   !< A text field over `s` (Dear ImGui's resize callback), with Tab completion when `completion`.
   character(len=*),              intent(in)            :: label      !< Label.
   character(len=*),              intent(in)            :: hint       !< Hint.
   character(len=:), allocatable, intent(inout)         :: s          !< Text.
   type(text_buf),   target,      intent(inout)         :: tb         !< Its buffer.
   integer(c_int),                intent(in)            :: flags      !< ImGuiInputTextFlags.
   logical,                       intent(in)            :: completion !< Tab completes paths.
   logical                                              :: entered    !< Enter pressed.
   integer(c_int)                                       :: f          !< Flags with the callbacks'.
   integer                                              :: k, n       !< Byte, length.

   if (.not. allocated(s)) s = ''
   if (allocated(tb%b)) then
      if (size(tb%b) < len(s) + 1) deallocate(tb%b)
   endif
   if (.not. allocated(tb%b)) allocate(tb%b(max(16, len(s) + 1)))
   tb%b = c_null_char
   do k = 1, len(s)
      tb%b(k) = s(k:k)
   enddo
   f = ior(flags, ImGuiInputTextFlags_CallbackResize)
   if (completion) f = ior(f, ImGuiInputTextFlags_CallbackCompletion)
   cb_buf => tb
   cb_complete = completion
   entered = igInputTextWithHint(os_cstr(label), os_cstr(hint), c_loc(tb%b), int(size(tb%b), c_size_t), f,       &
                                 c_funloc(text_callback), c_null_ptr)
   cb_buf => null()
   cb_complete = .false.
   n = 0
   do while (n < size(tb%b))
      if (tb%b(n + 1) == c_null_char) exit
      n = n + 1
   enddo
   deallocate(s)
   allocate(character(len=n) :: s)
   do k = 1, n
      s(k:k) = tb%b(k)
   enddo
   endfunction text_field

   ! ---- drawing ------------------------------------------------------------------------------------------------------
   recursive subroutine place(b, icon, label, where, key)
   !< A place of the left column: entered on a click.
   type(browser_t),  intent(inout) :: b       !< Browser.
   character(len=*), intent(in)    :: icon    !< Its glyph.
   character(len=*), intent(in)    :: label   !< Its label.
   character(len=*), intent(in)    :: where   !< Its folder.
   character(len=*), intent(in)    :: key     !< Its part's name.
   logical                         :: entered !< Entered (not used).

   if (igSelectable_Bool(os_cstr(icon//'  '//label//'##'//key), logical(b%folder == where, c_bool), 0_c_int,       &
                         im_vec2(0.0_c_float, 0.0_c_float))) entered = go(b, where)
   call part(key)
   call tooltip(where)
   endsubroutine place

   recursive subroutine draw_places(b)
   !< The left column: home, working folder, roots, recent folders.
   type(browser_t), intent(inout) :: b       !< Browser.
   type(c_ptr)                    :: home    !< SDL's home folder.
   character(len=:), allocatable  :: p, label !< A recent folder, its label.
   logical                        :: title   !< The recent folders' title drawn.
   integer                        :: k, n_recent !< Folder, recent ones shown.
#ifdef _WIN32
   integer(c_int32_t)             :: drives  !< Drives present.
   integer                        :: n       !< Drives shown.
#endif

   home = SDL_GetUserFolder(0_c_int)
   if (c_associated(home)) call place(b, I_HOME, 'Home', normal(os_from_c(home), b%folder), 'place:home')
   call place(b, I_WORKING, 'Working folder', normal(current_dir(), b%folder), 'place:cwd')
#ifdef _WIN32
   drives = w_get_logical_drives()
   n = 0
   do k = 0, 25
      if (btest(drives, k)) then
         n = n + 1
         call place(b, I_DRIVE, achar(65 + k)//':', achar(65 + k)//':'//SEP, 'place:root:'//int_text(int(n, int64)))
      endif
   enddo
#else
   call place(b, I_DRIVE, '/', '/', 'place:root:1')
#endif
   title = .false.
   n_recent = 0
   do k = 1, nrecent
      p = recent(k)%chars()
      if (.not. is_dir(p)) cycle ! gone, or out of reach: not offered (kept in the file)
      if (.not. title) then
         call igSpacing()
         call text_disabled('Recent')
         title = .true.
      endif
      label = file_name(p)
      if (len(label) == 0) label = p
      n_recent = n_recent + 1
      call place(b, I_RECENT, label, p, 'place:recent:'//int_text(int(n_recent, int64)))
   enddo
   endsubroutine draw_places

   recursive subroutine draw_entries(b, height)
   !< The folder's entries: a sortable table, only the rows in view drawn.
   type(browser_t), intent(inout) :: b      !< Browser.
   real(c_float),   intent(in)    :: height !< Its height [pixels].
   character(len=13), parameter   :: KEYS(3) = ['sort:name    ', 'sort:size    ', 'sort:modified'] !< Headers' parts.
   real(c_float)                  :: fs     !< Font size.
   type(im_vec4)                  :: accent !< The folders' icon colour.
   type(im_vec4)                  :: ic     !< An icon's colour.
   type(im_vec4), pointer         :: dis    !< The disabled text colour.
   integer(c_int)                 :: text   !< The text colour.
   integer(c_int)                 :: col_ix, column, code !< Column, sort key, native answer.
   logical                        :: descending, changed !< Sort state.
   integer                        :: go_to, choose, r, i !< Entries acted on, row, entry.
   integer(c_int)                 :: first, last !< Rows in view.
   logical                        :: more   !< Rows to draw.
   real(real64)                   :: item_h !< Row height (not used).
   type(core_clipper)             :: clip   !< The clipper.
   type(c_ptr)                    :: dl     !< The window's draw list.
   type(im_vec2)                  :: at     !< A row's top left.
   logical                        :: off    !< A file, choosing a folder.
   logical                        :: hit    !< The row was clicked.
   logical                        :: entered !< Entered (not used).
   real(c_float)                  :: alpha  !< Disabled alpha.
   integer(c_int)                 :: icol   !< Packed colour.
   integer(c_int)                 :: tf     !< The table's flags.
   logical(c_bool)                :: column_set !< TableSetColumnIndex's answer (not used).

   fs = igGetFontSize()
   tf = ior(ior(ior(ImGuiTableFlags_Sortable, ImGuiTableFlags_ScrollY), ior(ImGuiTableFlags_RowBg,               &
            ImGuiTableFlags_BordersOuter)), ior(ImGuiTableFlags_Resizable, ImGuiTableFlags_SizingFixedFit))
   if (.not. igBeginTable(os_cstr('##entries'), 3_c_int, tf, im_vec2(0.0_c_float, height), 0.0_c_float)) return
   call igTableSetupScrollFreeze(0_c_int, 1_c_int)
   call igTableSetupColumn(os_cstr('Name'), ior(ImGuiTableColumnFlags_WidthStretch,                               &
                           ImGuiTableColumnFlags_DefaultSort), 0.0_c_float, 0_c_int)
   call igTableSetupColumn(os_cstr('Size'), ImGuiTableColumnFlags_WidthFixed, 5.5_c_float * fs, 1_c_int)
   call igTableSetupColumn(os_cstr('Modified'), ImGuiTableColumnFlags_WidthFixed, 8.0_c_float * fs, 2_c_int)
   call igTableNextRow(ImGuiTableRowFlags_Headers, 0.0_c_float)
   do col_ix = 0_c_int, 2_c_int
      column_set = igTableSetColumnIndex(col_ix)
      call igTableHeader(os_cstr(os_from_c(igTableGetColumnName_Int(col_ix))))
      call part(trim(KEYS(col_ix + 1)))
   enddo
   code = core_table_sort(column, descending, changed)
   if (code == 0_c_int .and. changed .and. column > 0_c_int) then
      b%sort_column = int(column) - 1
      b%descending = descending
      call apply_view(b)
   endif
   accent = role('accent')
   text = igGetColorU32_Col(ImGuiCol_Text, 1.0_c_float)
   go_to = 0
   choose = 0
   call core_clipper_begin(clip, int(b%nshown, c_int), -1.0_real64) ! only the rows in view: folders of many files
   do
      more = core_clipper_step(clip, first, last, item_h)
      if (.not. more) exit
      do r = int(first), int(last)
         i = b%shown(r)
         off = b%kind == 2 .and. .not. b%all(i)%folder ! choosing a folder: the files are shown, not chosen
         call igTableNextRow(0_c_int, 0.0_c_float)
         column_set = igTableSetColumnIndex(0_c_int)
         call igPushID_Int(int(r - 1, c_int))
         if (off) call igBeginDisabled(.true._c_bool)
         at = igGetCursorScreenPos()
         hit = igSelectable_Bool(os_cstr('##entry'), logical(b%selected == i, c_bool),                         &
                                 ior(ImGuiSelectableFlags_SpanAllColumns, ImGuiSelectableFlags_AllowDoubleClick), &
                                 im_vec2(0.0_c_float, 0.0_c_float))
         call part('entry:'//b%all(i)%name)
         alpha = 1.0_c_float
         if (off) alpha = style_vec(5)
         if (b%all(i)%folder) then
            ic = accent
         else
            call c_f_pointer(igGetStyleColorVec4(ImGuiCol_TextDisabled), dis)
            ic = dis
         endif
         ic%w = ic%w * alpha
         dl = igGetWindowDrawList()
         icol = igGetColorU32_Vec4(ic)
         if (b%all(i)%folder) then
            call ImDrawList_AddText_Vec2(dl, at, icol, os_cstr(I_FOLDER), c_null_ptr)
         else
            call ImDrawList_AddText_Vec2(dl, at, icol, os_cstr(I_FILE), c_null_ptr)
         endif
         if (off) then
            icol = igGetColorU32_Col(ImGuiCol_TextDisabled, 1.0_c_float)
         else
            icol = text
         endif
         call ImDrawList_AddText_Vec2(dl, im_vec2(at%x + 1.6_c_float * fs, at%y), icol, os_cstr(b%all(i)%name),  &
                                      c_null_ptr)
         if (off) call igEndDisabled()
         if (hit) then
            b%selected = i
            if (.not. b%all(i)%folder) then
               b%name_text = b%all(i)%name
            elseif (b%kind == 0) then
               b%name_text = ''
            endif
            if (igIsMouseDoubleClicked_Nil(0_c_int)) then
               if (b%all(i)%folder) then
                  go_to = i
               else
                  choose = i
               endif
            endif
         endif
         column_set = igTableSetColumnIndex(1_c_int)
         call text_disabled(b%all(i)%size_text)
         column_set = igTableSetColumnIndex(2_c_int)
         call text_disabled(b%all(i)%date_text)
         call igPopID()
      enddo
   enddo
   call core_clipper_end(clip)
   call igEndTable()
   if (go_to > 0) then
      entered = go(b, join(b%folder, b%all(go_to)%name))
   elseif (choose > 0) then
      call confirm(b)
   endif
   endsubroutine draw_entries

   recursive subroutine draw_question(b)
   !< A save over an existing file: replace it, or keep it.
   type(browser_t), intent(inout) :: b    !< Browser.
   character(len=*), parameter    :: NAME = 'Replace the file?###figure file browser replace' !< The modal.
   logical                        :: keep !< Kept.
   logical(c_bool)                :: opened !< OpenPopup's answer (not used).

   if (b%asking) then
      if (.not. igIsPopupOpen_Str(os_cstr(NAME), 0_c_int)) opened = igOpenPopup_Str(os_cstr(NAME), 0_c_int)
   endif
   if (.not. igBeginPopupModal(os_cstr(NAME), c_null_ptr,                                                       &
                               ior(ImGuiWindowFlags_AlwaysAutoResize, ImGuiWindowFlags_NoSavedSettings))) return
   call text_colored(role('warning'), I_ALERT)
   call igSameLine(0.0_c_float, -1.0_c_float)
   call igTextUnformatted(os_cstr(file_name(b%asking_path)//' exists. Replace it?'), c_null_ptr)
   if (button('Replace', 0.0_c_float)) then
      b%asking = .false.
      call answer(b, 1, b%asking_path)
      call igCloseCurrentPopup()
   endif
   call part('replace')
   call igSameLine(0.0_c_float, -1.0_c_float)
   keep = button('Cancel##keep', 0.0_c_float)
   if (.not. keep) keep = igIsKeyPressed_Bool(ImGuiKey_Escape, .false._c_bool)
   if (keep) then
      b%asking = .false.
      call igCloseCurrentPopup()
   endif
   call part('keep')
   call igEndPopup()
   endsubroutine draw_question

   recursive subroutine draw_browser(b)
   !< The browser, a modal: the path row, the error, the places and the entries, the name and the filter, the buttons.
   type(browser_t), intent(inout), target :: b        !< Browser.
   character(len=15), parameter   :: TITLES(0:2) = ['Open a file    ', 'Save as        ', 'Choose a folder'] !< Titles.
   character(len=:), allocatable  :: name             !< The modal's name.
   character(len=:), allocatable  :: keep, action, chosen, made !< Texts.
   real(c_float), pointer         :: vp(:)            !< The main viewport, as floats.
   real(c_float)                  :: fs, sx, sy       !< Font size, the modal's size.
   real(c_float)                  :: new_w, create_w, filter_w, footer, body, bw !< Widths and heights.
   logical(c_bool), target        :: open, hidden     !< The modal's close button, the hidden files' box.
   logical                        :: editing, root, enter, create, sel, entered !< States.
   integer                        :: k                !< Entry, filter.
   character(len=:), allocatable  :: p                !< A new folder.
   character(len=:), allocatable  :: reason           !< Why it was not made.
   real(c_float)                  :: fpx, isx, isy    !< FramePadding.x, ItemSpacing.
   logical(c_bool)                :: opened           !< OpenPopup's answer (not used).

   nparts = 0
   name = trim(TITLES(b%kind))//'###figure file browser '//b%id
   if (.not. igIsPopupOpen_Str(os_cstr(name), 0_c_int)) opened = igOpenPopup_Str(os_cstr(name), 0_c_int) ! again
   call c_f_pointer(igGetMainViewport(), vp, [12])
   fs = igGetFontSize()
   sx = min(vp(11) - 2.0_c_float * fs, max(0.6_c_float * vp(11), 44.0_c_float * fs))
   sy = min(vp(12) - 2.0_c_float * fs, max(0.6_c_float * vp(12), 26.0_c_float * fs))
   call igSetNextWindowSize(im_vec2(sx, sy), ImGuiCond_Appearing)
   call igSetNextWindowPos(im_vec2(vp(9) + 0.5_c_float * vp(11), vp(10) + 0.5_c_float * vp(12)), ImGuiCond_Appearing, &
                           im_vec2(0.5_c_float, 0.5_c_float))
   open = .true._c_bool
   if (.not. igBeginPopupModal(os_cstr(name), c_loc(open), ImGuiWindowFlags_NoSavedSettings)) then
      if (.not. open) call answer(b, 2, '')
      return
   endif
   ! Escape cancels (a field being edited takes its own Escape first; the new folder row closes on its own)
   editing = igIsAnyItemActive()
   if (.not. editing .and. .not. b%asking) then
      if (igIsWindowFocused(ImGuiFocusedFlags_RootAndChildWindows)) then
         if (igIsKeyPressed_Bool(ImGuiKey_Escape, .false._c_bool)) then
            if (b%new_folder) then
               b%new_folder = .false.
            else
               call answer(b, 2, '')
            endif
         endif
      endif
   endif
   fpx = style_vec(20)
   isx = style_vec(24)
   isy = style_vec(25)
   ! the path: parent, refresh, the field (Enter goes, Tab completes), new folder
   root = len(b%folder) <= root_len(b%folder)
   if (root) call igBeginDisabled(.true._c_bool)
   if (button(I_UP, 0.0_c_float)) entered = go(b, parent_path(b%folder))
   if (root) call igEndDisabled()
   call part('parent')
   call tooltip('Parent folder')
   call igSameLine(0.0_c_float, -1.0_c_float)
   if (button(I_REFRESH, 0.0_c_float)) then ! the selection kept by name
      keep = ''
      if (b%selected > 0) keep = b%all(b%selected)%name
      call list_folder(b)
      do k = 1, b%nall
         if (len(keep) > 0 .and. b%all(k)%name == keep) b%selected = k
      enddo
      call apply_view(b)
   endif
   call part('refresh')
   call tooltip('Read the folder again')
   call igSameLine(0.0_c_float, -1.0_c_float)
   new_w = text_x(I_NEW_FOLDER) + 2.0_c_float * fpx
   call igSetNextItemWidth(avail_x() - new_w - isx)
   if (text_field('##path', 'folder', b%path_text, b%tpath,                                                       &
                  ior(ImGuiInputTextFlags_EnterReturnsTrue, ImGuiInputTextFlags_ElideLeft), .true.)) then
      call path_entered(b)
      call igClearActiveID() ! shows the text set from code
   endif
   call part('path')
   call igSameLine(0.0_c_float, -1.0_c_float)
   if (button(I_NEW_FOLDER, 0.0_c_float)) then
      b%new_folder = .not. b%new_folder
      b%new_text = ''
   endif
   call part('new folder')
   call tooltip('New folder')
   if (b%new_folder) then
      call igAlignTextToFramePadding()
      call igTextUnformatted(os_cstr('New folder'), c_null_ptr)
      call igSameLine(0.0_c_float, -1.0_c_float)
      create_w = text_x('Create') + 2.0_c_float * fpx
      call igSetNextItemWidth(avail_x() - create_w - isx)
      enter = text_field('##new folder', 'name', b%new_text, b%tnew, ImGuiInputTextFlags_EnterReturnsTrue, .false.)
      call part('new folder name')
      call igSameLine(0.0_c_float, -1.0_c_float)
      create = button('Create', 0.0_c_float)
      call part('create')
      if ((enter .or. create) .and. len(b%new_text) > 0) then
         p = join(b%folder, b%new_text)
         reason = make_folder(p)
         if (len(reason) == 0) then
            made = file_name(lexically_normal(p, .false.))
            b%new_folder = .false.
            call list_folder(b)
            do k = 1, b%nall
               if (b%all(k)%name == made) b%selected = k
            enddo
         else
            b%error = p//': '//reason
         endif
      endif
   endif
   if (len(b%error) > 0) then
      call text_colored(role('error'), I_ALERT)
      call igSameLine(0.0_c_float, -1.0_c_float)
      call igPushStyleColor_Vec4(ImGuiCol_Text, role('error'))
      call text_wrapped(b%error)
      call igPopStyleColor(1_c_int)
   endif
   ! the body: places on the left, the entries on the right; the footer below
   footer = 2.0_c_float * igGetFrameHeightWithSpacing() + isy
   body = max(4.0_c_float * fs, content_avail_y() - footer)
   if (igBeginChild_Str(os_cstr('##places'), im_vec2(11.0_c_float * fs, body), ImGuiChildFlags_Borders, 0_c_int)) &
      call draw_places(b)
   call igEndChild()
   call igSameLine(0.0_c_float, -1.0_c_float)
   call draw_entries(b, body)
   ! the footer: the name and the filter, hidden files, then cancel and the action
   if (b%kind /= 2) then
      call igAlignTextToFramePadding()
      call igTextUnformatted(os_cstr('Name'), c_null_ptr)
      call igSameLine(0.0_c_float, -1.0_c_float)
      filter_w = 0.0_c_float
      if (b%nfilter > 0) filter_w = 14.0_c_float * fs + isx
      call igSetNextItemWidth(avail_x() - filter_w)
      if (b%kind == 0) then
         enter = text_field('##name', 'file to open', b%name_text, b%tname, ImGuiInputTextFlags_EnterReturnsTrue, &
                            .false.)
      else
         enter = text_field('##name', 'file name', b%name_text, b%tname, ImGuiInputTextFlags_EnterReturnsTrue,    &
                            .false.)
      endif
      if (enter) call confirm(b)
      call part('name')
      if (b%nfilter > 0) then
         call igSameLine(0.0_c_float, -1.0_c_float)
         call igSetNextItemWidth(14.0_c_float * fs)
         if (igBeginCombo(os_cstr('##filter'), os_cstr(b%filter_names(b%filter)%chars()), 0_c_int)) then
            do k = 1, b%nfilter
               if (igSelectable_Bool(os_cstr(b%filter_names(k)%chars()), logical(k == b%filter, c_bool), 0_c_int, &
                                     im_vec2(0.0_c_float, 0.0_c_float))) then
                  b%filter = k
                  call apply_view(b)
               endif
               call part('filter:'//int_text(int(k, int64)))
            enddo
            call igEndCombo()
         endif
         call part('filter')
      endif
   else
      sel = .false.
      if (b%selected > 0) sel = b%all(b%selected)%folder
      chosen = b%folder
      if (sel) chosen = join(b%folder, b%all(b%selected)%name)
      call igAlignTextToFramePadding()
      call text_disabled('Folder')
      call igSameLine(0.0_c_float, -1.0_c_float)
      call igTextUnformatted(os_cstr(chosen), c_null_ptr)
   endif
   hidden = logical(b%hidden, c_bool)
   if (igCheckbox(os_cstr('Hidden files'), c_loc(hidden))) then
      b%hidden = hidden
      call apply_view(b)
   endif
   b%hidden = hidden
   call part('hidden')
   select case (b%kind)
   case (0)
      action = 'Open'
   case (1)
      action = 'Save'
   case default
      action = 'Choose'
   endselect
   bw = max(6.0_c_float * fs, text_x(action) + 2.0_c_float * fpx)
   call igSameLine(0.0_c_float, -1.0_c_float)
   call igSetCursorPosX(igGetCursorPosX() + max(0.0_c_float, avail_x() - 2.0_c_float * bw - isx))
   if (button('Cancel', bw)) call answer(b, 2, '')
   call part('cancel')
   call igSameLine(0.0_c_float, -1.0_c_float)
   if (button(action, bw)) call confirm(b)
   call part('ok')
   call draw_question(b)
   if (b%done) call igCloseCurrentPopup()
   call igEndPopup()
   contains
      recursive function content_avail_y() result(h)
      !< GetContentRegionAvail().y.
      real(c_float) :: h !< Height.
      type(im_vec2) :: a !< Region.

      a = igGetContentRegionAvail()
      h = a%y
      endfunction content_avail_y
   endsubroutine draw_browser

   recursive function make_folder(p) result(reason)
   !< std::filesystem::create_directory: '' when made, else why not ('already exists' for a folder already there).
   character(len=*), intent(in)  :: p      !< Folder.
   character(len=:), allocatable :: reason !< Why not.
   integer(c_int)                :: t      !< What is there.
   integer(c_int)                :: e      !< errno.

   reason = ''
   t = path_type(p)
   if (t == SDL_PATHTYPE_DIRECTORY) then
      reason = 'already exists'
      return
   elseif (t /= 0_c_int) then
      reason = os_strerror(17_c_int) ! EEXIST
      return
   endif
   if (.not. is_dir(parent_path(lexically_normal(p, .false.)))) then
      reason = os_strerror(2_c_int) ! ENOENT: no parents are made
      return
   endif
   if (.not. SDL_CreateDirectory(os_cstr(p))) then
      e = os_errno()
      reason = os_strerror(e)
      if (e == 0_c_int) reason = os_sdl_error()
   endif
   endfunction make_folder

   ! ---- the native hooks ---------------------------------------------------------------------------------------------
   recursive subroutine browser_draw() bind(C, name='figure_os_browser_browser_draw')
   !< fig_file_browser_draw (the end of each frame): the front browser drawn; a browser answered closes.
   integer :: k !< Browser.

   if (nbrowsers == 0) then
      nparts = 0
      return
   endif
   call draw_browser(browsers(1))
   if (browsers(1)%done) then
      do k = 1, nbrowsers - 1
         browsers(k) = browsers(k + 1)
      enddo
      nbrowsers = nbrowsers - 1
   endif
   endsubroutine browser_draw

   recursive subroutine browser_reset(init, keep) bind(C, name='figure_os_browser_browser_reset')
   !< fig_file_browser_reset (init and shutdown): the browsers, answers, parts and recent folders forgotten.
   integer(c_int), value :: init !< 1 at an init (not used: the mode is fig_mode's).
   integer(c_int), value :: keep !< 1 when the recent folders persist (not used: persist()).

   nbrowsers = 0
   nanswers = 0
   nparts = 0
   nrecent = 0
   if (init < 0_c_int .or. keep < 0_c_int) nrecent = 0
   endsubroutine browser_reset

   recursive subroutine hooks_ready()
   !< Register the native hooks, once.

   if (hooks_set) return
   call fig_set_file_browser_hooks(c_funloc(browser_draw), c_funloc(browser_reset))
   hooks_set = .true.
   endsubroutine hooks_ready

   ! ---- the seam: the browser ----------------------------------------------------------------------------------------
   recursive function os_file_browser(kind, id, id_len, filters, filters_len, path, path_len) result(status)
   !< Open FIGURE's file browser (every mode): kind 0 open a file, 1 save a file, 2 choose a folder.
   integer(c_int), value              :: kind        !< 0 open, 1 save, 2 folder.
   character(kind=c_char), intent(in) :: id(*)       !< Dialog id (not NUL-terminated).
   integer(c_int), value              :: id_len      !< Its length.
   character(kind=c_char), intent(in) :: filters(*)  !< "name|pattern" entries separated by newlines.
   integer(c_int), value              :: filters_len !< Their length.
   character(kind=c_char), intent(in) :: path(*)     !< Where to start.
   integer(c_int), value              :: path_len    !< Its length (0: the working directory).
   integer(c_int)                     :: status      !< Status.
   character(len=:), allocatable      :: key, f, where, cwd, start, entry, x !< Texts.
   type(string)                       :: whole, pat  !< The filters, a pattern.
   type(string), allocatable          :: lines(:), xs(:) !< Filters' lines, a pattern's parts.
   type(string)                       :: bar(3)      !< A filter cut at '|'.
   type(browser_t)                    :: b           !< The new browser.
   type(browser_t), allocatable       :: grown(:)    !< The browsers, grown.
   integer                            :: k, j, n     !< Filter, extension, count.

   if (kind == 1_c_int) then
      if (os_task_refuse('app%save_file_browser', 21_c_int) == 1_c_int) then ! a task does not draw
         status = FIG_ERR_STATE
         return
      endif
   else
      if (os_task_refuse('app%open_file_browser', 21_c_int) == 1_c_int) then
         status = FIG_ERR_STATE
         return
      endif
   endif
   if (fig_mode() == 0_c_int) then
      status = os_fail(FIG_ERR_STATE, 'file browser: figure is not initialized')
      return
   endif
   if (kind < 0_c_int .or. kind > 2_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'file browser: unknown kind')
      return
   endif
   key = bytes(id, id_len)
   do k = 1, nbrowsers
      if (browsers(k)%id == key) then
         status = os_fail(FIG_ERR_STATE, 'file browser "'//key//'" is already open')
         return
      endif
   enddo
   if (dialog_pending(key)) then
      status = os_fail(FIG_ERR_STATE, 'file dialog "'//key//'" is already open')
      return
   endif
   b%id = key
   b%kind = int(kind)
   f = bytes(filters, filters_len)
   allocate(b%filter_names(0), b%filter_exts(0))
   if (len(f) > 0) then
      whole = f
      call whole%split(tokens=lines, sep=LF, keep_empty=.true.)
      n = 0
      do k = 1, size(lines)
         entry = lines(k)%chars()
         if (len(entry) == 0) cycle
         bar = lines(k)%partition(sep='|')
         if (bar(2)%len() == 0) then
            status = os_fail(FIG_ERR_ARGUMENT, 'file browser: a filter is "name|pattern", got "'//entry//'"')
            return
         endif
         n = n + 1
      enddo
      deallocate(b%filter_names, b%filter_exts)
      allocate(b%filter_names(n), b%filter_exts(n))
      n = 0
      do k = 1, size(lines)
         if (lines(k)%len() == 0) cycle
         bar = lines(k)%partition(sep='|')
         n = n + 1
         b%filter_names(n) = bar(1)
         pat = bar(3)
         call pat%split(tokens=xs, sep=';', keep_empty=.true.)
         allocate(b%filter_exts(n)%x(0))
         do j = 1, size(xs)
            x = trim_ws(xs(j)%chars())
            if (len(x) >= 2) then
               if (x(1:2) == '*.') x = x(3:) ! "*.inp" taken as "inp"
            endif
            if (len(x) > 0) call push_ext(b%filter_exts(n), lower(x))
         enddo
      enddo
      b%nfilter = n
   endif
   ! where it starts: a folder, or a file (its folder, its name proposed); relative to the working directory
   cwd = current_dir()
   where = bytes(path, path_len)
   if (len(where) == 0) where = '.'
   start = normal(where, cwd)
   b%folder = cwd
   b%name_text = ''
   if (is_dir(start)) then
      b%folder = start
   elseif (is_dir(parent_path(start))) then
      b%folder = parent_path(start)
      if (kind /= 2_c_int) b%name_text = file_name(start)
   endif
   b%folder = normal(b%folder, cwd)
   b%path_text = b%folder
   b%new_text = ''
   b%asking_path = ''
   allocate(b%all(0))
   call list_folder(b)
   if (kind == 0_c_int .and. len(b%name_text) > 0) then
      do k = 1, b%nall
         if (b%all(k)%name == b%name_text) b%selected = k
      enddo
   endif
   call recent_load()
   call hooks_ready()
   if (.not. allocated(browsers)) allocate(browsers(2))
   if (nbrowsers == size(browsers)) then
      allocate(grown(2 * nbrowsers))
      do k = 1, nbrowsers
         grown(k) = browsers(k)
      enddo
      call move_alloc(grown, browsers)
   endif
   nbrowsers = nbrowsers + 1
   browsers(nbrowsers) = b
   status = FIG_OK
   endfunction os_file_browser

   recursive subroutine push_ext(l, x)
   !< Append an extension to a filter.
   type(ext_list),   intent(inout) :: l       !< Filter.
   character(len=*), intent(in)    :: x       !< Extension.
   type(string), allocatable       :: grown(:) !< Its extensions, grown.
   integer                         :: k       !< Extension.

   allocate(grown(size(l%x) + 1))
   do k = 1, size(l%x)
      grown(k) = l%x(k)
   enddo
   grown(size(l%x) + 1) = x
   call move_alloc(grown, l%x)
   endsubroutine push_ext

   recursive function os_file_browser_settings(path, path_len) result(status)
   !< The settings file keeping the recent folders, until the program ends ('': none, memory only).
   character(kind=c_char), intent(in) :: path(*)  !< File.
   integer(c_int), value              :: path_len !< Its length.
   integer(c_int)                     :: status   !< Status.

   settings_override = .true.
   settings_named = bytes(path, path_len)
   nrecent = 0
   status = FIG_OK
   endfunction os_file_browser_settings

   recursive function os_file_browser_get(what, idx, buf, buf_len, length, count) result(status)
   !< A text of the browser in front: 0 folder, 1 entry, 2 error, 3 asking, 4 path field, 5 recent folder, 6 name field.
   integer(c_int), value                :: what    !< Query.
   integer(c_int), value                :: idx     !< Index in a list, from 1.
   character(kind=c_char), intent(out)  :: buf(*)  !< Text.
   integer(c_int), value                :: buf_len !< Buffer length.
   integer(c_int), intent(out)          :: length  !< Full length of the text.
   integer(c_int), intent(out)          :: count   !< Length of the list (1 for a text, 0 without a browser).
   integer(c_int)                       :: status  !< Status.
   character(len=:), allocatable        :: s       !< The text.
   integer                              :: k       !< Byte.

   length = 0_c_int
   count = 0_c_int
   status = FIG_OK
   if (nbrowsers == 0 .and. what /= 5_c_int) return
   s = ''
   select case (what)
   case (0_c_int)
      s = browsers(1)%folder
      count = 1_c_int
   case (1_c_int)
      count = int(browsers(1)%nshown, c_int)
      if (idx >= 1_c_int .and. idx <= count) then
         associate(e => browsers(1)%all(browsers(1)%shown(idx)))
         s = e%name
         if (e%folder) s = s//'/'
         endassociate
      endif
   case (2_c_int)
      s = browsers(1)%error
      count = 1_c_int
   case (3_c_int)
      if (browsers(1)%asking) s = '1'
      count = 1_c_int
   case (4_c_int)
      s = browsers(1)%path_text
      count = 1_c_int
   case (5_c_int)
      count = int(nrecent, c_int)
      if (idx >= 1_c_int .and. idx <= count) s = recent(idx)%chars()
   case (6_c_int)
      s = browsers(1)%name_text
      count = 1_c_int
   case default
      status = os_fail(FIG_ERR_ARGUMENT, 'file browser: unknown query')
      return
   endselect
   length = len(s, c_int)
   do k = 1, min(len(s), int(buf_len))
      buf(k) = s(k:k)
   enddo
   endfunction os_file_browser_get

   recursive function os_file_browser_rect(part_name, part_len, rect, found) result(status)
   !< A part of the browser in front, as drawn in the last frame.
   character(kind=c_char), intent(in) :: part_name(*) !< Part name.
   integer(c_int), value              :: part_len     !< Its length.
   real(c_float), intent(out)         :: rect(4)      !< xmin, ymin, xmax, ymax [pixels].
   integer(c_int), intent(out)        :: found        !< 1 if drawn.
   integer(c_int)                     :: status       !< Status.
   character(len=:), allocatable      :: key          !< The part.
   integer                            :: k            !< Part.

   found = 0_c_int
   status = FIG_OK
   key = bytes(part_name, part_len)
   do k = 1, nparts
      if (parts(k)%name == key) then
         rect = parts(k)%rect
         found = 1_c_int
         return
      endif
   enddo
   endfunction os_file_browser_rect

   recursive function browser_result(key, buf, buf_len, state, path_len) result(status)
   !< The browser's answer for `key`: state 0 while open or with no browser, else given once.
   character(len=*),       intent(in)  :: key      !< Id.
   character(kind=c_char), intent(out) :: buf(*)   !< Path chosen.
   integer(c_int),         intent(in)  :: buf_len  !< Buffer length.
   integer(c_int),         intent(out) :: state    !< State.
   integer(c_int),         intent(out) :: path_len !< Full length of the path.
   integer(c_int)                      :: status   !< Status.
   integer                             :: k, j     !< Answer, byte.

   state = 0_c_int
   path_len = 0_c_int
   status = FIG_OK
   do k = 1, nanswers
      if (answers(k)%id == key) exit
   enddo
   if (k > nanswers) return ! open, or no browser: nothing to report
   state = int(answers(k)%state, c_int)
   path_len = len(answers(k)%path, c_int)
   do j = 1, min(len(answers(k)%path), int(buf_len))
      buf(j) = answers(k)%path(j:j)
   enddo
   do j = k, nanswers - 1
      answers(j) = answers(j + 1)
   enddo
   nanswers = nanswers - 1
   endfunction browser_result

   ! ---- the seam: the system's dialogs -------------------------------------------------------------------------------
   recursive function dialog_find(key) result(k)
   !< The entry of the dialog `key` (0 if none). Called with dialogs_m held.
   character(len=*), intent(in) :: key !< Id.
   integer                      :: k   !< Entry.

   do k = 1, ndialogs
      if (dialogs(k)%d%id == key) return
   enddo
   k = 0
   endfunction dialog_find

   recursive function dialog_pending(key) result(yes)
   !< A system dialog `key` is open.
   character(len=*), intent(in) :: key !< Id.
   logical                      :: yes !< Open.
   integer                      :: k   !< Entry.

   yes = .false.
   if (.not. c_associated(dialogs_m)) return
   call SDL_LockMutex(dialogs_m)
   k = dialog_find(key)
   if (k > 0) yes = dialogs(k)%d%state == 0_c_int
   call SDL_UnlockMutex(dialogs_m)
   endfunction dialog_pending

   recursive subroutine dialog_done(userdata, filelist, filter) bind(C, name='figure_os_browser_dialog_done')
   !< SDL's dialog callback (possibly on another thread): the answer stored, the loop woken.
   type(c_ptr),    value :: userdata !< The dialog (dialog_t).
   type(c_ptr),    value :: filelist !< const char* const*: NULL on failure, the chosen paths (NULL first: none).
   integer(c_int), value :: filter   !< The filter chosen (not used).
   type(dialog_t), pointer :: d      !< Dialog.
   type(c_ptr),    pointer :: first  !< The first path.

   call c_f_pointer(userdata, d)
   call SDL_LockMutex(dialogs_m)
   if (.not. c_associated(filelist)) then
      d%state = 3_c_int
      d%error = os_sdl_error()
   else
      call c_f_pointer(filelist, first)
      if (.not. c_associated(first)) then
         d%state = 2_c_int
      else
         d%state = 1_c_int
         d%path = os_from_c(first)
      endif
   endif
   call SDL_UnlockMutex(dialogs_m)
   call os_wake() ! wake a lazy loop: the result is drawn at once
   endsubroutine dialog_done

   recursive function os_file_dialog(kind, id, id_len, filters, filters_len, path, path_len) result(status)
   !< Open the system's file dialog (window mode): kind 0 open, 1 save, 2 folder. An id with a dialog still open is
   !< refused.
   integer(c_int), value              :: kind        !< 0 open, 1 save, 2 folder.
   character(kind=c_char), intent(in) :: id(*)       !< Dialog id (not NUL-terminated).
   integer(c_int), value              :: id_len      !< Its length.
   character(kind=c_char), intent(in) :: filters(*)  !< "name|pattern" entries separated by newlines.
   integer(c_int), value              :: filters_len !< Their length.
   character(kind=c_char), intent(in) :: path(*)     !< Default location.
   integer(c_int), value              :: path_len    !< Its length (0: none).
   integer(c_int)                     :: status      !< Status.
   character(len=:), allocatable      :: key, f, where, entry !< Texts.
   type(string)                       :: whole       !< The filters.
   type(string), allocatable          :: lines(:)    !< ... their lines.
   type(string)                       :: bar(3)      !< A filter cut at '|'.
   type(dialog_t), pointer            :: d           !< The new dialog.
   type(dialog_slot), allocatable     :: grown(:)    !< The registry, grown.
   integer                            :: k, n        !< Filter, entry.
   type(c_ptr)                        :: fl          !< The filters for SDL.
   type(dialog_filter), pointer       :: fp(:)       !< The filters.
   character(kind=c_char), pointer    :: loc(:)      !< The default location.

   if (fig_mode() /= 1_c_int) then
      status = os_fail(FIG_ERR_STATE, 'file dialogs need a window: in remote and headless modes ask for the path '// &
                       'in a field')
      return
   endif
   if (kind < 0_c_int .or. kind > 2_c_int) then
      status = os_fail(FIG_ERR_ARGUMENT, 'file dialog: unknown kind')
      return
   endif
   key = bytes(id, id_len)
   do k = 1, nbrowsers
      if (browsers(k)%id == key) then
         status = os_fail(FIG_ERR_STATE, 'file browser "'//key//'" is already open')
         return
      endif
   enddo
   allocate(d)
   d%id = key
   d%state = 0_c_int
   d%path = ''
   d%error = ''
   f = bytes(filters, filters_len)
   n = 0
   allocate(d%texts(0), d%filters(0))
   if (len(f) > 0) then
      whole = f
      call whole%split(tokens=lines, sep=LF, keep_empty=.true.)
      deallocate(d%texts, d%filters)
      allocate(d%texts(2 * size(lines)), d%filters(size(lines)))
      do k = 1, size(lines)
         entry = lines(k)%chars()
         if (len(entry) == 0) cycle
         bar = lines(k)%partition(sep='|')
         if (bar(2)%len() == 0) then
            status = os_fail(FIG_ERR_ARGUMENT, 'file dialog: a filter is "name|pattern", got "'//entry//'"')
            deallocate(d)
            return
         endif
         n = n + 1
         call to_c_text(bar(1)%chars(), d%texts(2 * n - 1))
         call to_c_text(bar(3)%chars(), d%texts(2 * n))
      enddo
      do k = 1, n
         d%filters(k)%name = c_loc(d%texts(2 * k - 1)%s)
         d%filters(k)%pattern = c_loc(d%texts(2 * k)%s)
      enddo
   endif
   ! the default location, absolute: the dialog may be shown by another process (the desktop portal, zenity) that
   ! resolves a relative path against its own working directory; no location: the program's working directory
   where = bytes(path, path_len)
   if (len(where) == 0) where = '.'
   if (root_len(where) > 0) then
      where = lexically_normal(where, .true.)
   else
      where = lexically_normal(current_dir()//'/'//where, .true.)
   endif
   call to_c_text(where, d%location)
   if (.not. c_associated(dialogs_m)) dialogs_m = SDL_CreateMutex()
   call SDL_LockMutex(dialogs_m)
   k = dialog_find(key)
   if (k > 0) then
      if (dialogs(k)%d%state == 0_c_int) then
         call SDL_UnlockMutex(dialogs_m)
         status = os_fail(FIG_ERR_STATE, 'file dialog "'//key//'" is already open')
         deallocate(d)
         return
      endif
      deallocate(dialogs(k)%d)
      dialogs(k)%d => d
   else
      if (.not. allocated(dialogs)) allocate(dialogs(4))
      if (ndialogs == size(dialogs)) then
         allocate(grown(2 * ndialogs))
         do k = 1, ndialogs
            grown(k)%d => dialogs(k)%d
         enddo
         call move_alloc(grown, dialogs)
      endif
      ndialogs = ndialogs + 1
      dialogs(ndialogs)%d => d
   endif
   call SDL_UnlockMutex(dialogs_m)
   fl = c_null_ptr
   fp => d%filters ! through pointers: nvfortran takes c_loc of a pointer, not of a pointer's component
   loc => d%location%s
   if (n > 0) fl = c_loc(fp)
   select case (kind)
   case (0_c_int)
      call SDL_ShowOpenFileDialog(c_funloc(dialog_done), c_loc(d), fig_window_handle(), fl, int(n, c_int),       &
                                  c_loc(loc), .false._c_bool)
   case (1_c_int)
      call SDL_ShowSaveFileDialog(c_funloc(dialog_done), c_loc(d), fig_window_handle(), fl, int(n, c_int),       &
                                  c_loc(loc))
   case default
      call SDL_ShowOpenFolderDialog(c_funloc(dialog_done), c_loc(d), fig_window_handle(), c_loc(loc),    &
                                    .false._c_bool)
   endselect
   status = FIG_OK
   endfunction os_file_dialog

   recursive function os_file_dialog_result(id, id_len, buf, buf_len, state, path_len) result(status)
   !< The result of dialog id: state 0 still open, 1 chosen, 2 cancelled, 3 failed (FIG_ERR_FAILED with SDL's message);
   !< an id with no system dialog is the browser's. A final state is returned once.
   character(kind=c_char), intent(in)  :: id(*)    !< Dialog id.
   integer(c_int), value               :: id_len   !< Its length.
   character(kind=c_char), intent(out) :: buf(*)   !< Path chosen.
   integer(c_int), value               :: buf_len  !< Buffer length.
   integer(c_int), intent(out)         :: state    !< State.
   integer(c_int), intent(out)         :: path_len !< Full length of the path.
   integer(c_int)                      :: status   !< Status.
   character(len=:), allocatable       :: key      !< Id.
   type(dialog_t), pointer             :: d        !< The dialog answered.
   integer                             :: k, j     !< Entry, byte.

   key = bytes(id, id_len)
   state = 0_c_int
   path_len = 0_c_int
   status = FIG_OK
   k = 0
   if (c_associated(dialogs_m)) then
      call SDL_LockMutex(dialogs_m)
      k = dialog_find(key)
      if (k > 0) then
         state = dialogs(k)%d%state
         if (state /= 0_c_int) then
            d => dialogs(k)%d
            do j = k, ndialogs - 1
               dialogs(j)%d => dialogs(j + 1)%d
            enddo
            dialogs(ndialogs)%d => null()
            ndialogs = ndialogs - 1
         endif
      endif
      call SDL_UnlockMutex(dialogs_m)
   endif
   if (k == 0) then ! no system dialog with this id: FIGURE's browser, if any (else state 0)
      status = browser_result(key, buf, buf_len, state, path_len)
      return
   endif
   if (state == 0_c_int) return
   if (state == 1_c_int) then
      path_len = len(d%path, c_int)
      do j = 1, min(len(d%path), int(buf_len))
         buf(j) = d%path(j:j)
      enddo
   endif
   if (state == 3_c_int) then
#if defined(_WIN32) || defined(__APPLE__)
      status = os_fail(FIG_ERR_FAILED, 'file dialog: '//d%error)
#else
      status = os_fail(FIG_ERR_FAILED, 'file dialog: '//d%error//                                              &
                       ' (Linux needs xdg-desktop-portal or zenity at run time)')
#endif
   endif
   deallocate(d)
   endfunction os_file_dialog_result

   ! ---- helpers ------------------------------------------------------------------------------------------------------
   recursive function bytes(b, n) result(t)
   !< The first `n` bytes of `b` as text.
   character(kind=c_char), intent(in) :: b(*) !< Bytes.
   integer(c_int),         intent(in) :: n    !< Their count.
   character(len=:), allocatable      :: t    !< Text.
   integer(c_int)                     :: i    !< Byte.

   allocate(character(len=max(n, 0_c_int)) :: t)
   do i = 1_c_int, n
      t(i:i) = b(i)
   enddo
   endfunction bytes

   recursive subroutine to_c_text(s, t)
   !< `s` as a NUL-terminated array of bytes.
   character(len=*), intent(in)    :: s !< Text.
   type(c_text),     intent(inout) :: t !< Its C string.
   integer                         :: i !< Byte.

   if (allocated(t%s)) deallocate(t%s)
   allocate(t%s(len(s) + 1))
   do i = 1, len(s)
      t%s(i) = s(i:i)
   enddo
   t%s(len(s) + 1) = c_null_char
   endsubroutine to_c_text
endmodule figure_os_browser
