# Third-party software

FIGURE is released under the [MIT licence](LICENSE.mit.md). Its native layer (`scripts/build_native.sh`, C only)
compiles SDL3 and the C libraries below into `lib/libSDL3.a` and `lib/libfigure_native.a`: miniz and SDL3 are
downloaded by the first build, stb (`third_party/stb/`) and md4c (`third_party/md4c/`) are kept in the repository; with
fobos' opt-in varset `system-sdl3` SDL is not built, the system's shared SDL3 is linked. FIGURE also embeds the fonts
kept in `third_party/fonts/`, the palettes of `themes/palettes/`, whose colours are those of the projects named below
(their licence files in `third_party/palettes/`), and the colormaps of `third_party/colormaps/` (256 RGB samples each,
with their licence files): a program linked with FIGURE contains them. Their licences are all permissive and compatible
with FIGURE's. The native build installs each licence file under `share/licenses/<project>/`.

FIGURE's core, plots, 3-D plots, gizmos, code editor and Markdown renderer
([szaghi/figure#15](https://github.com/szaghi/figure/issues/15)) are Fortran ports of Dear ImGui, ImPlot, ImPlot3D,
ImGuizmo, ImGuiColorTextEdit (with dtl) and imgui_rich_md (with imgui_md): their behaviour, their arithmetic, their
pictures. None of their C++ is in the repository or in a program since #15 P27 (up to v0.9.0 FIGURE compiled them,
through cimgui, cimplot and cimplot3d), but the ports are derived from them, so their copyright and licence notices
below apply to every program built with FIGURE. Their licence files are kept in `third_party/licenses/`
(`LICENSE-<project>.txt`: Dear ImGui, ImPlot, ImPlot3D, ImGuizmo, ImGuiColorTextEdit, dtl, imgui_rich_md, imgui_md,
and ProggyClean, the font the core embeds) and installed from there. The "Version" of a ported project is the one the
port was made from.

| Project | Version | Licence | Copyright | In FIGURE |
|---|---|---|---|---|
| [Dear ImGui](https://github.com/ocornut/imgui) | 1.93.1 WIP, docking branch, commit `cf53467` (2026-11-10), with FIGURE's fix of [ocornut/imgui#8718](https://github.com/ocornut/imgui/issues/8718) (no 0 / 0 in a `SizingStretchProp` table's first frame; a patch of the C++ up to v0.9.0) and `ImRsqrt` as `1/sqrtf`, not SSE's `rsqrtss` estimate, whose bits differ by CPU vendor | MIT | Omar Cornut | FIGURE's Fortran core (`src/lib/core/`: widgets, windows, layout, tables, docking, the font atlas and the draw lists) and its OpenGL 3 renderer (`src/lib/render/`) are a port of it. Licence: `third_party/licenses/LICENSE-imgui.txt` |
| [ImPlot](https://github.com/epezent/implot) | 1.2 WIP (the submodule of cimplot `v1.1`), with FIGURE's three fixes (patches of the C++ up to v0.9.0): `PlotDigital`'s rectangles with their corners in order, which Dear ImGui 1.93 drew as nothing; a line segment normalised with `1/sqrtf`, not SSE's `rsqrtss` estimate; `SetupAxisFormat` keeping the whole format, not its first 15 characters | MIT | Evan Pezent | plots, heatmaps, colormaps: FIGURE's Fortran plots (`src/lib/plot/`) are a port of it. Licence: `third_party/licenses/LICENSE-implot.txt` |
| [ImPlot3D](https://github.com/brenocq/implot3d) | 0.6 WIP, commit `c54525f8d46cece384cc2618761a2c55016b06db` (2026-10-25: v0.5, its version bumped), with FIGURE's five fixes (patches of the C++ up to v0.9.0): no FPE without a mouse position; 32-bit indices, so a plot draws past 65535 vertices; `SetupAxisScale` after the limits maps against its own scale; a NaN depth left out of the depth sort and equal depths ordered by index; a right click on the legend opens the legend's menu | MIT | Breno Cunha Queiroz | the small 3-D figures (`ip3_*`): FIGURE's Fortran 3-D plots (`src/lib/plot3d/`) are a port of it. Licence: `third_party/licenses/LICENSE-implot3d.txt` |
| [miniz](https://github.com/richgel999/miniz) | `3.0.2` (release archive, SHA-256 pinned) | MIT | Rich Geldreich, RAD Game Tools, Valve Software | deflate for the remote mode's compressed messages |
| [stb_image_write](https://github.com/nothings/stb) | v1.16, `stb_image_write.h` at commit `4e9b368` (its last change: `1ee679c`), vendored unmodified in `third_party/stb/`, its licence (from the end of the file) in `LICENSE-stb.txt` | MIT or public domain (Unlicense), at the user's choice; FIGURE takes MIT | Sean Barrett | the JPEG encoder of the remote mode's changing images (through `native/figure_stb_image_write.c`, #15 P25); the PNG and JPEG encoders of FIGURE's tests |
| [stb_image](https://github.com/nothings/stb) | v2.30, `stb_image.h` at commit `4e9b368` (its last change: `013ac3b`, 2024-05-31; the repository's last commit 2026-11-07), vendored unmodified in `third_party/stb/` (SHA-256 `594c2fe35d49488b4382dbfaec8f98366defca819d916ac95becf3e75f4200b3`), its licence, the same text as stb_image_write's, in `LICENSE-stb.txt` | MIT or public domain (Unlicense), at the user's choice; FIGURE takes MIT | Sean Barrett | the PNG and JPEG decoders of `fig_read_image` and `tex%load` (built with `STBI_ONLY_PNG`, `STBI_ONLY_JPEG`, `STBI_NO_STDIO`: no other format, no file or URL access of its own) |
| [stb_truetype](https://github.com/nothings/stb) and stb_rect_pack | v1.26 and v1.01 as Dear ImGui ships them, `imstb_truetype.h` and `imstb_rectpack.h` of Dear ImGui `cf53467` (each "a slightly modified version", its changes marked `[DEAR IMGUI]`), vendored unmodified in `third_party/stb/`, their licence, the same text as stb_image's, in `LICENSE-stb.txt` | MIT or public domain (Unlicense), at the user's choice; FIGURE takes MIT | Sean Barrett | the glyph rasterizer and the atlas packer of FIGURE's Fortran core (`native/figure_stb_truetype.c`, compiled as C with Dear ImGui's configuration: a glyph is the same bytes as Dear ImGui's) |
| [ProggyClean](https://github.com/bluescan/proggyfonts) | `ProggyClean.ttf` as Dear ImGui embeds it (`imgui_draw.cpp`'s `proggy_clean_ttf_compressed_data`, Dear ImGui `cf53467`), compressed, in `src/lib/core/figure_ui_proggy.F90`; its licence (the repository's `LICENSE`, commit `4796940`) in `third_party/licenses/LICENSE-proggyclean.txt` | MIT | Tristan Grimmer | the default bitmap font of FIGURE's Fortran core (13 pixels), embedded |
| [ImGuiColorTextEdit](https://github.com/goossens/ImGuiColorTextEdit), the goossens fork | commit `9f812a0` (2026-11-13), with FIGURE's two fixes (patches of the C++ up to v0.9.0): the marker index compressed into an `int`, not a `bool`; `cursorWidth` initialised | MIT | Johan A. Goossens | the code editor and the text diff (`code_editor_object`, `code_diff`): FIGURE's Fortran editor (`src/lib/editor/`) is a port of it, its code-point tables and language tokenizers written from the fork's sources. Licence: `third_party/licenses/LICENSE-imguicolortextedit.txt` |
| [ImGuizmo](https://github.com/CedricGuillemet/ImGuizmo) | commit `105e4fde45e4e74aae8973d98750820ef7aca7e2` (2026-10-10), its subset `ViewManipulate`, `Manipulate` and `ImGradient`, with FIGURE's three fixes (patches of the C++ up to v0.9.0) | MIT | Cedric Guillemet and contributors | the view cube and the gizmos of the 3-D view (`v%view_cube`, `v%gizmo`) and the gradient editor (`ig_gradient_edit`): FIGURE's Fortran gizmos and gradient editor (`src/lib/gizmo/`) are a port of ImGuizmo and ImGradient. Licence: `third_party/licenses/LICENSE-imguizmo.txt` |
| [imgui_rich_md](https://github.com/pthom/imgui_rich_md) | v1.0.0 and 14 commits, commit `427bcb17f8c467d0dc1869b04f8e99a6c7b0e45f` (2026-11-09): its renderer, search and documents (not its LaTeX, Mermaid, code-editor and download back ends) | MIT | Pascal Thomet; Dmitry Mekhontsev (imgui_md, whose renderer it started from) | Markdown in the window (`ig_markdown`, `markdown_view_object`): FIGURE's Fortran Markdown renderer (`src/lib/markdown/`) is a port of it. Licences: `third_party/licenses/LICENSE-imgui_rich_md.txt`, `LICENSE-imgui_md.txt` |
| [md4c](https://github.com/mity/md4c) | release-0.5.3, commit `472c417` (2026-04-20; imgui_rich_md pins `481fbfb`, an ancestor: `md4c.h` is the same, `md4c.c` has 0.5.3's fixes; the two quadratic-time fixes, `84c5d92` and `f9e5eb2`, come after it), `src/md4c.c` and `src/md4c.h` vendored unmodified in `third_party/md4c/`, its licence `LICENSE.md` | MIT | Martin Mitáš | the Markdown parser of FIGURE's Markdown renderer, called through `bind(C)` (CommonMark, with GitHub's tables, strikethrough and task lists) |
| [dtl](https://github.com/cubicdaiya/dtl) (Diff Template Library) | 1.21, `dtl.h` as the ImGuiColorTextEdit fork ships it (same commit); its licence, from the head of the file, in `third_party/licenses/LICENSE-dtl.txt` | BSD-3-Clause | Tatsuhiko Kubo | the shortest edit script of `code_diff` and `code_diff_lines`; FIGURE's Fortran diff (`src/lib/editor/figure_code_diff.F90`) is a port of it |
| [SDL](https://github.com/libsdl-org/SDL) | `release-3.4.20` | zlib | Sam Lantinga | window, input, OpenGL context, file dialogs |
| [IBM Plex Sans](https://github.com/IBM/plex) | 3.005, release `@ibm/plex-sans@1.1.0` (`ibm-plex-sans.zip`, SHA-256 `fb365d910566e6d199cc2c15579a7dd9a267128e18431a394ed81f1970c69200`), `fonts/complete/ttf/`: `third_party/fonts/IBMPlexSans-Regular.ttf`, `-Bold.ttf`, `-Italic.ttf`, `-BoldItalic.ttf` (unmodified) | OFL-1.1 | IBM Corp. (Reserved Font Name "Plex") | Regular: the default font of the interface; Bold, Italic, Bold Italic: Markdown's emphasis and headings; embedded |
| [IBM Plex Mono](https://github.com/IBM/plex) | Regular 2.005, release `@ibm/plex-mono@2.5.0`, `third_party/fonts/IBMPlexMono-Regular.ttf` (unmodified) | OFL-1.1 | IBM Corp. (Reserved Font Name "Plex") | the monospace font (`'plex-mono'`), embedded |
| [Nord](https://github.com/nordtheme/nord) | `src/nord.css`, commit `005e87e` | MIT | Sven Greb | the colours of the palette `nord` (`themes/palettes/nord.toml`), embedded |
| [Solarized](https://github.com/altercation/solarized) | `README.md`, commit `4f90b03` | MIT | Ethan Schoonover | the palettes `solarized-dark` and `solarized-light` |
| [Gruvbox](https://github.com/morhetz/gruvbox) | `colors/gruvbox.vim`, commit `0401386` | MIT (stated in its README and `package.json`; no licence file) | Pavel Pertsev | the palettes `gruvbox-dark` and `gruvbox-light` |
| [Dracula](https://github.com/dracula/dracula-theme) | `README.md`, commit `1e04a4b` | MIT | Dracula Theme | the palette `dracula` |
| [Catppuccin](https://github.com/catppuccin/palette) | `palette.json`, v1.8.0 (commit `07d02aa`) | MIT | Catppuccin | the palettes `catppuccin-mocha` and `catppuccin-latte` |
| [Tokyo Night](https://github.com/enkia/tokyo-night-vscode-theme) | `README.md` and `themes/tokyo-night-color-theme.json`, commit `da5546b` | MIT | Enkia | the palette `tokyo-night` |
| [One Dark](https://github.com/joshdick/onedark.vim) | `autoload/onedark.vim`, commit `ad9610c`; one grey (mono-2) from [Atom's One Dark](https://github.com/atom/atom/tree/master/packages/one-dark-syntax), commit `8ae45ca` | MIT | Joshua Dick; GitHub Inc. | the palette `one-dark` |
| [matplotlib](https://github.com/matplotlib/matplotlib) | v3.11.2, `lib/matplotlib/_cm_listed.py` (`_cividis_data`, `_inferno_data`, `_magma_data`, `_turbo_data`) | matplotlib licence (`LICENSE/LICENSE`) | Matplotlib Development Team | the colormaps `cividis` (designed by J. R. Nuñez, C. R. Anderton and R. S. Renslow, PNNL, contributed to matplotlib by its author, PR #9871), `inferno`, `magma` and `turbo`; values unchanged, written as CSV (`third_party/colormaps/<name>.csv`) |
| [mpl-colormaps](https://github.com/BIDS/colormap) | `colormaps.py`, commit `bc54947` | CC0-1.0 | Nathaniel J. Smith, Stéfan van der Walt | `inferno` and `magma`: their tables, equal to matplotlib's (checked by `scripts/gen_colormaps.py`) |
| [Turbo](https://gist.github.com/mikhailov-work/ee72ba4191942acecc03fe6da94fc73f) | `turbo_colormap.py`, gist revision `dccf285` | Apache-2.0 | Google LLC (Anton Mikhailov) | `turbo`: its table, equal to matplotlib's (checked) |
| [cmocean](https://github.com/matplotlib/cmocean) | v4.0.3, `cmocean/rgb/<name>-rgb.txt` | MIT | Kristen M. Thyng | the colormaps `thermal`, `haline`, `deep`, `balance` and `curl` (`curl`: 512 rows resampled linearly to 256, as cmocean does) |
| [Cool to Warm](https://www.kennethmoreland.com/color-advice/) (Kenneth Moreland) | `smooth-cool-warm-table-float-0256.csv`, [kennethmoreland-com.github.io](https://github.com/kennethmoreland-com/kennethmoreland-com.github.io) commit `04f580e`; licence: ParaView's, as that page states, text from ParaView v6.2.0 `Copyright.txt` | BSD-3-Clause | Kitware Inc. | the colormap `cool-warm`, ParaView's "Cool to Warm" |
| [Scientific colour maps](https://www.fabiocrameri.ch/colourmaps/) | 8.0.1, [Zenodo 10.5281/zenodo.8409685](https://doi.org/10.5281/zenodo.8409685), `ScientificColourMaps8.zip`, `<name>/<name>.txt`; licence from its `+LICENCE.pdf` | MIT | Fabio Crameri | the colormaps `batlow`, `vik`, `roma` and `romaO` |
| [Noto Sans Math](https://github.com/notofonts/math) | Regular 3.000, release `NotoSansMath-v3.000` (tag commit `00e9941`), `third_party/fonts/NotoSansMath-Regular.ttf` (unmodified, the unhinted TTF of the release archive `NotoSansMath-v3.000.zip`, SHA-256 `ac351837b41f8a897f020b97fb0f075ad574c1e9669fb5839ada1f92fd748356`), its licence `OFL.txt` as `LICENSE-NotoSansMath.txt` | OFL-1.1 | The Noto Project Authors | the fallback merged into every text font after Plex and Lucide: Greek, `∇`, the mathematical operators; embedded |
| [Lucide](https://lucide.dev) | `lucide-static` 1.61.0 (npm), `third_party/fonts/lucide.ttf` and its code point map `lucide-info.json` (both unmodified, from `font/`) | ISC, and MIT for the icons derived from Feather | Lucide Icons and Contributors; Cole Bemis (Feather) | the icons (`ICON_*`), embedded and merged into every text font |
| [Liberation Sans](https://github.com/liberationfonts/liberation-fonts) | 2.1.5, release `2.1.5` (`liberation-fonts-ttf-2.1.5.tar.gz`, SHA-256 `7191c669bf38899f73a2094ed00f7b800553364f90e2637010a69c0e268f25d0`): `third_party/fonts/LiberationSans-Regular.ttf`, `-Bold.ttf`, `-Italic.ttf`, `-BoldItalic.ttf` (unmodified), its licence `LICENSE` as `LICENSE-LiberationSans.txt` | OFL-1.1 | Google Corporation; Red Hat, Inc. (Reserved Font Names "Liberation", "Arimo", "Tinos", "Cousine") | foresight's sans faces (szaghi/figure#17 D4): its figures drawn in FIGURE in the typeface of their SVG and PDF; embedded, loaded when a figure first needs them |
| [Latin Modern](https://www.gust.org.pl/projects/e-foundry/latin-modern) | Roman 10 2.005, CTAN `fonts/lm.zip` (SHA-256 `71c48809cb50fbfe09c8eddaa251398957c7b243acdf69f7f807268f0d42c939`): `third_party/fonts/lmroman10-regular.otf`, `-bold.otf`, `-italic.otf`, `-bolditalic.otf` (unmodified); Latin Modern Math 1.959 (`latinmodern-math-1959.zip`, SHA-256 `aaaa060b4ffc091461e875efb9498b9abfa7c7a48f38eb33882868839903a4f8`): `third_party/fonts/latinmodern-math.otf` (unmodified); the licence `GUST-FONT-LICENSE.TXT` as `LICENSE-LatinModern.txt` | GUST Font License (LPPL 1.3c) | B. Jackowski, J. M. Nowacki, P. Strzelczyk, P. Pianowski (GUST e-foundry) | foresight's serif faces and its TeX math (szaghi/figure#17 D4); embedded, loaded when a figure first needs them |

## The Fortran libraries

FIGURE's builds also compile the author's Fortran libraries below from source, with FIGURE's flags
([szaghi/figure#15](https://github.com/szaghi/figure/issues/15), §6): `fobis fetch` clones each one's default branch
(never a pinned tag or commit) into `src/third_party/` (not tracked), the fobos modes compile its `src/lib`, `fpm.toml`
declares the same set as git dependencies, and `scripts/fpm_package.py` copies the sources into the fpm package
(`src/<library>/`, its MIT licence in `LICENSES/`). `scripts/check_sync.py` checks that `fobos` and `fpm.toml` name the
same set and that it is closed: every library one of them uses is listed too. Each of the author's is multi-licensed
(GPL-3, BSD-2, BSD-3 and MIT): FIGURE takes them under MIT, as itself; zip-fortran, which HDFor uses, is Jacob Williams'
under BSD-3. FIGURE's library does not use them yet: the tests compile and
call them (`src/tests/figure_test_sibling_libs.F90`), and the layers of #15 adopt them one step at a time.

| Project | Version | Licence | Copyright | In FIGURE |
|---|---|---|---|---|
| [PENF](https://github.com/szaghi/PENF) | `master`, fetched; built without `PENF_R16P` (no quadruple precision) | MIT (multi-licensed) | Stefano Zaghi | portable kinds and number-to-text conversions; used by BeFoR64, StringiFor |
| [FACE](https://github.com/szaghi/FACE) | `master`, fetched | MIT (multi-licensed) | Stefano Zaghi | ANSI colours of terminal text; used by StringiFor |
| [BeFoR64](https://github.com/szaghi/BeFoR64) | `master`, fetched | MIT (multi-licensed) | Stefano Zaghi | base64 of any intrinsic type (the remote mode's WebSocket handshake, #15 P25); used by StringiFor |
| [StringiFor](https://github.com/szaghi/StringiFor) | `master`, fetched | MIT (multi-licensed) | Stefano Zaghi | `type(string)`, UTF-8 throughout (Markdown, the code editor, text input: #15 P15, P16, P20) |
| [FUNDAL](https://github.com/szaghi/FUNDAL) | `main`, fetched; its CPU mode (no backend macro), without its MPI handler (`fundal_mpih_object.F90`, excluded by `fobos`) | MIT (multi-licensed) | Stefano Zaghi | one device-memory API over OpenACC, OpenMP offload and the CPU (the reduction on the device, #15 P6) |
| [foresight](https://github.com/szaghi/foresight) | `master`, fetched (v0.6.2 and later: it compiles with nvfortran and ifx under FIGURE's flags, szaghi/foresight#2) | MIT (multi-licensed since 2026-11-20, `923c490`) | Stefano Zaghi | its printf-subset formatter and tick locators: tick labels with the same digits on every compiler (#15 K4, P10) |
| [BARUCH](https://github.com/szaghi/BARUCH) | `main`, fetched | MIT (multi-licensed) | Stefano Zaghi | foresight's Markdown reader and writer (`foresight_markdown`, which foresight's figure uses for HTML captions); listed to keep the set closed |
| [VTKFortran](https://github.com/szaghi/VTKFortran) | `master`, fetched; built without `VTKFORTRAN_USE_HDF5`: no HDF5 linked, its bindings are stubs | MIT (multi-licensed) | Stefano Zaghi | foresight's VTK reader and writer (`foresight_io_vtk`: VTK XML and VTKHDF); listed to keep the set closed |
| [FoXy](https://github.com/szaghi/FoXy) | `master`, fetched | MIT (multi-licensed) | Stefano Zaghi | the XML VTKFortran reads; listed to keep the set closed |
| [HDFor](https://github.com/szaghi/HDFor) | `main`, fetched | MIT (multi-licensed) | Stefano Zaghi | pure-Fortran HDF5 (no C libhdf5) of foresight's reader of simulation files (`foresight_mesh_xh5f`) and of VTKFortran's VTKHDF; listed to keep the set closed |
| [zip-fortran](https://github.com/jacobwilliams/zip-fortran) | `master`, fetched; its `src` | BSD-3-Clause; its zstd codecs also under zstd's BSD licence (`LICENSE-zstd`) | Jacob Williams; Meta Platforms, Inc. (zstd) | the deflate HDFor reads and writes compressed datasets with (no C libz); listed to keep the set closed |

## Distributing a program built with FIGURE

- **MIT** (FIGURE, the Fortran libraries PENF, FACE, BeFoR64, StringiFor, FUNDAL, foresight, BARUCH, VTKFortran, FoXy and HDFor, Dear ImGui, ImPlot, ImPlot3D, miniz, stb_image, stb_image_write, stb_truetype, stb_rect_pack, ImGuiColorTextEdit, ImGuizmo, imgui_rich_md, imgui_md, md4c, the ProggyClean font, the
  Lucide icons derived from Feather, the palettes Nord, Solarized, Gruvbox, Dracula, Catppuccin, Tokyo Night and One Dark) and **ISC**
  (Lucide): the copyright notice and the permission notice must be included in all copies or substantial portions of
  the software. For a binary, ship the licence files with it (the `share/licenses/` tree, where the Lucide one is
  `share/licenses/lucide/`, ProggyClean's `share/licenses/proggyclean/` and the palettes' are
  `share/licenses/<palette>/`, or the texts in your documentation or "About" box). The ports keep the notices of what
  they are ported from: a program ships Dear ImGui's, ImPlot's, ImPlot3D's, ImGuizmo's, ImGuiColorTextEdit's,
  imgui_rich_md's and imgui_md's.
- **BSD-3-Clause** (dtl, in the code editor's diff; zip-fortran, with zstd's BSD licence for its codecs): reproduce
  their copyright notices, the conditions and the disclaimers in the documentation of a binary (`share/licenses/dtl/`;
  zip-fortran's `LICENSE` and `LICENSE-zstd`), and do not use their authors' names to promote it.
- **The colormaps** (`share/licenses/<project>/`, `<project>` one of `matplotlib`, `mpl-colormaps`, `turbo`,
  `cmocean`, `paraview`, `crameri`): MIT (cmocean, Crameri's), as above; **BSD-3-Clause** (ParaView's Cool to Warm):
  reproduce the copyright notice, the conditions and the disclaimer in the documentation of a binary, and do not use
  Kitware's name to promote it; **Apache-2.0** (Turbo): ship the licence and Google's notice with it (`LICENSE-turbo.txt`
  holds both); the **matplotlib licence**: keep its copyright notice, and a derivative work states its changes (here:
  the tables are matplotlib's values written as CSV); **CC0** (mpl-colormaps): no condition.
- **OFL-1.1** (IBM Plex Sans, IBM Plex Mono, Noto Sans Math, Liberation Sans): the fonts may be bundled and embedded
  with any software; their copyright and licence must accompany them (`share/licenses/ibm-plex/`, one file per font,
  the same text; `share/licenses/noto-sans-math/`, `share/licenses/liberation/`), and they may not be sold by
  themselves. A modified version of Plex may not use the name "Plex", nor one of Liberation its Reserved Font Names.
- **GUST Font License** (Latin Modern Roman, Latin Modern Math; LPPL 1.3c): the fonts may be distributed unmodified
  with their licence (`share/licenses/latin-modern/`); a modified version must be renamed.
- **zlib** (SDL): no notice is required in a binary distribution. Altered source versions must be marked as such, and
  the notice may not be removed from source distributions.

## Not bundled

Tools used only to build, test or document FIGURE (CMake, FoBiS, fpm, Python, VitePress, ffmpeg, ImageMagick,
Chromium) are not part of what a program links, and their licences do not apply to it.
