!< figure_ui_nav_harness, the keyboard navigation's checks shared by the recorded P23 tests (over figure_ui_pop_harness).
module figure_ui_nav_harness
!< figure_ui_nav_harness, the keyboard navigation's checks shared by the recorded P23 tests (over figure_ui_pop_harness).
!<
!< szaghi/figure#15 P23, P27 (K12). The key events of a test's script (`n_ev`, `n_tap`, `n_mod_tap`: queued to B's IO
!< before their frame by `n_inject_keys`), the items' labels by ID (`n_note`, `n_label_of`: the focused item named in the
!< path of the focus), and the navigation's state checked against the values recorded from B where it equalled Dear
!< ImGui's (`n_cmp`, figure_test_expect): the focused ID (`NavId`), the active ID, the layer, the activation IDs, the item
!< just moved to, the highlight of an item activated from afar (`: nav ids`); the cursor's visibility, the item
!< highlighted under it, at `NewFrame` `io.NavActive` and `io.NavVisible`, Ctrl+Tab's highlight's alpha and the dim's
!< ratio (`: nav`); the focused window and Ctrl+Tab's target (`: nav windows`).
use, intrinsic :: iso_fortran_env, only : int32
use figure_test_expect, only : expect
use figure_ui_io, only : io_add_key
use figure_ui_pop_harness, only : ctx, frame_now, fl, itoa

implicit none
private
public :: n_ev, n_tap, n_mod_tap, n_inject_keys, n_note, n_label_of, n_cmp, n_path
public :: nnav_cmp, ncursor, nactivate, nwindowing, nfocus_changes, nmenu_layer

integer(int32), parameter :: NEV_MAX = 512_int32   !< Key events.
integer(int32), parameter :: NLAB_MAX = 256_int32  !< Labels.

integer(int32)           :: nev = 0_int32          !< Key events scripted.
integer(int32)           :: ev_frame(NEV_MAX)      !< ... frame.
integer(int32)           :: ev_key(NEV_MAX)        !< ... key.
logical                  :: ev_down(NEV_MAX)       !< ... down.
integer(int32)           :: nnav_cmp = 0_int32     !< Navigation states checked.
integer(int32)           :: ncursor = 0_int32      !< Frames with the cursor visible.
integer(int32)           :: nactivate = 0_int32    !< Frames with an activation.
integer(int32)           :: nwindowing = 0_int32   !< Frames with a Ctrl+Tab target.
integer(int32)           :: nfocus_changes = 0_int32 !< Focused ID changes.
integer(int32)           :: nmenu_layer = 0_int32  !< Frames on the menu layer.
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
   !< The key events of frame `f` queued.
   integer(int32), intent(in) :: f !< Frame.
   integer(int32)             :: e !< Event.

   do e = 1_int32, nev
      if (ev_frame(e) /= f) cycle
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

   function b_name(w) result(s)
   !< A window's name ('' for none).
   integer(int32), intent(in) :: w !< Window.
   character(len=64)          :: s !< Name.

   s = ''
   if (w > 0_int32) s = ctx%windows(w)%name
   endfunction b_name

   subroutine n_cmp(where)
   !< The navigation's state checked (see the module's documentation); 'UI' at the frame's end counts and records.
   character(len=*), intent(in) :: where !< Where in the frame ('NewFrame', 'UI', ...).

   ! the first frame's NewFrame: its fallback window just created and focused (Dear ImGui's frames before the test's
   ! ended with it unfocused, `EndFrame`), checked from the UI on
   if (frame_now == 1_int32 .and. where == 'NewFrame') return
   nnav_cmp = nnav_cmp + 1_int32
   call expect(fl() // where // ': nav ids', [ctx%nav_id, ctx%active_id, ctx%nav_layer, ctx%nav_activate_id, &
               ctx%nav_activate_down_id, ctx%nav_activate_pressed_id, ctx%nav_just_moved_to_id, &
               ctx%nav_highlight_activated_id])
   if (where == 'NewFrame') then
      call expect(fl() // where // ': nav', [ctx%nav_cursor_visible, ctx%nav_highlight_item_under_nav, ctx%io_nav_active, &
                  ctx%io_nav_visible], [ctx%nav_windowing_highlight_alpha, ctx%dim_bg_ratio])
   else
      call expect(fl() // where // ': nav', [ctx%nav_cursor_visible, ctx%nav_highlight_item_under_nav], &
                  [ctx%nav_windowing_highlight_alpha, ctx%dim_bg_ratio])
   endif
   call expect(fl() // where // ': nav windows', trim(b_name(ctx%nav_window)) // ' | ' // &
               trim(b_name(ctx%nav_windowing_target)))
   if (where /= 'UI') return
   if (ctx%nav_cursor_visible .and. ctx%nav_id /= 0_int32) ncursor = ncursor + 1_int32
   if (ctx%nav_activate_id /= 0_int32) nactivate = nactivate + 1_int32
   if (ctx%nav_windowing_target /= 0_int32) nwindowing = nwindowing + 1_int32
   if (ctx%nav_layer == 1_int32) nmenu_layer = nmenu_layer + 1_int32
   if (ctx%nav_id /= last_nav_id) then
      nfocus_changes = nfocus_changes + 1_int32
      if (nvisited < size(visited, kind=int32)) then
         nvisited = nvisited + 1_int32
         visited(nvisited) = itoa(frame_now) // ':' // n_label_of(ctx%nav_id)
      endif
   endif
   last_nav_id = ctx%nav_id
   endsubroutine n_cmp
endmodule figure_ui_nav_harness
