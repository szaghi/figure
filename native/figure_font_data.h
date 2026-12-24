// FIGURE's bundled fonts (third_party/fonts): their bytes, in a C data file generated at build time
// (figure_font_data.c, written by native/CMakeLists.txt and by scripts/fpm_package.py, the same text). The Fortran
// library reads them through figure_font_data_of and figure_font_size_of (src/lib/figure_font_bytes.F90;
// szaghi/figure#15 G3, H0 a). A call, not a
// bind(C) variable: Fortran would define such a variable itself (zero-filled), and the macOS and Windows linkers then
// keep that copy and never take this object.
#ifndef FIGURE_FONT_DATA_H
#define FIGURE_FONT_DATA_H

#ifdef __cplusplus
extern "C" {
#endif

// The fonts, in the order of the arrays (src/lib/figure_font_data.F90's FONT_* are these plus one).
enum figure_font_index {
   FIGURE_FONT_PLEX_SANS = 0,             // IBM Plex Sans Regular (OFL-1.1)
   FIGURE_FONT_PLEX_SANS_BOLD = 1,        // IBM Plex Sans Bold (OFL-1.1): Markdown's emphasis
   FIGURE_FONT_PLEX_SANS_ITALIC = 2,      // IBM Plex Sans Italic (OFL-1.1)
   FIGURE_FONT_PLEX_SANS_BOLD_ITALIC = 3, // IBM Plex Sans Bold Italic (OFL-1.1)
   FIGURE_FONT_PLEX_MONO = 4,             // IBM Plex Mono Regular (OFL-1.1)
   FIGURE_FONT_LUCIDE = 5,                // Lucide (ISC): the icons
   FIGURE_FONT_NOTO_MATH = 6,             // Noto Sans Math (OFL-1.1): the fallback merged into every text font
   FIGURE_FONT_LIBERATION_SANS = 7,             // Liberation Sans Regular (OFL-1.1): foresight's figures (#17)
   FIGURE_FONT_LIBERATION_SANS_BOLD = 8,        // Liberation Sans Bold (OFL-1.1)
   FIGURE_FONT_LIBERATION_SANS_ITALIC = 9,      // Liberation Sans Italic (OFL-1.1)
   FIGURE_FONT_LIBERATION_SANS_BOLD_ITALIC = 10, // Liberation Sans Bold Italic (OFL-1.1)
   FIGURE_FONT_LM_ROMAN = 11,                   // Latin Modern Roman 10 Regular (GUST font licence): serif figures
   FIGURE_FONT_LM_ROMAN_BOLD = 12,              // Latin Modern Roman 10 Bold (GUST font licence)
   FIGURE_FONT_LM_ROMAN_ITALIC = 13,            // Latin Modern Roman 10 Italic (GUST font licence)
   FIGURE_FONT_LM_ROMAN_BOLD_ITALIC = 14,       // Latin Modern Roman 10 Bold Italic (GUST font licence)
   FIGURE_FONT_LM_MATH = 15,                    // Latin Modern Math (GUST font licence): TeX math in figures
   FIGURE_FONT_COUNT = 16
};

// Each font's first byte and its size in bytes (static, read only).
extern const unsigned char *const figure_font_data[FIGURE_FONT_COUNT];
extern const int figure_font_size[FIGURE_FONT_COUNT];

// Font k's first byte and its size (k: figure_font_index; NULL and 0 outside it).
const unsigned char *figure_font_data_of(int k);
int figure_font_size_of(int k);

#ifdef __cplusplus
}
#endif

#endif
