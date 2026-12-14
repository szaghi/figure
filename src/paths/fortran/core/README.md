# The Fortran core (szaghi/figure#15 block E)

Implementation B of the core: what Dear ImGui does for FIGURE, written in Fortran. It is built beside Dear ImGui and
checked against it piece by piece: every module here has a Fortran-only test in `src/tests/fortran/figure_test_ui_*.F90`
that runs the same calls on Dear ImGui (linked in every test program, through cimgui) and on this core in the same
program, and compares the results. Where Dear ImGui's numbers are stored or drawn (IDs, glyph bitmaps, vertices,
indices, values) the comparison is to the bit; the pictures are compared through the CPU renderer of P9
(`figure_render_cpu`) at the defaults of #15 §4 (0 pixels over threshold 2). Dear ImGui's behaviour is the reference;
its structure is not (#15 §5: integer handles, structure of arrays, no allocation per item per frame).

The default modes build every program on this core (#15 G3 H9, the default since P26; the `-imgui` modes build the
Dear ImGui fallback, implementation A on the current path): `seam/` holds the core's seam, the modules
`figure_core*` with the names and interfaces of implementation A's (`src/paths/imgui/core/`, `src/paths/core_a/`, over
Dear ImGui), each over these modules on the one context of `figure_core_state` (`cs_ctx`). The `-fortran-a` modes
compile this core beside implementation A, its seam left out (fobos' `$SEAM_B`), for the side-by-side tests.

Progress, and what is left, are tracked on [#15](https://github.com/szaghi/figure/issues/15) (P17 onwards), not here.

## Modules

Foundations (P17):
- `figure_ui_hash`: the ID hash (ImHashStr, ImHashData), bit-exact; `figure_ui_idstack`: the ID stack.
- `figure_ui_io`: the IO state and the input event queue (the trickle rule), the derived mouse and key state; the mouse's
  drag delta (`io_get_mouse_drag_delta`, `io_reset_mouse_drag_delta`: `GetMouseDragDelta`, `ResetMouseDragDelta`);
  macOS's behaviours (`io%config_mac_osx_behaviors`, `io.ConfigMacOSXBehaviors`, true when built with `__APPLE__`): Cmd
  and Ctrl swapped as the key events arrive, Ctrl+click as a right click, Alt's word moves and Cmd's line ends in the
  text fields, no shift+wheel axis swap; side by side with Dear ImGui's, the flag set on both:
  `src/tests/fortran/figure_test_ui_macos.F90`.
- `figure_ui_sdl3`: the SDL3 platform backend (Dear ImGui's `imgui_impl_sdl3.cpp`, single viewport): `SDL_Event`s
  through bind(C) types into `figure_ui_io`'s queue, the display size, framebuffer scale and time step of a new frame,
  the mouse leaving the window, the capture and the OS cursor.
- `figure_ui_drawlist`: the draw lists over `figure_drawlist` (paths, shapes, clip and texture stacks, commands,
  channels, callbacks: `AddCallback` as `ui_dl_add_callback`, a command's kind being figure_render's sampler callbacks
  or a program's own) and the frame's draw data as a `render_frame` (`figure_render`).
- `figure_ui_stb`, `figure_ui_atlas`, `figure_ui_atlas_data`, `figure_ui_font`: the font atlas over stb_truetype and
  stb_rect_pack (`native/figure_stb_truetype.c`, K6), glyphs baked on demand, text sizes, text quads; a texture
  replaced in a frame (grown, repacked) kept to the next one, as Dear ImGui's; the software cursors' pixels and their
  places (`atlas_mouse_cursor_tex_data`, `ImFontAtlasGetMouseCursorTexData`); the renderer's protocol of each texture
  (`ImTextureData`'s status, renderer id, frames unused and `Updates` rectangles, `atlas_texture_set_status`; the
  headless back end's answers, `atlas_textures_ack`).
- `figure_ui_decompress`, `figure_ui_proggy`: Dear ImGui's embedded ProggyClean (`imgui_draw.cpp`'s data, frozen since
  P27), its base85 and stb_compress decoding.
- `figure_ui_style`: the style, its defaults and FIGURE's themes; `figure_ui_context`: the context (windows by integer
  handle, IDs, hover, active and focus bookkeeping, item status, popups' stacks).

Windows, layout, clipping, scrolling (P18):
- `figure_ui_window`: frames, windows and child windows, their rects, sizes, scrolling, moves and resizes, decorations,
  settings as ini text, the main viewport's work area and its side bars (`BeginViewportSideBar`, the main menu bar);
  `figure_ui_layout`: the layout cursor and the layout calls, the text item (`TextEx`, its long-text path);
  `figure_ui_render`: the render helpers and the frame's draw data in Dear ImGui's order; the software mouse cursor
  (`ui_render_mouse_cursor`, `RenderMouseCursor`, drawn by `ui_render` with `ctx%mouse_draw_cursor`,
  `io.MouseDrawCursor`) and FIGURE's sampler callbacks around a user image (`ui_fig_texture_sampling`,
  `fig_texture_sampling`: the platform io's callbacks the renderer registered, `ctx%draw_callbacks`).
- `figure_ui_stack`: the style and font stacks (`PushStyleColor`, `PushStyleVar` and its X/Y forms, FIGURE's by-name
  pushes, `PushFont` with 1.92's sizes before and after scaling) with integer handles, grown by doubling, and Dear
  ImGui's error recovery (`io.ConfigErrorRecovery`): `End`, `EndChild` and `EndFrame` repair the groups, disabled
  blocks, colours, item flags, variables and fonts left open, and the windows left open at the frame's end. Each
  error is Dear ImGui's `ErrorLog` (`ui_error_log`): counted, and handed with Dear ImGui's message text to the
  context's error callback (`g.ErrorCallback`, `ctx%error_callback`); the assertion switch
  (`io.ConfigErrorRecoveryEnableAssert`) is kept, never asserting (`IM_ASSERT` of a release build).
- `figure_ui_settings`: the windows' settings in FIGURE's own INI (K8), read and written by FiNeR to and from files and
  strings, saved by the frame to the settings file when one is set (Dear ImGui's `io.IniFilename`); cleared by
  `ui_settings_clear` (`ClearIniSettings`: windows', tables' and dock nodes' settings, the nodes too).

Widgets (P19), and the base of P22:
- `figure_ui_widgets`: text items, separators, bullets, buttons; `figure_ui_widgets_basic` and `figure_ui_storage`:
  check boxes, radio buttons, selectables, trees and headers (open state per ID), progress bars, images, colour buttons.
- `figure_ui_scalar`, `figure_ui_scalar_format`, `figure_ui_scalar_text`: the numeric widgets' values: formats (K4),
  parsing (`strtod` as glibc's, `sscanf` as ISO C's, which glibc follows since 2.43), rounding, the slider and drag
  behaviours; `figure_ui_widgets_value`: sliders and drags.
- `figure_ui_popup`, `figure_ui_clipper`, `figure_ui_widgets_combo`: popups, the list clipper, combos and list boxes.
- `figure_ui_widgets_figure`: text links (`TextLinkOpenURL` opening its URL through the context's `open_in_shell`,
  Dear ImGui's `Platform_OpenInShellFn`, and copying it through `set_clipboard_text`), the splitter
  (`SplitterBehavior`), and FIGURE's own widgets of the native layer (`fig_splitter`, `fig_tool_button`,
  `fig_drag_range`, `fig_list_box`, `fig_canvas`) behind the public `ig_*` names; the aligned groups of
  `ig_align_begin`, `ig_align_end`, `ig_align_next` (`fig_align_*`, P18); the last item's key (`ui_set_item_key_owner`,
  `SetItemKeyOwner(key, flags)`); FIGURE's drag and drop of text payloads (`ui_fig_dnd_source`, `ui_fig_dnd_target`,
  `ui_fig_dnd_payload`, `ui_fig_dnd_dragging`: native/figure_dnd.cpp over figure_ui_dragdrop, G3 H9).

Text input (P20):
- `figure_ui_textedit`: the editing state machine (stb_textedit's behaviour, as Dear ImGui's copy changed it): the edit
  buffer (bytes, positions as byte offsets), cursor and selection, moves by code point, word (Dear ImGui's word
  boundaries on UTF-8 code points), line (wrapped lines too), page and text, insertion and deletion, stb's undo and redo
  stacks with their limits (99 records, 999 bytes), the deactivated field's text kept a frame, the lines' index.
- `figure_ui_keys`: the keyboard queries (`IsKeyPressed` with repeat, `IsKeyDown`, `IsKeyReleased` with an owner), the
  keys' owners (`SetKeyOwner`, `TestKeyOwner`), the shortcuts and their routes (`Shortcut`, `SetShortcutRouting`); the
  owners and routes live in the context (`ctx%keys`, figure_ui_io's `io_key_routing`, updated by `NewFrame`).
- `figure_ui_widgets_text`: `InputText`, `InputTextWithHint`, `InputTextMultiline` (`InputTextEx`) over a fixed C buffer
  or a resizable text, the flags and callbacks FIGURE uses, the password font, the clipboard through the context's
  platform functions, the text input and IME position asked of the platform (figure_ui_sdl3's clipboard and IME).
- `figure_ui_widgets_number`: `InputScalar`, `InputScalarN` and the typed forms (`InputInt`/`2`/`3`/`4`,
  `InputFloat`/`2`/`3`/`4`, `InputDouble`) of `S32`, `S64`, `Float`, `Double` values over `InputText`, the step
  buttons (the fast step with Ctrl); `figure_ui_scalar_format`'s data type helpers over a value's bits (Dear ImGui's
  `void*`: `DataTypeApplyOp`, `DataTypeCompare`, `DataTypeClamp`); `figure_ui_widgets_value`'s text input of the
  sliders and drags (`TempInputText`, `TempInputScalar`: Ctrl+click, a drag's double click); `figure_ui_widgets_color`'s
  hexadecimal row (`#RRGGBB(AA)`, read back as `%02X`).

Tables and the list clipper (P21):
- `figure_ui_table_data`: the tables' types (`ImGuiTable`, its columns, instances, the data between Begin and End with
  the table's draw splitter, the saved settings), held by the context by integer handle; each window keeps the table it
  is in (`DC.CurrentTableIdx`, `ui_current_table`).
- `figure_ui_table_core`: rows and cells (`TableBeginRow`, `TableEndRow` with the rows' and cells' backgrounds and
  borders, `TableBeginCell`, `TableEndCell`, `TableSetBgColor`), the draw channels (a selectable spanning the columns
  draws into the background channel) and the `[Table]` entries of Dear ImGui's ini text, below the clipper, the
  selectables and the windows' settings.
- `figure_ui_table`: `BeginTable`/`EndTable`, the columns' setup and layout (the four sizing policies, with FIGURE's
  patch for #11, ocornut/imgui#8718), resizing and auto-fit by the borders, reordering by the headers, sorting (multi,
  tristate), hidden columns, frozen rows and columns of scrolling tables, the headers, the tables' saved settings.
  `figure_ui_clipper` ends a table's row and walks its frozen rows; `figure_ui_settings` writes and reads the tables'
  entries in FIGURE's INI (`[table.XXXXXXXX]`); `figure_ui_drawlist`'s `ui_draw_splitter` is a splitter of its own
  (nested tables).

Multi-selection (P21):
- `figure_ui_multiselect_data`: the types (`ImGuiMultiSelectTempData` with its `ImGuiMultiSelectIO` and requests,
  `ImGuiMultiSelectState`, `ImGuiBoxSelectState`), held by the context with the focus scopes it pushes and the focused
  scope's route (`PushFocusScope`, `SetNavFocusScope`, `IsInNavFocusRoute`, figure_ui_context).
- `figure_ui_multiselect_item`: the items' side (`SetNextItemSelectionUserData`, `MultiSelectItemHeader`,
  `MultiSelectItemFooter`: clicks, Ctrl and Shift clicks, right clicks, the box's toggles), run by figure_ui_widgets_basic's
  selectables and tree nodes (a tree node spanning a table's columns too).
- `figure_ui_multiselect`: `BeginMultiSelect`, `EndMultiSelect`, the box-selection (`BeginBoxSelect`, `EndBoxSelect`:
  drawn, scrolling its window; figure_ui_clipper submits its rows), the requests applied to one flag per item and
  FIGURE's glue of `native/figure_select.cpp` (`ui_fig_multi_select_begin`, `_end`, `_item`).

Popups, menus, tooltips, modals, drag and drop (P22):
- `figure_ui_popup`: besides the popups, the modals (`BeginPopupModal`: centred, a title bar and its close button, the
  windows below blocked through figure_ui_context's `FindBlockingModal`, the display dimmed behind by figure_ui_render)
  and the menus' popups (`BeginPopupMenuEx`).
- `figure_ui_menu`: menus in menu bars and in popups, sub-menus opened by hovering (the hover-intent triangle), menu
  items with their shortcut's text, check mark and enabled state, laid out in the window's menu columns.
- `figure_ui_window`: the tooltips (`BeginTooltip(Ex)`, `BeginItemTooltip`, `SetTooltip`, `SetItemTooltip`: windows
  of the `Tooltip` flag following the mouse, drawn after the other windows) and the frame's hover delays
  (`IsItemHovered`'s `ForTooltip`, `Delay*`, `Stationary` flags are figure_ui_context's).
- `figure_ui_dragdrop`: drag and drop sources, payloads, targets and their highlight; colour buttons are sources and
  colour edits targets (figure_ui_widgets_basic, figure_ui_widgets_color).

Keyboard navigation and focus (P23):
- `figure_ui_nav_update` (a submodule of `figure_ui_window`): `NavUpdate`, called by `NewFrame` (the init and move
  requests' results applied and scrolled into view, Tab and Shift+Tab, the arrows with their repeat, PageUp, PageDown,
  Home, End, Space and Enter activating, Escape closing the active item, the menu layer, a child window or the top
  popup, Ctrl+Tab's window list with its dim and highlight, Alt toggling the menu layer) and `NavEndFrame`, called by
  `EndFrame` (the list's window, the wrapping of a move that found nothing); figure_ui_render draws Ctrl+Tab's target
  over the other windows with the dim behind it.
- `figure_ui_context`: the requests and their scoring in `ItemAdd` (`NavProcessItem`, `NavScoreItem`, the tabbing's
  counting), `ButtonBehavior`'s keyboard activation, the focus API (`SetKeyboardFocusHere`, `FocusItem`,
  `ActivateItemByID`; `SetItemDefaultFocus` is figure_ui_popup's).
- `figure_ui_nav`: the item shortcuts (`SetNextItemShortcut`, `ItemHandleShortcut`), the sliders' and drags' arrow
  tweaks (`GetNavTweakPressedAmount`), FIGURE's glue of figure_menu's keyboard shortcuts (`ui_fig_shortcut`,
  `ui_fig_set_next_item_shortcut`: `fig_shortcut`, `fig_set_next_item_shortcut` of `native/figure_native.cpp`).
- The widgets' keyboard paths: the tree nodes (Right opens, Left closes, an activation toggles), the selectables
  (`SelectOnNav`), the sliders and drags (Space activates and tweaks by the arrows, Ctrl slower, Shift faster; Enter
  their text input; Escape cancels: figure_ui_scalar, figure_ui_widgets_value), the text fields (activated by Tab or
  Enter, the whole text selected), the menus (Down opens a menu bar's menu, Right a sub-menu, Left and Right move along
  the bar, the bar wraps in x, the popups loop in y), the child windows (Enter enters, Escape leaves), the tables (no
  horizontal push in a cell).

Tab bars (P24):
- `figure_ui_tabbar_data`: the types (`ImGuiTabBar`, `ImGuiTabItem` as `ui_tab_bar`, `ui_tab_item`; the private flags
  `UI_TAB_BAR_DOCK_NODE`, `UI_TAB_BAR_IS_FOCUSED`, `UI_TAB_BAR_SAVE_SETTINGS`, `UI_TAB_ITEM_NO_CLOSE_BUTTON`,
  `UI_TAB_ITEM_FLAGS_BUTTON`, ...), held by the context by integer handle (`ctx%tab_bars`, the stack of the bars begun
  `ctx%tab_bar_stack`, `ctx%current_tab_bar`); the explicit bars are found by ID, a dock node's is the node's.
- `figure_ui_tabbar`: `BeginTabBar`/`EndTabBar`, `BeginTabItem`/`EndTabItem`, `TabItemButton`, `SetTabItemClosed` and
  the layout behind them: the sections (leading, central, trailing), the fitting policies (shrink, scroll with the
  arrows and the wheel, mixed), the list popup, the selection across frames, the close buttons and the unsaved marker,
  the reordering by drag, the keyboard (a tab is a navigation item), the draw. The dock nodes' entry points:
  `ui_tab_bar_new` and `ui_tab_bar_remove` (a bar owned by the node), `ui_begin_tab_bar_ex(ctx, b, bb, flags)` with
  `UI_TAB_BAR_DOCK_NODE` (no ID pushed), `ui_tab_item_ex(ctx, b, label, flags, p_open, docked_window, tab_id,
  can_undock, undock)` (a docked window's tab: its ID the window's tab ID, pulled out of the bar by a drag, the window
  then moving and `undock` set for the caller to queue the undocking), `ui_tab_bar_add_tab`, `ui_tab_bar_remove_tab`,
  `ui_tab_bar_close_tab`, `ui_tab_bar_queue_focus`, `ui_tab_bar_queue_reorder`, and the queries
  `ui_tab_bar_find_tab_by_id`, `ui_tab_bar_get_tab_pos`, `ui_tab_bar_tab_at` (the tab under a point),
  `ui_tab_bar_dragged_tab` (the tab held and dragged), `ui_tab_bar_find_most_recently_selected_tab_for_active_window`.

Docking and the saved layout (P24, K2, K8):
- `figure_ui_dock_data`: the types (`ImGuiDockNode`, `ImGuiDockRequest`, `ImGuiDockContext`, `ImGuiDockNodeSettings`
  as `ui_dock_node`, `ui_dock_request`, `ui_dock_context`, `ui_dock_node_settings`; the `ImGuiDockNodeFlags` as
  `UI_DNF_*`), the nodes held by the context by integer handle (`ctx%dock`), walked in the order of their IDs where
  Dear ImGui's storage orders them; `ui_dock_queue_undock_window` for figure_ui_tabbar's tabs pulled out of a bar.
- `figure_ui_dock`: K2's tiling tree. The dock spaces (`DockSpace`, `DockSpaceOverViewport`; FIGURE's
  `fig_dock_space`, `fig_dock_layout_begin` as `ui_fig_dock_space`, `ui_fig_dock_layout_begin`), the dock builder
  (`DockBuilderAddNode`, `RemoveNode`, `RemoveNodeChildNodes`, `RemoveNodeDockedWindows`, `SetNodePos`, `SetNodeSize`,
  `SplitNode`, `DockWindow`, `Finish`, `GetNode`), the nodes' update (the windows no longer submitted taken out, the
  visibility, the central node, the positions and sizes down the tree, the splitters and the nodes they lock, the
  empty central node's background and hit-test hole, the tab bars through figure_ui_tabbar, the window menu button, the
  close button), the windows docked (`SetNextWindowDockID`; `BeginDocked`, called by `Begin` through `ctx%dock_hook`,
  which `ui_dock_enable` sets: a docked window is a child of its node's host, at the node's place, its background on
  the host's background channel, hidden when its tab is not selected), the drops (a window moved by its title bar or
  a tab pulled out of a bar is a `_IMWINDOW` drag and drop source, a dock space a target: the drop rectangles, the
  previews on the foreground list, the dock queued and done by the next `NewFrame`), the undocking (a tab pulled out,
  `SetNextWindowPos` on a docked window: an ordinary floating window). K2: no floating dock nodes. The saved layout's
  nodes (`ui_dock_settings_*`), written and read by figure_ui_settings as FIGURE's INI (`[dock.XXXXXXXX]`, a window's
  `dock_id` and `dock_order`).

Item paths (G3 H8):
- `figure_ui_context`: the test engine's item hooks (`ctx%item_add_hook`, `ctx%item_info_hook`, Dear ImGui's
  `ImGuiTestEngineHook_ItemAdd` and `ImGuiTestEngineHook_ItemInfo`), called while `ctx%test_engine_hook_items`
  (`g.TestEngineHookItems`) is true, one test of it when false, where Dear ImGui calls `IMGUI_TEST_ENGINE_ITEM_ADD`
  (`ItemAdd`, `ButtonBehavior`, `Begin`'s window and title bar) and `IMGUI_TEST_ENGINE_ITEM_INFO` (the buttons,
  check boxes, radio buttons, text links, sliders and drags, inputs, tree nodes, selectables, menus and menu items,
  tabs, table headers); the status those calls add, `UI_ISF_OPENABLE`, `UI_ISF_OPENED`, `UI_ISF_CHECKABLE`,
  `UI_ISF_CHECKED`, `UI_ISF_INPUTABLE` (as Dear ImGui, never kept in `last_item_status`).
- `figure_ui_items`: FIGURE's table of the items drawn (`native/figure_items.cpp`) over those hooks: the records of
  a frame, the last frame's text read from its draw data (glyph quads matched to the atlas), the tree of windows,
  items and ID-stack seeds; the queries of figure_testing's paths (`ui_item_find`, `ui_item_value`,
  `ui_items_list`), the name and the tooltip of the last item (`ui_items_name`, `ui_items_name_last`, called by
  `ui_fig_tool_button`, `ui_items_tooltip_last`), recording on or off
  (`ui_items_record`, `ui_items_reset`, `ui_items_frame_begin` between `ui_render` and `ui_new_frame`).

The hub's own logic (G3 H2):
- `figure_ui_hub`: the entries of `native/figure_native.cpp` that add logic of their own over Dear ImGui's calls,
  over B's procedures, as the counterparts of the core's seam (`src/paths/imgui/core/`: figure_core_widgets,
  figure_core_query, figure_core_dock, whose implementation A calls the hub's entries): the clipper as the hub hands
  it out (`ui_fig_clipper_step`: rows from 1 and the measured height; `ui_fig_clipper_end`: `End` when left early);
  the current table's queries with the hub's codes (`ui_fig_table_sort`, `ui_fig_table_row_color`,
  `ui_fig_table_column_enabled`, `ui_fig_table_hovered_column`); the last item's status in one call
  (`ui_fig_last_item`) and marked edited; the multi-line field over a text the caller owns, a text set while it is
  edited reloaded keeping the selection (`ui_fig_input_text_multiline`); the tests' queries (`ui_fig_popup_rect`,
  `ui_fig_window_rect`, `ui_fig_drawn_extent`, `ui_fig_test_glyph` with its FNV-1a hash); layouts with the program's
  comment lines and the section check in K8's format (`ui_fig_save_layout`, `ui_fig_load_layout`,
  `ui_fig_apply_layout`). The seam's other procedures are plain calls on B's side: `core_set_docking`
  (`ui_dock_enable`), `core_dock_id` (figure_ui_hash's `ImHashStr`), `core_dock_space` and `core_dock_layout_begin`
  (`ui_fig_dock_space`, `ui_fig_dock_layout_begin`), `core_dock_split`, `core_dock_window`, `core_dock_layout_end`
  (the dock builder's), `core_window_dock` (`ui_get_window_dock_id`, `ui_is_window_docked`), `core_begin_side_bar`
  (`ui_begin_viewport_side_bar`), `core_set_ini_file` (`ui_settings_set_file`), `core_clipper_begin` and
  `core_clipper_include` (figure_ui_clipper's), `core_shortcut`, `core_set_next_item_shortcut` (`ui_fig_shortcut`,
  `ui_fig_set_next_item_shortcut`), `core_drag_range`, `core_list_box`, `core_tool_button`, `core_align_*`
  (figure_ui_widgets_figure's `ui_fig_*`), `core_input_text` (`ui_input_text`, `ui_input_text_with_hint`),
  `core_set_clipboard`, `core_get_clipboard` (`ui_set_clipboard_text`, `ui_get_clipboard_text`),
  `core_image_sampling` (`ui_fig_texture_sampling`). Side by side with the hub on Dear ImGui:
  `src/tests/fortran/figure_test_ui_hub.F90`.

The Markdown renderer's and the code editor's glue (G3 H9):
- `figure_ui_glue`: the C++ that implementation A of `figure_core_layout` and `figure_core_text` calls where Dear
  ImGui's C API gives nothing (`native/figure_markdown.cpp`'s `fig_core_*`, `native/figure_core_text.cpp`'s
  `fig_core_text_*`), over B's context as `ui_fig_core_*`: the font scale of a pushed size, the line left open, the
  window's, the style's, the input's and the editor's reads, the window's list's vertices counted and shifted, the
  vertical scroll bar's rect, imgui_rich_md's find field (`InputTextWithHint` and its callback), the characters typed
  (taken), a run of glyphs, the input method's place, the editor's navigation cursor of a child window, TextDiff's
  horizontal scroll bar (`ui_scrollbar_ex`, figure_ui_window's `ScrollbarEx` on any frame of the current window, the
  windows' own bars through it) and the vertical bar's reads. `IsRectVisible` is figure_ui_layout's
  `ui_is_rect_visible`. Side by side with the C++ on Dear ImGui: `src/tests/fortran/figure_test_ui_glue.F90`.

The hub's font registry (G3 H3): the core's seam module `figure_core_fonts` (`src/paths/imgui/core/`, implementation A
over cimgui) is what the Fortran path's registry (`src/paths/fortran/hub/figure_font_registry.F90`) asks of the font
atlas. B's counterparts are figure_ui_atlas's: `core_font_add_ttf` (`atlas_add_font` with a `font_config` carrying
`name`, `size_pixels`, `merge_mode` and `dst_font` for a further source, `glyph_offset(2)`, `glyph_max_advance_x`; the
bytes not owned: B copies them into its `font_source`), `core_font_add_default_bitmap`
(`atlas_add_font_default_bitmap` with `size_pixels` and `glyph_max_advance_x`), `core_font_sources`,
`core_font_source` and `core_font_source_set` (a `font_face`'s sources: their `size_pixels`, bytes,
`glyph_max_advance_x` and `name`), `core_font_default` and `core_font_set_default` (the context's default font). The
pushes are figure_core_layout's `cl_push_font` and `cl_pop_font` (`ui_push_font`, `ui_pop_font`). The configurations
both atlases build from the same sources are compared by `src/tests/fortran/figure_test_ui_font.F90`.
