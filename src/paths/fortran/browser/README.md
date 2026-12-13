# The Fortran path's file browser and system dialogs (szaghi/figure#15 P25)

The seam is `figure_os_browser`: FIGURE's file browser (`app%open_file_browser`, `save_file_browser`, the dialogs'
`prefer='figure'`), the system's file dialogs (`app%open_file_dialog`, `save_file_dialog`, `open_folder_dialog`),
their answers (`app%file_dialog_result`) and `figure_testing`'s browser queries (`test_file_browser`,
`test_file_browser_rect`, `test_settings_file`). `figure_app` and `figure_testing` stay in src/lib, one copy for both
paths. The current path's module (src/paths/imgui/browser/) is the native layer's C++ under the same names
(`os_* => fig_*` of `figure_c_native`: native/figure_files.cpp's browser, native/figure_native.cpp's dialogs); the
Fortran path's is here, in Fortran.

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (P25), not here.

## Module

`figure_os_browser`: the browser, a modal drawn with the C++ browser's Dear ImGui calls in its order (figure_cimgui,
figure_cimgui_core, the clipper and sort glue of figure_c_native; the variadic text calls written as Dear ImGui
writes them: TextDisabled is PushStyleColor, TextUnformatted, PopStyleColor), its sizes in single precision as the
C++ computes them; the folder read with SDL's filesystem API; sizes formatted by foresight's printf (K4), dates by
SDL_TimeToDateTime; the recent folders in FIGURE's settings file (SDL_GetPrefPath), memory only headless and during a
capture; filters, settings lines and paths as StringiFor text. The system's dialogs over SDL_ShowOpenFileDialog,
SDL_ShowSaveFileDialog and SDL_ShowOpenFolderDialog, answered by a callback under an SDL mutex.

The native frame loop (still C++) draws the browser at the place of the frame where it draws the C++ one and resets
it at init and shutdown, through the hooks registered at the first browser (`fig_set_file_browser_hooks`, NULL on the
current path). The C structures read (ImGuiViewport's work rectangle, ImGuiStyle's DisabledAlpha, the text field's
callback data) are mirrored at their offsets in the vendored Dear ImGui 1.93.

## Tests

`src/tests/fortran/figure_test_os_browser.F90`, built by the `-fortran-a` modes: the same scripted session (a save
browser with two filters; sorted by size, both ways; hidden files; a tooltip; the other filter; a folder entered and
left; the new folder row's error; a save over a file asked; the path field completed by Tab and entered; cancel) runs
on the C++ browser and on this one in one headless program on the hub's C++ loop (the loop that draws the C++
browser); every frame's draw lists (commands, vertices, indices)
are compared to the bit, and the browsers' texts at each step. `figure_test_files` (the browser's behaviour, every
check) runs on this implementation in the default modes (the Fortran path since v0.9.0).

The Windows branches (`_WIN32`: drives, the hidden attribute) are compiled by CI only.
