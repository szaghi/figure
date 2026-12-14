# FIGURE native layer: Dear ImGui + ImPlot + ImPlot3D + cimgui + cimplot + cimplot3d + SDL3/OpenGL3 backends + the vendored
# extensions (ImGuiColorTextEdit, ImGuizmo, imgui_rich_md with md4c) + FIGURE glue.
#
# Built once, before any Fortran build, by scripts/build_native.sh. Neither FoBiS nor fpm compiles C++: both only link
# the static libraries this project installs into <prefix>/lib (default: the repository's lib/).
#
# Pinned third-party versions:
#   cimgui                -> Dear ImGui 1.93.1 WIP, docking branch at cf53467 (2026-11-10), vendored in
#                            third_party/cimgui: cimgui has no tag there, so FIGURE runs cimgui's generator (its tag
#                            1.93.1WIPdock) with scripts/gen_cimgui.sh (LuaJIT; to move Dear ImGui only, not to build)
#   cimplot v1.1          -> ImPlot 1.2 WIP (git submodule of cimplot); generated against cimgui 1.93dock, the same
#                            Dear ImGui 1.93 API (docking only adds to it)
#   cimplot3d v0.5        -> the C API of ImPlot3D 0.6 WIP and its generator metadata (read by gen_bindings.py),
#                            generated against the same Dear ImGui 1.93 API; fetched without its submodule
#   ImPlot3D              -> the small 3-D figures (ip3_*; MIT): brenocq/implot3d at commit c54525f (the submodule
#                            cimplot3d v0.5 pins: v0.5 with its version bumped), vendored in third_party/implot3d with
#                            FIGURE's patches (its patches/ directory). It needs Dear ImGui only (not ImPlot) and
#                            draws through its draw lists
#   SDL     release-3.4.20
#   miniz   3.0.2         -> deflate for the remote mode's compressed messages (MIT)
#   stb_image_write v1.16 -> JPEG for the remote mode's changing images, PNG and JPEG files (MIT or public domain),
#                            vendored unmodified in third_party/stb (one header)
#   stb_image v2.30       -> PNG and JPEG files read (fig_read_image, tex%load; MIT or public domain), vendored
#                            unmodified in third_party/stb (one header), the same stb commit as stb_image_write
#   stb_truetype v1.26    -> the glyph rasterizer and, with stb_rect_pack v1.01, the atlas packer of the Fortran core
#                            (MIT or public domain): Dear ImGui's copies, imstb_truetype.h and imstb_rectpack.h of
#                            cf53467, vendored unmodified in third_party/stb (two headers)
#   ImGuiColorTextEdit    -> the code editor and the text diff (code_editor_object, code_diff; MIT, with dtl, BSD-3),
#                            the goossens fork at commit 9f812a0, vendored in third_party/ImGuiColorTextEdit with
#                            FIGURE's two patches (its patches/ directory)
#   ImGuizmo              -> the view cube, the gizmos and the gradient editor (view3d_object%view_cube, %gizmo,
#                            ig_gradient_edit; MIT): ImGuizmo.cpp and ImGradient.cpp at commit 105e4fd, vendored in
#                            third_party/ImGuizmo with FIGURE's three patches (its patches/ directory)
#   imgui_rich_md         -> Markdown in the window (ig_markdown, markdown_view_object; MIT): pthom/imgui_rich_md at
#                            commit 427bcb1, its renderer, search and documents only (no LaTeX, Mermaid, code editor
#                            or URL images), vendored in third_party/imgui_rich_md with FIGURE's one patch (its
#                            patches/ directory); md4c (its Markdown parser, MIT) at release-0.5.3 (imgui_rich_md
#                            pins 481fbfb, its ancestor: the same md4c.h), vendored unmodified in third_party/md4c
cmake_minimum_required(VERSION 3.24)
project(figure_native LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

include(FetchContent)

set(FIGURE_CIMPLOT_TAG "v1.1"           CACHE STRING "cimplot git tag")
set(FIGURE_CIMPLOT3D_TAG "v0.5"         CACHE STRING "cimplot3d git tag")
set(FIGURE_SDL_TAG     "release-3.4.20" CACHE STRING "SDL git tag")

# ---- SDL3: built from source and linked statically (the default), or the system's -------------------------------
# FIGURE_SYSTEM_SDL3 (scripts/build_native.sh --system-sdl3, fobos' varset system-sdl3; Linux): no SDL3 is built, the
# system's shared SDL3 is found by pkg-config, at least the version pinned here (FIGURE_SDL_TAG, the one tested), and
# lib/libfigure_sdl3.so is written, a GNU ld implicit linker script naming the libraries of `pkg-config --libs sdl3`
# by their paths: -lfigure_sdl3 links them, whatever lib/ holds from a default build (libSDL3.a)
option(FIGURE_SYSTEM_SDL3 "Link the system's shared SDL3 (pkg-config) instead of building SDL3 statically" OFF)
if(FIGURE_SYSTEM_SDL3)
   if(NOT (UNIX AND NOT APPLE))
      message(FATAL_ERROR "FIGURE_SYSTEM_SDL3 is for Linux: elsewhere SDL3 is built from source")
   endif()
   string(REGEX REPLACE "^release-" "" FIGURE_SDL3_MIN "${FIGURE_SDL_TAG}")
   find_package(PkgConfig REQUIRED)
   pkg_check_modules(FIGURE_SDL3 IMPORTED_TARGET "sdl3>=${FIGURE_SDL3_MIN}")
   if(NOT FIGURE_SDL3_FOUND)
      execute_process(COMMAND ${PKG_CONFIG_EXECUTABLE} --modversion sdl3 OUTPUT_VARIABLE _sdl3_found
                      ERROR_QUIET OUTPUT_STRIP_TRAILING_WHITESPACE)
      if(NOT _sdl3_found)
         set(_sdl3_found "none")
      endif()
      message(FATAL_ERROR "FIGURE_SYSTEM_SDL3: pkg-config finds no sdl3 ${FIGURE_SDL3_MIN} or newer (found: "
                          "${_sdl3_found}; an SDL3 in a prefix of your own: PKG_CONFIG_PATH=<prefix>/lib/pkgconfig)")
   endif()
   message(STATUS "FIGURE_SYSTEM_SDL3: the system's SDL3 ${FIGURE_SDL3_VERSION}: ${FIGURE_SDL3_LINK_LIBRARIES}")
   string(CONCAT _sdl3_script "/* GNU ld implicit linker script, written by native/CMakeLists.txt"
                               " (FIGURE_SYSTEM_SDL3): the system's SDL3 ${FIGURE_SDL3_VERSION},"
                               " pkg-config --libs sdl3 */\nINPUT(")
   foreach(_sdl3_lib IN LISTS FIGURE_SDL3_LINK_LIBRARIES)
      string(APPEND _sdl3_script " \"${_sdl3_lib}\"")
   endforeach()
   string(APPEND _sdl3_script " )\n")
   file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/libfigure_sdl3.so "${_sdl3_script}")
   set(FIGURE_SDL3_TARGET PkgConfig::FIGURE_SDL3)
else()
   set(SDL_SHARED OFF CACHE BOOL "" FORCE)
   set(SDL_STATIC ON CACHE BOOL "" FORCE)
   # Installed next to the native layer: lib/pkgconfig/sdl3.pc carries the exact static link line of this platform
   # (scripts/fpm.sh reads it; scripts/check_sync.py checks the fobos varset of this platform against it).
   set(SDL_INSTALL ON CACHE BOOL "" FORCE)
   set(SDL_INSTALL_DOCS OFF CACHE BOOL "" FORCE)
   # Only what FIGURE uses (window, events, OpenGL, file dialogs): every other subsystem adds link dependencies
   # (ALSA/PulseAudio, CoreAudio, WASAPI, game controllers, ...) on every platform.
   foreach(_sdl_off AUDIO GPU RENDER CAMERA JOYSTICK HAPTIC HIDAPI SENSOR POWER TRAY)
      set(SDL_${_sdl_off} OFF CACHE BOOL "" FORCE)
   endforeach()
   set(SDL_TEST_LIBRARY OFF CACHE BOOL "" FORCE)
   set(SDL_EXAMPLES OFF CACHE BOOL "" FORCE)
   set(SDL_TESTS OFF CACHE BOOL "" FORCE)
   FetchContent_Declare(SDL3
      GIT_REPOSITORY https://github.com/libsdl-org/SDL
      GIT_TAG        ${FIGURE_SDL_TAG}
      GIT_SHALLOW    TRUE)
   FetchContent_MakeAvailable(SDL3)
   set(FIGURE_SDL3_TARGET SDL3::SDL3-static)
endif()

# ---- cimgui (with Dear ImGui): vendored, generated by scripts/gen_cimgui.sh (third_party/cimgui/VERSIONS) ----------
set(cimgui_SOURCE_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/cimgui)
# ---- cimplot (with ImPlot) and cimplot3d: sources only, compiled below ---------------------------------------------
FetchContent_Declare(cimplot
   GIT_REPOSITORY https://github.com/cimgui/cimplot
   GIT_TAG        ${FIGURE_CIMPLOT_TAG}
   GIT_SHALLOW    TRUE
   GIT_SUBMODULES implot)
# cimplot3d without its implot3d submodule: ImPlot3D is vendored (third_party/implot3d, patched)
FetchContent_Declare(cimplot3d
   GIT_REPOSITORY https://github.com/cimgui/cimplot3d
   GIT_TAG        ${FIGURE_CIMPLOT3D_TAG}
   GIT_SHALLOW    TRUE
   GIT_SUBMODULES "")
FetchContent_GetProperties(cimplot)
if(NOT cimplot_POPULATED)
   FetchContent_Populate(cimplot)
endif()
FetchContent_GetProperties(cimplot3d)
if(NOT cimplot3d_POPULATED)
   FetchContent_Populate(cimplot3d)
endif()

# ---- miniz: deflate (remote mode), one C file from its release archive -------------------------------------------
FetchContent_Declare(miniz
   URL      https://github.com/richgel999/miniz/releases/download/3.0.2/miniz-3.0.2.zip
   URL_HASH SHA256=ada38db0b703a56d3dd6d57bf84a9c5d664921d870d8fea4db153979fb5332c5)
FetchContent_GetProperties(miniz)
if(NOT miniz_POPULATED)
   FetchContent_Populate(miniz)
endif()

set(IMGUI_DIR  ${cimgui_SOURCE_DIR}/imgui)
set(IMPLOT_DIR ${cimplot_SOURCE_DIR}/implot)
# ImPlot3D (brenocq/implot3d at the commit cimplot3d's metadata describes), vendored: the small 3-D figures
set(IMPLOT3D_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/implot3d)
# ImGuiColorTextEdit (goossens fork), vendored: the code editor and the text diff
set(FIGURE_CTE_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/ImGuiColorTextEdit)
# ImGuizmo (its subset: ViewManipulate, Manipulate, ImGradient), vendored: the 3-D view's gizmos, the gradient editor
set(FIGURE_GIZMO_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/ImGuizmo)
# imgui_rich_md and md4c, vendored: Markdown in the window
set(FIGURE_RICHMD_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/imgui_rich_md)
set(FIGURE_MD4C_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/md4c)

# ---- FIGURE's patches to the fetched Dear ImGui and ImPlot (native/patches/imgui-*.patch, implot-*.patch) ----------
# Each patch changes one line. It is applied to a copy of the file in the build directory, compiled instead of the
# fetched one (the fetched sources stay as fetched, a FETCHCONTENT_SOURCE_DIR_CIMGUI included); scripts/fpm_package.py
# applies the same patches to the fpm package. A patch whose line is no longer in the file stops the configuration:
# upstream changed it (fixed, perhaps), and the patch is checked against its upstream issue, then updated or removed.
function(figure_patch_line source patch out) # further patches of the same file after `out`, applied in order
   file(READ ${source} text)
   foreach(p IN ITEMS ${patch} ${ARGN})
      file(READ ${p} diff)
      string(REPLACE "\r" "" diff "${diff}") # a checkout with CRLF line ends
      string(REGEX MATCH "\n-([^-\n][^\n]*)" old "${diff}") # the removed line, not the --- header
      set(old "${CMAKE_MATCH_1}")
      string(REGEX MATCH "\n\\+([^+\n][^\n]*)" new "${diff}") # the added line, not the +++ header
      set(new "${CMAKE_MATCH_1}")
      string(FIND "${text}" "${old}" at)
      if(at EQUAL -1)
         message(FATAL_ERROR "${p} does not apply to ${source}: its line changed upstream. Check the patch against "
                             "its upstream issue (THIRD_PARTY.md), then update or remove it.")
      endif()
      string(REPLACE "${old}" "${new}" text "${text}")
      set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${p})
   endforeach()
   if(EXISTS ${out})
      file(READ ${out} current)
   endif()
   if(NOT "${current}" STREQUAL "${text}")
      file(WRITE ${out} "${text}")
   endif()
   set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${source})
endfunction()
# ocornut/imgui#8718: TableUpdateLayout divides 0 by 0 in a SizingStretchProp table's first frame
figure_patch_line(${IMGUI_DIR}/imgui_tables.cpp ${CMAKE_CURRENT_SOURCE_DIR}/patches/imgui-0001-stretch-weight-zero-sum.patch
                  ${CMAKE_CURRENT_BINARY_DIR}/patched/imgui_tables.cpp)
# PlotDigital gives AddRectFilled its corners top and bottom swapped, which Dear ImGui 1.93 draws as nothing (#12, S8);
# a line segment normalised with 1/sqrt, not SSE's rsqrtss estimate, whose bits differ by CPU vendor (#15, 2026-11-23:
# the pictures then do not depend on the machine, and the Fortran plot frame draws the same vertices)
figure_patch_line(${IMPLOT_DIR}/implot_items.cpp ${CMAKE_CURRENT_SOURCE_DIR}/patches/implot-0001-digital-rect-order.patch
                  ${CMAKE_CURRENT_BINARY_DIR}/patched/implot_items.cpp
                  ${CMAKE_CURRENT_SOURCE_DIR}/patches/implot-0002-exact-inv-sqrt.patch)
# SetupAxisFormat keeps a format's first 15 characters only (FormatSpec[16]): the whole format is kept, in a buffer of
# its own per axis (#15, 2026-11-23: '%.1f metres per s' labelled '%.1f metres per' before)
figure_patch_line(${IMPLOT_DIR}/implot.cpp ${CMAKE_CURRENT_SOURCE_DIR}/patches/implot-0003-whole-axis-format.patch
                  ${CMAKE_CURRENT_BINARY_DIR}/patched/implot.cpp)

add_library(figure_native STATIC
   ${cimgui_SOURCE_DIR}/cimgui.cpp
   ${IMGUI_DIR}/imgui.cpp
   ${IMGUI_DIR}/imgui_draw.cpp
   ${IMGUI_DIR}/imgui_widgets.cpp
   ${CMAKE_CURRENT_BINARY_DIR}/patched/imgui_tables.cpp # patched: native/patches/imgui-0001-*.patch
   ${IMGUI_DIR}/imgui_demo.cpp
   ${IMGUI_DIR}/backends/imgui_impl_sdl3.cpp
   ${IMGUI_DIR}/backends/imgui_impl_opengl3.cpp
   ${cimplot_SOURCE_DIR}/cimplot.cpp
   ${CMAKE_CURRENT_BINARY_DIR}/patched/implot.cpp # patched: native/patches/implot-0003-*.patch
   ${CMAKE_CURRENT_BINARY_DIR}/patched/implot_items.cpp # patched: native/patches/implot-0001-*.patch
   ${IMPLOT_DIR}/implot_demo.cpp
   ${cimplot3d_SOURCE_DIR}/cimplot3d.cpp
   ${IMPLOT3D_DIR}/implot3d.cpp
   ${IMPLOT3D_DIR}/implot3d_items.cpp
   ${IMPLOT3D_DIR}/implot3d_meshes.cpp
   ${IMPLOT3D_DIR}/implot3d_demo.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_native.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_process.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_task.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_scope.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_canvas.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_files.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_dnd.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_plot_links.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_select.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_plot3d_pick.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_app.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_glue_generated.cpp  # generated by scripts/gen_bindings.py
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_glue_generated_plot.cpp   # generated by scripts/gen_bindings.py
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_glue_generated_layout.cpp # generated by scripts/gen_bindings.py
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_implot_glue.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_style_generated.cpp # generated by scripts/gen_bindings.py
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_theme.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_colormap.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_field.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_view3d.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_view3d_gizmo.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_remote.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_image.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_items.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_swrast.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_stb_truetype.c # font leaves of the Fortran core, #15 P17
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_stb_image_write.c # remote JPEG (#15 P25), image files (G3) of the Fortran path
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_stb_image.c # PNG and JPEG files read on the Fortran path, #15 G3
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_editor.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_core_text.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_plot3d.cpp
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_markdown.cpp
   ${FIGURE_CTE_DIR}/TextEditor.cpp
   ${FIGURE_CTE_DIR}/TextDiff.cpp
   ${FIGURE_GIZMO_DIR}/ImGuizmo.cpp
   ${FIGURE_GIZMO_DIR}/ImGradient.cpp
   ${FIGURE_RICHMD_DIR}/rich_md.cpp
   ${FIGURE_RICHMD_DIR}/narrative_programming.cpp
   ${FIGURE_RICHMD_DIR}/internal/rich_md_renderer.cpp
   ${FIGURE_RICHMD_DIR}/internal/rich_md_search.cpp
   ${FIGURE_MD4C_DIR}/md4c.c
   ${miniz_SOURCE_DIR}/miniz.c)
# miniz: only its deflate and zlib-format functions, all under the mz_ prefix (no zlib names: a program may link zlib)
target_compile_definitions(figure_native PRIVATE MINIZ_NO_ARCHIVE_APIS MINIZ_NO_STDIO MINIZ_NO_TIME
                                                 MINIZ_NO_ZLIB_COMPATIBLE_NAMES)
target_include_directories(figure_native PRIVATE ${miniz_SOURCE_DIR})
# stb_image and stb_image_write: PNG and JPEG, compiled in figure_image.cpp (and again as C for the Fortran path, #15
# K1: stb_image in figure_stb_image.c, stb_image_write in figure_stb_image_write.c), their functions static.
# figure_stb_truetype.c takes imstb_truetype.h and imstb_rectpack.h from here too: this call precedes the one adding
# Dear ImGui's directory, so its -I comes first (Dear ImGui's sources include their own copies, next to them)
target_include_directories(figure_native PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/stb)
# ImGuiColorTextEdit: its headers for figure_editor.cpp (TextEditor.cpp includes its languages/ by relative path)
target_include_directories(figure_native PRIVATE ${FIGURE_CTE_DIR})
# ImGuizmo: its headers for figure_view3d_gizmo.cpp and figure_colormap.cpp
target_include_directories(figure_native PRIVATE ${FIGURE_GIZMO_DIR})
# imgui_rich_md: its headers for figure_markdown.cpp; md4c's for its renderer. rich_md.cpp takes stb_image from
# figure_image.cpp through native/figure_rich_md_stb.h (its patch 0001), found in native/ (a public include directory)
target_include_directories(figure_native PRIVATE ${FIGURE_RICHMD_DIR} ${FIGURE_MD4C_DIR})
# cimplot3d.cpp includes "./implot3d/implot3d.h": found as third_party/./implot3d/implot3d.h, the vendored copy
set_source_files_properties(${cimplot3d_SOURCE_DIR}/cimplot3d.cpp PROPERTIES
                            INCLUDE_DIRECTORIES ${CMAKE_CURRENT_SOURCE_DIR}/../third_party)
# The browser client page, embedded in figure_remote.cpp as a C++ raw string (reconfigured when the page changes).
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/figure_remote_client.html)
file(READ ${CMAKE_CURRENT_SOURCE_DIR}/figure_remote_client.html FIGURE_REMOTE_CLIENT)
file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/figure_remote_client.inc
     "// generated from native/figure_remote_client.html by native/CMakeLists.txt\n"
     "static const char client_html[] = R\"FIGUREHTML(${FIGURE_REMOTE_CLIENT})FIGUREHTML\";\n")
# The themes, looks and palettes, embedded in figure_theme.cpp as C++ raw strings, one per themes/<name>.toml,
# themes/looks/<name>.toml and themes/palettes/<name>.toml (reconfigured when one changes).
set(FIGURE_THEMES_INC "// generated from themes/*.toml, themes/looks/*.toml and themes/palettes/*.toml by native/CMakeLists.txt\nstruct theme_source { const char *name; const char *text; };\n")
foreach(theme_kind THEMES LOOKS PALETTES)
   if(theme_kind STREQUAL "THEMES")
      set(theme_dir ${CMAKE_CURRENT_SOURCE_DIR}/../themes)
   elseif(theme_kind STREQUAL "LOOKS")
      set(theme_dir ${CMAKE_CURRENT_SOURCE_DIR}/../themes/looks)
   else()
      set(theme_dir ${CMAKE_CURRENT_SOURCE_DIR}/../themes/palettes)
   endif()
   file(GLOB FIGURE_THEME_FILES ${theme_dir}/*.toml)
   list(SORT FIGURE_THEME_FILES)
   set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${FIGURE_THEME_FILES} ${theme_dir})
   string(APPEND FIGURE_THEMES_INC "const theme_source ${theme_kind}[] = {\n")
   foreach(theme_file ${FIGURE_THEME_FILES})
      get_filename_component(theme_name ${theme_file} NAME_WE)
      file(READ ${theme_file} theme_text)
      string(APPEND FIGURE_THEMES_INC "   {\"${theme_name}\", R\"FIGURETHEME(${theme_text})FIGURETHEME\"},\n")
   endforeach()
   string(APPEND FIGURE_THEMES_INC "};\n")
endforeach()
file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/figure_themes.inc "${FIGURE_THEMES_INC}")
# The bundled colormaps, embedded in figure_colormap.cpp as C++ raw strings, one per third_party/colormaps/<name>.csv
# (256 RGB rows each, written by scripts/gen_colormaps.py; reconfigured when one changes).
file(GLOB FIGURE_COLORMAP_FILES ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/colormaps/*.csv)
list(SORT FIGURE_COLORMAP_FILES)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${FIGURE_COLORMAP_FILES}
             ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/colormaps)
set(FIGURE_COLORMAPS_INC "// generated from third_party/colormaps/*.csv by native/CMakeLists.txt\nstruct colormap_source { const char *name; const char *text; };\nconst colormap_source COLORMAPS[] = {\n")
foreach(colormap_file ${FIGURE_COLORMAP_FILES})
   get_filename_component(colormap_name ${colormap_file} NAME_WE)
   file(READ ${colormap_file} colormap_text)
   string(APPEND FIGURE_COLORMAPS_INC "   {\"${colormap_name}\", R\"FIGURECMAP(${colormap_text})FIGURECMAP\"},\n")
endforeach()
string(APPEND FIGURE_COLORMAPS_INC "};\n")
file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/figure_colormaps.inc "${FIGURE_COLORMAPS_INC}")
# The bundled fonts (third_party/fonts) as one generated C data file, figure_font_data.c (szaghi/figure#15 G3, H0 a):
# each font's bytes, then figure_font_data[] (each font's first byte) and figure_font_size[] (its size), in the order
# of native/figure_font_data.h, which declares them, and two accessors: the hub hands the bytes to Dear ImGui, the
# Fortran path calls figure_font_data_of/figure_font_size_of (src/lib/figure_font_bytes.F90; a call, unlike a bind(C)
# variable the Fortran side would define, makes every linker take this object). scripts/fpm_package.py writes the same
# text. The fonts: IBM
# Plex Sans Regular, Bold, Italic, Bold Italic (OFL-1.1; the interface's font, Markdown's emphasis), IBM Plex Mono
# (OFL-1.1, the monospace one), Lucide (ISC, the icons merged into every text font) and Noto Sans Math (OFL-1.1, the
# fallback merged after them: Greek, the operators). Rewritten only when its text changes (a 2.6 MB file to compile).
set(FIGURE_FONTS IBMPlexSans-Regular IBMPlexSans-Bold IBMPlexSans-Italic IBMPlexSans-BoldItalic IBMPlexMono-Regular
                 lucide NotoSansMath-Regular)
set(FIGURE_FONT_DATA "// generated from third_party/fonts by native/CMakeLists.txt or scripts/fpm_package.py (the same text)\n")
string(APPEND FIGURE_FONT_DATA "#include \"figure_font_data.h\"\n")
set(FIGURE_FONT_PTRS "")
set(FIGURE_FONT_SIZES "")
set(font_k 0)
foreach(font ${FIGURE_FONTS})
   set(font_file ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/fonts/${font}.ttf)
   set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${font_file})
   file(READ ${font_file} font_hex HEX)
   string(REGEX REPLACE "([0-9a-f][0-9a-f])" "0x\\1," font_bytes "${font_hex}")
   string(APPEND FIGURE_FONT_DATA "// ${font}.ttf\nstatic const unsigned char font${font_k}[] = {${font_bytes}};\n")
   string(APPEND FIGURE_FONT_PTRS "font${font_k}, ")
   string(APPEND FIGURE_FONT_SIZES "(int)sizeof(font${font_k}), ")
   math(EXPR font_k "${font_k} + 1")
endforeach()
# 64-byte aligned (kept from when the Fortran side bound the arrays as bind(C) variables)
string(APPEND FIGURE_FONT_DATA "_Alignas(64) const unsigned char *const figure_font_data[FIGURE_FONT_COUNT] = {${FIGURE_FONT_PTRS}};\n")
string(APPEND FIGURE_FONT_DATA "_Alignas(64) const int figure_font_size[FIGURE_FONT_COUNT] = {${FIGURE_FONT_SIZES}};\n")
string(APPEND FIGURE_FONT_DATA "const unsigned char *figure_font_data_of(int k) { return k >= 0 && k < FIGURE_FONT_COUNT ? figure_font_data[k] : 0; }\n")
string(APPEND FIGURE_FONT_DATA "int figure_font_size_of(int k) { return k >= 0 && k < FIGURE_FONT_COUNT ? figure_font_size[k] : 0; }\n")
file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/figure_font_data.c.new "${FIGURE_FONT_DATA}")
file(COPY_FILE ${CMAKE_CURRENT_BINARY_DIR}/figure_font_data.c.new ${CMAKE_CURRENT_BINARY_DIR}/figure_font_data.c
     ONLY_IF_DIFFERENT)
target_sources(figure_native PRIVATE ${CMAKE_CURRENT_BINARY_DIR}/figure_font_data.c)
target_include_directories(figure_native PRIVATE ${CMAKE_CURRENT_BINARY_DIR})
if(WIN32)
   target_link_libraries(figure_native PUBLIC ws2_32)
endif()
# Same configuration cimgui/cimplot were generated with: their C structs must match the C++ ones bit for bit.
# IMGUI_DISABLE_SSE: ImRsqrt and ImRsqrtPrecise are 1/sqrtf, not SSE's rsqrtss estimate, whose bits differ by CPU vendor
# (#15, 2026-11-23: the pictures then do not depend on the machine); it also takes the CRC32C table for the IDs' hash
# instead of SSE 4.2's instruction, which computes the same values, and ImIsTruncated4's plain form (the same result).
# IMGUI_ENABLE_TEST_ENGINE compiles in Dear ImGui's item hooks, implemented by FIGURE (figure_items.cpp: no
# imgui_test_engine code). It changes no structure (ImGuiContext has its TestEngineHookItems either way) and adds only
# enum values; with the hooks off (g.TestEngineHookItems false: every program that does not record items) a registered
# item costs one test of that boolean.
target_compile_definitions(figure_native PUBLIC
   IMGUI_USER_CONFIG="${cimgui_SOURCE_DIR}/cimconfig.h"
   IMGUI_DISABLE_OBSOLETE_FUNCTIONS=1
   IMGUI_ENABLE_TEST_ENGINE
   IMGUI_DISABLE_SSE)
# No contraction of a * b + c into a fused multiply-add (GCC and Clang contract by default where the target has FMA:
# aarch64, x86-64 with -march=haswell and later): Dear ImGui's and ImPlot's layout arithmetic and the CPU renderer's
# then round the same way on every platform, so a picture rendered headless does not depend on the machine (#7 S1: an
# FMA build moved an axis by one pixel row). MSVC does not contract by default. scripts/fpm_package.py sets the same
# with pragmas in imconfig.h.
target_compile_options(figure_native PRIVATE
   $<$<COMPILE_LANG_AND_ID:CXX,GNU,Clang,AppleClang,IntelLLVM>:-ffp-contract=off>
   $<$<COMPILE_LANG_AND_ID:C,GNU,Clang,AppleClang,IntelLLVM>:-ffp-contract=off>)
target_include_directories(figure_native PUBLIC
   ${CMAKE_CURRENT_SOURCE_DIR} ${cimgui_SOURCE_DIR} ${IMGUI_DIR} ${IMGUI_DIR}/backends ${cimplot_SOURCE_DIR} ${IMPLOT_DIR}
   ${cimplot3d_SOURCE_DIR} ${IMPLOT3D_DIR})
target_link_libraries(figure_native PUBLIC ${FIGURE_SDL3_TARGET})

install(TARGETS figure_native ARCHIVE DESTINATION lib)
# Apple: SDL's Objective-C uses clang builtins (___isPlatformVersionAtLeast, behind @available) from clang's runtime
# library, which clang's driver links by itself and gfortran's does not. Installed as libfigure_clang_rt.a for the
# macos varset of fobos (the path of the original depends on the Xcode version).
if(APPLE)
   execute_process(COMMAND ${CMAKE_C_COMPILER} -print-resource-dir OUTPUT_VARIABLE _clang_resource_dir
                   OUTPUT_STRIP_TRAILING_WHITESPACE)
   set(_clang_rt "${_clang_resource_dir}/lib/darwin/libclang_rt.osx.a")
   if(NOT EXISTS "${_clang_rt}")
      message(FATAL_ERROR "clang runtime library not found: ${_clang_rt} (build the native layer with Apple clang)")
   endif()
   install(FILES "${_clang_rt}" DESTINATION lib RENAME libfigure_clang_rt.a)
   # fpm.toml links figure_platform last. With GNU ld (Linux, Windows) scripts/check_sync.py --fpm-link writes it as
   # a linker script adding the platform libraries after fpm's objects; ld64 reads no linker scripts and does not
   # depend on link order, so on macOS it is a real (near-empty) archive and the libraries go in fpm's --link-flag.
   file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/figure_platform.c"
        "/* placeholder of fpm's figure_platform on macOS: see native/CMakeLists.txt */\nint figure_platform_placeholder;\n")
   add_library(figure_platform STATIC "${CMAKE_CURRENT_BINARY_DIR}/figure_platform.c")
   install(TARGETS figure_platform ARCHIVE DESTINATION lib)
endif()
# The static SDL3 archive, next to ours, so the Fortran link line is just -lfigure_native -lSDL3; or the linker script
# that names the system's SDL3 (FIGURE_SYSTEM_SDL3: -lfigure_native -lfigure_sdl3)
if(FIGURE_SYSTEM_SDL3)
   install(FILES ${CMAKE_CURRENT_BINARY_DIR}/libfigure_sdl3.so DESTINATION lib)
else()
   install(FILES $<TARGET_FILE:SDL3::SDL3-static> DESTINATION lib)
endif()
install(FILES ${CMAKE_CURRENT_SOURCE_DIR}/figure_native.h DESTINATION include)
# The licences of the code compiled into the libraries (MIT notices must travel with copies; see THIRD_PARTY.md).
# SDL installs its own, share/licenses/SDL3/LICENSE.txt.
# The projects FIGURE's Fortran core, plots, 3-D plots, gizmos, code editor and Markdown renderer are ported from keep
# their licences in third_party/licenses/ (LICENSE-<project>.txt), with ProggyClean's (the core's embedded font).
set(FIGURE_LICENSES_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/licenses)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-imgui.txt" DESTINATION share/licenses/imgui)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-implot.txt" DESTINATION share/licenses/implot)
install(FILES "${cimgui_SOURCE_DIR}/LICENSE" DESTINATION share/licenses/cimgui)
install(FILES "${cimplot_SOURCE_DIR}/LICENSE" DESTINATION share/licenses/cimplot)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-implot3d.txt" DESTINATION share/licenses/implot3d)
install(FILES "${cimplot3d_SOURCE_DIR}/LICENSE" DESTINATION share/licenses/cimplot3d)
install(FILES "${miniz_SOURCE_DIR}/LICENSE" DESTINATION share/licenses/miniz)
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/stb/LICENSE-stb.txt" DESTINATION share/licenses/stb)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-imguicolortextedit.txt" DESTINATION share/licenses/imguicolortextedit)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-dtl.txt" DESTINATION share/licenses/dtl)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-imguizmo.txt" DESTINATION share/licenses/imguizmo)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-imgui_rich_md.txt" "${FIGURE_LICENSES_DIR}/LICENSE-imgui_md.txt"
        DESTINATION share/licenses/imgui_rich_md)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-proggyclean.txt" DESTINATION share/licenses/proggyclean)
install(FILES "${FIGURE_MD4C_DIR}/LICENSE.md" DESTINATION share/licenses/md4c)
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../LICENSE.mit.md" DESTINATION share/licenses/figure)
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/fonts/LICENSE-IBMPlexSans.txt" DESTINATION share/licenses/ibm-plex)
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/fonts/LICENSE-IBMPlexMono.txt" DESTINATION share/licenses/ibm-plex)
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/fonts/LICENSE-Lucide.txt" DESTINATION share/licenses/lucide)
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/fonts/LICENSE-NotoSansMath.txt" DESTINATION share/licenses/noto-sans-math)
# The bundled palettes' licences (themes/palettes: their colours are the upstream projects' own, MIT)
file(GLOB FIGURE_PALETTE_LICENSES ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/palettes/LICENSE-*.txt)
foreach(palette_license ${FIGURE_PALETTE_LICENSES})
   get_filename_component(palette_project ${palette_license} NAME_WE)
   string(REPLACE "LICENSE-" "" palette_project ${palette_project})
   install(FILES ${palette_license} DESTINATION share/licenses/${palette_project})
endforeach()
# The bundled colormaps' licences (third_party/colormaps/LICENSE-<project>.txt, see THIRD_PARTY.md)
file(GLOB FIGURE_COLORMAP_LICENSES ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/colormaps/LICENSE-*.txt)
foreach(colormap_license ${FIGURE_COLORMAP_LICENSES})
   get_filename_component(colormap_project ${colormap_license} NAME_WE)
   string(REPLACE "LICENSE-" "" colormap_project ${colormap_project})
   install(FILES ${colormap_license} DESTINATION share/licenses/${colormap_project})
endforeach()
