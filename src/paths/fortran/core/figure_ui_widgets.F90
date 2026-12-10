!< figure_ui_widgets, the core's simplest widgets: texts, bullets, separators, buttons, laid out and drawn.
module figure_ui_widgets
!< figure_ui_widgets, the core's simplest widgets: texts, bullets, separators, buttons, laid out and drawn.
!<
!< szaghi/figure#15 P18, Implementation B of the core, over figure_ui_layout and figure_ui_render: Dear ImGui 1.93's
!< imgui_widgets.cpp text and button widgets, their layout (`ItemSize`, `ItemAdd`), behaviour (`ButtonBehavior`) and
!< drawing, with Dear ImGui's arithmetic in `real(c_float)` in the same order:
!<
!< - texts: `ui_text` (`TextUnformatted`, `Text("%s")`: `TextEx`, a text over 2000 bytes drawn line by line),
!<   `ui_text_colored` (`TextColored`), `ui_text_disabled` (`TextDisabled`), `ui_text_wrapped` (`TextWrapped`),
!<   `ui_label_text` (`LabelText`), `ui_bullet_text` (`BulletText`), `ui_text_aligned` (`TextAligned`: aligned in a
!<   width, cut with an ellipsis when it does not fit; its tooltip of the whole text is P22's);
!< - `ui_bullet` (`Bullet`), `ui_separator` (`Separator`), `ui_separator_ex` (`SeparatorEx`), `ui_separator_text`
!<   (`SeparatorText`, `SeparatorTextEx`);
!< - buttons: `ui_button` (`Button`, `ButtonEx`), `ui_small_button` (`SmallButton`), `ui_arrow_button`
!<   (`ArrowButton`, `ArrowButtonEx`); `InvisibleButton` and `Dummy` are figure_ui_layout's.
!<
!< Labels are hashed (`GetID`) and cut at `##` as Dear ImGui's. All act on the context's current window and return at
!< once when it skips its items.
use, intrinsic :: iso_c_binding, only : c_float, c_int32_t
use, intrinsic :: iso_fortran_env, only : int32
use figure_cimgui_enums, only : ImGuiCol_Text, ImGuiCol_TextDisabled, ImGuiCol_Button, ImGuiCol_ButtonHovered,      &
                                ImGuiCol_ButtonActive, ImGuiCol_Separator, ImDrawFlags_StrokeCenterBiased
use figure_cimgui_core_enums, only : ImGuiButtonFlags_AlignTextBaseLine
use figure_ui_context
use figure_ui_drawlist, only : ui_dl_add_rect_filled, ui_dl_add_line_h
use figure_ui_layout, only : ui_text_item, ui_same_line, ui_push_text_wrap_pos, ui_pop_text_wrap_pos, ui_calc_item_width, &
                             ui_get_frame_height, UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT
use figure_ui_render, only : ui_color_u32, ui_render_frame, ui_render_nav_cursor, ui_render_text, ui_render_text_clipped, &
                             ui_render_text_ellipsis, ui_render_bullet, ui_render_arrow

implicit none
private
public :: ui_text, ui_text_colored, ui_text_disabled, ui_text_wrapped, ui_label_text, ui_bullet_text, ui_text_aligned
public :: ui_bullet, ui_separator, ui_separator_ex, ui_separator_text
public :: ui_button, ui_small_button, ui_arrow_button
public :: UI_SEPARATOR_HORIZONTAL, UI_SEPARATOR_VERTICAL

integer(int32), parameter :: UI_SEPARATOR_HORIZONTAL = 1_int32 !< ImGuiSeparatorFlags_Horizontal.
integer(int32), parameter :: UI_SEPARATOR_VERTICAL = 2_int32   !< ImGuiSeparatorFlags_Vertical.

contains
   ! texts

   subroutine ui_text(ctx, text)
   !< `TextUnformatted(text)` (`Text("%s", text)`): the text as an item, drawn.
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: text !< Text.

   call ui_text_item(ctx, text, UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT)
   endsubroutine ui_text

   subroutine ui_text_colored(ctx, col, text)
   !< `TextColored(col, "%s", text)`: the text in a colour (the style's `Text` colour pushed for it).
   type(ui_context), intent(inout) :: ctx    !< Context.
   real(c_float),    intent(in)    :: col(4) !< Colour, r, g, b, a.
   character(len=*), intent(in)    :: text   !< Text.
   real(c_float)                   :: kept(4) !< The style's colour kept.

   kept = ctx%style%colors(:, ImGuiCol_Text)
   ctx%style%colors(:, ImGuiCol_Text) = col
   call ui_text_item(ctx, text, UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT)
   ctx%style%colors(:, ImGuiCol_Text) = kept
   endsubroutine ui_text_colored

   subroutine ui_text_disabled(ctx, text)
   !< `TextDisabled("%s", text)`: the text in the style's `TextDisabled` colour.
   type(ui_context), intent(inout) :: ctx  !< Context.
   character(len=*), intent(in)    :: text !< Text.
   real(c_float)                   :: c(4) !< The colour (a copy: not an alias of the style's).

   c = ctx%style%colors(:, ImGuiCol_TextDisabled)
   call ui_text_colored(ctx, c, text)
   endsubroutine ui_text_disabled

   subroutine ui_text_wrapped(ctx, text)
   !< `TextWrapped("%s", text)`: the text wrapped at the window's right edge, unless a wrap position is pushed.
   type(ui_context), intent(inout) :: ctx    !< Context.
   character(len=*), intent(in)    :: text   !< Text.
   logical                         :: backup !< A wrap position pushed here.

   backup = ctx%windows(ctx%current_window)%text_wrap_pos < 0.0_c_float
   if (backup) call ui_push_text_wrap_pos(ctx, 0.0_c_float)
   call ui_text_item(ctx, text, UI_TEXT_NO_WIDTH_FOR_LARGE_CLIPPED_TEXT)
   if (backup) call ui_pop_text_wrap_pos(ctx)
   endsubroutine ui_text_wrapped

   subroutine ui_label_text(ctx, label, text)
   !< `LabelText(label, "%s", text)`: a value in a frame-padded box of the item width, its label after it.
   type(ui_context), intent(inout) :: ctx    !< Context.
   character(len=*), intent(in)    :: label  !< Label (shown up to `##`).
   character(len=*), intent(in)    :: text   !< Value.
   real(c_float)                   :: iw     !< Item width.
   real(c_float)                   :: vs(2)  !< Value size.
   real(c_float)                   :: ls(2)  !< Label size.
   real(c_float)                   :: pos(2) !< Cursor.
   real(c_float)                   :: vb(4)  !< Value box.
   real(c_float)                   :: tb(4)  !< Whole item.
   real(c_float)                   :: lx     !< Label's extra width.
   integer(int32)                  :: w      !< Window.
   integer(int32)                  :: n      !< Label shown.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   iw = ui_calc_item_width(ctx)
   vs = ui_calc_text_size(ctx, text)
   n = ui_find_rendered_text_end(label)
   ls = ui_calc_text_size(ctx, label(1:n))
   associate(st => ctx%style)
   pos = ctx%windows(w)%cursor_pos
   vb = [pos(1), pos(2), pos(1) + iw, pos(2) + (vs(2) + st%frame_padding(2) * 2.0_c_float)]
   lx = 0.0_c_float
   if (ls(1) > 0.0_c_float) lx = st%item_inner_spacing(1) + ls(1)
   tb = [pos(1), pos(2), pos(1) + (iw + lx), pos(2) + (im_max(vs(2), ls(2)) + st%frame_padding(2) * 2.0_c_float)]
   endassociate
   call ui_item_size(ctx, tb(3) - tb(1), tb(4) - tb(2), ctx%style%frame_padding(2))
   if (.not. ui_item_add(ctx, tb, 0_int32)) return
   call ui_render_text_clipped(ctx, [vb(1) + ctx%style%frame_padding(1), vb(2) + ctx%style%frame_padding(2)], vb(3:4), &
                               text, vs, [0.0_c_float, 0.0_c_float])
   if (ls(1) > 0.0_c_float) call ui_render_text(ctx, vb(3) + ctx%style%item_inner_spacing(1), &
                                                vb(2) + ctx%style%frame_padding(2), label(1:n), .false.)
   endsubroutine ui_label_text

   subroutine ui_bullet_text(ctx, text)
   !< `BulletText("%s", text)`: a bullet, then the text, aligned to a tree node's.
   type(ui_context), intent(inout) :: ctx    !< Context.
   character(len=*), intent(in)    :: text   !< Text.
   real(c_float)                   :: ls(2)  !< Text size.
   real(c_float)                   :: ts(2)  !< Item size.
   real(c_float)                   :: pos(2) !< Position.
   real(c_float)                   :: bb(4)  !< Item rect.
   integer(int32)                  :: w      !< Window.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   ls = ui_calc_text_size(ctx, text)
   ts(1) = ctx%font_size
   if (ls(1) > 0.0_c_float) ts(1) = ctx%font_size + (ls(1) + ctx%style%frame_padding(1) * 2.0_c_float)
   ts(2) = ls(2)
   pos = ctx%windows(w)%cursor_pos
   pos(2) = pos(2) + ctx%windows(w)%curr_line_text_base_offset
   call ui_item_size(ctx, ts(1), ts(2), 0.0_c_float)
   bb = [pos(1), pos(2), pos(1) + ts(1), pos(2) + ts(2)]
   if (.not. ui_item_add(ctx, bb, 0_int32)) return
   call ui_render_bullet(ctx, bb(1) + (ctx%style%frame_padding(1) + ctx%font_size * 0.5_c_float), &
                         bb(2) + ctx%font_size * 0.5_c_float, ui_color_u32(ctx, ImGuiCol_Text))
   call ui_render_text(ctx, bb(1) + (ctx%font_size + ctx%style%frame_padding(1) * 2.0_c_float), bb(2) + 0.0_c_float, text, &
                       .false.)
   endsubroutine ui_bullet_text

   subroutine ui_text_aligned(ctx, align_x, width, text)
   !< `TextAligned(align_x, width, "%s", text)`: the text aligned in a width (< 0: the available width less it),
   !< cut with an ellipsis at the clip rectangle's bottom-right when it does not fit (no tooltip: P22).
   type(ui_context), intent(inout) :: ctx     !< Context.
   real(c_float),    intent(in)    :: align_x !< Alignment: 0 left, 0.5 centred, 1 right.
   real(c_float),    intent(in)    :: width   !< Width [pixels].
   character(len=*), intent(in)    :: text    !< Text.
   real(c_float)                   :: ts(2)   !< Text size.
   real(c_float)                   :: sz(2)   !< Item size.
   real(c_float)                   :: pos(2)  !< Position.
   real(c_float)                   :: pmax(2) !< Text's limit.
   real(c_float)                   :: bmx     !< Largest cursor x kept.
   integer(int32)                  :: w       !< Window.
   logical                         :: vis     !< ItemAdd's result.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   ts = ui_calc_text_size(ctx, text)
   sz = ui_calc_item_size(ctx, width, 0.0_c_float, 0.0_c_float, ts(2))
   associate(win => ctx%windows(w))
   pos = [win%cursor_pos(1), win%cursor_pos(2) + win%curr_line_text_base_offset]
   pmax = [pos(1) + sz(1), win%clip_rect(4)]
   win%cursor_max_pos(1) = im_max(win%cursor_max_pos(1), pos(1) + ts(1))
   win%ideal_max_pos(1) = im_max(win%ideal_max_pos(1), pos(1) + ts(1))
   bmx = win%cursor_max_pos(1)
   endassociate
   call ui_item_size(ctx, sz(1), sz(2))
   vis = ui_item_add(ctx, [pos(1), pos(2), pos(1) + sz(1), pos(2) + sz(2)], 0_int32)
   ctx%windows(w)%cursor_max_pos(1) = bmx
   if (.not. vis) return
   if (align_x > 0.0_c_float .and. ts(1) < sz(1)) pos(1) = pos(1) + im_trunc((sz(1) - ts(1)) * align_x)
   call ui_render_text_ellipsis(ctx, pos, pmax, pmax(1), text, ts)
   endsubroutine ui_text_aligned

   ! bullets and separators

   subroutine ui_bullet(ctx)
   !< `Bullet()`: a bullet a font size wide, the line's height, then on the same line.
   type(ui_context), intent(inout) :: ctx   !< Context.
   real(c_float)                   :: lh    !< Line height.
   real(c_float)                   :: bb(4) !< Item rect.
   integer(int32)                  :: w     !< Window.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   lh = im_max(im_min(ctx%windows(w)%curr_line_size(2), ctx%font_size + ctx%style%frame_padding(2) * 2.0_c_float), &
               ctx%font_size)
   bb = [ctx%windows(w)%cursor_pos(1), ctx%windows(w)%cursor_pos(2), ctx%windows(w)%cursor_pos(1) + ctx%font_size, &
         ctx%windows(w)%cursor_pos(2) + lh]
   call ui_item_size(ctx, bb(3) - bb(1), bb(4) - bb(2))
   if (.not. ui_item_add(ctx, bb, 0_int32)) then
      call ui_same_line(ctx, 0.0_c_float, ctx%style%frame_padding(1) * 2.0_c_float)
      return
   endif
   call ui_render_bullet(ctx, bb(1) + (ctx%style%frame_padding(1) + ctx%font_size * 0.5_c_float), bb(2) + lh * 0.5_c_float, &
                         ui_color_u32(ctx, ImGuiCol_Text))
   call ui_same_line(ctx, 0.0_c_float, ctx%style%frame_padding(1) * 2.0_c_float)
   endsubroutine ui_bullet

   subroutine ui_separator(ctx)
   !< `Separator()`: a horizontal line across the work rect (a vertical one in a horizontal layout).
   type(ui_context), intent(inout) :: ctx !< Context.
   integer(int32)                  :: w   !< Window.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   if (ctx%windows(w)%layout_type == UI_LAYOUT_HORIZONTAL) then
      call ui_separator_ex(ctx, UI_SEPARATOR_VERTICAL, im_max(ctx%style%separator_size, 1.0_c_float))
   else
      call ui_separator_ex(ctx, UI_SEPARATOR_HORIZONTAL, im_max(ctx%style%separator_size, 1.0_c_float))
   endif
   endsubroutine ui_separator

   subroutine ui_separator_ex(ctx, flags, thickness)
   !< `SeparatorEx(flags, thickness)`: a vertical separator the line's height, or a horizontal one to the work rect's
   !< right (its width not given to the layout).
   type(ui_context), intent(inout) :: ctx       !< Context.
   integer(int32),   intent(in)    :: flags     !< `UI_SEPARATOR_HORIZONTAL` or `UI_SEPARATOR_VERTICAL`.
   real(c_float),    intent(in)    :: thickness !< Thickness [pixels].
   real(c_float)                   :: bb(4)     !< Item rect.
   integer(c_int32_t)              :: col       !< Colour.
   integer(int32)                  :: w         !< Window.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   associate(win => ctx%windows(w))
   if (iand(flags, UI_SEPARATOR_VERTICAL) /= 0_int32) then
      bb = [win%cursor_pos(1), win%cursor_pos(2), win%cursor_pos(1) + thickness, win%cursor_pos(2) + win%curr_line_size(2)]
   else
      bb = [win%cursor_pos(1), win%cursor_pos(2), win%work_rect(3), win%cursor_pos(2) + thickness]
   endif
   endassociate
   if (iand(flags, UI_SEPARATOR_VERTICAL) /= 0_int32) then
      call ui_item_size(ctx, thickness, 0.0_c_float)
   else
      call ui_item_size(ctx, 0.0_c_float, thickness)
   endif
   if (.not. ui_item_add(ctx, bb, 0_int32)) return
   col = ui_color_u32(ctx, ImGuiCol_Separator)
   call ui_dl_add_rect_filled(ctx%windows(ctx%windows(w)%dl_window)%draw_list, bb(1), bb(2), bb(3), bb(4), col, &
                              0.0_c_float, 0_int32)
   endsubroutine ui_separator_ex

   subroutine ui_separator_text(ctx, label)
   !< `SeparatorText(label)` (`SeparatorTextEx(0, label, end, 0)`): the label (up to `##`) on a separator line, aligned
   !< and padded as the style's `SeparatorText*` say, cut with an ellipsis if too long.
   type(ui_context), intent(inout) :: ctx    !< Context.
   character(len=*), intent(in)    :: label  !< Label.
   real(c_float)                   :: ls(2)  !< Label size.
   real(c_float)                   :: pos(2) !< Cursor.
   real(c_float)                   :: pad(2) !< Padding.
   real(c_float)                   :: th     !< Line thickness.
   real(c_float)                   :: ms(2)  !< Least size.
   real(c_float)                   :: bb(4)  !< Item rect.
   real(c_float)                   :: base   !< Text baseline.
   real(c_float)                   :: s1x1, s2x2, sy, avail, lp(2), s1x2, s2x1 !< Lines' ends, label position.
   integer(c_int32_t)              :: col    !< Colour.
   integer(int32)                  :: w      !< Window.
   integer(int32)                  :: n      !< Label shown.
   integer(int32)                  :: lw     !< Window drawn into.

   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   n = ui_find_rendered_text_end(label)
   ls = ui_calc_text_size(ctx, label(1:n))
   pos = ctx%windows(w)%cursor_pos
   pad = ctx%style%separator_text_padding
   th = ctx%style%separator_text_border_size
   ms = [ls(1) + 0.0_c_float + pad(1) * 2.0_c_float, im_max(ls(2) + pad(2) * 2.0_c_float, th)]
   bb = [pos(1), pos(2), ctx%windows(w)%work_rect(3), pos(2) + ms(2)]
   base = im_trunc((bb(4) - bb(2) - ls(2)) * ctx%style%separator_text_align(2) + 0.999_c_float)
   call ui_item_size(ctx, ms(1), ms(2), base)
   if (.not. ui_item_add(ctx, bb, 0_int32)) return
   s1x1 = pos(1)
   s2x2 = bb(3)
   sy = im_trunc((bb(2) + bb(4)) * 0.5_c_float) + 1.0_c_float
   avail = im_max(0.0_c_float, s2x2 - s1x1 - pad(1) * 2.0_c_float)
   lp = [pos(1) + pad(1) + im_max(0.0_c_float, (avail - ls(1) - 0.0_c_float) * ctx%style%separator_text_align(1)), &
         pos(2) + base]
   ctx%windows(w)%cursor_pos_prev_line(1) = lp(1) + ls(1)
   col = ui_color_u32(ctx, ImGuiCol_Separator)
   lw = ctx%windows(w)%dl_window
   if (ls(1) > 0.0_c_float) then
      s1x2 = lp(1) - ctx%style%item_spacing(1)
      s2x1 = lp(1) + ls(1) + 0.0_c_float + ctx%style%item_spacing(1)
      if (s1x2 > s1x1 .and. th > 0.0_c_float) &
         call ui_dl_add_line_h(ctx%windows(lw)%draw_list, s1x1, s1x2, sy, col, th, ImDrawFlags_StrokeCenterBiased)
      if (s2x2 > s2x1 .and. th > 0.0_c_float) &
         call ui_dl_add_line_h(ctx%windows(lw)%draw_list, s2x1, s2x2, sy, col, th, ImDrawFlags_StrokeCenterBiased)
      call ui_render_text_ellipsis(ctx, lp, [bb(3), bb(4) + ctx%style%item_spacing(2)], bb(3), label(1:n), ls)
   elseif (th > 0.0_c_float) then
      call ui_dl_add_line_h(ctx%windows(lw)%draw_list, s1x1, s2x2, sy, col, th, ImDrawFlags_StrokeCenterBiased)
   endif
   endsubroutine ui_separator_text

   ! buttons

   function ui_button(ctx, label, size_x, size_y, flags) result(pressed)
   !< `Button(label, size)` (`ButtonEx(label, size, flags)`): a framed label, coloured as hovered and held.
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: label   !< Label (shown up to `##`, hashed whole).
   real(c_float),    intent(in), optional :: size_x  !< Width (0: the label's; < 0: the available less it).
   real(c_float),    intent(in), optional :: size_y  !< Height.
   integer(int32),   intent(in), optional :: flags   !< `ImGuiButtonFlags`.
   logical                                :: pressed !< Pressed.
   real(c_float)                          :: sa(2)   !< Size asked.
   real(c_float)                          :: ls(2)   !< Label size.
   real(c_float)                          :: pos(2)  !< Position.
   real(c_float)                          :: sz(2)   !< Size.
   real(c_float)                          :: bb(4)   !< Rect.
   integer(c_int32_t)                     :: col     !< Colour.
   integer(int32)                         :: w       !< Window.
   integer(int32)                         :: id      !< ID.
   integer(int32)                         :: f       !< Flags.
   integer(int32)                         :: n       !< Label shown.
   logical                                :: hovered !< Hovered.
   logical                                :: held    !< Held.

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   sa = 0.0_c_float
   if (present(size_x)) sa(1) = size_x
   if (present(size_y)) sa(2) = size_y
   f = 0_int32
   if (present(flags)) f = flags
   id = ui_window_get_id(ctx%windows(w), label)
   n = ui_find_rendered_text_end(label)
   ls = ui_calc_text_size(ctx, label(1:n))
   associate(st => ctx%style, win => ctx%windows(w))
   pos = win%cursor_pos
   if (iand(f, ImGuiButtonFlags_AlignTextBaseLine) /= 0_int32 .and. st%frame_padding(2) < win%curr_line_text_base_offset) &
      pos(2) = pos(2) + (win%curr_line_text_base_offset - st%frame_padding(2))
   endassociate
   sz = ui_calc_item_size(ctx, sa(1), sa(2), ls(1) + ctx%style%frame_padding(1) * 2.0_c_float, &
                          ls(2) + ctx%style%frame_padding(2) * 2.0_c_float)
   bb = [pos(1), pos(2), pos(1) + sz(1), pos(2) + sz(2)]
   call ui_item_size(ctx, sz(1), sz(2), ctx%style%frame_padding(2))
   if (.not. ui_item_add(ctx, bb, id)) return
   pressed = ui_button_behavior(ctx, bb, id, hovered, held, f)
   if (held .and. hovered) then
      col = ui_color_u32(ctx, ImGuiCol_ButtonActive)
   elseif (hovered) then
      col = ui_color_u32(ctx, ImGuiCol_ButtonHovered)
   else
      col = ui_color_u32(ctx, ImGuiCol_Button)
   endif
   call ui_render_nav_cursor(ctx, bb, id)
   call ui_render_frame(ctx, bb(1), bb(2), bb(3), bb(4), col, .true., ctx%style%frame_rounding)
   call ui_render_text_clipped(ctx, [bb(1) + ctx%style%frame_padding(1), bb(2) + ctx%style%frame_padding(2)], &
                               [bb(3) - ctx%style%frame_padding(1), bb(4) - ctx%style%frame_padding(2)], label, ls, &
                               ctx%style%button_text_align, bb)
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, label, ctx%last_item_status) ! G3 H8
   endfunction ui_button

   function ui_small_button(ctx, label) result(pressed)
   !< `SmallButton(label)`: a button without vertical padding, aligned to the text's baseline.
   type(ui_context), intent(inout) :: ctx     !< Context.
   character(len=*), intent(in)    :: label   !< Label.
   logical                         :: pressed !< Pressed.
   real(c_float)                   :: kept    !< FramePadding.y kept.

   kept = ctx%style%frame_padding(2)
   ctx%style%frame_padding(2) = 0.0_c_float
   pressed = ui_button(ctx, label, 0.0_c_float, 0.0_c_float, ImGuiButtonFlags_AlignTextBaseLine)
   ctx%style%frame_padding(2) = kept
   endfunction ui_small_button

   function ui_arrow_button(ctx, str_id, dir, size_x, size_y, flags) result(pressed)
   !< `ArrowButton(str_id, dir)` (`ArrowButtonEx(str_id, dir, size, flags)`; default size: a square of the frame
   !< height): a framed arrow pointing `dir` (`ImGuiDir`).
   type(ui_context), intent(inout)        :: ctx     !< Context.
   character(len=*), intent(in)           :: str_id  !< Identifier.
   integer(int32),   intent(in)           :: dir     !< Direction.
   real(c_float),    intent(in), optional :: size_x  !< Width.
   real(c_float),    intent(in), optional :: size_y  !< Height.
   integer(int32),   intent(in), optional :: flags   !< `ImGuiButtonFlags`.
   logical                                :: pressed !< Pressed.
   real(c_float)                          :: sz(2)   !< Size.
   real(c_float)                          :: bb(4)   !< Rect.
   real(c_float)                          :: dsz     !< Default size.
   integer(c_int32_t)                     :: bg      !< Frame colour.
   integer(c_int32_t)                     :: tc      !< Arrow colour.
   integer(int32)                         :: w       !< Window.
   integer(int32)                         :: id      !< ID.
   integer(int32)                         :: f       !< Flags.
   logical                                :: hovered !< Hovered.
   logical                                :: held    !< Held.

   pressed = .false.
   w = ui_write_window(ctx)
   if (ctx%windows(w)%skip_items) return
   dsz = ui_get_frame_height(ctx)
   sz = dsz
   if (present(size_x)) sz(1) = size_x
   if (present(size_y)) sz(2) = size_y
   f = 0_int32
   if (present(flags)) f = flags
   id = ui_window_get_id(ctx%windows(w), str_id)
   bb = [ctx%windows(w)%cursor_pos(1), ctx%windows(w)%cursor_pos(2), ctx%windows(w)%cursor_pos(1) + sz(1), &
         ctx%windows(w)%cursor_pos(2) + sz(2)]
   if (sz(2) >= dsz) then
      call ui_item_size(ctx, sz(1), sz(2), ctx%style%frame_padding(2))
   else
      call ui_item_size(ctx, sz(1), sz(2), -1.0_c_float)
   endif
   if (.not. ui_item_add(ctx, bb, id)) return
   pressed = ui_button_behavior(ctx, bb, id, hovered, held, f)
   if (held .and. hovered) then
      bg = ui_color_u32(ctx, ImGuiCol_ButtonActive)
   elseif (hovered) then
      bg = ui_color_u32(ctx, ImGuiCol_ButtonHovered)
   else
      bg = ui_color_u32(ctx, ImGuiCol_Button)
   endif
   tc = ui_color_u32(ctx, ImGuiCol_Text)
   call ui_render_nav_cursor(ctx, bb, id)
   call ui_render_frame(ctx, bb(1), bb(2), bb(3), bb(4), bg, .true., ctx%style%frame_rounding)
   call ui_render_arrow(ctx, bb(1) + im_max(0.0_c_float, (sz(1) - ctx%font_size) * 0.5_c_float), &
                        bb(2) + im_max(0.0_c_float, (sz(2) - ctx%font_size) * 0.5_c_float), tc, dir)
   if (ctx%test_engine_hook_items) call ctx%item_info_hook(ctx, id, str_id, ctx%last_item_status) ! G3 H8
   endfunction ui_arrow_button
endmodule figure_ui_widgets
