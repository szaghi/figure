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
use figure_cimgui_enums, only : ImGuiWindowFlags_ChildWindow, ImGuiWindowFlags_Popup, ImGuiWindowFlags_Tooltip, &
                                ImGuiWindowFlags_ChildMenu, ImGuiWindowFlags_Modal, ImGuiItemFlags_Disabled
use figure_render, only : render_frame, RENDER_DRAW
use figure_drawlist, only : draw_vert
use figure_ui_context
use figure_ui_hash, only : ui_hash_int, ui_hash_str, ui_hash_str_len
use figure_ui_idstack, only : ids_top
use figure_ui_nav, only : UI_ISF_HAS_SHORTCUT
use figure_ui_tabbar, only : ui_tab_bar_find_tab_by_id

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

integer(int64), parameter :: M32 = 4294967295_int64 !< The low 32 bits.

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

type(item_table), target, save :: tabs(2)          !< The tables.
integer(int32),   save :: ib = 1_int32             !< The one being built.
integer(int32),   save :: il = 2_int32             !< The last frame's.
logical,          save :: want_recording = .true.  !< Recording asked for (on from the first frame).
integer(int32),   save :: pending_id = 0_int32     !< ItemInfo before its ItemAdd (a tab): its ID.
integer(int32),   save :: pending_flags = 0_int32  !< ... its status.
type(str_buf),    save :: pending_label            !< ... its label.
! the tree of the last frame
logical,          save :: built = .false.          !< Built.
integer(int32),   save :: nn = 0_int32             !< Nodes.
type(tree_node), allocatable, save :: nodes(:)     !< ...
type(id_map),     save :: by_key                   !< Node by key.
type(id_map),     save :: alias                    !< A popup window's own ID -> the record of its key.
integer(int32),   save :: nwin = 0_int32           !< Windows' records.
integer(int32), allocatable, save :: wins(:)       !< ...
! the glyphs of the atlas
type(id_map),     save :: glyph_map                !< Glyph by texture coordinates.
integer(int32),   save :: ngi = 0_int32            !< Glyphs known.
type(glyph_info), allocatable, save :: ginfo(:)    !< ...
integer(int64),   save :: glyph_map_key = -1_int64 !< The atlas's state they were read from.
! the last list asked for
type(str_buf),    save :: listed                   !< Paths, one after the other.
integer(int32),   save :: nlisted = 0_int32        !< How many.
integer(int32), allocatable, save :: listed_at(:)  !< (0:nlisted) Their starts (the next's start ends one).

contains
   ! ---- recording ---------------------------------------------------------------------------------------------------

   subroutine ui_items_record(ctx, on)
   !< Record the items from the next registration on (the hooks on), or stop (`figure_items::record`).
   type(ui_context), intent(inout) :: ctx !< Context.
   logical,          intent(in)    :: on  !< Record.

   want_recording = on
   call set_hooks(ctx, on)
   endsubroutine ui_items_record

   pure function ui_items_recording(ctx) result(yes)
   !< Items recorded (`figure_items::recording`).
   type(ui_context), intent(in) :: ctx !< Context.
   logical                      :: yes !< Recording.

   yes = ctx%test_engine_hook_items
   endfunction ui_items_recording

   subroutine ui_items_reset(ctx)
   !< A new context: both tables emptied, recording as last asked (`figure_items::reset`).
   type(ui_context), intent(inout) :: ctx !< Context.

   call table_clear(tabs(1))
   call table_clear(tabs(2))
   built = .false.
   nn = 0_int32
   ngi = 0_int32
   call map_clear(glyph_map)
   glyph_map_key = -1_int64
   call set_hooks(ctx, want_recording)
   endsubroutine ui_items_reset

   subroutine ui_items_frame_begin(ctx, frame, owners)
   !< Before `ui_new_frame`, `frame` the draw data `ui_render` gave of the frame that ended (`owners` its lists'
   !< windows): that frame's items become the last frame's, its text read (`figure_items::frame_begin`).
   type(ui_context),   intent(inout) :: ctx       !< Context.
   type(render_frame), intent(in)    :: frame     !< The frame's draw data.
   integer(int32),     intent(in)    :: owners(:) !< Each list's window (0: background, -1: foreground).
   integer(int32)                    :: k         !< Swap.

   k = ib
   ib = il
   il = k
   call table_clear(tabs(ib))
   pending_id = 0_int32
   built = .false.
   if (ctx%test_engine_hook_items) call read_glyphs(ctx, frame, owners, tabs(il))
   endsubroutine ui_items_frame_begin

   subroutine set_hooks(ctx, on)
   !< The hooks set, and on or off.
   type(ui_context), intent(inout) :: ctx !< Context.
   logical,          intent(in)    :: on  !< On.

   ctx%item_add_hook => hook_item_add
   ctx%item_info_hook => hook_item_info
   ctx%test_engine_hook_items = on
   endsubroutine set_hooks

   ! ---- the hooks ---------------------------------------------------------------------------------------------------

   subroutine hook_item_add(ctx, id, bb, item_data)
   !< `ImGuiTestEngineHook_ItemAdd`: an item registered, or (its ID stack emptied, no item data) Begin's window.
   type(ui_context), intent(inout) :: ctx       !< Context.
   integer(int32),   intent(in)    :: id        !< The item's ID.
   real(c_float),    intent(in)    :: bb(4)     !< Its rectangle.
   logical,          intent(in)    :: item_data !< The last item's data given.
   type(item_record)               :: r         !< The record.
   integer(int32)                  :: w, i, o   !< Window, counter, opener's record.
   integer(int32)                  :: open_parent, last_item !< The popup's opener seed, the last item.

   w = ctx%current_window
   if (w <= 0_int32 .or. id == 0_int32) return
   associate(t => tabs(ib), win => ctx%windows(w))
   r%id = id
   r%rect = bb
   r%clip = win%clip_rect
   r%dl = win%dl_window
   r%visible = .not. win%hidden .and. win%hidden_frames_cannot_skip <= 0_int32 .and. overlaps(bb, win%clip_rect)
   if (win%ids%n == 0_int32 .and. id == win%id .and. .not. item_data) then ! Begin registers the window itself
      if (iand(win%flags, ImGuiWindowFlags_Tooltip) /= 0_int32) return
      r%window = .true.
      r%role = UI_ITEM_R_WINDOW
      r%raw = win%id
      r%visible = .not. win%hidden .and. win%hidden_frames_cannot_skip <= 0_int32
      call pool_add(t, win%name, r%label_at, r%label_n)
      call add_shown_name(t, win, r%name_at, r%name_n)
      if (iand(win%flags, ImGuiWindowFlags_Popup) /= 0_int32) then
         open_parent = 0_int32
         do i = ctx%n_begin_popups, 1_int32, -1_int32
            if (ctx%begin_popups(i)%window == w) then
               open_parent = ctx%begin_popups(i)%open_parent_id
               exit
            endif
         enddo
         last_item = ctx%last_item_id
         if (last_item /= 0_int32 .and. (win%popup_id == last_item .or. &
                                         win%popup_id == ui_hash_str('##ComboPopup', last_item))) then
            r%id = last_item ! a menu, an item's context menu, a combo's list: under the item that opened it
            o = find_building(last_item)
            if (o > 0_int32) then
               if (t%rec(o)%stack_n > 0_int32) then
                  r%parent = t%ids(t%rec(o)%stack_at + t%rec(o)%stack_n - 1_int32)
               else
                  r%parent = open_parent
               endif
            else
               r%parent = open_parent
            endif
         else
            r%id = win%popup_id ! BeginPopup(name), a modal: under the seed it was opened from
            r%parent = open_parent
         endif
      elseif (iand(win%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. win%parent > 0_int32) then
         if (ctx%windows(win%parent)%ids%n > 0_int32) r%parent = ids_top(ctx%windows(win%parent)%ids)
      endif
   else
      r%disabled = item_data .and. iand(ctx%last_item_flags, int(ImGuiItemFlags_Disabled, int32)) /= 0_int32
      r%tooltip = item_data .and. iand(ctx%last_item_status, UI_ISF_HAS_SHORTCUT) /= 0_int32
      call ids_add(t, win%ids%ids, win%ids%n, r%stack_at)
      r%stack_n = win%ids%n
   endif
   call rec_add(t, r)
   endassociate
   if (pending_id == id .and. .not. r%window) then
      pending_id = 0_int32
      call apply_info(ctx, tabs(ib)%n, pending_label%s(1:pending_label%n), pending_flags)
   endif
   endsubroutine hook_item_add

   subroutine hook_item_info(ctx, id, label, flags)
   !< `ImGuiTestEngineHook_ItemInfo`: an item's label and status.
   type(ui_context), intent(inout) :: ctx   !< Context.
   integer(int32),   intent(in)    :: id    !< The item's ID.
   character(len=*), intent(in)    :: label !< Its label.
   integer(int32),   intent(in)    :: flags !< Its status.
   integer(int32)                  :: i     !< Record.

   if (ctx%current_window <= 0_int32 .or. id == 0_int32) return
   associate(t => tabs(ib))
   if (t%n > 0_int32) then
      if (t%rec(t%n)%window .and. t%rec(t%n)%raw == id) then
         t%rec(t%n)%info = .true. ! the window registered just before: its name is kept
         return
      endif
   endif
   endassociate
   i = find_building(id)
   if (i <= 0_int32) then ! an item registered without ItemAdd: the last item; or one added next (a tab)
      if (ctx%last_item_id /= id) then
         pending_id = id
         pending_label%n = 0_int32
         call sb_add(pending_label, label)
         pending_flags = flags
         return
      endif
      call hook_item_add(ctx, id, ctx%last_item_rect, .true.)
      i = tabs(ib)%n
   endif
   call apply_info(ctx, i, label, flags)
   endsubroutine hook_item_info

   subroutine apply_info(ctx, i, label, flags)
   !< A record's label, status and role (figure_items.cpp's `apply_info`).
   type(ui_context), intent(inout) :: ctx     !< Context.
   integer(int32),   intent(in)    :: i       !< Record.
   character(len=*), intent(in)    :: label   !< Label.
   integer(int32),   intent(in)    :: flags   !< Status.
   integer(int32)                  :: w, fl   !< Window, its flags.
   integer(int32)                  :: at, n   !< Label in the pool.
   logical                         :: in_menu !< In a menu.
   logical                         :: tab     !< A tab of the current tab bar.

   w = ctx%current_window
   call pool_add(tabs(ib), label, at, n)
   associate(r => tabs(ib)%rec(i))
   r%label_at = at
   r%label_n = n
   r%status = flags
   r%info = .true.
   fl = ctx%windows(w)%flags
   in_menu = iand(fl, ImGuiWindowFlags_ChildMenu) /= 0_int32 .or. ctx%windows(w)%menu_bar_appending .or. &
             (iand(fl, ImGuiWindowFlags_Popup) /= 0_int32 .and. iand(fl, ImGuiWindowFlags_Modal) == 0_int32)
   tab = .false.
   if (ctx%current_tab_bar > 0_int32) tab = ui_tab_bar_find_tab_by_id(ctx%tab_bars(ctx%current_tab_bar), r%id) > 0_int32
   if (tab) then
      r%role = UI_ITEM_R_TAB
   elseif (iand(flags, UI_ISF_OPENABLE) /= 0_int32) then
      r%role = merge(UI_ITEM_R_MENU, UI_ITEM_R_TREE_NODE, in_menu)
   elseif (iand(flags, UI_ISF_CHECKABLE) /= 0_int32) then
      r%role = merge(UI_ITEM_R_MENU_ITEM, UI_ITEM_R_CHECKBOX, in_menu)
   elseif (iand(flags, UI_ISF_INPUTABLE) /= 0_int32) then
      r%role = UI_ITEM_R_INPUT
   else
      r%role = UI_ITEM_R_ITEM
   endif
   endassociate
   endsubroutine apply_info

   subroutine ui_items_name(ctx, name)
   !< `fig_items_name`: the last item's accessible name, the visible part of `name`.
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: name !< Name.

   call ui_items_name_last(ctx, name(1:visible_end(name)))
   endsubroutine ui_items_name

   subroutine ui_items_name_last(ctx, name)
   !< `figure_items::name_last`: the last item's accessible name (a widget that draws its label itself).
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: name !< Name.
   integer(int32)                  :: i, at, n !< Record, name in the pool.

   if (.not. ctx%test_engine_hook_items) return
   i = find_building(ctx%last_item_id)
   if (i <= 0_int32) return
   call pool_add(tabs(ib), name, at, n)
   tabs(ib)%rec(i)%name_at = at
   tabs(ib)%rec(i)%name_n = n
   endsubroutine ui_items_name_last

   subroutine ui_items_tooltip_last(ctx)
   !< `figure_items::tooltip_last`: the last item has a tooltip.
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: i   !< Record.

   if (.not. ctx%test_engine_hook_items) return
   i = find_building(ctx%last_item_id)
   if (i > 0_int32) tabs(ib)%rec(i)%tooltip = .true.
   endsubroutine ui_items_tooltip_last

   function find_building(id) result(i)
   !< The record of an item (not a window) among the last 256 of the table being built (0: none).
   integer(int32), intent(in) :: id !< ID.
   integer(int32)             :: i  !< Record.
   integer(int32)             :: k  !< Records looked at.

   i = tabs(ib)%n
   k = 0_int32
   do while (i >= 1_int32 .and. k < 256_int32)
      if (tabs(ib)%rec(i)%id == id .and. .not. tabs(ib)%rec(i)%window) return
      i = i - 1_int32
      k = k + 1_int32
   enddo
   i = 0_int32
   endfunction find_building

   subroutine add_shown_name(t, win, at, n)
   !< The name a window is shown by, added to the pool: a child window's own name (`<parent>/<name>_<8 hex digits>`),
   !< the visible part of the others (unless empty).
   type(item_table), intent(inout) :: t     !< Table.
   type(ui_window),  intent(in)    :: win   !< Window.
   integer(int32),   intent(out)   :: at, n !< Name in the pool.
   integer(int32)                  :: b, e, c, h !< Start, end, counter, `##`.

   b = 1_int32
   e = len(win%name, kind=int32)
   if (iand(win%flags, ImGuiWindowFlags_ChildWindow) /= 0_int32 .and. &
       iand(win%flags, ImGuiWindowFlags_Popup) == 0_int32) then
      do c = e, 1_int32, -1_int32
         if (win%name(c:c) == '/') then
            b = c + 1_int32
            exit
         endif
      enddo
      if (e - b + 1_int32 > 9_int32) then
         if (win%name(e - 8_int32:e - 8_int32) == '_') e = e - 9_int32
      endif
   else
      h = index(win%name, '##', kind=int32)
      if (h > 1_int32) e = h - 1_int32
   endif
   call pool_add(t, win%name(b:e), at, n)
   endsubroutine add_shown_name

   ! ---- the text of the last frame ----------------------------------------------------------------------------------

   subroutine build_glyph_map(ctx)
   !< The atlas's baked glyphs by their upper-left texture coordinates (read again when the atlas changed).
   type(ui_context), intent(in) :: ctx  !< Context.
   integer(int64)               :: key  !< The atlas's state.
   integer(int64)               :: uk   !< A glyph's key.
   integer(int32)               :: k, g !< Baked size, glyph.
   real(c_float)                :: space !< A space's advance.
   type(glyph_info)             :: gi   !< A glyph.

   if (.not. allocated(ctx%atlas%baked)) return
   key = ctx%atlas%tex_version * 31_int64 + int(ctx%atlas%tex_w, int64) * 7_int64 + int(ctx%atlas%tex_h, int64)
   do k = 1_int32, ctx%atlas%nbaked
      if (ctx%atlas%baked(k)%font == 0_int32) cycle
      key = ieor(ishft(key, 7), int(ctx%atlas%baked(k)%nglyph, int64) + int(k, int64) * 65536_int64)
   enddo
   if (key == glyph_map_key) return
   glyph_map_key = key
   call map_clear(glyph_map)
   ngi = 0_int32
   do k = 1_int32, ctx%atlas%nbaked
      associate(b => ctx%atlas%baked(k))
      if (b%font == 0_int32) cycle
      space = 0.25_c_float * b%size
      do g = 1_int32, b%nglyph
         if (b%g_cp(g) == 32_int32) space = b%g_adv(g)
      enddo
      do g = 1_int32, b%nglyph
         if (.not. b%g_visible(g) .or. b%g_box(3, g) <= b%g_box(1, g)) cycle
         uk = uv_key(b%g_uv(1, g), b%g_uv(2, g))
         if (uk < 0_int64) cycle ! not a texture coordinate in [0, 4): no vertex of a glyph has it
         gi = glyph_info(b%g_cp(g), b%g_box(1, g), b%g_box(3, g), b%g_box(2, g), b%g_adv(g), b%size, space, &
                         b%g_uv(3, g), b%g_uv(4, g), b%g_uv(1, g), b%g_uv(2, g))
         call ginfo_add(gi)
         call map_put(glyph_map, uk, ngi)
      enddo
      endassociate
   enddo
   endsubroutine build_glyph_map

   subroutine read_glyphs(ctx, frame, owners, t)
   !< The glyphs the frame drew, in each list's commands: two triangles (a quad's six indices) whose upper-left
   !< texture coordinates are a baked glyph's and lower-right ones match it, the quad's centre in the command's clip.
   !< Each command scanned by `scan_command` over plain arrays (the glyphs' room made first for all its quads), the
   !< last lookup remembered across commands and lists.
   type(ui_context),   intent(in)    :: ctx       !< Context.
   type(render_frame), intent(in)    :: frame     !< Draw data.
   integer(int32),     intent(in)    :: owners(:) !< Lists' windows.
   type(item_table),   intent(inout) :: t         !< Table.
   integer(int32)                    :: l, c, n, need !< List, command, its indices, glyphs' room needed.
   real(c_float)                     :: lu, lv    !< The last lookup's upper-left texture coordinates ...
   integer(int32)                    :: lgi       !< ... its glyph (0: none; -1: no lookup yet).

   call build_glyph_map(ctx)
   if (glyph_map%n == 0_int32 .or. frame%nlists <= 0_int32) return
   if (.not. allocated(t%glyphs)) allocate(t%glyphs(1024))
   lu = 0.0_c_float
   lv = 0.0_c_float
   lgi = -1_int32
   do l = 1_int32, frame%nlists
      do c = 1_int32, frame%lists(l)%ncmd
         if (frame%lists(l)%kind(c) /= RENDER_DRAW) cycle
         n = frame%lists(l)%count(c)
         if (n < 6_int32) cycle
         need = t%ng + n / 6_int32
         if (need > size(t%glyphs, kind=int32)) call glyphs_grow(t, need)
         call scan_command(n, frame%lists(l)%idx, frame%lists(l)%idx_offset(c), frame%lists(l)%vtx, &
                           frame%lists(l)%vtx_offset(c), frame%lists(l)%clip(:, c), owners(l), glyph_map%keys, &
                           glyph_map%vals, glyph_map%cap - 1_int32, ginfo, t%glyphs, t%ng, lu, lv, lgi)
      enddo
   enddo
   endsubroutine read_glyphs

   subroutine scan_command(n, idx, j0, vtx, vo, cl, own, keys, vals, mask, gin, gl, ng, lu, lv, lgi)
   !< One command's glyphs appended (`read_glyphs`): its n indices from idx(j0 + 1), its vertices from vtx(vo + 1);
   !< the glyph map's slots and the glyphs known as plain arrays, the room for every quad already made. The lookup
   !< depends on the upper-left coordinates' values only: the last one is remembered (lu, lv, lgi), a run of quads with
   !< the same coordinates (a line's segments, a marker's) looking the map up once. A quad passed (a glyph or not) is
   !< passed whole: no quad starts at its second triangle `(a, a + 2, a + 3)`, its second index not `a + 1`.
   integer(int32),     intent(in)    :: n          !< Indices.
   integer(int16),     intent(in)    :: idx(*)     !< The list's indices.
   integer(int32),     intent(in)    :: j0         !< The command's first index (0-based).
   type(draw_vert),    intent(in)    :: vtx(*)     !< The list's vertices.
   integer(int32),     intent(in)    :: vo         !< The command's vertex offset (0-based).
   real(c_float),      intent(in)    :: cl(4)      !< Its clip rectangle.
   integer(int32),     intent(in)    :: own        !< The list's window.
   integer(int32),     intent(in)    :: mask       !< The map's slots - 1.
   integer(int64),     intent(in)    :: keys(0:mask) !< The map's keys.
   integer(int32),     intent(in)    :: vals(0:mask) !< ... values.
   type(glyph_info),   intent(in)    :: gin(*)     !< The glyphs known.
   type(glyph_record), intent(inout) :: gl(*)      !< The table's glyphs.
   integer(int32),     intent(inout) :: ng         !< ... appended so far.
   real(c_float),      intent(inout) :: lu, lv     !< The last lookup's coordinates ...
   integer(int32),     intent(inout) :: lgi        !< ... its glyph (0: none; -1: no lookup yet).
   integer(int32)                    :: i, a, gi, v0, v2, sl !< Index, its vertex, glyph, vertices, slot.
   integer(int64)                    :: key, h     !< A glyph's key, its hash.
   real(c_float)                     :: s, cx, cy, pen !< Scale, centre, pen.
   integer(int32)                    :: m, mgi     !< ng and lgi in locals (no store and load a quad) ...
   real(c_float)                     :: mu, mv     !< ... lu and lv.
   real(c_float)                     :: c1, c2, c3, c4 !< The clip rectangle (not read again after each glyph's store).

   c1 = cl(1)
   c2 = cl(2)
   c3 = cl(3)
   c4 = cl(4)
   m = ng
   mgi = lgi
   mu = lu
   mv = lv
   i = 0_int32
   do while (i + 6_int32 <= n)
      a = iand(int(idx(j0 + i + 1_int32), int32), 65535_int32) ! unsigned 16-bit, as figure_items' (no call, no branch)
      quad: block
         if (iand(int(idx(j0 + i + 2_int32), int32), 65535_int32) /= a + 1_int32) exit quad
         if (iand(int(idx(j0 + i + 3_int32), int32), 65535_int32) /= a + 2_int32) exit quad
         if (iand(int(idx(j0 + i + 4_int32), int32), 65535_int32) /= a) exit quad
         if (iand(int(idx(j0 + i + 5_int32), int32), 65535_int32) /= a + 2_int32) exit quad
         if (iand(int(idx(j0 + i + 6_int32), int32), 65535_int32) /= a + 3_int32) exit quad
         v0 = vo + a + 1_int32
         v2 = v0 + 2_int32
         i = i + 6_int32 ! a quad: passed whole whatever follows
         if (mgi >= 0_int32 .and. vtx(v0)%u == mu .and. vtx(v0)%v == mv) then ! the last lookup's coordinates
            gi = mgi
         else ! map_get(glyph_map, uv_key(u, v)), the coordinates then compared exactly (uv_key and slot_of written
            gi = 0_int32 ! out: nvfortran inlines no call)
            if (vtx(v0)%u >= 0.0_c_float .and. vtx(v0)%u < 4.0_c_float .and. vtx(v0)%v >= 0.0_c_float .and. &
                vtx(v0)%v < 4.0_c_float) then
               key = ior(ishft(int(vtx(v0)%u * 16777216.0_c_float, int64), 27), &
                         int(vtx(v0)%v * 16777216.0_c_float, int64))
               h = ieor(key, ishft(key, -29))
               h = ieor(h, ishft(h, 17))
               h = ieor(h, ishft(h, -31))
               h = ieor(h, ishft(h, -13))
               sl = int(iand(h, int(mask, int64)), int32)
               do while (vals(sl) /= 0_int32)
                  if (keys(sl) == key) then
                     gi = vals(sl)
                     exit
                  endif
                  sl = iand(sl + 1_int32, mask)
               enddo
               if (gi > 0_int32) then
                  if (gin(gi)%u0 /= vtx(v0)%u .or. gin(gi)%v0 /= vtx(v0)%v) gi = 0_int32
               endif
            endif
            mu = vtx(v0)%u
            mv = vtx(v0)%v
            mgi = gi
         endif
         if (gi <= 0_int32) cycle
         if (gin(gi)%u1 /= vtx(v2)%u .or. gin(gi)%v1 /= vtx(v2)%v) cycle
         s = (vtx(v2)%x - vtx(v0)%x) / (gin(gi)%x1 - gin(gi)%x0)
         cx = 0.5_c_float * (vtx(v0)%x + vtx(v2)%x)
         cy = 0.5_c_float * (vtx(v0)%y + vtx(v2)%y)
         if (cx >= c1 .and. cx <= c3 .and. cy >= c2 .and. cy <= c4) then
            m = m + 1_int32
            pen = vtx(v0)%x - gin(gi)%x0 * s
            gl(m)%dl = own
            gl(m)%cp = gin(gi)%cp
            gl(m)%pen = pen
            gl(m)%fin = pen + gin(gi)%advance * s
            gl(m)%cy = (vtx(v0)%y - gin(gi)%y0 * s) + (0.5_c_float * gin(gi)%size) * s
            gl(m)%height = gin(gi)%size * s
            gl(m)%space = gin(gi)%space * s
            gl(m)%box(1) = vtx(v0)%x
            gl(m)%box(2) = vtx(v0)%y
            gl(m)%box(3) = vtx(v2)%x
            gl(m)%box(4) = vtx(v2)%y
         endif
         cycle
      endblock quad
      i = i + 3_int32
   enddo
   ng = m
   lgi = mgi
   lu = mu
   lv = mv
   endsubroutine scan_command

   pure function uv_key(u, v) result(key)
   !< Texture coordinates as one key: each scaled by 2**24 (exactly, a power of two) and truncated, 27 bits each; -1
   !< outside [0, 4) (NaN included). Coordinates of distinct texels (a texture under 2**24 pixels wide) have distinct
   !< keys; the lookup compares the coordinates themselves after (no `transfer`: nvfortran calls its runtime for it).
   real(c_float), intent(in) :: u, v !< Coordinates.
   integer(int64)            :: key  !< Key.

   key = -1_int64
   if (.not. (u >= 0.0_c_float .and. u < 4.0_c_float .and. v >= 0.0_c_float .and. v < 4.0_c_float)) return
   key = ior(ishft(int(u * 16777216.0_c_float, int64), 27), int(v * 16777216.0_c_float, int64))
   endfunction uv_key

   function shown_value(f_index) result(text)
   !< The text the last frame drew inside a record's rectangle, its label taken out (`figure_items::shown_value`):
   !< lines top to bottom (a glyph within half a line of the line's first), each left to right, a space where the gap
   !< is over half a space, blanks collapsed.
   integer(int32), intent(in)     :: f_index !< Record.
   character(len=:), allocatable  :: text    !< Text.
   integer(int32), allocatable    :: in(:)   !< The glyphs inside.
   integer(int32)                 :: k, m, j, first, l0, l1 !< Counters, a line's first glyph, line bounds.
   real(c_float)                  :: cx      !< A glyph's centre.
   type(str_buf)                  :: b       !< Text.
   character(len=:), allocatable  :: lab, t  !< Label, text.

   text = ''
   if (f_index < 1_int32 .or. f_index > tabs(il)%n) return
   associate(tl => tabs(il), r => tabs(il)%rec(f_index))
   allocate(in(max(1_int32, tl%ng)))
   m = 0_int32
   do k = 1_int32, tl%ng
      cx = 0.5_c_float * (tl%glyphs(k)%box(1) + tl%glyphs(k)%box(3))
      if (tl%glyphs(k)%dl == r%dl .and. cx >= r%rect(1) .and. cx <= r%rect(3) .and. &
          tl%glyphs(k)%cy >= r%rect(2) .and. tl%glyphs(k)%cy <= r%rect(4)) then
         m = m + 1_int32
         in(m) = k
      endif
   enddo
   if (m > 1_int32) call sort_glyphs(tl%glyphs, in, m, .true.)
   ! lines: split, each sorted by its pen
   l0 = 1_int32
   do while (l0 <= m)
      first = in(l0)
      l1 = l0
      do while (l1 + 1_int32 <= m)
         if (abs(tl%glyphs(in(l1 + 1_int32))%cy - tl%glyphs(first)%cy) > &
             0.5_c_float * tl%glyphs(in(l1 + 1_int32))%height) exit
         l1 = l1 + 1_int32
      enddo
      if (l1 > l0) call sort_glyphs(tl%glyphs, in(l0:l1), l1 - l0 + 1_int32, .false.)
      if (b%n > 0_int32) call sb_add(b, ' ')
      do j = l0, l1
         if (j > l0) then
            if (tl%glyphs(in(j))%pen - tl%glyphs(in(j - 1_int32))%fin > 0.5_c_float * tl%glyphs(in(j))%space) &
               call sb_add(b, ' ')
         endif
         call sb_add_utf8(b, tl%glyphs(in(j))%cp)
      enddo
      l0 = l1 + 1_int32
   enddo
   if (b%n > 0_int32) then
      t = normalized(b%s(1:b%n))
   else
      t = ''
   endif
   if (r%window) then
      lab = normalized(pool_str(tl, r%name_at, r%name_n))
   else
      lab = normalized(visible_part(pool_str(tl, r%label_at, r%label_n)))
   endif
   endassociate
   if (len(lab) > 0) then
      if (len(t) >= len(lab)) then
         if (t(len(t) - len(lab) + 1:) == lab) then
            text = normalized(t(1:len(t) - len(lab)))
            return
         endif
      endif
      if (len(t) >= len(lab)) then
         if (t(1:len(lab)) == lab) then
            text = normalized(t(len(lab) + 1:))
            return
         endif
      endif
   endif
   text = t
   endfunction shown_value

   subroutine sort_glyphs(g, idx, n, by_cy)
   !< Glyph indices sorted (stable insertion) by their centre's ordinate or by their pen.
   type(glyph_record), intent(in)    :: g(:)   !< Glyphs.
   integer(int32),     intent(inout) :: idx(:) !< Indices.
   integer(int32),     intent(in)    :: n      !< How many.
   logical,            intent(in)    :: by_cy  !< By the ordinate (else the pen).
   integer(int32)                    :: i, j, v !< Counters, value.

   do i = 2_int32, n
      v = idx(i)
      j = i - 1_int32
      do while (j >= 1_int32)
         if (by_cy) then
            if (.not. g(v)%cy < g(idx(j))%cy) exit
         else
            if (.not. g(v)%pen < g(idx(j))%pen) exit
         endif
         idx(j + 1_int32) = idx(j)
         j = j - 1_int32
      enddo
      idx(j + 1_int32) = v
   enddo
   endsubroutine sort_glyphs

   ! ---- the tree of the last frame ----------------------------------------------------------------------------------

   function unalias(s) result(k)
   !< A popup window's own ID as its key.
   integer(int32), intent(in) :: s !< Seed.
   integer(int32)             :: k !< Key.
   integer(int32)             :: v !< Stored.

   v = map_get(alias, id_key(s))
   if (v == 0_int32) then
      k = s
   else
      k = tabs(il)%rec(v)%id
   endif
   endfunction unalias

   function node_of(key) result(n)
   !< The node of a key (0: none).
   integer(int32), intent(in) :: key !< Key.
   integer(int32)             :: n   !< Node.

   n = map_get(by_key, id_key(key))
   endfunction node_of

   function add_node(key, parent, rec) result(i)
   !< A node added.
   integer(int32), intent(in) :: key, parent, rec !< Key, parent's key, record (0: none).
   integer(int32)             :: i                !< Its index.
   type(tree_node), allocatable :: grown(:)       !< Nodes grown.

   if (.not. allocated(nodes)) allocate(nodes(64))
   if (nn >= size(nodes, kind=int32)) then
      allocate(grown(2_int32 * size(nodes, kind=int32)))
      grown(1:nn) = nodes(1:nn)
      call move_alloc(grown, nodes)
   endif
   nn = nn + 1_int32
   i = nn
   nodes(i) = tree_node(key=key, parent=parent, seeds=[key, 0_int32], rec=rec)
   call map_put(by_key, id_key(key), i)
   endfunction add_node

   subroutine add_child(p, c)
   !< `c` appended to `p`'s children.
   integer(int32), intent(in) :: p, c !< Parent, child.

   if (nodes(p)%last == 0_int32) then
      nodes(p)%first = c
   else
      nodes(nodes(p)%last)%next = c
   endif
   nodes(p)%last = c
   endsubroutine add_child

   function item_parent(i) result(k)
   !< The seed an item hangs from: the top of its ID stack below itself (a menu pushes its own ID before its item).
   integer(int32), intent(in) :: i !< Record.
   integer(int32)             :: k !< Key (0: none).
   integer(int32)             :: j !< Entry.

   k = 0_int32
   associate(r => tabs(il)%rec(i))
   do j = r%stack_n, 1_int32, -1_int32
      if (tabs(il)%ids(r%stack_at + j - 1_int32) /= r%id) then
         k = unalias(tabs(il)%ids(r%stack_at + j - 1_int32))
         return
      endif
   enddo
   endassociate
   endfunction item_parent

   subroutine build_tree()
   !< The last frame's records as a tree (figure_items.cpp's `build_tree`).
   integer(int32) :: i, n, k, p, key, dummy !< Counters, nodes, keys.

   if (built) return
   built = .true.
   nn = 0_int32
   nwin = 0_int32
   call map_clear(by_key)
   call map_clear(alias)
   associate(t => tabs(il))
   do i = 1_int32, t%n
      if (t%rec(i)%window .and. t%rec(i)%raw /= t%rec(i)%id) call map_put(alias, id_key(t%rec(i)%raw), i)
   enddo
   do i = 1_int32, t%n
      if (t%rec(i)%window) cycle
      n = node_of(t%rec(i)%id)
      if (n == 0_int32) then
         dummy = add_node(t%rec(i)%id, item_parent(i), i)
      elseif (nodes(n)%rec > 0_int32) then
         if (any(t%rec(nodes(n)%rec)%rect /= t%rec(i)%rect)) nodes(n)%dups = nodes(n)%dups + 1_int32
      endif
   enddo
   do i = 1_int32, t%n
      if (.not. t%rec(i)%window) cycle
      n = node_of(t%rec(i)%id)
      if (n == 0_int32) then
         n = add_node(t%rec(i)%id, unalias(t%rec(i)%parent), i)
      elseif (nodes(n)%rec == 0_int32) then
         nodes(n)%rec = i
         nodes(n)%parent = unalias(t%rec(i)%parent)
      endif
      if (t%rec(i)%raw /= t%rec(i)%id) nodes(n)%seeds(2) = t%rec(i)%raw
      call int_push(wins, nwin, i)
   enddo
   do i = 1_int32, t%n
      if (t%rec(i)%window .or. t%rec(i)%stack_n == 0_int32) cycle
      associate(s => t%ids(t%rec(i)%stack_at:t%rec(i)%stack_at + t%rec(i)%stack_n - 1_int32))
      do k = 2_int32, t%rec(i)%stack_n
         key = unalias(s(k))
         if (key /= t%rec(i)%id .and. node_of(key) == 0_int32) dummy = add_node(key, unalias(s(k - 1_int32)), 0_int32)
      enddo
      if (node_of(unalias(s(1))) == 0_int32) dummy = add_node(unalias(s(1)), 0_int32, 0_int32) ! a window not registered
      endassociate
   enddo
   endassociate
   i = 1_int32
   do while (i <= nn) ! the nodes added in this loop too
      if (nodes(i)%parent /= 0_int32) then
         p = node_of(nodes(i)%parent)
         ! a seed no stack shows: a root of its own (its key as a copy: adding a node can reallocate the nodes)
         if (p == 0_int32) p = add_node((nodes(i)%parent), 0_int32, 0_int32)
         if (p /= i) call add_child(p, i)
      endif
      i = i + 1_int32
   enddo
   endsubroutine build_tree

   function anonymous(n) result(yes)
   !< A level a path may skip: a seed of the ID stack, or an item with no label (a tab bar, a table).
   integer(int32), intent(in) :: n   !< Node.
   logical                    :: yes !< Anonymous.

   yes = nodes(n)%rec == 0_int32
   if (yes) return
   associate(r => tabs(il)%rec(nodes(n)%rec))
   yes = .not. r%window .and. .not. r%info .and. r%name_n == 0_int32
   endassociate
   endfunction anonymous

   function matches_record(i, seg) result(yes)
   !< A record named by a path's segment.
   integer(int32),   intent(in) :: i   !< Record.
   character(len=*), intent(in) :: seg !< Segment.
   logical                      :: yes !< Named.
   character(len=:), allocatable :: l, nm, v, id !< Label, name, visible part, ID part.

   associate(r => tabs(il)%rec(i))
   l = pool_str(tabs(il), r%label_at, r%label_n)
   nm = pool_str(tabs(il), r%name_at, r%name_n)
   v = visible_part(l)
   id = id_part(l)
   if (r%window) then
      yes = same(seg, l) .or. same(seg, nm) .or. (len(v) > 0 .and. same(seg, v))
      if (yes) return
      if (len(id) > 0) then
         yes = same(seg, id)
         if (.not. yes .and. len(id) >= 3) yes = id(1:3) == '###' .and. same(seg, id(2:))
      endif
      return
   endif
   yes = .false.
   if (.not. r%info .and. len(nm) == 0) return
   yes = same(seg, l) .or. (len(nm) > 0 .and. same(seg, nm)) .or. (len(v) > 0 .and. same(seg, v))
   if (yes) return
   if (len(id) > 0 .and. len(seg) >= 2) yes = seg(1:2) == '##' .and. same(seg, id)
   endassociate
   endfunction matches_record

   function matches(n, seg) result(yes)
   !< A node's record named by a segment.
   integer(int32),   intent(in) :: n   !< Node.
   character(len=*), intent(in) :: seg !< Segment.
   logical                      :: yes !< Named.

   yes = .false.
   if (nodes(n)%rec > 0_int32) yes = matches_record(nodes(n)%rec, seg)
   endfunction matches

   recursive subroutine label_route(p, seg, out, nout, depth)
   !< The nodes a label reaches under `p`: its children, and the children of its anonymous ones.
   integer(int32),              intent(in)    :: p     !< Node.
   character(len=*),            intent(in)    :: seg   !< Segment.
   integer(int32), allocatable, intent(inout) :: out(:) !< Nodes.
   integer(int32),              intent(inout) :: nout  !< How many.
   integer(int32),              intent(in)    :: depth !< Depth.
   integer(int32)                             :: c     !< Child.

   if (depth > 32_int32) return
   c = nodes(p)%first
   do while (c > 0_int32)
      if (matches(c, seg)) call int_push(out, nout, c)
      if (anonymous(c)) call label_route(c, seg, out, nout, depth + 1_int32)
      c = nodes(c)%next
   enddo
   endsubroutine label_route

   function hash_segment(seg, seed) result(h)
   !< A segment's ID under a seed: `$$n` an integer's (`PushID(n)`), else the label's.
   character(len=*), intent(in) :: seg  !< Segment.
   integer(int32),   intent(in) :: seed !< Seed.
   integer(int32)               :: h    !< ID.
   integer(int32)               :: v    !< Integer.

   if (len(seg) > 2) then
      if (seg(1:2) == '$$') then
         if (parse_long(seg(3:), v)) then
            h = ui_hash_int(v, seed)
            return
         endif
      endif
   endif
   h = ui_hash_str_len(seg, seed)
   endfunction hash_segment

   function parse_long(s, v) result(ok)
   !< `strtol(s, &end, 10)` consuming all of `s` (blanks before, a sign, digits), its value as an `int`.
   character(len=*), intent(in)  :: s  !< Text.
   integer(int32),   intent(out) :: v  !< Value (its low 32 bits).
   logical                       :: ok !< All of `s` read.
   integer(int32)                :: i, nd !< Position, digits.
   integer(int64)                :: a    !< Accumulator.
   logical                       :: neg  !< Negative.

   v = 0_int32
   ok = .false.
   i = 1_int32
   do while (i <= len(s))
      if (index(' ' // achar(9) // achar(10) // achar(11) // achar(12) // achar(13), s(i:i)) == 0) exit
      i = i + 1_int32
   enddo
   neg = .false.
   if (i <= len(s)) then
      if (s(i:i) == '+' .or. s(i:i) == '-') then
         neg = s(i:i) == '-'
         i = i + 1_int32
      endif
   endif
   a = 0_int64
   nd = 0_int32
   do while (i <= len(s))
      if (s(i:i) < '0' .or. s(i:i) > '9') exit
      if (a < 922337203685477580_int64) a = a * 10_int64 + int(iachar(s(i:i)) - 48, int64)
      nd = nd + 1_int32
      i = i + 1_int32
   enddo
   if (nd == 0_int32 .or. i <= len(s)) return
   if (neg) a = -a
   ok = .true.
   v = int(iand(a, M32) - merge(4294967296_int64, 0_int64, iand(a, M32) > 2147483647_int64), int32)
   endfunction parse_long

   subroutine step(frontier, nf, seg, out, nout)
   !< The nodes a segment reaches from a frontier (sorted, unique).
   integer(int32),              intent(in)    :: frontier(:) !< Frontier.
   integer(int32),              intent(in)    :: nf          !< Its size.
   character(len=*),            intent(in)    :: seg         !< Segment.
   integer(int32), allocatable, intent(inout) :: out(:)      !< Nodes.
   integer(int32),              intent(out)   :: nout        !< How many.
   integer(int32)                             :: k, p, c, j, h !< Counters, node, child, seed, hit.

   nout = 0_int32
   do k = 1_int32, nf
      p = frontier(k)
      if (seg == '*' .and. len(seg) == 1) then
         c = nodes(p)%first
         do while (c > 0_int32)
            call int_push(out, nout, c)
            c = nodes(c)%next
         enddo
         cycle
      endif
      call label_route(p, seg, out, nout, 0_int32)
      do j = 1_int32, 2_int32
         if (nodes(p)%seeds(j) == 0_int32) cycle
         h = node_of(unalias(hash_segment(seg, nodes(p)%seeds(j))))
         if (h > 0_int32) call int_push(out, nout, h)
      enddo
   enddo
   call sort_unique(out, nout)
   endsubroutine step

   function path_of(n0) result(p)
   !< A node's path, as the messages write it: `//Window/label/...`, `*` for a seed with no label.
   integer(int32), intent(in)    :: n0 !< Node.
   character(len=:), allocatable :: p  !< Path.
   type(str_buf)                 :: segs(64) !< Segments, the node's first.
   integer(int32)                :: ns, n, k !< Segments, node, counter.
   logical                       :: absolute !< From a root window.
   type(str_buf)                 :: b        !< Path.

   ns = 0_int32
   absolute = .false.
   n = n0
   k = 0_int32
   do while (n > 0_int32 .and. k < 64_int32)
      ns = ns + 1_int32
      segs(ns)%n = 0_int32
      if (nodes(n)%rec > 0_int32) then
         associate(r => tabs(il)%rec(nodes(n)%rec), t => tabs(il))
         if (r%window .and. nodes(n)%parent == 0_int32) then
            call sb_add_escaped(segs(ns), pool_str(t, r%label_at, r%label_n))
            absolute = .true.
            exit
         endif
         if (r%window) then
            if (r%name_n == 0_int32) then
               call sb_add_escaped(segs(ns), pool_str(t, r%label_at, r%label_n))
            else
               call sb_add_escaped(segs(ns), pool_str(t, r%name_at, r%name_n))
            endif
         elseif (r%info) then
            call sb_add_escaped(segs(ns), pool_str(t, r%label_at, r%label_n))
         elseif (r%name_n == 0_int32) then
            call sb_add(segs(ns), '*')
         else
            call sb_add_escaped(segs(ns), pool_str(t, r%name_at, r%name_n))
         endif
         endassociate
      else
         call sb_add(segs(ns), '*')
      endif
      if (nodes(n)%parent == 0_int32) exit
      n = node_of(nodes(n)%parent)
      k = k + 1_int32
   enddo
   if (absolute) call sb_add(b, '//')
   do k = ns, 1_int32, -1_int32
      if (segs(k)%n > 0_int32) call sb_add(b, segs(k)%s(1:segs(k)%n))
      if (k > 1_int32) call sb_add(b, '/')
   enddo
   p = sb_str(b)
   endfunction path_of

   pure function distance(a, b) result(d)
   !< The edit distance (Levenshtein) of two texts, byte by byte.
   character(len=*), intent(in) :: a, b !< Texts.
   integer(int32)               :: d    !< Distance.
   integer(int32)               :: dd(0:len(b)) !< Row.
   integer(int32)               :: i, j, prev, cur !< Counters, cells.

   do j = 0_int32, len(b, kind=int32)
      dd(j) = j
   enddo
   do i = 1_int32, len(a, kind=int32)
      prev = dd(0)
      dd(0) = i
      do j = 1_int32, len(b, kind=int32)
         cur = dd(j)
         dd(j) = min(dd(j) + 1_int32, dd(j - 1_int32) + 1_int32, prev + merge(0_int32, 1_int32, a(i:i) == b(j:j)))
         prev = cur
      enddo
   enddo
   d = dd(len(b))
   endfunction distance

   function nearest(seg, cand, nc) result(best)
   !< The labelled node nearest to `seg` among the candidates (all nodes when none; 0: none).
   character(len=*), intent(in) :: seg     !< Segment.
   integer(int32),   intent(in) :: cand(:) !< Candidates.
   integer(int32),   intent(in) :: nc      !< How many.
   integer(int32)               :: best    !< Node.
   integer(int32)               :: k, best_d !< Counter, best distance.

   best = 0_int32
   best_d = huge(1_int32)
   if (nc == 0_int32) then
      do k = 1_int32, nn
         call consider(k)
      enddo
   else
      do k = 1_int32, nc
         call consider(cand(k))
      enddo
   endif
   contains
      subroutine consider(c)
      !< A candidate.
      integer(int32), intent(in)    :: c       !< Node.
      character(len=:), allocatable :: l, nm, v !< Label, name, visible part.
      integer(int32)                :: d       !< Distance.

      if (nodes(c)%rec == 0_int32) return
      associate(r => tabs(il)%rec(nodes(c)%rec))
      if (.not. r%info .and. .not. r%window .and. r%name_n == 0_int32) return
      l = pool_str(tabs(il), r%label_at, r%label_n)
      nm = pool_str(tabs(il), r%name_at, r%name_n)
      endassociate
      v = visible_part(l)
      d = distance(seg, l)
      if (len(v) > 0) d = min(d, distance(seg, v))
      if (len(nm) > 0) d = min(d, distance(seg, nm))
      if (d < best_d) then
         best_d = d
         best = c
      endif
      endsubroutine consider
   endfunction nearest

   recursive subroutine reachable(p, out, nout, depth)
   !< The nodes under `p` a path may reach next: its children, and those of its anonymous ones.
   integer(int32),              intent(in)    :: p      !< Node.
   integer(int32), allocatable, intent(inout) :: out(:) !< Nodes.
   integer(int32),              intent(inout) :: nout   !< How many.
   integer(int32),              intent(in)    :: depth  !< Depth.
   integer(int32)                             :: c      !< Child.

   if (depth > 32_int32) return
   c = nodes(p)%first
   do while (c > 0_int32)
      call int_push(out, nout, c)
      if (anonymous(c)) call reachable(c, out, nout, depth + 1_int32)
      c = nodes(c)%next
   enddo
   endsubroutine reachable

   function has_name(i) result(yes)
   !< A record's visible name (its own, or its label's visible part) holds a character other than blanks and icons.
   integer(int32), intent(in)    :: i   !< Record.
   logical                       :: yes !< Named.
   character(len=:), allocatable :: n   !< Name.
   integer(int32)                :: p, cp, extra, k, c !< Position, code point, continuation bytes, counter, byte.

   associate(r => tabs(il)%rec(i))
   n = pool_str(tabs(il), r%name_at, r%name_n)
   if (len(n) == 0) n = visible_part(pool_str(tabs(il), r%label_at, r%label_n))
   endassociate
   yes = .false.
   p = 1_int32
   do while (p <= len(n))
      cp = iachar(n(p:p))
      extra = 0_int32
      if (cp >= 240_int32) then
         cp = iand(cp, 7_int32)
         extra = 3_int32
      elseif (cp >= 224_int32) then
         cp = iand(cp, 15_int32)
         extra = 2_int32
      elseif (cp >= 192_int32) then
         cp = iand(cp, 31_int32)
         extra = 1_int32
      endif
      p = p + 1_int32
      do k = 1_int32, extra
         if (p > len(n)) exit
         c = iachar(n(p:p))
         if (c == 0_int32) exit
         cp = ior(ishft(cp, 6), iand(c, 63_int32))
         p = p + 1_int32
      enddo
      if (cp /= 32_int32 .and. cp /= 9_int32 .and. .not. ((cp >= 57344_int32 .and. cp <= 63743_int32) .or. &
                                                         cp >= 983040_int32)) then
         yes = .true.
         return
      endif
   enddo
   endfunction has_name

   ! ---- queries -----------------------------------------------------------------------------------------------------

   function find(path, rect, cxy, state, role, full, index, err, missing, several) result(status)
   !< The one item `path` names in the last frame (`figure_items::find`).
   character(len=*),              intent(in)  :: path     !< Path.
   real(c_float),                 intent(out) :: rect(4)  !< Its rectangle.
   real(c_float),                 intent(out) :: cxy(2)   !< Where to click.
   integer(int32),                intent(out) :: state    !< State bits.
   integer(int32),                intent(out) :: role     !< Role.
   character(len=:), allocatable, intent(out) :: full     !< Its full path.
   integer(int32),                intent(out) :: index    !< Its record.
   character(len=:), allocatable, intent(out) :: err      !< The message (a failure).
   logical,                       intent(out) :: missing  !< No item matched.
   logical,                       intent(out) :: several  !< Several items matched.
   integer(int32)                             :: status   !< Status.
   type(str_buf)                              :: segs(64) !< Segments.
   integer(int32)                             :: ns       !< How many.
   logical                                    :: absolute !< From a root window.
   integer(int32), allocatable                :: front(:), next(:), before(:), cand(:), items(:) !< Node lists.
   integer(int32)                             :: nf, nx, nb, nc, ni, k, n, failed, near !< Sizes, counters.
   real(c_float)                              :: v(4)     !< The visible rectangle.
   type(str_buf)                              :: b        !< Message.

   rect = 0.0_c_float
   cxy = 0.0_c_float
   state = 0_int32
   role = UI_ITEM_R_OTHER
   full = ''
   index = 0_int32
   err = ''
   missing = .false.
   several = .false.
   if (.not. split(path, segs, ns, absolute)) then
      err = "'" // path // "' is not a path: an empty segment ('Window/Label', '//Window/Label', '##id', '*')"
      status = UI_ITEMS_ERR_ARGUMENT
      return
   endif
   call build_tree()
   allocate(front(16), next(16), before(16), cand(16), items(16))
   nf = 0_int32
   do k = 1_int32, nwin
      n = node_of(tabs(il)%rec(wins(k))%id)
      if (n > 0_int32) then
         if (matches_record(wins(k), segs(1)%s(1:segs(1)%n))) call int_push(front, nf, n)
      endif
   enddo
   if (nf == 0_int32 .and. .not. absolute) then
      do n = 1_int32, nn
         if (matches(n, segs(1)%s(1:segs(1)%n))) call int_push(front, nf, n)
      enddo
   endif
   call sort_unique(front, nf)
   k = 2_int32
   nb = 0_int32
   if (nf > 0_int32) then
      do while (k <= ns)
         call step(front, nf, segs(k)%s(1:segs(k)%n), next, nx)
         if (nx == 0_int32) then
            before = front
            nb = nf
            exit
         endif
         front = next
         nf = nx
         k = k + 1_int32
      enddo
   endif
   if (nf == 0_int32 .or. k <= ns) then
      missing = .true.
      nc = 0_int32
      do n = 1_int32, nb
         call reachable(before(n), cand, nc, 0_int32)
      enddo
      if (nf == 0_int32) then
         failed = 1_int32
      else
         failed = k
      endif
      near = nearest(segs(failed)%s(1:segs(failed)%n), cand, nc)
      call sb_add(b, "no item '" // path // "' in the last frame: ")
      if (failed == 1_int32) then
         if (absolute) then
            call sb_add(b, "no window '" // segs(1)%s(1:segs(1)%n) // "'")
         else
            call sb_add(b, "no window or item '" // segs(1)%s(1:segs(1)%n) // "'")
         endif
      else
         call sb_add(b, "nothing named '" // segs(failed)%s(1:segs(failed)%n) // "' in '" // path_of(before(1)) // "'")
      endif
      if (near > 0_int32) then
         call sb_add(b, "; nearest: '" // path_of(near) // "'")
      else
         call sb_add(b, '; no item was recorded')
      endif
      err = sb_str(b)
      status = UI_ITEMS_ERR_ARGUMENT
      return
   endif
   ni = 0_int32
   do k = 1_int32, nf
      if (nodes(front(k))%rec > 0_int32) call int_push(items, ni, front(k))
   enddo
   if (ni == 0_int32) then
      missing = .true.
      err = "no item '" // path // "' in the last frame: '" // path_of(front(1)) // &
            "' is a level of ids with no item of its own"
      status = UI_ITEMS_ERR_ARGUMENT
      return
   endif
   if (ni > 1_int32) then
      several = .true.
      call sb_add(b, "'" // path // "' names " // itoa(ni) // ' items:')
      do k = 1_int32, min(ni, 4_int32)
         call sb_add(b, " '" // path_of(items(k)) // "'")
      enddo
      if (ni > 4_int32) call sb_add(b, ' ...')
      call sb_add(b, ' (a longer path tells them apart)')
      err = sb_str(b)
      status = UI_ITEMS_ERR_ARGUMENT
      return
   endif
   n = items(1)
   if (nodes(n)%dups > 0_int32) then
      several = .true.
      err = "'" // path // "' names " // itoa(nodes(n)%dups + 1_int32) // &
            " items with the same id (an id conflict, test_id_conflicts): '" // path_of(n) // "'"
      status = UI_ITEMS_ERR_ARGUMENT
      return
   endif
   associate(r => tabs(il)%rec(nodes(n)%rec))
   rect = r%rect
   v = r%rect
   if (.not. r%window) then ! ImRect::ClipWith
      v(1) = merge(v(1), r%clip(1), v(1) >= r%clip(1))
      v(2) = merge(v(2), r%clip(2), v(2) >= r%clip(2))
      v(3) = merge(v(3), r%clip(3), v(3) < r%clip(3))
      v(4) = merge(v(4), r%clip(4), v(4) < r%clip(4))
   endif
   cxy(1) = 0.5_c_float * (v(1) + v(3))
   cxy(2) = 0.5_c_float * (v(2) + v(4))
   if (r%role == UI_ITEM_R_TREE_NODE .and. iand(r%status, UI_ISF_OPENABLE) /= 0_int32) then ! its arrow
      if (v(1) + 0.5_c_float * (v(4) - v(2)) < cxy(1)) cxy(1) = v(1) + 0.5_c_float * (v(4) - v(2))
   endif
   state = 0_int32
   if (r%visible) state = ior(state, UI_ITEM_S_VISIBLE)
   if (iand(r%status, UI_ISF_CHECKABLE) /= 0_int32) state = ior(state, UI_ITEM_S_CHECKABLE)
   if (iand(r%status, UI_ISF_CHECKED) /= 0_int32) state = ior(state, UI_ITEM_S_CHECKED)
   if (iand(r%status, UI_ISF_OPENABLE) /= 0_int32) state = ior(state, UI_ITEM_S_OPENABLE)
   if (iand(r%status, UI_ISF_OPENED) /= 0_int32) state = ior(state, UI_ITEM_S_OPENED)
   if (iand(r%status, UI_ISF_INPUTABLE) /= 0_int32) state = ior(state, UI_ITEM_S_INPUTABLE)
   if (r%disabled) state = ior(state, UI_ITEM_S_DISABLED)
   if (r%window) state = ior(state, UI_ITEM_S_WINDOW)
   role = r%role
   endassociate
   full = path_of(n)
   index = nodes(n)%rec
   status = UI_ITEMS_OK
   endfunction find

   function ui_item_find(ctx, path, must, found, rect, state, full, err) result(status)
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
   integer(int32)                               :: role, idx !< Role, record.
   logical                                      :: missing, several !< Outcomes.

   found = 0_int32
   state = 0_int32
   rect = 0.0_c_float
   if (.not. ui_items_recording(ctx)) call ui_items_record(ctx, .true.)
   status = find(path, rect(1:4), rect(5:6), state, role, full, idx, err, missing, several)
   if (status /= UI_ITEMS_OK) then
      full = ''
      rect = 0.0_c_float
      state = 0_int32
      if (several .and. .not. must) then
         found = 2_int32
         status = UI_ITEMS_OK
      elseif (missing .and. .not. must) then
         status = UI_ITEMS_OK
      endif
      return
   endif
   found = 1_int32
   state = ior(state, ishft(role, 16))
   err = ''
   endfunction ui_item_find

   function ui_item_value(ctx, path, text, equal, shown, err) result(status)
   !< `fig_item_value`: the text the item a path names shows in the last frame, its label taken out; `equal` when it is
   !< `text` (blanks collapsed).
   type(ui_context),              intent(inout) :: ctx    !< Context.
   character(len=*),              intent(in)    :: path   !< Path.
   character(len=*),              intent(in)    :: text   !< Expected text.
   logical,                       intent(out)   :: equal  !< Shown.
   character(len=:), allocatable, intent(out)   :: shown  !< The text shown.
   character(len=:), allocatable, intent(out)   :: err    !< The message ('': none).
   integer(int32)                               :: status !< Status.
   real(c_float)                                :: rect(4), cxy(2) !< Rectangle, point.
   integer(int32)                               :: state, role, idx !< State, role, record.
   character(len=:), allocatable                :: full   !< Full path.
   logical                                      :: missing, several !< Outcomes.

   equal = .false.
   shown = ''
   if (.not. ui_items_recording(ctx)) call ui_items_record(ctx, .true.)
   status = find(path, rect, cxy, state, role, full, idx, err, missing, several)
   if (status /= UI_ITEMS_OK) then
      err = 'test_item_value: ' // err
      return
   endif
   shown = shown_value(idx)
   equal = same(shown, normalized(text))
   endfunction ui_item_value

   subroutine ui_items_list(ctx, what, index, path, count)
   !< `fig_items_list`: the ID conflicts (`what` 1) or the unnamed items (2) of the last frame, listed at `index` 0 (the
   !< count only), read by index from 1.
   type(ui_context),              intent(inout) :: ctx   !< Context.
   integer(int32),                intent(in)    :: what  !< 1 conflicts, 2 unnamed.
   integer(int32),                intent(in)    :: index !< 0: list; from 1: one of them.
   character(len=:), allocatable, intent(out)   :: path  !< Its path.
   integer(int32),                intent(out)   :: count !< How many.
   integer(int32)                               :: n     !< Node.

   path = ''
   if (index <= 0_int32) then
      if (.not. ui_items_recording(ctx)) call ui_items_record(ctx, .true.)
      listed%n = 0_int32
      nlisted = 0_int32
      if (.not. allocated(listed_at)) allocate(listed_at(0:63))
      listed_at(0) = 1_int32
      call build_tree()
      do n = 1_int32, nn
         if (what == 1_int32) then
            if (nodes(n)%dups <= 0_int32) cycle
         else
            if (nodes(n)%rec == 0_int32) cycle
            associate(r => tabs(il)%rec(nodes(n)%rec))
            if (r%window .or. .not. r%info .or. r%tooltip) cycle
            endassociate
            if (has_name(nodes(n)%rec)) cycle
         endif
         call sb_add(listed, path_of(n))
         call listed_push(listed%n + 1_int32)
      enddo
   endif
   count = nlisted
   if (index >= 1_int32 .and. index <= nlisted) path = listed%s(listed_at(index - 1_int32):listed_at(index) - 1_int32)
   endsubroutine ui_items_list

   subroutine listed_push(at)
   !< One more path listed, the next starting at `at`.
   integer(int32), intent(in) :: at !< Next start.
   integer(int32), allocatable :: grown(:) !< Grown.

   if (nlisted + 1_int32 > ubound(listed_at, 1)) then
      allocate(grown(0:2_int32 * ubound(listed_at, 1) + 1_int32))
      grown(0:nlisted) = listed_at(0:nlisted)
      call move_alloc(grown, listed_at)
   endif
   nlisted = nlisted + 1_int32
   listed_at(nlisted) = at
   endsubroutine listed_push

   ! ---- paths and texts ---------------------------------------------------------------------------------------------

   function split(path, segs, ns, absolute) result(ok)
   !< A path's segments (`\/` a slash inside one), `absolute` for a leading `//`; false for an empty one.
   character(len=*), intent(in)    :: path     !< Path.
   type(str_buf),    intent(inout) :: segs(:)  !< Segments.
   integer(int32),   intent(out)   :: ns       !< How many.
   logical,          intent(out)   :: absolute !< From a root window.
   logical                         :: ok       !< Well formed.
   integer(int32)                  :: i        !< Position.

   ok = .false.
   ns = 1_int32
   segs(1)%n = 0_int32
   absolute = .false.
   if (len(path) >= 2) absolute = path(1:2) == '//'
   i = merge(3_int32, 1_int32, absolute)
   do while (i <= len(path))
      if (path(i:i) == '\' .and. i + 1 <= len(path)) then
         if (path(i + 1:i + 1) == '/') then
            call sb_add(segs(ns), '/')
            i = i + 2_int32
            cycle
         endif
      endif
      if (path(i:i) == '/') then
         if (segs(ns)%n == 0_int32) return
         if (ns >= size(segs, kind=int32)) return
         ns = ns + 1_int32
         segs(ns)%n = 0_int32
      else
         call sb_add(segs(ns), path(i:i))
      endif
      i = i + 1_int32
   enddo
   ok = segs(ns)%n > 0_int32
   endfunction split

   pure function visible_end(l) result(e)
   !< The end of a label's shown part: before its first `##`.
   character(len=*), intent(in) :: l !< Label.
   integer(int32)               :: e !< End.

   e = index(l, '##', kind=int32) - 1_int32
   if (e < 0_int32) e = len(l, kind=int32)
   endfunction visible_end

   pure function visible_part(l) result(v)
   !< A label's shown part: up to its first `##`.
   character(len=*), intent(in)  :: l !< Label.
   character(len=:), allocatable :: v !< Part.

   v = l(1:visible_end(l))
   endfunction visible_part

   pure function id_part(l) result(v)
   !< A label's ID part: from its first `##` (`##id`, `###id`); empty without one.
   character(len=*), intent(in)  :: l !< Label.
   character(len=:), allocatable :: v !< Part.
   integer(int32)                :: p !< `##`.

   p = index(l, '##', kind=int32)
   if (p == 0_int32) then
      v = ''
   else
      v = l(p:)
   endif
   endfunction id_part

   pure function normalized(s) result(o)
   !< Blanks (space, tab, new line, return) collapsed to one space, none at the ends.
   character(len=*), intent(in)  :: s !< Text.
   character(len=:), allocatable :: o !< Text.
   character(len=len(s))         :: b !< Work.
   integer(int32)                :: i, n !< Counters.
   logical                       :: blank !< A blank pending.

   n = 0_int32
   blank = .false.
   do i = 1_int32, len(s, kind=int32)
      if (s(i:i) == ' ' .or. s(i:i) == achar(9) .or. s(i:i) == achar(10) .or. s(i:i) == achar(13)) then
         blank = n > 0_int32
         cycle
      endif
      if (blank) then
         n = n + 1_int32
         b(n:n) = ' '
      endif
      blank = .false.
      n = n + 1_int32
      b(n:n) = s(i:i)
   enddo
   o = b(1:n)
   endfunction normalized

   pure function same(a, b) result(yes)
   !< Two texts equal, their lengths too (no blank padding).
   character(len=*), intent(in) :: a, b !< Texts.
   logical                      :: yes  !< Equal.

   yes = len(a) == len(b)
   if (yes) yes = a == b
   endfunction same

   pure function itoa(i) result(s)
   !< An integer as text.
   integer(int32), intent(in)    :: i !< Integer.
   character(len=:), allocatable :: s !< Text.
   character(len=12)             :: b !< Work.

   write(b, '(I0)') i
   s = trim(b)
   endfunction itoa

   function pool_str(t, at, n) result(s)
   !< A text of a table's pool.
   type(item_table), intent(in)  :: t     !< Table.
   integer(int32),   intent(in)  :: at, n !< Start, length.
   character(len=:), allocatable :: s     !< Text.

   if (n <= 0_int32) then
      s = ''
   else
      s = t%chars(at:at + n - 1_int32)
   endif
   endfunction pool_str

   ! ---- storage -----------------------------------------------------------------------------------------------------

   subroutine table_clear(t)
   !< A table emptied (its room kept).
   type(item_table), intent(inout) :: t !< Table.

   t%n = 0_int32
   t%nids = 0_int32
   t%nchars = 0_int32
   t%ng = 0_int32
   endsubroutine table_clear

   subroutine rec_add(t, r)
   !< A record appended.
   type(item_table),  intent(inout) :: t !< Table.
   type(item_record), intent(in)    :: r !< Record.

   if (t%n >= t%rec_cap) call rec_grow(t)
   t%n = t%n + 1_int32
   t%rec(t%n) = r
   endsubroutine rec_add

   subroutine rec_grow(t)
   !< `rec_add`'s room: 256 records first, then doubled, the records kept (apart from `rec_add`: an allocatable local
   !< costs every call a check on nvfortran).
   type(item_table),  intent(inout) :: t        !< Table.
   type(item_record), allocatable   :: grown(:) !< Grown.

   if (.not. allocated(t%rec)) then
      allocate(t%rec(256))
   else
      allocate(grown(2_int32 * size(t%rec, kind=int32)))
      grown(1:t%n) = t%rec(1:t%n)
      call move_alloc(grown, t%rec)
   endif
   t%rec_cap = size(t%rec, kind=int32)
   endsubroutine rec_grow

   subroutine glyphs_grow(t, need)
   !< The glyphs' room doubled until it holds `need`, the glyphs kept.
   type(item_table), intent(inout) :: t        !< Table.
   integer(int32),   intent(in)    :: need     !< Glyphs needed.
   type(glyph_record), allocatable  :: grown(:) !< Grown.
   integer(int32)                   :: cap      !< Room.

   cap = size(t%glyphs, kind=int32)
   do while (cap < need)
      cap = 2_int32 * cap
   enddo
   allocate(grown(cap))
   grown(1:t%ng) = t%glyphs(1:t%ng)
   call move_alloc(grown, t%glyphs)
   endsubroutine glyphs_grow

   subroutine ids_add(t, ids, n, at)
   !< An ID stack appended to the pool.
   type(item_table), intent(inout) :: t      !< Table.
   integer(int32),   intent(in)    :: ids(:) !< Stack.
   integer(int32),   intent(in)    :: n      !< Entries.
   integer(int32),   intent(out)   :: at     !< First in the pool.
   integer(int32)                  :: k      !< Counter.

   if (t%ids_cap == 0_int32 .or. t%nids + n > t%ids_cap) call ids_grow(t, t%nids + n) ! (allocated at the first call)
   at = t%nids + 1_int32
   do k = 1_int32, n
      t%ids(t%nids + k) = ids(k)
   enddo
   t%nids = t%nids + n
   endsubroutine ids_add

   subroutine ids_grow(t, need)
   !< `ids_add`'s room: 1024 entries first, then doubled until it holds `need`, the entries kept (apart from `ids_add`:
   !< an allocatable local costs every call a check on nvfortran).
   type(item_table), intent(inout) :: t        !< Table.
   integer(int32),   intent(in)    :: need     !< Entries needed.
   integer(int32), allocatable     :: grown(:) !< Grown.

   if (.not. allocated(t%ids)) allocate(t%ids(1024))
   do while (need > size(t%ids, kind=int32))
      allocate(grown(2_int32 * size(t%ids, kind=int32)))
      grown(1:t%nids) = t%ids(1:t%nids)
      call move_alloc(grown, t%ids)
   enddo
   t%ids_cap = size(t%ids, kind=int32)
   endsubroutine ids_grow

   subroutine pool_add(t, s, at, n)
   !< A text appended to the pool (copied character by character, the growth apart: no runtime call a label on
   !< nvfortran).
   type(item_table), intent(inout) :: t     !< Table.
   character(len=*), intent(in)    :: s     !< Text.
   integer(int32),   intent(out)   :: at, n !< Its start, length.

   n = len(s, kind=int32)
   if (t%nchars + n > t%chars_cap) call pool_grow(t, t%nchars + n)
   at = t%nchars + 1_int32
   if (n > 0_int32) call put_chars(n, s, t%chars(at:t%nchars + n))
   t%nchars = t%nchars + n
   endsubroutine pool_add

   pure subroutine put_chars(n, s, dst)
   !< `pool_add`'s copy: explicit-length dummies, a character at a time (no descriptor read again a character, no
   !< library call).
   integer(int32),   intent(in)    :: n   !< Characters.
   character(len=n), intent(in)    :: s   !< Text.
   character(len=n), intent(inout) :: dst !< Its place in the pool.
   integer(int32)                  :: k   !< Character.

   do k = 1_int32, n
      dst(k:k) = s(k:k)
   enddo
   endsubroutine put_chars

   subroutine pool_grow(t, need)
   !< The pool's room made at least `need` characters (4096 first, then doubled), the text kept.
   type(item_table), intent(inout) :: t     !< Table.
   integer(int32),   intent(in)    :: need  !< Characters needed.
   character(len=:), allocatable   :: grown !< Grown.
   integer(int32)                  :: cap   !< Room.

   if (.not. allocated(t%chars)) then
      allocate(character(len=4096) :: t%chars)
      t%chars_cap = 4096_int32
   endif
   cap = len(t%chars, kind=int32)
   if (need > cap) then
      do while (need > cap)
         cap = 2_int32 * cap
      enddo
      allocate(character(len=cap) :: grown)
      grown(1:t%nchars) = t%chars(1:t%nchars)
      t%chars = grown ! not move_alloc: nvfortran loses the length (#21)
      deallocate(grown)
   endif
   t%chars_cap = cap
   endsubroutine pool_grow

   subroutine ginfo_add(g)
   !< A baked glyph appended.
   type(glyph_info), intent(in)  :: g        !< Glyph.
   type(glyph_info), allocatable :: grown(:) !< Grown.

   if (.not. allocated(ginfo)) allocate(ginfo(256))
   if (ngi >= size(ginfo, kind=int32)) then
      allocate(grown(2_int32 * size(ginfo, kind=int32)))
      grown(1:ngi) = ginfo(1:ngi)
      call move_alloc(grown, ginfo)
   endif
   ngi = ngi + 1_int32
   ginfo(ngi) = g
   endsubroutine ginfo_add

   subroutine int_push(a, n, v)
   !< An integer appended to a list grown by doubling.
   integer(int32), allocatable, intent(inout) :: a(:) !< List.
   integer(int32),              intent(inout) :: n    !< In use.
   integer(int32),              intent(in)    :: v    !< Value.
   integer(int32), allocatable                :: grown(:) !< Grown.

   if (.not. allocated(a)) allocate(a(16))
   if (n >= size(a, kind=int32)) then
      allocate(grown(2_int32 * size(a, kind=int32)))
      grown(1:n) = a(1:n)
      call move_alloc(grown, a)
   endif
   n = n + 1_int32
   a(n) = v
   endsubroutine int_push

   subroutine sort_unique(a, n)
   !< A list sorted ascending, its duplicates removed.
   integer(int32), intent(inout) :: a(:) !< List.
   integer(int32), intent(inout) :: n    !< In use.
   integer(int32)                :: i, j, v, m !< Counters, value, kept.

   do i = 2_int32, n
      v = a(i)
      j = i - 1_int32
      do while (j >= 1_int32)
         if (a(j) <= v) exit
         a(j + 1_int32) = a(j)
         j = j - 1_int32
      enddo
      a(j + 1_int32) = v
   enddo
   m = min(n, 1_int32)
   do i = 2_int32, n
      if (a(i) /= a(m)) then
         m = m + 1_int32
         a(m) = a(i)
      endif
   enddo
   n = m
   endsubroutine sort_unique

   subroutine sb_add(b, s)
   !< A text appended to a buffer.
   type(str_buf),    intent(inout) :: b     !< Buffer.
   character(len=*), intent(in)    :: s     !< Text.
   character(len=:), allocatable   :: grown !< Grown.
   integer(int32)                  :: cap   !< Room.

   if (.not. allocated(b%s)) allocate(character(len=max(64, 2 * len(s))) :: b%s)
   cap = len(b%s, kind=int32)
   if (b%n + len(s, kind=int32) > cap) then
      do while (b%n + len(s, kind=int32) > cap)
         cap = 2_int32 * cap
      enddo
      allocate(character(len=cap) :: grown)
      grown(1:b%n) = b%s(1:b%n)
      b%s = grown ! not move_alloc: nvfortran loses the length (#21)
      deallocate(grown)
   endif
   if (len(s) > 0) b%s(b%n + 1:b%n + len(s)) = s
   b%n = b%n + len(s, kind=int32)
   endsubroutine sb_add

   subroutine sb_add_escaped(b, s)
   !< A text appended, each slash escaped (`\/`).
   type(str_buf),    intent(inout) :: b !< Buffer.
   character(len=*), intent(in)    :: s !< Text.
   integer(int32)                  :: i !< Counter.

   do i = 1_int32, len(s, kind=int32)
      if (s(i:i) == '/') call sb_add(b, '\')
      call sb_add(b, s(i:i))
   enddo
   endsubroutine sb_add_escaped

   subroutine sb_add_utf8(b, cp)
   !< A code point appended as UTF-8.
   type(str_buf),  intent(inout) :: b  !< Buffer.
   integer(int32), intent(in)    :: cp !< Code point.
   character(len=4)              :: u  !< Bytes.
   integer(int32)                :: n  !< How many.

   if (cp < 128_int32) then
      u(1:1) = achar(cp)
      n = 1_int32
   elseif (cp < 2048_int32) then
      u(1:1) = achar(ior(192_int32, ishft(cp, -6)))
      u(2:2) = achar(ior(128_int32, iand(cp, 63_int32)))
      n = 2_int32
   elseif (cp < 65536_int32) then
      u(1:1) = achar(ior(224_int32, ishft(cp, -12)))
      u(2:2) = achar(ior(128_int32, iand(ishft(cp, -6), 63_int32)))
      u(3:3) = achar(ior(128_int32, iand(cp, 63_int32)))
      n = 3_int32
   else
      u(1:1) = achar(ior(240_int32, ishft(cp, -18)))
      u(2:2) = achar(ior(128_int32, iand(ishft(cp, -12), 63_int32)))
      u(3:3) = achar(ior(128_int32, iand(ishft(cp, -6), 63_int32)))
      u(4:4) = achar(ior(128_int32, iand(cp, 63_int32)))
      n = 4_int32
   endif
   call sb_add(b, u(1:n))
   endsubroutine sb_add_utf8

   function sb_str(b) result(s)
   !< A buffer's text.
   type(str_buf), intent(in)     :: b !< Buffer.
   character(len=:), allocatable :: s !< Text.

   if (b%n > 0_int32) then
      s = b%s(1:b%n)
   else
      s = ''
   endif
   endfunction sb_str

   ! ---- maps --------------------------------------------------------------------------------------------------------

   pure function id_key(id) result(k)
   !< An ID's key (its unsigned bits).
   integer(int32), intent(in) :: id !< ID.
   integer(int64)             :: k  !< Key.

   k = iand(int(id, int64), M32)
   endfunction id_key

   pure function slot_of(key, cap) result(s)
   !< A key's first slot (xor-shift mixing).
   integer(int64), intent(in) :: key !< Key.
   integer(int32), intent(in) :: cap !< Slots (a power of two).
   integer(int32)             :: s   !< Slot.
   integer(int64)             :: h   !< Hash.

   h = ieor(key, ishft(key, -29))
   h = ieor(h, ishft(h, 17))
   h = ieor(h, ishft(h, -31))
   h = ieor(h, ishft(h, -13))
   s = int(iand(h, int(cap - 1_int32, int64)), int32)
   endfunction slot_of

   subroutine map_clear(m)
   !< A map emptied (its room kept).
   type(id_map), intent(inout) :: m !< Map.

   if (allocated(m%vals)) m%vals = 0_int32
   m%n = 0_int32
   endsubroutine map_clear

   recursive subroutine map_put(m, key, val)
   !< A key's value set (replaced when present).
   type(id_map),   intent(inout) :: m   !< Map.
   integer(int64), intent(in)    :: key !< Key.
   integer(int32), intent(in)    :: val !< Value (> 0).
   integer(int64), allocatable   :: ok_(:) !< Old keys.
   integer(int32), allocatable   :: ov(:)  !< Old values.
   integer(int32)                :: s, k   !< Slot, counter.

   if (m%cap == 0_int32) then
      m%cap = 256_int32
      allocate(m%keys(0:m%cap - 1_int32), m%vals(0:m%cap - 1_int32))
      m%vals = 0_int32
   endif
   if (2_int32 * (m%n + 1_int32) > m%cap) then
      call move_alloc(m%keys, ok_)
      call move_alloc(m%vals, ov)
      m%cap = 2_int32 * m%cap
      allocate(m%keys(0:m%cap - 1_int32), m%vals(0:m%cap - 1_int32))
      m%vals = 0_int32
      m%n = 0_int32
      do k = 0_int32, size(ov, kind=int32) - 1_int32
         if (ov(k) /= 0_int32) call map_put(m, ok_(k), ov(k))
      enddo
   endif
   s = slot_of(key, m%cap)
   do while (m%vals(s) /= 0_int32)
      if (m%keys(s) == key) then
         m%vals(s) = val
         return
      endif
      s = iand(s + 1_int32, m%cap - 1_int32)
   enddo
   m%keys(s) = key
   m%vals(s) = val
   m%n = m%n + 1_int32
   endsubroutine map_put

   pure function map_get(m, key) result(val)
   !< A key's value (0: absent).
   type(id_map),   intent(in) :: m   !< Map.
   integer(int64), intent(in) :: key !< Key.
   integer(int32)             :: val !< Value.
   integer(int32)             :: s   !< Slot.

   val = 0_int32
   if (m%cap == 0_int32 .or. m%n == 0_int32) return
   s = slot_of(key, m%cap)
   do while (m%vals(s) /= 0_int32)
      if (m%keys(s) == key) then
         val = m%vals(s)
         return
      endif
      s = iand(s + 1_int32, m%cap - 1_int32)
   enddo
   endfunction map_get

   pure function overlaps(a, b) result(yes)
   !< `ImRect::Overlaps`.
   real(c_float), intent(in) :: a(4), b(4) !< Rectangles.
   logical                   :: yes        !< Overlapping.

   yes = b(2) < a(4) .and. b(4) > a(2) .and. b(1) < a(3) .and. b(3) > a(1)
   endfunction overlaps
endmodule figure_ui_items
