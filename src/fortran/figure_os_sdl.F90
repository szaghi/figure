!< figure_os_sdl, the C interfaces of the Fortran path's operating-system layer: SDL3 (processes, threads, mutexes,
!< atomics, I/O streams, the filesystem) and the few libc functions SDL has no equivalent of.
module figure_os_sdl
!< figure_os_sdl, the C interfaces of the Fortran path's operating-system layer: SDL3 (processes, threads, mutexes,
!< atomics, I/O streams, the filesystem) and the few libc functions SDL has no equivalent of.
!<
!< szaghi/figure#15 P25: `figure_os_process`, `figure_os_task` and `figure_os_files` are written over these. SDL3 is
!< the portable layer; libc (POSIX) is used only where SDL has nothing: the detached double fork (`fork`, `setsid`,
!< `execve`, ...), the end of a detached process (`waitpid`, `kill`), a file's time set (`utimes`) and a local time
!< parsed (`mktime`); Windows' own calls (kernel32) sit behind `_WIN32`. Only functions with a fixed argument list
!< are bound (a variadic one, `open` with a mode or `fcntl`, is not callable portably from Fortran: Apple's arm64 ABI
!< passes the variadic arguments on the stack): files are created through SDL, and a descriptor is made
!< close-on-exec by `ioctl(FIOCLEX)`, which takes no third argument. The constants that differ between systems are
!< chosen by the preprocessor: `_WIN32` Windows, `__APPLE__` (or a BSD's macro) Apple's systems and the BSDs, none of
!< them Linux. nvfortran and ifx predefine them; gfortran predefines no target macro at all (not even `__linux__`), so
!< a gfortran build of the Fortran path for macOS or Windows passes `-D__APPLE__` or `-D_WIN32` itself (as
!< figure_remote_net; today's CI builds the -fortran modes on Linux only).
!<
!< Besides the interfaces: `os_fail` (the native layer's last error and a status, as the C++'s `fail`), `os_cstr` (a
!< NUL-terminated copy), `os_from_c` (a C string as Fortran text), `os_sdl_error` (SDL_GetError's text), `os_errno`
!< and `os_strerror`, `os_wake` (figure_hub_state's `hub_wake`: native's fig_wake while the C++ loop runs; from any
!< thread), `os_begin_thread` and `os_end_thread` (SDL's thread start's C runtime hooks).
!<
!< `os_c_text` and `os_sdl_error_text` are `os_from_c` and `os_sdl_error` as subroutines, for code that two threads
!< run at once: gfortran (16.2) keeps the length of a deferred-length function result in a `static` variable of the
!< calling procedure, one per call site, `recursive`, -frecursive and -fopenmp notwithstanding; two threads calling the
!< same site overwrite each other's length (a message cut or run past its end). An allocatable dummy argument has no
!< such variable.
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_funloc, c_funptr, c_int,      &
                                        c_int32_t, c_int64_t, c_intptr_t, c_long, c_null_char, c_null_funptr, c_ptr, &
                                        c_short, c_size_t
use figure_hub_error, only : hub_last_error_set
use figure_hub_state, only : hub_wake

implicit none
private
public :: sdl_atomic_int, sdl_path_info, sdl_date_time, c_tm, c_pollfd, c_timeval
public :: os_fail, os_cstr, os_from_c, os_sdl_error, os_errno, os_strerror, os_wake, os_begin_thread, os_end_thread
public :: os_c_text, os_sdl_error_text
public :: SDL_GetVersion, SDL_GetError, SDL_free, SDL_Delay, SDL_GetTicksNS
public :: SDL_GetPerformanceCounter, SDL_GetPerformanceFrequency, SDL_GetCurrentThreadID
public :: SDL_CreateProperties, SDL_DestroyProperties, SDL_SetPointerProperty, SDL_SetStringProperty
public :: SDL_SetNumberProperty, SDL_SetBooleanProperty, SDL_GetNumberProperty
public :: SDL_CreateEnvironment, SDL_GetEnvironment, SDL_SetEnvironmentVariable, SDL_GetEnvironmentVariable
public :: SDL_GetEnvironmentVariables, SDL_DestroyEnvironment
public :: SDL_CreateProcessWithProperties, SDL_GetProcessProperties, SDL_GetProcessOutput, SDL_WaitProcess
public :: SDL_KillProcess, SDL_DestroyProcess
public :: SDL_ReadIO, SDL_GetIOStatus, SDL_GetIOProperties, SDL_IOFromFile, SDL_GetIOSize, SDL_SeekIO, SDL_CloseIO
public :: SDL_CreateMutex, SDL_LockMutex, SDL_UnlockMutex, SDL_DestroyMutex
public :: SDL_CreateThreadWithPropertiesRuntime, SDL_WaitThread
public :: SDL_GetAtomicInt, SDL_SetAtomicInt, SDL_CompareAndSwapAtomicInt, SDL_GetTLS, SDL_SetTLS
public :: SDL_GetPathInfo, SDL_CreateDirectory, SDL_RemovePath, SDL_EnumerateDirectory, SDL_TimeToDateTime
public :: SDL_PROP_PROCESS_CREATE_ARGS_POINTER, SDL_PROP_PROCESS_CREATE_ENVIRONMENT_POINTER
public :: SDL_PROP_PROCESS_CREATE_WORKING_DIRECTORY_STRING, SDL_PROP_PROCESS_CREATE_STDIN_NUMBER
public :: SDL_PROP_PROCESS_CREATE_STDOUT_NUMBER, SDL_PROP_PROCESS_CREATE_STDOUT_POINTER
public :: SDL_PROP_PROCESS_CREATE_STDERR_NUMBER, SDL_PROP_PROCESS_CREATE_STDERR_POINTER
public :: SDL_PROP_PROCESS_CREATE_STDERR_TO_STDOUT_BOOLEAN, SDL_PROP_PROCESS_CREATE_BACKGROUND_BOOLEAN
public :: SDL_PROP_PROCESS_PID_NUMBER, SDL_PROP_IOSTREAM_FILE_DESCRIPTOR_NUMBER
public :: SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER, SDL_PROP_THREAD_CREATE_NAME_STRING
public :: SDL_PROP_THREAD_CREATE_USERDATA_POINTER, SDL_PROP_THREAD_CREATE_STACKSIZE_NUMBER
public :: SDL_PROCESS_STDIO_NULL, SDL_PROCESS_STDIO_APP, SDL_PROCESS_STDIO_REDIRECT
public :: SDL_IO_STATUS_NOT_READY, SDL_IO_SEEK_SET
public :: SDL_PATHTYPE_NONE, SDL_PATHTYPE_FILE, SDL_PATHTYPE_DIRECTORY, SDL_ENUM_CONTINUE, SDL_ENUM_FAILURE
public :: c_atexit, c_mktime
#ifdef _WIN32
public :: SDL_PROP_IOSTREAM_WINDOWS_HANDLE_POINTER, sdl_io_interface, SDL_OpenIO, SDL_iconv_string
public :: w_create_file, w_close_handle, w_set_file_time, w_open_process, w_terminate_process, w_wait_for_single_object
public :: w_get_file_attributes, w_filetime, W_INVALID_HANDLE, W_GENERIC_WRITE, W_FILE_SHARE_ALL, W_CREATE_ALWAYS
public :: W_OPEN_EXISTING, W_FILE_ATTRIBUTE_NORMAL, W_FILE_WRITE_ATTRIBUTES, W_FILE_FLAG_BACKUP_SEMANTICS
public :: W_SYNCHRONIZE, W_PROCESS_QUERY_LIMITED_INFORMATION, W_PROCESS_TERMINATE, W_WAIT_OBJECT_0
public :: W_FILE_ATTRIBUTE_REPARSE_POINT, W_INVALID_FILE_ATTRIBUTES
public :: w_enum_windows, w_get_window_thread_process_id, w_post_message, W_WM_CLOSE
#else
public :: c_fork, c_setsid, c_dup2, c_close, c_chdir, c_execve, c_write, c_read, c_exit_now, c_pipe, c_open
public :: c_ioctl, c_waitpid, c_kill, c_sysconf, c_access, c_poll, c_readlink, c_utimes
public :: C_O_RDONLY, C_O_WRONLY, C_FIOCLEX, C_SC_OPEN_MAX, C_WNOHANG, C_SIGTERM, C_SIGKILL, C_ESRCH, C_EINTR, C_X_OK
public :: C_POLLIN
#endif

! SDL3's enumerations and property names (SDL_process.h, SDL_iostream.h, SDL_thread.h, SDL_filesystem.h)
integer(c_int), parameter :: SDL_PROCESS_STDIO_NULL     = 1_c_int !< SDL_PROCESS_STDIO_NULL.
integer(c_int), parameter :: SDL_PROCESS_STDIO_APP      = 2_c_int !< SDL_PROCESS_STDIO_APP.
integer(c_int), parameter :: SDL_PROCESS_STDIO_REDIRECT = 3_c_int !< SDL_PROCESS_STDIO_REDIRECT.
integer(c_int), parameter :: SDL_IO_STATUS_NOT_READY    = 3_c_int !< SDL_IO_STATUS_NOT_READY.
integer(c_int), parameter :: SDL_IO_SEEK_SET            = 0_c_int !< SDL_IO_SEEK_SET.
integer(c_int), parameter :: SDL_PATHTYPE_NONE          = 0_c_int !< SDL_PATHTYPE_NONE: the path does not exist.
integer(c_int), parameter :: SDL_PATHTYPE_FILE          = 1_c_int !< SDL_PATHTYPE_FILE.
integer(c_int), parameter :: SDL_PATHTYPE_DIRECTORY     = 2_c_int !< SDL_PATHTYPE_DIRECTORY.
integer(c_int), parameter :: SDL_ENUM_CONTINUE          = 0_c_int !< SDL_ENUM_CONTINUE.
integer(c_int), parameter :: SDL_ENUM_FAILURE           = 2_c_int !< SDL_ENUM_FAILURE.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_ARGS_POINTER = 'SDL.process.create.args' !< Arguments.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_ENVIRONMENT_POINTER = 'SDL.process.create.environment' !< Env.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_WORKING_DIRECTORY_STRING = &
                               'SDL.process.create.working_directory' !< Working directory.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_STDIN_NUMBER = 'SDL.process.create.stdin_option' !< Stdin.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_STDOUT_NUMBER = 'SDL.process.create.stdout_option' !< Stdout.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_STDOUT_POINTER = 'SDL.process.create.stdout_source' !< Stream.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_STDERR_NUMBER = 'SDL.process.create.stderr_option' !< Stderr.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_STDERR_POINTER = 'SDL.process.create.stderr_source' !< Stream.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_STDERR_TO_STDOUT_BOOLEAN = &
                               'SDL.process.create.stderr_to_stdout' !< Standard error merged.
character(len=*), parameter :: SDL_PROP_PROCESS_CREATE_BACKGROUND_BOOLEAN = 'SDL.process.create.background' !< Detached.
character(len=*), parameter :: SDL_PROP_PROCESS_PID_NUMBER = 'SDL.process.pid' !< The child's pid.
character(len=*), parameter :: SDL_PROP_IOSTREAM_FILE_DESCRIPTOR_NUMBER = 'SDL.iostream.file_descriptor' !< Its fd.
character(len=*), parameter :: SDL_PROP_THREAD_CREATE_ENTRY_FUNCTION_POINTER = &
                               'SDL.thread.create.entry_function' !< Thread entry.
character(len=*), parameter :: SDL_PROP_THREAD_CREATE_NAME_STRING = 'SDL.thread.create.name' !< Thread name.
character(len=*), parameter :: SDL_PROP_THREAD_CREATE_USERDATA_POINTER = 'SDL.thread.create.userdata' !< Its argument.
character(len=*), parameter :: SDL_PROP_THREAD_CREATE_STACKSIZE_NUMBER = 'SDL.thread.create.stacksize' !< Its stack.
#ifdef _WIN32
character(len=*), parameter :: SDL_PROP_IOSTREAM_WINDOWS_HANDLE_POINTER = 'SDL.iostream.windows.handle' !< Its HANDLE.
#endif

type, bind(C) :: sdl_atomic_int
   !< SDL_AtomicInt (also SDL_TLSID): read and written only through SDL's atomic functions.
   integer(c_int) :: value = 0_c_int !< The value.
endtype sdl_atomic_int

type, bind(C) :: sdl_path_info
   !< SDL_PathInfo.
   integer(c_int)     :: type = 0_c_int            !< SDL_PathType.
   integer(c_int64_t) :: size = 0_c_int64_t        !< Size [bytes].
   integer(c_int64_t) :: create_time = 0_c_int64_t !< Created [ns since the epoch].
   integer(c_int64_t) :: modify_time = 0_c_int64_t !< Modified [ns since the epoch].
   integer(c_int64_t) :: access_time = 0_c_int64_t !< Read [ns since the epoch].
endtype sdl_path_info

type, bind(C) :: sdl_date_time
   !< SDL_DateTime.
   integer(c_int) :: year = 0_c_int        !< Year.
   integer(c_int) :: month = 0_c_int       !< Month [1, 12].
   integer(c_int) :: day = 0_c_int         !< Day of the month [1, 31].
   integer(c_int) :: hour = 0_c_int        !< Hour [0, 23].
   integer(c_int) :: minute = 0_c_int      !< Minute [0, 59].
   integer(c_int) :: second = 0_c_int      !< Second [0, 60].
   integer(c_int) :: nanosecond = 0_c_int  !< Nanosecond.
   integer(c_int) :: day_of_week = 0_c_int !< Day of the week [0, 6].
   integer(c_int) :: utc_offset = 0_c_int  !< Seconds east of UTC.
endtype sdl_date_time

type, bind(C) :: c_tm
   !< C's struct tm: the nine int of ISO C, then glibc's, Apple's and the BSDs' tm_gmtoff and tm_zone (Windows' struct
   !< is the nine int alone: a larger Fortran object is safe to pass).
   integer(c_int)  :: tm_sec = 0_c_int   !< Seconds.
   integer(c_int)  :: tm_min = 0_c_int   !< Minutes.
   integer(c_int)  :: tm_hour = 0_c_int  !< Hours.
   integer(c_int)  :: tm_mday = 0_c_int  !< Day of the month.
   integer(c_int)  :: tm_mon = 0_c_int   !< Month since January.
   integer(c_int)  :: tm_year = 0_c_int  !< Years since 1900.
   integer(c_int)  :: tm_wday = 0_c_int  !< Day of the week.
   integer(c_int)  :: tm_yday = 0_c_int  !< Day of the year.
   integer(c_int)  :: tm_isdst = 0_c_int !< Daylight saving time (-1: the local rule decides).
   integer(c_long) :: tm_gmtoff = 0_c_long !< Seconds east of UTC (not ISO C).
   type(c_ptr)     :: tm_zone            !< Time zone name (not ISO C).
endtype c_tm

type, bind(C) :: c_pollfd
   !< POSIX's struct pollfd.
   integer(c_int)   :: fd = -1_c_int        !< Descriptor.
   integer(c_short) :: events = 0_c_short   !< Events asked.
   integer(c_short) :: revents = 0_c_short  !< Events returned.
endtype c_pollfd

type, bind(C) :: c_timeval
   !< POSIX's struct timeval, with tv_usec always 0 (Apple's is a 32-bit int followed by padding: the bytes agree).
   integer(c_int64_t) :: tv_sec = 0_c_int64_t  !< Seconds since the epoch.
   integer(c_int64_t) :: tv_usec = 0_c_int64_t !< Microseconds (always 0 here).
endtype c_timeval

#ifdef _WIN32
type, bind(C) :: sdl_io_interface
   !< SDL_IOStreamInterface (SDL_INIT_INTERFACE: version is its size).
   integer(c_int32_t) :: version = 0_c_int32_t !< Its size [bytes].
   type(c_funptr)     :: size                  !< Sint64 size(void*).
   type(c_funptr)     :: seek                  !< Sint64 seek(void*, Sint64, SDL_IOWhence).
   type(c_funptr)     :: read                  !< size_t read(void*, void*, size_t, SDL_IOStatus*).
   type(c_funptr)     :: write                 !< size_t write(void*, const void*, size_t, SDL_IOStatus*).
   type(c_funptr)     :: flush                 !< bool flush(void*, SDL_IOStatus*).
   type(c_funptr)     :: close                 !< bool close(void*).
endtype sdl_io_interface

type, bind(C) :: w_filetime
   !< Windows' FILETIME: 100 ns ticks since 1601, in two 32-bit halves.
   integer(c_int32_t) :: low = 0_c_int32_t  !< Low half.
   integer(c_int32_t) :: high = 0_c_int32_t !< High half.
endtype w_filetime

integer(c_int32_t), parameter :: W_GENERIC_WRITE                    = int(z'40000000', c_int32_t) !< GENERIC_WRITE.
integer(c_int32_t), parameter :: W_FILE_SHARE_ALL                   = 7_c_int32_t     !< READ | WRITE | DELETE.
integer(c_int32_t), parameter :: W_CREATE_ALWAYS                    = 2_c_int32_t     !< CREATE_ALWAYS.
integer(c_int32_t), parameter :: W_OPEN_EXISTING                    = 3_c_int32_t     !< OPEN_EXISTING.
integer(c_int32_t), parameter :: W_FILE_ATTRIBUTE_NORMAL            = 128_c_int32_t   !< FILE_ATTRIBUTE_NORMAL.
integer(c_int32_t), parameter :: W_FILE_ATTRIBUTE_REPARSE_POINT     = 1024_c_int32_t  !< FILE_ATTRIBUTE_REPARSE_POINT.
integer(c_int32_t), parameter :: W_INVALID_FILE_ATTRIBUTES          = -1_c_int32_t    !< INVALID_FILE_ATTRIBUTES.
integer(c_int32_t), parameter :: W_FILE_WRITE_ATTRIBUTES            = 256_c_int32_t   !< FILE_WRITE_ATTRIBUTES.
integer(c_int32_t), parameter :: W_FILE_FLAG_BACKUP_SEMANTICS       = int(z'02000000', c_int32_t) !< A folder too.
integer(c_int32_t), parameter :: W_SYNCHRONIZE                      = int(z'00100000', c_int32_t) !< SYNCHRONIZE.
integer(c_int32_t), parameter :: W_PROCESS_QUERY_LIMITED_INFORMATION = int(z'00001000', c_int32_t) !< Its query.
integer(c_int32_t), parameter :: W_PROCESS_TERMINATE                = 1_c_int32_t     !< PROCESS_TERMINATE.
integer(c_int32_t), parameter :: W_WAIT_OBJECT_0                    = 0_c_int32_t     !< WAIT_OBJECT_0.
integer(c_int32_t), parameter :: W_WM_CLOSE                         = 16_c_int32_t    !< WM_CLOSE.
integer(c_int64_t), parameter :: W_INVALID_HANDLE                   = -1_c_int64_t    !< INVALID_HANDLE_VALUE's bits.
#else
! POSIX constants: the same on Linux, Apple and the BSDs, except where the preprocessor chooses
integer(c_int),   parameter :: C_O_RDONLY = 0_c_int  !< O_RDONLY.
integer(c_int),   parameter :: C_O_WRONLY = 1_c_int  !< O_WRONLY.
integer(c_int),   parameter :: C_WNOHANG  = 1_c_int  !< WNOHANG.
integer(c_int),   parameter :: C_SIGKILL  = 9_c_int  !< SIGKILL.
integer(c_int),   parameter :: C_SIGTERM  = 15_c_int !< SIGTERM.
integer(c_int),   parameter :: C_ESRCH    = 3_c_int  !< ESRCH.
integer(c_int),   parameter :: C_EINTR    = 4_c_int  !< EINTR.
integer(c_int),   parameter :: C_X_OK     = 1_c_int  !< X_OK.
integer(c_short), parameter :: C_POLLIN   = 1_c_short !< POLLIN.
#if defined(__APPLE__) || defined(__FreeBSD__) || defined(__NetBSD__) || defined(__OpenBSD__)
integer(c_long),  parameter :: C_FIOCLEX     = int(z'20006601', c_long) !< FIOCLEX (Apple, the BSDs: _IO('f', 1)).
integer(c_int),   parameter :: C_SC_OPEN_MAX = 5_c_int                  !< _SC_OPEN_MAX (Apple, the BSDs).
#else
integer(c_long),  parameter :: C_FIOCLEX     = int(z'5451', c_long) !< FIOCLEX (Linux).
integer(c_int),   parameter :: C_SC_OPEN_MAX = 4_c_int              !< _SC_OPEN_MAX (Linux).
#endif
#endif

interface
   ! ---- SDL: errors, time --------------------------------------------------------------------------------------------
   function SDL_GetError() result(msg) bind(C, name='SDL_GetError')
   !< The calling thread's last SDL error (NUL-terminated).
   import :: c_ptr
   implicit none
   type(c_ptr) :: msg !< The message.
   endfunction SDL_GetError

   subroutine SDL_free(mem) bind(C, name='SDL_free')
   !< Free memory SDL allocated.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: mem !< Memory.
   endsubroutine SDL_free

   subroutine SDL_Delay(ms) bind(C, name='SDL_Delay')
   !< Wait `ms` milliseconds.
   import :: c_int32_t
   implicit none
   integer(c_int32_t), value :: ms !< Milliseconds.
   endsubroutine SDL_Delay

   function SDL_GetTicksNS() result(ns) bind(C, name='SDL_GetTicksNS')
   !< Nanoseconds since SDL's start (monotonic).
   import :: c_int64_t
   implicit none
   integer(c_int64_t) :: ns !< Nanoseconds.
   endfunction SDL_GetTicksNS

   function SDL_GetPerformanceCounter() result(ticks) bind(C, name='SDL_GetPerformanceCounter')
   !< The high-resolution counter (Uint64).
   import :: c_int64_t
   implicit none
   integer(c_int64_t) :: ticks !< Ticks.
   endfunction SDL_GetPerformanceCounter

   function SDL_GetPerformanceFrequency() result(hz) bind(C, name='SDL_GetPerformanceFrequency')
   !< The counter's ticks per second (Uint64).
   import :: c_int64_t
   implicit none
   integer(c_int64_t) :: hz !< Ticks per second.
   endfunction SDL_GetPerformanceFrequency

   function SDL_GetCurrentThreadID() result(id) bind(C, name='SDL_GetCurrentThreadID')
   !< The calling thread's identifier (SDL_ThreadID, Uint64).
   import :: c_int64_t
   implicit none
   integer(c_int64_t) :: id !< Identifier.
   endfunction SDL_GetCurrentThreadID

   ! ---- SDL: properties ----------------------------------------------------------------------------------------------
   function SDL_CreateProperties() result(props) bind(C, name='SDL_CreateProperties')
   !< A new group of properties (0 on failure).
   import :: c_int32_t
   implicit none
   integer(c_int32_t) :: props !< SDL_PropertiesID.
   endfunction SDL_CreateProperties

   subroutine SDL_DestroyProperties(props) bind(C, name='SDL_DestroyProperties')
   !< Destroy a group of properties.
   import :: c_int32_t
   implicit none
   integer(c_int32_t), value :: props !< SDL_PropertiesID.
   endsubroutine SDL_DestroyProperties

   function SDL_SetPointerProperty(props, name, value) result(ok) bind(C, name='SDL_SetPointerProperty')
   !< Set a pointer property.
   import :: c_bool, c_char, c_int32_t, c_ptr
   implicit none
   integer(c_int32_t),     value      :: props   !< SDL_PropertiesID.
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   type(c_ptr),            value      :: value   !< Value.
   logical(c_bool)                    :: ok      !< Success.
   endfunction SDL_SetPointerProperty

   function SDL_SetStringProperty(props, name, value) result(ok) bind(C, name='SDL_SetStringProperty')
   !< Set a string property (copied).
   import :: c_bool, c_char, c_int32_t
   implicit none
   integer(c_int32_t),     value      :: props    !< SDL_PropertiesID.
   character(kind=c_char), intent(in) :: name(*)  !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*) !< Value, NUL-terminated.
   logical(c_bool)                    :: ok       !< Success.
   endfunction SDL_SetStringProperty

   function SDL_SetNumberProperty(props, name, value) result(ok) bind(C, name='SDL_SetNumberProperty')
   !< Set an integer property.
   import :: c_bool, c_char, c_int32_t, c_int64_t
   implicit none
   integer(c_int32_t),     value      :: props   !< SDL_PropertiesID.
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   integer(c_int64_t),     value      :: value   !< Value.
   logical(c_bool)                    :: ok      !< Success.
   endfunction SDL_SetNumberProperty

   function SDL_SetBooleanProperty(props, name, value) result(ok) bind(C, name='SDL_SetBooleanProperty')
   !< Set a boolean property.
   import :: c_bool, c_char, c_int32_t
   implicit none
   integer(c_int32_t),     value      :: props   !< SDL_PropertiesID.
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   logical(c_bool),        value      :: value   !< Value.
   logical(c_bool)                    :: ok      !< Success.
   endfunction SDL_SetBooleanProperty

   function SDL_GetNumberProperty(props, name, default_value) result(value) bind(C, name='SDL_GetNumberProperty')
   !< An integer property (`default_value` when unset).
   import :: c_char, c_int32_t, c_int64_t
   implicit none
   integer(c_int32_t),     value      :: props         !< SDL_PropertiesID.
   character(kind=c_char), intent(in) :: name(*)       !< Name, NUL-terminated.
   integer(c_int64_t),     value      :: default_value !< Default.
   integer(c_int64_t)                 :: value         !< Value.
   endfunction SDL_GetNumberProperty

   ! ---- SDL: environments --------------------------------------------------------------------------------------------
   function SDL_CreateEnvironment(populated) result(env) bind(C, name='SDL_CreateEnvironment')
   !< A new environment (populated: a copy of the C runtime's).
   import :: c_bool, c_ptr
   implicit none
   logical(c_bool), value :: populated !< Copy the program's.
   type(c_ptr)            :: env       !< SDL_Environment.
   endfunction SDL_CreateEnvironment

   function SDL_SetEnvironmentVariable(env, name, value, overwrite) result(ok) &
            bind(C, name='SDL_SetEnvironmentVariable')
   !< Set a variable of an environment.
   import :: c_bool, c_char, c_ptr
   implicit none
   type(c_ptr),            value      :: env       !< SDL_Environment.
   character(kind=c_char), intent(in) :: name(*)   !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: value(*)  !< Value, NUL-terminated.
   logical(c_bool),        value      :: overwrite !< Replace one already there.
   logical(c_bool)                    :: ok        !< Success.
   endfunction SDL_SetEnvironmentVariable

   function SDL_GetEnvironmentVariable(env, name) result(value) bind(C, name='SDL_GetEnvironmentVariable')
   !< A variable of an environment (NULL when unset).
   import :: c_char, c_ptr
   implicit none
   type(c_ptr),            value      :: env     !< SDL_Environment.
   character(kind=c_char), intent(in) :: name(*) !< Name, NUL-terminated.
   type(c_ptr)                        :: value   !< Its value (owned by SDL).
   endfunction SDL_GetEnvironmentVariable

   function SDL_GetEnvironmentVariables(env) result(vars) bind(C, name='SDL_GetEnvironmentVariables')
   !< Every variable, "NAME=value", NULL-terminated (one SDL_free frees it all).
   import :: c_ptr
   implicit none
   type(c_ptr), value :: env  !< SDL_Environment.
   type(c_ptr)        :: vars !< char**.
   endfunction SDL_GetEnvironmentVariables

   function SDL_GetEnvironment() result(env) bind(C, name='SDL_GetEnvironment')
   !< The program's environment, as SDL read it at its first use (not to be destroyed).
   import :: c_ptr
   implicit none
   type(c_ptr) :: env !< SDL_Environment.
   endfunction SDL_GetEnvironment

   subroutine SDL_DestroyEnvironment(env) bind(C, name='SDL_DestroyEnvironment')
   !< Destroy an environment.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: env !< SDL_Environment.
   endsubroutine SDL_DestroyEnvironment

   function SDL_GetVersion() result(v) bind(C, name='SDL_GetVersion')
   !< The version of the SDL linked: 1000000 major + 1000 minor + micro.
   import :: c_int
   implicit none
   integer(c_int) :: v !< Version.
   endfunction SDL_GetVersion

   ! ---- SDL: processes -----------------------------------------------------------------------------------------------
   function SDL_CreateProcessWithProperties(props) result(p) bind(C, name='SDL_CreateProcessWithProperties')
   !< Start a process (NULL on failure).
   import :: c_int32_t, c_ptr
   implicit none
   integer(c_int32_t), value :: props !< SDL_PropertiesID.
   type(c_ptr)               :: p     !< SDL_Process.
   endfunction SDL_CreateProcessWithProperties

   function SDL_GetProcessProperties(p) result(props) bind(C, name='SDL_GetProcessProperties')
   !< A process's properties (its pid).
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr), value :: p     !< SDL_Process.
   integer(c_int32_t) :: props !< SDL_PropertiesID.
   endfunction SDL_GetProcessProperties

   function SDL_GetProcessOutput(p) result(io) bind(C, name='SDL_GetProcessOutput')
   !< The stream of a process's output (SDL_PROCESS_STDIO_APP), owned by the process.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: p  !< SDL_Process.
   type(c_ptr)        :: io !< SDL_IOStream.
   endfunction SDL_GetProcessOutput

   function SDL_WaitProcess(p, block, exitcode) result(ended) bind(C, name='SDL_WaitProcess')
   !< True once the process has ended (block: wait for it); reaps it.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value         :: p        !< SDL_Process.
   logical(c_bool), value         :: block    !< Wait.
   integer(c_int),  intent(inout) :: exitcode !< Its exit code.
   logical(c_bool)                :: ended    !< It has ended.
   endfunction SDL_WaitProcess

   function SDL_KillProcess(p, force) result(ok) bind(C, name='SDL_KillProcess')
   !< Ask a process to end (force: at once).
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr),     value :: p     !< SDL_Process.
   logical(c_bool), value :: force !< SIGKILL / TerminateProcess.
   logical(c_bool)        :: ok    !< Success.
   endfunction SDL_KillProcess

   subroutine SDL_DestroyProcess(p) bind(C, name='SDL_DestroyProcess')
   !< Forget a process (it goes on if running).
   import :: c_ptr
   implicit none
   type(c_ptr), value :: p !< SDL_Process.
   endsubroutine SDL_DestroyProcess

   ! ---- SDL: I/O streams ---------------------------------------------------------------------------------------------
   function SDL_ReadIO(io, buf, size) result(n) bind(C, name='SDL_ReadIO')
   !< Read up to `size` bytes.
   import :: c_char, c_ptr, c_size_t
   implicit none
   type(c_ptr),            value       :: io     !< SDL_IOStream.
   character(kind=c_char), intent(out) :: buf(*) !< Buffer.
   integer(c_size_t),      value       :: size   !< Its size [bytes].
   integer(c_size_t)                   :: n      !< Bytes read.
   endfunction SDL_ReadIO

   function SDL_GetIOStatus(io) result(status) bind(C, name='SDL_GetIOStatus')
   !< The stream's status after its last operation.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr), value :: io     !< SDL_IOStream.
   integer(c_int)     :: status !< SDL_IOStatus.
   endfunction SDL_GetIOStatus

   function SDL_GetIOProperties(io) result(props) bind(C, name='SDL_GetIOProperties')
   !< A stream's properties (its file descriptor).
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr), value :: io    !< SDL_IOStream.
   integer(c_int32_t) :: props !< SDL_PropertiesID.
   endfunction SDL_GetIOProperties

   function SDL_IOFromFile(file, mode) result(io) bind(C, name='SDL_IOFromFile')
   !< Open a file (UTF-8 name, fopen's modes); NULL on failure.
   import :: c_char, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: file(*) !< Name, NUL-terminated.
   character(kind=c_char), intent(in) :: mode(*) !< Mode, NUL-terminated.
   type(c_ptr)                        :: io      !< SDL_IOStream.
   endfunction SDL_IOFromFile

   function SDL_GetIOSize(io) result(size) bind(C, name='SDL_GetIOSize')
   !< A stream's size [bytes] (negative on failure).
   import :: c_int64_t, c_ptr
   implicit none
   type(c_ptr), value :: io   !< SDL_IOStream.
   integer(c_int64_t) :: size !< Size.
   endfunction SDL_GetIOSize

   function SDL_SeekIO(io, offset, whence) result(at) bind(C, name='SDL_SeekIO')
   !< Move in a stream.
   import :: c_int, c_int64_t, c_ptr
   implicit none
   type(c_ptr),        value :: io     !< SDL_IOStream.
   integer(c_int64_t), value :: offset !< Offset [bytes].
   integer(c_int),     value :: whence !< SDL_IOWhence.
   integer(c_int64_t)        :: at     !< The new position (negative on failure).
   endfunction SDL_SeekIO

   function SDL_CloseIO(io) result(ok) bind(C, name='SDL_CloseIO')
   !< Close a stream.
   import :: c_bool, c_ptr
   implicit none
   type(c_ptr), value :: io !< SDL_IOStream.
   logical(c_bool)    :: ok !< Success.
   endfunction SDL_CloseIO

   ! ---- SDL: mutexes, threads, atomics, thread-local storage ---------------------------------------------------------
   function SDL_CreateMutex() result(m) bind(C, name='SDL_CreateMutex')
   !< A new (recursive) mutex; NULL on failure.
   import :: c_ptr
   implicit none
   type(c_ptr) :: m !< SDL_Mutex.
   endfunction SDL_CreateMutex

   subroutine SDL_LockMutex(m) bind(C, name='SDL_LockMutex')
   !< Lock a mutex.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: m !< SDL_Mutex.
   endsubroutine SDL_LockMutex

   subroutine SDL_UnlockMutex(m) bind(C, name='SDL_UnlockMutex')
   !< Unlock a mutex.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: m !< SDL_Mutex.
   endsubroutine SDL_UnlockMutex

   subroutine SDL_DestroyMutex(m) bind(C, name='SDL_DestroyMutex')
   !< Destroy a mutex.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: m !< SDL_Mutex.
   endsubroutine SDL_DestroyMutex

   function SDL_CreateThreadWithPropertiesRuntime(props, begin_fn, end_fn) result(thread) &
            bind(C, name='SDL_CreateThreadWithPropertiesRuntime')
   !< Start a thread (SDL_CreateThreadWithProperties, a macro over this); NULL on failure.
   import :: c_funptr, c_int32_t, c_ptr
   implicit none
   integer(c_int32_t), value :: props    !< SDL_PropertiesID.
   type(c_funptr),     value :: begin_fn !< _beginthreadex on Windows, else NULL.
   type(c_funptr),     value :: end_fn   !< _endthreadex on Windows, else NULL.
   type(c_ptr)               :: thread   !< SDL_Thread.
   endfunction SDL_CreateThreadWithPropertiesRuntime

   subroutine SDL_WaitThread(thread, status) bind(C, name='SDL_WaitThread')
   !< Wait for a thread's end and free it.
   import :: c_ptr
   implicit none
   type(c_ptr), value :: thread !< SDL_Thread.
   type(c_ptr), value :: status !< int* (NULL: not wanted).
   endsubroutine SDL_WaitThread

   function SDL_GetAtomicInt(a) result(v) bind(C, name='SDL_GetAtomicInt')
   !< Read an atomic int.
   import :: c_int, sdl_atomic_int
   implicit none
   type(sdl_atomic_int), intent(inout) :: a !< The atomic.
   integer(c_int)                      :: v !< Its value.
   endfunction SDL_GetAtomicInt

   function SDL_SetAtomicInt(a, v) result(old) bind(C, name='SDL_SetAtomicInt')
   !< Write an atomic int.
   import :: c_int, sdl_atomic_int
   implicit none
   type(sdl_atomic_int), intent(inout) :: a   !< The atomic.
   integer(c_int),       value         :: v   !< New value.
   integer(c_int)                      :: old !< Previous value.
   endfunction SDL_SetAtomicInt

   function SDL_CompareAndSwapAtomicInt(a, oldval, newval) result(ok) bind(C, name='SDL_CompareAndSwapAtomicInt')
   !< Set an atomic int to `newval` if it is `oldval`.
   import :: c_bool, c_int, sdl_atomic_int
   implicit none
   type(sdl_atomic_int), intent(inout) :: a      !< The atomic.
   integer(c_int),       value         :: oldval !< Expected value.
   integer(c_int),       value         :: newval !< New value.
   logical(c_bool)                     :: ok     !< Swapped.
   endfunction SDL_CompareAndSwapAtomicInt

   function SDL_GetTLS(id) result(value) bind(C, name='SDL_GetTLS')
   !< The calling thread's value of a thread-local slot (NULL if none).
   import :: c_ptr, sdl_atomic_int
   implicit none
   type(sdl_atomic_int), intent(inout) :: id    !< SDL_TLSID.
   type(c_ptr)                         :: value !< Value.
   endfunction SDL_GetTLS

   function SDL_SetTLS(id, value, destructor) result(ok) bind(C, name='SDL_SetTLS')
   !< Set the calling thread's value of a thread-local slot.
   import :: c_bool, c_funptr, c_ptr, sdl_atomic_int
   implicit none
   type(sdl_atomic_int), intent(inout) :: id         !< SDL_TLSID.
   type(c_ptr),          value         :: value      !< Value.
   type(c_funptr),       value         :: destructor !< Called at the thread's end (NULL: none).
   logical(c_bool)                     :: ok         !< Success.
   endfunction SDL_SetTLS

   ! ---- SDL: filesystem, time ----------------------------------------------------------------------------------------
   function SDL_GetPathInfo(path, info) result(ok) bind(C, name='SDL_GetPathInfo')
   !< A path's type, size and times (symbolic links followed); false when it does not exist.
   import :: c_bool, c_char, sdl_path_info
   implicit none
   character(kind=c_char), intent(in)    :: path(*) !< Path, UTF-8, NUL-terminated.
   type(sdl_path_info),    intent(inout) :: info    !< Its information.
   logical(c_bool)                       :: ok      !< It exists.
   endfunction SDL_GetPathInfo

   function SDL_CreateDirectory(path) result(ok) bind(C, name='SDL_CreateDirectory')
   !< Make a folder and its missing parents (one already there: success).
   import :: c_bool, c_char
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Path, UTF-8, NUL-terminated.
   logical(c_bool)                    :: ok      !< Success.
   endfunction SDL_CreateDirectory

   function SDL_RemovePath(path) result(ok) bind(C, name='SDL_RemovePath')
   !< Remove a file or an empty folder (a symbolic link itself; one already gone: success).
   import :: c_bool, c_char
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Path, UTF-8, NUL-terminated.
   logical(c_bool)                    :: ok      !< Success.
   endfunction SDL_RemovePath

   function SDL_EnumerateDirectory(path, callback, userdata) result(ok) bind(C, name='SDL_EnumerateDirectory')
   !< Call `callback(userdata, dirname, fname)` for each entry of a folder.
   import :: c_bool, c_char, c_funptr, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: path(*)  !< Folder, UTF-8, NUL-terminated.
   type(c_funptr),         value      :: callback !< SDL_EnumerateDirectoryCallback.
   type(c_ptr),            value      :: userdata !< Its argument.
   logical(c_bool)                    :: ok       !< Success.
   endfunction SDL_EnumerateDirectory

   function SDL_TimeToDateTime(ticks, dt, local_time) result(ok) bind(C, name='SDL_TimeToDateTime')
   !< A time [ns since the epoch] as a calendar date (local_time: the local zone, localtime_r on POSIX).
   import :: c_bool, c_int64_t, sdl_date_time
   implicit none
   integer(c_int64_t),  value         :: ticks      !< SDL_Time [ns].
   type(sdl_date_time), intent(inout) :: dt         !< The date.
   logical(c_bool),     value         :: local_time !< Local (else UTC).
   logical(c_bool)                    :: ok         !< Success.
   endfunction SDL_TimeToDateTime

   ! ---- libc, every platform -----------------------------------------------------------------------------------------
   function c_atexit(fn) result(r) bind(C, name='atexit')
   !< Call `fn` at the program's exit.
   import :: c_funptr, c_int
   implicit none
   type(c_funptr), value :: fn !< void (*)(void).
   integer(c_int)        :: r  !< 0 on success.
   endfunction c_atexit

#ifdef _WIN32
   function c_mktime(tm) result(t) bind(C, name='_mktime64')
   !< A local calendar time to seconds since the epoch (normalizes tm; -1 on failure): the C runtime's 64-bit one.
#else
   function c_mktime(tm) result(t) bind(C, name='mktime')
   !< A local calendar time to seconds since the epoch (normalizes tm; -1 on failure).
#endif
   import :: c_int64_t, c_tm
   implicit none
   type(c_tm), intent(inout) :: tm !< Local time.
   integer(c_int64_t)        :: t  !< Seconds since the epoch (time_t, 64-bit).
   endfunction c_mktime

   function c_strerror(e) result(msg) bind(C, name='strerror')
   !< The text of an errno value.
   import :: c_int, c_ptr
   implicit none
   integer(c_int), value :: e   !< errno.
   type(c_ptr)           :: msg !< Its text (NUL-terminated).
   endfunction c_strerror

#if defined(__APPLE__) || defined(__FreeBSD__) || defined(__NetBSD__) || defined(__OpenBSD__)
   function c_errno_location() result(p) bind(C, name='__error')
   !< The calling thread's errno (Apple, the BSDs).
   import :: c_ptr
   implicit none
   type(c_ptr) :: p !< int*.
   endfunction c_errno_location
#elif defined(_WIN32)
   function c_errno_location() result(p) bind(C, name='_errno')
   !< The calling thread's errno (the Microsoft C runtime).
   import :: c_ptr
   implicit none
   type(c_ptr) :: p !< int*.
   endfunction c_errno_location
#else
   function c_errno_location() result(p) bind(C, name='__errno_location')
   !< The calling thread's errno (glibc, musl).
   import :: c_ptr
   implicit none
   type(c_ptr) :: p !< int*.
   endfunction c_errno_location
#endif

#ifdef _WIN32
   ! ---- Windows: SDL streams over a handle, kernel32 -----------------------------------------------------------------
   function SDL_OpenIO(iface, userdata) result(io) bind(C, name='SDL_OpenIO')
   !< A stream over the application's own functions.
   import :: c_ptr, sdl_io_interface
   implicit none
   type(sdl_io_interface), intent(in) :: iface    !< The functions.
   type(c_ptr),            value      :: userdata !< Their argument.
   type(c_ptr)                        :: io       !< SDL_IOStream.
   endfunction SDL_OpenIO

   function SDL_iconv_string(tocode, fromcode, inbuf, inbytesleft) result(out) bind(C, name='SDL_iconv_string')
   !< Text converted between encodings (SDL_free it), terminated by NULs.
   import :: c_char, c_ptr, c_size_t
   implicit none
   character(kind=c_char), intent(in) :: tocode(*)   !< Target encoding, NUL-terminated.
   character(kind=c_char), intent(in) :: fromcode(*) !< Source encoding, NUL-terminated.
   character(kind=c_char), intent(in) :: inbuf(*)    !< Text.
   integer(c_size_t),      value      :: inbytesleft !< Its length [bytes].
   type(c_ptr)                        :: out         !< The converted text.
   endfunction SDL_iconv_string

   function w_create_file(name, access, share, security, disposition, flags, template) result(h) &
            bind(C, name='CreateFileW')
   !< Open or create a file (UTF-16 name).
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr),        value :: name        !< LPCWSTR.
   integer(c_int32_t), value :: access      !< Access.
   integer(c_int32_t), value :: share       !< Share mode.
   type(c_ptr),        value :: security    !< NULL.
   integer(c_int32_t), value :: disposition !< Creation disposition.
   integer(c_int32_t), value :: flags       !< Flags and attributes.
   type(c_ptr),        value :: template    !< NULL.
   type(c_ptr)               :: h           !< HANDLE.
   endfunction w_create_file

   function w_close_handle(h) result(ok) bind(C, name='CloseHandle')
   !< Close a handle.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr), value :: h  !< HANDLE.
   integer(c_int)     :: ok !< Nonzero on success.
   endfunction w_close_handle

   function w_set_file_time(h, created, accessed, written) result(ok) bind(C, name='SetFileTime')
   !< Set a file's times.
   import :: c_int, c_ptr, w_filetime
   implicit none
   type(c_ptr),      value      :: h        !< HANDLE.
   type(c_ptr),      value      :: created  !< NULL: unchanged.
   type(w_filetime), intent(in) :: accessed !< Last access.
   type(w_filetime), intent(in) :: written  !< Last write.
   integer(c_int)               :: ok       !< Nonzero on success.
   endfunction w_set_file_time

   function w_open_process(access, inherit, pid) result(h) bind(C, name='OpenProcess')
   !< A handle on a process.
   import :: c_int, c_int32_t, c_ptr
   implicit none
   integer(c_int32_t), value :: access  !< Access.
   integer(c_int),     value :: inherit !< FALSE.
   integer(c_int32_t), value :: pid     !< Process id.
   type(c_ptr)               :: h       !< HANDLE (NULL on failure).
   endfunction w_open_process

   function w_terminate_process(h, code) result(ok) bind(C, name='TerminateProcess')
   !< End a process.
   import :: c_int, c_ptr
   implicit none
   type(c_ptr),    value :: h    !< HANDLE.
   integer(c_int), value :: code !< Its exit code.
   integer(c_int)        :: ok   !< Nonzero on success.
   endfunction w_terminate_process

   function w_wait_for_single_object(h, ms) result(r) bind(C, name='WaitForSingleObject')
   !< Wait for a handle (0 ms: poll).
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr),        value :: h  !< HANDLE.
   integer(c_int32_t), value :: ms !< Milliseconds.
   integer(c_int32_t)        :: r  !< WAIT_OBJECT_0 when signalled.
   endfunction w_wait_for_single_object

   function w_get_file_attributes(name) result(attributes) bind(C, name='GetFileAttributesW')
   !< A path's attributes (UTF-16 name).
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr), value :: name       !< LPCWSTR.
   integer(c_int32_t) :: attributes !< Attributes (INVALID_FILE_ATTRIBUTES on failure).
   endfunction w_get_file_attributes

   function w_enum_windows(callback, lparam) result(ok) bind(C, name='EnumWindows')
   !< Every top-level window given to `callback(hwnd, lparam)` (user32), until it returns FALSE.
   import :: c_funptr, c_int, c_ptr
   implicit none
   type(c_funptr), value :: callback !< WNDENUMPROC.
   type(c_ptr),    value :: lparam   !< LPARAM: the callback's data.
   integer(c_int)        :: ok       !< Nonzero on success.
   endfunction w_enum_windows

   function w_get_window_thread_process_id(hwnd, pid) result(tid) bind(C, name='GetWindowThreadProcessId')
   !< The thread and the process (pid) that made a window (user32).
   import :: c_int32_t, c_ptr
   implicit none
   type(c_ptr),        value         :: hwnd !< HWND.
   integer(c_int32_t), intent(out)   :: pid  !< Its process id.
   integer(c_int32_t)                :: tid  !< Its thread id (0 on failure).
   endfunction w_get_window_thread_process_id

   function w_post_message(hwnd, msg, wparam, lparam) result(ok) bind(C, name='PostMessageW')
   !< A message posted to a window's queue (user32).
   import :: c_int, c_int32_t, c_intptr_t, c_ptr
   implicit none
   type(c_ptr),         value :: hwnd   !< HWND.
   integer(c_int32_t),  value :: msg    !< UINT message.
   integer(c_intptr_t), value :: wparam !< WPARAM.
   integer(c_intptr_t), value :: lparam !< LPARAM.
   integer(c_int)             :: ok     !< Nonzero on success.
   endfunction w_post_message
#else
   ! ---- POSIX --------------------------------------------------------------------------------------------------------
   function c_fork() result(pid) bind(C, name='fork')
   !< A copy of the calling process.
   import :: c_int
   implicit none
   integer(c_int) :: pid !< 0 in the child, the child's pid in the parent, negative on failure.
   endfunction c_fork

   function c_setsid() result(sid) bind(C, name='setsid')
   !< A new session.
   import :: c_int
   implicit none
   integer(c_int) :: sid !< Its id.
   endfunction c_setsid

   function c_dup2(old, new) result(fd) bind(C, name='dup2')
   !< Duplicate a descriptor.
   import :: c_int
   implicit none
   integer(c_int), value :: old !< Source.
   integer(c_int), value :: new !< Target.
   integer(c_int)        :: fd  !< `new`, or -1.
   endfunction c_dup2

   function c_close(fd) result(r) bind(C, name='close')
   !< Close a descriptor.
   import :: c_int
   implicit none
   integer(c_int), value :: fd !< Descriptor.
   integer(c_int)        :: r  !< 0 on success.
   endfunction c_close

   function c_chdir(path) result(r) bind(C, name='chdir')
   !< Change the working folder.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Folder, NUL-terminated.
   integer(c_int)                     :: r       !< 0 on success.
   endfunction c_chdir

   function c_execve(path, argv, envp) result(r) bind(C, name='execve')
   !< Replace the process by a program.
   import :: c_char, c_int, c_ptr
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Program, NUL-terminated.
   type(c_ptr),            intent(in) :: argv(*) !< Arguments, NULL-terminated.
   type(c_ptr),            value      :: envp    !< Environment, NULL-terminated.
   integer(c_int)                     :: r       !< -1 (only on failure).
   endfunction c_execve

   function c_write(fd, buf, n) result(r) bind(C, name='write')
   !< Write bytes.
   import :: c_int, c_long, c_ptr, c_size_t
   implicit none
   integer(c_int),    value :: fd  !< Descriptor.
   type(c_ptr),       value :: buf !< Bytes.
   integer(c_size_t), value :: n   !< Their count.
   integer(c_long)          :: r   !< Bytes written, or -1.
   endfunction c_write

   function c_read(fd, buf, n) result(r) bind(C, name='read')
   !< Read bytes.
   import :: c_int, c_long, c_ptr, c_size_t
   implicit none
   integer(c_int),    value :: fd  !< Descriptor.
   type(c_ptr),       value :: buf !< Buffer.
   integer(c_size_t), value :: n   !< Its size.
   integer(c_long)          :: r   !< Bytes read, or -1.
   endfunction c_read

   subroutine c_exit_now(code) bind(C, name='_exit')
   !< End the process at once (no exit handlers).
   import :: c_int
   implicit none
   integer(c_int), value :: code !< Exit code.
   endsubroutine c_exit_now

   function c_pipe(fds) result(r) bind(C, name='pipe')
   !< A pipe: fds(1) the read end, fds(2) the write end.
   import :: c_int
   implicit none
   integer(c_int), intent(out) :: fds(2) !< Descriptors.
   integer(c_int)              :: r      !< 0 on success.
   endfunction c_pipe

   function c_open(path, flags) result(fd) bind(C, name='open')
   !< Open an existing file (the two fixed arguments only: no mode, so no file is created).
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< Name, NUL-terminated.
   integer(c_int),         value      :: flags   !< O_RDONLY or O_WRONLY.
   integer(c_int)                     :: fd      !< Descriptor, or -1.
   endfunction c_open

   function c_ioctl(fd, request) result(r) bind(C, name='ioctl')
   !< A device request taking no argument (FIOCLEX: close-on-exec).
   import :: c_int, c_long
   implicit none
   integer(c_int),  value :: fd      !< Descriptor.
   integer(c_long), value :: request !< Request.
   integer(c_int)         :: r       !< 0 on success.
   endfunction c_ioctl

   function c_waitpid(pid, status, options) result(r) bind(C, name='waitpid')
   !< Wait for (or poll) a child's end.
   import :: c_int
   implicit none
   integer(c_int), value       :: pid     !< Child.
   integer(c_int), intent(out) :: status  !< Its status.
   integer(c_int), value       :: options !< WNOHANG: poll.
   integer(c_int)              :: r       !< The child's pid, 0 (still running), -1.
   endfunction c_waitpid

   function c_kill(pid, sig) result(r) bind(C, name='kill')
   !< Send a signal (0: test that the process exists).
   import :: c_int
   implicit none
   integer(c_int), value :: pid !< Process.
   integer(c_int), value :: sig !< Signal.
   integer(c_int)        :: r   !< 0 on success.
   endfunction c_kill

   function c_sysconf(name) result(v) bind(C, name='sysconf')
   !< A system limit.
   import :: c_int, c_long
   implicit none
   integer(c_int), value :: name !< Its name.
   integer(c_long)       :: v    !< Its value (-1: none).
   endfunction c_sysconf

   function c_access(path, mode) result(r) bind(C, name='access')
   !< Whether the process may access a file.
   import :: c_char, c_int
   implicit none
   character(kind=c_char), intent(in) :: path(*) !< File, NUL-terminated.
   integer(c_int),         value      :: mode    !< X_OK: execute.
   integer(c_int)                     :: r       !< 0 if allowed.
   endfunction c_access

   function c_poll(fds, nfds, timeout) result(r) bind(C, name='poll')
   !< Wait for a descriptor to be readable.
   import :: c_int, c_long, c_pollfd
   implicit none
   type(c_pollfd),  intent(inout) :: fds(*)  !< Descriptors.
   integer(c_long), value         :: nfds    !< Their count (nfds_t).
   integer(c_int),  value         :: timeout !< Milliseconds.
   integer(c_int)                 :: r       !< Ready descriptors, 0 on timeout, -1.
   endfunction c_poll

   function c_readlink(path, buf, n) result(r) bind(C, name='readlink')
   !< A symbolic link's target (here: whether `path` is a link, r >= 0).
   import :: c_char, c_long, c_size_t
   implicit none
   character(kind=c_char), intent(in)  :: path(*) !< Path, NUL-terminated.
   character(kind=c_char), intent(out) :: buf(*)  !< Target.
   integer(c_size_t),      value       :: n       !< Its size.
   integer(c_long)                     :: r       !< Bytes, or -1 (not a link).
   endfunction c_readlink

   function c_utimes(path, times) result(r) bind(C, name='utimes')
   !< Set a path's access and modification times (symbolic links followed).
   import :: c_char, c_int, c_timeval
   implicit none
   character(kind=c_char), intent(in) :: path(*)  !< Path, NUL-terminated.
   type(c_timeval),        intent(in) :: times(2) !< Access, modification.
   integer(c_int)                     :: r        !< 0 on success.
   endfunction c_utimes
#endif
endinterface

contains
   recursive function os_fail(status, msg) result(s)
   !< `msg` as the native layer's last error (this thread's); `status` returned (the C++'s `fail`).
   integer(c_int),   intent(in) :: status !< Status.
   character(len=*), intent(in) :: msg    !< Message.
   integer(c_int)               :: s      !< `status`.

   call hub_last_error_set(msg)
   s = status
   endfunction os_fail

   pure recursive function os_cstr(s) result(c)
   !< `s`, NUL-terminated.
   character(len=*), intent(in)               :: s !< Text.
   character(kind=c_char, len=:), allocatable :: c !< Its C string.

   c = s//c_null_char
   endfunction os_cstr

   recursive function os_from_c(p) result(s)
   !< The C string at `p` ('' for NULL).
   type(c_ptr), intent(in)       :: p !< char*.
   character(len=:), allocatable :: s !< Its text.

   call os_c_text(p, s)
   endfunction os_from_c

   recursive subroutine os_c_text(p, s)
   !< The C string at `p` ('' for NULL): `os_from_c` for code two threads run at once.
   type(c_ptr),                   intent(in)  :: p    !< char*.
   character(len=:), allocatable, intent(out) :: s    !< Its text.
   character(kind=c_char), pointer            :: a(:) !< Its bytes.
   integer                                    :: n    !< Its length [bytes].
   integer                                    :: i    !< Byte.

   if (.not. c_associated(p)) then
      allocate(character(len=0) :: s)
      return
   endif
   call c_f_pointer(p, a, [huge(n)])
   n = 0
   do while (a(n + 1) /= c_null_char)
      n = n + 1
   enddo
   allocate(character(len=n) :: s)
   do i = 1, n
      s(i:i) = a(i)
   enddo
   endsubroutine os_c_text

   recursive function os_sdl_error() result(msg)
   !< SDL_GetError's text (this thread's).
   character(len=:), allocatable :: msg !< Text.

   call os_c_text(SDL_GetError(), msg)
   endfunction os_sdl_error

   recursive subroutine os_sdl_error_text(msg)
   !< SDL_GetError's text (this thread's): `os_sdl_error` for code two threads run at once.
   character(len=:), allocatable, intent(out) :: msg !< Text.

   call os_c_text(SDL_GetError(), msg)
   endsubroutine os_sdl_error_text

   recursive function os_errno() result(e)
   !< The calling thread's errno.
   integer(c_int)          :: e !< errno.
   integer(c_int), pointer :: p !< Its location.

   call c_f_pointer(c_errno_location(), p)
   e = p
   endfunction os_errno

   recursive function os_strerror(e) result(msg)
   !< The text of an errno value.
   integer(c_int), intent(in)    :: e   !< errno.
   character(len=:), allocatable :: msg !< Text.

   msg = os_from_c(c_strerror(e))
   endfunction os_strerror

   recursive subroutine os_wake()
   !< Wake the frame loop (native's fig_wake, figure_hub_state's `hub_wake`); any thread.

   call hub_wake()
   endsubroutine os_wake

   recursive function os_begin_thread() result(f)
   !< SDL_BeginThreadFunction: _beginthreadex on Windows (SDL_thread.h), NULL elsewhere.
   type(c_funptr) :: f !< Function pointer.
#ifdef _WIN32
   interface
      function c_beginthreadex() result(r) bind(C, name='_beginthreadex')
      !< The C runtime's thread start (only its address is taken).
      import :: c_int
      implicit none
      integer(c_int) :: r !< Unused.
      endfunction c_beginthreadex
   endinterface

   f = c_funloc(c_beginthreadex)
#else
   f = c_null_funptr
#endif
   endfunction os_begin_thread

   recursive function os_end_thread() result(f)
   !< SDL_EndThreadFunction: _endthreadex on Windows (SDL_thread.h), NULL elsewhere.
   type(c_funptr) :: f !< Function pointer.
#ifdef _WIN32
   interface
      subroutine c_endthreadex() bind(C, name='_endthreadex')
      !< The C runtime's thread end (only its address is taken).
      endsubroutine c_endthreadex
   endinterface

   f = c_funloc(c_endthreadex)
#else
   f = c_null_funptr
#endif
   endfunction os_end_thread
endmodule figure_os_sdl
