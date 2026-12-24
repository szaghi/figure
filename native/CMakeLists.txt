# FIGURE native layer: SDL3 and the C leaves the Fortran library calls (stb_truetype with stb_rect_pack, stb_image,
# stb_image_write, md4c, miniz), with the bundled fonts' data. C only: no C++ compiler is needed (szaghi/figure#15 P27).
#
# Built once, before any Fortran build, by scripts/build_native.sh. Neither FoBiS nor fpm compiles it: both only link
# the static libraries this project installs into <prefix>/lib (default: the repository's lib/).
#
# Pinned third-party versions:
#   SDL     release-3.4.20
#   miniz   3.0.2         -> deflate for the remote mode's compressed messages (MIT)
#   stb_image_write v1.16 -> JPEG for the remote mode's changing images, PNG and JPEG files (MIT or public domain),
#                            vendored unmodified in third_party/stb (one header)
#   stb_image v2.30       -> PNG and JPEG files read (fig_read_image, tex%load; MIT or public domain), vendored
#                            unmodified in third_party/stb (one header), the same stb commit as stb_image_write
#   stb_truetype v1.26    -> the glyph rasterizer and, with stb_rect_pack v1.01, the atlas packer of the Fortran core
#                            (MIT or public domain): Dear ImGui's copies, imstb_truetype.h and imstb_rectpack.h of
#                            its commit cf53467, vendored unmodified in third_party/stb (two headers)
#   md4c    release-0.5.3 -> the Markdown parser of the Markdown renderer (ig_markdown, markdown_view_object; MIT),
#                            vendored unmodified in third_party/md4c
cmake_minimum_required(VERSION 3.24)
project(figure_native LANGUAGES C)

set(CMAKE_POSITION_INDEPENDENT_CODE ON)

include(FetchContent)

set(FIGURE_SDL_TAG     "release-3.4.20" CACHE STRING "SDL git tag")
# the oldest SDL3 of a system FIGURE links (FIGURE_SYSTEM_SDL3): its first stable release, which has every function
# FIGURE calls; the Checks workflow runs the tests with it
set(FIGURE_SDL3_MIN    "3.2.0")

# ---- SDL3: built from source and linked statically (the default), or the system's -------------------------------
# FIGURE_SYSTEM_SDL3 (scripts/build_native.sh --system-sdl3, fobos' varset system-sdl3; Linux): no SDL3 is built, the
# system's shared SDL3 is found by pkg-config, at least FIGURE_SDL3_MIN, and lib/libfigure_sdl3.so is
# written, a GNU ld implicit linker script naming the libraries of `pkg-config --libs sdl3`
# by their paths: -lfigure_sdl3 links them, whatever lib/ holds from a default build (libSDL3.a)
option(FIGURE_SYSTEM_SDL3 "Link the system's shared SDL3 (pkg-config) instead of building SDL3 statically" OFF)
if(FIGURE_SYSTEM_SDL3)
   if(NOT (UNIX AND NOT APPLE))
      message(FATAL_ERROR "FIGURE_SYSTEM_SDL3 is for Linux: elsewhere SDL3 is built from source")
   endif()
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

# ---- miniz: deflate (remote mode), one C file from its release archive -------------------------------------------
FetchContent_Declare(miniz
   URL      https://github.com/richgel999/miniz/releases/download/3.0.2/miniz-3.0.2.zip
   URL_HASH SHA256=ada38db0b703a56d3dd6d57bf84a9c5d664921d870d8fea4db153979fb5332c5)
FetchContent_GetProperties(miniz)
if(NOT miniz_POPULATED)
   FetchContent_Populate(miniz)
endif()

set(FIGURE_MD4C_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/md4c)

add_library(figure_native STATIC
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_stb_truetype.c # font leaves of the Fortran core, #15 P17
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_stb_image_write.c # remote JPEG (#15 P25) and image files, G3
   ${CMAKE_CURRENT_SOURCE_DIR}/figure_stb_image.c # PNG and JPEG files read, #15 G3
   ${FIGURE_MD4C_DIR}/md4c.c
   ${miniz_SOURCE_DIR}/miniz.c)
# miniz: only its deflate and zlib-format functions, all under the mz_ prefix (no zlib names: a program may link zlib)
target_compile_definitions(figure_native PRIVATE MINIZ_NO_ARCHIVE_APIS MINIZ_NO_STDIO MINIZ_NO_TIME
                                                 MINIZ_NO_ZLIB_COMPATIBLE_NAMES)
target_include_directories(figure_native PRIVATE ${miniz_SOURCE_DIR})
# stb_image, stb_image_write (figure_stb_image.c, figure_stb_image_write.c), stb_truetype and stb_rect_pack
# (figure_stb_truetype.c, Dear ImGui's copies imstb_truetype.h and imstb_rectpack.h): their functions static
target_include_directories(figure_native PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/stb)
# The bundled fonts (third_party/fonts) as one generated C data file, figure_font_data.c (szaghi/figure#15 G3, H0 a):
# each font's bytes, then figure_font_data[] (each font's first byte) and figure_font_size[] (its size), in the order
# of native/figure_font_data.h, which declares them, and two accessors: the Fortran library calls
# figure_font_data_of/figure_font_size_of (src/lib/figure_font_bytes.F90; a call, unlike a bind(C) variable the
# Fortran side would define, makes every linker take this object). scripts/fpm_package.py writes the same text. The
# fonts: IBM Plex Sans Regular, Bold, Italic, Bold Italic (OFL-1.1; the interface's font, Markdown's emphasis), IBM Plex Mono
# (OFL-1.1, the monospace one), Lucide (ISC, the icons merged into every text font), Noto Sans Math (OFL-1.1, the
# fallback merged after them: Greek, the operators), and the faces of foresight's figures (szaghi/figure#17 D4):
# Liberation Sans 2.1.5 (OFL-1.1), Latin Modern Roman 10 2.005 and Latin Modern Math 1.959 (GUST font licence), loaded
# when a figure first needs them. Rewritten only when its text changes (a 5.4 MB file to compile).
set(FIGURE_FONTS IBMPlexSans-Regular.ttf IBMPlexSans-Bold.ttf IBMPlexSans-Italic.ttf IBMPlexSans-BoldItalic.ttf
                 IBMPlexMono-Regular.ttf lucide.ttf NotoSansMath-Regular.ttf LiberationSans-Regular.ttf
                 LiberationSans-Bold.ttf LiberationSans-Italic.ttf LiberationSans-BoldItalic.ttf lmroman10-regular.otf
                 lmroman10-bold.otf lmroman10-italic.otf lmroman10-bolditalic.otf latinmodern-math.otf)
set(FIGURE_FONT_DATA "// generated from third_party/fonts by native/CMakeLists.txt or scripts/fpm_package.py (the same text)\n")
string(APPEND FIGURE_FONT_DATA "#include \"figure_font_data.h\"\n")
set(FIGURE_FONT_PTRS "")
set(FIGURE_FONT_SIZES "")
set(font_k 0)
foreach(font ${FIGURE_FONTS})
   set(font_file ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/fonts/${font})
   set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${font_file})
   file(READ ${font_file} font_hex HEX)
   string(REGEX REPLACE "([0-9a-f][0-9a-f])" "0x\\1," font_bytes "${font_hex}")
   string(APPEND FIGURE_FONT_DATA "// ${font}\nstatic const unsigned char font${font_k}[] = {${font_bytes}};\n")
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
# No contraction of a * b + c into a fused multiply-add (GCC and Clang contract by default where the target has FMA:
# aarch64, x86-64 with -march=haswell and later): the glyphs' rasterization then rounds the same way on every platform,
# so a picture rendered headless does not depend on the machine (#7 S1). scripts/fpm_package.py sets the same.
target_compile_options(figure_native PRIVATE
   $<$<COMPILE_LANG_AND_ID:C,GNU,Clang,AppleClang,IntelLLVM>:-ffp-contract=off>)
target_include_directories(figure_native PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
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
# The licences of the code compiled into the libraries (MIT notices must travel with copies; see THIRD_PARTY.md).
# SDL installs its own, share/licenses/SDL3/LICENSE.txt.
# The projects FIGURE's Fortran core, plots, 3-D plots, gizmos, code editor and Markdown renderer are ported from keep
# their licences in third_party/licenses/ (LICENSE-<project>.txt), with ProggyClean's (the core's embedded font).
set(FIGURE_LICENSES_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../third_party/licenses)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-imgui.txt" DESTINATION share/licenses/imgui)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-implot.txt" DESTINATION share/licenses/implot)
install(FILES "${FIGURE_LICENSES_DIR}/LICENSE-implot3d.txt" DESTINATION share/licenses/implot3d)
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
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/fonts/LICENSE-LiberationSans.txt" DESTINATION share/licenses/liberation)
install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/../third_party/fonts/LICENSE-LatinModern.txt" DESTINATION share/licenses/latin-modern)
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
