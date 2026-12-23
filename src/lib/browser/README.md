# The Fortran path's file browser and system dialogs (szaghi/figure#15 P25)

The seam is `figure_os_browser`: FIGURE's file browser (`app%open_file_browser`, `save_file_browser`, the dialogs'
`prefer='figure'`), the system's file dialogs (`app%open_file_dialog`, `save_file_dialog`, `open_folder_dialog`), their
answers (`app%file_dialog_result`) and `figure_testing`'s browser queries (`test_file_browser`,
`test_file_browser_rect`, `test_settings_file`). `figure_app` and `figure_testing` stay in src/lib. It is the native
layer's C++ up to v0.9 (native/figure_files.cpp's browser, native/figure_native.cpp's dialogs) in Fortran, under the
same names.

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (P25), not here.

## Module

`figure_os_browser`: the browser, a modal drawn with the C++ browser's Dear ImGui calls in its order, through the core
(the variadic text calls written as Dear ImGui writes them: TextDisabled is PushStyleColor, TextUnformatted,
PopStyleColor), its sizes in single precision as the C++ computed them; the folder read with SDL's filesystem API; sizes
formatted by foresight's printf (K4), dates by SDL_TimeToDateTime; the recent folders in FIGURE's settings file
(SDL_GetPrefPath), memory only headless and during a capture; filters, settings lines and paths as StringiFor text. The
system's dialogs over SDL_ShowOpenFileDialog, SDL_ShowSaveFileDialog and SDL_ShowOpenFolderDialog, answered by a
callback under an SDL mutex.

The frame loop draws the browser at the place of the frame where the C++ loop drew its own, and resets it at init and
shutdown.

## Tests

Up to v0.9 a side-by-side test compared this seam with the C++ browser (one scripted session: a save browser with two
filters, sorting, hidden files, a tooltip, folders entered and left, a save over a file asked, the path field completed
by Tab, cancel; every frame's draw lists and the browsers' texts) in one program, to the bit. Since szaghi/figure#15 P27
its checks are recorded expectations (src/tests/recorded/, through the shared module figure_test_expect): this
implementation's outputs, recorded on the last commit where the side-by-side suite was green on gnu, nvf and ifx, then
replayed and compared to the bit. `figure_test_files` (the browser's behaviour, every check) is in the default suite.

The Windows branches (`_WIN32`: drives, the hidden attribute) are compiled by CI only.

`figure_os_browser`'s procedures are in submodules (`<module>_impl.F90`), so that a use of the module reads its
interfaces only (szaghi/figure#18; docs/guide/architecture.md).
