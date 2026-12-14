!< figure_test_ui_tooltip_state, figure_test_ui_tooltip's UI, events and checks.
module figure_test_ui_tooltip_state
!< figure_test_ui_tooltip_state, figure_test_ui_tooltip's UI, events and checks.
!<
!< szaghi/figure#15 P22, P27 (K12): implementation B's tooltips and hover delays, checked against the values recorded
!< from B where it equalled Dear ImGui's (figure_ui_pop_harness, figure_test_expect: the frames' draw lists to the bit,
!< the last picture at 0 pixels over threshold 2), the mouse resting on items for many frames at Dear ImGui's headless
!< time step (1/60 s), so the style's delays (`HoverStationaryDelay` and `HoverDelayShort` 0.15 s, `HoverDelayNormal`
!< 0.40 s, the 0.25 s leeway between items) elapse as they did there.
!<
!< The UI: buttons with a `BeginItemTooltip` (FIGURE's `ig_tooltip`), a `SetItemTooltip`, a `BeginTooltip` of several
!< items shown when `IsItemHovered(DelayNormal)`, two `SetTooltip` in a frame (the second replacing the first:
!< `##Tooltip_01`), a disabled button's tooltip (the tooltip re-enabling its items: `BeginDisabledOverrideReenable`);
!< colour buttons (`ColorButton`'s `ColorTooltip`: with an alpha, `NoAlpha`, `InputHSV`); `TextLinkOpenURL` (its URL's
!< tooltip, its right click's `Copy Link` menu picked: the URL copied, the text B's `ctx%set_clipboard_text` received,
!< G3); a button in the display's lower-right corner (its tooltip placed above and to the left of the mouse). Each frame
!< `IsItemHovered` is asked with the flags 0, `DelayShort`, `DelayNormal`, `Stationary`, `ForTooltip`,
!< `DelayNormal | NoSharedDelay` and checked; the mouse rests, moves between items, and keeps moving (no tooltip while it
!< does).
use, intrinsic :: iso_c_binding, only : c_float
use, intrinsic :: iso_fortran_env, only : int32, output_unit
use figure_cimgui_enums, only : ImGuiHoveredFlags_DelayShort, ImGuiHoveredFlags_DelayNormal, ImGuiHoveredFlags_Stationary, &
                                ImGuiHoveredFlags_ForTooltip, ImGuiHoveredFlags_NoSharedDelay, ImGuiColorEditFlags_NoAlpha, &
                                ImGuiColorEditFlags_InputHSV
use figure_ui_context, only : ui_is_item_hovered, ui_begin_disabled, ui_end_disabled
use figure_ui_widgets_basic, only : ui_color_button
use figure_ui_widgets_figure, only : ui_text_link_open_url
use figure_ui_window, only : ui_begin_tooltip, ui_begin_item_tooltip, ui_end_tooltip, ui_set_tooltip, ui_set_item_tooltip
use figure_ui_pop_harness

implicit none
private
public :: run

integer(int32), parameter :: NF = 230_int32 !< Frames.
integer(int32), parameter :: NHF = 6_int32  !< IsItemHovered's flags asked.
integer(int32), parameter :: HF(NHF) = [0_int32, ImGuiHoveredFlags_DelayShort, ImGuiHoveredFlags_DelayNormal, &
                                        ImGuiHoveredFlags_Stationary, ImGuiHoveredFlags_ForTooltip, &
                                        ior(ImGuiHoveredFlags_DelayNormal, ImGuiHoveredFlags_NoSharedDelay)] !< Flags.
character(len=*), parameter :: URL = 'ftp://example.org/page' !< The link's URL.
integer(int32)          :: ntip = 0_int32          !< Tooltips begun by the test, all frames.
integer(int32)          :: nhover(NHF) = 0_int32   !< Frames each IsItemHovered flag was true.
integer(int32)          :: ncopy = 0_int32         !< `Copy Link` picked.
integer(int32)          :: ncopy_same = 0_int32    !< ... the clipboard equal to the URL after it (G3).
character(len=:), allocatable :: clip_b            !< B's clipboard (`ctx%set_clipboard_text`).
integer(int32)          :: nlog = 0_int32          !< Tooltip frames logged.
integer(int32)          :: tip_first(16) = 0_int32 !< Per tooltip: the first frame shown.
integer(int32)          :: tip_count(16) = 0_int32 !< Per tooltip: frames shown.
character(len=*), parameter :: TIPS(9) = [character(len=8) :: 'Amber', 'Beta', 'Gamma', 'Delta', 'Off', 'rgba', 'rgb', &
                                          'hsv', 'Edge'] !< The tooltips tracked.

contains
   subroutine run()
   !< The test.
   logical        :: ok !< Passed.
   integer(int32) :: k  !< Counter.

   clip_b = ''
   ctx%set_clipboard_text => set_clipboard_b
   call h_run('figure_test_ui_tooltip', NF, inject, script)
   write(output_unit, '(A,I0,A,I0,A,I0)') 'figure_test_ui_tooltip: tooltips begun by the script ', ntip, &
      ', Copy Link ', ncopy, ', the URL copied ', ncopy_same
   write(output_unit, '(A,6(1X,I0))') 'figure_test_ui_tooltip: frames hovered (0, DelayShort, DelayNormal, Stationary, ' // &
      'ForTooltip, DelayNormal|NoSharedDelay)', nhover
   do k = 1_int32, size(TIPS, kind=int32)
      write(output_unit, '(3A,I0,A,I0)') 'figure_test_ui_tooltip: tooltip ', trim(TIPS(k)), ' first frame ', tip_first(k), &
         ', frames ', tip_count(k)
   enddo
   ok = h_summary_line(NF) .and. ntip > 40_int32 .and. ncopy == 1_int32 .and. all(tip_count(1:9) > 0_int32) .and. &
        ncopy_same == 1_int32
   ok = ok .and. all(tip_first(1:9) == [13, 36, 69, 82, 102, 122, 135, 148, 186]) .and. &
        all(tip_count(1:9) == [13, 9, 13, 10, 10, 3, 3, 2, 11]) .and. all(nhover == [47, 31, 15, 27, 27, 13])
   write(output_unit, '(A,L1)') 'Are all tests passed? ', ok
   if (.not. ok) error stop 1
   endsubroutine run

   ! events

   subroutine inject(f)
   !< The events queued before frame `f`.
   integer(int32), intent(in) :: f !< Frame.

   select case (f)
   case (4)
      call h_aim('Amber')
   case (26)
      call h_aim('Beta')
   case (45)
      call h_aim('Gamma')
   case (82)
      call h_aim('Delta')
   case (92)
      call h_aim('Off')
   case (112)
      call h_aim('Sample##rgba')
   case (125)
      call h_aim('Sample##rgb')
   case (138)
      call h_aim('Sample##hsv')
   case (150)
      call h_aim('Link')
   case (166)
      call h_btn(1_int32, .true.)
   case (167)
      call h_btn(1_int32, .false.)
   case (170)
      call h_aim('Copy Link###CopyLink')
   case (172)
      call h_btn(0_int32, .true.)
   case (173)
      call h_btn(0_int32, .false.)
   case (176)
      call h_aim('Edge')
   case (197:215)
      call h_aim('Amber', dx=4.0_c_float + 3.0_c_float * real(f - 197_int32, c_float)) ! moving: no tooltip
   case (218)
      call h_pos(600.0_c_float, 300.0_c_float)
   endselect
   endsubroutine inject

   ! the UI

   subroutine script(f)
   !< The windows and items of frame `f`.
   integer(int32), intent(in) :: f  !< Frame.
   logical                    :: vb !< Begin's result.
   logical                    :: pb !< Results.
   logical                    :: copy   !< `Copy Link` picked (B).
   real(c_float), parameter   :: C_RGBA(4) = [1.0_c_float, 0.5_c_float, 0.25_c_float, 0.5_c_float] !< Colours.
   real(c_float), parameter   :: C_HSV(4) = [0.6_c_float, 0.7_c_float, 0.8_c_float, 1.0_c_float]   !< ...

   call h_window('Tips', 10.0_c_float, 10.0_c_float, 380.0_c_float, 580.0_c_float, vb)
   if (vb) then
      ! BeginItemTooltip (ig_tooltip)
      if (h_button('Amber')) continue
      call item_tooltip(1_int32, 'Tip of amber')
      ! SetItemTooltip
      if (h_button('Beta')) continue
      call ui_set_item_tooltip(ctx, 'Beta tip')
      call track(2_int32, 'Beta')
      ! IsItemHovered's flags; a tooltip of several items after the normal delay
      if (h_button('Gamma')) continue
      call hovered_flags('Gamma')
      pb = ui_is_item_hovered(ctx, ImGuiHoveredFlags_DelayNormal)
      call h_check_l('Gamma DelayNormal', pb)
      if (pb) then
         vb = ui_begin_tooltip(ctx)
         call h_check_l('BeginTooltip', vb)
         call h_window_cmp('Gamma tooltip')
         call h_text('Slow tip')
         call h_separator()
         call h_text('Two lines')
         call ui_end_tooltip(ctx)
         call note(3_int32)
      endif
      ! two SetTooltip in a frame: the second replaces the first
      if (h_button('Delta')) continue
      call hovered_flags('Delta')
      pb = ui_is_item_hovered(ctx)
      if (pb) then
         call ui_set_tooltip(ctx, 'first')
         call ui_set_tooltip(ctx, 'second')
         call note(4_int32)
      endif
      ! a disabled item's tooltip
      call ui_begin_disabled(ctx)
      if (h_button('Off')) continue
      call item_tooltip(5_int32, 'Disabled tip')
      call ui_end_disabled(ctx)
      ! colour buttons
      call swatch(6_int32, 'Sample##rgba', C_RGBA, 0_int32)
      call swatch(7_int32, 'Sample##rgb', C_RGBA, ImGuiColorEditFlags_NoAlpha)
      call swatch(8_int32, 'Sample##hsv', C_HSV, ImGuiColorEditFlags_InputHSV)
      ! a link: its URL's tooltip, its Copy Link menu
      pb = ui_text_link_open_url(ctx, 'Link', URL, copy)
      call h_pressed('Link', pb)
      call h_status('Link')
      if (copy) ncopy = ncopy + 1_int32
      if (copy) then
         if (clip_b == URL) ncopy_same = ncopy_same + 1_int32
      endif
      call record_copy_link()
   endif
   call h_end()
   call h_window('Corner', 600.0_c_float, 540.0_c_float, 190.0_c_float, 50.0_c_float, vb)
   if (vb) then
      if (h_button('Edge')) continue
      call item_tooltip(9_int32, 'Tip at an edge, wide enough')
   endif
   call h_end()
   call h_check_any_popup('end', .true.)
   if (f == NF) continue
   endsubroutine script

   subroutine item_tooltip(k, text)
   !< `BeginItemTooltip` + a text + `EndTooltip` (FIGURE's `ig_tooltip`).
   integer(int32),   intent(in) :: k    !< Tooltip tracked.
   character(len=*), intent(in) :: text !< Text.
   logical                      :: ob   !< Result.

   ob = ui_begin_item_tooltip(ctx)
   call h_check_l('BeginItemTooltip(' // text // ')', ob)
   if (.not. ob) return
   call h_window_cmp(trim(TIPS(k)) // ' tooltip')
   call h_text(text)
   call ui_end_tooltip(ctx)
   call note(k)
   endsubroutine item_tooltip

   subroutine swatch(k, label, col, flags)
   !< `ColorButton(label, col, flags)`: its tooltip shown by the button itself.
   integer(int32),   intent(in) :: k      !< Tooltip tracked.
   character(len=*), intent(in) :: label  !< Label.
   real(c_float),    intent(in) :: col(4) !< Colour.
   integer(int32),   intent(in) :: flags  !< `ImGuiColorEditFlags`.
   logical                      :: pb     !< Result.

   pb = ui_color_button(ctx, label, col, flags)
   call h_pressed(label, pb)
   call h_status(label)
   call track(k, label)
   endsubroutine swatch

   subroutine track(k, label)
   !< A tooltip shown by a call (`SetItemTooltip`, `ColorButton`) noted when B's tooltip window is begun this frame for
   !< the hovered item.
   integer(int32),   intent(in) :: k     !< Tooltip tracked.
   character(len=*), intent(in) :: label !< Item.
   integer(int32)               :: w     !< The tooltip window.

   w = ctx%tooltip_previous_window
   if (w == 0_int32) return
   if (ctx%windows(w)%last_frame_active /= ctx%frame_count .or. ctx%hovered_id /= ctx%last_item_id) return
   if (len(label) > 0) call note(k)
   endsubroutine track

   subroutine note(k)
   !< A tooltip shown this frame.
   integer(int32), intent(in) :: k !< Tooltip tracked.

   ntip = ntip + 1_int32
   if (tip_first(k) == 0_int32) tip_first(k) = frame_now
   tip_count(k) = tip_count(k) + 1_int32
   nlog = nlog + 1_int32
   endsubroutine note

   subroutine hovered_flags(label)
   !< `IsItemHovered` asked with each flag set, checked.
   character(len=*), intent(in) :: label !< Item.
   integer(int32)               :: k     !< Flag set.
   logical                      :: pb    !< Result.

   do k = 1_int32, NHF
      pb = ui_is_item_hovered(ctx, HF(k))
      call h_check_l(label // ' IsItemHovered(' // itoa(HF(k)) // ')', pb)
      if (pb) nhover(k) = nhover(k) + 1_int32
   enddo
   endsubroutine hovered_flags

   subroutine set_clipboard_b(text)
   !< B's `Platform_SetClipboardTextFn` here: the text kept.
   character(len=*), intent(in) :: text !< Text.

   clip_b = text
   endsubroutine set_clipboard_b

   subroutine record_copy_link()
   !< The `Copy Link` item's rect recorded when its popup is open (B's window of the link's context popup).
   integer(int32) :: w !< Window.
   integer(int32) :: k !< Counter.

   do k = 1_int32, ctx%n_windows
      w = k
      if (index(ctx%windows(w)%name, '##Popup_') /= 1) cycle
      if (.not. ctx%windows(w)%active .or. ctx%windows(w)%hidden) cycle
      call h_record('Copy Link###CopyLink', [ctx%windows(w)%pos(1) + 10.0_c_float, ctx%windows(w)%pos(2) + 5.0_c_float, &
                                             ctx%windows(w)%pos(1) + 30.0_c_float, ctx%windows(w)%pos(2) + 15.0_c_float])
   enddo
   endsubroutine record_copy_link
endmodule figure_test_ui_tooltip_state

program figure_test_ui_tooltip
!< figure_test_ui_tooltip, the Fortran core's tooltips and hover delays, recorded.
!<
!< szaghi/figure#15 P22, P27 (K12): see figure_test_ui_tooltip_state.
use figure_test_ui_tooltip_state, only : run

implicit none

call run()
endprogram figure_test_ui_tooltip
