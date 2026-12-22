# The Fortran path's operating-system layer (szaghi/figure#15 P25)

The seam is three modules, `figure_os_process`, `figure_os_task` and `figure_os_files`, the operating-system layer under
`figure_process` (`process_object`), `figure_task` (`task_object`, and `figure_base`'s refusal of drawing calls from a
task) and `figure_files` (`figure_make_folder`, `figure_remove`, `figure_set_file_time`, `figure_file_time`,
`figure_file_exists`), which stay in src/lib. They are the native layer's C++ up to v0.9 (native/figure_process.cpp,
figure_task.cpp, figure_files.cpp) in Fortran over SDL3's C API and, where SDL has nothing, libc, with the same
semantics, statuses and messages.

The file browser and the system's dialogs are the sibling seam src/lib/browser/. Progress, and what is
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

Each registry is a list of integer handles to records allocated one by one (a record never moves while its thread uses
it), behind an SDL mutex. The frame loop calls the registries directly (the capture's wait, the shutdown, the refusal of
drawing calls from a task).

Every procedure of these modules is `recursive`, the browser's too: they run on several threads at once (the workers,
the readers, SDL's dialog callbacks, any thread for the file operations), and ifx keeps a non-recursive procedure's
locals (a local pointer as well) in static memory, shared by the threads: two workers' reports then locked one task's
mutex and unlocked the other's, and a worker ended holding a lock (figure_test_tasks hung on ifx; the side-by-side
stress check, 16 tasks of 2000 reports each read back, caught it at once). A task's procedure pointer is kept in its
record for the same reason.

The protocol's text (arguments, environment entries, the PATH search, the folder walk's paths) is StringiFor's
`type(string)` (§6); nothing here runs per frame.

## Tests

Up to v0.9 a side-by-side test compared this seam with the C++ layer, to the byte (a child's output bytes, exit codes,
the environment, detached processes and their logs, the refusals and their messages, a task's progress, messages,
failures and cancel, the file operations, file times across daylight time's gap and overlap in several time zones, a
tree with a symbolic link removed) in one program, to the bit. Since szaghi/figure#15 P27 its checks are recorded
expectations (src/tests/recorded/, through the shared module figure_test_expect): this implementation's outputs,
recorded on the last commit where the side-by-side suite was green on gnu, nvf and ifx, then replayed and compared to
the bit. The public tests (`figure_test_process`, `figure_test_tasks`, `figure_test_file_api`, `figure_test_files`) are
in the default suite.

The Windows branches (`_WIN32`) are compiled by CI only.

`figure_os_process`' procedures are in submodules (`<module>_impl.F90`), so that a use of the module reads its
interfaces only (szaghi/figure#18; docs/guide/architecture.md).
