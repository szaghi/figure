# Changelog

All notable changes to this project are documented here.
Versions follow [Semantic Versioning](https://semver.org/).
Format follows [Keep a Changelog](https://keepachangelog.com/).

## [0.10.1] — 2026-12-17
### Added
- **build**: The system's SDL3 from 3.2.0, a child's folder included


### Documentation
- **known-issues**: nvfortran's programs take subnormal numbers as 0

- **roadmap**: The section of v0.10.1, the Fortran stack complete


### Fixed
- **core**: An End without its Begin is reported again

- **test**: figure_test_themes compiles with nvfortran

- **test**: The process folder test names no program by a relative path


## [0.10.0] — 2026-12-17
### Changed
- **lib**: Src/paths/fortran collapses into src/lib


### Documentation
- **changelog**: v0.9.0's migration notes no longer call it unreleased

- **paths**: The build without C++, one implementation of every seam

- **src**: Comments no longer call the deleted build "the current path"

- **roadmap**: The section of v0.10.0


### build
- **paths**: The Dear ImGui fallback deleted, the build without C++ ⚠ BREAKING CHANGE


## [0.9.0] — 2026-12-16
### Added
- **scripts**: oracle_coverage.py, the oracle's coverage matrix

- **scripts**: The benchmark scenes of #15 P2 and their runner

- **scripts**: bench_scenes --compare gates on the medians, reports the p99

- **plots**: ip_line_device, a series on a device decimated where it lives

- **core**: The bindings figure_core's implementation over Dear ImGui calls

- **core**: figure_core over Dear ImGui, its draw list built in Fortran

- **render**: The CPU renderer in Fortran, on the Fortran path

- **render**: The Fortran path's app draws with the CPU renderer in Fortran

- **render**: OpenGL 3 in Fortran, the Fortran path's window renderer

- **plot**: The Fortran plot frame's skeleton, equal to ImPlot's picture

- **plot**: The Fortran frame keeps its plots between frames and fits them as ImPlot does

- **plot**: The Fortran frame's title, axis labels, six axes and legend, as ImPlot draws them

- **plot**: The Fortran frame's log10, symlog and time axes, as ImPlot locates and labels them

- **plot**: The Fortran frame's colormaps and the style's line colours, without ImPlot

- **plot**: The Fortran frame's pan, zoom, box select, fit and context menus, as ImPlot's UpdateInput

- **plot**: The Fortran frame's line-like items: lines, scatter, stairs, stems, shaded

- **plot**: The Fortran frame's bars, bar groups, error bars and infinite lines

- **plot**: The Fortran frame's pie charts, bubbles, digital bands and text

- **plot**: The Fortran frame's heatmaps and histograms

- **plot**: The Fortran frame's images and field images, the field coloured in Fortran

- **plot**: The Fortran frame's decimation cache, device lines and the last item's colour

- **plot**: The Fortran frame's subplots and aligned plots

- **plot**: The Fortran frame's axes linked across plots

- **plot**: The Fortran frame's drag tools

- **plot**: The Fortran frame's axis tags, and P12's notes

- **plot**: The Fortran frame's tick formats and ticks given

- **plot**: The Fortran frame's axis limit constraints, and formats of any width

- **plot**: The Fortran frame's legend popups, scrolling and sorting

- **plot**: The Fortran frame's annotations

- **plot**: The Fortran frame's state queries and recovery ends

- **plot3d**: The Fortran 3-D frame's box, axes and camera, as ImPlot3D draws them

- **plot3d**: The Fortran 3-D frame's log and symlog axes, custom ticks and tick formats

- **plot3d**: The Fortran 3-D frame's lines, markers and legend, depth-sorted as ImPlot3D sorts them

- **plot3d**: The Fortran 3-D frame's triangles, quads, surfaces, meshes, images and texts

- **plot3d**: The Fortran 3-D frame's rotation, pan, zoom, fit and animation, as ImPlot3D's HandleInput

- **plot3d**: The Fortran 3-D frame's context menus, as ImPlot3D's

- **plot**: The Fortran frame's user colormaps, colormap lists and stops

- **plot3d**: The ImPlot3D style on the Fortran 3-D frame

- **plot**: The Fortran frame's colour-scale legend

- **plot**: The Fortran frame's edited colormaps

- **plot**: Drawing in a plot of the Fortran frame, as the canvas's plot layer

- **plot**: The Fortran frame's ImPlot style, and Dear ImGui's Alpha as ImPlot applies it

- **plot**: The Fortran frame's drop targets

- **plot**: The Fortran frame skips a collapsed window's plots

- **plot**: A time axis's date and time pickers in the Fortran frame's axis menu

- **plot**: The Fortran frame's subplot items shared (ShareItems)

- **native**: The plot seam's hooks for the Fortran path (scope record, style changes, canvas and test queries)

- **plot**: The 2-D seam's switch: figure_implot over the Fortran plot frame on the Fortran path

- **plot3d**: The 3-D seam's switch: figure_implot3d over the Fortran 3-D plot frame on the Fortran path

- **editor**: The Fortran code editor's text model and the diff's lines, equal to the C++ on three compilers

- **gizmo**: The gradient editor (ImGradient) in Fortran on figure_core, equal to the C++ one

- **gizmo**: ImGuizmo's gizmos and view cube in Fortran on figure_core, equal to the C++ ones

- **markdown**: imgui_rich_md's renderer in Fortran over md4c, equal to the C++ on three compilers

- **editor**: The Fortran code editor drawn, equal to the C++ to the bit

- **markdown**: imgui_rich_md's documents and search in Fortran, equal to the C++ on three compilers

- **gizmo**: The switch: view cube, gizmos and gradient editor in Fortran on the Fortran path

- **markdown**: The Markdown seam's switch: figure_markdown over the Fortran renderer on the Fortran path

- **editor**: The Fortran code editor's keys and mouse, equal to the C++

- **editor**: The Fortran code editor's completion popup and find and replace window, equal to the C++

- **editor**: The Fortran text diff drawn, equal to the C++

- **editor**: The fork's 13 languages on the Fortran code editor, coloured as on the C++ one

- **editor**: The editor's seam switch: figure_editor over the Fortran code editor on the Fortran path

- **bench**: bench_scenes.py --against compares two builds in one interleaved session

- **bench**: profile_scene.py, a scene's instructions by role on two builds (callgrind)

- **core**: Textured quads and a reserve/unreserve batch interface in figure_drawlist

- **plot**: The Fortran path's colormap registry and plot styles owned by Fortran

- **core**: The Fortran core's IDs, ID stack and input event queue

- **core**: The Fortran core's draw lists and draw data

- **core**: The Fortran core's font atlas, glyphs and text

- **core**: The Fortran core's context, style, windows, layout and scrolling

- **core**: The Fortran core draws its own frames

- **core**: The Fortran core's numeric widgets' values, formats and parsing

- **core**: The Fortran core's check boxes, radios, selectables, trees, headers, progress bars, images

- **core**: The Fortran core's popups, list clipper, combos and list boxes

- **core**: The Fortran core's sliders and drags

- **core**: The Fortran core's colour picker and colour edit

- **core**: The colour widgets' RGB and HSV input rows

- **core**: The Fortran core's window settings gathered, applied and saved through a hook

- **core**: The Fortran core's settings file in FIGURE's own INI, through FiNeR

- **core**: SDL3 events into the Fortran core's input queue

- **core**: ProggyClean, mid-frame atlas growth, side bars and long texts in the Fortran core

- **core**: Text links, the splitter and FIGURE's own widgets in the Fortran core

- **core**: Style, colour and font stacks and FIGURE's aligned groups in the Fortran core

- **core**: Text input, tables, multi-selection, menus, tooltips, modals, drag and drop, keyboard navigation

- **paths**: Processes, tasks, files, the file browser and the remote mode in Fortran on the Fortran path

- **core**: Tab bars, docking (K2's tiling tree) and the saved layout in the Fortran core

- **scripts**: The native/*.cpp units the Fortran path still links, reported (G3's measure)

- **paths**: The canvas in Fortran on the Fortran path (figure_canvas_layer)

- **paths**: Image files in Fortran on the Fortran path (figure_image_files)

- **paths**: The scope record in Fortran on the Fortran path (figure_scope_record)

- **paths**: The 3-D view in Fortran on the Fortran path (figure_view3d_native)

- **paths**: The hub's leaves in Fortran on the Fortran path (figure_hub_leaves)

- **paths**: The application layer in Fortran on the Fortran path (figure_app_layer)

- **core**: B's small gaps: draw-list callbacks, the software cursor, ClearIniSettings, the URL hook

- **core**: B's item hooks and item table (the item paths on the Fortran core)

- **native**: The bundled fonts as a generated C data file, bound from Fortran

- **paths**: The hub's short_float in Fortran, byte for byte (figure_hub_format)

- **core**: The hub's widget, table, docking and test entries through the core's seam (H2)

- **paths**: The style engine in Fortran on the Fortran path (figure_style_engine)

- **paths**: The hub's font registry in Fortran on the Fortran path (figure_font_registry)

- **paths**: FIGURE's style editor in Fortran on the Fortran path (figure_style_editor)

- **paths**: The hub's text buffers in Fortran on the Fortran path (figure_hub_text)

- **paths**: The frame loop's state in Fortran on the Fortran path (figure_hub_state)

- **paths**: The window frame's content in Fortran on the Fortran path (figure_hub_frame)

- **paths**: The headless frame loop in Fortran on the Fortran path (figure_hub_loop)

- **paths**: The headless frame loop in Fortran on the Fortran path (the switch)

- **paths**: The remote frame loop in Fortran on the Fortran path (figure_hub_remote_loop)

- **paths**: The window frame loop in Fortran on the Fortran path (figure_hub_window)


### Changed
- **native**: The plot side linked only where referenced; the Fortran path links no ImPlot

- **paths**: The Fortran loop's mode arms and the window and remote stubs (H5/H6 S0)

- **paths**: The hub's inits, text buffers and installs leave the Fortran path

- **paths**: Layout types and status codes in modules of their own


### Documentation
- **third-party**: The Fortran libraries in THIRD_PARTY.md, the installer and the sources archive

- **adr**: ADR 0001, the Fortran stack; the roadmap links #15

- The API build finds fundal.H, the name map regenerated

- **adr**: ADR 0001's two paths at their place, src/paths

- **adr**: ADR 0001's nvfortran rules, the eight defects with the form that avoids each

- **paths**: The Fortran plot seam's design and the ImPlot calls it replaces

- **adr**: Two more nvfortran 26.9 defects, and the check for the strided expression

- **paths**: The plan's progress on #15 only

- **api**: Paths with `name` in doc comments written as code

- **paths**: The 3-D seam's README, and a 256 x 256 surface on both paths

- **api**: The colormap readers' message forms written as code

- **adr**: K10, FIGURE's own readers of outside data ported to Fortran

- **core**: Two nvfortran 26.9 defect comments corrected by the #4 reductions

- **core**: The Fortran core's README

- **og**: Add the Open Graph card and meta tags of the documentation site

- **fonts**: The family's fonts, IBM Plex Sans and IBM Plex Mono, self-hosted

- **og**: The Open Graph card in the family's fonts

- **landing**: The family's common landing elements

- **roadmap**: Next without the released v0.8.0; the upstream reports on their trackers

- **paths**: CI and the docs for the Fortran path as the default build (P26)

- **api**: FORD preprocesses with src/lib on its include path (figure_finite.inc)

- **media**: cb_tune recorded on the Fortran path, in FIGURE's style editor

- **media**: The hello poster with the atlas border

- **processes**: What a kill without force does on Windows since v0.9.0

- **install**: A node without a display builds with X11 and Wayland off


### Fixed
- **docking**: ig_dock_layout_begin with docking off is refused, not a crash

- **tests**: figure_test_plot_view reads its probes initialised

- **ci**: The deps config tracked, so the coverage job fetches the libraries

- **docs**: The studio programs work around four nvfortran 26.9 defects

- **docs**: The self-started tools end at end program, not stop

- **docs**: cb_legend's grid from integers, its zero contour the same on any compiler

- **tests**: The canaries under fpm: move_alloc's elements read once the size is right, the hoist probed at -O2

- **native**: ImPlot and Dear ImGui normalise with 1/sqrt, not SSE's rsqrtss estimate

- **plot3d**: figure_core imports ImDrawList_PushTexture and ImDrawList_PopTexture

- **native**: The item recorder registers a popup without a heap string; a window's SkipItems for the frame

- **plot**: An axis's tick format kept whole, not its first 15 characters

- **plot3d**: A 3-D plot draws past 65535 vertices (ImPlot3D and the frame)

- **plot3d**: A log or symlog 3-D axis set up after its limits maps on its own scale

- **plot3d**: The depth order of a 3-D plot's triangles no longer the C library's choice

- **plot3d**: A right click on a 3-D plot's legend opens the legend's menu

- **docs**: The nvfortran build of the examples links nvfortran's thread-safe I/O runtime (-mp)

- **bench**: profile_scene.py buckets ifx's libm and its c_associated calls

- **plot**: Device lines pass their arrays in place; nvfortran copied an ASYNCHRONOUS dummy on the host

- **build**: Build only the parts of foresight FIGURE uses, not those needing BARUCH

- **core**: The Fortran core reads numbers as ISO C's sscanf, whatever glibc the runner has

- **build**: BARUCH joins FIGURE's libraries, foresight builds whole

- **paths**: The Fortran path's OS procedures recursive, their locals per thread on ifx

- **build**: The remote client page checked out with LF on every platform

- **paths**: The Fortran scope record allocates nothing per frame

- **ci**: The bundled themes are LF in every checkout

- **native**: A font file is read as one only if its table directory is in it

- **paths**: A plot image's texture-filter callback on the window's list on the Fortran path

- **editor**: No dummy argument aliases the document it changes (gfortran -O0)

- **paths**: One trap-free finiteness test on the Fortran path (tests-gnu-debug 57/57)

- **install**: Fetch the Fortran libraries unless their directories exist

- **fonts**: The Fortran path reads the bundled fonts through C accessors

- **core**: The windows' nav helper lives in the submodule that calls it

- **process**: A capture gives a running process's output one line a frame (tut12_run deterministic)

- **windows**: md4c's far static texts and the settings file's line ends

- **core**: B behaves as Dear ImGui with io.ConfigMacOSXBehaviors (macOS 47/57)

- **files**: figure_make_folder makes the missing parents

- **build**: gfortran contracts no a*b + c into an FMA (macOS pictures)

- **core**: No dummy argument aliases a part of another the procedure changes

- **core**: Sample the font atlas with a transparent border

- **drawlist**: Unreserve inside a channel stops at the current command

- **native**: The fallback's rasterizer samples the font atlas with a transparent border

- **core**: A menu's window name without a heap allocation

- **core**: Text buffers moved without move_alloc on nvfortran (te_move_text)

- **image**: No deferred-length function result on the decoding threads' path

- **core**: No IEEE trap in B on the NaN, signaling-NaN and overflowing inputs the debug suite feeds it

- **core**: ui_calc_text_size recursive (a text measurement that measures with another context)

- **tests**: The recorded tests portable to macOS and Windows

- **process**: A polite kill on Windows no longer breaks the caller's console

- **build**: VTKFortran and FoXy join FIGURE's libraries


### Performance
- **bench**: Baselines of the benchmark scenes on the WSL box, gnu and nvf

- **plots**: Long line-like series decimated per pixel column (M4)

- **plots**: The decimation's work kept between frames for unchanged data

- **bench**: Block B measured, gate G1

- **plots**: The decimation's NaN test without a call per point

- **plots**: The decimation's column bounds searched from a prediction

- **plot**: The Fortran frame draws a frame without a heap allocation

- **menu**: The menus' widgets label their items without a heap allocation

- **bench**: The current path's headless baselines of 2026-11 on gfortran, nvfortran and ifx

- **plot**: Lines, segments and markers write their quads in runs, as ImPlot's RenderPrimitives

- **plot**: Heatmaps, bars, stairs, shaded areas, bubbles and pie slices write their primitives in runs

- **plot**: The frames' rotated texts reserve once a text, as ImPlot's AddTextVertical and ImPlot3D's AddTextRotated

- **plot**: ifx's Fortran path: vertices written field by field, NaN and finite tests inline in the loops

- **plot**: Lines, segments and markers map their points to pixels a block at a time; PrimLine's ends as scalars

- **plot**: Heatmap cells by column and row edges and a per-item colour table; the other items read blocks

- **decimate**: The NaN tests as the quiet self-comparison, no ieee_is_nan call

- **plot**: A primitive's ImMin, ImMax and Overlaps written out where it is culled; nvfortran -mp inlines nothing

- **decimate**: No heap temporary per candidate on nvfortran; check_nvf_patterns finds nvfortran's temporaries

- **plot**: The items write their runs in place in Dear ImGui's buffers, no second copy

- **plot**: A linear field coloured in one loop, the colormap's table looked up once

- **editor**: No heap allocation a frame, and a row's glyphs drawn in one call

- **plot**: The lines' writer takes a block of segments a call, its cursor in locals

- **bench**: Pin the pair to the P-cores where the topology shows them, best of three for the small scenes

- **plot**: Tick labels without nvfortran's string-copy and int64-modulo calls

- **plot**: Fewer nvfortran runtime calls a frame in the plot frame, the core's text and the draw list

- **paths**: A style variable read by name costs no more than the C++ hub's

- **paths**: A texture's pixels copied once in the Fortran loop (memcpy)

- **core**: Plain text runs, glyph rows and draw-list helpers without calls on B

- **core**: Draw-list channels as slots of the list, no storage moved on a channel set

- **plot**: put_lines trap-free at the speed it had before

- **core**: A draw command's header compared with sign tests only on zeros


### build
- **paths**: The Fortran path becomes the default build, Dear ImGui the -imgui fallback (P26) ⚠ BREAKING CHANGE


## [0.8.0] — 2026-11-19
### Added
- **widgets**: ig_color_picker, the colour picker drawn in place

- **plots**: Pie charts, bubbles and error bars along x

- **plot3d**: Colours and sizes per point, axis formats and ticks, ImPlot3D's style by name


### Documentation
- The contradictions with the code, in one sweep

- **showcase**: The solvers run from the window, recorded headless

- **tutorial**: A build-along, a chapter on building and running the studio

- One first step, Install reordered

- Known issues as an answer, the roadmap's Next first

- **tutorial**: Concepts explained where they are first used

- Widgets, menus, docking, styles, frame loop and errors, in a learner's order

- Plots, images, colormaps, 3-D views, editor and canvas, completed

- Processes, remote, testing, capture, performance and architecture, completed

- **features**: The feature map as a lookup

- **cookbook**: Regrouped, seven programs made recipes, the rows in view

- v0.8.0's roadmap section and migration notes

- Every public name called by a docs program and named in a sentence

- **remote**: The page called Remote mode, as the rest of the docs call it

- The API pages built, not committed; two items deferred on the roadmap


### Fixed
- **docs**: The raw-binding policy sentence written by the generator

- **build**: Declare the three v0.8.0 tests in fpm.toml

- **tests**: plot_more writes its colormaps in the working folder

- **plots**: A 2-D item outside a plot is a usage error, not a crash

- **images**: tex%destroy from a task is refused, as init, update and load

- **colormaps**: ip_colormap_stops returns complete arrays or none


## [0.7.0] — 2026-11-16
### Added
- **files**: Make, remove, date and test files and folders on every platform

- **capture**: A failed picture keeps the font atlas it was drawn with

- **install**: A CMake package, find_package(figure) and figure::figure

- **install**: The installer takes Intel ifx (--intel)

- **build**: A sources archive per release, the native layer built without network

- **dnd**: Drag and drop between items and onto plots

- **plots**: Plots across plots, digital signals and grouped bars

- **select**: Multi-selection in lists, tables and trees

- **implot3d**: Triangles, quads, images, axis scales, the box, the legend and picking


### Changed
- **docs**: The studio tutorials write their example cases without a shell


### Documentation
- **known-issues**: nvfortran's internal error on a local named size, reduced

- v0.7.0's documentation pass

- S3's additions read afresh, the known issues of v0.7.0 checked again

- v0.7.0's pictures measured on the three platforms, the fixes after block D

- **showcase**: Six of the showcase's pictures from FIGURE's renderer


### Fixed
- **ci**: release.yml back to the scaffold's; the sources archive in its own workflow

- **ci**: The installer's CMake check finds macOS's gfortran-N

- **ci**: The sources archive's runner gets SDL3's build packages

- **test**: Ctrl+click in the multi-selection test is cmd+click on macOS

- **process**: A detached child's end seen where init does not reap it


## [0.6.0] — 2026-11-15
### Added
- **testing**: Items recorded in every mode from the first frame

- **view3d**: Up to 16 render threads

- **imgui**: Dear ImGui at the docking head, cimgui generated by FIGURE ⚠ BREAKING CHANGE

- **loop**: FIGURE_DEBUG_WAKE logs what ends each wait of the loop


### Documentation
- **names**: The name map follows the native glue, and tells what FIGURE uses internally

- **view3d**: Mesh ids go on after remove and clear

- **known-issues**: The pictures on macOS, measured

- **changelog**: v0.6.0's migration notes for Dear ImGui, the raw layer, 3-D views

- **known-issues**: The entries v0.6.0 touched, checked and dated

- **frame-loop**: What ended a wait, read afresh

- **roadmap**: v0.6.0's section and a real "Next"


### Fixed
- **native**: Dear ImGui's 0/0 in a SizingStretchProp table patched, the Markdown trap hold goes

- **editor**: A fresh code editor's first frames are finite under traps

- **tests**: The editor canary's Linux flag is not named linux

- **native**: A program built with traps opens its window

- **capture**: Capture scripts know the shortcut key; recordings play alike

- **native**: fig_time keeps its C linkage under clang


### Performance
- **view3d**: The vertex caches are freed when the view rests

- **view3d**: The render's work shared out among its threads

- **view3d**: No grid lines while the camera moves


## [0.5.0] — 2026-11-11
### Added
- **imgui**: ig_shortcut scope 'always', the unrouted chord of v0.3

- **clock**: figure_time, a monotonic clock in seconds

- **fonts**: Noto Sans Math, the fallback font after Plex and Lucide

- **images**: fig_read_image and tex%load, PNG and JPEG files through stb_image

- **testing**: Items by path, a frame driver, id and label checks

- **app**: A window registry with its View menu, layouts, preferences, message boxes, splitters

- **render**: Pictures without a GPU, a CPU renderer of Dear ImGui's draw data

- **editor**: A code editor with highlighting, marks, completion and a diff

- **view3d**: A view cube, gizmos and a gradient editor (ImGuizmo)

- **implot3d**: Small 3-D figures, ImPlot3D (ip3_*)

- **markdown**: Markdown in the window, imgui_rich_md (ig_markdown, markdown_view_object)


### Documentation
- The version strings at v0.4.0, and the roadmap at v0.5.0

- Every picture from one renderer, checked in CI; tutorial part three grows


### Performance
- **implot**: ASYNCHRONOUS plot dummies, nvfortran passes sections in place


## [0.4.0] — 2026-11-10
### Added
- **app**: Usage errors reported, not aborted: scope record, frame check, app%set_checks

- **imgui**: One snapshot of what happened to the last item

- **imgui**: Scroll to an item and give the keyboard focus

- **imgui**: Sizes in em, groups, alignment and the layout metrics

- **imgui**: Context menus, tooltips with content and links

- **imgui**: Tables with a frozen header, sorting, row colours and trees across columns

- **imgui**: Numbers of every kind, vectors, drags, log sliders, angles, ranges, radio buttons and list boxes

- **canvas**: An area that takes the mouse, and drawing primitives on the window, the foreground, the background or a plot

- **implot**: Plot items read strided arrays in place and take integer abscissae

- **implot**: Six plot axes with scales, fixed ticks, constraints and the legend's place

- **implot**: Read a plot under the pointer, keep a box selection, tags, infinite lines, text, stairs, stems and histograms

- **implot**: A field through a colormap in one call, and a legend the user drags

- **imgui**: A player for snapshots: previous, play, next, a slider, a speed and a loop mode


### Documentation
- The documentation complete and checked: doc-comment and example checks, the Dear ImGui name map, tutorial part three


### Fixed
- **imgui**: Shortcuts routed to the focused window, not fired in text fields


## [0.3.1] — 2026-11-09
### Documentation
- **showcase**: xall_gui's grid in the 3-D view, overset legacy's editor and the solvers run from the window


### Fixed
- **task**: Quit and request_frames safe from a task, and app%wake to start the next frame from any thread

- **implot**: Printf formats checked against the value's kind before Dear ImGui or ImPlot uses them

- **view3d**: The 3-D view owns the mouse wheel while the pointer is over it

- **testing**: The tsan check runs on a fresh clone; wake latency allowed 1 s on CI runners


## [0.3.0] — 2026-11-08
### Added
- **style**: Looks and palettes, colours derived from twelve roles

- **app**: The window's frame drawn by FIGURE, with the menus in its title bar; the window's icon

- **imgui**: Trees, with a click on the label told apart from the arrow

- **process**: Programs started from the program, captured or detached, and a log view of their output

- **task**: Background tasks with progress and cancel, and the rule that only the main thread draws

- **app**: Progress bars, notifications drawn by FIGURE, and a status bar recipe

- **files**: A file browser drawn by FIGURE, the same in a window, in remote mode and in tests

- **imgui**: Multi-line text in a buffer of any length, and the monospace font plex-mono

- **install**: A one-line installer for FIGURE, per compiler, with pkg-config and uninstall

- **app**: Files and folders dropped on the window, and the clipboard

- **implot**: A colormap registry, with scientific colormaps bundled

- **implot**: Error bars, annotations, drag lines and points, and contour lines with holes where the field is NaN

- **imgui**: Colour editing with a picker, and colour-scale legends with discrete levels as bands

- **view3d**: A 3-D view of meshes coloured by a field, drawn by a software rasterizer in every mode

- **app**: prefer='figure' for the file dialogs, a title bar height in looks, the notification fade tested

- **remote**: An image changing frame after frame travels as JPEG, exact once it is still


### Documentation
- **api**: The API pages regenerated for looks and palettes

- **api**: The API pages regenerated for the window's frame and icon

- **api**: The API pages regenerated for trees

- **api**: The API pages regenerated for processes and the log view

- **api**: The API pages regenerated for background tasks

- **api**: The API pages regenerated for progress bars and notifications

- **api**: The API pages regenerated for the file browser

- **api**: The API pages regenerated for multi-line text, drops and the clipboard

- **api**: The API pages regenerated for the colormap registry

- **api**: The API pages regenerated for contours, legends, colour editing and the 3-D view

- **tutorial**: Part two begins: the studio's own window, its shell, its case

- **tutorial**: The studio edits its input, runs its solver and shows the result

- **tutorial**: The studio shows the field in 3-D, reads large results off the frame, and fails well

- **tutorial**: The studio tested headless and served to a browser; the tutorial in two parts

- **api**: The API pages regenerated for set_icon and the ini file during a capture

- **task**: Why Dear ImGui's context is not made thread-local, measured

- **api**: The API pages regenerated for the open questions closed before v0.3.0


### Fixed
- The fpm package embeds looks and palettes; two tests portable to macOS

- **task**: Task procedures recursive; headless keeps its own clipboard

- **test**: The log view's copy pressed with the platform's shortcut key

- **task**: The entry points that refuse a task's drawing are recursive

- **process**: The captured lines no longer overwrite the heap

- **ci**: The window check accepts a window clamped by a small display, and the close button on macOS's side

- **app**: The bar's icon is set where the system has no window icons; a capture ignores the ini file

- Names taken without trailing blanks, band edges labelled exactly, drops refused from a task

- **remote**: The page's notices stay readable beside the frame counter

- **style**: FIGURE's palettes derive every colour from their roles; paper's MinorAlpha in effect

- **task**: Every drawing procedure FIGURE wraps refuses a call from a task

- **app**: The app procedures that drive Dear ImGui or the window refuse a call from a task


## [0.2.0] — 2026-11-06
### Added
- **implot**: Logarithmic axes in ip_setup_axes (xlog, ylog)

- **imgui**: Text fields, integer fields and the next item's width

- **imgui**: Drop-down lists and tooltips

- **imgui**: Collapsing headers, tabs, id scopes and disabled blocks

- **imgui**: Tables

- **testing**: test_click and test_drag let the pointer rest before pressing (F1)

- **imgui**: Selectable lines, wrapped/disabled/coloured text, child regions (F2)

- **imgui**: Menus and keyboard shortcuts (F3)

- Popups, modals and a confirmation before quitting (F4)

- **app**: The system's file dialogs (F5)

- **implot**: Tick formats, subplots, docking a window that appears later (F6)

- **app**: The window's title after init (set_title, title)

- **app**: Save a rectangle of the window as a PNG (save_image)

- **app**: Save and load the arrangement of the windows (layouts)

- **imgui**: A bar along one side of the window (ig_begin_side_bar)

- **style**: Lucide icons in every font, by name (ICON_*)

- **imgui**: Workspace buttons, window focus, list clipper, text level with fields

- **imgui**: The size of a text in the current font (ig_text_size)


### Changed
- **imgui**: ig_text_size's result named extent


### Documentation
- Forms in the widgets guide, a cookbook editor, roadmap v0.2.0

- **showcase**: The tools built for Xall with FIGURE (R1)

- **api**: The API pages regenerated for F7 (figure_library, set_title, title)

- **showcase**: The run checker's navigator and comparison

- **showcase**: The run checker saves its plots (image, data)

- The overview pages catch up with v0.2.0 so far

- **showcase**: xall_gui, a case's input and run in one window

- **showcase**: xall_gui's case files, checked as the solver reads them

- **api**: The API pages regenerated for the new wrappers

- The pages say v0.2.0, released


### Fixed
- **fpm**: Give the package commit an author on CI

- **native**: Capture scripts accept every key name test_key accepts

- **test**: Select a field's text with keys every platform reads alike

- **testing**: A 'shortcut' key name for the platform's shortcut key

- **build**: Ship figure_testing in the static library

- **app**: set_font's size reaches the next frame

- **app**: File dialogs start from the program's working directory


## [0.1.0] — 2026-11-05
### Added
- **native**: Add FIGURE_DEBUG_REDRAW diagnostics and an idle-CPU probe

- **bindings**: Generate the raw cimgui/cimplot layer from their metadata (M2)

- **bindings**: Generate the C++ glue for struct-by-value functions

- **implot**: Add scatter, bars and shaded items and item styles (ip_spec)

- **implot**: Plot matrix rows in place; no imgui.ini unless asked

- Add GPU textures, heatmaps and colour scales

- Add a Mandelbrot explorer and a 4K redraw benchmark (M3 done)

- **remote**: Serve the UI to a web browser (M5, remote)

- Brand the docs, add styles and frame capture (v0.1.0 docs gate)

- **dock**: Turn docking on; dock spaces and program-defined layouts (S2)

- **style**: Every Dear ImGui and ImPlot style colour and variable by name (S3)

- **style**: Themes as files, embedded and parsed natively (S4)

- **style**: Paper and high-contrast themes, Okabe-Ito lines, contrast test (S5)

- **style**: Load and save theme files; the style editor in a window (S6)

- **style**: IBM Plex Sans by default; fonts by name or file, scoped (S7)

- **style**: Window flags and scoped style changes for both libraries (S8)

- **testing**: Public synthetic-input module figure_testing (S10)

- **remote**: Pace frames for the browser: a cap, backpressure, a real wait (S13)

- **remote**: 12-byte vertices, and deflate when the link is the bottleneck (S13)

- **remote**: An access token in the address, random by default (S14)


### Changed
- **implot**: Take real64 arrays in ip_line, keep C kinds in figure_c_native


### Documentation
- **plan**: Record the native layer rebuilt with Wayland and DBus

- Document GALLIUM_DRIVER=d3d12 for WSLg and record the driver check

- Add the VitePress documentation site

- **manual**: Point the example links at the main branch

- **plan**: Record the name collision check

- Record M4 as done, all platforms green

- Retire plans/plan.md; issue #1 is the plan, the docs the reference

- **style**: A theme gallery, recorded from one program in every style (S9)

- **performance**: A performance guide built on the measurements (S15)

- **features**: List every public procedure; check it with scripts/check_docs.py (S17)

- **media**: Regenerate every recording for v0.1.0 (S17)

- **changelog**: Generate CHANGELOG.md with git-cliff; the docs page includes it (S17)

- **readme**: The mark, an animation, a compiled example, install with FoBiS and fpm (S17)

- Check every page against the code for v0.1.0 (S17)

- **site**: Fixes from a review of the built site (S17)


### Fixed
- **build**: Anchor build-product paths in .gitignore

- **base**: Give Fortran-side failures their own error message

- **ci**: Build SDL with clang on macOS, run rules through bash, free disk for nvhpc

- **build**: Order the fpm link line; link clang's runtime on macOS

- **build**: Add the platform libraries after fpm's objects (figure_platform)

- **native**: Bound the glyph advance clamp so fonts above 15 px do not overflow

- **remote**: Draw lists over 65536 vertices in remote and headless modes

- **ci**: Retry the remote test's verdict open; Apple clang for the macOS fpm dependency

- **ci**: C++17 for the macOS fpm dependency (Apple clang defaults to C++98)

- **test**: The remote test's wrong token always differs from the token


### Performance
- **remote**: Measure redraw and bandwidth, locally and through a tunnel (S11)

- **remote**: Skip frames equal to the last one sent (S12)



