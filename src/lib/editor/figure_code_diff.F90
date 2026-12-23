!< figure_code_diff, the text diff: dtl's shortest edit script of two texts' lines, and FIGURE's glue around it.
module figure_code_diff
!< figure_code_diff, the text diff: dtl's shortest edit script of two texts' lines, and FIGURE's glue around it.
!<
!< szaghi/figure#15 P16. `diff_compose` is dtl's `Diff<std::string_view>::compose` (third_party/ImGuiColorTextEdit/dtl.h,
!< BSD): Wu, Manber and Myers' O(NP) algorithm over the lines of two texts (compared whole, byte for byte), the
!< shorter sequence first (swapped when the first is not shorter), the edit path followed back and recorded as the
!< shortest edit script: each line common, added (of the second text) or deleted (of the first), with its index in each
!< text (from 1, 0 for none), in dtl's order (no deletes moved first). A path longer than dtl's 2,000,000 coordinates
!< is recorded in parts, from where the last one stopped, as dtl does. `fig_code_diff_lines` is the glue's (the lines
!< added and removed, as `code_diff_lines` reports them).
use, intrinsic :: iso_c_binding, only : c_char, c_double, c_float, c_int, c_long_long
use, intrinsic :: iso_fortran_env, only : int8, int32, int64
use figure_code_document, only : code_document

implicit none
private
public :: SES_DELETE, SES_COMMON, SES_ADD
public :: diff_lines, diff_compose, fig_code_diff_lines, fig_code_diff

integer(int8),  parameter :: SES_DELETE = -1_int8 !< A line of the first text only.
integer(int8),  parameter :: SES_COMMON = 0_int8  !< A line of both.
integer(int8),  parameter :: SES_ADD = 1_int8     !< A line of the second text only.

type :: diff_state
   !< dtl's `Diff` state over two texts' lines: A the shorter (B when the texts are swapped).
   integer(int64), allocatable :: loff(:), llen(:) !< The first text's lines (offsets, lengths).
   integer(int64), allocatable :: roff(:), rlen(:) !< The second text's.
   logical                     :: swapped = .false. !< A is the second text.
   integer(int64)              :: a0 = 0_int64, b0 = 0_int64 !< First lines of A and B considered (after restarts).
   integer(int64)              :: m = 0_int64, n = 0_int64   !< Lines of A and B considered.
   integer(int64)              :: delta = 0_int64, offset = 0_int64 !< dtl's.
   integer(int64)              :: ox = 0_int64, oy = 0_int64 !< dtl's offsets of a restart.
   integer(int64), allocatable :: fp(:), path(:)   !< dtl's fp and path, from 0.
   integer(int64), allocatable :: cx(:), cy(:), ck(:) !< dtl's pathCordinates.
   integer(int64)              :: nc = 0_int64     !< Coordinates.
endtype diff_state

type :: diff_view
   !< A diff drawn by id (the glue's `diff_t`: TextDiff and its texts).
   integer(c_int)                :: key = 0_c_int        !< Its Dear ImGui id.
   integer(c_int)                :: last_frame = 0_c_int !< The frame it was last drawn.
   character(len=:), allocatable :: left, right, packed  !< Texts (LF), the language's definition.
   integer(int32)                :: side_code = -1_int32 !< The layout drawn (-1: none yet).
   logical                       :: side = .false.       !< sideBySideMode.
   logical                       :: prev_side = .false.  !< previousSideBySideMode.
   integer(int32)                :: lang = 0_int32       !< config.language.
   integer(int32)                :: lcur = 0_int32, rcur = 0_int32 !< The colourizers' languages.
   type(code_document)           :: ldoc, rdoc           !< The documents.
   integer(int32)                :: n = 0_int32          !< Rows (the script's entries).
   integer(int8),  allocatable   :: kind(:)              !< Each row's kind (`SES_*`).
   integer(int32), allocatable   :: lline(:), rline(:)   !< Its lines (from 0).
   integer(int32), allocatable   :: rcols(:)             !< Its columns.
   logical                       :: show_spaces = .false., show_tabs = .false. !< The glue: no blanks shown.
   logical                       :: minimap = .true.     !< showScrollbarMiniMap.
   integer(c_int)                :: palette_base(0:32) = 0_c_int !< paletteBase.
   integer(c_int)                :: palette(0:32) = 0_c_int      !< palette.
   real(c_float)                 :: palette_alpha = -1.0_c_float !< paletteAlpha.
   integer(c_int)                :: added = 0_c_int, deleted = 0_c_int !< addedColor, deletedColor.
   integer(int32)                :: i_ts_l = 0_int32, i_ts_r = 0_int32, i_max = 0_int32 !< The integrated view's.
   real(c_float)                 :: i_scroll = 0.0_c_float !< ... textScroll.
   integer(int32)                :: s_ts_l = 0_int32, s_ts_r = 0_int32, s_max = 0_int32 !< The side-by-side view's.
   real(c_float)                 :: s_scroll = 0.0_c_float !< ... textScroll.
endtype diff_view

type :: diff_box
   !< A slot of the views' table.
   type(diff_view), allocatable :: v !< The view.
endtype diff_box


interface
   pure function c_log10(x) result(r) bind(C, name='log10')
   !< C's `log10`.
   import :: c_double
   implicit none
   real(c_double), value :: x !< Argument.
   real(c_double)        :: r !< Result.
   endfunction c_log10
endinterface

interface
   module pure subroutine diff_lines(t, off, n, count)
   !< The lines of `t` (LF-separated; the part after the last LF is a line, empty or not): their offsets and lengths.
   character(len=*),            intent(in)  :: t      !< Text.
   integer(int64), allocatable, intent(out) :: off(:) !< Offsets (bytes before each line).
   integer(int64), allocatable, intent(out) :: n(:)   !< Lengths.
   integer(int32),              intent(out) :: count  !< Lines.
   endsubroutine diff_lines

   module subroutine diff_compose(left, right, kind, before, after, nses)
   !< dtl's shortest edit script of `left`'s lines into `right`'s: `kind(k)` (`SES_*`), the line's index in `left`
   !< (`before`) and in `right` (`after`), from 1 (0 for none), for k = 1..`nses`.
   character(len=*),            intent(in)  :: left      !< The first text.
   character(len=*),            intent(in)  :: right     !< The second text.
   integer(int8),  allocatable, intent(out) :: kind(:)   !< Each entry's kind.
   integer(int64), allocatable, intent(out) :: before(:) !< Its line in `left`.
   integer(int64), allocatable, intent(out) :: after(:)  !< Its line in `right`.
   integer(int32),              intent(out) :: nses      !< Entries.
   endsubroutine diff_compose

   module function fig_code_diff_lines(left, left_len, right, right_len, added, n_added, removed, n_removed, cap) &
      result(status)
   !< The lines of `right` added and of `left` removed (from 1), by the diff's algorithm: counts in `n_added`,
   !< `n_removed`; up to `cap` of each written. No Dear ImGui: a task may call it.
   character(kind=c_char), intent(in)    :: left(*)    !< The old text.
   integer(c_long_long),   intent(in)    :: left_len   !< Its length.
   character(kind=c_char), intent(in)    :: right(*)   !< The new text.
   integer(c_long_long),   intent(in)    :: right_len  !< Its length.
   integer(c_int),         intent(inout) :: added(*)   !< Lines added.
   integer(c_int),         intent(out)   :: n_added    !< Their count.
   integer(c_int),         intent(inout) :: removed(*) !< Lines removed.
   integer(c_int),         intent(out)   :: n_removed  !< Their count.
   integer(c_int),         intent(in)    :: cap        !< Room in each.
   integer(c_int)                        :: status     !< Status.
   endfunction fig_code_diff_lines

   module function fig_code_diff(id, id_len, left, left_len, right, right_len, packed, packed_len, side_by_side, width, &
                          height) result(status)
   !< The glue's `fig_code_diff`: the diff drawn by id, its state kept per Dear ImGui id (the texts compared again when
   !< they, the language or the layout change), forgotten when not drawn for 600 frames.
   character(kind=c_char), intent(in) :: id(*)        !< Widget id.
   integer(c_int),         intent(in) :: id_len       !< Its length.
   character(kind=c_char), intent(in) :: left(*)      !< The old text.
   integer(c_long_long),   intent(in) :: left_len     !< Its length.
   character(kind=c_char), intent(in) :: right(*)     !< The new text.
   integer(c_long_long),   intent(in) :: right_len    !< Its length.
   character(kind=c_char), intent(in) :: packed(*)    !< Language.
   integer(c_int),         intent(in) :: packed_len   !< Its length.
   integer(c_int),         intent(in) :: side_by_side !< Two columns.
   real(c_double),         intent(in) :: width        !< Width.
   real(c_double),         intent(in) :: height       !< Height.
   integer(c_int)                     :: status       !< Status.
   endfunction fig_code_diff
endinterface
endmodule figure_code_diff
