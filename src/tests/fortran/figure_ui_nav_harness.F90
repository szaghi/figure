!< figure_ui_nav_harness, the keyboard navigation's checks shared by the P23 tests (over figure_ui_pop_harness).
module figure_ui_nav_harness
!< figure_ui_nav_harness, the keyboard navigation's checks shared by the P23 tests (over figure_ui_pop_harness).
!<
!< szaghi/figure#15 P23. The key events of a test's script (`n_ev`, `n_tap`, `n_mod_tap`: queued to Dear ImGui's IO and to
!< B's before their frame by `n_inject_keys`), the items' labels by ID (`n_note`, `n_label_of`: the focused item named in
!< the messages and in the path of the focus), and the navigation's state compared (`n_cmp`): the focused ID (`NavId`,
!< `GetFocusID`), the focused window, the layer, the cursor's visibility, the item highlighted under it, the activation
!< IDs, the item just moved to, the highlight of an item activated from afar, the active ID, Ctrl+Tab's target, its
!< highlight's alpha, the dim's ratio, `io.NavActive`, `io.NavVisible`. Dear ImGui's are read from its context at the
!< offsets of 1.93's `ImGuiContext` (x86-64, the build's definitions), checked every time against its getters
!< (`GetFocusID`, `GetActiveID`).
use, intrinsic :: iso_c_binding, only : c_associated, c_bool, c_char, c_f_pointer, c_float, c_int, c_int8_t, c_int32_t, &
                                        c_loc, c_null_char, c_ptr
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui, only : igGetCurrentContext
use figure_cimgui_core, only : igGetActiveID
use figure_ui_io, only : io_add_key
use figure_ui_pop_harness, only : ctx, io_ptr, frame_now, h_fail, itoa, ftoa

implicit none
private
public :: n_ev, n_tap, n_mod_tap, n_inject_keys, n_note, n_label_of, n_cmp, n_path
public :: nnav_cmp, ncursor, nactivate, nwindowing, nfocus_changes, nmenu_layer

interface
   subroutine ImGuiIO_AddKeyEvent(self, key, down) bind(C, name='ImGuiIO_AddKeyEvent')
   !< ImGuiIO::AddKeyEvent, imgui.h.
   import :: c_bool, c_int, c_ptr
   implicit none
   type(c_ptr),     value :: self !< C `ImGuiIO*`.
   integer(c_int),  value :: key  !< C `ImGuiKey`.
   logical(c_bool), value :: down !< C `bool`.
   endsubroutine ImGuiIO_AddKeyEvent

   function igGetFocusID() result(res) bind(C, name='igGetFocusID')
   !< ImGui::GetFocusID(), imgui_internal.h.
   import :: c_int32_t
   implicit none
   integer(c_int32_t) :: res !< `g.NavId`.
   endfunction igGetFocusID
endinterface

integer(int32), parameter :: CTX_BYTES = 9400_int32 !< ImGuiContext bytes read.
integer(int32), parameter :: OC_NAV_WINDOW = 8760_int32, OC_NAV_ID = 8752_int32, OC_NAV_LAYER = 8772_int32 !< Offsets.
integer(int32), parameter :: OC_NAV_ACTIVATE_ID = 8780_int32, OC_NAV_ACTIVATE_DOWN_ID = 8784_int32 !< ...
integer(int32), parameter :: OC_NAV_ACTIVATE_PRESSED_ID = 8788_int32, OC_NAV_CURSOR_VISIBLE = 8748_int32 !< ...
integer(int32), parameter :: OC_NAV_HIGHLIGHT_UNDER = 8749_int32, OC_NAV_JUST_MOVED_TO_ID = 9220_int32 !< ...
integer(int32), parameter :: OC_NAV_WINDOWING_TARGET = 9248_int32, OC_NAV_WINDOWING_ALPHA = 9276_int32 !< ...
integer(int32), parameter :: OC_DIM_BG_RATIO = 9308_int32, OC_ACTIVE_ID = 5792_int32 !< ...
integer(int32), parameter :: OC_NAV_HIGHLIGHT_ACTIVATED_ID = 8816_int32 !< ...
integer(int32), parameter :: OI_NAV_ACTIVE = 205_int32, OI_NAV_VISIBLE = 206_int32 !< ImGuiIO's.
integer(int32), parameter :: OW_NAME = 8_int32     !< ImGuiWindow::Name.
integer(int32), parameter :: NEV_MAX = 512_int32   !< Key events.
integer(int32), parameter :: NLAB_MAX = 256_int32  !< Labels.

integer(c_int8_t), pointer :: craw(:) => null()    !< Dear ImGui's context's bytes.
integer(int32)           :: nev = 0_int32          !< Key events scripted.
integer(int32)           :: ev_frame(NEV_MAX)      !< ... frame.
integer(int32)           :: ev_key(NEV_MAX)        !< ... key.
logical                  :: ev_down(NEV_MAX)       !< ... down.
integer(int32)           :: nnav_cmp = 0_int32     !< Navigation states compared.
integer(int32)           :: ncursor = 0_int32      !< Frames with the cursor visible (both agreeing).
integer(int32)           :: nactivate = 0_int32    !< Frames with an activation (both agreeing).
integer(int32)           :: nwindowing = 0_int32   !< Frames with a Ctrl+Tab target (both agreeing).
integer(int32)           :: nfocus_changes = 0_int32 !< Focused ID changes (both agreeing).
integer(int32)           :: nmenu_layer = 0_int32  !< Frames on the menu layer (both agreeing).
integer(int32)           :: last_nav_id = 0_int32  !< The focused ID last frame.
character(len=40)        :: visited(128) = ''      !< The focused items (frame:label), in order of visit.
integer(int32)           :: nvisited = 0_int32     !< ... count.
character(len=32)        :: lab(NLAB_MAX) = ''     !< Labels of the items seen ...
integer(int32)           :: lab_id(NLAB_MAX) = 0_int32 !< ... their IDs.
integer(int32)           :: nlab = 0_int32         !< ... count.

contains
   ! key events

   subroutine n_ev(f, key, down)
   !< A key event before frame `f`.
   integer(int32), intent(in) :: f    !< Frame.
   integer(int32), intent(in) :: key  !< Key.
   logical,        intent(in) :: down !< Down.

   if (nev >= NEV_MAX) error stop 'figure_ui_nav_harness: too many key events'
   nev = nev + 1_int32
   ev_frame(nev) = f
   ev_key(nev) = key
   ev_down(nev) = down
   endsubroutine n_ev

   subroutine n_tap(f, key)
   !< A key pressed before frame `f`, released before `f + 1`.
   integer(int32), intent(in) :: f   !< Frame.
   integer(int32), intent(in) :: key !< Key.

   call n_ev(f, key, .true.)
   call n_ev(f + 1_int32, key, .false.)
   endsubroutine n_tap

   subroutine n_mod_tap(f, mod_key, mod, key)
   !< A key pressed with a modifier: the modifier down before `f`, the key tapped at `f + 1`, the modifier up at `f + 3`.
   integer(int32), intent(in) :: f       !< Frame.
   integer(int32), intent(in) :: mod_key !< The modifier's key (`ImGuiKey_LeftCtrl`, ...).
   integer(int32), intent(in) :: mod     !< Its `ImGuiMod_*`.
   integer(int32), intent(in) :: key     !< Key.

   call n_ev(f, mod_key, .true.)
   call n_ev(f, mod, .true.)
   call n_tap(f + 1_int32, key)
   call n_ev(f + 3_int32, mod_key, .false.)
   call n_ev(f + 3_int32, mod, .false.)
   endsubroutine n_mod_tap

   subroutine n_inject_keys(f)
   !< The key events of frame `f` queued on both sides.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: e !< Event.

   do e = 1_int32, nev
      if (ev_frame(e) /= f) cycle
      call ImGuiIO_AddKeyEvent(io_ptr, int(ev_key(e), c_int), logical(ev_down(e), c_bool))
      call io_add_key(ctx%io, ev_key(e), ev_down(e))
   enddo
   endsubroutine n_inject_keys

   ! labels

   subroutine n_note(label)
   !< The last item's ID kept with its label.
   character(len=*), intent(in) :: label !< Label.
   integer(int32)               :: k     !< Counter.

   do k = 1_int32, nlab
      if (lab_id(k) == ctx%last_item_id) return
   enddo
   if (nlab >= NLAB_MAX) return
   nlab = nlab + 1_int32
   lab_id(nlab) = ctx%last_item_id
   lab(nlab) = label
   endsubroutine n_note

   function n_label_of(id) result(s)
   !< The label of an item's ID ('?' and the ID when unknown, '-' for none).
   integer(int32), intent(in) :: id !< ID.
   character(len=32)          :: s  !< Label.
   integer(int32)             :: k  !< Counter.

   s = '-'
   if (id == 0_int32) return
   do k = 1_int32, nlab
      if (lab_id(k) == id) then
         s = lab(k)
         return
      endif
   enddo
   s = '?' // itoa(id)
   endfunction n_label_of

   function n_path() result(path)
   !< The focused items, in order of visit (frame:label ...).
   character(len=4096) :: path !< Path.
   integer(int32)      :: k    !< Counter.

   path = ''
   do k = 1_int32, nvisited
      path = trim(path) // ' ' // trim(visited(k))
   enddo
   endfunction n_path

   ! the navigation's state

   function rd_i32(off) result(v)
   !< A 32-bit integer of Dear ImGui's context.
   integer(int32), intent(in) :: off !< Offset.
   integer(int32)             :: v   !< Value.

   v = transfer(craw(off + 1_int32:off + 4_int32), v)
   endfunction rd_i32

   function rd_f(off) result(v)
   !< A float of Dear ImGui's context.
   integer(int32), intent(in) :: off !< Offset.
   real(c_float)              :: v   !< Value.

   v = transfer(craw(off + 1_int32:off + 4_int32), v)
   endfunction rd_f

   function rd_b(off) result(v)
   !< A bool of Dear ImGui's context.
   integer(int32), intent(in) :: off !< Offset.
   logical                    :: v   !< Value.

   v = craw(off + 1_int32) /= 0_c_int8_t
   endfunction rd_b

   function window_name(off) result(s)
   !< The name of the window a pointer of Dear ImGui's context points to ('' for none).
   integer(int32), intent(in) :: off !< The pointer's offset.
   character(len=64)          :: s   !< Name.
   type(c_ptr)                :: wp  !< Window.
   type(c_ptr), pointer       :: np  !< Its name's pointer.
   character(kind=c_char), pointer :: cs(:) !< Its name.
   integer(c_int8_t), pointer :: wb(:) !< The window's first bytes.
   integer(int32)             :: k   !< Counter.

   s = ''
   wp = transfer(craw(off + 1_int32:off + 8_int32), wp)
   if (.not. c_associated(wp)) return
   call c_f_pointer(wp, wb, [OW_NAME + 8_int32])
   call c_f_pointer(c_loc(wb(OW_NAME + 1_int32)), np)
   call c_f_pointer(np, cs, [64])
   do k = 1_int32, 64_int32
      if (cs(k) == c_null_char) exit
      s(k:k) = cs(k)
   enddo
   endfunction window_name

   function b_name(w) result(s)
   !< B's window name ('' for none).
   integer(int32), intent(in) :: w !< Window.
   character(len=64)          :: s !< Name.

   s = ''
   if (w > 0_int32) s = ctx%windows(w)%name
   endfunction b_name

   subroutine n_cmp(where)
   !< The navigation's state compared (see the module's documentation); 'UI' at the frame's end counts and records.
   character(len=*), intent(in) :: where !< Where in the frame ('NewFrame', 'UI', ...).
   character(len=64)            :: wg, wb !< Windows' names.
   integer(c_int8_t), pointer   :: iob(:) !< IO bytes.

   ! the first frame's NewFrame: B's first, its fallback window just created and focused (Dear ImGui's frames before the
   ! test's ended with it unfocused, `EndFrame`), compared from the UI on
   if (frame_now == 1_int32 .and. where == 'NewFrame') return
   call c_f_pointer(igGetCurrentContext(), craw, [CTX_BYTES])
   call c_f_pointer(io_ptr, iob, [OI_NAV_VISIBLE + 1_int32])
   nnav_cmp = nnav_cmp + 1_int32
   if (rd_i32(OC_NAV_ID) /= int(igGetFocusID(), int32)) call h_fail('the context''s offsets: NavId')
   if (rd_i32(OC_ACTIVE_ID) /= int(igGetActiveID(), int32)) call h_fail('the context''s offsets: ActiveId')
   call chk_i('NavId', rd_i32(OC_NAV_ID), ctx%nav_id, .true.)
   call chk_i('ActiveId', rd_i32(OC_ACTIVE_ID), ctx%active_id, .true.)
   wg = window_name(OC_NAV_WINDOW)
   wb = b_name(ctx%nav_window)
   if (wg /= wb) call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': NavWindow ' // trim(wg) // ' (B ' // &
                             trim(wb) // ')')
   call chk_i('NavLayer', rd_i32(OC_NAV_LAYER), ctx%nav_layer, .false.)
   call chk_l('NavCursorVisible', rd_b(OC_NAV_CURSOR_VISIBLE), ctx%nav_cursor_visible)
   call chk_l('NavHighlightItemUnderNav', rd_b(OC_NAV_HIGHLIGHT_UNDER), ctx%nav_highlight_item_under_nav)
   call chk_i('NavActivateId', rd_i32(OC_NAV_ACTIVATE_ID), ctx%nav_activate_id, .true.)
   call chk_i('NavActivateDownId', rd_i32(OC_NAV_ACTIVATE_DOWN_ID), ctx%nav_activate_down_id, .true.)
   call chk_i('NavActivatePressedId', rd_i32(OC_NAV_ACTIVATE_PRESSED_ID), ctx%nav_activate_pressed_id, .true.)
   call chk_i('NavJustMovedToId', rd_i32(OC_NAV_JUST_MOVED_TO_ID), ctx%nav_just_moved_to_id, .true.)
   call chk_i('NavHighlightActivatedId', rd_i32(OC_NAV_HIGHLIGHT_ACTIVATED_ID), ctx%nav_highlight_activated_id, .true.)
   wg = window_name(OC_NAV_WINDOWING_TARGET)
   wb = b_name(ctx%nav_windowing_target)
   if (wg /= wb) call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': NavWindowingTarget ' // trim(wg) // &
                             ' (B ' // trim(wb) // ')')
   if (rd_f(OC_NAV_WINDOWING_ALPHA) /= ctx%nav_windowing_highlight_alpha) &
      call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': NavWindowingHighlightAlpha ' // &
                  ftoa(rd_f(OC_NAV_WINDOWING_ALPHA)) // ' (B ' // ftoa(ctx%nav_windowing_highlight_alpha) // ')')
   if (rd_f(OC_DIM_BG_RATIO) /= ctx%dim_bg_ratio) &
      call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': DimBgRatio ' // ftoa(rd_f(OC_DIM_BG_RATIO)) // &
                  ' (B ' // ftoa(ctx%dim_bg_ratio) // ')')
   if (where == 'NewFrame') then
      call chk_l('io.NavActive', iob(OI_NAV_ACTIVE + 1_int32) /= 0_c_int8_t, ctx%io_nav_active)
      call chk_l('io.NavVisible', iob(OI_NAV_VISIBLE + 1_int32) /= 0_c_int8_t, ctx%io_nav_visible)
   endif
   if (where /= 'UI') return
   wg = window_name(OC_NAV_WINDOWING_TARGET)
   if (ctx%nav_cursor_visible .and. ctx%nav_id /= 0_int32) ncursor = ncursor + 1_int32
   if (ctx%nav_activate_id /= 0_int32 .and. ctx%nav_activate_id == rd_i32(OC_NAV_ACTIVATE_ID)) &
      nactivate = nactivate + 1_int32
   if (ctx%nav_windowing_target /= 0_int32 .and. wg == wb) nwindowing = nwindowing + 1_int32
   if (ctx%nav_layer == 1_int32 .and. rd_i32(OC_NAV_LAYER) == 1_int32) nmenu_layer = nmenu_layer + 1_int32
   if (ctx%nav_id /= last_nav_id .and. ctx%nav_id == rd_i32(OC_NAV_ID)) then
      nfocus_changes = nfocus_changes + 1_int32
      if (nvisited < size(visited, kind=int32)) then
         nvisited = nvisited + 1_int32
         visited(nvisited) = itoa(frame_now) // ':' // n_label_of(ctx%nav_id)
      endif
   endif
   last_nav_id = ctx%nav_id
   contains
      subroutine chk_i(name, g, b, is_id)
      !< An integer compared.
      character(len=*), intent(in) :: name  !< Name.
      integer(int32),   intent(in) :: g, b  !< Dear ImGui's, B's.
      logical,          intent(in) :: is_id !< An item's ID (named in the message).

      if (g == b) return
      if (is_id) then
         call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': ' // name // ' ' // trim(n_label_of(g)) // &
                     ' (B ' // trim(n_label_of(b)) // ')')
      else
         call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': ' // name // ' ' // itoa(g) // ' (B ' // itoa(b) // &
                     ')')
      endif
      endsubroutine chk_i

      subroutine chk_l(name, g, b)
      !< A logical compared.
      character(len=*), intent(in) :: name !< Name.
      logical,          intent(in) :: g, b !< Dear ImGui's, B's.

      if (g .eqv. b) return
      call h_fail('frame ' // itoa(frame_now) // ' ' // where // ': ' // name // ' ' // merge('T', 'F', g) // ' (B ' // &
                  merge('T', 'F', b) // ')')
      endsubroutine chk_l
   endsubroutine n_cmp
endmodule figure_ui_nav_harness
