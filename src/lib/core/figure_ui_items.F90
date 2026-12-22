!< figure_ui_items, FIGURE's table of the items the core drew, for figure_testing's paths (G3 H8).
module figure_ui_items
!< figure_ui_items, FIGURE's table of the items the core drew, for figure_testing's paths (G3 H8).
!<
!< szaghi/figure#15 G3 H8, Implementation B of `native/figure_items.cpp`: the same records, rules and queries, over the
!< core's test-engine hooks (figure_ui_context's `item_add_hook` and `item_info_hook`, called where Dear ImGui calls
!< `IMGUI_TEST_ENGINE_ITEM_ADD` and `IMGUI_TEST_ENGINE_ITEM_INFO` while `ctx%test_engine_hook_items` is true).
!<
!< The records of one frame form a table (the one being built); at `ui_items_frame_begin` (before `ui_new_frame`,
!< after `ui_render`) it becomes the last frame's, and the text that frame drew is read from its draw data (glyph quads
!< matched to the atlas's baked glyphs by their texture coordinates): the value an item shows. Queries read the last
!< frame only:
!<
!< - `ui_item_find`: the one item a path names (`Window/Label`, `//Window/Label`, `##id`, `*`, `$$n`, `\/` a slash in
!<   a segment), its rectangle, the point to click, its state bits and role, its full path; or the message of
!<   `fig_item_find` (no item and the nearest one, several items, an id conflict, a malformed path);
!< - `ui_item_value`: the text an item shows, its label taken out (`fig_item_value`);
!< - `ui_items_list`: the id conflicts or the unnamed items (`fig_items_list`);
!< - `ui_items_name`, `ui_items_name_last`, `ui_items_tooltip_last`: the last item's accessible name, its tooltip
!<   (`fig_items_name`, `figure_items::name_last`, `fig_items_tooltip`);
!< - `ui_items_record`, `ui_items_recording`, `ui_items_reset`: the hooks on or off (on from the first frame, as
!<   `figure_items`), the tables emptied.
!<
!< One table pair per program, as figure_items.cpp's (main thread only). The records are kept in arrays grown by
!< doubling and never shrunk (labels and names in one character pool, the ID stacks in one integer pool): no allocation
!< per item per frame once the tables have grown. The tree of the last frame (windows, items and the seeds of the ID
!< stack between them) is built on the first query of a frame, its nodes' children as linked lists in the order
!< figure_items.cpp appends them; the maps by ID are open-addressing hash tables.
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int16, int32, int64
use figure_render, only : render_frame, RENDER_DRAW
use figure_ui_context

implicit none
private
public :: ui_items_record, ui_items_recording, ui_items_reset, ui_items_frame_begin
public :: ui_item_find, ui_item_value, ui_items_list, ui_items_name, ui_items_name_last, ui_items_tooltip_last
public :: UI_ITEM_R_OTHER, UI_ITEM_R_WINDOW, UI_ITEM_R_ITEM, UI_ITEM_R_CHECKBOX, UI_ITEM_R_TREE_NODE, UI_ITEM_R_MENU
public :: UI_ITEM_R_MENU_ITEM, UI_ITEM_R_TAB, UI_ITEM_R_INPUT
public :: UI_ITEM_S_VISIBLE, UI_ITEM_S_CHECKABLE, UI_ITEM_S_CHECKED, UI_ITEM_S_OPENABLE, UI_ITEM_S_OPENED
public :: UI_ITEM_S_INPUTABLE, UI_ITEM_S_DISABLED, UI_ITEM_S_WINDOW
public :: UI_ITEMS_OK, UI_ITEMS_ERR_STATE, UI_ITEMS_ERR_ARGUMENT

! roles (figure_items::role_t)
integer(int32), parameter :: UI_ITEM_R_OTHER = 0_int32     !< R_OTHER.
integer(int32), parameter :: UI_ITEM_R_WINDOW = 1_int32    !< R_WINDOW.
integer(int32), parameter :: UI_ITEM_R_ITEM = 2_int32      !< R_ITEM.
integer(int32), parameter :: UI_ITEM_R_CHECKBOX = 3_int32  !< R_CHECKBOX.
integer(int32), parameter :: UI_ITEM_R_TREE_NODE = 4_int32 !< R_TREE_NODE.
integer(int32), parameter :: UI_ITEM_R_MENU = 5_int32      !< R_MENU.
integer(int32), parameter :: UI_ITEM_R_MENU_ITEM = 6_int32 !< R_MENU_ITEM.
integer(int32), parameter :: UI_ITEM_R_TAB = 7_int32       !< R_TAB.
integer(int32), parameter :: UI_ITEM_R_INPUT = 8_int32     !< R_INPUT.
! state bits (figure_items::state_t, figure_testing's ITEM_*)
integer(int32), parameter :: UI_ITEM_S_VISIBLE = 1_int32     !< S_VISIBLE.
integer(int32), parameter :: UI_ITEM_S_CHECKABLE = 2_int32   !< S_CHECKABLE.
integer(int32), parameter :: UI_ITEM_S_CHECKED = 4_int32     !< S_CHECKED.
integer(int32), parameter :: UI_ITEM_S_OPENABLE = 8_int32    !< S_OPENABLE.
integer(int32), parameter :: UI_ITEM_S_OPENED = 16_int32     !< S_OPENED.
integer(int32), parameter :: UI_ITEM_S_INPUTABLE = 32_int32  !< S_INPUTABLE.
integer(int32), parameter :: UI_ITEM_S_DISABLED = 64_int32   !< S_DISABLED.
integer(int32), parameter :: UI_ITEM_S_WINDOW = 128_int32    !< S_WINDOW.
! statuses (figure_native.h's FIG_OK, FIG_ERR_STATE, FIG_ERR_ARGUMENT)
integer(int32), parameter :: UI_ITEMS_OK = 0_int32           !< FIG_OK.
integer(int32), parameter :: UI_ITEMS_ERR_STATE = 1_int32    !< FIG_ERR_STATE.
integer(int32), parameter :: UI_ITEMS_ERR_ARGUMENT = 2_int32 !< FIG_ERR_ARGUMENT.


type :: item_record
   !< One item (or window) registered in a frame (figure_items.cpp's `record_t`).
   integer(int32) :: id = 0_int32        !< Its ID; a window's: the key it is found by (a popup's: its opener).
   integer(int32) :: parent = 0_int32    !< A window: the seed it hangs from (raw, aliased in the tree); 0 root.
   integer(int32) :: raw = 0_int32       !< A window: its own ID, the seed its items are hashed from.
   integer(int32) :: dl = 0_int32        !< The window whose draw list holds its text (`DrawList`).
   integer(int32) :: stack_at = 1_int32  !< Its window's ID stack when added: first entry in the pool.
   integer(int32) :: stack_n = 0_int32   !< ... entries.
   integer(int32) :: label_at = 1_int32  !< Its label (a window's full name): first character in the pool.
   integer(int32) :: label_n = 0_int32   !< ... characters.
   integer(int32) :: name_at = 1_int32   !< An accessible name (a window's shown name, a widget's own label): first.
   integer(int32) :: name_n = 0_int32    !< ... characters.
   integer(int32) :: status = 0_int32    !< ItemInfo's status (`UI_ISF_*`).
   integer(int32) :: role = UI_ITEM_R_OTHER !< Role.
   real(c_float)  :: rect(4) = 0.0_c_float !< Its rectangle [pixels].
   real(c_float)  :: clip(4) = 0.0_c_float !< Its window's clip rectangle [pixels].
   logical        :: info = .false.      !< ItemInfo seen (a label and a status).
   logical        :: visible = .false.   !< In its window's clip rectangle, the window shown.
   logical        :: disabled = .false.  !< Disabled.
   logical        :: tooltip = .false.   !< A tooltip, or a shortcut's tooltip.
   logical        :: window = .false.    !< A window.
endtype item_record

type :: glyph_record
   !< A glyph the frame drew (figure_items.cpp's `glyph_t`).
   integer(int32) :: dl = 0_int32       !< The window whose list holds it (0: background, -1: foreground).
   integer(int32) :: cp = 0_int32       !< Code point.
   real(c_float)  :: pen = 0.0_c_float  !< Pen position [pixels].
   real(c_float)  :: fin = 0.0_c_float  !< ... after its advance.
   real(c_float)  :: cy = 0.0_c_float   !< Centre's ordinate.
   real(c_float)  :: height = 0.0_c_float !< Line height.
   real(c_float)  :: space = 0.0_c_float  !< A space's advance.
   real(c_float)  :: box(4) = 0.0_c_float !< Its quad.
endtype glyph_record

type :: item_table
   !< The records of a frame (figure_items.cpp's `table_t`).
   integer(int32)                  :: n = 0_int32       !< Records.
   type(item_record), allocatable  :: rec(:)            !< ...
   integer(int32)                  :: rec_cap = 0_int32 !< `size(rec)` (0: not allocated yet).
   integer(int32)                  :: nids = 0_int32    !< ID stack entries.
   integer(int32), allocatable     :: ids(:)            !< ...
   integer(int32)                  :: ids_cap = 0_int32 !< `size(ids)` (0: not allocated yet).
   integer(int32)                  :: nchars = 0_int32  !< Characters.
   character(len=:), allocatable   :: chars             !< ...
   integer(int32)                  :: chars_cap = 0_int32 !< `len(chars)` (0: not allocated yet).
   integer(int32)                  :: ng = 0_int32      !< Glyphs.
   type(glyph_record), allocatable :: glyphs(:)         !< ...
endtype item_table

type :: id_map
   !< A map from 64-bit keys to positive integers (0: absent), open addressing, linear probing.
   integer(int32)              :: n = 0_int32   !< Entries.
   integer(int32)              :: cap = 0_int32 !< Slots (a power of two).
   integer(int64), allocatable :: keys(:)       !< (0:cap-1) Keys.
   integer(int32), allocatable :: vals(:)       !< (0:cap-1) Values (0: a free slot).
endtype id_map

type :: tree_node
   !< A node of the last frame's tree (figure_items.cpp's `node_t`).
   integer(int32) :: key = 0_int32      !< Its key.
   integer(int32) :: parent = 0_int32   !< Its parent's key (0: a root).
   integer(int32) :: seeds(2) = [0_int32, 0_int32] !< What its children's IDs are hashed from (itself; a popup window it opened).
   integer(int32) :: rec = 0_int32      !< Its record (0: a seed of the ID stack only).
   integer(int32) :: dups = 0_int32     !< More records with the same ID (an ID conflict).
   integer(int32) :: first = 0_int32    !< First child.
   integer(int32) :: last = 0_int32     !< Last child.
   integer(int32) :: next = 0_int32     !< Next sibling.
endtype tree_node

type :: str_buf
   !< A text grown by doubling.
   character(len=:), allocatable :: s           !< Characters.
   integer(int32)                :: n = 0_int32 !< In use.
endtype str_buf

type :: glyph_info
   !< A baked glyph by its texture coordinates (figure_items.cpp's `glyph_info_t`).
   integer(int32) :: cp = 0_int32                                      !< Code point.
   real(c_float)  :: x0 = 0.0_c_float, x1 = 0.0_c_float, y0 = 0.0_c_float !< Its box at the baked size.
   real(c_float)  :: advance = 0.0_c_float, size = 0.0_c_float, space = 0.0_c_float !< Advance, size, a space's.
   real(c_float)  :: u1 = 0.0_c_float, v1 = 0.0_c_float                !< Its lower-right texture coordinates.
   real(c_float)  :: u0 = 0.0_c_float, v0 = 0.0_c_float                !< Its upper-left ones (its key).
endtype glyph_info

! the tree of the last frame
! the glyphs of the atlas
! the last list asked for

interface
   module subroutine ui_items_record(ctx, on)
   !< Record the items from the next registration on (the hooks on), or stop (`figure_items::record`).
   type(ui_context), intent(inout) :: ctx !< Context.
   logical,          intent(in)    :: on  !< Record.
   endsubroutine ui_items_record

   module pure function ui_items_recording(ctx) result(yes)
   !< Items recorded (`figure_items::recording`).
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Recording.
   endfunction ui_items_recording

   module subroutine ui_items_reset(ctx)
   !< A new context: both tables emptied, recording as last asked (`figure_items::reset`).
   type(ui_context), intent(inout) :: ctx !< Context.
   endsubroutine ui_items_reset

   module subroutine ui_items_frame_begin(ctx, frame, owners)
   !< Before `ui_new_frame`, `frame` the draw data `ui_render` gave of the frame that ended (`owners` its lists'
   !< windows): that frame's items become the last frame's, its text read (`figure_items::frame_begin`).
   type(ui_context),   intent(inout) :: ctx       !< Context.
   type(render_frame), intent(in)    :: frame     !< The frame's draw data.
   integer(int32),     intent(in)    :: owners(:) !< Each list's window (0: background, -1: foreground).
   endsubroutine ui_items_frame_begin

   module subroutine ui_items_name(ctx, name)
   !< `fig_items_name`: the last item's accessible name, the visible part of `name`.
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: name !< Name.
   endsubroutine ui_items_name

   module subroutine ui_items_name_last(ctx, name)
   !< `figure_items::name_last`: the last item's accessible name (a widget that draws its label itself).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: name !< Name.
   endsubroutine ui_items_name_last

   module subroutine ui_items_tooltip_last(ctx)
   !< `figure_items::tooltip_last`: the last item has a tooltip.
   type(ui_context), intent(inout) :: ctx !< Context.
   endsubroutine ui_items_tooltip_last

   module function ui_item_find(ctx, path, must, found, rect, state, full, err) result(status)
   !< `fig_item_find`: the item a path names in the last frame. Found 1: its rectangle and the point to click
   !< (`rect`: xmin, ymin, xmax, ymax, cx, cy), its state bits with its role from bit 16, its full path. Not `must`:
   !< found 0 (no item) or 2 (several), the message in `err`, status OK; else the failure's status and message.
   type(ui_context),              intent(inout) :: ctx     !< Context.
   character(len=*),              intent(in)    :: path    !< Path.
   logical,                       intent(in)    :: must    !< No item is a failure.
   integer(int32),                intent(out)   :: found   !< 1 found, 2 several, 0 none.
   real(c_float),                 intent(out)   :: rect(6) !< Rectangle, the point to click.
   integer(int32),                intent(out)   :: state   !< State bits, the role from bit 16.
   character(len=:), allocatable, intent(out)   :: full    !< Its full path.
   character(len=:), allocatable, intent(out)   :: err     !< The message ('': none).
   integer(int32)                               :: status  !< Status.
   endfunction ui_item_find

   module function ui_item_value(ctx, path, text, equal, shown, err) result(status)
   !< `fig_item_value`: the text the item a path names shows in the last frame, its label taken out; `equal` when it is
   !< `text` (blanks collapsed).
   type(ui_context),              intent(inout) :: ctx    !< Context.
   character(len=*),              intent(in)    :: path   !< Path.
   character(len=*),              intent(in)    :: text   !< Expected text.
   logical,                       intent(out)   :: equal  !< Shown.
   character(len=:), allocatable, intent(out)   :: shown  !< The text shown.
   character(len=:), allocatable, intent(out)   :: err    !< The message ('': none).
   integer(int32)                               :: status !< Status.
   endfunction ui_item_value

   module subroutine ui_items_list(ctx, what, index, path, count)
   !< `fig_items_list`: the ID conflicts (`what` 1) or the unnamed items (2) of the last frame, listed at `index` 0 (the
   !< count only), read by index from 1.
   type(ui_context),              intent(inout) :: ctx   !< Context.
   integer(int32),                intent(in)    :: what  !< 1 conflicts, 2 unnamed.
   integer(int32),                intent(in)    :: index !< 0: list; from 1: one of them.
   character(len=:), allocatable, intent(out)   :: path  !< Its path.
   integer(int32),                intent(out)   :: count !< How many.
   endsubroutine ui_items_list
endinterface
endmodule figure_ui_items
