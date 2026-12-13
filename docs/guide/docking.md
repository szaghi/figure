---
title: Docking
---

# Docking

Docking is on by default. The user drags a window by its title bar onto another window, or onto a dock space, and
drops it on one of the targets that appear. Dropped in the centre, it becomes a tab of that window; dropped on an
edge, it splits the area. A docked window is dragged out again by its tab. Nothing in the program changes: a docked
window is declared with `ig_begin` and `ig_end` as before.

<Media name="cb_dock" video alt="A window dragged by its title bar onto the centre of the Log area docks there as a tab; then the frequency slider changes the plot" caption="docs/examples/src/cb_dock.F90: a laid-out dock space, and a floating window docked by the user" />

## A dock space

`ig_dock_space(id)`, called every frame **before** the windows that dock into it, covers the display with a dock
space. Where nothing is docked it is transparent, and floating windows stay above it. `ig_dock_id(name)` gives the
id of a name, the same in every frame and every run.

## A layout set by the program

The first time a dock space appears it is empty. A program that wants an initial arrangement builds it once,
while `ig_dock_layout_begin` returns `.true.`: it splits the space into areas and assigns windows to them by name.

<<< @/examples/snippets/cb_dock-layout.F90{fortran}

| Procedure | Does |
|---|---|
| `ig_dock_id(name)` → `integer(int32)` | the dock id of a name |
| `ig_dock_layout_begin(id [, stat])` → `logical` | `.true.` when the dock space has no layout yet, or after `app%switch_layout` and `app%reset_layout` ([Windows and layouts](#windows-and-layouts)): build it now |
| `ig_dock_split(id, direction, fraction, id_at_dir, id_other [, stat])` | split a node: `id_at_dir` takes `fraction` of it on the side `direction` (`'left'`, `'right'`, `'up'`, `'down'`), `id_other` the rest |
| `ig_dock_window(name, id [, stat])` | put the window `name` into the node `id` |
| `ig_dock_layout_end(id [, stat])` | finish the layout |
| `ig_dock_space(id [, flags] [, stat])` | the dock space, every frame, before its windows |
| `ig_window_dock(id, docked)` | inside a window: its dock node (0 if none) and whether it is docked |
| `app%set_docking(enabled [, stat])` | docking on (the default) or off |

`flags` are `ImGuiDockNodeFlags_*`, exported by `figure`: `NoDockingSplit`, `NoResize`, `AutoHideTabBar`,
`NoUndocking`, `NoDockingOverCentralNode`.

The builder runs inside `ig_dock_layout_begin` ... `ig_dock_layout_end`: `ig_dock_split` cuts a node in two, again on
the new nodes for more areas, and `ig_dock_window` puts a window, by the name given to `ig_begin`, into a node.

- **Order and pairing:** in each frame, `ig_dock_layout_begin` before `ig_dock_space` for the same id, then the
  windows. `ig_dock_layout_end` only after a `.true.` `ig_dock_layout_begin` (the rule of tabs and tables); the
  layout is a scope of the frame's record, so a wrong end is refused and reported
  ([Pairing and frames](errors#pairing-and-frames)).
- **Status:** `stat` is optional (absent: `error stop` with the message). `FIG_ERR_STATE` for `ig_dock_space` and
  `ig_dock_layout_begin` with docking off (`ig_dock_space: docking is off (app%set_docking)`): no layout is built, and for `ig_dock_space`, `ig_dock_layout_begin` or
  a builder call with no frame open or from a task; `FIG_ERR_ARGUMENT` for `ig_dock_split` with an unknown
  `direction` or a `fraction` outside (0, 1) (`ig_dock_split: fraction must be in (0, 1)`), and for a node that does
  not exist (`ig_dock_window: unknown dock node`).
- **Modes:** the same in window, headless and remote mode. **Threads:** the frame loop's thread only; a task is
  refused (`FIG_ERR_STATE`), as every drawing call.

The layout is the starting point: the user then rearranges it freely. With `app%init(..., ini_file=...)` FIGURE
keeps the user's arrangement across runs, and `ig_dock_layout_begin` returns `.false.` when a saved layout exists.
Without an ini file (the default) every run starts from the program's layout. The file is FIGURE's own INI since
v0.9.0; one written by v0.8.0 or earlier is not read: the program starts from its layout once and the file is written
again in the new format ([Layouts of earlier versions](#layouts-of-earlier-versions)).

**Which tab is in front.** When a layout puts several windows into one node, as tabs, the tab in front is Dear
ImGui's choice: it depends on how the windows took the focus as they first appeared, and follows neither the order of
the `ig_dock_window` calls nor that of the `ig_begin` calls. To choose it, call `ig_focus_window(name)` on the frame
after the layout was built (the window must have been drawn once, with `ig_begin`): its tab comes to the front. The
[tutorial's shell](/manual/tutorial/09-shell#docked-panels-kept-between-runs) does so for its Input tab
(`docs/examples/src/tut09_shell.F90`, region `layout`).

## A window that appears later

A layout is built once, on the first frame. A window that appears afterwards (a file found while the program runs,
a result computed later) is placed in a node with `ig_set_next_window_dock(node)`, right before its `ig_begin`: it
lands there the first time it appears, then stays where the user moves it (`always=.true.`: every frame).

<<< @/examples/snippets/cb_workspace-later.F90{fortran}

`docs/examples/src/cb_workspace.F90` builds the layout below, shows its Result window on the fifth frame and checks,
headless, that it landed in the right node:

<<< @/examples/output/cb_workspace.txt{text}

## A bar along a side

A toolbar, an activity bar or a status bar is a bar along one side of the display that the dock space leaves free:

<<< @/examples/snippets/cb_workspace-bars.F90{fortran}

| Procedure | Does |
|---|---|
| `ig_begin_side_bar(name, side, size)` → `logical` | begin the bar `name` along `side`, `'left'`, `'right'`, `'top'` or `'bottom'`, `size` [pixels] wide (left, right) or high (top, bottom); `.true.` when its content is drawn; always ended with `ig_end` |

The bar is a window without title bar, not movable, resizable or dockable, at the side given and as wide (left,
right) or as high (top, bottom) as `size`; the work area loses that strip, so the dock space and the windows placed in
the work area do not cover it. Declare it every frame after the main menu bar and before the dock space, and always
end it with `ig_end`. Several bars stack (a toolbar and a status bar). `ig_begin_side_bar` takes no `stat`: a `side`
it does not know is taken as `'left'`.

## Save and load a layout

How the user arranged the windows (where each is docked, the splits' sizes, the floating windows' places, the tables'
columns) is saved to a file, and loaded back while the program runs:

<<< @/examples/snippets/cb_workspace-layout.F90{fortran}

A recipe for this: [the cookbook](/manual/cookbook#a-toolbar-a-dock-space-and-a-window-that-appears-later).

- The file is FIGURE's INI: `[figure]` with `format = 1`, a `[window.XXXXXXXX]` section per window (its place,
  size, dock node and order), a `[dock.XXXXXXXX]` section per dock node, a `[table.XXXXXXXX]` section per table.
  `comment` lines come first, led by `; `: the load skips them, the program reads them back itself (which windows it
  opens on demand, which panels are shown: what it, not FIGURE, decides).
- A load clears the settings in effect, then reads the file: the dock nodes are rebuilt and the windows that exist
  take their saved place; a window that appears later takes its own when it does. The dock space keeps its layout:
  `ig_dock_layout_begin` is false for it, as on a start with an ini file. The dock space's id must be the one saved
  (the same `ig_dock_id` name).
- With `ini_file` in `app%init` FIGURE also keeps the layout by itself, between runs; `save_layout` and
  `load_layout` are for named layouts the user picks.
- Any mode; a file that cannot be read is `FIG_ERR_FAILED`, one with no `[window.]` or `[dock.]` section
  `FIG_ERR_ARGUMENT` (`load_layout: <file> is not a layout of FIGURE's INI (...)`): a layout saved by v0.8.0 or earlier
  among them.

### Layouts of earlier versions

Up to v0.8.0 the layouts were Dear ImGui's settings text (`[Window][...]`, `[Docking][Data]`). FIGURE's own core
(v0.9.0, [#15](https://github.com/szaghi/figure/issues/15) K8) does not read them, and converts none: its dock tree
has no floating dock nodes ([What docking does not do](#what-docking-does-not-do)), so an old arrangement cannot be
carried over whole. Each place resets once:

- the `ini_file` of `app%init`: the old text is ignored, the windows open where the program places them, and the first
  save (a few seconds after the user moves something) writes the file in FIGURE's INI, read from then on;
- a file of `app%load_layout`: refused with `FIG_ERR_ARGUMENT`, the layout in effect kept; save it again with
  `app%save_layout`;
- the arrangements of the [preferences](frame-loop#preferences): the style, the window's size, the windows shown, the
  current layout and the program's preferences are read as before; a layout's arrangement is not, so the program
  builds the layout again (`ig_dock_layout_begin` is `.true.`), and the next save writes the arrangement in FIGURE's
  INI.

The Dear ImGui build kept for one release ([Installation](install), the `-imgui` modes) reads only Dear ImGui's text:
a program switched between the two builds starts from its own layout at each switch.

## Windows and layouts

A tool's windows are the same from one run to the next: a case, its residuals, a log. FIGURE keeps a registry of them,
and of the layouts of the dock space the program offers, so that the program does not write a View menu, a layout
switch, a "reset layout" and the code that remembers what the user closed.

<<< @/examples/snippets/cb_view_menu-register.F90{fortran}

| Procedure | Notes |
|---|---|
| `app%add_window(name [, visible] [, closable] [, in_view_menu] [, remember] [, stat])` | Register the window `name`, the name given to `ig_begin`. |
| `app%window_visible(name [, stat])` → `logical` | `.true.` while it is shown: draw it only then. |
| `app%set_window_visible(name, visible [, stat])` | Show or hide it from the program. |
| `app%view_menu([label] [, stat])` | The View menu, inside a menu bar. |
| `app%add_layout(name [, windows] [, stat])` | Declare a layout; the first added is current. |
| `app%layout()` → `character(len=:), allocatable` | The current layout's name: the one to build (`''` before `add_layout`). |
| `app%switch_layout(name [, stat])` | Make a layout current. |
| `app%reset_layout([stat])` | Lay the current layout out again. |

**The registry.** A registered window is drawn by the program, as any other, while `window_visible(name)` is
`.true.`:

<<< @/examples/snippets/cb_view_menu-layouts.F90{fortran}

`app%add_window(name)` registers a window, after `init*`, before or after `app%open_prefs` (a window added after it
takes the visibility the preferences kept when it is added); `app%set_window_visible(name, visible)` shows or hides it
from the program. The arguments of `add_window`:

- `visible` (default `.true.`): shown at the first run; then as the user left it, when the program keeps its
  [preferences](frame-loop#preferences) and `remember` is `.true.` (the default).
- `closable` (default `.true.`): `ig_begin(name)` without `open` gets a close button, which hides the window
  (`window_visible` turns `.false.`; the close button writes FIGURE's flag, nothing is called back). With `open`
  given, the program's own flag is used instead.
- `in_view_menu` (default `.true.`): listed in the View menu.

**The View menu.** `app%view_menu()` draws a menu `View` (or `label`) where it is called, in the main menu bar or a
window's: a check item per window listed, in the order added, by the visible part of its name (without `##...`);
then, with layouts, one item per layout, the current one checked; then `Reset layout`, shown when there are layouts
or a dock space was laid out with `ig_dock_layout_begin`.

<<< @/examples/snippets/cb_view_menu-menu.F90{fortran}

**Layouts.** A layout is a name, and the arrangement the program builds for it. FIGURE does not call the program to
build it (no callbacks into Fortran: results are polled): the program builds `app%layout()` when
`ig_dock_layout_begin` returns `.true.`, which it does on the dock space's first frame and, after `switch_layout` or
`reset_layout`, on its next call, for every dock space the program laid out that way (the region `layouts` above).

`app%add_layout(name [, windows])` declares a layout: the first added is current, unless the preferences kept
another.

- `windows`: the registered windows the layout shows; when it becomes current (switched to, or reset), these are
  shown and the other registered windows hidden. Without it, a switch leaves them as they are.
- **The user's changes are kept by layout.** Switching away keeps the arrangement the user left the layout in (the
  settings text, as `save_layout` writes it); switching back gives it back before the next frame, and
  `ig_dock_layout_begin` is `.false.`: the program builds nothing. `reset_layout` forgets the changes of the current
  layout and has it built again. With the preferences, the current layout and each layout's arrangement are kept
  between runs too.
- Without layouts, `reset_layout` (and the View menu's `Reset layout`) lays the dock spaces out again all the same:
  the program's one builder runs again.

`docs/examples/src/cb_view_menu.F90` clicks through its own View menu, headless:

<<< @/examples/output/cb_view_menu.txt{text}

**Rules.** After `init*`; `view_menu` inside a frame and a menu bar (with no frame open: `FIG_ERR_STATE`, a usage
error). A switch or a reset made inside a frame takes effect on the next. A layout's name is shown in the menu as
given.

**Status.** `stat` is optional (absent: `error stop` with the message).

| Failure | Status | Message |
|---|---|---|
| a name added twice | `FIG_ERR_ARGUMENT` | `app%add_window: '<name>' is added already` (`app%add_layout: ...`) |
| an empty name | `FIG_ERR_ARGUMENT` | `app%add_window: the name is empty` (`app%add_layout: ...`) |
| a window not added | `FIG_ERR_ARGUMENT` | `app%window_visible: no window '<name>' was added` (`app%set_window_visible: ...`) |
| a layout not added | `FIG_ERR_ARGUMENT` | `app%switch_layout: no layout '<name>' was added` |
| before `init*`, from a task | `FIG_ERR_STATE` | `app%add_window: figure is not initialized`; a task: as every drawing call |

**Modes.** The same in window, headless and remote modes. **Threads:** the frame loop's thread; a task's call is
refused (`FIG_ERR_STATE`).

**What it does not do.** The menu's labels (`View`, `Reset layout`) are English: give `label` for the menu's own. A
window hidden while docked leaves its tab's place to the others and comes back to its node. A layout does not keep
which registered windows the user showed or hid in it: `windows` is applied each time it becomes current. Floating
windows that are not docked by the builder keep their place across a reset.

## Notes

- Dock ids are unsigned 32-bit ids (Dear ImGui's `ImGuiID`, the same hash) carried in `integer(int32)`: pass and
  compare them, do not compute with them.
- Docking works the same in remote mode (the browser draws the result) and in headless mode, where tests can check
  where a window ended (`ig_window_dock`).
- Multi-viewports (windows dragged out of the main window into windows of their own) are not enabled: remote and
  headless modes cannot have them.

### What docking does not do

FIGURE's docking ([#15](https://github.com/szaghi/figure/issues/15) K2, v0.9.0) is a tiling tree: splits, tabs, a
tab or a window dragged into a split or into a node's tabs, resizable splitters, the dock builder above and the saved
layout. Where Dear ImGui (v0.8.0, and the `-imgui` build) did more:

- a window dragged out of a node becomes an ordinary floating window; a window dropped on a floating window stays
  floating: there are no floating nodes with several tabs;
- dragging a node's window-menu button undocks the window shown, not the whole node;
- a `DockId` that names no node (a layout saved with nodes since removed) leaves the window floating.
