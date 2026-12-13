# The Fortran path's operating-system layer (szaghi/figure#15 P25)

The seam is three modules, `figure_os_process`, `figure_os_task` and `figure_os_files`, the operating-system layer
under `figure_process` (`process_object`), `figure_task` (`task_object`, and `figure_base`'s refusal of drawing calls
from a task) and `figure_files` (`figure_make_folder`, `figure_remove`, `figure_set_file_time`, `figure_file_time`,
`figure_file_exists`), which stay in src/lib, one copy for both paths. The current path's modules
(src/paths/imgui/os/) are the native layer's C++ under the same names (`os_* => fig_*` of `figure_c_native`:
native/figure_process.cpp, figure_task.cpp, figure_files.cpp); the Fortran path's are here, in Fortran over SDL3's C
API and, where SDL has nothing, libc, with the same semantics, statuses and messages.

The file browser and the system's dialogs are the sibling seam src/paths/fortran/browser/. Progress, and what is
left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (P25), not here.

## Modules

- `figure_os_sdl`: the C interfaces: SDL3's processes, environments, properties, I/O streams, threads, mutexes,
  atomics, thread-local storage, filesystem and time; libc's `fork`, `setsid`, `execve`, `waitpid`, `kill`, `poll`,
  `utimes`, `mktime`, ... (POSIX), Windows' kernel32 behind `_WIN32`. Only functions with a fixed argument list
  (Apple's arm64 ABI passes variadic arguments on the stack): a file is created through SDL and a descriptor made
  close-on-exec with `ioctl(FIOCLEX)`, never `open` with a mode or `fcntl`. The constants that differ between Linux,
  Apple and the BSDs are chosen by the preprocessor.
- `figure_os_process`: captured processes (SDL_CreateProcessWithProperties, a reader thread per process draining
  the pipe and waking the frame loop, the pending/take protocol, killed at release, at fig_shutdown and at exit),
  detached ones (POSIX: the double fork, the log followed; Windows: SDL's background mode with the log opened shared).
- `figure_os_task`: tasks on SDL threads (64 MiB of stack), progress, message, failure, cooperative cancel; the task
  a thread runs in an SDL thread-local slot, for the refusal of drawing calls.
- `figure_os_files`: the file operations over SDL_CreateDirectory, SDL_RemovePath, SDL_GetPathInfo,
  SDL_EnumerateDirectory and SDL_TimeToDateTime; `utimes` (Windows: SetFileTime) and `mktime` for the file times;
  a recursive removal deletes a symbolic link without entering it.

Each registry is a list of integer handles to records allocated one by one (a record never moves while its thread
uses it), behind an SDL mutex. The native frame loop (still C++ on the Fortran path) reaches the Fortran registries
through hooks registered at the first process or task (`fig_set_process_hooks`: the capture's wait and fig_shutdown;
`fig_set_task_hooks`: the capture's wait, `fig_task_on_worker`, and `fig_task_refuse` at the native drawing entry
points); on the current path they stay NULL.

Every procedure of these modules is `recursive`, the browser's too: they run on several threads at once (the
workers, the readers, SDL's dialog callbacks, any thread for the file operations), and ifx keeps a non-recursive
procedure's locals (a local pointer as well) in static memory, shared by the threads: two workers' reports then
locked one task's mutex and unlocked the other's, and a worker ended holding a lock (figure_test_tasks hung on ifx;
`figure_test_os_paths`' stress check, 16 tasks of 2000 reports each read back, catches it at once). A task's
procedure pointer is kept in its record for the same reason.

The protocol's text (arguments, environment entries, the PATH search, the folder walk's paths) is StringiFor's
`type(string)` (§6); nothing here runs per frame.

## Tests

`src/tests/fortran/figure_test_os_paths.F90`, built by the `-fortran-a` modes, runs the same cases through both
implementations in one program and compares them to the byte: a child's output bytes (lines, a last one without a
newline, 2 MiB, standard error merged or not), exit codes, killed and detached flags, the environment and the working
folder, a program not found, detached processes and their logs; the arguments refused and their messages; a task's
progress (clamped, NaN), messages, failures, cancel, a task started from a task, the refusals (the seam's and
native's, through the hook), native's on-worker and busy queries seen from the worker; the file operations' statuses
and messages; file times written by one implementation and read by both, across daylight time's gap and overlap,
here and in children under TZ=Europe/Rome, America/New_York and UTC; a tree with a symbolic link removed without
entering it. It checks too that `process_object` and `task_object` run on the Fortran path (the C++ registries stay
empty) and that native's capture queries see them through the hooks. The public tests (`figure_test_process`,
`figure_test_tasks`, `figure_test_file_api`, `figure_test_files`) run on both paths.

The Windows branches (`_WIN32`) are compiled by CI only.
