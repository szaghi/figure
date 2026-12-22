# The Fortran path's application layer (szaghi/figure#15 G3)

The seam is one module, `figure_app_layer`, the application layer under `figure_app` (the window registry, layouts,
preferences, message boxes, size limits) and `figure_imgui` (`ig_begin`'s flag of a registered window, `ig_splitter`),
which stay in src/lib. It is native/figure_app.cpp (the native layer's C++ up to v0.9) in Fortran, with the same
arguments, statuses and messages, word for word, and the same preferences file, byte for byte.

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (G3), not here.

## Module

- `figure_app_layer`: the registry (each window a record allocated alone: ig_begin's close button writes its C bool
  through `p_open`), the layouts (the user's arrangements kept by name as Dear ImGui's settings text, the dock spaces
  laid out again on a switch or a reset), the preferences (read with SDL_LoadFile, written to `<file>.tmp` with
  SDL_SaveFile and renamed over the file with SDL_RenamePath; the window's geometry through SDL's window calls; the text
  built as native/figure_app.cpp built it: the same escapes, the same order, `std::map`'s byte order kept by sorted
  lists), the message boxes (modals stacked, Enter and Escape on the top one), the size limits, the splitter.

The Fortran frame loop (src/lib/hub/) calls the layer at each frame's start (the periodic save), to draw the
boxes, and at shutdown (the last save, everything forgotten). `ap_attach` (from `app%init*`) gives the style engine the
style kept and forgotten (figure_style_engine's `style_app_hooks`), and gives `figure_app_link`, a leaf both the core
and this layer use, the answer to a dock space's layout (`app_link_set_rebuild`: the core's `core_dock_layout_begin`
asks it there). A layout's settings text to apply (a switch to a layout, the arrangement read with the preferences) is
left in `figure_app_link` (`app_link_layout_set`, three frames asked) and applied by the frame's start hook, after the
periodic save, through the core (figure_core_settings' `core_settings_apply`: ClearIniSettings, then
LoadIniSettingsFromMemory), as the C++ hub's `fig_layout_text` and `apply_layout` did.

The preferences file is plain Fortran text over SDL3's file calls, not FiNeR (K8): its format (comments, `key = value`
lines with FIGURE's escapes, the `|`-prefixed lines of Dear ImGui's settings) is not an INI file FiNeR writes byte for
byte. A save that fails is printed once per run through SDL's log output function (SDL_Log itself is variadic: not
callable from Fortran on every ABI).

What the layer asks of the core is figure_core_app's (core/seam/figure_core_app.F90): `core_app_begin_menu`,
`core_app_end_menu`, `core_app_menu_check`, `core_app_menu_item`, `core_app_separator`, `core_app_popup_open`,
`core_app_open_popup`, `core_app_root_popup`, `core_app_close_current_popup`, `core_app_work_rect`,
`core_app_next_window_pos`, `core_app_begin_popup_modal`, `core_app_end_popup`, `core_app_push_text_wrap_pos`,
`core_app_pop_text_wrap_pos`, `core_app_cursor_pos_x`, `core_app_text`, `core_app_spacing`, `core_app_same_line`,
`core_app_text_width`, `core_app_button`, `core_app_frame_padding_x`, `core_app_window_appearing`,
`core_app_window_focused`, `core_app_key_pressed`, `core_app_id`, `core_app_font_size`, `core_app_time`,
`core_app_has_context`, `core_app_ini_text` and `core_splitter` (native/figure_app.cpp's fig_splitter in Fortran:
figure_ui_widgets_figure's `ui_fig_splitter`, SplitterBehavior with the test engine's item information); with
figure_core's `core_any_item_active`. The layer reaches the frame loop's state through figure_hub_state (`hub_mode`,
`hub_window_handle`, `hub_capture_on`, `hub_request_frames`, `hub_frames_at_least`) and the style engine through
`style_set_parts`.

## Tests

Up to v0.9 a side-by-side test compared this seam with the C++ layer on the C++ hub's loop (one headless script from
init to `destroy`: every refusal's status and message, the registry's flags, the layouts, the hash of every frame's draw
data, the preferences file byte by byte) in one program, to the bit. Since szaghi/figure#15 P27 its checks are recorded
expectations (src/tests/recorded/, through the shared module figure_test_expect): this implementation's outputs,
recorded on the last commit where the side-by-side suite was green on gnu, nvf and ifx, then replayed and compared to
the bit. The public tests (`figure_test_app`, `figure_test_menu_view`, `figure_test_dock_view`,
`figure_test_layout_view`, ...) are in the default suite.

`figure_app_layer`'s procedures are in submodules (`<module>_impl.F90`), so that a use of the module reads its
interfaces only (szaghi/figure#18; docs/guide/architecture.md).
