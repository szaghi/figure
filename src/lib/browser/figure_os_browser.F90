!< figure_os_browser, FIGURE's file browser and the system's file dialogs on the Fortran path, in Fortran.
module figure_os_browser
!< figure_os_browser, FIGURE's file browser and the system's file dialogs on the Fortran path, in Fortran.
!<
!< The seam of `figure_app`'s file dialogs and of `figure_testing`'s browser queries (szaghi/figure#15 §2, P25): the
!< same names as v0.9.0's src/paths/imgui/browser/figure_os_browser.F90 (the native layer's C++: native/figure_files.cpp's
!< browser, native/figure_native.cpp's dialogs) and the same behaviour, messages and pictures.
!<
!< **The browser** (`app%open_file_browser`, `save_file_browser`, `prefer='figure'`): a modal drawn by FIGURE in Dear
!< ImGui at the end of each frame, so it works the same in window, remote and headless modes. The native frame loop
!< draws it through the hook registered at the first browser (fig_set_file_browser_hooks: draw, at the place of the
!< frame where the C++ browser is drawn, and reset, at init and shutdown); the Fortran frame loop (H4) calls them
!< directly (`browser_draw`, `browser_reset`). It draws through the core's seam (figure_core,
!< figure_core_app, figure_core_layout, figure_core_widgets, and figure_core_browser for the tables, the closable modal,
!< the tooltip and the text field: szaghi/figure#15 G3 H9) with the C++ browser's calls in its order, its sizes in
!< single precision as the C++ computes them, so that on implementation A of the core (Dear ImGui) its draw lists are
!< the C++ browser's to the bit (figure_test_os_browser). The folder is read with SDL's filesystem API when entered and when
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
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_funloc, c_funptr,    &
                                        c_int, c_int32_t, c_int64_t, c_loc, c_long, c_null_char, c_null_funptr,    &
                                        c_null_ptr, c_ptr, c_size_t
use, intrinsic :: iso_fortran_env, only : int32, int64, real64
use figure_core_browser, only : core_text_buf, cb_begin_popup_modal_closable, cb_begin_table, cb_input_text_hint, &
                                cb_item_tooltip, cb_set_next_window_size, cb_table_column_header, cb_table_next_row, &
                                cb_table_set_column_index, cb_table_setup_column, cb_table_setup_scroll_freeze
use stringifor, only : string

implicit none
private
public :: os_file_browser, os_file_browser_get, os_file_browser_rect, os_file_browser_settings, os_file_dialog
public :: os_file_dialog_result
public :: browser_draw, browser_reset

! Lucide glyphs of the bundled icon font (src/lib/figure_icons.F90 names them ICON_*), as UTF-8
#ifdef _WIN32
character(len=1), parameter :: SEP = achar(92)  !< The preferred separator (std::filesystem's).
#else
character(len=1), parameter :: SEP = '/'        !< The preferred separator.
#endif

type, bind(C) :: dialog_filter
   !< SDL_DialogFileFilter.
   type(c_ptr) :: name    !< Its name (NUL-terminated).
   type(c_ptr) :: pattern !< Its pattern (NUL-terminated).
endtype dialog_filter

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
   type(core_text_buf)           :: tpath, tname, tnew   !< The fields' buffers.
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

character(len=:), allocatable,        save :: settings_named         !< ... this one ('' none: memory only).

interface
   module recursive function collect(userdata, dirname, fname) result(next) bind(C, name='figure_os_browser_collect')
   !< SDL_EnumerateDirectory's callback: the entry's name appended.
   type(c_ptr), value                 :: userdata   !< The browser (browser_t).
   character(kind=c_char), intent(in) :: dirname(*) !< The folder (not used).
   character(kind=c_char), intent(in) :: fname(*)   !< The name, NUL-terminated.
   integer(c_int)                     :: next       !< SDL_ENUM_CONTINUE.
   endfunction collect

   module recursive subroutine browser_draw() bind(C, name='figure_os_browser_browser_draw')
   !< fig_file_browser_draw (the end of each frame): the front browser drawn; a browser answered closes.
   endsubroutine browser_draw

   module recursive subroutine browser_reset(init, keep) bind(C, name='figure_os_browser_browser_reset')
   !< fig_file_browser_reset (init and shutdown): the browsers, answers, parts and recent folders forgotten.
   integer(c_int), value :: init !< 1 at an init (not used: the mode is hub_mode's).
   integer(c_int), value :: keep !< 1 when the recent folders persist (not used: persist()).
   endsubroutine browser_reset

   module recursive function os_file_browser(kind, id, id_len, filters, filters_len, path, path_len) result(status)
   !< Open FIGURE's file browser (every mode): kind 0 open a file, 1 save a file, 2 choose a folder.
   integer(c_int), value              :: kind        !< 0 open, 1 save, 2 folder.
   character(kind=c_char), intent(in) :: id(*)       !< Dialog id (not NUL-terminated).
   integer(c_int), value              :: id_len      !< Its length.
   character(kind=c_char), intent(in) :: filters(*)  !< "name|pattern" entries separated by newlines.
   integer(c_int), value              :: filters_len !< Their length.
   character(kind=c_char), intent(in) :: path(*)     !< Where to start.
   integer(c_int), value              :: path_len    !< Its length (0: the working directory).
   integer(c_int)                     :: status      !< Status.
   endfunction os_file_browser

   module recursive function os_file_browser_settings(path, path_len) result(status)
   !< The settings file keeping the recent folders, until the program ends ('': none, memory only).
   character(kind=c_char), intent(in) :: path(*)  !< File.
   integer(c_int), value              :: path_len !< Its length.
   integer(c_int)                     :: status   !< Status.
   endfunction os_file_browser_settings

   module recursive function os_file_browser_get(what, idx, buf, buf_len, length, count) result(status)
   !< A text of the browser in front: 0 folder, 1 entry, 2 error, 3 asking, 4 path field, 5 recent folder, 6 name field.
   integer(c_int), value                :: what    !< Query.
   integer(c_int), value                :: idx     !< Index in a list, from 1.
   character(kind=c_char), intent(out)  :: buf(*)  !< Text.
   integer(c_int), value                :: buf_len !< Buffer length.
   integer(c_int), intent(out)          :: length  !< Full length of the text.
   integer(c_int), intent(out)          :: count   !< Length of the list (1 for a text, 0 without a browser).
   integer(c_int)                       :: status  !< Status.
   endfunction os_file_browser_get

   module recursive function os_file_browser_rect(part_name, part_len, rect, found) result(status)
   !< A part of the browser in front, as drawn in the last frame.
   character(kind=c_char), intent(in) :: part_name(*) !< Part name.
   integer(c_int), value              :: part_len     !< Its length.
   real(c_float), intent(out)         :: rect(4)      !< xmin, ymin, xmax, ymax [pixels].
   integer(c_int), intent(out)        :: found        !< 1 if drawn.
   integer(c_int)                     :: status       !< Status.
   endfunction os_file_browser_rect

   module recursive subroutine dialog_done(userdata, filelist, filter) bind(C, name='figure_os_browser_dialog_done')
   !< SDL's dialog callback (possibly on another thread): the answer stored, the loop woken.
   type(c_ptr),    value :: userdata !< The dialog (dialog_t).
   type(c_ptr),    value :: filelist !< const char* const*: NULL on failure, the chosen paths (NULL first: none).
   integer(c_int), value :: filter   !< The filter chosen (not used).
   endsubroutine dialog_done

   module recursive function os_file_dialog(kind, id, id_len, filters, filters_len, path, path_len) result(status)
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
   endfunction os_file_dialog

   module recursive function os_file_dialog_result(id, id_len, buf, buf_len, state, path_len) result(status)
   !< The result of dialog id: state 0 still open, 1 chosen, 2 cancelled, 3 failed (FIG_ERR_FAILED with SDL's message);
   !< an id with no system dialog is the browser's. A final state is returned once.
   character(kind=c_char), intent(in)  :: id(*)    !< Dialog id.
   integer(c_int), value               :: id_len   !< Its length.
   character(kind=c_char), intent(out) :: buf(*)   !< Path chosen.
   integer(c_int), value               :: buf_len  !< Buffer length.
   integer(c_int), intent(out)         :: state    !< State.
   integer(c_int), intent(out)         :: path_len !< Full length of the path.
   integer(c_int)                      :: status   !< Status.
   endfunction os_file_dialog_result
endinterface
endmodule figure_os_browser
