!< figure_font_bytes, FIGURE's bundled fonts' bytes as Fortran sees them: the generated C data file's, not a copy.
module figure_font_bytes
!< figure_font_bytes, FIGURE's bundled fonts' bytes as Fortran sees them: the generated C data file's, not a copy.
!<
!< The bytes of third_party/fonts live in `figure_font_data.c`, a data-only C file written at build time by
!< native/CMakeLists.txt and scripts/fpm_package.py, the same text (szaghi/figure#15 G3, H0 a; its declarations are
!< native/figure_font_data.h). Its two arrays, each font's first byte and its size, are bound here as `bind(C)`
!< variables. gfortran, nvfortran and ifx emit such a variable as a common symbol, which the C file's definition
!< resolves: the linker takes the file's archive member for it, and the C file aligns its arrays to 64 bytes (ifx's
!< commons ask 32).
use, intrinsic :: iso_c_binding, only : c_f_pointer, c_int, c_int8_t, c_ptr
use, intrinsic :: iso_fortran_env, only : int32

implicit none
private
public :: FONT_PLEX_SANS, FONT_PLEX_SANS_BOLD, FONT_PLEX_SANS_ITALIC, FONT_PLEX_SANS_BOLD_ITALIC, FONT_PLEX_MONO, &
          FONT_LUCIDE, FONT_NOTO_MATH, FONT_COUNT, FONT_KEYS
public :: FONT_LIBERATION_SANS, FONT_LIBERATION_SANS_BOLD, FONT_LIBERATION_SANS_ITALIC, FONT_LIBERATION_SANS_BOLD_ITALIC, &
          FONT_LM_ROMAN, FONT_LM_ROMAN_BOLD, FONT_LM_ROMAN_ITALIC, FONT_LM_ROMAN_BOLD_ITALIC, FONT_LM_MATH
public :: font_bytes, font_index

! The fonts: figure_font_data.h's FIGURE_FONT_* plus one
integer(int32), parameter :: FONT_PLEX_SANS = 1_int32             !< IBM Plex Sans Regular (OFL-1.1).
integer(int32), parameter :: FONT_PLEX_SANS_BOLD = 2_int32        !< IBM Plex Sans Bold (OFL-1.1).
integer(int32), parameter :: FONT_PLEX_SANS_ITALIC = 3_int32      !< IBM Plex Sans Italic (OFL-1.1).
integer(int32), parameter :: FONT_PLEX_SANS_BOLD_ITALIC = 4_int32 !< IBM Plex Sans Bold Italic (OFL-1.1).
integer(int32), parameter :: FONT_PLEX_MONO = 5_int32             !< IBM Plex Mono Regular (OFL-1.1).
integer(int32), parameter :: FONT_LUCIDE = 6_int32                !< Lucide, the icons (ISC).
integer(int32), parameter :: FONT_NOTO_MATH = 7_int32             !< Noto Sans Math, the fallback (OFL-1.1).
! foresight's faces (szaghi/figure#17 D4): its figures drawn in FIGURE in the typefaces of its SVG and PDF
integer(int32), parameter :: FONT_LIBERATION_SANS = 8_int32              !< Liberation Sans Regular (OFL-1.1).
integer(int32), parameter :: FONT_LIBERATION_SANS_BOLD = 9_int32         !< Liberation Sans Bold (OFL-1.1).
integer(int32), parameter :: FONT_LIBERATION_SANS_ITALIC = 10_int32      !< Liberation Sans Italic (OFL-1.1).
integer(int32), parameter :: FONT_LIBERATION_SANS_BOLD_ITALIC = 11_int32 !< Liberation Sans Bold Italic (OFL-1.1).
integer(int32), parameter :: FONT_LM_ROMAN = 12_int32                    !< Latin Modern Roman 10 Regular (GUST).
integer(int32), parameter :: FONT_LM_ROMAN_BOLD = 13_int32               !< Latin Modern Roman 10 Bold (GUST).
integer(int32), parameter :: FONT_LM_ROMAN_ITALIC = 14_int32             !< Latin Modern Roman 10 Italic (GUST).
integer(int32), parameter :: FONT_LM_ROMAN_BOLD_ITALIC = 15_int32        !< Latin Modern Roman 10 Bold Italic (GUST).
integer(int32), parameter :: FONT_LM_MATH = 16_int32                     !< Latin Modern Math (GUST).
integer(int32), parameter :: FONT_COUNT = 16_int32                 !< Fonts (figure_font_data.h's FIGURE_FONT_COUNT).
character(len=*), parameter :: FONT_KEYS(FONT_COUNT) = [character(len=30) :: 'plex-sans', 'plex-sans-bold', &
                                                        'plex-sans-italic', 'plex-sans-bold-italic', 'plex-mono', &
                                                        'lucide', 'noto-math', 'liberation-sans', 'liberation-sans-bold', &
                                                        'liberation-sans-italic', 'liberation-sans-bold-italic', &
                                                        'latin-modern-roman', 'latin-modern-roman-bold', &
                                                        'latin-modern-roman-italic', 'latin-modern-roman-bold-italic', &
                                                        'latin-modern-math'] !< Their names (the hub's, figure_fonts.h).

interface
   ! A call, not a bind(C) variable: Fortran would define such a variable itself (zero-filled), and the macOS and
   ! Windows linkers keep that copy and never take figure_font_data.c's object (the fonts' bytes all null there).
   function figure_font_data_of(k) bind(C, name='figure_font_data_of') result(p)
   import :: c_int, c_ptr
   integer(c_int), value :: k !< Font, from 0 (figure_font_data.h's figure_font_index).
   type(c_ptr)           :: p !< Its first byte (C NULL outside the fonts).
   endfunction figure_font_data_of

   function figure_font_size_of(k) bind(C, name='figure_font_size_of') result(n)
   import :: c_int
   integer(c_int), value :: k !< Font, from 0.
   integer(c_int)        :: n !< Its size [bytes] (0 outside the fonts).
   endfunction figure_font_size_of
endinterface

contains
   function font_bytes(font) result(bytes)
   !< A bundled font's bytes: a pointer into the C file's static data (read only, never deallocated); unassociated
   !< for a number out of 1 to `FONT_COUNT`.
   integer(int32), intent(in) :: font     !< The font (`FONT_*`).
   integer(c_int8_t), pointer :: bytes(:) !< Its bytes.

   bytes => null()
   if (font < 1_int32 .or. font > FONT_COUNT) return
   call c_f_pointer(figure_font_data_of(int(font - 1_int32, c_int)), bytes, &
                [int(figure_font_size_of(int(font - 1_int32, c_int)), int32)])
   endfunction font_bytes

   pure function font_index(key) result(font)
   !< A bundled font by name (`FONT_KEYS`: 'plex-sans', 'plex-mono', ...); 0 for another name.
   character(len=*), intent(in) :: key  !< Name.
   integer(int32)                :: font !< The font (`FONT_*`), or 0.
   integer(int32)                :: k    !< Counter.

   font = 0_int32
   do k = 1_int32, FONT_COUNT
      if (key == trim(FONT_KEYS(k))) then
         font = k
         return
      endif
   enddo
   endfunction font_index
endmodule figure_font_bytes
